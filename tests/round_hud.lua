-- Lua 5.4. Exercise the notices without changing Fretta's info bar.
-- Use --benchmark to compare older builds without enforcing new query limits.
local file = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_round_hud.lua"
local gm, hooks, panels = {}, {}, {}
local flags={}
function gm:FeatureEnabled(key) return flags[key]~=false end
local pl = {team=1, alive=true}
function pl:Team() return self.team end
function pl:Alive() return self.alive end
function pl:IsObserver() return self.observer end
local w,h,now = 1280,720,0
local inRound,binding = true,"mouse2"
local round,receive,packet = 3,{}
local function sendClock(id,auto,manual)
    packet={id,auto,manual}
    receive.PH_TauntClock()
    assert(#packet==0 and gm.PHTauntClock.round==id)
    assert(gm.PHTauntClock.auto==auto and gm.PHTauntClock.manual==manual)
end

local function sendDice(id,index,deadline,nextRoll)
    packet={id,math.min(index,15),deadline,nextRoll,dice=true}
    if index>=15 then packet[5],packet.extended=index,true end
    receive.PH_DiceState(index>=15 and 91 or 84)
    local state=gm.PHDiceState
    assert(#packet==0 and state.round==id and state.index==index and state.team==pl:Team())
    assert(state.deadline==deadline and state.nextRoll==nextRoll)
end

local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local ui = {}
function ui:Remove() self.removed=true end
function ui:ParentToHUD() self.hud=true end
function ui:SetSkin(s) self.skin=s end
function ui:SetKeyboardInputEnabled(v) self.keyboard=v end
function ui:SetMouseInputEnabled(v) self.mouse=v end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return not self.hidden end
function ui:SetSize(width,height) self.w,self.h=width,height end
function ui:GetWide() return self.w end
function ui:SetTall(height) self.h=height end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetImage(path) self.image=path end
function ui:SetText(s) self.text=s end
function ui:SetDark(v) self.dark=v end
function ui:SetFont(f) self.font=f end
function ui:SizeToContentsX() self.w=#self.text*7 end
function ui:SetContentAlignment(a) self.align=a end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent},{__index=ui})
    panels[#panels+1]=p
    return p
end
local env=setmetatable({
    GM=gm, GAMEMODE=gm, CLIENT=true, TEAM_HUNTERS=1, TEAM_PROPS=2, HUNTER_BLINDLOCK_TIME=30,
    LocalPlayer=function() return pl end, IsValid=valid, vgui={Create=create},
    ScrW=function() return w end, ScrH=function() return h end, CurTime=function() return now end,
    net={
        Receive=function(name,fn) receive[name]=fn end,
        ReadUInt=function(bits)
            local left=#packet-(packet.extended and 1 or 0)
            assert(bits==(left==0 and 7 or packet.dice and left==3 and 4 or 16))
            return table.remove(packet,1)
        end,
        ReadFloat=function()
            local left=#packet-(packet.extended and 1 or 0)
            assert(left==2 or left==1)
            return table.remove(packet,1)
        end
    },
    GetGlobalBool=function(key) assert(key=="InRound") return inRound end,
    GetGlobalInt=function(key) assert(key=="RoundNumber") return round end,
    GetGlobalFloat=function(key) assert(key=="RoundStartTime") return 14 end,
    util={ToMinutesSeconds=function(s) return ("%02d:%02d"):format(math.floor(s/60),math.floor(s)%60) end},
    input={LookupBinding=function(command) assert(command=="+attack2") return binding end},
    hook={Add=function(event,name,fn) if name=="PH_HUDNotices" then hooks[event]=fn end end,
        Remove=function(event,name)
            assert(event=="HUDPaint" and (name=="PH_HUDPaint" or name=="PH_OrbitHint"))
        end}
},{__index=_G})
local function reload()
    dofile("tests/support/localization.lua")(env)
    assert(loadfile(file:gsub("cl_round_hud","cl_derma"),"t",env))()
    assert(loadfile(file:gsub("cl_round_hud","sh_dice"),"t",env))()
    assert(loadfile(file:gsub("cl_round_hud","cl_dice"),"t",env))()
    assert(loadfile(file,"t",env))()
    assert(not gm.UpdateHUD_Alive and not gm.GetRoundBarOffset,"keep Fretta's original bar and placement")
end
reload()

local function check(at,...)
    now=at
    local before=#panels
    hooks.Think()
    assert(#panels==before,"reuse notices between frames")
    local expected,live,visible={},0,{}
    for _,s in ipairs({...}) do expected[s]=true end
    for _,p in ipairs(panels) do
        if valid(p) and p.class=="DPanel" then
            live=live+1
            assert(p.hud and p.skin=="Default" and p.mouse==false and p.keyboard==false)
            local label,image
            for _,child in ipairs(panels) do
                if child.parent==p and valid(child) then
                    if child.class=="DLabel" then assert(not label) label=child end
                    if child.class=="DImage" then assert(not image) image=child end
                end
            end
            assert(label and image and label.dark and label.font=="DermaDefaultBold","expected a stock Derma label and image")
            if p:IsVisible() then
                assert(expected[label.text],"unexpected notice "..tostring(label.text))
                assert(image.image and label:IsVisible() and image:IsVisible())
                assert(p.x>=0 and p.y>=0 and p.x+p.w<=w and p.y+p.h<=h,"notice off screen")
                assert(image.x+image.w<label.x and label.x+label.w<=p.w and label.h<=p.h,"clipped label")
                for _,q in ipairs(visible) do
                    assert(p.x+p.w<=q.x or q.x+q.w<=p.x or p.y+p.h<=q.y or q.y+q.h<=p.y,"notices overlap")
                end
                visible[#visible+1]=p
                if label.text:find("to exit orbit",1,true) then
                    assert(math.abs(p.x*2+p.w-w)<=1,"orbit hint off center")
                    assert(p.y+p.h/2==h-106,"orbit hint moved")
                    assert(p.y+p.h<h-32-48,"orbit hint overlaps original bar")
                elseif p==gm.PHHUDNotices.auto or p==gm.PHHUDNotices.manual then
                    assert(p.x+p.w==w-20 and p.y>h/2,"taunt notice outside lower right")
                    assert(p.y+p.h<h-32-48,"taunt notice overlaps original bar")
                    assert(label.text:find(p==gm.PHHUDNotices.auto and "Auto taunt" or "Manual taunt",1,true))
                elseif p==gm.PHHUDNotices.dice then
                    local release=gm.PHHUDNotices.release
                    assert(p.x==20 and p.y==(release:IsVisible() and 58 or 20),"dice timer overlaps release")
                else
                    assert(p.x==20 and p.y==20,"release notice moved")
                end
                expected[label.text]=nil
            end
        end
    end
    assert(live==5,"missing or duplicate HUD panels")
    assert(not next(expected),"missing notice "..tostring(next(expected)))
end

hooks.InitPostEntity()
local last="Hunters released in 00:01"
local ready="Ready or not, here we come!"
local orbit="Right-click to exit orbit"
check(43.75,last)
check(44,ready)
check(50.95,ready)
check(51)
inRound=false
check(43.75)
inRound=true
pl.team=2
pl.PHOrbit={}
local auto,manual="Auto taunt in 00:45","Manual taunt in 00:02"
-- An early packet must survive until the global round changes.
sendClock(4,88.5,45.5)
check(43.75,last,orbit)
round=4
for _,res in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(res)
    check(43.75,last,orbit,auto,manual)
    local notices=gm.PHHUDNotices
    assert(notices.auto.y+notices.auto.h<notices.manual.y)
end
env.g_ScoreBoard={IsVisible=function() return true end}
check(43.75)
env.g_ScoreBoard=nil
gm.ScoreboardVisible=true
check(43.75)
gm.ScoreboardVisible=false
check(43.75,last,orbit,auto,manual)
local lower=gm.PHHUDNotices.manual.y
check(45.49,ready,orbit,"Auto taunt in 00:44","Manual taunt in 00:01")
check(45.5,ready,orbit,"Auto taunt in 00:43")
assert(gm.PHHUDNotices.auto.y==lower,"expired cooldown left an empty row")
check(88.5,orbit)
sendClock(4,0,53)
check(51,orbit,manual)
sendClock(4,96,0)
check(51,orbit,auto)
sendClock(4,0,0)
check(51,orbit)
sendClock(4,651,53)
check(51,orbit,"Auto taunt in 10:00",manual)
round=5
check(51,orbit)
sendClock(5,96,53)
pl.removed=true
check(51)
pl.removed=false
pl.alive=false
check(51)
pl.alive,pl.observer=true,true
check(51)
pl.observer,pl.team=false,1
check(51)
pl.team,binding=2,"k"
check(51,"K to exit orbit",auto,manual)
inRound=false
check(43.75)
inRound=true

-- Refreshing Lua can happen without InitPostEntity being called again.
-- A Think can run on 7.3 panels with the same messages before OnReloaded.
check(51,"K to exit orbit",auto,manual)
for _,panel in pairs(gm.PHHUDNotices) do panel.noticeWidth=nil end
reload()
check(51,"K to exit orbit",auto,manual)
hooks.OnReloaded()
check(51,"K to exit orbit",auto,manual)
hooks.InitPostEntity()
check(51,"K to exit orbit",auto,manual)
sendClock(5,0,0)
check(51,"K to exit orbit")

-- Only the local player's live effect is visible. A new round can arrive
-- after the packet and the private cooldown may outlive the active effect.
binding="mouse2"
sendClock(6,89,46)
sendDice(6,5,56,104)
check(44,ready,orbit)
round=6
for _,res in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(res)
    check(44,ready,orbit,auto,manual,"Padded Shell   00:12")
    assert(gm.PHHUDNotices.dice.icon.image=="icon16/add.png")
end
flags.dice,flags.orbit,flags.taunts=false,false,false
check(44,ready)
flags.orbit=true
check(44,ready,orbit)
flags.orbit,flags.taunts=false,true
check(44,ready,auto,manual)
flags={}
gm.ScoreboardVisible=true
check(44)
gm.ScoreboardVisible=false
check(51,orbit,"Auto taunt in 00:38","Padded Shell   00:05")
check(56,orbit,"Auto taunt in 00:33")
sendClock(6,0,0)
pl.PHOrbit=nil
pl.team=1
check(54)
sendDice(6,8,66,114)
check(54,"Double Trouble   00:12")
assert(gm.PHHUDNotices.dice.icon.image=="icon16/delete.png")
pl.alive=false
check(54)
pl.alive,pl.observer=true,true
check(54)
pl.observer=false
inRound=false
check(54)
inRound=true
sendDice(6,0,0,114)
check(54)
sendDice(6,15,66,114)
check(54,"Low Profile   00:12")
sendDice(6,69,66,114)
check(54)

-- Measure the real Think callback over two seconds at 120 Hz. Warm up the
-- panels before counting so layout reads reflect only changes to the labels.
local benchmark=arg and arg[1]=="--benchmark"
local reads={}
local function count(obj,key,group)
    local original=obj[key]
    obj[key]=function(...)
        reads[group]=(reads[group] or 0)+1
        return original(...)
    end
end
count(env,"CurTime","time")
count(env,"GetGlobalInt","round")
for _,key in ipairs({"Team","Alive","IsObserver"}) do count(pl,key,"player") end
for _,key in ipairs({"ScrW","ScrH"}) do count(env,key,"screen") end
count(ui,"GetWide","width")
count(ui,"SetText","text")
count(ui,"SetPos","position")
local function sample(name)
    now=54
    hooks.Think()
    reads={}
    for i=1,240 do
        now=54+i/120
        hooks.Think()
    end
    if benchmark then
        print(("%s (240 frames) time=%d player=%d round=%d screen=%d width=%d text=%d position=%d")
            :format(name,reads.time or 0,reads.player or 0,reads.round or 0,reads.screen or 0,
                reads.width or 0,reads.text or 0,reads.position or 0))
    else
        assert(reads.time==240 and not reads.position)
    end
end
gm.PHDiceState=nil
pl.team,pl.PHOrbit=2,{}
sendClock(round,90,60)
sample("Orbit and taunts")
if not benchmark then
    assert(reads.player==720 and reads.screen==480 and reads.round==240,"repeated notice state checks")
    assert(reads.text==4 and reads.width==4,"only measure labels when their seconds change")
end
check(56,orbit,"Auto taunt in 00:34","Manual taunt in 00:04")
pl.PHOrbit=nil
sample("Taunts only")
check(56,"Auto taunt in 00:34","Manual taunt in 00:04")
sendClock(round,52,52)
sample("Expired taunts")
if not benchmark then
    assert(not reads.player and not reads.round and not reads.screen and not reads.width and not reads.text,
        "expired notices should skip eligibility and layout")
end
check(56)
pl.team,gm.PHTauntClock=1,nil
sample("Hunter")
if not benchmark then assert(not reads.player and not reads.screen,"Hunter without any Prop notices") end
check(56)
print("PASS original info bar, Derma notices, release, TAB, orbit, taunt deadlines, dice, eligibility and reload")
