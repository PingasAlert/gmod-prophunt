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
    if feature == "cosmetics" and not enabled then cleanup() end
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
    local item = GAMEMODE.PHShop.items[pl:GetNWInt("PH_ShopTrail", 0)]
    if not item or item.missing or item.slot ~= "trail" or not alive(pl) then return end
    if side == TEAM_PROPS or visibleHunter(pl, viewer) then return item end
end

local function drawTrail(pl, item, round, now)
    local mat = materials[item.material]
    if not mat then
        mat = Material(item.material)
        materials[item.material] = mat
    end
    if mat:IsError() then return end

    -- The local disguise uses the predicted feet too. Networked ph_prop
    -- positions lag behind them and the model's origin can be off-centre.
    local height = math.Clamp((pl.PHHullHeight or 72) * 0.4, 2, 24)
    local point = pl:GetPos() + Vector(0, 0, height)
    local trail = trails[pl]
    local last = trail and trail[#trail]
    local distance = last and point:DistToSqr(last.pos)
    if not last or trail.item ~= item or trail.side ~= pl:Team() or trail.round ~= round
        or trail.height ~= height or now < trail.seen or now - trail.seen > 0.2 or distance > 96*96 then
        local rgb = item.rgb
        trails[pl] = {item=item, side=pl:Team(), round=round, height=height, seen=now,
            color=Color(rgb[1], rgb[2], rgb[3], 220), {pos=point, time=now}}
        return
    end
    trail.seen = now
    while #trail > 1 and now - trail[1].time >= lifetime do table.remove(trail, 1) end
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
        local item = trailFor(viewer, viewer, false)
        if item then drawTrail(viewer, item, round, now) else trails[viewer] = nil end
        return
    end
    for _, pl in player.Iterator() do
        local item = trailFor(pl, viewer, hunters)
        if item then drawTrail(pl, item, round, now) else trails[pl] = nil end
    end
end)

-- One hidden model per accessory is enough, even when several Hunters wear it.
hook.Add("PostPlayerDraw", "PH_ShopHats", function(pl, flags)
    if flags and bit.band(flags, STUDIO_SHADOWDEPTHTEXTURE + STUDIO_SSAODEPTHTEXTURE) ~= 0 then return end
    if not IsValid(pl) or pl:Team() ~= TEAM_HUNTERS then return end
    local item = GAMEMODE.PHShop.items[pl:GetNWInt("PH_ShopHat", 0)]
    if not item or item.missing or item.slot ~= "hat" then return end
    local viewer = LocalPlayer()
    if not IsValid(viewer) or not alive(pl) or not visibleHunter(pl, viewer)
        or not playing() or not released() then return end
    local bone = pl:LookupBone("ValveBiped.Bip01_Head1")
    local matrix = bone and pl:GetBoneMatrix(bone)
    if not matrix then return end

    local model = hats[item.id]
    if not IsValid(model) then
        model = ClientsideModel(item.model, RENDERGROUP_OPAQUE)
        if not IsValid(model) then return end
        model:SetNoDraw(true)
        model:DrawShadow(false)
        model:SetModelScale(item.scale, 0)
        hats[item.id] = model
    end
    model:SetPos(matrix:GetTranslation() + Vector(0, 0, item.height))
    model:SetAngles(Angle(0, pl:GetAngles().y, 0))
    model:SetupBones()
    model:DrawModel()
end)
