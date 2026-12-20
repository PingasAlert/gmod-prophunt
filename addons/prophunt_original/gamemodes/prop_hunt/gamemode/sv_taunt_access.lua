-- Access is shared across maps. Clients review a fixed catalog and send only
-- a revision and one three-bit selection per row. They never choose file paths.
local path = "prop_hunt/taunt_access.json"
local backup = "prop_hunt/taunt_access_previous.json"
local limit = 256 * 1024
local hunters, props, automatic, all = 1, 2, 4, 7
local function log(text) print("[PH Taunts] " .. text) end

local function contents()
    if not file.Exists(path, "DATA") then return false end
    return file.Read(path, "DATA")
end

local function decode(raw)
    if raw == false then return {} end
    if not raw or #raw > limit then return end
    if not raw:match("^%s*{") then return end
    local values = util.JSONToTable(raw)
    if type(values) ~= "table" then return end
    local result = {}
    for fileName, mask in pairs(values) do
        if type(fileName) ~= "string" or type(mask) ~= "number" or mask % 1 ~= 0
            or mask < 0 or mask > all then return end
        local key = fileName:lower()
        local ext = key:sub(-4)
        if result[key] or #key > 244 or key:find("..", 1, true) or key:find("[%c\\]")
            or key:sub(1, 1) == "/" or not (ext == ".ogg" or ext == ".wav" or ext == ".mp3") then return end
        result[key] = mask
    end
    return result
end

local function write(raw, previous)
    if raw == previous then return true end
    file.CreateDir("prop_hunt")
    if previous then
        file.Write(backup, previous)
        if file.Read(backup, "DATA") ~= previous then return false end
    end
    file.Write(path, raw)
    return file.Read(path, "DATA") == raw
end

-- Preserve the identity of unchanged lists. Manual offers and automatic
-- shuffles can then stay valid when only another column has changed.
local function selectSounds(catalog, masks, flag, prior)
    local list, changed = {}, false
    for i, sound in ipairs(catalog) do
        if math.floor(masks[i] / flag) % 2 == 1 then
            list[#list + 1] = sound
            if not prior or prior[#list] ~= sound then changed = true end
        end
    end
    if not changed and prior and #prior == #list then return prior end
    return list
end

util.AddNetworkString("PH_TauntReset")
util.AddNetworkString("PH_TauntAccessOpen")
util.AddNetworkString("PH_TauntAccessSave")
util.AddNetworkString("PH_TauntAccessResult")

return function(catalog)
    local access, keys, masks = {}, {}, {}
    local revision = math.random(1, 2147483646)
    local source, rules
    for i, sound in ipairs(catalog) do
        keys[i] = sound.path:sub(#"phe_taunts/" + 1):lower()
    end

    -- Fretta assigns the team IDs in CreateTeams, after this file loads.
    function access.manual(teamID)
        if teamID == TEAM_HUNTERS then return access.hunters end
        if teamID == TEAM_PROPS then return access.props end
    end

    local function install(raw, values)
        source, rules = raw, values
        revision = (revision + 1) % 4294967296
        for i, key in ipairs(keys) do masks[i] = values and (values[key] or all) or 0 end
        local oldHunters, oldProps = access.hunters, access.props
        access.hunters = selectSounds(catalog, masks, hunters, oldHunters)
        access.props = selectSounds(catalog, masks, props, oldProps)
        access.auto = selectSounds(catalog, masks, automatic, access.auto)
        if oldHunters and (oldHunters ~= access.hunters or oldProps ~= access.props) then
            for _, pl in ipairs(player.GetHumans()) do
                local offer = pl.PHTauntOffer
                if offer and offer.catalog ~= access.manual(offer.team) then
                    pl.PHTauntOffer = nil
                    pl.PHNextTauntOpen = nil
                    net.Start("PH_TauntReset")
                    net.WriteUInt(offer.token, 16)
                    net.Send(pl)
                end
            end
        end
        log(("%d sounds, %d Hunter, %d Prop, %d automatic."):format(
            #catalog, #access.hunters, #access.props, #access.auto))
    end

    local function reload()
        local raw = contents()
        local values = decode(raw)
        if not values then
            log("Invalid " .. path .. ". " .. (rules and "Keeping previous access." or "Taunts disabled."))
            if rules then return end
        end
        install(raw, values)
    end
    reload()
    concommand.Add("ph_taunt_access_reload", function(pl)
        if not IsValid(pl) then reload() end
    end)

    local function allowed(pl, action)
        if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return false end
        if not pl:IsSuperAdmin() and not pl:IsListenServerHost() then return false end
        local now = RealTime()
        if now < (pl[action] or 0) then return false end
        pl[action] = now + 0.5
        return true
    end

    local function reply(pl, id, ok, message)
        net.Start("PH_TauntAccessResult")
        net.WriteUInt(id, 32)
        net.WriteBool(ok)
        net.WriteString(message)
        net.WriteUInt(revision, 32)
        net.WriteUInt(#catalog, 10)
        for i, sound in ipairs(catalog) do
            net.WriteString(sound.path)
            net.WriteUInt(masks[i], 3)
        end
        net.Send(pl)
    end

    local checkFile = "Check taunt_access.json and run ph_taunt_access_reload on the server."
    net.Receive("PH_TauntAccessOpen", function(bits, pl)
        if bits ~= 32 or not allowed(pl, "PHNextAccessOpen") then return end
        reply(pl, net.ReadUInt(32), rules ~= nil, rules and "" or checkFile)
    end)
    net.Receive("PH_TauntAccessSave", function(bits, pl)
        if bits < 74 or not allowed(pl, "PHNextAccessSave") then return end
        local id, version, count = net.ReadUInt(32), net.ReadUInt(32), net.ReadUInt(10)
        if bits ~= 74 + 3 * count then return end
        if version ~= revision or count ~= #catalog then
            return reply(pl, id, false, "Taunt access changed. Review the latest settings.")
        end
        if not rules or contents() ~= source then return reply(pl, id, false, checkFile) end

        -- Keep entries for temporarily unmounted packs. All-enabled is the default.
        local nextRules, changed = table.Copy(rules), false
        for i, key in ipairs(keys) do
            local value = net.ReadUInt(3)
            if value ~= masks[i] then changed = true end
            if value == all then nextRules[key] = nil else nextRules[key] = value end
        end
        if not changed then return reply(pl, id, true, "No changes to save.") end
        local raw = next(nextRules) and util.TableToJSON(nextRules, true) or "{}"
        if not raw or #raw > limit or not write(raw, source) then
            return reply(pl, id, false, "Could not save taunt access. Check the server files.")
        end
        install(raw, nextRules)
        log("User " .. pl:UserID() .. " saved taunt access.")
        reply(pl, id, true, "Taunt access saved for all maps.")
    end)
    return access
end
