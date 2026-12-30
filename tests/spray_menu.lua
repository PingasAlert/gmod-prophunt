-- Lua 5.4. Exercise the Derma menu without changing real client settings.
local s = {Catalog={}, StockCount=6, Personal=1, HasActive=false}
s.Motions, s.DefaultMotion = {"Still","Pulse","Spin","Sway","Bounce","Slide","Orbit"}, 2
local gm, ui, vars = {PHSprays=s}, {}, {}
function gm:FeatureEnabled(key) assert(key=="sprays") return not self.disabled end
local sw, sh, now, voting = 640, 480, 0, false
local sounds,frameNumber={},1
local calls, writes, notices, draws = {}, 0, 0, 0
local account, updates = {}, 0
function gm:WhenMenuPreferencesReady(callback) return callback() end
function gm:GetMenuPreference(key, fallback)
    return account[key] or fallback
end
function gm:SetMenuPreference(key, value)
    assert((key=="sprayDesign" or key=="sprayColor" or key=="sprayMotion") and type(value)=="string")
    account[key], updates=value,updates+1
end
local function convar(key, value, save, public)
    assert(save and not public)
    local v = {value=value}
    vars[key] = v
    function v:GetString() return self.value end
    function v:SetString(text) self.value=text writes=writes+1 end
    return v
end
local function noop() end
local function create(class, parent)
    local item = setmetatable({class=class, children={}, parent=parent}, {__index=ui})
    if parent then table.insert(parent.children, item) end
    return item
end
for method in ("SetFont SetIcon SetDark SetBright SetSkin SetTitle SetScreenLock " ..
    "SetContentAlignment MakePopup Center Think InvalidateLayout"):gmatch("%S+") do ui[method]=noop end
function ui:SetText(t) self.text=t end
function ui:SetTooltip(t) self.tooltip=t end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:SetEnabled(b) self.enabled=b end
function ui:SetVisible(b) self.hidden=not b end
-- DHScrollBar notifies the parent with a negative pixel offset.
function ui:SetHideButtons(b) self.noArrows=b end
function ui:GetScroll() return self.scroll or 0 end
function ui:SetUp(width,canvas)
    self.limit=math.max(0,canvas-width)
    self.scroll=math.min(self:GetScroll(),self.limit)
    self:SetVisible(self.limit>0)
end
function ui:SetScroll(px)
    self.scroll=math.max(0,math.min(self.limit,px))
    if not self.hidden then self.parent:OnHScroll(-self.scroll) end
end
function ui:OnMouseWheeled(delta)
    local old=self:GetScroll()
    self:SetScroll(old-50*delta)
    return old~=self:GetScroll()
end
function ui:Close() self:OnClose() self.removed=true self:OnRemove() end
function ui:SetColor(c) if self.ValueChanged then self:ValueChanged(c) end end
function ui:SetPalette(b) self.palette=b end
function ui:SetAlphaBar(b) self.alpha=b end
function ui:SetWangs(b) self.numbers=b end
function ui:SetSortItems(b) self.sorted=b end
function ui:AddChoice(name)
    self.choices=self.choices or {}
    table.insert(self.choices,name)
end
function ui:ChooseOptionID(index)
    self.text=assert(self.choices[index])
    if self.OnSelect then self:OnSelect(index,self.text) end
end

local function color(r,g,b,a) return {r=r, g=g, b=b, a=a} end
local function rgba(c) return ("%d %d %d %d"):format(c.r,c.g,c.b,c.a) end
local function catalog(n)
    s.Catalog={}
    for i=1,n do s.Catalog[i]={name="Design "..i, key="art"..i, custom=i>s.StockCount} end
end
function s.Available(i) return i~=8 and not (s.noSpray and i==s.Personal) end
function s.Draw(i,x,y,size,time,tint,owner,motion)
    assert(s.Catalog[i] and s.Available(i) and tint==gm.PHSprayMenu.tint and time==now)
    assert(owner==nil and s.Motions[motion] and motion==gm.PHSprayMenu.motion)
    assert(size>0 and x>=size/2 and y>=size/2)
    draws=draws+1
