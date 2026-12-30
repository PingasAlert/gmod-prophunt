-- Copy to lua/autorun on a disposable server. The joining client's console
-- reports native GMod results without changing any settings or opening UI.
if SERVER then
    if game.IsDedicated() and GetConVar("ip"):GetString() == "127.0.0.3"
        and GetConVar("hostport"):GetInt() == 27247 then AddCSLuaFile() end
    return
end

local function read(code)
    local folder = "resource/localization/" .. code .. "/"
    local values = {}
    for _, name in ipairs(file.Find(folder .. "prophunt_*.properties", "GAME")) do
        local body = assert(file.Read(folder .. name, "GAME"))
        for key, text in body:gmatch("prophunt%.([a-z0-9_.]+)=([^\r\n]+)") do
            assert(not values[key], "duplicate " .. key)
            values[key] = text:gsub("\\:", ":"):gsub("\\n", "\n")
        end
    end
    return values
end

hook.Add("InitPostEntity", "PH_TestLanguages", function()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Languages" then return end
    local gm = GAMEMODE
    local code = gm.PHLanguageCode()
    local native = GetConVar("ph_language"):GetString() == "auto"
    local source = read("en")
    local target = code == "en" and source or read(code)
    if not next(source) then
        assert(not next(target) and gm.PHText("common.guide") == "How to play")
        assert(gm.PHText("notices.joined", "100% {2}", "Props") == "100% {2} joined Props")
        print("[PH8] English fallback only", code)
        return
    end
    local count = 0
    for key, text in pairs(source) do
        assert(gm.PHEnglish(key) == text, "English fallback differs for " .. key)
        local expected = assert(target[key], "missing " .. code .. " phrase " .. key)
        if native then assert(language.GetPhrase("prophunt." .. key) == expected, "native mismatch for " .. key) end
        assert(gm.PHText(key) == gm.PHVisualText(expected), "lookup mismatch for " .. key)
        count = count + 1
    end
    for key in pairs(target) do assert(source[key], "unexpected phrase " .. key) end
    print(native and "[PH8] Verified native phrases" or "[PH8] Verified override phrases", code, count)
end)
