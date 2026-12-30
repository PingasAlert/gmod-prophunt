local s = GM.PHSprays
local T = GM.PHText
local marks = {}
local retryAt = 0
s.HasActive, s.NextTime = false, 0

function s.CanPlace()
    if not GAMEMODE:FeatureEnabled("sprays") then return false, T("picker.sprays_off") end
    local pl = LocalPlayer()
    if not IsValid(pl) or (pl:Team() ~= TEAM_PROPS and pl:Team() ~= TEAM_HUNTERS) then
        return false, T("picker.spray_team")
    end
    if not GetGlobalBool("InRound", false) or GetGlobalBool("IsEndOfGame", false) then
        return false, T("picker.spray_round")
    end
    if not pl:Alive() or pl:IsObserver() then return false, T("picker.respawn") end
    if pl.PHOrbit then return false, T("picker.orbit") end
    local now = CurTime()
    local release = GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME
    -- The HUD owns the release countdown. Only the spray cooldown belongs
    -- beside the placement button in the picker.
    if now < release then return false, T("picker.spray_release") end
    if now < s.NextTime then return false, T("picker.spray_cooldown", math.ceil(s.NextTime-now)), "cooldown" end
    if now < retryAt then return false, T("picker.checking") end
    return true
end

function s.Place(index, tint, motion)
    if motion == nil then motion = s.DefaultMotion end
    local entry = s.Catalog[index]
    if not entry or entry.disabled or not s.Motions[motion] or not s.CanPlace()
        or not s.Available(index) or not IsColor(tint) or tint.a <= 0 then return end
    -- Don't retry a refused placement inside the server's request limit.
    retryAt = CurTime() + 0.3
    net.Start("PH_SprayPlace")
    net.WriteUInt(index, 8)
    net.WriteColor(tint, true)
    net.WriteUInt(motion, 3)
    if entry.extra then net.WriteString(entry.key) end
    net.SendToServer()
end

function s.Remove()
    if not s.HasActive or not GAMEMODE:FeatureEnabled("sprays") then return end
    net.Start("PH_SprayRemove")
    net.SendToServer()
end

local nextRequest = 0
function s.Request()
    if not GAMEMODE:FeatureEnabled("sprays") or CurTime() < nextRequest then return end
    nextRequest = CurTime() + 1
    net.Start("PH_SpraySync")
    net.SendToServer()
end

hook.Add("InitPostEntity", "PH_Sprays", s.Request)
-- Keep the last snapshot until a fresh one actually arrives.
hook.Add("OnReloaded", "PH_Sprays", s.Request)
-- Existing servers send plain English replies. Only translate known
-- stock messages so a server's own explanation is always shown verbatim.
local replies = {
    ["Choose a spray and a visible color."] = "picker.spray_invalid",
    ["This spray is disabled."] = "picker.spray_disabled",
    ["Choose a spray motion."] = "picker.spray_motion",
    ["Only living Hunters and Props can place sprays during a round."] = "picker.spray_alive",
    ["Sprays are disabled for you."] = "picker.spray_denied",
    ["Aim at a nearby flat wall or floor with room for the whole spray."] = "picker.spray_room",
    ["You have no spray to remove."] = "picker.spray_absent",
    ["Spray list changed. Choose a design again."] = "picker.spray_changed",
    ["Moving Sprays are disabled."] = "picker.sprays_off",
    ["Exit orbit mode to aim your spray."] = "picker.orbit",
    ["Wait until the Hunters are released."] = "picker.spray_release",
    ["Spray placed."] = "picker.placed",
    ["Spray removed."] = "picker.removed",
}
net.Receive("PH_SprayStatus", function()
    if not GAMEMODE:FeatureEnabled("sprays") then return end
    s.HasActive, s.NextTime = net.ReadBool(), net.ReadFloat()
    local action, message = net.ReadUInt(2), net.ReadString()
    local frame = GAMEMODE.PHSprayMenu
    if IsValid(frame) then
        local key = replies[message]
        local seconds = message:match("^Spray again in (%d+)s%.$")
        frame:SprayStatus(action, key and T(key) or seconds and T("picker.spray_cooldown", seconds) or message)
    end
end)
local function clear()
    marks = {}
    s.HasActive = false
end
net.Receive("PH_SprayClear", clear)
hook.Add("PHFeatureChanged", "PH_Sprays", function(key, enabled)
    if key ~= "sprays" then return end
    if enabled then s.Request() return end
    nextRequest = 0
    clear()
    if IsValid(GAMEMODE.PHSprayMenu) then GAMEMODE.PHSprayMenu:Close() end
end)
net.Receive("PH_SprayDelete", function()
    marks[net.ReadUInt(16)] = nil
end)

-- The initial placement sync may arrive before the administrator's extra
-- designs. Resolve those indices once and track existing marks by key.
function s.CatalogChanged(indices)
    for id, mark in pairs(marks) do
        local entry = s.Catalog[mark.index]
        if not mark.key and entry then mark.key = entry.key end
        if mark.key then
            local index = indices[mark.key]
            if index then mark.index = index else marks[id] = nil end
        end
    end
end

net.Receive("PH_SprayAdd", function()
    if not GAMEMODE:FeatureEnabled("sprays") then return end
    local id, index, tint = net.ReadUInt(16), net.ReadUInt(8), net.ReadColor(true)
    local pos = net.ReadVector()
    local normal = Vector(net.ReadFloat(), net.ReadFloat(), net.ReadFloat())
    local yaw, start = net.ReadUInt(9), net.ReadFloat()
    local owner = index == s.Personal and net.ReadEntity() or nil
    local motion = net.ReadUInt(3)
    marks[id] = nil
    local entry = s.Catalog[index]
    if tint.a == 0 or not s.Motions[motion] or index < 1 or index > s.MaxIndex
        or (entry and entry.disabled) then return end
    if index == s.Personal then
        if not IsValid(owner) or not owner:IsPlayer() then return end
    elseif entry and not s.Available(index) then return end
    local right = s.Axes(normal, yaw)
    marks[id] = {
        index=index, key=entry and entry.key, owner=owner, tint=tint, start=start, motion=motion, pos=pos + normal * 0.18,
        normal=normal, angles=right:AngleEx(normal)
    }
end)

-- Only the placement travels over the network. Ordinary world depth hides
-- artwork behind solid surfaces, including the back of its own wall.
local pixels = 256
hook.Add("PostDrawTranslucentRenderables", "PH_Sprays", function(depth, sky, sky3D)
    if depth or sky or sky3D or not next(marks) or not GetGlobalBool("InRound", false) then return end
    local eye, now = EyePos(), CurTime()
    for _,mark in pairs(marks) do
        if mark.key and mark.pos:DistToSqr(eye) < 3072*3072 and mark.normal:Dot(eye - mark.pos) > 0 then
            cam.Start3D2D(mark.pos, mark.angles, s.Size / pixels)
            s.Draw(mark.index, 0, 0, pixels, now-mark.start, mark.tint, mark.owner, mark.motion)
            cam.End3D2D()
        end
    end
end)

local function open()
    if GAMEMODE:FeatureEnabled("sprays") then GAMEMODE:OpenSprays() end
end
net.Receive("PH_SprayOpen", open)
concommand.Add("ph_sprays", open)
hook.Add("Think", "PH_Sprays", function()
    if not GAMEMODE.PHKeys.Pressed("sprays") then return end
    local frame = GAMEMODE.PHSprayMenu
    if IsValid(frame) then
        frame:Close()
    elseif not vgui.CursorVisible() then
        open()
    end
end)
