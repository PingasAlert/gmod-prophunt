-- Lua 5.4. Two clients on the same server can have different mounted resources.
local addon = "addons/prophunt_original/"
local root = addon .. "gamemodes/prop_hunt/gamemode/"
local localize = dofile("tests/support/localization.lua")
local function client(phrases)
    local gm = {PHDerma={}}
    local env = setmetatable({
        GM=gm, GAMEMODE=gm, CLIENT=true,
        TEAM_HUNTERS=1, TEAM_PROPS=2, TEAM_SPECTATOR=1002,
        team={GetName=function(id) return "Team " .. id end},
        net={Receive=function() end}, hook={Add=function() end}, timer={}
    }, {__index=_G})
    localize(env, phrases)
    return env, gm
end

local mounted = {}
local env, gm = client(mounted)
local _, offline = client()
local T = gm.PHText
local function mount(lang, file)
    local path = addon .. "resource/localization/" .. lang .. "/prophunt_" .. file .. ".properties"
    for line in io.lines(path) do
        local id, value = line:match("^(prophunt%.[^=]+)=(.*)$")
        if id then mounted[id] = value:gsub("\\:", ":"):gsub("\\n", "\n") end
    end
end

-- Hebrew is stored in reading order. Display order leaves inserted values intact.
mount("he", "common")
mount("he", "picker")
assert(gm.PHIsHebrew(T("common.props")) and not gm.PHIsHebrew("English"))
assert(T("common.props") == "םיצפח")
assert(T("picker.stats") == "תיברמ תואירב\nרמוח\nלקשמ")
assert(gm.PHLogicalText(T("picker.prop.chair_2")) == "כיסא 2")
assert(gm.PHVisualText("משחקים ב־Prop Hunt (גרסה 2).") == ".(2 הסרג) Prop Hunt־ב םיקחשמ")
assert(gm.PHVisualText("לחץ [R]") == "[R] ץחל")
assert(gm.PHVisualText("כתוב !rtd") == "!rtd בותכ")
mounted["prophunt.test.rtl"] = "{1} קיבל {2} GPoints."
assert(T("test.rtl", "Alex 100% {2}", 42) == ".42 GPoints לביק Alex 100% {2}")
for k in pairs(mounted) do mounted[k] = nil end
-- A partial download should only fall back for the missing phrases.
mount("es-es", "common")
assert(gm.PHTeamName(1) == "Cazadores" and gm.PHTeamName(2) == "Objetos")
assert(gm.PHTeamName(1002) == "Espectadores" and gm.PHTeamName(42) == "Team 42")
assert(offline.PHTeamName(1) == "Hunters" and gm.PHEnglish("common.close") == "Close")
assert(T("picker.stats") == "Max health\nMaterial\nWeight")
mounted["prophunt.common.close"] = ""
assert(T("common.close") == "Close")
assert(gm.PHFindText("items.name.unknown") == nil and T("unknown") == "unknown")

-- Never treat a nickname or translated percent sign as a formatting instruction.
mounted["prophunt.round.players"] = "{2} (100%) {1} / {2}"
assert(T("round.players", "%0 %s {2} 🎲", 0) == "0 (100%) %0 %s {2} 🎲 / 0")
assert(T("round.players", nil, 3) == "3 (100%) {1} / 3")
assert(offline.PHText("round.players", "A{2}", 7) == "A{2} (7 Players)")

-- The callback runs before the engine finishes reloading its table. Only
-- rebuild after that tick, and ignore callbacks for a replaced gamemode.
local pending, refreshed, updates = nil, nil, 0
local add, remove = env.hook.Add, env.hook.Remove
function env.hook.Add(event, id, callback)
    assert(event == "Think" and id == "PH_ApplyLanguage")
    pending = callback
end
function env.hook.Remove(event, id)
    assert(event == "Think" and id == "PH_ApplyLanguage")
    pending = nil
end
function gm:RefreshPropHuntHelp() refreshed = self.PHTeamName(1) end
function env.hook.Run(event)
    updates = updates + 1
    assert(event == "PHLanguageChanged" and gm.PHLanguageRevision == updates)
end
env.changeLanguage("gmod_language", "es-es", "ru")
assert(not refreshed and updates == 0)
mount("ru", "common")
pending()
assert(refreshed == "Охотники" and updates == 1 and offline.PHTeamName(1) == "Hunters")
env.changeLanguage("gmod_language", "ru", "fr")
mount("fr", "common")
pending()
assert(refreshed == "Chasseurs" and updates == 2)
env.changeLanguage("gmod_language", "fr", "en")
env.GAMEMODE = offline
pending()
assert(updates == 2 and not offline.PHLanguageRevision)
env.GAMEMODE = gm
env.hook.Add, env.hook.Remove = add, remove

