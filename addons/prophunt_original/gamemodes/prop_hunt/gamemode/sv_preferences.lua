-- The server chooses the account from the sender. No client-provided ID or
-- shop record participates in these reads and writes.
local prefs = GM.PHPreferences
local key = "prop_hunt.menu.v1"
util.AddNetworkString("PH_MenuPrefsRequest")
util.AddNetworkString("PH_MenuPrefsState")
util.AddNetworkString("PH_MenuPrefsUpdate")
util.AddNetworkString("PH_MenuPrefsUnavailable")

local function account(pl)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return end
    local id = pl:SteamID64()
    if not id or #id ~= 17 or not id:match("^%d+$") or id == "00000000000000000" then return end
    local record = pl.PHMenuProfile
    if record and record.id == id then return record end
    local raw = pl:GetPData(key)
    local values = raw == nil and {} or prefs.Decode(raw)
    -- Never replace a damaged record with defaults.
    if not values then return end
    record = {id=id, values=values}
    pl.PHMenuProfile = record
    return record
end

-- The first spawn can precede the client's request for its menu settings.
function GM:GetPlayerMenuPreference(pl, field, fallback)
    local record = account(pl)
    -- A failed save leaves the persisted profile alone. Use the player's
    -- live userinfo for role changes until a new request succeeds.
    if record and record.ready ~= false and record.values[field] ~= nil then return record.values[field] end
    return fallback
end

local function unavailable(pl)
    net.Start("PH_MenuPrefsUnavailable")
    net.Send(pl)
end

net.Receive("PH_MenuPrefsRequest", function(bits, pl)
    if bits ~= 0 or not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() then return end
    local now = RealTime()
    if now < (pl.PHNextProfileRequest or 0) then return end
    pl.PHNextProfileRequest = now + 0.5
    local record = account(pl)
    if not record then return unavailable(pl) end
    local raw = "{}"
    if next(record.values) then raw = util.TableToJSON(record.values) end
    if not raw or #raw > prefs.maxBytes then
        record.ready = false
        return unavailable(pl)
    end
    record.ready = true
    net.Start("PH_MenuPrefsState")
    net.WriteString(raw)
    net.Send(pl)
end)

local function installed(gm, field, value)
    if field == "hunterModel" and value ~= "" then
        for _, item in ipairs(gm:GetHunterModels()) do
            if item.key == value then return true end
        end
        return false
    elseif field == "sprayDesign" then
        for _, item in ipairs(gm.PHSprays.Catalog) do
            if item.key == value then return true end
        end
        return false
    end
    return true
end

local function merge(gm, previous, changes)
    local values, dirty = {}, false
    for k,v in pairs(previous) do values[k] = v end
    for field,value in pairs(changes) do
        if field == "stars" then
            -- Explicit false keeps a stale cookie on another computer from
            -- resurrecting a star. Preserve other teams and unmounted packs.
            local stars = {}
            for name, enabled in pairs(previous.stars or {}) do stars[name] = enabled end
            for name, enabled in pairs(value) do
                if gm.PHTauntFiles[name] and stars[name] ~= enabled then
                    stars[name], dirty = enabled, true
                end
            end
            if next(stars) then values.stars = stars end
        elseif value ~= previous[field] and installed(gm,field,value) then
            values[field], dirty = value, true
        end
    end
    if dirty then return values end
end

net.Receive("PH_MenuPrefsUpdate", function(bits, pl)
    if bits < 24 or bits > (prefs.maxBytes+1)*8 or not IsValid(pl) then return end
    local record = pl.PHMenuProfile
    if not record or not record.ready or record.id ~= pl:SteamID64() then return end
    local now = RealTime()
    if not record.reset or now >= record.reset then record.reset,record.count = now+1,0 end
    if record.count >= 10 then return end
    record.count = record.count+1
    local raw = net.ReadString()
    if (#raw+1)*8 ~= bits then return end
    local changes = prefs.Decode(raw)
    if not changes then return end
    local values = merge(GAMEMODE, record.values, changes)
    if not values then return end
    local data = util.TableToJSON(values)
    if not data or #data > prefs.maxBytes or not pl:SetPData(key, data) then
        record.ready = false
        return unavailable(pl)
    end
    record.values = values
end)
