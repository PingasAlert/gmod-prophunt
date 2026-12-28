-- Lua 5.4. Exercise the Derma menu without changing real client settings.
local s = {Catalog={}, StockCount=6, Personal=1, HasActive=false}
s.Motions, s.DefaultMotion = {"Still","Pulse","Spin","Sway","Bounce","Slide","Orbit"}, 2
local gm, ui, vars = {PHSprays=s}, {}, {}
function gm:FeatureEnabled(key) assert(key=="sprays") return not self.disabled end
local sw, sh, now, voting = 640, 480, 0, false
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
    local item = setmetatable({class=class, children={}}, {__index=ui})
    if parent then table.insert(parent.children, item) end
    return item
end
for method in ("SetFont SetIcon SetDark SetBright SetSkin SetTitle SetTooltip SetScreenLock " ..
    "SetContentAlignment MakePopup Center Think InvalidateLayout"):gmatch("%S+") do ui[method]=noop end
function ui:SetText(t) self.text=t end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:SetEnabled(b) self.enabled=b end
function ui:SetVisible(b) self.hidden=not b end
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
function s.CanPlace() return not s.blocked, s.blocked end
function s.Place(i,tint,motion) table.insert(calls, "place "..i.." "..rgba(tint).." "..s.Motions[motion]) end
function s.Remove() table.insert(calls,"remove") end
function s.Request() table.insert(calls,"sync") end
local function time() return now end
local env=setmetatable({
    GM=gm,GAMEMODE=gm, Color=color, CreateClientConVar=convar, vgui={Create=create},
    ScrW=function() return sw end, ScrH=function() return sh end,
    IsValid=function(v) return v and not v.removed end, CurTime=time,RealTime=time,
    GetGlobalBool=function(key) assert(key=="InGamemodeVote") return voting end,
    math=setmetatable({Clamp=function(n,l,h) return math.max(l, math.min(n,h)) end},{__index=math}),
    Material=noop, surface={SetDrawColor=noop,SetMaterial=noop,DrawTexturedRectUV=noop,DrawRect=noop,DrawOutlinedRect=noop}, draw={SimpleText=noop},
    notification={AddLegacy=function() notices=notices+1 end}
},{__index=_G})
assert(loadfile("addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_spray_menu.lua","t",env))()
local function check(panel)
    for _,p in ipairs(panel.children) do
        if not p.hidden then
            assert(p.x>=0 and p.y>=0 and p.w>0 and p.h>0)
            assert(p.x+p.w<=panel.w and p.y+p.h<=panel.h, p.class)
            if p.Paint then p:Paint(p.w,p.h) end
            if p.PaintOver then p:PaintOver(p.w,p.h) end
            check(p)
        end
    end