assert(gm.PHLower("ÉTÉ ŒUF ÇA ÜBER GROẞ ÑANDÚ AÇÃO ЁЖ ЯЩИК 🎲") ==
    "été œuf ça über groß ñandú ação ёж ящик 🎲")
assert(gm.PHLower("ŁÓDŹ ŽLUŤOUČKÝ KÔŇ ŐRÜLT ĄŽUOLAS ĐAK ØL") ==
    "łódź žluťoučký kôň őrült ąžuolas đak øl")
assert(gm.PHLower("ҐАНОК ЇЖАК ЄНОТ СТІЛ КЪЩА") == "ґанок їжак єнот стіл къща")
assert(gm.PHLower("ĐIỆN THOẠI TƯỜNG GỖ MŨ BẢO HIỂM") == "điện thoại tường gỗ mũ bảo hiểm")
assert(gm.PHLower("ΚΥΝΗΓΌΣ") == gm.PHLower("κυνηγός"))
assert(gm.PHLower("IŞIK İÇİN") == gm.PHLower("ışık için"))
assert(gm.PHLower("模型 道具 ＢＯＸ 상자 กล่อง קופסה") == "模型 道具 ｂｏｘ 상자 กล่อง קופסה")
assert(gm.PHLower("MODELS/Chair.MDL") == "models/chair.mdl")
assert(gm.PHLower("\255A\195É\128Ệ\225\187") == "\255a\195é\128ệ\225\187")

-- Cross-check dynamically assembled translation IDs against the actual stock
-- data. A renamed English item or a reordered roll must not show stale copy.
for _, file in ipairs({"sh_dice", "cl_dice", "sh_shop", "sh_taunt_acts", "sh_sprays"}) do
    assert(loadfile(root .. file .. ".lua", "t", env))()
end
local function check(key, value)
    assert(gm.PHEnglish(key) == value, key .. " does not match " .. tostring(value))
end
for i, effect in ipairs(gm.PHDice.effects) do
    check("rolls.name." .. i, effect.name)
    check("rolls.detail." .. i, effect.description)
end
mount("de", "rolls")
local first = gm.PHDice.effects[1]
assert(gm.PHDiceName(first) == "Flinke Füße" and first.name == "Quick Feet")
assert(gm.PHDiceName({name="Host roll"}) == "Host roll")
mount("pt-br", "rolls")
assert(gm.PHDiceName(first) == "Pés ligeiros")
for _, category in ipairs(gm.PHShop.categories) do
    check("shop." .. category.slot, category.name)
    for _, item in ipairs(category.items) do
        if item.slot ~= "tag" then check("items.name." .. item.id, item.name) end
        if item.hint then check("items.hint." .. item.id, item.hint) end
    end
end
for _, act in ipairs(gm.PHTauntActs) do check("picker.act." .. act.verb, act.name) end
for _, entry in ipairs(gm.PHSprays.Catalog) do
    check("picker.art." .. entry.key, entry.name)
    if entry.shortName then check("picker.brief." .. entry.key, entry.shortName) end
end
for _, name in ipairs(gm.PHSprays.Motions) do check("picker.motion." .. name:lower(), name) end

-- Read the complete curated list before map, mount and hull filtering. The
-- client needs the original server text to distinguish host-written lore.
local file = assert(io.open(root .. "sv_selector_catalog.lua"))
local source = file:read("a") .. "\nreturn propModels, customDetails, fallback"
file:close()
local lore = dofile(root .. "sv_selector_lore.lua")
local server = setmetatable({
    GM={}, hook={Add=function() end},
    include=function(path) assert(path == "sv_selector_lore.lua") return lore end
}, {__index=_G})
local models, hints, fallback = assert(load(source, "@sv_selector_catalog.lua", "t", server))()
for _, row in ipairs(models) do
    check("picker.prop." .. row.name:lower():gsub(" ", "_"), row.name)
    for part in row.material:gmatch("[^/]+") do check("picker.material." .. part:lower(), part) end
    local folder, stem = row.model:match("^(.*)/([^/]+)%.mdl$")
    local key = row.model:match("^models/(.+)%.mdl$"):gsub("/", ".")
    check("lore." .. key, assert(lore[folder][stem]))
end
for word, text in pairs(hints) do check("lore.generated." .. word, text) end
for id, text in ipairs(fallback) do check("lore.generated." .. id, text) end
for folder, rows in pairs(lore) do
    for stem, text in pairs(rows) do
        local slug = (folder .. "/" .. stem):sub(8):gsub("/", "."):gsub("-", "_")
        local key = (gm.PHEnglish("lore." .. slug) and "lore." or "stories.") .. slug
        check(key, text)
    end
end

