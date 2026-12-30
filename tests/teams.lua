-- Run with Lua 5.4 from the project root. The dedicated test also uses real Fretta.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P, S, U = 1, 2, 1002, 1001
local roster, active, localPlayer = {}, false
local singlePlayer = false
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
function team.GetColor(id) return {r=100,g=150,b=255,a=255} end

local function loadTeams(client)
    local gm = {TeamBased=true, ForceJoinBalancedTeams=true, AllowAutoTeam=true, AllowSpectating=true}
    function gm:FeatureEnabled(key) assert(key=="swap") return self.swap ~= false end
    local env = setmetatable({
        GM=gm, CLIENT=client, team=team, TEAM_SPECTATOR=S, TEAM_UNASSIGNED=U,
        game={SinglePlayer=function() return singlePlayer end},
        IsValid=function(obj) return obj ~= nil end,
        LocalPlayer=function() return localPlayer end,
        GetGlobalBool=function(key)
            if key=="InGamemodeVote" then return false end
            assert(key=="InRound") return active
        end
    }, {__index=_G})
    env.include=function(name)
        assert(client and name=="cl_team_picker.lua")
        return assert(loadfile(root..name,"t",env))()
    end
    if client then dofile("tests/support/localization.lua")(env)
    else dofile("tests/support/notices.lua")(gm) end
    if client then assert(loadfile(root.."cl_derma.lua", "t", env))() end
    assert(loadfile(root.."sh_teams.lua", "t", env))()
    -- GM:CreateTeams sets these after the shared scripts have loaded.
    env.TEAM_HUNTERS,env.TEAM_PROPS=H,P
    return gm,env
end

local gm = loadTeams(false)
-- The delayed death check must use the team at the time of the event.
local observer = add(S)
local joining = add(U)
assert(not gm:CanStartRound(), "wait in a spectator-only lobby")
joining.id = P
assert(not gm:CanStartRound(), "a spectator is not the second player")
singlePlayer = true
assert(gm:CanStartRound(), "allow single-player testing")
singlePlayer = false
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
            assert(gm:CanStartRound() == (total >= 2), "two team choices allow balancing")
            gm.ForceJoinBalancedTeams = false
            assert(gm:CanStartRound() == (hunters > 0 and hunters < total), "both sides needed without balancing")
            gm.ForceJoinBalancedTeams = true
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
gm.swap = false
gm:PreparePropHuntTeams(2)
assert(second.id == P and first.id == H and newest.id == H)
gm:PreparePropHuntTeams(3)
assert(first.id==H and second.id==P and newest.id==H and prop.id==P,"balanced sides stay put")
gm.swap = true
gm:PreparePropHuntTeams(3)
assert(first.id==H and second.id==P,"enabling swap does not repeat round preparation")
gm:PreparePropHuntTeams(4)
assert(first.id==P and second.id==H and newest.id==P and prop.id==H,"resume swapping next round")
gm:PreparePropHuntTeams(5)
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

-- Use real client choices and commands with a small stock Derma stand-in.
local client, env = loadTeams(true)
local frame, now, commands = nil, 0, {}
local w, h = 640, 480
local ui = {}
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
function ui:Close() self.removed=true if self.OnClose then self:OnClose() end end
function ui:MakePopup() self.popups=(self.popups or 0)+1 end
function ui:Think() self.baseThink=true end
function ui:SetSkin(skin) self.skin=skin end
function ui:SetModel(path) self.model=path end
function ui:SetText(s) self.text=s end
function ui:GetText() return self.text or "" end
function ui:SetEnabled(on) self.disabled=not on end
function ui:IsEnabled() return not self.disabled end
function ui:SetSize(a,b) self.w,self.h=a,b end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:Center() self:SetPos(math.floor((w-self.w)/2),math.floor((h-self.h)/2)) end
local function noop() end
for name in ("SetTitle SetIcon SetFont SetDark SetContentAlignment SetScreenLock " ..
    "SetBackgroundColor SetMouseInputEnabled SetKeyboardInputEnabled " ..
    "GetEntity SetFOV SetCamPos SetLookAt SetAnimated"):gmatch("%S+") do
    ui[name]=noop