end
catalog(6)
gm.disabled=true
assert(not gm:OpenSprays() and not gm.PHSprayMenu and #calls==0)
gm.disabled=false
local f=gm:OpenSprays()
assert(gm:OpenSprays()==f and #calls==1 and calls[1]=="sync")
assert(f.index==1 and f.next.hidden and f.place.enabled and not f.remove.enabled and writes==0)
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
    assert(f.motionBox.x+f.motionBox.w<f.place.x and f.motionBox.w>=100)
end
for i,name in ipairs(s.Motions) do
    f.motionBox:ChooseOptionID(i)
    assert(f.motion==i and vars.ph_spray_motion.value==name and writes==i)
    draws=0
    check(f)
    assert(draws==7 and #calls==1)
end
f.tiles[3]:DoClick()
f.mixer:SetColor(color(48,96,140,227))
assert(writes==9 and f.index==3 and rgba(f.tint)=="48 96 140 227")
assert(vars.ph_spray_color.value=="48 96 140 227")
assert(account.sprayColor=="48 96 140 227" and account.sprayDesign=="art3")
assert(account.sprayMotion=="Orbit" and updates==writes)
s.blocked="Hunters released in 10s"
f:Think()
f.place:DoClick()
assert(not f.place.enabled and f.status.text==s.blocked and #calls==1)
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
s.blocked="Next spray in 18s."
f=gm:OpenSprays()
old:OnRemove()
old.tiles[1]:DoClick()
old.mixer:SetColor(color(1,2,3,4))
old.motionBox:ChooseOptionID(1)
assert(f.motion==7 and f.motionBox.text=="Orbit" and vars.ph_spray_motion.value=="Orbit")
assert(gm.PHSprayMenu==f and f.index==3 and rgba(f.tint)=="48 96 140 227" and writes==9)
assert(f.remove.enabled and not f.place.enabled)
f.remove:DoClick()
assert(calls[#calls]=="remove" and not f.remove.enabled)
s.HasActive=false
f:SprayStatus(2,"Spray removed.")
assert(not f.pending and not f.remove.enabled and f.status.text=="Spray removed.")

catalog(70)
f:RefreshCatalog()
f.next:DoClick()
f:RefreshCatalog()
assert(f.page==2 and not f.tiles[2].enabled)
f.tiles[2]:DoClick()
assert(f.index==3 and writes==9)
f.tiles[1]:DoClick()
assert(f.index==7 and f.heading.text:find("Server designs"))
s.blocked=nil
local count=#calls
f.mixer:SetColor(color(444,-10,155.9,0))
assert(rgba(f.tint)=="255 0 155 0" and not f.place.enabled and f.status.text:find("opacity"))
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
for _=1,12 do f.next:DoClick() end
assert(f.page==12 and f.tiles[5].hidden and not f.next.enabled)
f.tiles[4]:DoClick()
assert(vars.ph_spray_design.value=="art70")
check(f)
catalog(6)
f:RefreshCatalog()
assert(f.index==1 and vars.ph_spray_design.value=="art70")
catalog(70)
f:RefreshCatalog()
assert(f.index==70 and f.page==12)
-- A saved server entry can be listed but absent on this client. Keep it
-- selected without sending a different image or overwriting preferences.
account.sprayDesign="art8"
f.untilTime=0
local requests,edits=#calls,writes
f:RefreshCatalog()
assert(f.index==8 and f.page==2 and not f.place.enabled and f.status.text:find("installed"))
f.place:DoClick()
assert(not f.pending and #calls==requests and writes==edits and account.sprayDesign=="art8")
account.sprayDesign="art70"
-- A short last stock page must never contain a server design.
s.StockCount=16
catalog(80)
f:RefreshCatalog()
assert(f.index==70 and f.page==12)
f.next:DoClick()
f.next:DoClick()
assert(f.page==14 and f.tiles[4].index==80 and f.tiles[5].hidden)
for _=1,11 do f.prev:DoClick() end
assert(f.page==3 and f.heading.text:find("Garry's Mod") and f.tiles[6].hidden)
local before=writes
f.tiles[6]:DoClick()
assert(writes==before)
f.next:DoClick()
assert(f.page==4 and f.tiles[1].index==17 and f.heading.text:find("Server designs"))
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
-- the current preview in sync, even while browsing another page.
s.noSpray=false
f:Think()
assert(f.index==1 and f.place.enabled and f.tiles[1].enabled)
check(f)
f.next:DoClick()
local sent=#calls
s.noSpray=true
f.place:DoClick()
assert(#calls==sent and not f.pending and not f.place.enabled and f.status.text:find("Multiplayer"))
assert(f.page==2 and f.index==1)
s.noSpray=false
f:Think()
assert(f.page==2 and f.index==1 and f.place.enabled and writes==before)
f.prev:DoClick()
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
catalog(16)
f=gm:OpenSprays()
assert(f.index==1 and f.motion==6 and rgba(f.tint)=="0 108 250 66")
catalog(80)
f:RefreshCatalog()
assert(f.index==70 and f.page==12 and f.motionBox.text=="Slide")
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
local frame, tabs, panel=mainMenu()
assert(f.removed and not gm.PHSprayMenu and not panel.body and #calls==syncs)
assert(panel.class=="DPanel" and panel.tab and tabs.active==tabs.guide)
tabs:SetActiveTab(panel.tab)
assert(gm.PHSprayMenu==panel and not panel.cancel and tabs.changes==1)
assert(#calls==syncs+1 and calls[#calls]=="sync" and writes==prefs)
assert(panel.index==70 and panel.motionBox.text=="Slide")
for _,size in ipairs({{592,284},{680,290},{940,550}}) do
    panel:SetSize(size[1],size[2])
    panel:PerformLayout(panel.w,panel.h)
    panel:Think()
    check(panel)
    assert(panel.mixer.h>=(panel.mixer.palette and 175 or 92) and panel.mixer.w>=225)
    assert(panel.remove.y>panel.body.y+panel.body.h and panel.motionBox.x+panel.motionBox.w<panel.place.x)
end
panel.tiles[3]:DoClick()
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
print("PASS standalone and F1 spray galleries, motion previews and preferences, RGBA, resize, placement, removal, cooldown and recovery")
