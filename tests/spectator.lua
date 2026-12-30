-- Lua 5.4. Exercise the observer HUD with Fretta's layout and player transitions.
local file = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_spectator.lua"
local H, P, S, U = 1, 2, 1002, 1001
local gm, hooks, ui = {CanOnlySpectateOwnTeam=true}, {}, {}
local w,h,now = 640,480,0
local inRound,result,winner = true,0,nil
local binds = {["+jump"]="space",["+attack"]="mouse1",["+attack2"]="mouse2",gm_showteam="f2"}
local function player(id,name)
    local p = {id=id,name=name,alive=true,mode=0}
    function p:Team() return self.id end
    function p:Nick() return self.name end
    function p:IsPlayer() return true end
    function p:Alive() return self.alive end
    function p:IsObserver() return self.mode>0 end
    function p:GetObserverMode() return self.mode end
    function p:GetObserverTarget() return self.target end
    return p
end
local me,target = player(S,"Sasha"),player(P,"Marlo")
me.target = target
function gm:InGamemodeVote() return self.vote end
function gm:UpdateHUD_Alive(active) assert(active) self.bar=true end
function gm:UpdateHUD_Dead(waiting,active) self.waiting=not active end

local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local function create(class,parent)
    return setmetatable({class=class,parent=parent,x=0,y=0},{__index=ui})
end
function ui:Remove() self.removed=true end
function ui:SetSkin(s) self.skin=s end
function ui:SetKeyboardInputEnabled(v) self.keyboard=v end
function ui:SetMouseInputEnabled(v) self.mouse=v end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(a,b) self.w,self.h=a,b end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:SetText(s) self.text=s end
local function noop() end
for method in ("SetImage SetDark SetFont SetContentAlignment SetBackgroundColor"):gmatch("%S+") do ui[method]=noop end
local env=setmetatable({
    include=noop,net={Receive=noop},
    CLIENT=true, GM=gm, GAMEMODE=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S, TEAM_UNASSIGNED=U,
    OBS_MODE_DEATHCAM=1, OBS_MODE_FREEZECAM=2, OBS_MODE_IN_EYE=4, OBS_MODE_CHASE=5, OBS_MODE_ROAMING=6,
    team={GetName=function(id) return id==H and "Hunters" or "Props" end,
        GetColor=function(id) return {r=90,g=140,b=255} end},
    Color=function(r,g,b) return {r=r,g=g,b=b} end,
    LocalPlayer=function() return me end, IsValid=valid, vgui={Create=create},
    player={GetAll=function() return {me,target} end},
    input={LookupBinding=function(action) return binds[action] end},
    GetGlobalBool=function(key) return key=="InRound" and inRound end,
    GetGlobalInt=function(key) assert(key=="RoundResult") return result end,
    GetGlobalEntity=function(key) assert(key=="RoundWinner") return winner end,
    ScrW=function() return w end, ScrH=function() return h end,
    RealTime=function() return now end, CurTime=function() return now end,
    hook={Add=function(event,name,fn) hooks[event]=fn end}
},{__index=_G})
dofile("tests/support/localization.lua")(env)
-- Exercise Fretta's real rebuild checks. Only the static observer HUD
-- needs rebuilding when the camera changes.
do
    local path="addons/prophunt_original/gamemodes/fretta/gamemode/cl_hud.lua"
    local source=assert(io.open(path,"r"))
    local code=assert(source:read("*a"):match("^(.-)function GM:OnHUDPaint"))
    source:close()
    code=code:gsub("!=","~="):gsub("!([%a_(])","not %1"):gsub("&&"," and "):gsub("||"," or ")
    assert(load(code,"@"..path,"t",env))()
    function me:GetNWString(_,default) return default end
    function me:GetNWFloat(key,default)
        assert(key=="RespawnTime" and not self.alive and self.id~=S,"unnecessary respawn lookup")
        return self.respawn or default
    end
end
assert(loadfile("addons/prophunt_original/gamemodes/fretta/gamemode/cl_deathnotice.lua","t",env))()
assert(loadfile(file,"t",env))()

local function refresh()
    if env.g_FrettaHUD then env.g_FrettaHUD:Remove() end
    env.g_FrettaHUD=create("DHudLayout")
    env.g_FrettaHUD:SetSize(w-64,h-64)
    gm.bar,gm.waiting=nil,nil
    gm:OnHUDUpdated()
    gm:UpdateHUD_Observer(false,inRound,me.mode,me.target)
end
local function check(visible,elapsed)
    now=now+(elapsed or 1)
    hooks.Think()
    local p=gm.PHSpectatorHUD
    if not visible then
        assert(not valid(p) or not p:IsVisible(),"spectator panel should be hidden")
        return
    end
    assert(gm.bar and valid(p) and p:IsVisible() and p.parent==env.g_FrettaHUD)
    assert(env.g_FrettaHUD.TracksObserverView,"camera changes should keep the round bar")
    assert(p.skin=="Default" and p.mouse==false and p.keyboard==false)
    assert(p.x>=0 and p.y>=0 and p.x+p.w<=w-64 and p.y+p.h<=h-112,"overlaps the bar or leaves the HUD")
    assert(math.abs(p.x*2+p.w-(w-64))<=1 and (p.x+32>=220 or p.y+32>=52),"off center or covers release notice")
    return table.concat({p.title.text,p.team.text,p.mode.text,p.status.text,p.controls.text}," "):lower()
