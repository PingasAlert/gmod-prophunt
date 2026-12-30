-- Mounted add-ons and server downloads both use GMod's translation table.
-- A player who blocks downloads can still play using the Lua fallback.
-- Resolve this relative path while the gamemode is loading. A later lookup
-- from an addon hook or timer may run outside the gamemode include path.
local english = include("cl_english.lua")
local function original(key)
    return english[key]
end
GM.PHEnglish = original

local function lookup(key)
    local id = "prophunt." .. key
    local value = language.GetPhrase(id)
    if value and value ~= id and value ~= "" then return value end
    return original(key)
end
GM.PHFindText = lookup

-- Numbered fields let translators move a value. Substitute once so a player
-- name containing a percent sign or another field is always literal text.
local function translate(key, ...)
    local text = lookup(key) or key
    if select("#", ...) == 0 then return text end
    local args = {...}
    return (text:gsub("{(%d+)}", function(index)
        local value = args[tonumber(index)]
        if value ~= nil then return tostring(value) end
    end))
end
GM.PHText = translate

function GM.PHTeamName(id)
    if id == TEAM_HUNTERS then return translate("common.hunters") end
    if id == TEAM_PROPS then return translate("common.props") end
    if id == TEAM_SPECTATOR then return translate("common.spectators") end
    return team.GetName(id)
end

-- string.lower only handles ASCII in GMod. Match the extra letters used
-- by our catalogues without trying to decode arbitrary player input.
local upper = "ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÑÒÓÔÕÖØÙÚÛÜÝŸŒАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
local lower = "àáâãäåæçèéêëìíîïñòóôõöøùúûüýÿœабвгдеёжзийклмнопрстуфхцчшщъыьэюя"
local letters = {}
for i = 1, #upper, 2 do letters[upper:sub(i, i+1)] = lower:sub(i, i+1) end
function GM.PHLower(text)
    return (text:lower():gsub("ẞ", "ß"):gsub("[\195\197\208\209][\128-\191]", letters))
end

-- GMod reloads the phrase table on a language change. Rebuild persistent
-- client labels on the next tick. Never change the player's language.
cvars.AddChangeCallback("gmod_language", function()
    timer.Simple(0, function()
        local gm = GAMEMODE
        if not gm or gm.PHText ~= translate then return end
        gm:RefreshPropHuntHelp()
        gm.PHLanguageRevision = (gm.PHLanguageRevision or 0) + 1
        hook.Run("PHLanguageChanged")
    end)
end, "PH_Localization")
