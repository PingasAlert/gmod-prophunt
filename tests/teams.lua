-- Run with Lua 5.4 from the project root. The dedicated test also uses real Fretta.
local source = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_teams.lua"
local H, P, S, U = 1, 2, 1002, 1001
local roster, active, localPlayer = {}, false
local function add(id, bot)
    local p = {id = id, bot = bot or false, serial = #roster + 1}
    function p:IsPlayer() return true end
    function p:IsBot() return self.bot end
    function p:Team() return self.id end
    function p:UserID() return self.serial end
    function p:ChatPrint(msg) self.note = msg end
    function p:SetTeam(target)
        assert(self.id ~= target and (self.id == H or self.id == P))
        self.id = target
    end
    roster[#roster+1] = p
    return p
end

local team = {}
function team.GetPlayers(id)
    local members = {}
    for _, p in ipairs(roster) do
        if p.id == id then members[#members+1] = p end
    end
    return members
end
function team.NumPlayers(id) return #team.GetPlayers(id) end
function team.GetName(id) return ({[H]="Hunters", [P]="Props", [S]="Spectator"})[id] end
function team.Joinable(id) return id ~= U end
function team.GetColor(id) return id end

local function loadTeams(client)
    local gm = {TeamBased=true, ForceJoinBalancedTeams=true, AllowAutoTeam=true, AllowSpectating=true}
    local env = setmetatable({
        GM=gm, CLIENT=client, team=team, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S,
        SWAP_TEAMS_EVERY_ROUND=1, IsValid=function(obj) return obj ~= nil end,
        LocalPlayer=function() return localPlayer end,
        GetGlobalBool=function(key) assert(key=="InRound") return active end
    }, {__index=_G})
    assert(loadfile(source, "t", env))()
    return gm,env
end

local gm, server = loadTeams(false)
-- The delayed death check must use the team at the time of the event.
local observer = add(S)
local joining = add(U)
assert(not gm:CanStartRound(), "wait in a spectator-only lobby")
joining.id = P
assert(gm:CanStartRound(), "allow solo testing")
local alive, result, announcement = {}, nil, nil
gm.RoundBased = true
function gm:InRound() return active end
function gm:GetTeamAliveCounts() return alive end
function gm:RoundEndWithResult(id, text) result, announcement = id, text end
function gm:RoundEnd() result = "empty" end
gm:CheckPlayerDeathRoundEnd(H)
assert(not result, "ignore events between rounds")
active = true
gm:CheckPlayerDeathRoundEnd(U)
alive = {[P]=1}
observer.id = H
gm:CheckPlayerDeathRoundEnd(S)
assert(not result, "joining cannot produce a draw or award the other team a win")
alive[H] = 1
gm:CheckPlayerDeathRoundEnd(P)
assert(not result, "both teams still alive")
alive[H] = nil
gm:CheckPlayerDeathRoundEnd(H)
assert(result == P and announcement == "Props win!")
alive = {[H]=1}
gm:CheckPlayerDeathRoundEnd(P)
assert(result == H and announcement == "Hunters win!")
alive = {}
gm:CheckPlayerDeathRoundEnd(H)
assert(result == 1001 and announcement == "Draw, everyone loses!")
roster = {}
gm:CheckPlayerDeathRoundEnd(P)
assert(result == "empty", "last disconnect should end without a result")
active = false

local cases = 0
for total=0,16 do
    for hunters=0,total do
        for round=1,2 do
            roster = {}
            local spectator, waiting = add(S), add(U)
            local initial = {}
            for i=1,total do
                local p = add(i <= hunters and H or P)
                initial[p] = p.id
            end
            gm:PreparePropHuntTeams(round)
            local corrected = 0
            for p, id in pairs(initial) do
                local expected = round == 1 and id or (id == H and P or H)
                if p.id ~= expected then corrected = corrected + 1 end
            end
            assert(corrected == math.floor(math.abs(2*hunters - total)/2))
            assert(math.abs(team.NumPlayers(H) - team.NumPlayers(P)) <= 1)
            assert(spectator.id == S and waiting.id == U)
            cases = cases + 1
        end
    end
end

roster = {}
local bot = add(H,true)
local first, second, newest = add(H), add(H), add(H)
local prop = add(P)
gm:PreparePropHuntTeams(1)
assert(bot.id == P and newest.id == H)
roster = {first, second, newest, prop}
newest.PHBalanceRound = 1
server.SWAP_TEAMS_EVERY_ROUND = 0
gm:PreparePropHuntTeams(2)
assert(second.id == P and first.id == H and newest.id == H)
assert(not gm:PropHuntTeamChoice(first, P), "2-2 must not become 1-3")
assert(not gm:PropHuntTeamChoice(first, 77), "ignore third-party teams")
localPlayer = add(U)
gm.AllowSpectating = false
assert(not gm:PropHuntTeamChoice(localPlayer, S))
gm.AllowSpectating = true
gm.BaseClass = {PlayerCanJoinTeam=function() return false end}
assert(not gm:PlayerCanJoinTeam(localPlayer, S), "respect Fretta cooldown")
function gm:PlayerRequestTeam(p, id) assert(self:PropHuntTeamChoice(p,id)) p.id = id end
gm:AutoTeam(localPlayer)
assert(localPlayer.id == H or localPlayer.id == P)
local other = add(S)
gm:AutoTeam(other)
assert(other.id ~= localPlayer.id and team.NumPlayers(H) == team.NumPlayers(P))

-- Run the actual picker callbacks against stand-ins for Fretta's panel.
local client, env = loadTeams(true)
local buttons, command = {}, {}
local panel = {}
local function noop() end
panel.SetHeaderText, panel.AddSpacer, panel.AddCancelButton, panel.MakePopup = noop, noop, noop, noop
function panel:AddSelectButton(label, action)
    local b = {click=action}
    function b:SetText(text) self.label = text end
    function b:SetDisabled(disabled) self.disabled = disabled end
    function b:SetTooltip(text) self.tooltip = text end
    buttons[label] = b
    return b
end
env.vgui = {CreateFromTable=function() return panel end}
env.RunConsoleCommand = function(...) command={...} end
local function refresh() for _,b in pairs(buttons) do b:Think() end end
localPlayer = add(U)
client:ShowTeam()
refresh()
assert(not buttons["Auto-assign"].disabled and buttons.Props.label=="Props (3)")
buttons["Auto-assign"].click()
assert(command[1]=="autoteam")
buttons.Props.click()
assert(command[1]=="changeteam" and command[2]==tostring(P))
localPlayer.id = P
active = true
refresh()
assert(buttons["Auto-assign"].disabled and buttons.Props.disabled and buttons.Hunters.disabled)
assert(not buttons.Spectator.disabled)
active = false
refresh()
assert(not buttons.Hunters.disabled)
localPlayer.id = S
add(H)
refresh()
assert(buttons.Hunters.disabled and not buttons.Props.disabled and buttons.Spectator.disabled)
print("PASS " .. cases .. " roster cases, round announcements, switch rules, auto-assign, spectator and picker controls")
