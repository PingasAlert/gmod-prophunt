-- Block Fall owns only temporary client models. Never attach to the victim,
-- who may be spectating or have respawned by the time the packet arrives.
local active = {}
local tilt, impact, lifetime = 0.5, 0.59, 1.45

local function release(fall)
    if IsValid(fall.model) then fall.model:Remove() end
    fall.model = nil
end

local function cleanup()
    for _, fall in ipairs(active) do release(fall) end
    active = {}
end

if GM.PHClearShopFalls then GM.PHClearShopFalls() end
GM.PHClearShopFalls = cleanup
hook.Add("PreCleanupMap", "PH_ShopFall", cleanup)
hook.Add("OnReloaded", "PH_ShopFall", cleanup)
hook.Add("ShutDown", "PH_ShopFall", cleanup)
hook.Add("PHFeatureChanged", "PH_ShopFall", function(feature, enabled)
    if feature == "cosmetics" and not enabled then cleanup() end
end)

local function rotated(v, angles)
    local copy = Vector(v.x, v.y, v.z)
    copy:Rotate(angles)
    return copy
end

local function copyModel(fall, snapshot)
    local path = snapshot.model
    if not file.Exists(path, "GAME") or not util.GetModelInfo(path) then return end
    local model = ClientsideModel(path, RENDERGROUP_OPAQUE)
    if not IsValid(model) then return end
    model:SetNoDraw(true)
    model:DrawShadow(false)
    model:SetSkin(snapshot.skin)
    for i, group in ipairs(snapshot.groups) do model:SetBodygroup(i-1, group) end

    -- Prop origins are often off-centre. Keep the lower edge planted
    -- through the roll, then scatter the blocks from the fallen centre.
    local low, high = model:GetModelBounds()
    local center = (low + high) * 0.5
    local edge = Vector(0, low.y, low.z)
    if snapshot.hunter or model:LookupBone("ValveBiped.Bip01_Head1") then
        -- Player model bounds include animations far beyond the standing
        -- body. Their origin is already at the feet.
        center, edge = Vector(0, 0, 36), Vector(0, -8, 0)
        local idle = model:LookupSequence("idle_all_01")
        if idle and idle >= 0 then model:ResetSequence(idle) end
    end
    local a = snapshot.angles
    fall.model, fall.angles, fall.edge = model, a, edge
    fall.pivot = snapshot.pos + rotated(edge, a)
    fall.center = fall.pivot + rotated(center-edge, Angle(a.p, a.y, a.r+90))
end

function GM:StartShopFall(origin, snapshot, rgb)
    if #active >= 16 or not self:FeatureEnabled("cosmetics") then return end
    local fall = {start=CurTime(), center=origin, blocks={}}
    if snapshot then copyModel(fall, snapshot) end
    -- A missing Workshop model still produces a burst at the death site.
    fall.burst = fall.start + (fall.model and impact or 0)
    local tint = rgb and Color(rgb[1], rgb[2], rgb[3]) or Color(252, 65, 52)
    local colors = {tint, Color(255, 176, 72), Color(255, 235, 200)}
    for i=1,15 do
        local angle = i * math.pi * 2 / 15
        local size = math.Rand(1.1, 2.5)
        local speed = math.Rand(18, 50)
        fall.blocks[i] = {
            velocity=Vector(math.cos(angle)*speed, math.sin(angle)*speed, math.Rand(50, 82)),
            size=Vector(size, size, size), spin=math.Rand(-230, 230), color=colors[1+i%3]
        }
    end
    active[#active+1] = fall
end

-- Timeouts must run even when the main render pass is skipped.
hook.Add("Think", "PH_ShopFall", function()
    if #active == 0 then return end
    local now = CurTime()
    for i=#active,1,-1 do
        local fall = active[i]
        if fall.model and now >= fall.burst then release(fall) end
        if now >= fall.burst+lifetime then table.remove(active, i) end
    end
end)

local function drawModel(fall, elapsed)
    if not IsValid(fall.model) then return end
    local a = fall.angles
    local t = math.min(elapsed/tilt, 1)
    local angles = Angle(a.p, a.y, a.r+90*t*t)
    fall.model:SetAngles(angles)
    fall.model:SetPos(fall.pivot - rotated(fall.edge, angles))
    fall.model:SetupBones()
    local r, g, b = render.GetColorModulation()
    render.SetColorModulation(2.5, 0.16, 0.12)
    fall.model:DrawModel()
    render.SetColorModulation(r, g, b)
end

local function drawBlocks(fall, elapsed)
    local fraction = 1-elapsed/lifetime
    local origin = fall.center - Vector(0, 0, 42*elapsed*elapsed)
    render.SetColorMaterial()
    for i, block in ipairs(fall.blocks) do
        local size = block.size * (0.4+0.6*fraction)
        local spin = block.spin * elapsed
        block.color.a = math.floor(255*fraction)
        render.DrawBox(origin+block.velocity*elapsed, Angle(spin, i*39, spin*0.5), -size, size, block.color)
    end
end

hook.Add("PostDrawTranslucentRenderables", "PH_ShopFall", function(depth, sky, sky3D)
    if depth or sky or sky3D or #active == 0 then return end
    local now, eye = CurTime(), EyePos()
    for _, fall in ipairs(active) do
        if eye:DistToSqr(fall.center) <= 2048*2048 then
            if now < fall.burst then
                drawModel(fall, now-fall.start)
            elseif now < fall.burst+lifetime then
                drawBlocks(fall, now-fall.burst)
            end
        end
    end
end)
