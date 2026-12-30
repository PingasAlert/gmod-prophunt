-- Lua 5.4. Drive the round screens directly from replicated state.
local file="addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_round_screens.lua"
local H,P,DRAW,S=1,2,1001,1002
local w,h,now,use=640,480,0,"kp_end"
local state={InRound=true,RoundNumber=3,RoundStartTime=0,RoundResult=0}
local names,scores={[H]="Hunters",[P]="Props"},{[H]=8,[P]=5}
local hooks,panels,ui={},{},{}
local gm,me={BaseClass={}},{id=H,alive=true}
function me:Alive() return self.alive end
function me:IsObserver() return self.observer end
function me:Team() return self.id end
function gm:InGamemodeVote() return state.InGamemodeVote end
function gm.BaseClass:UpdateHUD_RoundResult(result) self.fallback=result end

local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent,x=0,y=0},{__index=ui})
    panels[#panels+1]=p
    return p
end
function ui:Remove() self.removed=true end
function ui:ParentToHUD() self.hud=true end
function ui:SetSkin(s) self.skin=s end
function ui:SetKeyboardInputEnabled(v) self.keyboard=v end
function ui:SetMouseInputEnabled(v) self.mouse=v end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(a,b) self.w,self.h=a,b end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:SetText(s) self.text=tostring(s) end
function ui:SetContentAlignment(align) self.align=align end
function ui:SetFont(name)
    -- A label can have the right text but render blank with an unavailable font.
    assert(name=="DermaLarge" or name=="DermaDefault" or name=="DermaDefaultBold",name)
end
local function noop() end
for method in ("SetImage SetDark SetBackgroundColor"):gmatch("%S+") do ui[method]=noop end

local function global(key,default)
    if state[key]==nil then return default end
    return state[key]
end
local env=setmetatable({
    include=noop,net={Receive=noop},
    surface={SetFont=noop,GetTextSize=function(text) return #text*12,30 end},
    CLIENT=true,GM=gm,GAMEMODE=gm,TEAM_HUNTERS=H,TEAM_PROPS=P,TEAM_SPECTATOR=S,HUNTER_BLINDLOCK_TIME=30,
    LocalPlayer=function() return me end,IsValid=valid,PHDevMenu={},
    team={GetName=function(id) return assert(names[id]) end,GetScore=function(id) return assert(scores[id]) end,
        GetColor=function(id) assert(names[id]) return {r=100,g=130,b=220} end},
    Color=function(r,g,b) return {r=r,g=g,b=b} end,
    ScrW=function() return w end,ScrH=function() return h end,
    CurTime=function() return now end,RealTime=function() return now end,
    GetGlobalBool=global,GetGlobalInt=global,GetGlobalEntity=global,GetGlobalFloat=global,
    vgui={Create=create,CursorVisible=function() return state.cursor end},
    input={LookupBinding=function(action) assert(action=="+use") return use end},
    hook={Add=function(event,name,fn) hooks[event]=fn end}
},{__index=_G})
dofile("tests/support/localization.lua")(env)
assert(loadfile("addons/prophunt_original/gamemodes/fretta/gamemode/cl_deathnotice.lua","t",env))()
local function loadHUD() assert(loadfile(file,"t",env))() end
loadHUD()
hooks.InitPostEntity()
assert(not gm.UpdateHUD_Alive and not gm.UpdateHUD_Observer,"keep the original bar and spectator HUD")

local function check(expected)
    local before=#panels
    hooks.Think()
    local p=gm.PHRoundScreen
    assert(valid(p) and p.hud and p.skin=="Default" and p.mouse==false and p.keyboard==false)
    assert(#panels==before,"recreated round screen during Think")
    assert(p:IsVisible()==expected,"wrong visibility at "..now)
    if not expected then return end
    assert(math.abs(p.x*2+p.w-w)<=1 and p.x>=0 and p.y>=0 and p.y+p.h<=h-80,"round screen outside safe area")
    assert(not state.InRound or p.x>=220 or p.y>=52,"round screen covers release notice")
    local ending=state.RoundResult~=0
    assert(p.hint:IsVisible()~=ending and p.hunters:IsVisible()==ending and p.props:IsVisible()==ending)
    assert(p.round.text=="Round "..state.RoundNumber)
    assert(p.title.align==5 and 2*p.title.x+p.title.w==p.header.w,"title off center")
    assert(p.icon.x+p.icon.w<=p.title.x and p.title.x+p.title.w<=p.round.x,"header items overlap")
    assert(p.round.align==6 and p.round.x+p.round.w==p.header.w-p.icon.x,"uneven header margins")
    if ending then
        assert(p.hunters.score.text==tostring(scores[H]) and p.props.score.text==tostring(scores[P]),"wrong scores")
    end
    return p.title.text:lower(),not ending and p.hint.text:lower()
end

-- A missing timestamp must not act like a round beginning at map time zero.
state.RoundStartTime=nil check(false)
state.RoundStartTime=0
state.RoundNumber=0 check(false)
state.RoundNumber=3
assert(check(true):find("hunter"))
now=3.99 check(true)
now=4 check(false)
now=60 check(false)
state.RoundNumber,state.RoundStartTime,me.id=4,61,P
check(false)
now=61
local prop,hint=check(true)
assert(prop:find("prop") and hint:find("kp_end"))
w,h=1920,1080
check(true)
use=nil
gm.ScoreboardVisible=true check(false)
gm.ScoreboardVisible=false
local _,fallback=check(true)
assert(fallback:find("use") and not fallback:find("kp_end"))
for k,v in pairs({alive=false,observer=true,removed=true,id=S}) do
    local old=me[k]
    me[k]=v check(false)
    me[k]=old check(true)
end
for _,entry in ipairs({{env,"g_ScoreBoard"},{gm,"PHMainMenu"},{gm,"PHTeamPicker"},
    {gm,"PHTauntMenu"},{env.PHDevMenu,"frame"}}) do
    local owner,key=table.unpack(entry)
    owner[key]=create("DFrame")
    check(false)
    owner[key]:SetVisible(false)
    check(true)
end
env.HUNTER_BLINDLOCK_TIME=3
state.cursor=true check(false)
now=64
state.cursor=false check(false)

-- An intermission by itself is not a victory. A score can arrive after its winner.
state.InRound=false
me.alive,me.observer,me.id=false,true,S
check(false)
for _,result in ipairs({H,P,DRAW}) do
    state.RoundResult=result
    gm:UpdateHUD_RoundResult(result,false)
    assert(not gm.fallback,"duplicate Fretta announcement")
    now=now+1
    local title=check(true)
    assert(title:find(result==DRAW and "draw" or names[result]:lower().." win"),title)
    w,h=640,480
    if result~=DRAW then scores[result]=scores[result]+1 end
    now=now+1
    check(true)
end
-- The fourth notice on a compact screen would otherwise cover the result.
local notice=create("GameNotice")
notice:SetPos(516,102)
notice:SetSize(99,30)
env.g_DeathNotify={y=25,GetSpacing=function() return 4 end,GetItems=function() return {false,notice} end}
local startY=gm.PHRoundScreen.y
check(true)
assert(gm.PHRoundScreen.y==startY,"short names already clear the panel")
notice:SetPos(435,102)
notice:SetSize(180,30)
check(true)
assert(gm.PHRoundScreen.y>=25+notice.y+notice.h+6,"result under the elimination feed")
notice:Remove()
check(true)
assert(gm.PHRoundScreen.y==startY,"expired notice still affects layout")
state.RoundWinner=me check(false)
state.RoundWinner=nil
for _,field in ipairs({"InGamemodeVote","IsEndOfGame","InRound","cursor"}) do
    state[field]=true check(false)
    state[field]=false check(true)
end
local old=gm.PHRoundScreen
loadHUD()
hooks.OnReloaded()
assert(not valid(old),"old announcement survived refresh")
check(true)
state.RoundResult=0 check(false)
state.InRound,state.RoundStartTime,state.RoundNumber=true,now,5
me.alive,me.observer,me.id=true,false,H
assert(check(true):find("hunter"),"stale draw after round start")
notice=create("GameNotice")
notice:SetPos(435,102)
notice:SetSize(180,30)
check(true)
assert(gm.PHRoundScreen.y>=25+notice.y+notice.h+6,"round start under the elimination feed")
assert(gm.PHRoundScreen.y+gm.PHRoundScreen.h<h/2,"round start covers crosshair")
-- The same panel can fit a taller feed at a larger size without a HUD reset.
local panel=gm.PHRoundScreen
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    notice:SetPos(w-205,102)
    check(true)
    local expectedY = w==640 and 163 or w==800 and 60 or 32
    assert(gm.PHRoundScreen==panel and panel.y==expectedY,"stale round screen after resize")
end
gm:UpdateHUD_RoundResult(me,false)
assert(gm.fallback==me,"non-team results must still reach Fretta")
print("PASS round starts, team swaps, remapped Use, overlays, victories, live scores, draw and reload")
