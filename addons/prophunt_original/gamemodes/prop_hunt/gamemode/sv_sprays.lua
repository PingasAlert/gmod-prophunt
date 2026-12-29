-- Sprays belong to the round, including after the owner dies. Cooldowns
-- belong to the account for this map and survive early removal or reconnect.
local s = GM.PHSprays
local sprays, owned = {}, {}
local cooldowns = GAMEMODE and GAMEMODE.PHSprayCooldowns or {}
GM.PHSprayCooldowns = cooldowns

for _, name in ipairs({"Sync", "Place", "Remove", "Add", "Delete", "Clear", "Open", "Status"}) do
    util.AddNetworkString("PH_Spray" .. name)
end

local function account(pl)
    local id = GAMEMODE:PropHuntAccountID(pl)
    if not id then return pl end
    if cooldowns[pl] then
        cooldowns[id] = math.max(cooldowns[id] or 0, cooldowns[pl])
        cooldowns[pl] = nil
    end
    return id
end

local function status(pl, action, message)
    if pl:IsBot() then return end
    net.Start("PH_SprayStatus")
    net.WriteBool(owned[pl] ~= nil)
    net.WriteFloat(cooldowns[account(pl)] or 0)
    net.WriteUInt(action, 2)
    net.WriteString(message or "")
    net.Send(pl)
end

local function deny(pl, message)
    status(pl, 3, message)
    return false, message
end

local function sendSpray(id, mark, recipient)
    net.Start("PH_SprayAdd")
    net.WriteUInt(id, 16)
    net.WriteUInt(mark.index, 8)
    net.WriteColor(mark.tint, true)
    net.WriteVector(mark.pos)
    -- A compressed normal can tilt a diagonal wall decal into the wall.
    net.WriteFloat(mark.normal.x)
    net.WriteFloat(mark.normal.y)
    net.WriteFloat(mark.normal.z)
    net.WriteUInt(mark.yaw, 9)
    net.WriteFloat(mark.start)
    if mark.index == s.Personal then net.WriteEntity(mark.owner) end
    net.WriteUInt(mark.motion, 3)
    if recipient then net.Send(recipient) else net.Broadcast() end
end

local function surface(tr)
    return tr.Hit and tr.HitWorld and not tr.StartSolid and not tr.AllSolid
        and not tr.HitSky and not tr.HitNoDraw and (tr.HitBox or 0) <= 0
end

local function target(pl)
    local eye = pl:EyePos()
    local trace = {
        start=eye, endpos=eye + pl:EyeAngles():Forward() * s.Range,
        filter={pl, pl.ph_prop}, mask=MASK_SOLID
    }
    local center = util.TraceLine(trace)
    if not surface(center) or center.HitNormal.z < -0.001 then return end

    -- Check the perimeter and interior of the fixed square, including
    -- all four corners. A ledge, seam, door or hole can spoil a valid aim.
    local pos, normal = center.HitPos, center.HitNormal
    local yaw = math.floor(pl:EyeAngles().y + 0.5) % 360
    local right, down = s.Axes(normal, yaw)
    local step, offset = s.Size / 4, normal * 2
    for x = -2, 2 do
        for y = -2, 2 do
            if x ~= 0 or y ~= 0 then
                local point = pos + right * (x * step) + down * (y * step)
                trace.start, trace.endpos = point + offset, point - offset
                local hit = util.TraceLine(trace)
                if not surface(hit) or hit.HitNormal:Dot(normal) < 0.999
                    or hit.HitPos:DistToSqr(point) > 0.125 * 0.125 then return end
            end
        end
    end
    return pos, normal, yaw
end

local function byte(n)
    return type(n) == "number" and n >= 0 and n <= 255 and n % 1 == 0
end

local function visibleColor(tint)
    return IsColor(tint) and byte(tint.r) and byte(tint.g) and byte(tint.b)
        and byte(tint.a) and tint.a > 0
end

function GM:PlaceSpray(pl, index, tint, motion)
    if not IsValid(pl) or not pl:IsPlayer() then return false end
    if not self:FeatureEnabled("sprays") then return deny(pl, "Moving Sprays are disabled.") end
    local entry = s.Catalog[index]
    if not entry or not visibleColor(tint) then
        return deny(pl, "Choose a spray and a visible color.")
    end
    if entry.disabled then return deny(pl, "This spray is disabled.") end
    if motion == nil then motion = s.DefaultMotion end
    if not s.Motions[motion] then return deny(pl, "Choose a spray motion.") end
    local now, side = CurTime(), pl:Team()
    if not self:InRound() or self.IsEndOfGame or not pl:Alive() or pl:IsObserver()
        or (side ~= TEAM_HUNTERS and side ~= TEAM_PROPS) then
        return deny(pl, "Only living Hunters and Props can place sprays during a round.")
    end
    if pl.PHHunterHiding or now < GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME then
        return deny(pl, "Wait until the Hunters are released.")
    end
    if pl.PHOrbit then return deny(pl, "Exit orbit mode to aim your spray.") end

    local key = account(pl)
    local remaining = (cooldowns[key] or 0) - now
    if remaining > 0 then return deny(pl, "Spray again in " .. math.ceil(remaining) .. "s.") end
    if hook.Run("PlayerSpray", pl) == true then return deny(pl, "Sprays are disabled for you.") end

    local pos, normal, yaw = target(pl)
    if not pos then return deny(pl, "Aim at a nearby flat wall or floor with room for the whole spray.") end

    -- Only a successful trace can replace a mark. Only the personal
    -- design needs the player's identity to resolve its artwork.
    local id = owned[pl]
    if not id then
        id = 1
        while sprays[id] do id = id + 1 end
        owned[pl] = id
    end
    sprays[id] = {
        pos=pos, normal=normal, yaw=yaw, index=index, key=entry.key, start=now, motion=motion,
        tint=Color(tint.r, tint.g, tint.b, tint.a),
        owner=index == s.Personal and pl or nil
    }
    cooldowns[key] = now + s.Cooldown
    sendSpray(id, sprays[id])
    status(pl, 1, "Spray placed.")
    return true