end

-- Only dead players outside the spectator team track a respawn deadline.
me.respawn=now+1
me.id=H
gm:OnHUDUpdated()
assert(not gm:HUDNeedsUpdate())
me.id,me.alive=S,false
gm:OnHUDUpdated()
assert(not gm:HUDNeedsUpdate())
me.id=H
gm:OnHUDUpdated()
assert(not gm:HUDNeedsUpdate(),"pending respawn rebuilt the HUD")
now=me.respawn
assert(gm:HUDNeedsUpdate(),"respawn deadline expired without updating the HUD")
gm:OnHUDUpdated()
assert(not gm:HUDNeedsUpdate(),"expired respawn kept rebuilding the HUD")
me.id,me.alive,me.respawn=S,true,nil

-- Spectator team observers may be alive and follow either side.
me.mode=env.OBS_MODE_CHASE
refresh()
local chase=check(true)
assert(chase:find("marlo") and chase:find("props") and chase:find("chase") and chase:find("f2"))

-- A stack of four eliminations must clear the spectator panel at 640x480.
local feed, notice = create("DNotify"), create("GameNotice")
feed:SetPos(0,25)
notice:SetPos(400,102)
notice:SetSize(215,30)
function feed:GetItems() return {false,notice} end
function feed:GetSpacing() return 4 end
env.g_DeathNotify=feed
local normalY=gm.PHSpectatorHUD.y
check(true)
assert(gm.PHSpectatorHUD.y+32>=feed.y+notice.y+notice.h+6,"elimination overlaps spectator controls")
assert(gm.PHSpectatorHUD.y+32+gm.PHSpectatorHUD.h<h/2,"spectator controls cover crosshair")
local panel=gm.PHSpectatorHUD
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    env.g_FrettaHUD:SetSize(w-64,h-64)
    notice:SetPos(w-240,102)
    check(true)
    assert(gm.PHSpectatorHUD==panel and panel.y==(w<=800 and 131 or 0),"stale spectator panel after resize")
end
notice:Remove()
check(true)
assert(gm.PHSpectatorHUD.y==normalY,"expired notices left a gap")

binds.gm_showteam,binds["+jump"]=nil,nil
local fallback=check(true)
assert(fallback:find("menu") and fallback:find("unbound"))
target.id=H
me.mode=env.OBS_MODE_IN_EYE
binds["+jump"],binds["+attack"],binds["+attack2"]="kp_end","pgup","pgdn"
assert(not gm:HUDNeedsUpdate(),"switching cameras rebuilt the round bar")
env.g_FrettaHUD.TracksObserverView=nil
assert(gm:HUDNeedsUpdate(),"Fretta's static observer HUD stopped refreshing")
env.g_FrettaHUD.TracksObserverView=true
local eye=check(true,0.01)
assert(eye:find("marlo") and eye:find("hunters") and eye:find("first"))
assert(eye:find("kp_end") and eye:find("pgup") and eye:find("pgdn"))
me.target=player(H,"Freddie")
assert(check(true,0.01):find("freddie"),"switching between teammates should update immediately")
me.target=target

-- A target can become ineligible before the server changes the camera.
me.id,me.alive=H,false
assert(gm:HUDNeedsUpdate(),"changing teams must rebuild the HUD")
refresh()
local following=check(true)
assert(following:find("marlo") and following:find("next round"))
for k,v in pairs({removed=true,id=P,mode=env.OBS_MODE_ROAMING,alive=false}) do
    local old=target[k]
    target[k]=v
    assert(not check(true,0.01):find("marlo"),"stale target after "..k.." changed")
    target[k]=old
    assert(check(true):find("marlo"))
end
me.mode=env.OBS_MODE_ROAMING
local roam=check(true,0.01)
assert(not roam:find("marlo") and roam:find("pgup"))
target.id=P
local alone=check(true)
assert(not alone:find("pgup") and alone:find("teammates"))
target.id=H
for _,mode in ipairs({env.OBS_MODE_DEATHCAM,env.OBS_MODE_FREEZECAM}) do
    me.mode=mode
    refresh()
    local death=check(true)
    assert(not death:find("marlo") and not death:find("pgup"),"invalid target or cycle prompt")
end

me.mode=env.OBS_MODE_CHASE
w,h=1920,1080
refresh()
env.PHDevMenu={}
for _,entry in ipairs({{env,"g_ScoreBoard"},{gm,"PHMainMenu"},{gm,"PHTeamPicker"},{env.PHDevMenu,"frame"}}) do
    local owner,key=table.unpack(entry)
    owner[key]=create("DFrame")
    check(false)
    owner[key]:SetVisible(false)
    check(true)
end
gm.vote=true
check(false)
gm.vote,result=false,H
check(false)
result,winner=0,target
check(false)
winner,me.mode=nil,0
check(false)
me.mode,me.id=env.OBS_MODE_CHASE,U
check(false)
me.id=S
check(true)
inRound=false
refresh()
assert(gm.waiting and not gm.bar)
check(false)
print("PASS spectator HUD, team restrictions, camera modes, bindings, overlays and waiting")
