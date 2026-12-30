-- Use the real client translator with no mounted resources by default.
-- Isolate its include and language API from each feature's own mocks.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
return function(env, phrases)
    local api = {
        cvars = {AddChangeCallback = function(name, listener)
            if name == "gmod_language" then env.changeLanguage = listener end
        end},
        language = {GetPhrase = function(id) return phrases and phrases[id] or id end},
        include = function(file)
            assert(file == "cl_english.lua")
            return dofile(root .. file)
        end
    }
    assert(loadfile(root .. "cl_localization.lua", "t", setmetatable(api, {__index=env})))()
end