end
function s.CanPlace() return not s.blocked, s.blocked, s.kind end
function s.Place(i,tint,motion) table.insert(calls, "place "..i.." "..rgba(tint).." "..s.Motions[motion]) end
function s.Remove() table.insert(calls,"remove") end
function s.Request() table.insert(calls,"sync") end
local function time() return now end
local env=setmetatable({
    GM=gm,GAMEMODE=gm, Color=color, CreateClientConVar=convar, vgui={Create=create},
    ScrW=function() return sw end, ScrH=function() return sh end,
    IsValid=function(v) return v and not v.removed end, CurTime=time,RealTime=time,
    FrameNumber=function() return frameNumber end,
    GetGlobalBool=function(key) assert(key=="InGamemodeVote") return voting end,
    math=setmetatable({Clamp=function(n,l,h) return math.max(l, math.min(n,h)) end},{__index=math}),
    Material=noop, surface={SetDrawColor=noop,SetMaterial=noop,DrawTexturedRectUV=noop,DrawRect=noop,DrawOutlinedRect=noop,
        SetFont=noop,GetTextSize=function(t) return #t*6,14 end,
        PlaySound=function(path) sounds[#sounds+1]=path end}, draw={SimpleText=noop},
    notification={AddLegacy=function() notices=notices+1 end}
},{__index=_G})
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
dofile("tests/support/localization.lua")(env)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_spray_menu.lua","t",env))()
local function check(panel)
    for _,p in ipairs(panel.children) do
        if not p.hidden then
            assert(p.y>=0 and p.w>0 and p.h>0 and p.y+p.h<=panel.h, p.class)
            if panel==gm.PHSprayMenu.strip then
                assert(p.x+p.w>0 and p.x<panel.w and p.entry==s.Catalog[p.index],"stale or offscreen tile")
            else
                assert(p.x>=0 and p.x+p.w<=panel.w,p.class)
            end
            if p.Paint then p:Paint(p.w,p.h) end
            if p.PaintOver then p:PaintOver(p.w,p.h) end
            check(p)
        end
    end
end
local function tile(f,index)
    for _,b in ipairs(f.tiles) do
        if b.index==index and not b.hidden then return b end
    end
    error("design not visible: "..index)
end
local function checkTray(f)
    assert(f.bar.class=="DHScrollBar" and f.bar.noArrows and not f.prev and not f.next)
    assert(not f.heading.text:find("/") and #f.tiles==7)
    assert(f.strip.y+f.strip.h<f.bar.y and f.bar.y+f.bar.h<f.name.y)
    assert(f.motionBox.x+f.motionBox.w<f.cooldown.x and f.motionBox.w>=100)
    assert(f.cooldown.y==f.place.y and f.cooldown.w>=108 and f.cooldown.x+f.cooldown.w<f.place.x)
end
catalog(6)
gm.disabled=true
assert(not gm:OpenSprays() and not gm.PHSprayMenu and #calls==0)
gm.disabled=false
local f=gm:OpenSprays()
assert(#sounds==1 and sounds[1]=="garrysmod/ui_click.wav")
frameNumber=frameNumber+1
assert(gm:OpenSprays()==f and #calls==1 and calls[1]=="sync")
assert(f.index==1 and f.bar.hidden and f.place.enabled and not f.remove.enabled and writes==0)
assert(f.mixer.class=="DColorMixer" and f.mixer.numbers and f.mixer.alpha)
assert(f.motionBox.class=="DComboBox" and f.motionBox.sorted==false and f.motionBox.text=="Pulse")
assert(f.motion==s.DefaultMotion and vars.ph_spray_motion.value=="Pulse" and #f.motionBox.choices==#s.Motions)
assert(rgba(f.tint)=="255 255 255 255" and f.heading.text=="Garry's Mod sprays")
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    sw,sh=size[1],size[2]
    f:Think()
    assert(f.w<=sw-16 and f.h<=sh-144)
    draws=0
    check(f)
    assert(draws==7)
    assert(f.mixer.h>=(f.mixer.palette and 175 or 92) and f.mixer.w>=225)
    assert(f.preview.y==f.mixer.y and f.preview.h==f.mixer.h)
    assert(f.preview.x+f.preview.w<f.mixer.x and f.tiles[1].y+f.tiles[1].h<f.name.y)
    assert(f.motionBox.y==f.remove.y and f.motionLabel.y==f.remove.y and f.remove.y>f.body.y+f.body.h)
    assert(f.remove.x+f.remove.w<f.motionLabel.x and f.motionLabel.x+f.motionLabel.w<f.motionBox.x)
    checkTray(f)
end
for i,name in ipairs(s.Motions) do
    f.motionBox:ChooseOptionID(i)
    assert(f.motion==i and vars.ph_spray_motion.value==name and writes==i)
    draws=0
    check(f)
    assert(draws==7 and #calls==1)
end
assert(#sounds==1,"refocus, layout or programmatic motion selection played a sound")
f.tiles[3]:DoClick()
assert(#sounds==2 and sounds[2]=="ui/buttonclickrelease.wav")
frameNumber=frameNumber+1
f.mixer:SetColor(color(48,96,140,227))
assert(#sounds==2,"changing tint played a sound")
assert(writes==9 and f.index==3 and rgba(f.tint)=="48 96 140 227")
assert(vars.ph_spray_color.value=="48 96 140 227")
assert(account.sprayColor=="48 96 140 227" and account.sprayDesign=="art3")
assert(account.sprayMotion=="Orbit" and updates==writes)
s.blocked="Wait until the Hunters are released."
f:Think()
f.place:DoClick()
assert(not f.place.enabled and f.status.text==s.blocked and f.cooldown.text=="" and #calls==1)
s.blocked=nil
f.place:DoClick()
f.place:DoClick()
f:SprayStatus(0,"")
assert(#calls==2 and calls[2]=="place 3 48 96 140 227 Orbit" and f.pending and not f.place.enabled)
f:SprayStatus(3,"Aim at a wall.")
assert(not f.pending and f.place.enabled and f.status.text=="Aim at a wall.")
f.place:DoClick()
now=6
f:Think()
assert(not f.pending and f.place.enabled and calls[4]=="sync")
f.place:DoClick()
s.HasActive=true
f:SprayStatus(1,"")
assert(not gm.PHSprayMenu and notices==1)

local old=f
s.blocked,s.kind="Spray again in 18s.","cooldown"
f=gm:OpenSprays()
old:OnRemove()
old.tiles[1]:DoClick()
old.mixer:SetColor(color(1,2,3,4))
old.motionBox:ChooseOptionID(1)
assert(f.motion==7 and f.motionBox.text=="Orbit" and vars.ph_spray_motion.value=="Orbit")
assert(gm.PHSprayMenu==f and f.index==3 and rgba(f.tint)=="48 96 140 227" and writes==9)
assert(f.remove.enabled and not f.place.enabled)
assert(f.cooldown.text==s.blocked and f.status.text=="" and f.place.text=="Replace spray")
f:SprayStatus(3,s.blocked)
s.blocked="Spray again in 17s."
f:Think()
assert(f.cooldown.text==s.blocked and f.status.text=="","frozen server countdown")
f.remove:DoClick()
assert(calls[#calls]=="remove" and not f.remove.enabled)
f:SprayStatus(3,"You have no spray to remove.")
assert(f.status.text=="You have no spray to remove." and f.cooldown.text==s.blocked)
f.remove:DoClick()
s.HasActive=false
f:SprayStatus(2,"Spray removed.")
assert(not f.pending and not f.remove.enabled and f.status.text=="Spray removed.")
assert(f.cooldown.text==s.blocked and f.place.text=="Place spray")

catalog(70)
f:RefreshCatalog()
assert(not f.bar.hidden and f.bar:GetScroll()==0)
assert(f.strip:OnMouseWheeled(-1) and f.bar:GetScroll()==50)
assert(f.tiles[1].x==-50 and f.tiles[7].x+f.tiles[7].w>f.strip.w)
check(f)
assert(f.strip:OnMouseWheeled(1) and f.bar:GetScroll()==0)
local held=f.tiles[1]
held.Depressed=true
held:OnDepressed()
f.bar:SetScroll(f.step*s.StockCount)
held:DoClick()
held.Depressed=nil
assert(f.index==3 and writes==9,"recycled a held tile")
f:RefreshCatalog()
assert(f.bar:GetScroll()==f.step*s.StockCount and not f.tiles[2].enabled)
f.tiles[2]:DoClick()
assert(f.index==3 and writes==9)
f.tiles[1]:DoClick()
assert(f.index==7 and f.heading.text:find("Server designs"))
s.blocked,s.kind=nil,nil
local count=#calls
f.mixer:SetColor(color(444,-10,155.9,0))
assert(rgba(f.tint)=="255 0 155 0" and not f.place.enabled and f.status.text:find("opacity") and f.cooldown.text=="")
f.place:DoClick()
assert(count==#calls)
f.mixer:SetColor(color(111,42,190,65))
f.motionBox:ChooseOptionID(1)
check(f)
f.place:DoClick()
assert(calls[#calls]=="place 7 111 42 190 65 Still")
f:SprayStatus(3,"No room.")
f.reset:DoClick()
assert(rgba(f.tint)=="255 255 255 255" and vars.ph_spray_color.value=="255 255 255 255")
f.bar:SetScroll(100000)
assert(f.bar:GetScroll()==f.bar.limit and f.tiles[7].hidden)
tile(f,#s.Catalog):DoClick()
assert(vars.ph_spray_design.value=="art70")
check(f)
catalog(6)
f:RefreshCatalog()
assert(f.index==1 and f.bar.hidden and f.bar:GetScroll()==0 and vars.ph_spray_design.value=="art70")
catalog(70)
f:RefreshCatalog()
assert(f.index==70 and tile(f,70).enabled)
-- A saved server entry can be listed but absent on this client. Keep it
-- selected without sending a different image or overwriting preferences.
account.sprayDesign="art8"
f.untilTime=0
local requests,edits=#calls,writes
f:RefreshCatalog()
assert(f.index==8 and not tile(f,8).enabled and not f.place.enabled and f.status.text:find("installed"))
f.place:DoClick()
assert(not f.pending and #calls==requests and writes==edits and account.sprayDesign=="art8")
account.sprayDesign="art70"
-- A strip can cross the boundary between stock and server artwork. Changing
-- the number of included designs must not introduce gaps or stale indices.
local columns=#f.tiles-1
s.StockCount=columns*3+1
catalog(s.StockCount+64)
f:RefreshCatalog()
assert(f.index==70 and tile(f,70).enabled)
f.bar:SetScroll(f.bar.limit)
assert(tile(f,#s.Catalog)==f.tiles[columns])
f.bar:SetScroll((s.StockCount-columns)*f.step)
assert(f.heading.text:find("Garry's Mod") and tile(f,s.StockCount)==f.tiles[columns])
local before=writes
f.tiles[columns+1]:DoClick()
assert(writes==before)
f.strip:OnMouseWheeled(-1)
assert(f.heading.text:find("Game and server") and tile(f,s.StockCount+1).entry.custom)
f.bar:SetScroll(f.step*s.StockCount)
assert(f.tiles[1].index==s.StockCount+1 and f.heading.text:find("Server designs"))
sw,sh=1920,1080
f:Think()
assert(f.tiles[1].index==s.StockCount+1 and f.tiles[1].x==0)
checkTray(f)
check(f)
f:Close()
-- No server snapshot yet, so use the archived settings.
account={}
vars.ph_spray_color.value="-5 300 12 0"
f=gm:OpenSprays()
assert(f.motion==1 and f.motionBox.text=="Still" and writes==before)
assert(rgba(f.tint)=="0 255 12 0" and not f.place.enabled)
f:Close()
vars.ph_spray_color.value="invalid color"
vars.ph_spray_motion.value="unknown"
f=gm:OpenSprays()
assert(f.motion==s.DefaultMotion and f.motionBox.text=="Pulse" and writes==before)
assert(rgba(f.tint)=="255 255 255 255" and writes==before)
vars.ph_spray_design.value=""
s.noSpray=true
f:RefreshCatalog()
assert(f.index==1 and not f.place.enabled and f.status.text:find("Multiplayer"))
check(f)
-- A native file can arrive or be disabled without a catalog packet. Keep
-- the current preview in sync, even when the personal tile is offscreen.
s.noSpray=false
f:Think()
assert(f.index==1 and f.place.enabled and f.tiles[1].enabled)
check(f)
f.bar:SetScroll(f.step*6)
local sent=#calls
s.noSpray=true
f.place:DoClick()
assert(#calls==sent and not f.pending and not f.place.enabled and f.status.text:find("Multiplayer"))
assert(f.tiles[1].index==7 and f.index==1)
s.noSpray=false
f:Think()
assert(f.tiles[1].index==7 and f.index==1 and f.place.enabled and writes==before)
f.bar:SetScroll(0)
f.tiles[2]:DoClick()
local afterChoice=writes
s.noSpray=true
f:Think()
assert(not f.tiles[1].enabled and f.place.enabled and f.index==2)
s.noSpray=false
f:Think()
assert(f.tiles[1].enabled and f.index==2 and writes==afterChoice)
before=writes
voting=true
f:Think()
assert(not gm.PHSprayMenu and not gm:OpenSprays())

-- A saved server design may arrive after the picker opens. Neither the
-- temporary default nor a catalog refresh should write preferences.
voting=false
vars.ph_spray_design.value=""
account={sprayDesign="art70",sprayColor="0 108 250 66",sprayMotion="Slide"}
catalog(s.StockCount)
f=gm:OpenSprays()
assert(f.index==1 and f.motion==6 and rgba(f.tint)=="0 108 250 66")
catalog(s.StockCount+64)
f:RefreshCatalog()
assert(f.index==70 and tile(f,70).enabled and f.motionBox.text=="Slide")
assert(writes==before and updates==before and account.sprayDesign=="art70")
assert(vars.ph_spray_design.value=="" and vars.ph_spray_motion.value=="unknown")
assert(vars.ph_spray_color.value=="invalid color")
f.reset:DoClick()
assert(account.sprayColor=="255 255 255 255" and vars.ph_spray_color.value==account.sprayColor)
assert(account.sprayMotion=="Slide" and account.sprayDesign=="art70" and updates==before+1)

-- F1 builds the shared picker on first visit. Derma fires the change
-- callback before it switches the active tab or sizes its new panel.
local function mainMenu()
    local frame=create("DFrame")
    gm.PHMainMenu=frame
    local tabs=create("DPropertySheet",frame)
    frame.tabs=tabs
    tabs.guide, tabs.changes={}, 0
    tabs.active=tabs.guide
    function tabs:AddSheet(title,panel,icon)
        assert(title=="Moving Sprays" and panel==frame.sprays and icon=="icon16/paintbrush.png")
        return {Tab={}}
    end
    function tabs:GetActiveTab() return self.active end
    function tabs:OnActiveTabChanged() self.changes=self.changes+1 end
    function tabs:SetActiveTab(tab)
        if self.active==tab then return end
        self:OnActiveTabChanged(self.active,tab)
        self.active=tab
    end
    function frame:OnClose() gm.PHMainMenu=nil end
    function frame:OnRemove()
        local panel=self.sprays
        if panel and panel.OnRemove then panel:OnRemove() end
    end
    gm:AddSpraysTab(frame)
    return frame, tabs, frame.sprays
end
local syncs, prefs=#calls,writes
sounds,frameNumber={},frameNumber+1
local frame, tabs, panel=mainMenu()
assert(f.removed and not gm.PHSprayMenu and not panel.body and #calls==syncs)
assert(panel.class=="DPanel" and panel.tab and tabs.active==tabs.guide)
tabs:SetActiveTab(panel.tab)
assert(gm.PHSprayMenu==panel and not panel.cancel and tabs.changes==1)
assert(#sounds==0,"moving the standalone picker into F1 played an extra sound")
assert(#calls==syncs+1 and calls[#calls]=="sync" and writes==prefs)
assert(panel.index==70 and panel.motionBox.text=="Slide")
for _,size in ipairs({{592,284},{680,290},{940,550}}) do
    panel:SetSize(size[1],size[2])
    panel:PerformLayout(panel.w,panel.h)
    panel:Think()
    check(panel)
    checkTray(panel)
    assert(tile(panel,70).enabled)
    assert(panel.mixer.h>=(panel.mixer.palette and 175 or 92) and panel.mixer.w>=225)
    assert(panel.remove.y>panel.body.y+panel.body.h and panel.motionBox.x+panel.motionBox.w<panel.place.x)
end
panel.bar:SetScroll(64*panel.step)
tile(panel,67):DoClick()
panel.mixer:SetColor(color(55,66,77,88))
panel.motionBox:ChooseOptionID(3)
panel.place:DoClick()
assert(calls[#calls]=="place 67 55 66 77 88 Spin" and panel.pending)
tabs:SetActiveTab(tabs.guide)
panel:SprayStatus(1,"")
assert(not panel.pending and not frame.removed and tabs.active==tabs.guide)
assert(gm:OpenSprays()==panel and tabs.active==panel.tab and tabs.changes==3)
assert(panel.index==67 and #calls==syncs+2 and writes==prefs+3)
panel.place:DoClick()
panel:SprayStatus(1,"")
assert(frame.removed and not gm.PHMainMenu and not gm.PHSprayMenu)

frame,tabs,panel=mainMenu()
gm:OpenSprays()
gm.disabled=true
panel:Close()
assert(not gm.PHSprayMenu and not frame.removed and not gm:OpenSprays())
frame:Close()
gm.disabled=false
f=gm:OpenSprays()
panel:OnRemove()
assert(gm.PHSprayMenu==f and f.class=="DFrame" and f.index==67)
-- Only the narrow tile may abbreviate the name. The selected design,
-- full caption and tooltip survive resizing in either direction.
local item=s.Catalog[s.StockCount]
item.name,item.shortName="Noughts and Crosses","Tic-tac-toe"
f.bar:SetScroll((s.StockCount-columns)*f.step)
local tileButton=tile(f,s.StockCount)
tileButton:DoClick()
before=writes
for _,width in ipairs({640,1920,640}) do
    sw=width
    f:Think()
    assert(tile(f,s.StockCount)==tileButton and tileButton.text==(width==640 and item.shortName or item.name))
    assert(tileButton.tooltip==item.name and f.name.text==item.name and writes==before)
end
-- Choosing the next tile can clear feedback, but the server still owns
-- the placement of the previously submitted design until its reply.
f.place:DoClick()
local deadline,requestsBefore,noticesBefore=f.untilTime,#calls,notices
assert(f.pending and deadline>now)
f.tiles[1]:DoClick()
now=now+0.3
f:Think()
assert(f.index~=s.StockCount and f.pending and f.untilTime==deadline and not f.place.enabled)
assert(#calls==requestsBefore,"a selection change triggered a spurious request timeout")
f:SprayStatus(1,"")
assert(f.removed and not gm.PHSprayMenu and notices==noticesBefore+1)

-- Hiding a design compacts the gallery, never its wire index or saved key.
catalog(9)
s.StockCount=6
account.sprayDesign="art4"
f=gm:OpenSprays()
before=writes
local editsBefore=updates
local pressed=tile(f,4)
pressed.Depressed=true
pressed:OnDepressed()
s.Catalog[1].disabled,s.Catalog[4].disabled=true,true
f:RefreshCatalog()
pressed:DoClick()
pressed.Depressed=false
assert(f.index==2 and f.tiles[1].index==2 and f.tiles[3].index==5 and f.stock==4)
assert(writes==before and updates==editsBefore and account.sprayDesign=="art4")
for _,item in ipairs(s.Catalog) do item.disabled=true end
f:RefreshCatalog()
f:Think()
local noCalls=#calls
f.place:DoClick()
assert(#calls==noCalls and not f.place.enabled and not f.index and f.bar.hidden)
assert(f.status.text:find("No spray designs") and writes==before)
for _,b in ipairs(f.tiles) do assert(b.hidden) end
check(f)
s.Catalog[4].disabled,s.Catalog[7].disabled=false,false
f:RefreshCatalog()
assert(f.index==4 and f.tiles[1].index==4 and writes==before and updates==editsBefore)
tile(f,7):DoClick()
f.place:DoClick()
assert(calls[#calls]:find("^place 7 ") and account.sprayDesign=="art7" and writes==before+1)
print("PASS standalone and F1 spray galleries, motion previews and preferences, RGBA, resize, placement, removal, cooldown and recovery")
