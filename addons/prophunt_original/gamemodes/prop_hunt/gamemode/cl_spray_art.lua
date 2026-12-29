local s = GM.PHSprays
local personal = setmetatable({}, {__mode="k"})
local staged = GAMEMODE and GAMEMODE.PHSprayTextures or {}
GM.PHSprayTextures = staged
hook.Add("ShutDown", "PH_SprayTextures", function()
    for id, item in pairs(staged) do
        file.Delete(item.path)
        staged[id] = nil
    end
end)
local disabled = GetConVar("cl_playerspraydisable")
local lifetime = GetConVar("r_spray_lifetime")
local downloads = GetConVar("cl_allowdownload")

-- Use the texture only. Native spray VMTs can ignore depth and the GMod
-- preview material may refer to a different file from the selected VTF.
local function logo(key, path)
    local mat = CreateMaterial("ph_spray_" .. key, "UnlitGeneric", {
        ["$basetexture"]=path, ["$vertexcolor"]="1", ["$vertexalpha"]="1",
        ["$translucent"]="1", ["$ignorez"]="0"
    })
    local texture = mat:GetTexture("$basetexture")
    if not texture or texture:IsError() then return end
    return mat, texture:GetNumAnimationFrames()
end

-- Source supplies the checksum and handles the download. A remote player
-- never supplies a file path or image data to Prop Hunt.
local function downloaded(id)
    if staged[id] then return staged[id].mat, staged[id].frames end
    local stem = "temp/" .. id
    if file.Exists("materials/" .. stem .. ".vtf", "GAME") then
        return logo(id, stem)
    end
    -- Before a native decal is used, Source may have only the .dat copy.
    local path = "download/user_custom/" .. id:sub(1,2) .. "/" .. id .. ".dat"
    local size = file.Size(path, "GAME")
    if not size or size < 64 or size > 524288 then return end
    local data = file.Read(path, "GAME")
    if not data or #data ~= size or data:sub(1,4) ~= "VTF\0" then return end
    if bit.tohex(bit.bswap(bit.bnot(tonumber(util.CRC(data))))) ~= id then return end
    -- Source reopens the .vtf while drawing. Retain one verified copy
    -- per texture until the client leaves the map.
    file.CreateDir("prop_hunt/sprays")
    local name = "prop_hunt/sprays/" .. id .. "_" .. math.floor(SysTime() * 1000)
    if file.Exists(name .. ".vtf", "DATA") or not file.Write(name .. ".vtf", data) then return end
    local mat, frames = logo(id, "../data/" .. name)
    if mat then
        staged[id] = {path=name .. ".vtf", mat=mat, frames=frames}
    else
        file.Delete(name .. ".vtf")
    end
    return mat, frames
end

local function playerLogo(pl)
    if not IsValid(pl) or not pl:IsPlayer() or (disabled and disabled:GetBool())
        or (lifetime and lifetime:GetInt() <= 0) then return end
    if pl ~= LocalPlayer() and downloads and not downloads:GetBool() then return end
    local info = personal[pl]
    if info and info.nextCheck > CurTime() then return info.mat, info.frames end
    local playerInfo = pl:GetPlayerInfo()
    local id = playerInfo and playerInfo.customfiles and playerInfo.customfiles[1]
    if type(id) ~= "string" or #id ~= 8 or not id:match("^%x+$") or id == "00000000" then
        personal[pl] = {nextCheck=CurTime()+1}
        return
    end
    id = id:lower()
    if not info or info.id ~= id then
        info = {id=id}
        personal[pl] = info
    end
    info.nextCheck = CurTime() + 1
    if not info.mat then
        info.mat, info.frames = downloaded(id)
        if not info.mat and pl == LocalPlayer() then
            local cvar = GetConVar("cl_logofile")
            local path = cvar and cvar:GetString():gsub("\\","/"):match("^materials/(vgui/logos/[%w_%- ]+)%.vtf$")
            if path then info.mat, info.frames = logo("local_" .. id, path) end
        end
    end
    return info.mat, info.frames
end

-- The shop preview and world trail use the same verified owner texture and
-- local download settings as wall sprays. Never substitute the viewer's logo.
function s.PersonalMaterial(owner, time)
    local mat, frames = playerLogo(owner)
    if mat and frames and frames > 1 then mat:SetInt("$frame", math.floor(time*10) % frames) end
    return mat
end

local function material(index, owner)
    local item = s.Catalog[index]
    if not item then return end
    if index == s.Personal then return playerLogo(owner or LocalPlayer()) end
    if item.material == nil then
        item.material = false
        -- Native PNGs (including spawnicons) use the same depth checks as server art.
        if item.custom or item.path:sub(-4) == ".png" then
            local mat = Material(item.path, "smooth")
            local texture = mat:GetTexture("$basetexture")
            if not mat:IsError() and mat:GetShader():lower() == "unlitgeneric"
                and bit.band(mat:GetInt("$flags") or 0, 32768) == 0 and texture and not texture:IsError() then
                item.material = mat
            end
        elseif file.Exists("materials/" .. item.path .. ".vtf", "GAME") then
            local mat, frames = logo(item.key, item.path)
            if mat then item.material, item.frames = mat, frames end
        end
        if item.material and not item.custom then
            local w, h = item.material:Width(), item.material:Height()
            if w > 0 and h > 0 then item.aspect = w / h end
        end
    end
    return item.material, item.frames
