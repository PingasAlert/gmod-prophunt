local T = GM.PHText
-- No trail entities or accessory models are attached to a player. Only this
-- client keeps movement samples, and it never samples another player's Prop.
local trails, materials, hats = {}, {}, {}
local lifetime, interval = 0.36, 0.025

local function cleanup()
    trails = {}
    for id, model in pairs(hats) do
        hats[id] = nil
        if IsValid(model) then model:Remove() end
    end
end
if GM.PHClearWearables then GM.PHClearWearables() end
GM.PHClearWearables = cleanup
hook.Add("PreCleanupMap", "PH_Wearables", cleanup)
hook.Add("OnReloaded", "PH_Wearables", cleanup)
hook.Add("ShutDown", "PH_Wearables", cleanup)
hook.Add("PHFeatureChanged", "PH_Wearables", function(feature, enabled)
    if (feature == "cosmetics" or feature == "hats" or feature == "trails") and not enabled then cleanup() end
end)
hook.Add("EntityRemoved", "PH_Wearables", function(ent) trails[ent] = nil end)

local function playing()
    return GAMEMODE:FeatureEnabled("cosmetics") and GetGlobalBool("InRound", false)
        and not GetGlobalBool("IsEndOfGame", false)
        and GetGlobalInt("RoundResult", 0) == 0
end

local function released()
    return CurTime() >= GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME
end

local function alive(pl)
    return pl:Alive() and not pl:IsObserver()
        and not pl:IsDormant() and not pl:GetNoDraw()
end

local function visibleHunter(pl, viewer)
    if pl:GetColor().a == 0 then return false end
    if pl == viewer then return viewer:ShouldDrawLocalPlayer() end
    return viewer:GetObserverMode() ~= OBS_MODE_IN_EYE or viewer:GetObserverTarget() ~= pl
end

local function trailFor(pl, viewer, hunters)
    if not IsValid(pl) then return end
    local side = pl:Team()
    if side == TEAM_PROPS then
        if pl ~= viewer then return end
    elseif not hunters or side ~= TEAM_HUNTERS then
        return
    end
    local id = pl:GetNWInt("PH_ShopTrail", 0)
    if GAMEMODE.PHShop.disabled[id] then return end
    if id == 0 then return end
    local item = GAMEMODE.PHShop.items[id]
    if not item or item.missing or item.slot ~= "trail" or not alive(pl) then return end
    if side == TEAM_PROPS or visibleHunter(pl, viewer) then return item, side end
end

