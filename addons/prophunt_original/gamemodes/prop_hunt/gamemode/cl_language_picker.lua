-- Prop Hunt can use a catalogue that the game itself doesn't offer.
-- Store this locally like menu sounds, never on the server or in gmod_language.
local gm = GM
local choices = {
    {"auto", "Follow GMod"}, {"en", "English"}, {"ar", "العربية (Arabic)"}, {"hi", "हिन्दी (Hindi)"},
    {"bg", "Български"}, {"cs", "Čeština"}, {"da", "Dansk"}, {"de", "Deutsch"},
    {"el", "Ελληνικά"}, {"en-pt", "Pirate English"}, {"es-es", "Español"}, {"et", "Eesti"},
    {"fi", "Suomi"}, {"fr", "Français"}, {"he", "עברית"}, {"hr", "Hrvatski"},
    {"hu", "Magyar"}, {"it", "Italiano"}, {"ja", "日本語"}, {"ko", "한국어"},
    {"lt", "Lietuvių"}, {"nl", "Nederlands"}, {"no", "Norsk"}, {"pl", "Polski"},
    {"pt-br", "Português (Brasil)"}, {"pt-pt", "Português (Portugal)"}, {"ru", "Русский"},
    {"sk", "Slovenčina"}, {"sv-se", "Svenska"}, {"th", "ไทย"}, {"tr", "Türkçe"},
    {"uk", "Українська"}, {"vi", "Tiếng Việt"}, {"zh-cn", "简体中文"}, {"zh-tw", "繁體中文"}
}
local supported = {}
for _, entry in ipairs(choices) do supported[entry[1]] = true end

local function validate(value)
    local code = string.lower(value or "")
    return supported[code] and code or "auto"
end

local key = "ph_language"
local preference = CreateClientConVar(key, "auto", false, false,
    "Language for Prop Hunt only. Use auto to follow Garry's Mod, ar for Arabic or hi for Hindi.")
local saved = cookie.GetString(key)
if saved then preference:SetString(validate(saved)) end

local selected

local function load()
    selected = validate(preference:GetString())
    if selected == "auto" then return nil, GetConVar("gmod_language"):GetString():lower() end
    if selected == "en" then return {}, selected end -- Use the embedded English fallback.

    -- Only the current override stays in memory. Never register its phrases
    -- globally, even on clients with an incomplete set of server downloads.
    local phrases = {}
    local dir = "resource/localization/" .. selected .. "/"
    for _, name in ipairs(file.Find(dir .. "prophunt_*.properties", "GAME")) do
        local body = file.Read(dir .. name, "GAME") or ""
        for line in body:gmatch("[^\r\n]+") do
            local id, value = line:match("^prophunt%.([a-z0-9_.]+)=(.+)$")
            if id then phrases[id] = value:gsub("\\:", ":"):gsub("\\n", "\n") end
        end
    end
    return phrases, selected
end

gm.PHInstallLanguageLoader(load)
cvars.AddChangeCallback(key, function(_, _, value)
    cookie.Set(key, validate(value))
    gm.PHRefreshLanguage()
end, "PH_LanguagePicker")

function gm:CreatePHLanguagePicker(parent)
    local picker = self.PHDerma.Control("DComboBox", parent)
    picker:SetSortItems(false)
    local hindi
    for _, entry in ipairs(choices) do
        local code, label = entry[1], entry[2]
        local index = picker:AddChoice(gm.PHVisualText(label), code, code == selected,
            code == selected and "icon16/accept.png" or nil)
        if code == "hi" then hindi = index end
    end
    function picker:OnMenuOpened(menu)
        local option = menu:GetChild(hindi)
        if IsValid(option) then option:SetFont(gm.PHFont("DermaDefault", "hi")) end
    end
    function picker:OnSelect(_, _, code)
        if supported[code] then preference:SetString(code) end
    end
    return picker
end
