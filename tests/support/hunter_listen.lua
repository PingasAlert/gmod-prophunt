-- Install in lua/autorun/server/ alongside one disposable listen fixture.
if not SERVER or game.IsDedicated() or game.SinglePlayer() or game.GetMap() ~= "gm_construct" then return end

local function optedIn()
    for _, name in ipairs({"client", "selector", "render", "menus", "tabs"}) do
        if file.Read("prop_hunt_" .. name .. "_test.txt", "DATA") == "run" then return true end
    end
end
if not optedIn() then return end

-- Let the real picker reserve Props first. Fretta then auto-assigns the
-- only bot to Hunters and the usual multiplayer round check starts play.
hook.Add("OnPlayerChangedTeam", "PHListenHunter", function(pl, _, side)
    if side ~= TEAM_PROPS or not pl:IsListenServerHost() then return end
    hook.Remove("OnPlayerChangedTeam", "PHListenHunter")
    timer.Simple(0, function()
        if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test"
            or GetConVar("ip"):GetString() ~= "127.0.0.1" or GetConVar("hostport"):GetInt() ~= 27185
            or not GetConVar("sv_lan"):GetBool() or player.GetCount() ~= 1
            or not IsValid(pl) or pl:Team() ~= TEAM_PROPS then return end
        local bot = player.CreateNextBot("Test Hunter")
        if not IsValid(bot) or bot:Team() ~= TEAM_HUNTERS then print("[PHListenHunter] FAIL Hunter bot") end
    end)
end)
