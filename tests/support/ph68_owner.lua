-- Server-only ULX module for the "owner" profile in tests/addons_server.lua.
if not SERVER or not game.IsDedicated() or file.Read("prop_hunt_addons_test.txt", "DATA") ~= "owner"
    or GetConVar("ip"):GetString() ~= "127.0.0.1" or GetConVar("hostport"):GetInt() ~= 27190 then return end

-- Simulate an earlier add-on with a local handler and no ulx.tauntmenu global.
assert(not ULib.cmds.translatedCmds["ulx tauntmenu"], "fixture must load first")
local cmd = ulx.command("PH68", "ulx tauntmenu", function() end)
cmd:defaultAccess(ULib.ACCESS_ADMIN)
cmd:help("Test command owned by a separate module.")
