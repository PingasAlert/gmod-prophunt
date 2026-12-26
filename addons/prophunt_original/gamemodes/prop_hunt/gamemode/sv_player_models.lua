-- Only registered server models can be selected. The same catalog serves both
-- roles, so a model must work as a standing, damageable ph_prop as well.
local original = {"combine", "combineprison", "combineelite", "police"}
local required = {
    "Head1", "Pelvis", "Spine2", "Spine4", "L_Thigh", "R_Thigh", "L_Calf", "R_Calf", "L_Foot", "R_Foot",
    "L_UpperArm", "R_UpperArm", "L_Forearm", "R_Forearm", "L_Hand", "R_Hand"
}
local limit, batch = 1024, 100
local catalog, paths, random

local function validKey(key)
    return type(key) == "string" and #key <= 127 and key:find("%S")
        and not key:find('[%c/\\";]') and not key:lower():find("%.mdl$")
end

local function modelPath(path)
    if type(path) ~= "string" or #path > 240 then return end
    path = path:gsub("\\", "/")
    local lower = path:lower()
    if lower:match("^models/.+%.mdl$") and lower ~= "models/error.mdl"
        and not lower:find('[%c:*?"<>|;]') and not lower:find("//", 1, true)
        and not lower:find("..", 1, true) and not lower:find("/./", 1, true) then return path end
end

local function compatible(probe, path)
    if not file.Exists(path, "GAME") or not util.IsValidModel(path) then return false end
    probe:SetModel(path)
    local idle = probe:LookupSequence("idle_all_01")
    if not idle or idle < 0 then return false end
    local low, high = probe:GetModelBounds()
    if not low or not high then return false end
    local w, d, h = high.x-low.x, high.y-low.y, high.z-low.z
    if not (w >= 8 and w <= 96 and d >= 8 and d <= 96 and h >= 55 and h <= 100
        and low.z >= -24 and low.z <= 12) then return false end

    local count = probe:GetHitBoxCount(0)
    if not count or count < 8 or count > 64 then return false end
    local hits = {}
    for i = 0, count-1 do
        local bone = probe:GetHitBoxBone(i, 0)
        local a, b = probe:GetHitBoxBounds(i, 0)
        if not bone or not a or not b then return false end
        local x, y, z = b.x-a.x, b.y-a.y, b.z-a.z
        if not (x > 0 and y > 0 and z > 0 and x <= 40 and y <= 40 and z <= 40) then return false end
        if math.min(x,y,z) >= 2 then hits[bone] = true end
    end
    for _, name in ipairs(required) do
        local bone = probe:LookupBone("ValveBiped.Bip01_" .. name)
        if not bone or bone < 0 then return false end
        if (name == "Head1" or name == "Pelvis" or name == "L_Calf" or name == "R_Calf"
            or name == "L_Forearm" or name == "R_Forearm")
            and not hits[bone] then return false end
    end
    return true
end

local function alphabetical(a, b)
    if a:lower() == b:lower() then return a < b end
    return a:lower() < b:lower()
end

-- Reuse one unspawned probe and check each path once per map. Bound the
-- number of models that can enter the engine's precache through this menu.
function GM:GetHunterModels()
    if catalog then return catalog end
    local registered, names = player_manager.AllValidModels(), {}
    for key in pairs(registered) do
        if validKey(key) then names[#names+1] = key end
    end
    table.sort(names, alphabetical)
    local probe = ents.Create("prop_dynamic")
    if not IsValid(probe) then return {} end
    catalog, paths, random = {}, {}, {}
    local checked, attempts = {}, 0
    local function add(key)
        if paths[key] or #catalog >= limit then return end
        local path = modelPath(registered[key])
        if not path then return end
        if checked[path] == nil then
            if attempts >= limit then return end
            attempts = attempts + 1
            checked[path] = compatible(probe, path)
        end
        if checked[path] then
            paths[key] = path
            catalog[#catalog+1] = {key=key, path=path}
        end
    end
    for _, key in ipairs(original) do
        add(key)
        if paths[key] then random[#random+1] = paths[key] end
    end
    for _, key in ipairs(names) do add(key) end
    probe:Remove()
    table.sort(catalog, function(a,b) return alphabetical(a.key,b.key) end)
    return catalog
end
hook.Add("InitPostEntity", "PH_PlayerModels", function() GAMEMODE:GetHunterModels() end)

-- Both the saved key and the userinfo fallback must pass the same rig checks.
local function selectedModel(gm, pl)
    gm:GetHunterModels()
    if not gm:FeatureEnabled("models") then return end
    local key = gm:GetPlayerMenuPreference(pl, "hunterModel", pl:GetInfo("ph_hunter_model"))
    return paths and paths[key]
end

function GM:ChooseHunterModel(pl)
    local chosen = selectedModel(self, pl)
    if not chosen then
        chosen = random and #random > 0 and random[math.random(#random)] or "models/player/combine_soldier.mdl"
    end
    pl.PHLastHunterModel = chosen
    return chosen
end

function GM:ChooseDefaultPropModel(pl)
    if not self:FeatureEnabled("models") then return "models/player/kleiner.mdl" end
    local localChoice = pl:GetInfoNum("ph_prop_use_hunter_model", 0) == 1
    if not self:GetPlayerMenuPreference(pl, "propUseHunter", localChoice) then return "models/player/kleiner.mdl" end
    return selectedModel(self, pl) or pl.PHLastHunterModel or self:ChooseHunterModel(pl)
end

util.AddNetworkString("PH_RequestModels")
util.AddNetworkString("PH_PlayerModels")
util.AddNetworkString("PH_OpenModels")
local function send(pl, list, first)
    if not GAMEMODE:FeatureEnabled("models") then return end
    local last = math.min(first + batch - 1, #list)
    net.Start("PH_PlayerModels")
    net.WriteBool(first == 1)
    net.WriteBool(last == #list)
    net.WriteUInt(last-first+1, 8)
    for i = first, last do
        net.WriteString(list[i].key)
        net.WriteString(list[i].path)
    end
    net.Send(pl)
    if last < #list then
        local request = pl.PHNextModels
        timer.Simple(0.08, function()
            if IsValid(pl) and pl.PHNextModels == request then send(pl, list, last+1) end
        end)
    end
end

net.Receive("PH_RequestModels", function(bits, pl)
    if bits ~= 0 or not IsValid(pl) or pl:IsBot() or not GAMEMODE:FeatureEnabled("models")
        or CurTime() < (pl.PHNextModels or 0) then return end
    pl.PHNextModels = CurTime()+1
    send(pl, GAMEMODE:GetHunterModels(), 1)
end)
hook.Add("PlayerSay", "PH_PlayerModels", function(pl, text)
    if text:lower():Trim() ~= "!models" then return end
    if not pl:IsBot() and CurTime() >= (pl.PHNextModelsOpen or 0) then
        pl.PHNextModelsOpen = CurTime()+1
        if not GAMEMODE:FeatureEnabled("models") then
            pl:ChatPrint("Player model selection is disabled.")
            return ""
        end
        net.Start("PH_OpenModels")
        net.Send(pl)
    end
    return ""
end)
