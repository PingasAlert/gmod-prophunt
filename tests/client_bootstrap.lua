-- Lua 5.4. Exercise both entry points without running the individual modules.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local manifest = "sh_client_files.lua"
local expected = [[
    sh_client_files cl_localization cl_language_fonts cl_notices cl_derma cl_language_picker
    sh_init sh_ulx_convars sh_dice cl_dice sh_shop cl_shop
    cl_chat_tags cl_shop_wearables cl_shop_fall cl_shop_death sh_hulls rotation_lock
    cl_round_hud cl_round_screens cl_spectator cl_prop_health cl_prop_camera cl_prop_orbit
    cl_keybinds sh_sprays cl_spray_art cl_sprays cl_spray_menu cl_selector cl_scoreboard
    cl_settings_requests cl_server_settings cl_taunt_access sh_content cl_content cl_content_editor cl_player_models cl_main_menu
    cl_map_vote sh_taunt_acts cl_taunt_animation cl_taunts sh_preferences cl_preferences
    prop_hunt/settings
]]
local function noop() end
local function bootstrap(server, hasMap)
    local actual, wanted = {}, {}
    local function record(name) actual[#actual + 1] = name end
    local env = setmetatable({
        GM={}, SERVER=server, CLIENT=not server, hook={Add=noop}, usermessage={Hook=noop},
        game={GetMap=function() return "ph_test" end}, file={Exists=function() return hasMap end},
        AddCSLuaFile=server and record or nil
    }, {__index=_G})
    function env.include(name)
        if server then assert(not name:match("^cl_"), name)
        else record(name) end
        if name == manifest then assert(loadfile(root .. name, "t", env))() end
        if name == "prop_hunt/settings.lua" then
            return {bindClient=function() record("bindClient") end}
        end
    end

    local entry = server and "init.lua" or "cl_init.lua"
    local f = assert(io.open(root .. entry))
    local code = f:read("a"):gsub("!=", "~="):gsub("!", "not "):gsub("&&", " and "):gsub("||", " or ")
    f:close()
    assert(load(code, "@" .. entry, "t", env))()

    local names = expected
    if server then
        names = names .. " cl_init sh_config sh_player sh_teams cl_team_picker cl_english"
        if hasMap then names = names .. " maps/ph_test" end
    end
    for name in names:gmatch("%S+") do wanted[#wanted + 1] = name .. ".lua" end
    if server then
        table.sort(actual)
        table.sort(wanted)
    else
        wanted[#wanted + 1] = "bindClient"
    end
    assert(#actual == #wanted, entry .. " file count changed")
    for i, name in ipairs(wanted) do
        assert(actual[i] == name, entry .. " expected " .. name .. ", got " .. actual[i])
    end
end

bootstrap(true, false)
bootstrap(true, true)
bootstrap(false)
print("Client bootstrap checks passed")
