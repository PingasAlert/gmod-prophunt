-- Run with Lua 5.4. Drive the real TAB callbacks with a changing roster.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P, S, U, C = 1, 2, 1002, 1001, 0
local roster, team = {}, {}
local function add(name,id,kills,deaths,ping)
    local p = {id=id, name=name, kills=kills, deaths=deaths, ping=ping, index=#roster+1}
    function p:IsBot() return self.bot or false end
    function p:Alive() return not self.dead end
    function p:Name() return self.name end
    function p:Team() return self.id end
    function p:Frags() return self.kills end
    function p:Deaths() return self.deaths end
    function p:Ping() return self.ping end
    function p:IsMuted() return self.muted == true end
    function p:SetMuted(value) self.muted=value end
    function p:ShowProfile() self.profiles=(self.profiles or 0)+1 end
    function p:EntIndex() return self.index end
    function p:GetNWBool(key) return key=="WantsVote" and self.vote or false end
    function p:GetNWInt(key,default)
        assert(key=="PH_ShopBadge" and default==0)
        return self.badge or default
    end
    roster[#roster+1]=p
    return p
end
function team.GetPlayers(id)
    local result={}
    for _,p in ipairs(roster) do
        if p.id==id and not p.removed then result[#result+1]=p end
    end
    return result
end
function team.GetName(id)
    return ({[H]="Hunters",[P]="Props",[S]="Spectator",[U]="Unassigned",[C]="Connecting"})[id]
end
local score={[H]=2,[P]=1}
function team.GetScore(id) return score[id] end
function team.GetColor(id) return {r=100,g=150,b=255} end

local w,h,now=640,480,0
local clicks,frameNumber=0,1
local function playSound(sound)
    assert(sound=="ui/buttonclickrelease.wav","unexpected scoreboard sound "..sound)
    clicks=clicks+1
end
local function expectClicks(count)
    assert(clicks==count,"expected "..count.." scoreboard clicks, heard "..clicks)
    clicks,frameNumber=0,frameNumber+1
end
local gm,panels,ui={Name="Prop Hunt",TeamBased=true},{},{}
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent,x=0,y=0,w=0,h=0},{__index=ui})
    panels[#panels+1]=p
    return p
end
function ui:Remove()
    if self.OnRemove then self:OnRemove() end
    self.removed=true
end
function ui:ParentToHUD() self.hud=true end
function ui:SetSkin(s) self.skin=s end
function ui:SetKeyboardInputEnabled(v) self.keyboard=v end
function ui:SetMouseInputEnabled(v) self.mouse=v end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:GetPos() return self.x,self.y end
function ui:SetSize(a,b) self.w,self.h=a,b end
function ui:GetSize() return self.w,self.h end
function ui:SetText(s) self.text=tostring(s) end
function ui:SizeToContents() self:SetSize(#self.text*7,14) end
function ui:GetWide() return self.w end
function ui:SetImage(path) self.image=path self.loads=(self.loads or 0)+1 end
function ui:SetPlayer(p,size) self.player,self.avatarSize=p,size end
function ui:MakePopup() self.popup,self.mouse,self.keyboard=true,true,true end
local function noop() end
function ui:SetAlpha(value) self.alpha=value end
function ui:SetBackgroundColor(value) self.background=value end
for method in ("SetDark SetFont SetContentAlignment SetPaintBackground"):gmatch("%S+") do
    ui[method]=noop
end
local keys,pressed,held={},{},{}
local bindings={previous="Page Up",next="Page Down"}
function keys.Name(id) return assert(bindings[id]) end
keys.Label=keys.Name
function keys.Sync(id) held[id]=pressed[keys.Name(id)] end
function keys.Pressed(id)
    local old=held[id]
    keys.Sync(id)
    return held[id] and not old
end
gm.PHKeys=keys
local me=add("Hunter Nickname",H,-3,12,125)
local inVote,mouseDown,cursor,menu=false,false,false,false
local hooks={}
local function popupVisible()
    if cursor then return true end
    for _,p in ipairs(panels) do
        if p.popup and valid(p) and p:IsVisible() then return true end
    end
    return false
end
local env=setmetatable({
    CLIENT=true, GM=gm, GAMEMODE=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S,
    TEAM_UNASSIGNED=U, TEAM_CONNECTING=C, team=team, LocalPlayer=function() return me end,
    color_white={r=255,g=255,b=255}, Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a or 255} end, game={GetMap=function() return "gm_construct" end},
    vgui={Create=create, CursorVisible=popupVisible}, IsValid=valid, GetHostName=function() return "LAN Test" end,
    hook={Add=function(name,id,fn) assert(id=="PH_Scoreboard") hooks[name]=fn end},
    gui={IsGameUIVisible=function() return menu end,IsConsoleVisible=noop},chat={},
    MOUSE_LEFT=107,IN_ATTACK=1,input={IsMouseDown=function(code) assert(code==107) return mouseDown end},
    GetGlobalBool=function(key) assert(key=="InGamemodeVote") return inVote end,
    ScrW=function() return w end, ScrH=function() return h end,
    RealTime=function() return now end, CurTime=function() return now end,
    surface={PlaySound=playSound,SetFont=noop,GetTextSize=function(s) return #s*7,14 end},
    FrameNumber=function() return frameNumber end,
    math=setmetatable({Clamp=function(v,a,b) return math.max(a,math.min(b,v)) end},{__index=math}),
},{__index=_G})
dofile("tests/support/localization.lua")(env)
assert(loadfile(path.."sh_shop.lua","t",env))()
assert(loadfile(path.."cl_derma.lua","t",env))()
assert(loadfile(path.."cl_scoreboard.lua","t",env))()

local function refresh()
    now=now+2
    local board=assert(env.g_ScoreBoard)
    board:Think()
    assert(not gm.ScoreboardVisible,"Fretta suppresses the native HUD when this flag is set")
    assert(valid(board) and board:IsVisible(),"missing TAB scoreboard")
    assert(board.hud and board.skin=="Default" and board.mouse==false and board.keyboard==false)
    local x,y=board:GetPos()
    local width,height=board:GetSize()
    assert(width>0 and height>0 and x>=0 and y>=0 and x+width<=w and y+height<=h-96,
        "scoreboard leaves the screen or covers the original bottom HUD")
    assert(math.abs(x*2+width-w)<=1,"scoreboard not horizontally centered")
    assert(y+height<=h*0.60,"scoreboard overlaps the default chat area")
end
local function labels(text)
    local result={}
    for _,p in ipairs(panels) do
        if valid(p) and p:IsVisible() and p.text and p.text:gsub("%s+"," ")==text then
            result[#result+1]=p
        end
    end
    return result
end
local function one(text)
    local found=labels(text)
    assert(#found==1,"expected one label for "..text..", got "..#found)
    return found[1]
end
-- Compare absolute positions across the nested team and player panels.
local function origin(p)
    local x,y=0,0
    while p do x,y,p=x+p.x,y+p.y,p.parent end
    return x,y
end
local function checkColumns()
    local name=one(me.name)
    local left,row=origin(name)
    assert(name.w>=env.surface.GetTextSize(me.name),"short player name clipped")
    local edge=left+name.w
    for _,pair in ipairs({{"Kills",me.kills},{"Deaths",me.deaths},{"Ping",me.ping}}) do
        local value
        for _,p in ipairs(labels(tostring(pair[2]))) do
            if p.parent==name.parent then value=p break end
        end
        assert(value,"missing "..pair[1].." in the local player's row")
        local x,y=origin(value)
        assert(y==row and x>=edge and x+value.w<=w,"overlapping or off-screen stats")
        local aligned=false
        for _,heading in ipairs(labels(pair[1])) do
            local a,b=origin(heading)
            assert(heading.w>=env.surface.GetTextSize(pair[1]),"clipped "..pair[1])
            if b<row and a==x and heading.w==value.w then aligned=true end
        end
        assert(aligned,pair[1].." heading misaligned")
        edge=x+value.w
    end
end

local function checkBadge(pl)
    local row=one(pl.name).parent
    assert(row.background==(pl==me and row.parent.highlight or env.color_white),"stale highlight after sort")
    local badge=not pl:IsBot() and gm.PHShop.badges[pl.badge]
    local avatar=pl:IsBot() and row.bot or row.avatar
    assert(avatar:IsVisible() and row.avatar:IsVisible()~=row.bot:IsVisible())
    assert(row.badge:IsVisible()==(not not badge),"stale or missing badge")
    local edge=avatar.x+avatar.w
    if badge then
        assert(row.badge.image==badge.icon and row.badge.w==16 and row.badge.h==16)
        assert(row.badge.x>edge and 2*row.badge.y+16==row.h,"badge overlaps avatar or is off center")
        edge=row.badge.x+16
    end
    assert(row.name.x>edge and row.name.w>0,"icon overlaps name")
    edge=row.name.x+row.name.w
    assert(row.vote:IsVisible()==(pl.vote or false))
    if pl.vote then
        assert(row.vote.x>edge,"long name overlaps vote check")
        edge=row.vote.x+row.vote.w
    end
    assert(row.kills.x>edge,"name or vote overlaps kills")
    return row
end

inVote=true
gm:ScoreboardShow()
assert(not valid(env.g_ScoreBoard),"TAB covered map voting")
inVote=false
gm:ScoreboardShow()
refresh()
one("Hunters (1 Player)")
one("Props (0 Players)")
checkColumns()
me.vote=true
refresh()
checkColumns()
local initial=checkBadge(me)
local fullWidth=initial.name.w
for id,item in ipairs(gm.PHShop.badges) do
    me.badge=item.id
    refresh()
    checkColumns()
    assert(checkBadge(me)==initial)
    refresh()
    assert(initial.badge.loads==id,"reloaded an unchanged image")
end
local normal=me.name
me.name=string.rep("Long",30)
refresh()
checkBadge(me)
me.name=normal
for _,id in ipairs({0,999}) do
    me.badge=id
    refresh()
    assert(checkBadge(me).name.w==fullWidth,"missing badge still uses space")
end
me.badge=1
refresh()
for _,title in ipairs({"Name","Kills","Deaths","Ping"}) do
    assert(#labels(title)==2,"both teams need a readable "..title.." heading")
end

-- Hold TAB while a player joins, scores change and teams swap.
local other=add("Other",H,5,0,90)
local prop=add("Crate",P,7,4,42)
other.bot,other.badge=true,1
score[H]=9
me.ping=212
refresh()
assert(checkBadge(other)==initial,"expected a bot to recycle the first player's row")
checkBadge(me)
one("Hunters (2 Players)")
one("Props (1 Player)")
one("212")
one("Score 9")
assert(#labels("Score 2")==0,"stale team score")
assert(#labels("125")==0,"stale ping")
me.id,other.id,prop.id=P,P,H
refresh()
one("Hunters (1 Player)")
one("Props (2 Players)")
checkColumns()
assert(origin(one(prop.name))<w/2 and origin(one(me.name))>w/2,"player rows did not swap sides")
local function firstAbove(a,b)
    local _,ay=origin(one(a.name))
    local _,by=origin(one(b.name))
    assert(ay<by,"wrong order for "..a.name.." and "..b.name)
end
firstAbove(other,me)
other.kills=me.kills
refresh()
firstAbove(other,me) -- fewer deaths
other.deaths=me.deaths
refresh()
firstAbove(me,other) -- alphabetical tie break
other.removed=true
prop.id=S
local choosing,joining=add("Waiting",U),add("Joining",C)
refresh()
one("Spectators Crate")
one("Unassigned Waiting")
one("Connecting Joining")
one("Hunters (0 Players)")
one("Props (1 Player)")
assert(#labels(other.name)==0,"disconnected player left on scoreboard")
gm:ScoreboardHide()
assert(#labels(me.name)==0,"TAB release left the scoreboard visible")

w,h=1920,1080
gm:ScoreboardShow()
refresh()
checkColumns()
w,h=640,480
refresh()
checkColumns()

-- A full server must still be readable when only a few rows fit.
prop.removed,choosing.removed,joining.removed=true,true,true
local members={}
for i=1,15 do members[i]=add("Player "..i,P,24-i,0,60) end
members[1].badge=2
refresh()
one("Props (16 Players)")
local first=members[1].name
local topRow=checkBadge(members[1])
assert(#labels(first)==1 and #labels(members[#members].name)==0,"expected the top scorer on the first page")
local function press(key)
    pressed[key]=true
    refresh()
    pressed[key]=nil
    refresh()
end
one("Page Up 1 / 3 Page Down")
press("Page Down")
assert(#labels(first)==0,"Page Down did not advance")
assert(not topRow.badge:IsVisible(),"badge leaked to the next page")
press("Page Up")
checkBadge(members[1])

-- Remapping updates both the paging hints and the controls while TAB is open.
bindings.previous,bindings.next="Home","End"
press("Page Down")
one("Home 1 / 3 End")
gm:ScoreboardHide()
pressed.End=true
gm:ScoreboardShow()
refresh()
one("Home 1 / 3 End")
pressed.End=nil
refresh()
pressed.End=true
refresh()
refresh()
one("Home 2 / 3 End")
pressed.End=nil
refresh()
press("Page Up")
one("Home 2 / 3 End")
press("Home")
one(first)

-- Two full teams should fit without paging even at the smallest resolution.
for i=1,8 do members[i].id=H end
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=size[1],size[2]
    refresh()
    one("Hunters (8 Players)")
    one("Props (8 Players)")
    for _,p in ipairs(members) do checkBadge(p) end
    checkBadge(me)
    checkColumns()
end

-- A steady 16-player scoreboard should not rewrite geometry or labels.
w,h=1920,1080
refresh()
local positions,sizes,texts=0,0,0
local setPos,setSize,setText=ui.SetPos,ui.SetSize,ui.SetText
function ui:SetPos(...) positions=positions+1 setPos(self,...) end
function ui:SetSize(...) sizes=sizes+1 setSize(self,...) end
function ui:SetText(...) texts=texts+1 setText(self,...) end
for i=1,40 do refresh() end
assert(positions==0 and sizes==0 and texts==0, "unchanged scoreboard rewrote its layout")
local mine=checkBadge(me)
me.ping,me.dead=me.ping+1,true
refresh()
checkColumns()
assert(positions==0 and sizes==0 and texts==1 and mine.alpha==165)
me.dead=false
refresh()
assert(mine.alpha==255 and texts==1)
ui.SetPos,ui.SetSize,ui.SetText=setPos,setSize,setText
w,h=640,480

-- An observer list can require a second page even with no active team overflow.
for _,p in ipairs(members) do p.removed=true end
local watchers={}
for i=1,3 do watchers[i]=add(("Observer%02d"):format(i)..string.rep("x",20),S) end
refresh()
one("Spectators "..watchers[1].name..", "..watchers[2].name)
press("End")
one("Spectators "..watchers[3].name)
one(me.name)
gm:ScoreboardHide()
print("PASS TAB scoreboard, shop badges, HUD clearance, narrow and wide layouts, remapped paging, live stats, ties, role swaps and observers")

local board=gm:GetScoreboard()
local function leftClick()
    return hooks.PlayerBindPress(me,"+attack",true,env.MOUSE_LEFT)
end
local function shoot(down)
    local cmd={attack=down}
    function cmd:CommandNumber() return 12 end
    function cmd:KeyDown(key) assert(key==env.IN_ATTACK) return self.attack end
    function cmd:RemoveKey(key) assert(key==env.IN_ATTACK) self.attack=false end
    hooks.CreateMove(cmd)
    return cmd.attack
end
assert(not leftClick() and shoot(true), "unchanged controls with TAB closed")
mouseDown=true
gm:ScoreboardShow()
refresh()
assert(not board.controls and shoot(true), "opening TAB while firing should not take the cursor")
mouseDown=false
refresh()
cursor=true
assert(not leftClick() and not board.controls, "do not steal another menu's cursor")
cursor=false
assert(not hooks.PlayerBindPress(me,"+attack",true,10), "unrelated keyboard binding")
assert(not hooks.PlayerBindPress(me,"+attack",false,env.MOUSE_LEFT), "button release")
assert(leftClick() and popupVisible() and not shoot(true), "consume first click")
local controls=board.controls
local card=controls.card
assert(controls.mouse and not controls.keyboard and not card:IsVisible())
assert(controls.buttons[me] and controls.buttons[watchers[1]] and not controls.buttons[watchers[3]])
expectClicks(0)
controls.buttons[watchers[1]]:DoClick()
expectClicks(1)
assert(card:IsVisible() and card.avatar.player==watchers[1] and card.avatar.avatarSize==184)
assert(card.mute:IsVisible() and card.mute.text=="Mute voice")
card.mute:DoClick()
expectClicks(1)
assert(watchers[1]:IsMuted() and card.mute.text=="Unmute voice")
card.mute:DoClick()
expectClicks(1)
assert(not watchers[1]:IsMuted() and card.mute.text=="Mute voice")
card.profile:DoClick()
expectClicks(1)
assert(watchers[1].profiles==1)
press("End")
assert(not card:IsVisible() and not controls.buttons[watchers[1]] and controls.buttons[watchers[3]])
expectClicks(0)
controls.buttons[me]:DoClick()
expectClicks(1)
assert(card.avatar.player==me and not card.mute:IsVisible())
card.mute:DoClick()
assert(not me:IsMuted(), "cannot mute self")
gm:ScoreboardHide()
expectClicks(0)
assert(not valid(controls) and not board.controls and not popupVisible())
assert(not shoot(true) and not shoot(false) and shoot(true), "release before firing again")

local bot=add("Bot",H,5,1,0)
bot.bot=true
local friend=add("Friend",H,4,0,30)
gm:ScoreboardShow()
mouseDown=true
refresh()
controls=board.controls
card=controls.card
assert(not controls.buttons[bot] and controls.buttons[friend],"no bot profile or mute")
expectClicks(0)
controls.buttons[friend]:DoClick()
expectClicks(1)
friend.kills,friend.muted=20,true
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=size[1],size[2]
    refresh()
    local button=controls.buttons[friend]
    local row=board.hunters.rows[1]
    assert(row.player==friend)
    local x,y=origin(row)
    assert(x==button.x and y==button.y and row.w==button.w and row.h==button.h)
    assert(card.player==friend and card.mute.text=="Unmute voice", "track selected player across sorting")
    assert(card.y>=board.y+board.h and card.y+card.h<=h-96 and 2*card.x+card.w<=w)
end
friend.removed=true
controls.buttons[friend]:DoClick()
card.mute:DoClick()
card.profile:DoClick()
expectClicks(0)
assert(friend.muted and not friend.profiles, "ignore disconnected players")
refresh()
assert(not card:IsVisible() and not controls.buttons[friend])
menu=true
board:Think()
assert(not board:IsVisible() and not popupVisible())
menu,mouseDown=false,false
gm:ScoreboardShow()
assert(leftClick())
inVote=true
board:Think()
assert(not board:IsVisible() and not popupVisible())
inVote=false
gm:ScoreboardShow()
assert(leftClick())
board:Remove()
expectClicks(0)
assert(not popupVisible(), "no cursor after Lua refresh")
print("PASS TAB cursor, attack suppression, avatars, profiles, mute toggles, spectator pages, resize and cleanup")