end

function s.Available(index, owner)
    return not not material(index, owner)
end

-- Multiplayer logos are mostly black. Keep their alpha over white for tinting.
-- Other artwork uses its original RGB so tinting preserves dark details.
local pending = {}
hook.Add("PostRender", "PH_SprayStencils", function()
    for item in pairs(pending) do
        pending[item] = nil
        local target = GetRenderTarget("ph_stencil_" .. item.key, 128, 128)
        render.PushRenderTarget(target)
        -- Clear the shared depth buffer only after the scene is finished.
        -- A stale depth test can discard the entire stencil.
        render.Clear(255,255,255,0,true,true)
        cam.Start2D()
        render.OverrideAlphaWriteEnable(true, true)
        render.OverrideBlend(true, BLEND_ZERO, BLEND_ONE, BLENDFUNC_ADD, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD)
        surface.SetDrawColor(255,255,255,255)
        surface.SetMaterial(item.material)
        surface.DrawTexturedRect(0,0,128,128)
        render.OverrideBlend(false)
        render.OverrideAlphaWriteEnable(false)
        cam.End2D()
        render.PopRenderTarget()
        item.stencil = logo("stencil_" .. item.key, target:GetName()) or item.material
    end
end)

-- A whole pixel on the 3D2D canvas can span several screen pixels up close.
-- DrawPoly preserves fractional positions. Reuse the corners for every draw.
local quad = {{u=0,v=0}, {u=1,v=0}, {u=1,v=1}, {u=0,v=1}}
local function drawQuad(x, y, side, rotation, aspect)
    -- Fit signs and graffiti inside the same square before rotating them.
    local w, h = side * 0.5, side * 0.5
    if aspect > 1 then h = h / aspect elseif aspect < 1 then w = w * aspect end
    local cosine, sine = 1, 0
    if rotation then cosine, sine = math.cos(rotation), math.sin(rotation) end
    local wx, wy = w * cosine, -w * sine
    local hx, hy = h * sine, h * cosine
    quad[1].x, quad[1].y = x - wx - hx, y - wy - hy
    quad[2].x, quad[2].y = x + wx - hx, y + wy - hy
    quad[3].x, quad[3].y = x + wx + hx, y + wy + hy
    quad[4].x, quad[4].y = x - wx + hx, y - wy + hy
    surface.DrawPoly(quad)
end

-- The placement trace checks one square. Leave space inside it for travel
-- and, for a full spin, for the diagonal at 45 degrees.
local function drawMotion(motion, x, y, size, t, aspect)
    local name = s.Motions[motion or s.DefaultMotion]
    local side, rotation = size
    if name == "Spin" then
        side = size * 0.70
        rotation = math.rad(60) * t
    elseif name == "Sway" then
        side = size * 0.84
        rotation = math.rad(10) * math.sin(t * 2.4)
    elseif name == "Bounce" then
        -- Ease through the landing while keeping a longer hang at the top.
        local wave = math.cos(t * 0.85 * 2 * math.pi)
        y = y + size * 0.1 * (wave - 0.35 * (1 - wave * wave))
        side = size * 0.80
    elseif name == "Slide" then
        x = x + size * 0.1 * math.sin(t * 2)
        side = size * 0.80
    elseif name == "Orbit" then
        x = x + size * 0.1 * math.cos(t * 2)
        y = y + size * 0.1 * math.sin(t * 2)
        side = size * 0.80
    elseif name == "Pulse" then
        side = size * (0.95 + 0.05 * math.cos(t * 3))
    end
    drawQuad(x, y, side, rotation, aspect)
end

function s.Draw(index, cx, cy, size, time, tint, owner, motion)
    -- A hidden wall design can still be installed for a separate shop trail.
    local item = s.Catalog[index]
    if not item or item.disabled or tint.a <= 0 then return end
    local mat, frames = material(index, owner)
    if not mat then return end
    -- Still stops movement of the artwork, not frames in an animated texture.
    if frames and frames > 1 then mat:SetInt("$frame", math.floor(time*10) % frames) end
    if item.stencilTint and tint.r+tint.g+tint.b < 765 then
        if item.stencil then mat = item.stencil else pending[item] = true end
    end
    surface.SetMaterial(mat)
    surface.SetDrawColor(tint.r, tint.g, tint.b, tint.a)
    drawMotion(motion, cx, cy, size, time, item.aspect or 1)
end