-- Space the owner's logo along the sampled path. A beam would stretch the
-- image around corners. The last point is an anchor, never a stationary logo.
local function drawLogos(trail, mat, point, distance, now)
    local last, size = trail[#trail], trail.item.width
    if distance >= size*size and now-last.time >= interval then
        last.time = now
        trail[#trail+1] = {pos=point, time=now}
    end
    if #trail < 2 then return end
    local w, h = mat:Width(), mat:Height()
    local scale = size / math.max(1, w, h)
    render.SetMaterial(mat)
    for i = 1, #trail-1 do
        local sample = trail[i]
        local fade = 1 - (now - sample.time) / lifetime
        trail.color.a = 220 * fade
        render.DrawSprite(sample.pos, w*scale*fade, h*scale*fade, trail.color)
    end
end

local function drawTrail(pl, item, side, round, now)
    local mat
    if item.personal then
        if GAMEMODE:FeatureEnabled("sprays") then mat = GAMEMODE.PHSprays.PersonalMaterial(pl, now) end
    else
        mat = materials[item.material]
        if not mat then
            mat = Material(item.material)
            materials[item.material] = mat
        end
    end
    if not mat or mat:IsError() then trails[pl] = nil return end

    -- The local disguise uses the predicted feet too. Networked ph_prop
    -- positions lag behind them and the model's origin can be off-centre.
    local height = math.Clamp((pl.PHHullHeight or 72) * 0.4, 2, 24)
    local point = pl:GetPos()
    point.z = point.z + height
    local trail = trails[pl]
    local last = trail and trail[#trail]
    local distance = last and point:DistToSqr(last.pos)
    if not last or trail.item ~= item or trail.mat ~= mat or trail.side ~= side or trail.round ~= round
        or trail.height ~= height or now < trail.seen or now - trail.seen > 0.2 or distance > 96*96 then
        local rgb = item.rgb
        trails[pl] = {item=item, mat=mat, side=side, round=round, height=height, seen=now,
            color=Color(rgb[1], rgb[2], rgb[3], 220), {pos=point, time=now}}
        return
    end
    trail.seen = now
    while #trail > 1 and now - trail[1].time >= lifetime do table.remove(trail, 1) end
    if item.personal then return drawLogos(trail, mat, point, distance, now) end
    -- Sample the path at a bounded rate but attach the tip to this frame's
    -- position, including when prediction runs faster than the sample clock.
    local extra = 0
    if distance < 1 then
        last.time = now
    elseif now - last.time >= interval then
        trail[#trail+1] = {pos=point, time=now}
    else
        extra = 1
    end
    if #trail + extra < 2 then return end

    render.SetMaterial(mat)
    render.StartBeam(#trail + extra)
    -- AddBeam reads the color at each vertex. Only the alpha varies.
    local color = trail.color
    for _, sample in ipairs(trail) do
        local fade = 1 - (now - sample.time) / lifetime
        color.a = 220 * fade
        render.AddBeam(sample.pos, item.width * fade, fade * 2, color)
    end
    if extra == 1 then
        color.a = 220
        render.AddBeam(point, item.width, 2, color)
    end
    render.EndBeam()
end

hook.Add("PostDrawTranslucentRenderables", "PH_ShopTrails", function(depth, skybox)
    if depth or skybox then return end
    local viewer = LocalPlayer()
    if not IsValid(viewer) or not playing() then
        if next(trails) then trails = {} end
        return
    end
    local now, round, hunters = CurTime(), GetGlobalInt("RoundNumber", 0), released()
    -- During hiding only the viewer's own Prop can have a visible trail.
    if not hunters then
        for pl in pairs(trails) do if pl ~= viewer then trails[pl] = nil end end
        local item, side = trailFor(viewer, viewer, false)
        if item then drawTrail(viewer, item, side, round, now) else trails[viewer] = nil end
        return
    end
    for _, pl in player.Iterator() do
        local item, side = trailFor(pl, viewer, hunters)
        if item then drawTrail(pl, item, side, round, now) else trails[pl] = nil end
    end
end)

local function headPosition(rig)
    local bone = rig:LookupBone("ValveBiped.Bip01_Head1")
    local matrix = bone and rig:GetBoneMatrix(bone)
    if matrix then return matrix:GetTranslation() end
end

local function makeHat(item)
    local model = ClientsideModel(item.model, RENDERGROUP_OPAQUE)
    if not IsValid(model) then return end
    model:SetNoDraw(true)
    model:DrawShadow(false)
    model:SetModelScale(item.scale, 0)
    return model
end

-- The engine copies both transforms. Keep the preview's cached head intact.
local hatPos, hatAngles = Vector(0, 0, 0), Angle(0, 0, 0)
local function drawHat(model, rig, head, item)
    hatPos:Set(head)
    hatPos.z = head.z + item.height
    local yaw = rig:GetAngles().y
    -- The propeller pivots at one end. Center its housing over the helmet.
    if item.forward then
        local angle = math.rad(yaw)
        hatPos.x = head.x + math.cos(angle)*item.forward*item.scale
        hatPos.y = head.y + math.sin(angle)*item.forward*item.scale
    end
    hatAngles.y = yaw + (item.yaw or 0)
    hatAngles.r = item.roll or 0
    model:SetPos(hatPos)
    model:SetAngles(hatAngles)
    model:SetupBones()
    model:DrawModel()
end

-- One hidden model per accessory is enough, even when several Hunters wear it.
hook.Add("PostPlayerDraw", "PH_ShopHats", function(pl, flags)
    if flags and bit.band(flags, STUDIO_SHADOWDEPTHTEXTURE + STUDIO_SSAODEPTHTEXTURE) ~= 0 then return end
    if not IsValid(pl) or pl:Team() ~= TEAM_HUNTERS then return end
    local id = pl:GetNWInt("PH_ShopHat", 0)
    if GAMEMODE.PHShop.disabled[id] then return end
    if id == 0 then return end
    local item = GAMEMODE.PHShop.items[id]
    if not item or item.missing or item.slot ~= "hat" then return end
    local viewer = LocalPlayer()
    if not IsValid(viewer) or not alive(pl) or not visibleHunter(pl, viewer)
        or not playing() or not released() then return end
    local head = headPosition(pl)
    if not head then return end

    local model = hats[item.id]
    if not IsValid(model) then
        model = makeHat(item)
        if not model then return end
        hats[item.id] = model
    end
    drawHat(model, pl, head, item)
end)

-- Outside the Hunter role the local player can be an invisible gib. Resolve
-- the saved Hunter choice, using the server's catalog once it is available.
local function savedPath(key, catalog)
    if key == "" then return "models/player/combine_soldier.mdl" end
    if not catalog then return player_manager.AllValidModels()[key] end
    for _, entry in ipairs(catalog) do
        if entry.key == key then return entry.path end
    end
end

function GM:CreateShopWearablePreview(parent, isActive, onHint)
    local preview = vgui.Create("DModelPanel", parent)
    preview:SetMouseInputEnabled(false)
    preview:SetKeyboardInputEnabled(false)
    preview:SetFOV(34)

    local function hint(text)
        if preview.hint == text then return end
        preview.hint = text
        if onHint then onHint(text) end
    end

    local function loadRig(path)
        if IsValid(preview:GetEntity()) then preview:GetEntity():Remove() end
        preview:SetEntity(nil)
        preview.head = nil
        if not path or not file.Exists(path, "GAME") or not util.GetModelInfo(path) then return end
        preview:SetModel(path)
        local rig = preview:GetEntity()
        if not IsValid(rig) then return end
        local idle = rig:LookupSequence("idle_all_01")
        if idle and idle >= 0 then rig:ResetSequence(idle) end
        function rig:GetPlayerColor() return LocalPlayer():GetPlayerColor() end
    end

    -- This panel owns one rig and one hat. Never reposition or remove a
    -- cached world model, even when previewing the currently equipped item.
    function preview:SetItem(item)
        if item and self.item == item then return end
        if IsValid(self.hat) then self.hat:Remove() end
        self.item, self.hat, self.nextRefresh = item, nil, 0
        if not item or item.missing or item.slot ~= "hat" then
            self.item, self.key = nil, nil
            loadRig(nil)
            hint(item and T("shop.no_preview") or "")
        end
    end

    local remove = preview.OnRemove
    function preview:OnRemove()
        if IsValid(self.hat) then self.hat:Remove() end
        remove(self)
    end

    function preview:Think()
        if not self.item or not isActive() or RealTime() < self.nextRefresh then return end
        self.nextRefresh = RealTime() + 0.25
        local pl = LocalPlayer()
        local live = IsValid(pl) and pl:Team() == TEAM_HUNTERS
        local key = live and pl:GetModel() or ""
        if not live and GAMEMODE:FeatureEnabled("models") then
            key = GAMEMODE:GetMenuPreference("hunterModel", GetConVar("ph_hunter_model"):GetString())
        end
        local catalog = GAMEMODE.PHModelCatalog
        local rig = self:GetEntity()
        if self.live ~= live or self.key ~= key or self.catalog ~= catalog or (rig and not IsValid(rig)) then
            self.live, self.key, self.catalog = live, key, catalog
            loadRig(live and key or savedPath(key, catalog))
            rig = self:GetEntity()
        end
        if not IsValid(rig) then return hint(T("shop.no_preview")) end
        if live then
            rig:SetSkin(pl:GetSkin())
            for i = 0, rig:GetNumBodyGroups()-1 do rig:SetBodygroup(i, pl:GetBodygroup(i)) end
        end
        rig:SetupBones()
        self.head = headPosition(rig)
        if not self.head then return hint(T("shop.no_preview")) end
        if not IsValid(self.hat) then self.hat = makeHat(self.item) end
        if not self.hat then return hint(T("shop.no_preview")) end

        local low, high = self.hat:GetModelBounds()
        local top = self.item.height + high.z*self.item.scale
        local width = math.max(high.x-low.x, high.y-low.y)*self.item.scale
        local distance = math.max(44, top+20, width)*2
        local focus = self.head + Vector(0, 0, math.max(0, (top-16)*0.5))
        self:SetLookAt(focus)
        self:SetCamPos(focus + Vector(distance, -distance*0.42, 6))
        hint(key == "" and T("shop.classic") or "")
    end

    function preview:LayoutEntity() end
    function preview:PreDrawModel()
        return self.head ~= nil and IsValid(self.hat) and isActive() or false
    end
    function preview:PostDrawModel(rig)
        drawHat(self.hat, rig, self.head, self.item)
    end
    return preview
end
