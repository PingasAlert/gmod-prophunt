-- Lua 5.4. Exercise the client notices and the clearance below Fretta's round bar.
local file = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_round_hud.lua"
local gm, hooks, panels = {}, {}, {}
local pl = {team=1, alive=true}
function pl:Team() return self.team end
function pl:Alive() return self.alive end
function pl:IsObserver() return self.observer end
local w,h,now = 1280,720,0
local inRound,binding = true,"mouse2"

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
    GetGlobalBool=function(key) assert(key=="InRound") return inRound end,
    GetGlobalFloat=function(key) assert(key=="RoundStartTime") return 14 end,
    util={ToMinutesSeconds=function(s) return ("%02d:%02d"):format(math.floor(s/60),math.floor(s)%60) end},
    input={LookupBinding=function(command) assert(command=="+attack2") return binding end},
    hook={Add=function(event,name,fn) if name=="PH_HUDNotices" then hooks[event]=fn end end,
        Remove=function(event,name)
            assert(event=="HUDPaint" and (name=="PH_HUDPaint" or name=="PH_OrbitHint"))
        end}
},{__index=_G})
local function reload()
    assert(loadfile(file,"t",env))()
    assert(not gm.UpdateHUD_Alive,"keep Fretta's original bar")
end
reload()
assert(gm:GetRoundBarOffset(330)==0)
w,h=1920,1080
assert(gm:GetRoundBarOffset(330)==0)
w,h=640,480
assert(32+gm:GetRoundBarOffset(330)>=48+4,"Hunter bar clears native SMG ammo")
pl.team=2
assert(gm:GetRoundBarOffset(240)==0,"no lift for a short Prop bar")
for _,res in ipairs({{640,480},{800,600},{1024,768},{1280,1024},{1280,720},{1920,1080},{3440,1440},{3840,2160}}) do
    w,h=table.unpack(res)
    for id=1,2 do
        pl.team=id
        for _,barWidth in ipairs({240,330,364}) do
            local inset=32+gm:GetRoundBarOffset(barWidth)
            local side=math.ceil((id==1 and 250 or 118)*h/480)
            assert((w-barWidth)/2>=side+8 or inset>=math.ceil(h/10)+6, "native HUD overlap")
        end
    end
end
w,h=640,480

local function check(at,...)
    now=at
    local before=#panels
    hooks.Think()
    assert(#panels==before,"reuse notices between frames")
    local expected,live={},0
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
                if label.text:find("to exit orbit",1,true) then
                    assert(math.abs(p.x*2+p.w-w)<=1,"orbit hint off center")
                    assert(p.y+p.h<h-env.g_FrettaHUD.BottomSpace,"orbit hint overlaps lifted bar")
                end
                expected[label.text]=nil
            end
        end
    end
    assert(live==2,"missing or duplicate HUD panels")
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
env.g_FrettaHUD={BottomSpace=110}
pl.PHOrbit={}
check(43.75,last,orbit)
env.g_ScoreBoard={IsVisible=function() return true end}
check(43.75)
env.g_ScoreBoard=nil
gm.ScoreboardVisible=true
check(43.75)
gm.ScoreboardVisible=false
check(43.75,last,orbit)
pl.alive=false
check(51)
pl.alive,pl.observer=true,true
check(51)
pl.observer,pl.team=false,1
check(51)
pl.team,binding=2,"k"
check(51,"K to exit orbit")
inRound=false
check(43.75)
inRound=true

-- Refreshing Lua can happen without InitPostEntity being called again.
reload()
hooks.OnReloaded()
check(51,"K to exit orbit")
hooks.InitPostEntity()
check(51,"K to exit orbit")
print("PASS Fretta round bar clearance, stock Derma notices, release, TAB, orbit and reload")
