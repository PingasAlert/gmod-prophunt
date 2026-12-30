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
    local fonts = setmetatable({
        surface={CreateFont=function() end}, vgui={Register=function() end},
        FindMetaTable=function() return {SetTooltip=function() end} end
    }, {__index=env})
    assert(loadfile(root .. "cl_language_fonts.lua", "t", fonts))()
    local notices = setmetatable({net={Receive=function() end}}, {__index=env})
    assert(loadfile(root .. "cl_notices.lua", "t", notices))()
end