end
env.vgui = {Create=function(class,parent)
    local p=setmetatable({class=class,parent=parent,children={},x=0,y=0,w=0,h=0},{__index=ui})
    if parent then parent.children[#parent.children+1]=p end
    if class=="DFrame" then
        assert(not valid(frame),"ShowTeam created a duplicate picker")
        frame=p
    end
    return p
end}
env.IsValid=valid
env.RealTime=function() return now end
env.ScrW,env.ScrH=function() return w end,function() return h end
env.Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a or 255} end
env.Vector=function(x,y,z) return {x=x,y=y,z=z} end
env.player_manager={TranslatePlayerModel=function(model) return "models/player/"..model..".mdl" end}
local bind="f2"
env.input={LookupBinding=function(key) assert(key=="gm_showteam") return bind end}
local sounds={}
env.FrameNumber=function() return now end
env.surface={PlaySound=function(path) sounds[#sounds+1]=path end}
env.RunConsoleCommand=function(...) commands[#commands+1]={...} end

-- Exercise the real layout at each mock resolution. Text widths are estimates,
-- with the exact glyph sizes checked in the rendered client.
local function checkLayout(panel)
    for i,p in ipairs(panel.children) do
        assert(p.w>0 and p.h>0 and p.x>=0 and p.y>=0 and p.x+p.w<=panel.w and p.y+p.h<=panel.h,
            p.class.." outside "..panel.class)
        for j=1,i-1 do
            local other=panel.children[j]
            assert(p.x+p.w<=other.x or other.x+other.w<=p.x or p.y+p.h<=other.y or other.y+other.h<=p.y,
                p.class.." overlaps "..other.class)
        end
        if p.class=="DLabel" then
            assert(p.w>=#p:GetText()*6 and p.h>=14,"insufficient space for "..p:GetText())
        end
        checkLayout(p)
    end
end
local function refresh()
    now=now+1
    frame:Think()
    assert(frame.baseThink,"keep DFrame dragging and screen lock")
    assert(frame.x>=0 and frame.y>=0 and frame.x+frame.w<=w and frame.y+frame.h<=h)
    checkLayout(frame)
    return frame.choices
end
local function open()
    client:ShowTeam()
    assert(valid(frame) and frame.skin=="Default" and frame.popups==1)
    return refresh()
end
local function choose(id)
    local button=frame.choices[id].button
    assert(button.class=="DButton" and button:IsEnabled())
    local n=#commands
    local heard=#sounds
    button:DoClick()
    assert(#sounds==heard+1 and sounds[#sounds]=="buttons/lightswitch2.wav","one sound on joining")
    assert(#commands==n+1 and not valid(frame),"one accepted click must send one command and close")
    local cmd=commands[n+1]
    if id=="auto" then
        assert(#cmd==1 and cmd[1]=="autoteam")
    else
        assert(#cmd==2 and cmd[1]=="changeteam" and cmd[2]==tostring(id))
    end
end

localPlayer=add(U)
local choices=open()
assert(#sounds==1 and sounds[1]=="garrysmod/ui_click.wav")
assert(choices[P].title:GetText()=="Props (3 Players)")
assert(choices.auto.hint:GetText():find("smaller team",1,true),"Auto-assign should explain balancing")
assert(frame.status:GetText():find("F2",1,true))
local waiting=localPlayer
localPlayer=nil
refresh()
for _,choice in pairs(choices) do assert(not choice.button:IsEnabled(),"wait for the local player") end
localPlayer=waiting
active=true
client:ShowTeam()
assert(frame.popups==2 and frame.choices==choices,"reopen the existing picker")
assert(#sounds==1,"refocusing should be quiet")
assert(frame.status:GetText():find("next round",1,true),"reopen refreshes join timing immediately")
active=false
refresh()
assert(frame.status:GetText():find("F2",1,true),"no stale live-round message")
choose("auto")
open()
choose(P)

localPlayer.id=P
active=true
choices=open()
assert(not choices.auto.button:IsEnabled() and not choices[P].button:IsEnabled())
assert(not choices[H].button:IsEnabled() and choices[S].button:IsEnabled())
local locked=choices[H].hint:GetText()
assert(locked:find("between rounds",1,true),"explain why the opposite team is locked")
assert(not frame.status:GetText():find("next round",1,true),"current players have already joined")
active=false
refresh()
assert(choices[H].button:IsEnabled() and choices[H].hint:GetText()~=locked)
localPlayer.id=S
add(H)
refresh()
assert(not choices[H].button:IsEnabled() and choices[P].button:IsEnabled() and not choices[S].button:IsEnabled())
assert(choices[H].title:GetText()=="Hunters (4 Players)" and choices.auto.button:IsEnabled())

-- A late join can invalidate a button before its next scheduled refresh.
local n=#commands
add(P)
add(P)
choices[P].button:DoClick()
assert(valid(frame) and #commands==n,"stale team click bypassed balance")
refresh()
assert(not choices[P].button:IsEnabled() and choices[H].button:IsEnabled())
active=true
refresh()
assert(frame.status:GetText():find("next round",1,true))
choose(H) -- spectators may still join a live round
localPlayer.id=H
open()
choose(S)

roster={}
localPlayer=add(U)
active=false
w,h=1920,1080
choices=open()
assert(choices[P].title:GetText()=="Props (0 Players)")
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    assert(refresh()==choices and frame.popups==1,"resize reopened the team picker")
end
add(P,true)
refresh()
assert(choices[P].title:GetText()=="Props (1 Player)" and not choices[P].button:IsEnabled())
localPlayer.id=H
n=#commands
choices.auto.button:DoClick()
assert(valid(frame) and #commands==n,"stale auto-assign click must not change sides")
frame.cancel:DoClick()
assert(not valid(frame))
bind=nil
for _,flags in ipairs({{true,false},{false,true},{false,false}}) do
    client.AllowAutoTeam,client.AllowSpectating=flags[1],flags[2]
    choices=open()
    assert(choices[H] and choices[P])
    assert((choices.auto~=nil)==flags[1] and (choices[S]~=nil)==flags[2])
    assert(frame.status:GetText()=="","no F2 reminder when the key is unbound")
    frame:Close()
end
assert(#commands==n,"cancelling should not join a team")
print("PASS " .. cases .. " roster cases, round announcements, switch rules, auto-assign, spectator and picker controls")