-- Exercise the actual wire format, recipient selection and client renderer.
local player = {IsBot=function() return false end, Alive=function() return true end,
    Nick=function() return "100% {2}" end}
local message, receiver, recipient, chat, hud, drawn
local now = 0
env.unpack, env.color_white, env.IsValid = table.unpack, "white", function(pl) return pl == player end
env.CurTime, env.LocalPlayer = function() return now end, function() return player end
env.ScrW, env.ScrH = function() return 800 end, function() return 600 end
env.draw = {SimpleTextOutlined=function(text) drawn = text end}
env.team.GetColor = function(id) return id end
env.chat = {AddText=function(...) chat = {...} end, PlaySound=function() end}
function env.hook.Add(event, _, callback) assert(event == "HUDPaint") hud = callback end
function env.hook.Remove(event) assert(event == "HUDPaint") hud = nil end
function env.net.Receive(id, fn) assert(id == "PH_Notice") receiver = fn end
function env.net.ReadString() return table.remove(message, 1) end
function env.net.ReadUInt(bits) assert(bits == 2) return table.remove(message, 1) end
assert(loadfile(root .. "cl_notices.lua", "t", env))()
local net = {}
function net.Start(id) assert(id == "PH_Notice") message = {} end
function net.WriteString(s) assert(type(s) == "string") message[#message+1] = s end
function net.WriteUInt(n, bits) assert(bits == 2) message[#message+1] = n end
function net.Send(target)
    recipient = target
    receiver()
    assert(#message == 0)
end
function net.Broadcast() net.Send("all") end
server.net, server.GAMEMODE = net, server.GM
server.util = {AddNetworkString=function(id) assert(id == "PH_Notice") end}
assert(loadfile(root .. "sv_notices.lua", "t", server))()
local notify = server.GM.PHNotice
mounted["prophunt.notices.map_needed"] = "{2} votes pour {1}"
notify(nil, "notices.map_needed", player:Nick(), 3)
assert(recipient == "all" and chat[2] == "3 votes pour 100% {2}")
notify(player, "notices.unstuck_done")
assert(recipient == player and chat[2] == "You're unstuck.")
recipient = nil
notify({IsBot=function() return true end}, "notices.map_soon")
assert(recipient == nil)
assert(not pcall(notify, nil, "notices.map_needed", 1, 2, 3, 4))

-- Built-in denials should use the recipient's language. A custom server
-- message with a similar prefix must remain untouched.
mount("fr", "notices")
local reason = "You can't copy that object."
for key, text in pairs(dofile(root .. "cl_english.lua")) do
    if key:match("^notices%.prop_") then
        server.GM.PHPropNotice(player, text)
        assert(recipient == player and chat[2] == mounted["prophunt." .. key], key)
    end
end
recipient = nil
function player:ChatPrint(text) self.custom = text end
server.GM.PHPropNotice(player, reason .. " 100% {1}")
assert(not recipient and player.custom == reason .. " 100% {1}")

-- Translate stock roll names and details, including the alternate result
-- when health cannot change. Leave names and details from server pairs alone.
mount("fr", "rolls")
notify(player, "notices.rolled", "rolls.name.1", 12, "rolls.detail.1")
assert(recipient == player and chat[2] == T("notices.rolled", gm.PHDiceName(first), 12, T("rolls.detail.1")))
notify(player, "notices.rolled_hp", "rolls.name.9", 34)
assert(chat[2] == T("notices.rolled_hp", T("rolls.name.9"), 34))
notify(player, "notices.rolled_faster", "rolls.name.9", 12, 15)
assert(chat[2] == T("notices.rolled_faster", T("rolls.name.9"), 12, 15))
notify(player, "notices.rolled", "Quick Run", 12, "Walk and run 5% faster.")
assert(chat[2] == T("notices.rolled", "Quick Run", 12, "Walk and run 5% faster."))
notify(nil, "notices.map_needed", "rolls.name.1", 2)
assert(chat[2] == T("notices.map_needed", "rolls.name.1", 2))

-- Reorder the colored name and team without reinterpreting nicknames.
mounted["prophunt.notices.joined"] = "{2} + {1}"
gm:TeamChangeNotification(player, 2, 1)
assert(chat[1] == 1 and chat[2] == "Chasseurs" and chat[3] == "white" and chat[4] == " + ")
assert(chat[5] == 2 and chat[6] == player:Nick() and #chat == 6)

-- Quick toggles replace the previous HUD confirmation and reset its expiry.
notify(player, "notices.locked")
hud()
assert(drawn == mounted["prophunt.notices.locked"])
now = 1
notify(player, "notices.unlocked")
now = 2
hud()
assert(drawn == mounted["prophunt.notices.unlocked"])
now = 3
hud()
assert(not hud)
print("Localization, live switching, stock content and notices passed.")
