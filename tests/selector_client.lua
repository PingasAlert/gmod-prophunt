-- Run with Lua 5.4. Exercise the real client selector with mocked input, VGUI and networking.
-- Add --benchmark to count work while opening and searching a 303-item offer.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local function noop() end
local hooks, commands, receivers, sent = {}, {}, {}, {}
local pl = {team=2, alive=true}
local inRound, round = true, 1
local w,h = 1280,720
function pl:Team() return self.team end
function pl:Alive() return self.alive end
function pl:IsObserver() return self.observer end

local net = {Receive=function(name,cb) receivers[name]=cb end}
local packet, input
function net.Start(name) packet={name} end
function net.WriteUInt(n,bits) assert(bits==16 and not packet[2]) packet[2]=n end
function net.SendToServer() sent[#sent+1]=packet end
function net.ReadUInt(bits) return assert(input[bits]) end
function net.ReadData(n) assert(n==input[16]) return "compressed" end
local canLore=assert(dofile(root.."sv_selector_lore.lua")["models/props_junk"].popcan01a)
local models = {
    {id=42,name="Barrel",model="models/props_c17/oildrum001.mdl",weight="12 lbs",health=40,material="Metal",lore="Oil"},
    {id=71,name="Map Prop: Pop can",model="models/props_junk/PopCan01a.mdl",weight="1 lb",health=1,material="Aluminum",lore=canLore},
    {id=65535,name="Anvil",model="models/anvil.mdl",weight="50 lbs",health=15,material="Metal",lore="Heavy"}
}
local function open(uses)
    input={[8]=uses,[16]=10}
    receivers.PH_SelectorOpen()
end

local panels, focus, clipboard = {}
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local ui = {}
function ui:Remove() self.removed=true end
function ui:Close() self:Remove() if self.OnClose then self:OnClose() end end
function ui:GetClassName() return self.class end
function ui:GetParent() return self.parent end
function ui:SetSkin(s) self.skin=s end
function ui:SetModel(path) self.model=path end
function ui:RequestFocus() focus=self end
function ui:GetText() return self.text or "" end
function ui:SetText(s) self.text=s end
function ui:SetConVar(name) self.convar=name end
function ui:SizeToContents() self:SetSize(#self:GetText()*8,14) end
function ui:SetSize(width,height) self.w,self.h=width,height end
function ui:SetWide(width) self.w=width end
function ui:SetTall(height) self.h=height end
function ui:GetWide() return self.w or 640 end
function ui:GetTall() return self.h or 480 end
function ui:GetSize() return self:GetWide(),self:GetTall() end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:GetPos() return self.x or 0,self.y or 0 end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetEnabled(v) self.disabled=not v end
function ui:GetVBar() return self end
function ui:OnMouseReleased()
    self.Dragging,self.Sizing,self.captured=nil,nil,false
end
function ui:CloseMenu()
    if valid(self.Menu) then self.Menu:Remove() end
    self.Menu=nil
end
function ui:GetScroll() return self.scroll or 0 end
function ui:SetScroll(value) self.scroll=value end
function ui:ChooseOptionID(index)
    self.selected=index
    self:SetText(assert(self.Choices[index]))
    if self.OnSelect then self:OnSelect(index,self:GetText(),self.Data[index]) end
end
function ui:AddChoice(value,data,select)
    local i=#self.Choices+1
    self.Choices[i], self.Data[i]=value,data
    if select then self:ChooseOptionID(i) end
    return i
end
function ui:GetSelected() return self.Choices[self.selected],self.Data[self.selected] end
function ui:SetSortItems(v) self.sorted=v end
-- The harness exercises input, filtering and actions, skipping paint and preview rendering.
for name in ("SetTitle SetMinWidth SetMinHeight SetSizable SetScreenLock MakePopup Think " ..
    "Dock DockMargin DockPadding SetFont SetPlaceholderText SetUpdateOnType " ..
    "SetContentAlignment SetMouseInputEnabled SetFOV SetTooltip GetEntity SetWrap SetAutoStretchVertical " ..
    "SetIcon SetImage SetDark SetBright SetKeyboardInputEnabled InvalidateLayout"):gmatch("%S+") do
    ui[name]=noop
end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent},{__index=ui})
    if class=="DComboBox" then p.Choices,p.Data={},{} end
    panels[#panels+1]=p
    return p
end
local function find(class, id)
    for i=#panels,1,-1 do
        local p=panels[i]
        if valid(p) and p:IsVisible() and p.class==class then
            if not id or p.data and p.data.id==id then return p end
            if type(id)=="string" and p:GetText():lower():find(id,1,true)==1 then return p end
        end
    end
end
local keys, binding, down, held, enabled, now = {}, "P", nil, false, true, 0
local gm,preferences,writes={PHKeys=keys},{},0
function gm:FeatureEnabled(key) assert(key=="selector") return not self.disabled end
function gm:WhenMenuPreferencesReady(callback) return callback() end
function gm:GetMenuPreference(key,fallback)
    return preferences[key] or fallback
end
function gm:SetMenuPreference(key,value)
    assert(key=="selectorSort" or key=="selectorMaterial")
    preferences[key],writes=value,writes+1
end
function keys.Name(id) assert(id=="selector") return binding end
function keys.Pressed(id)
    local old=held
    held=down==keys.Name(id)
    return held and not old and enabled
end
local env=setmetatable({
    CLIENT=true, TEAM_PROPS=2, GM=gm, GAMEMODE=gm, net=net,
    LocalPlayer=function() return pl end, IsValid=valid,
    GetGlobalBool=function(name) assert(name=="InRound") return inRound end,
    GetGlobalInt=function(name) assert(name=="RoundNumber") return round end,
    SetClipboardText=function(value) clipboard=value end,
    Color=function(...) return {...} end, Vector=function(...) return {...} end,
    ScrW=function() return w end, ScrH=function() return h end,
    math=setmetatable({Clamp=function(n,a,b) return math.min(math.max(n,a),b) end,
        Round=function(n) return math.floor(n+0.5) end},{__index=math}),
    hook={Add=function(event,_,cb) hooks[event]=cb end},
    concommand={Add=function(name,cb) commands[name]=cb end},
    CurTime=function() return now end,FrameNumber=function() return now end,
    surface={PlaySound=noop,SetFont=noop,GetTextSize=function(s) return #s*8,14 end},
    vgui={Create=create,CursorVisible=noop,GetKeyboardFocus=function() return valid(focus) and focus end},
    util={NetworkStringToID=function(name) assert(name=="PH_SelectorReuse") return 1 end,
          Decompress=function(s) assert(s=="compressed") return "json" end,
          JSONToTable=function(s) assert(s=="json") return {table.unpack(models)} end},
},{__index=_G})
local phrases={}
dofile("tests/support/localization.lua")(env,phrases)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_selector.lua","t",env))()
local function press(key)
    now=now+1
    down=key or binding hooks.Think()
    now=now+1 hooks.Think() -- Hold beyond the request cooldown.
    down=nil hooks.Think()
end
local function show(uses)
    open(uses)
    local frame=assert(find("DFrame"))
    assert(frame.skin=="Default" and frame:GetWide()<=w and frame:GetTall()<=h,"stock frame fits screen")
    local _,top=frame:GetPos()
    if h>=720 then assert(top+frame:GetTall()<=h-80,"selector covers the bottom HUD") end
    assert(frame.search.class=="DTextEntry" and frame.material.class=="DComboBox" and frame.sort.class=="DComboBox")
    assert(frame.grid.canChoose==(uses>0))
    frame.grid:Think()
    return frame
end
local function filter(frame,s)
    frame.search:SetText(s)
    frame.search:OnChange()
    frame.grid:Think()
end
local function order(...)
    local ids={...}
    for _,p in ipairs(panels) do
        if valid(p) and p:IsVisible() and p.class=="DButton" and p.data then
            assert(p.data.id==ids[p.index],"wrong prop at index "..tostring(p.index))
            ids[p.index]=nil
        end
    end
    assert(not next(ids),"missing results")
end
-- Exercise the explicit row layouts without simulating Derma docking.
local function checkRow(row,width)
    row:SetWide(width)
    row:PerformLayout(width,row:GetTall())
    local boxes={}
    for _,p in ipairs(panels) do
        if p:GetParent()==row and valid(p) and p:IsVisible() then
            local x,y=p:GetPos()
            local right,bottom=x+p:GetWide(),y+p:GetTall()
            assert(x>=0 and y>=0 and right<=width and bottom<=row:GetTall(),"control outside row")
            for _,b in ipairs(boxes) do
                assert(right<=b.x or x>=b.right or bottom<=b.y or y>=b.bottom,"overlapping controls")
            end
            boxes[#boxes+1]={x=x,y=y,right=right,bottom=bottom}
        end
    end
end

pl.team=1 press() open(2)
assert(#sent==0 and not find("DFrame"), "Hunters cannot open")
pl.team=2 enabled=false press()
assert(#sent==0, "disabled P shortcut")
commands.ph_propselector_menu()
assert(#sent==1 and sent[1][1]=="PH_SelectorRequest", "console command works without P")
enabled=true
focus=show(2).search
local shortcut=assert(find("DCheckBoxLabel"))
assert(shortcut.convar=="ph_propselector_p_bind" and shortcut:GetText()=="P shortcut")
press()
assert(find("DFrame") and #sent==1, "typing P must not close search")
focus=nil
binding="BACKSPACE"
press("P")
assert(find("DFrame") and shortcut:GetText()=="BACKSPACE shortcut", "stale selector shortcut")
for _,width in ipairs({385,747,748,920}) do checkRow(shortcut:GetParent(),width) end
press("BACKSPACE")
assert(not find("DFrame") and #sent==1, "remapped key closes the selector")
press("P")
assert(#sent==1, "old key reopened the selector")
press()
assert(#sent==2 and sent[2][1]=="PH_SelectorRequest", "one request per key press")
assert(not sent[1][2] and sent[2][2]==65535, "acknowledge only the last received ID")
binding="P"
local frame=show(2)
filter(frame,"no matches")
order()
assert(find("DLabel","no matching props"))
for _,width in ipairs({385,569,570,747,748,920}) do
    checkRow(frame.search:GetParent(),width)
    checkRow(find("DCheckBoxLabel"):GetParent(),width)
end
find("DImageButton"):DoClick()
frame.grid:Think()
assert(focus==frame.search and frame.search:GetText()=="" and not find("DImageButton"))
assert(not find("DLabel","no matching props"))
order(42,71,65535)
focus=nil
filter(frame,"oildrum001.mdl")
order(42)
filter(frame,"  AluMinUm ")
order(71)
local can=assert(find("DButton",71))
local heard={}
env.surface.PlaySound=function(path) heard[#heard+1]=path end
now=now+1
can:DoRightClick()
assert(#heard==1 and heard[1]=="garrysmod/ui_click.wav")
local details=assert(find("DFrame"))
assert(details~=frame and details.skin=="Default" and #sent==2, "details shouldn't spend a change")
assert(find("DLabel",canLore:lower()):GetText()==canLore, "right-click should show the complete flavor text")
assert(find("DModelPanel").model==models[2].model)
assert(find("DLabel","pop can"):GetParent()~=can and not find("DLabel","map prop:"),
    "details should use the card title without the map prefix")
now=now+1
find("DButton","copy model path"):DoClick()
assert(#heard==2 and heard[2]=="buttons/button14.wav")
assert(clipboard==models[2].model and #sent==2 and valid(details),"copying a path is local")
now=now+1
can:DoClick()
assert(#heard==3 and heard[3]=="buttons/button14.wav","closing both windows should not double the selection cue")
env.surface.PlaySound=noop
assert(not find("DFrame") and #sent==3 and sent[3][1]=="PH_SelectorChoose" and sent[3][2]==71,
    "select the offered ID, not the filtered card index")

-- Reordering the view must preserve both the catalog order and the offered IDs.
frame=show(1)
local material, sort=frame.material,frame.sort
assert(material.sorted==false and sort.sorted==false,"keep the intended menu order")
assert(material.Choices[1]=="All materials" and #material.Choices==3
    and material.Data[2]=="Aluminum" and material.Data[3]=="Metal","unique materials in order")
assert(table.concat(sort.Data,",")=="catalog,name,low,high")
local function choose(box,index)
    box:ChooseOptionID(index)
    frame.grid:Think()
end
order(42,71,65535)
assert(writes==0,"opening and searching should not store preferences")
choose(sort,2) order(65535,42,71)
choose(sort,3) order(71,65535,42)
choose(sort,4) order(42,65535,71)
choose(sort,1) order(42,71,65535)
choose(material,3) order(42,65535)
choose(sort,3) order(65535,42)
filter(frame,"Pop can") order()
choose(material,1) order(71)
filter(frame,"anvil") order(65535)
choose(material,3) order(65535)
find("DButton",65535):DoRightClick()
local chooseProp=assert(find("DButton","choose prop"))
assert(not chooseProp.disabled and #sent==3)

-- Resize the display without rebuilding either popup or discarding the current offer.
do
    local info=assert(find("DFrame"))
    local function resize(width,height)
        w,h=width,height
        hooks.OnScreenSizeChanged()
        for _,p in ipairs({frame,info}) do
            assert(valid(p) and p.x>=0 and p.y>=0 and p.x+p.w<=w and p.y+p.h<=h,"window off screen")
        end
        assert(math.abs(frame.x*2+frame.w-w)<=1 and math.abs(frame.y*2+frame.h-h)<=1,"selector off center")
        if w>=1920 then assert(info.x>=frame.x+frame.w,"details overlap the selector on a wide screen") end
        assert(frame.search:GetText()=="anvil" and material.selected==3 and sort.selected==3)
        assert(valid(chooseProp) and find("DButton","choose prop")==chooseProp and #sent==3)
        frame.grid:Think()
        order(65535)
    end
    for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
        resize(table.unpack(size))
        assert(frame.w==math.min(960,w-16) and frame.h==math.min(740,math.max(456,h-176)))
        assert(info.w==340 and info.h==math.min(470,h-16))
    end
    for _,combo in ipairs({material,sort}) do
        local menu=create("DMenu")
        combo.Menu=menu
        resize(1920,1080)
        assert(not valid(menu) and not combo.Menu,"dropdown left behind on resize")
        resize(640,480)
    end
    for _,window in ipairs({frame,info}) do
        for _,field in ipairs({"Dragging","Sizing"}) do
            window[field],window.captured={11,17},true
            resize(1920,1080)
            assert(not window.captured and not window[field],"window kept an obsolete drag")
            local x,y=window:GetPos()
            window:OnMouseReleased(107)
            assert(window.x==x and window.y==y,"late mouse release snapped a recentered window")
            resize(640,480)
        end
        local bar=window.scrollBar
        bar.Dragging,bar.captured=true,true
        resize(1920,1080)
        assert(not bar.Dragging and not bar.captured,"scrollbar kept an obsolete drag")
        resize(640,480)
    end
    frame:SetPos(7,8)
    frame.Dragging,frame.captured={4,6},true
    frame:OnMouseReleased(107)
    assert(frame.x==0 and frame.y==0 and not frame.captured,"normal release no longer snaps to grid")
    -- A temporary clamp must not replace the dimensions chosen by the player.
    frame:SetSize(830,510)
    info:SetSize(384,530)
    frame.link,info.link=info,frame
    resize(640,480)
    assert(not frame.link and not info.link,"old snap link survived repositioning")
    resize(1920,1080)
    assert(frame.w==830 and frame.h==510 and info.w==384 and info.h==530,"lost custom sizing")
    resize(1280,720)
end
chooseProp:DoClick()
assert(not find("DFrame") and #sent==4 and sent[4][1]=="PH_SelectorChoose" and sent[4][2]==65535,
    "details must choose the filtered item's original 16-bit ID")

-- Restore explicit choices, but never carry a search or a pending selection.
assert(preferences.selectorMaterial=="Metal" and preferences.selectorSort=="low")
local priorWrites=writes
frame=show(2)
assert(frame.search:GetText()=="" and frame.material.selected==3 and frame.sort.selected==3)
order(65535,42)
sort:ChooseOptionID(1)
material:ChooseOptionID(1)
assert(writes==priorWrites,"old dropdowns must not change the new selector")
local original=models
models={original[2]}
frame=show(2)
order(71)
assert(frame.material.selected==1 and frame.sort.selected==3 and preferences.selectorMaterial=="Metal")
models=original
frame=show(2)
order(65535,42)
assert(writes==priorWrites and #sent==4,"restoring a preference must be local and read-only")
preferences={selectorMaterial="missing",selectorSort="invalid"}
frame=show(2)
order(42,71,65535)
assert(frame.material.selected==1 and frame.sort.selected==1 and writes==priorWrites)
choose(frame.material,2)
choose(frame.sort,2)
choose(frame.material,1)
choose(frame.sort,1)
assert(preferences.selectorMaterial=="" and preferences.selectorSort=="catalog")
print("PASS selector sort, material, unavailable choices and local fallback")

-- Optional arguments require the corresponding control to be present.
local required={}
for _,name in ipairs(arg or {}) do required[name]=true end
for name,channel in pairs({replace="PH_SelectorReplace",reset="PH_SelectorReset"}) do
    open(1)
    local action=find("DButton",name)
    assert(action or not required[name],"missing "..name)
    if action then
        assert(not action.disabled)
        action:DoClick()
        assert(not find("DFrame") and sent[#sent][1]==channel and not sent[#sent][2])
        open(0)
        assert(find("DButton",name).disabled)
        print("PASS "..name.." action")
    end
end
local before,selector=#sent,show(0)
find("DButton",42):DoClick()
assert(#sent==before and valid(selector) and find("DFrame")~=selector, "browse when out of changes")
local unavailable=find("DButton","choose prop")
assert(not unavailable or unavailable.disabled,"no changes through details when out of uses")
pl.alive=false hooks.Think()
assert(not find("DFrame"), "death closes selector and details")
pl.alive=true
local function withDetails()
    show(2)
    find("DButton",42):DoRightClick()
end
withDetails()
pl.team=1 hooks.Think()
assert(not find("DFrame"),"switching to Hunter closes both frames")
pl.team=2
withDetails()
pl.observer=true hooks.Think()
assert(not find("DFrame"),"spectating closes both frames")
pl.observer=false
withDetails()
inRound=false hooks.Think()
open(2)
assert(not find("DFrame"),"intermission closes both frames and ignores a late reply")
inRound=true
withDetails()
round=round+1 hooks.Think()
assert(not find("DFrame") and #sent==before,"new round invalidates the previous offer")
print("PASS remapped selector shortcut, focus, filters, sorting, details, IDs, zero uses and role/round changes")

-- No previous round IDs, shared card data or stale preference callbacks on reuse.
do
    local function request(id)
        now=now+1
        gm:RequestPropSelector()
        assert(sent[#sent][1]=="PH_SelectorRequest" and sent[#sent][2]==id)
    end
    request(nil)
    local old=show(2)
    local card=assert(find("DButton",42))
    old:Close()
    request(65535)
    local decode, ready = env.util.JSONToTable, gm.WhenMenuPreferencesReady
    env.util.JSONToTable=function(s)
        local copy={}
        for i, row in ipairs(decode(s)) do
            copy[i]={}
            for k,v in pairs(row) do copy[i][k]=v end
        end
        return copy
    end
    local delayed
    function gm:WhenMenuPreferencesReady(fn) delayed=fn end
    input={[8]=1,[16]=65535}
    receivers.PH_SelectorReuse(23)
    assert(not delayed)
    receivers.PH_SelectorReuse(24)
    assert(delayed and not find("DFrame"))
    gm.WhenMenuPreferencesReady=ready
    request(3)
    input={[8]=0,[16]=3}
    receivers.PH_SelectorReuse(24)
    delayed()
    local current=assert(find("DFrame"))
    current.grid:Think()
    order(4,5,6)
    assert(not current.grid.canChoose and card.data.id==42)
    current:Close()
    request(6)
    receivers.PH_SelectorReuse(24)
    assert(not find("DFrame"),"stale acknowledgement reopened the menu")
    request(nil)
    env.util.JSONToTable=decode
    show(1):Close()
    local support=env.util.NetworkStringToID
    env.util.NetworkStringToID=function() return 0 end
    request(nil)
    env.util.NetworkStringToID=support
    before=#sent
    print("PASS compact offers, rollover, delayed preferences, stale responses and legacy requests")
end

-- Name/HP ties use the original ID, including after the 16-bit rollover.
-- A new offer can reuse the same ID and model with a different name.
do
    local previous=models
    local function entry(id,name,hp,material)
        return {id=id,name=name,model="models/box.mdl",health=hp,
            material=material,weight="1 lb",lore="Storage"}
    end
    models={entry(65535,"Map Prop: Box",10,"Wood"),entry(1,"Prop: BOX",10,"Metal"),
        entry(2,"Box",15,"Wood"),entry(3,"100% Steel",10,"Metal")}
    frame=show(2)
    choose(frame.sort,2) order(3,1,2,65535)
    filter(frame,"  MAP PROP:  ") order(65535)
    filter(frame,"%") order(3)
    filter(frame,"[") order()
    choose(frame.sort,4)
    filter(frame,"") order(2,3,1,65535)
    choose(frame.material,3) order(2,65535)
    choose(frame.sort,3) order(65535,2)
    choose(frame.material,1) order(3,1,65535,2)
    choose(frame.sort,1) order(65535,1,2,3)
    assert(models[1].name=="Map Prop: Box" and models[2].name=="Prop: BOX")
    models[1].name="Map Prop: Suitcase"
    frame=show(2)
    filter(frame,"suitcase") order(65535)
    assert(find("DLabel","suitcase") and not find("DLabel","map prop:"))
    filter(frame,"map prop: box") order()
    models=previous
    print("PASS selector ties, literal search, widening, source prefixes and reopened offers")
end

-- Simulate a large map and a small screen. Only the visible rows and a small
-- buffer should need previews, regardless of how far we scroll.
for i=1,300 do
    models[#models+1]={id=1000+i,name=("Map Prop: Crate %03d"):format(i),health=10,
        model=("models/crate%d.mdl"):format(i),weight="20 lbs",material="Wood",lore="Storage"}
end
w,h=640,480
if required["--benchmark"] then
    -- Count operations, not time. Only the selector's table.sort is wrapped,
    -- and the call hook observes its local displayName helper without editing it.
    local names,comparisons=0,0
    local previous,mask,count=debug.gethook()
    env.table=setmetatable({sort=function(list,less)
        if not less then return table.sort(list) end
        return table.sort(list,function(a,b)
            comparisons=comparisons+1
            return less(a,b)
        end)
    end},{__index=table})
    debug.sethook(function()
        if debug.getinfo(2,"n").name=="displayName" then names=names+1 end
    end,"c")
    frame=show(3)
    choose(frame.sort,2)
    local setupNames,setupComparisons=names,comparisons
    for _,query in ipairs({"c","cr","cra","crat","crate"}) do
        filter(frame,query)
    end
    local typedNames,typedComparisons=names,comparisons
    choose(frame.material,4) -- Wood
    filter(frame,"crate 219")
    order(1219)
    choose(frame.material,1)
    filter(frame,"crate")
    debug.sethook(previous,mask,count)
    env.table=nil
    assert(#models==303 and setupComparisons>0,"check selector fixture and sort instrumentation")
    assert(setupNames==#models,"each prop title should be formatted once")
    assert(names==setupNames and comparisons==setupComparisons,"search or material changes repeated sort work")
    print(("303 props, open + Name sort: %d displayName calls, %d comparisons")
        :format(setupNames,setupComparisons))
    print(("Type 'crate' in 5 steps: %d displayName calls, %d comparisons")
        :format(typedNames-setupNames,typedComparisons-setupComparisons))
    assert(find("DButton",1001).index==1,"sorted crate results should start with Crate 001")
    filter(frame,"crate 219")
    order(1219)
    choose(frame.sort,1)
end
frame=show(3)
local grid,scroll=frame.grid,assert(find("DScrollPanel"))
grid:SetWide(560)
scroll:SetTall(260)
local function scrollTo(offset)
    scroll:GetVBar():SetScroll(offset)
    grid:Think()
    local first,previews=nil,0
    for _,p in ipairs(panels) do
        if valid(p) and p.class=="DModelPanel" then
            previews=previews+1
            if p:IsVisible() then assert(p.model==p:GetParent().data.model,"stale preview") end
        end
        if valid(p) and p:IsVisible() and p.class=="DButton" and p.data then
            assert(models[p.index].id==p.data.id,"reused card has a stale ID")
            if not first or p.index<first.index then first=p end
        end
    end
    assert(first and previews>0 and previews<40,"expected a bounded preview pool")
    return first,previews
end
local top,pool=scrollTo(0)
assert(top.index==1)
top.Depressed=true
top:OnDepressed()
scrollTo(1000)
assert(top:IsVisible() and top.index~=1,"held card slot should be reused")
top:DoClick()
top:DoRightClick()
assert(#sent==before and find("DFrame")==frame,"a recycled press must not select a different prop")
top.Depressed=nil
scrollTo(0)
local previous=top.index
for offset=1000,6000,1000 do
    local card,count=scrollTo(offset)
    assert(card.index>previous and count==pool,"deep scrolling must reuse the same preview pool")
    previous=card.index
end
local oldHeight=grid:GetTall()
grid:SetWide(340)
scroll:SetTall(210)
scrollTo(6000)
assert(grid:GetTall()>oldHeight,"narrowing the grid must reflow cards into more rows")

-- Widening near the end of a long list may allocate the last few preview
-- slots before the middle slots. Filtering should hide all of them.
local offset=7102 -- Bottom of 51 rows in the wider viewport.
scrollTo(offset)
w,h=1280,720
frame:SetSize(960,560)
grid:SetWide(910)
scroll:SetTall(440)
scrollTo(offset)
filter(frame,"crate 219")
assert(scroll:GetVBar():GetScroll()==0,"filtering resets the scroll position")
order(1219)
filter(frame,"")
local recycled=scrollTo(4000)
local expected=models[recycled.index].id
recycled:DoClick()
assert(#sent==before+1 and sent[#sent][1]=="PH_SelectorChoose" and sent[#sent][2]==expected,
    "reused card sends its current offer ID")
print("PASS large catalog, deep scrolling, resizing, filter reset and recycled card selection")

models={}
show(1)
order()
assert(find("DLabel","no eligible props"),"empty catalog should display an explanation")
print("PASS empty catalog")
gm.disabled=true
hooks.Think()
before=#sent
now=now+1
commands.ph_propselector_menu()
open(1)
assert(#sent==before and not find("DFrame"),"selector disabled during a round")
gm.disabled=false
show(1)
assert(find("DFrame"))

-- Stock text can be translated even for generated Workshop props. Keep
-- filenames, custom labels and modified lore intact, including punctuation.
phrases["prophunt.picker.prop.pop_can"]="Банка"
phrases["prophunt.picker.material.metal"]="Металл"
phrases["prophunt.lore.generated.bag"]="Ручки выдержат ещё один поход."
phrases["prophunt.lore.generated.12"]="Из щели виден весь коридор."
phrases["prophunt.lore.props_junk.popcan01a"]="Газировка"
phrases["prophunt.stories.props_c17.playgroundtick_tack_toe_block01a"]="Крестики-нолики"
models={
    {id=1,name="Pop Can",model="models/props_junk/popcan01a.mdl",health=1,material="Metal",weight="1 lb",lore=canLore},
    {id=2,name="POP_CAN",model="models/test/other.mdl",health=1,material="METAL",weight="1 lb",lore="100% {1}"},
    {id=3,name="Map Prop: Bag",model="models/addon/bolsa-bag.mdl",health=1,material="Paper",weight="1 lb",
        lore=assert(gm.PHEnglish("lore.generated.bag"))},
    {id=4,name="Prop: Foo",model="models/addon/foo.mdl",health=1,material="Paper",weight="1 lb",
        lore=assert(gm.PHEnglish("lore.generated.12"))},
    {id=5,name="Prop: Block",model="models/props_c17/playgroundtick-tack-toe_block01a.mdl",health=1,
        material="Wood",weight="1 lb",lore=assert(gm.PHEnglish("stories.props_c17.playgroundtick_tack_toe_block01a"))}
}
frame=show(2)
filter(frame,"БАНКА") order(1)
filter(frame,"МЕТАЛЛ") order(1)
filter(frame,"pop_can") order(2)
filter(frame,"")
for i,text in ipairs({"Газировка","100% {1}","Ручки выдержат ещё один поход.","Из щели виден весь коридор.","Крестики-нолики"}) do
    local card=find("DButton",i)
    if i==2 then assert(card.title=="POP_CAN") end
    card:DoRightClick()
    assert(find("DLabel",text):GetText()==text)
end
models[1].lore="Custom line for Pop Can."
frame=show(1)
find("DButton",1):DoRightClick()
assert(find("DLabel","custom line for pop can."))
print("PASS translated stock and generated prop lore, custom server text and Cyrillic search")