end

local function remove(pl)
    local id = owned[pl]
    if not id then return false end
    sprays[id], owned[pl] = nil, nil
    net.Start("PH_SprayDelete")
    net.WriteUInt(id, 16)
    net.Broadcast()
    return true
end

function s.CatalogChanged(indices)
    for pl, id in pairs(owned) do
        local mark = sprays[id]
        local index = indices[mark.key]
        if index then
            mark.index = index
        else
            remove(pl)
            if IsValid(pl) then status(pl, 0) end
        end
    end
end

function GM:RemoveSpray(pl)
    if not IsValid(pl) or not pl:IsPlayer() then return false end
    if not self:FeatureEnabled("sprays") then return false end
    if not remove(pl) then return deny(pl, "You have no spray to remove.") end
    status(pl, 2, "Spray removed.")
    return true
end

function GM:ResetSprays()
    local now = CurTime()
    for key, deadline in pairs(cooldowns) do
        if deadline <= now then cooldowns[key] = nil end
    end
    if not next(sprays) then return end
    sprays, owned = {}, {}
    net.Start("PH_SprayClear")
    net.Broadcast()
end

local function ready(pl, field, delay)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return false end
    local now = CurTime()
    if now < (pl[field] or 0) then return false end
    pl[field] = now + delay
    return true
end

net.Receive("PH_SpraySync", function(bits, pl)
    if bits ~= 0 or not GAMEMODE:FeatureEnabled("sprays") or not ready(pl, "PHNextSpraySync", 1) then return end
    s.SendCatalog(pl)
    net.Start("PH_SprayClear")
    net.Send(pl)
    for id, mark in pairs(sprays) do sendSpray(id, mark, pl) end
    status(pl, 0)
end)

net.Receive("PH_SprayPlace", function(bits, pl)
    -- Clients still on the original 40-bit layout get the default pulse.
    -- An extra design also carries its key to reject a stale index after
    -- a catalog edit. The server never uses that string as a file path.
    local extra = bits > 43 and bits <= 43+72*8 and (bits-43)%8 == 0
    if (bits ~= 43 and bits ~= 40 and not extra) or not ready(pl, "PHNextSprayPlace", 0.25) then return end
    local index, tint = net.ReadUInt(8), net.ReadColor(true)
    local motion = bits ~= 40 and net.ReadUInt(3) or s.DefaultMotion
    local entry = s.Catalog[index]
    if extra or (entry and entry.extra) then
        local key = extra and net.ReadString()
        if not entry or not entry.extra or key ~= entry.key or bits ~= 43+(#key+1)*8 then
            return deny(pl, "Spray list changed. Choose a design again.")
        end
    end
    GAMEMODE:PlaceSpray(pl, index, tint, motion)
end)

net.Receive("PH_SprayRemove", function(bits, pl)
    if bits ~= 0 or not ready(pl, "PHNextSprayRemove", 0.25) then return end
    GAMEMODE:RemoveSpray(pl)
end)

hook.Add("PlayerSay", "PH_Sprays", function(pl, text)
    local cmd = text:lower():Trim()
    if cmd ~= "!mspray" and cmd ~= "!movingspray" and cmd ~= "!clearmsprays" then return end
    if not ready(pl, "PHNextSprayCommand", 0.5) then return "" end
    if not GAMEMODE:FeatureEnabled("sprays") then
        pl:ChatPrint("Moving Sprays are disabled.")
        return ""
    end
    if cmd == "!clearmsprays" then
        if pl:IsAdmin() or pl:IsListenServerHost() then
            GAMEMODE:ResetSprays()
            pl:ChatPrint("All moving sprays cleared.")
        else
            pl:ChatPrint("Only admins can clear everyone's sprays.")
        end
    else
        net.Start("PH_SprayOpen")
        net.Send(pl)
    end
    return ""
end)

hook.Add("PlayerAuthed", "PH_Sprays", function(pl) account(pl) end)
hook.Add("PlayerDisconnected", "PH_Sprays", function(pl)
    remove(pl)
    cooldowns[pl] = nil
end)
hook.Add("PreCleanupMap", "PH_Sprays", function() GAMEMODE:ResetSprays() end)
hook.Add("OnReloaded", "PH_Sprays", function() GAMEMODE:ResetSprays() end)
hook.Add("PHFeatureChanged", "PH_Sprays", function(key, enabled)
    if key == "sprays" and not enabled then GAMEMODE:ResetSprays() end
end)
