-- Mounted add-ons and server downloads both use GMod's translation table.
-- A player who blocks downloads can still play using the Lua fallback.
-- Resolve this relative path while the gamemode is loading. A later lookup
-- from an addon hook or timer may run outside the gamemode include path.
local english = include("cl_english.lua")
local function original(key)
    return english[key]
end
GM.PHEnglish = original

-- Source draws glyphs from left to right without shaping. Keep the files
-- in reading order and convert only translated templates, before inserting
-- player names, server strings and other arguments.
local function isHebrew(text)
    return text:find("\215[\144-\170]") ~= nil
end
GM.PHIsHebrew = isHebrew

-- Arabic presentation forms in isolated, final, initial and medial order.
-- A letter with no initial form cannot join the following letter.
local forms = {
    ["ء"]="ﺀ", ["آ"]="ﺁﺂ", ["أ"]="ﺃﺄ", ["ؤ"]="ﺅﺆ", ["إ"]="ﺇﺈ", ["ئ"]="ﺉﺊﺋﺌ",
    ["ا"]="ﺍﺎ", ["ب"]="ﺏﺐﺑﺒ", ["ة"]="ﺓﺔ", ["ت"]="ﺕﺖﺗﺘ", ["ث"]="ﺙﺚﺛﺜ", ["ج"]="ﺝﺞﺟﺠ",
    ["ح"]="ﺡﺢﺣﺤ", ["خ"]="ﺥﺦﺧﺨ", ["د"]="ﺩﺪ", ["ذ"]="ﺫﺬ", ["ر"]="ﺭﺮ", ["ز"]="ﺯﺰ",
    ["س"]="ﺱﺲﺳﺴ", ["ش"]="ﺵﺶﺷﺸ", ["ص"]="ﺹﺺﺻﺼ", ["ض"]="ﺽﺾﺿﻀ", ["ط"]="ﻁﻂﻃﻄ",
    ["ظ"]="ﻅﻆﻇﻈ", ["ع"]="ﻉﻊﻋﻌ", ["غ"]="ﻍﻎﻏﻐ", ["ـ"]="ــــ", ["ف"]="ﻑﻒﻓﻔ",
    ["ق"]="ﻕﻖﻗﻘ", ["ك"]="ﻙﻚﻛﻜ", ["ل"]="ﻝﻞﻟﻠ", ["م"]="ﻡﻢﻣﻤ", ["ن"]="ﻥﻦﻧﻨ",
    ["ه"]="ﻩﻪﻫﻬ", ["و"]="ﻭﻮ", ["ى"]="ﻯﻰ", ["ي"]="ﻱﻲﻳﻴ",
    ["ﻵ"]="ﻵﻶ", ["ﻷ"]="ﻷﻸ", ["ﻹ"]="ﻹﻺ", ["ﻻ"]="ﻻﻼ"
}
for key, run in pairs(forms) do
    local glyphs = {}
    for c in run:gmatch(utf8.charpattern) do glyphs[#glyphs+1] = c end
    forms[key] = glyphs
end

local function shapeArabic(line)
    -- Source draws detached vowel marks. Keep them in the logical catalogue.
    line = line:gsub("\217[\139-\146]", ""):gsub("لآ","ﻵ"):gsub("لأ","ﻷ"):gsub("لإ","ﻹ"):gsub("لا","ﻻ")
    local result, prior = {}, nil
    for c in line:gmatch(utf8.charpattern) do
        local glyphs = forms[c]
        local connect = prior and glyphs and glyphs[2]
        if connect then result[#result] = prior end
        local index = connect and 2 or 1
        result[#result+1] = glyphs and glyphs[index] or c
        prior = glyphs and glyphs[index+2]
    end
    return table.concat(result)
end

local function isRTL(text)
    return isHebrew(text) or text:find("[\216\217]") ~= nil or text:find("\239[\185-\187]") ~= nil
end
GM.PHIsRTL = isRTL
local mirror = {["("]=")", [")"]="(", ["["]="]", ["]"]="[", ["«"]="»", ["»"]="«"}
local function visualLine(line)
    if not isRTL(line) then return line end
    if line:find("[\216\217]") then line = shapeArabic(line) end
    local pieces, start = {}, 1
    local function flush(stop)
        if start >= stop then return end
        -- Keep Latin names, paths, percentages and numbered fields together.
        -- Sentence punctuation belongs on the outside of the run.
        local run = line:sub(start, stop-1)
        local left, body, right = run:match("^([ .,?:;]*)(.-)([ .,?!:;]*)$")
        pieces[#pieces+1] = right:reverse() .. body .. left:reverse()
    end
    for i, c in line:gmatch("()(" .. utf8.charpattern .. ")") do
        if isRTL(c) or c == "־" or mirror[c] then
            flush(i)
            pieces[#pieces+1] = mirror[c] or c
            start = i + #c
        end
    end
    flush(#line+1)
    for i = 1, math.floor(#pieces/2) do
        local j = #pieces-i+1
        pieces[i], pieces[j] = pieces[j], pieces[i]
    end
    return table.concat(pieces)
end

-- Source renders explicit viramas instead of forming conjuncts. Place
-- the short i sign before the pronounced consonant, keeping its nukta.
local shortI = "ि"
local function orderHindi(text)
    return (text:gsub("(\224\164[\149-\185])ि", "ि%1")
                :gsub("(\224\165[\152-\159])ि", "ि%1")
                :gsub("(\224\164[\149-\185]़)ि", "ि%1"))
end

local function visualText(text)
    if text:find(shortI, 1, true) then text = orderHindi(text) end
    if not isRTL(text) then return text end
    return (text:gsub("[^\n]+", visualLine))
end
GM.PHVisualText = visualText

local visual, logical = {}, {}
function GM.PHLogicalText(text)
    return logical[text] or text
end

local override, loadOverride, active
function GM.PHLanguageCode() return active end
local function lookup(key)
    local id = "prophunt." .. key
    local value
    if override then value = override[key] else value = language.GetPhrase(id) end
    if not value or value == id or value == "" then return original(key) end
    if not isRTL(value) and not value:find(shortI, 1, true) then return value end
    if not visual[value] then
        visual[value] = visualText(value)
        logical[visual[value]] = value
    end
    return visual[value]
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

-- Search English paths and translated names together. Fold both Turkish
-- forms of I and both Greek sigmas to the same keys, keeping accents.
local letters = {["İ"]="i", ["ı"]="i", ["ς"]="σ"}
local function alphabet(upper, lower)
    local nextLower = lower:gmatch(utf8.charpattern)
    for letter in upper:gmatch(utf8.charpattern) do letters[letter] = nextLower() end
end
alphabet("ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞŸŒẞ",
         "àáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿœß")
alphabet("ĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮĲĴĶĹĻĽĿŁ",
         "āăąćĉċčďđēĕėęěĝğġģĥħĩīĭįĳĵķĺļľŀł")
alphabet("ŃŅŇŊŌŎŐŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŹŻŽ",
         "ńņňŋōŏőŕŗřśŝşšţťŧũūŭůűųŵŷźżž")
alphabet("ƠƯẠẢẤẦẨẪẬẮẰẲẴẶẸẺẼẾỀỂỄỆỈỊỌỎỐỒỔỖỘỚỜỞỠỢỤỦỨỪỬỮỰỲỴỶỸ",
         "ơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ")
alphabet("ΆΈΉΊΌΎΏΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩΪΫ",
         "άέήίόύώαβγδεζηθικλμνξοπρστυφχψωϊϋ")
alphabet("ЀЁЄІЇЍҐАБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ",
         "ѐёєіїѝґабвгдежзийклмнопрстуфхцчшщъыьэюя")
alphabet("ＡＢＣＤＥＦＧＨＩＪＫＬＭＮＯＰＱＲＳＴＵＶＷＸＹＺ",
         "ａｂｃｄｅｆｇｈｉｊｋｌｍｎｏｐｑｒｓｔｕｖｗｘｙｚ")

function GM.PHLower(text)
    text = text:lower():gsub("\217[\139-\146]", "")
    if not text:find("[\194-\239]") then return text end
    -- Only replace known two- and three-byte sequences. Player input can
    -- contain incomplete UTF-8, so never feed it to a decoder.
    return (text:gsub("[\194-\223][\128-\191]", letters)
                :gsub("[\224-\239][\128-\191][\128-\191]", letters))
end

-- A zero-delay timer can fire before the next frame or stall while the
-- game menu is open. Read the final choice in the next client Think, once
-- GMod has replaced the phrase table and before the panels are painted.
local pending = "PH_ApplyLanguage"
local function refresh()
    hook.Add("Think", pending, function()
        hook.Remove("Think", pending)
        local gm = GAMEMODE
        if not gm or gm.PHText ~= translate then return end
        if loadOverride then override, active = loadOverride() end
        visual, logical = {}, {}
        gm:RefreshPropHuntHelp()
        gm.PHLanguageRevision = (gm.PHLanguageRevision or 0) + 1
        hook.Run("PHLanguageChanged")
    end)
end
GM.PHRefreshLanguage = refresh

function GM.PHInstallLanguageLoader(load)
    loadOverride = load
    override, active = load()
end

cvars.AddChangeCallback("gmod_language", function()
    if not override then refresh() end
end, "PH_Localization")
