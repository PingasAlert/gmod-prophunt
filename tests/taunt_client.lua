-- Lua 5.4. Exercise the real Taunt Menu callbacks with simulated input and Derma.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, me = {}, {side=2}
function gm:FeatureEnabled(key) assert(key=="taunts") return not self.disabled end
function me:Team() return self.side end
function me:Alive() return not self.dead end
function me:IsObserver() return self.observer end
function me:GetModel() return self.model or "models/player/combine_soldier.mdl" end

local receivers, sent, hooks, hints = {}, {}, {}, {}
local packet, input
local function read(kind)
    local field = assert(table.remove(input,1), "unexpected read")
    assert(field[1] == kind, "wrong net field")
    return field[2]
end
local net = {
    Receive=function(name,fn) receivers[name]=fn end,
    Start=function(name) packet={name} end,
    WriteUInt=function(n,bits)
        assert(n%1==0 and n>=0 and n<2^bits)
        packet[#packet+1]=bits.."/"..n
    end,
    SendToServer=function() sent[#sent+1]=table.concat(packet,",") end,
    ReadUInt=read, ReadFloat=function() return read("float") end, ReadString=function() return read("string") end
}
local function expect(message)
    assert(#sent==1 and sent[1]==message,"expected "..message..", got "..table.concat(sent,"; "))
    sent={}
end

local preferences,preferenceWrites,starWrites={},0,{}
local pending,starRules,offered
function gm:WhenMenuPreferencesReady(callback)
    if pending then pending[#pending+1]=callback else callback() end
end
local defaults={tauntPitch=100,tauntSort=0,tauntFavoritesOnly=false}
function gm:GetMenuPreference(key,fallback)
    assert(defaults[key]==fallback)
    local value=preferences[key]
    -- The preference module supplies the fallback for missing or invalid data.
    if type(value)~=type(fallback) then return fallback end
    return value
end
function gm:SetMenuPreference(key,value)
    assert(type(defaults[key])==type(value))
    if key=="tauntPitch" then assert(value%1==0 and value>=50 and value<=255) end
    if key=="tauntSort" then assert(value%1==0 and math.abs(value)>=1 and math.abs(value)<=3) end
    preferences[key]=value
    preferenceWrites=preferenceWrites+1
end
function gm:GetTauntStars(names,localStars)
    offered=names
    local stars={}
    for _,name in ipairs(names) do
        local selected=localStars[name]
        if starRules and starRules[name]~=nil then selected=starRules[name] end
        if selected then stars[name]=true end
    end
    return stars
end
function gm:SetTauntStar(name,value)
    assert(type(value)=="boolean")
    starWrites[#starWrites+1]={name,value}
end

-- Treat JSON as an opaque string and copy the saved object across each
-- encode/decode boundary. Changing a decoded table must not save it.
local cookieName="ulx_tauntmenu_favorites"
local saved,writes="legacy",0
local objects={legacy={["sub/Short.ogg"]=true,["other_pack.ogg"]=true,["example_sound.ogg"]="false",
    ["other_pack.MP3"]=true,["other_pack.flac"]=true,[3]=true}}
local function copy(t)
    if not t then return end
    local result={}
    for k,v in pairs(t) do result[k]=v end
    return result
end
local cookie={
    GetString=function(key,default) assert(key==cookieName) return saved or default end,
    Set=function(key,value)
        assert(key==cookieName and objects[value],"unexpected cookie write")
        writes=writes+1
        saved=value
    end
}
local util={
    NetworkStringToID=function(name) assert(name=="PH_TauntReuse") return 1 end,
    JSONToTable=function(value) return copy(objects[value]) end,
    TableToJSON=function(t)
        local id="snapshot"..(writes+1)
        objects[id]=copy(t)
        return id
    end
}

local w,h,focus = 640,480,nil
local function noop() end
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local ui = {}
local function create(class,parent)
    local panel=setmetatable({class=class,parent=parent},{__index=ui})
    if class=="DListView" then
        panel.Lines,panel.Sorted,panel.Columns={},{},{}
        panel.VBar=create("DVScrollBar",panel)
    end
    return panel
end
function ui:GetClassName() return self.class end
function ui:Close() self.removed=true if self.OnClose then self:OnClose() end end
function ui:SetSkin(s) self.skin=s end
function ui:SetTitle(s) self.title=s end
function ui:SetTooltip(s) self.tooltip=s end
function ui:SetText(text) self.text=text end
function ui:GetText() return self.text or "" end
function ui:SetValue(value)
    if self.class=="DTextEntry" then
        if self==focus then return end
        self:SetText(value)
        if self.OnValueChange then self:OnValueChange(value) end
    elseif self.class=="DCheckBoxLabel" then
        self:SetChecked(value)
        if self.OnChange then self:OnChange(value) end
    else
        self.value=value
        -- DNumSlider can emit twice for a single change.
        if self.OnValueChanged then self:OnValueChanged(value) self:OnValueChanged(value) end
    end
end
function ui:GetValue() return self.class=="DTextEntry" and self:GetText() or self.value end
function ui:RequestFocus() focus=self end
function ui:KillFocus() if focus==self then focus=nil end end
function ui:SetUpdateOnType(on) self.updateOnType=on end
function ui:SetChecked(on) self.checked=on end
function ui:GetChecked() return self.checked==true end
function ui:SetVisible(on) self.hidden=not on end
function ui:IsVisible() return not self.hidden end
function ui:SetEnabled(enabled) self.disabled=not enabled end
function ui:IsEnabled() return not self.disabled end
function ui:SetConVar(name) self.convar=name end
function ui:SetSize(x,y)
    self.w,self.h=x,y
    if self.class=="DPropertySheet" and self.active then self:LayoutPage() end
end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:Center() self:SetPos(math.floor((w-self.w)/2),math.floor((h-self.h)/2)) end
function ui:SetMouseInputEnabled(on) self.mouse=on end
function ui:SetKeyboardInputEnabled(on) self.keyboard=on end
function ui:MakePopup() self.mouse,self.keyboard=true,true end

-- Derma invokes the change callback before assigning the new active tab.
function ui:SetFadeTime(t) self.fadeTime=t end
function ui:GetActiveTab() return self.active end
function ui:GetPanel() return self.panel end
function ui:LayoutPage()
    local page=self.active:GetPanel()
    page:SetVisible(true)
    if not self.w then return end
    page:SetPos(3,25)
    page:SetSize(self.w-6,self.h-28)
    if page.PerformLayout then page:PerformLayout(page.w,page.h) end
end
function ui:SetActiveTab(tab)
    if self.active==tab then return end
    if self.active then
        self:OnActiveTabChanged(self.active,tab)
        self.active:GetPanel():SetVisible(false)
    end
    self.active=tab
    self:LayoutPage()
end
function ui:AddSheet(title,page)
    local tab=create("DTab",self)
    tab.panel=page
    tab:SetText(title)
    page.parent=self
    page:SetVisible(false)
    if not self.active then self:SetActiveTab(tab) end
    return {Tab=tab,Panel=page}
end

-- The rig and native eligibility rules have separate suites. Exercise
-- this window's shared button, selection callbacks and command boundary.
local acts={}
gm.PHTauntActs={{verb="dance",name="Dance"},{verb="wave",name="Wave"}}
function gm:CanPerformTauntAct(pl,index)
    if not self.PHTauntActs[index] then return false,"Select an animation." end
    if pl:Team()~=1 then return false,"Only Hunters can perform animations." end
    if pl.blind then return false,"Wait for Hunter release." end
    return true
end
function gm:CreateTauntAnimation(parent,onSelect)
    local page=create("DPanel",parent)
    function page:Replay() self.replays=(self.replays or 0)+1 end
    function page:Select(index)
        self.selected=index
        onSelect()
    end
    function page:RefreshModel(path)
        if self.modelPath==path then return end
        self.modelPath=path
        self:Select(1)
    end
    return page
end

-- DListView keeps the server order in Lines while header clicks reorder Sorted.
function ui:AddColumn(name)
    local column=create("DListView_Column",self)
    column:SetText(name)
    local index=#self.Columns+1
    self.Columns[index]=column
    function column:SetDescending(value) self.descending=value end
    function column:DoClick()
        self.parent:SortByColumn(index,self.descending)
        self:SetDescending(not self.descending)
    end
    return column
end
function ui:SetColumnText(index,value) self.columns[index]=value end
function ui:SetScroll(pos) self.scroll=pos end
function ui:ClearSelection()
    for _,row in ipairs(self.Lines) do row.selected=false end
end
function ui:AddLine(...)
    local row=create("DListView_Line",self)
    row.id,row.columns,row.sort=#self.Lines+1,{...},{}
    self.Lines[row.id],self.Sorted[row.id]=row,row
    return row
end
function ui:GetID() return self.id end
function ui:SetSortValue(i,v) self.sort[i]=v end
function ui:SortByColumn(i,desc)
    table.sort(self.Sorted,function(a,b)
        if desc then a,b=b,a end
        return (a.sort[i] or a.columns[i]) < (b.sort[i] or b.columns[i])
    end)
end
function ui:SelectItem(row)
    row.selected=true
    self:OnRowSelected(row.id,row)
end
for name in ("SetIcon SetScreenLock SetBright SetMin SetMax SetDecimals " ..
    "SetDefaultValue SetMultiSelect SetFixedWidth SetZPos SetPlaceholderText SetDirty InvalidateLayout " ..
    "SetImage SetStretchToFit SetColor SetDataHeight SetName SetDark SetContentAlignment"):gmatch("%S+") do
    ui[name]=noop
end

local now,round,playing=10,1,true
local feedback,frameNumber={},1
local function expectSound(path)
    assert(#feedback==(path and 1 or 0) and feedback[1]==path,
        "expected "..(path or "silence")..", heard "..table.concat(feedback,", "))
    feedback,frameNumber={},frameNumber+1
end
local down,enabled,held,binding=nil,true,false,"C"
local blocked={}
local keys={}
function keys.Name(id) assert(id=="taunts") return binding end
function keys.Enabled(id) assert(id=="taunts") return enabled end
function keys.Pressed(id)
    local old=held
    held=down==keys.Name(id)
    if not held or old or not enabled or blocked.game or blocked.console or blocked.chat then return false end
    if valid(gm.PHMainMenu) then return false end
    return not valid(focus) or (focus.class~="TextEntry" and focus.class~="DTextEntry")
end
gm.PHKeys=keys
local env=setmetatable({
    GM=gm,GAMEMODE=gm,CLIENT=true,TEAM_HUNTERS=1,TEAM_PROPS=2,net=net,
    RunConsoleCommand=function(cmd,verb)
        assert(cmd=="act" and (verb=="dance" or verb=="wave"))
        acts[#acts+1]=verb
    end,
    chat={AddText=function(message) hints[#hints+1]=message end},
    cookie=cookie,util=util,Color=function(r,g,b,a) return {r=r,g=g,b=b,a=a or 255} end,
    IsValid=valid,LocalPlayer=function() return me end,
    surface={PlaySound=function(sound) feedback[#feedback+1]=sound end},
    FrameNumber=function() return frameNumber end,
    ScrW=function() return w end,ScrH=function() return h end,
    CurTime=function() return now end,RealTime=function() return now end,
    GetGlobalBool=function(name) assert(name=="InRound") return playing end,
    GetGlobalInt=function(name) assert(name=="RoundNumber") return round end,
    math=setmetatable({Clamp=function(n,a,b) return math.min(math.max(n,a),b) end,
        Round=function(n) return math.floor(n+0.5) end},{__index=math}),
    hook={Add=function(_,name,fn) hooks[name]=fn end},
    vgui={Create=create,GetKeyboardFocus=function() return focus end,CursorVisible=function() return blocked.cursor end}
},{__index=_G})
dofile("tests/support/localization.lua")(env)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_taunts.lua","t",env))()

local function tick(delta)
    now=now+(delta or 0)
    frameNumber=frameNumber+1
    hooks.PH_TauntKey()
end
local function press(key)
    down=key or binding tick(1)
    tick(1) -- Holding the shortcut must not issue a second request.
    down=nil tick()
end
local function open(token,seconds,empty)
    input={{16,token},{"float",seconds},{10,empty and 0 or 2}}
    if not empty then
        input[4],input[5]={"string","phe_taunts/example_sound.ogg"},{16,831}
        input[6],input[7]={"string","phe_taunts/sub/Short.ogg"},{16,9}
    end
    receivers.PH_TauntList()
    tick()
    return gm.PHTauntMenu
end
local function checkBounds(parent,controls)
    for i,p in ipairs(controls) do
        assert(p.parent==parent and p.x>=0 and p.y>=0 and p.w>0 and p.h>0
            and p.x+p.w<=parent.w and p.y+p.h<=parent.h,"control outside its page")
        for j=1,i-1 do
            local b=controls[j]
            assert(p.x+p.w<=b.x or b.x+b.w<=p.x or p.y+p.h<=b.y or b.y+b.h<=p.y,"overlapping controls")
        end
    end
end
local function checkLayout(f)
    assert(f.x>=0 and f.y>=0 and f.x+f.w<=w and f.y+f.h<=h)
    checkBounds(f,{f.tabs,f.shortcut,f.pin,f.status,f.play,f.cancel})
    local page=f.tabs:GetActiveTab():GetPanel()
    checkBounds(f.tabs,{page})
    if page==f.audio then
        checkBounds(f.audio,{f.search,f.clear,f.favorites,f.list,f.pitch,f.reset})
        checkBounds(f.audio,{f.noResults})
    end
end
local function wait(token,seconds)
    input={{16,token},{"float",seconds}}
    receivers.PH_TauntWait()
    tick()
end

enabled=false press() enabled=true
for _,name in ipairs({"game","console","chat","cursor"}) do
    blocked[name]=true
    down=binding tick(1)
    blocked[name]=false tick(1)
    down=nil tick()
end
for _,class in ipairs({"DTextEntry","TextEntry"}) do focus=create(class) press() end
focus=nil
me.dead=true press() me.dead=false
me.observer=true press() me.observer=false
me.side=1002 press() me.side=2
playing=false press() playing=true
assert(#sent==0,"ignore C while typing, in another menu or ineligible")

press()
expect("PH_TauntOpen")
expectSound()
local f=open(50,0)
expectSound("garrysmod/ui_click.wav")
assert(valid(f) and f.skin=="Default" and #input==0)
assert(preferenceWrites==0 and writes==0 and #starWrites==0)
assert(not f.favorites:GetChecked() and f.list.sortColumn==nil)
assert(#offered==2 and offered[1]=="example_sound.ogg" and offered[2]=="sub/Short.ogg")
checkLayout(f)
assert(f.shortcut.convar=="ulx_tauntmenu_c_bind")
assert(f.shortcut:GetText()=="Open this menu with C")
assert(f.pitch:GetValue()==100 and not f.play:IsEnabled())
assert(f.list.Lines[1].columns[1]=="example sound" and f.list.Lines[1].columns[2]=="1:23")
f.list:SortByColumn(2,false)
local row=f.list.Sorted[1]
assert(row.tauntIndex==2 and row.columns[2]=="0.9s")
f.list:SelectItem(row)
f.pitch:SetValue(150)
f.reset:DoClick()
assert(f.pitch:GetValue()==100)
f.pitch:SetValue(122.75)
assert(preferenceWrites==4 and preferences.tauntPitch==123 and preferences.tauntSort==2)
assert(f.play:IsEnabled() and #sent==0,"selection alone must not play")
f.play:DoClick()
f.play:DoClick()
expect("PH_TauntPlay,16/50,10/2,8/123")
wait(50,3)
assert(not f.play:IsEnabled())
f.list:DoDoubleClick(row:GetID(),row)
assert(#sent==0,"double-click must respect the cooldown")
tick(3.1)
assert(f.play:IsEnabled())

feedback={}
f.pin:DoClick()
expectSound("ui/buttonclickrelease.wav")
assert(not f.mouse and not f.keyboard)
assert(f.title:find("Press C") and f.pin.tooltip:find("Press C"))
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    tick()
    checkLayout(f)
    assert(f.pinned and not f.mouse and not f.keyboard and f.selected==row and #sent==0,
        "resizing a pinned list must preserve selection without taking input or replaying a taunt")
end
blocked.chat=true press() blocked.chat=false
focus=create("TextEntry") press() focus=nil
assert(valid(f) and not f.mouse and not f.keyboard,"typing C must not activate the pinned menu")
expectSound()
press()
expectSound("ui/buttonclickrelease.wav")
assert(valid(f) and f.mouse and f.keyboard and #sent==0,"C returns to the pinned window")
f.pin:DoClick()
expectSound("ui/buttonclickrelease.wav")
gm.PHMainMenu=create("DFrame")
binding="BACKSPACE"
tick(1)
assert(not f:IsVisible() and not f.mouse and not f.keyboard,"pin covered the Controls tab")
gm.PHMainMenu=nil
press("C")
assert(f:IsVisible() and f.pinned and f.title:find("Press BACKSPACE"),"stale pinned key")
assert(f.pin.tooltip:find("Press BACKSPACE") and f.shortcut:GetText()=="Open this menu with BACKSPACE")
checkLayout(f)
expectSound()
press("BACKSPACE")
expectSound("ui/buttonclickrelease.wav")
assert(f.mouse and f.keyboard and not f.pinned and f.title=="Taunt Menu","remapped key did not restore input")
f.pin:DoClick()
expectSound("ui/buttonclickrelease.wav")
enabled=false tick(1)
expectSound()
assert(f.mouse and f.keyboard and not f.pin:IsEnabled(),"disabling the shortcut releases a pinned menu")
enabled=true
w,h=1920,1080
tick(1)
checkLayout(f)
press("BACKSPACE")
expectSound("garrysmod/ui_return.wav")
assert(not valid(f) and #sent==0,"remapped key closes the open menu")
press("C")
assert(#sent==0,"old key reopened the menu")
press("BACKSPACE")
expect("PH_TauntOpen,16/50")
input={{16,61},{"float",0}}
receivers.PH_TauntReuse()
tick()
f=gm.PHTauntMenu
assert(f.token==61 and #input==0 and #f.list.Lines==2)
assert(f.list.Lines[2].fileName=="sub/Short.ogg" and f.list.Lines[2].sort[2]==9)
assert(preferenceWrites==4 and f.pitch:GetValue()==123)
assert(not f.pinned and not f.selected and not f.play:IsEnabled())
assert(f.list.Sorted[1].tauntIndex==2 and f.list.Columns[2].descending)
f.list.Columns[2]:DoClick()
assert(preferences.tauntSort==-2 and f.list.Sorted[1].tauntIndex==1)
f.pitch:SetValue(267)
assert(preferences.tauntPitch==255)
f.pitch:SetValue(1)
assert(preferences.tauntPitch==50)
f.reset:DoClick()
assert(preferences.tauntPitch==100)
f.pin:DoClick()
feedback,frameNumber={},frameNumber+1
gm.PHMainMenu=create("DFrame")
enabled=false tick(1)
expectSound()
assert(not valid(f) and not f.mouse and not f.keyboard,"disabling the pin stole focus from F1")
gm.PHMainMenu=nil
enabled,binding=true,"C"

me.side=1
press()
expect("PH_TauntOpen")
receivers.PH_TauntReuse()
assert(not valid(gm.PHTauntMenu),"ignore an old compact response after switching roles")
f=open(51,2)
assert(f.list.Sorted[1].tauntIndex==1 and f.list.Columns[2].descending==false)
row=f.list.Lines[1]
f.list:SelectItem(row)
wait(50,0)
assert(not f.play:IsEnabled(),"a stale reply cannot clear a new cooldown")
wait(50,30)
tick(2.1)
assert(f.play:IsEnabled(),"a stale reply cannot extend a new cooldown")
f.list:DoDoubleClick(row:GetID(),row)
expect("PH_TauntPlay,16/51,10/1,8/100")
assert(not f.play:IsEnabled())
tick(1.1)
assert(f.play:IsEnabled(),"a lost server reply must not lock the menu")
round=round+1 tick()
assert(not valid(f))

f=open(52,0,true)
assert(valid(f) and not f.play:IsEnabled() and f.status:GetText()~="")
f.play:DoClick()
assert(#sent==0)
me.dead=true tick()
assert(not valid(f) and not valid(open(53,0)),"ignore an offer received after death")
me.dead=false
f=open(54,0)
f.list:SelectItem(f.list.Lines[1])
me.side=2
f.play:DoClick()
assert(#sent==0 and not valid(f),"reject a stale click before the next Think")
f=open(55,0)
me.side=1 tick()
assert(not valid(f),"team changes invalidate the menu")
f=open(56,0)
playing=false tick()
assert(not valid(f),"round end closes the menu")

-- Search both the readable name and the original relative filename. Typing
-- must update the current list without triggering the global C shortcut.
playing,me.side=true,2
f=open(57,0)
local first,second=f.list.Lines[1],f.list.Lines[2]
local function typeQuery(text)
    assert(f.search.updateOnType,"search should apply as the player types")
    f.search:RequestFocus()
    f.search:SetText(text)
    f.search:OnValueChange(text)
end
local function visible(...)
    local any=false
    assert(#f.list.Lines==select("#",...))
    for i,row in ipairs(f.list.Lines) do
        assert(row:IsVisible()==select(i,...),"wrong rows for "..f.search:GetText())
        any=any or row:IsVisible()
    end
    assert(f.noResults:IsVisible()==(not any),"wrong empty state")
    if f.noResults:IsVisible() then assert(f.noResults:GetText()~="") end
end
visible(true,true)
assert(first.star.class=="DImageButton" and first.columns[3]==first.star)
f.list:SortByColumn(2,false)
f.list:SelectItem(second)
typeQuery("  SuB/sHorT.OgG  ")
visible(false,true)
assert(f.play:IsEnabled() and f.selected==second)
press()
assert(valid(f) and #sent==0,"typing C closed the menu")
typeQuery("  ExAmPle SoUnd ")
visible(true,false)
assert(not second.selected and not f.play:IsEnabled(),"hidden selection still armed")
f.play:DoClick()
f.list:DoDoubleClick(second.id,second)
assert(#sent==0,"a filtered row sent a playback request")
typeQuery("example_sound")
visible(true,false)
typeQuery("phe_taunts/sUb/ShOrT.ogg")
visible(false,true)
typeQuery("[.*")
visible(false,false)
assert(not f.play:IsEnabled() and f.status:GetText()~="")
f.clear:DoClick()
assert(f.search:GetText()=="")
visible(true,true)
focus=nil
assert(f.list.Sorted[1]==second and not f.play:IsEnabled(),"clearing the search restored a stale selection or lost the sort")

-- Legacy favorites are case-sensitive paths including the suffix. A local
-- star toggle must preserve tracks from other servers without playing audio.
f.favorites:SetValue(true)
visible(false,true)
assert(f.favorites:GetText():find("(1)",1,true),"exclude unavailable favorites from this pack's count")
f.list:SortByColumn(3,false)
assert(f.list.Sorted[1]==second,"starred files sort together")
local before=preferenceWrites
first.star:DoClick()
assert(writes==0,"opening or filtering saved the cookie")
f.list:SelectItem(second)
feedback,frameNumber={},frameNumber+1
second.star:DoClickInternal()
second.star:DoClick()
expectSound("ui/buttonclickrelease.wav")
visible(false,false)
assert(preferenceWrites==before,"re-sorting after starring saved the sort order again")
assert(#starWrites==1 and starWrites[1][1]=="sub/Short.ogg" and starWrites[1][2]==false)
assert(f.list.Sorted[1]==first,"removing a star should refresh an active favorites sort")
assert(writes==1 and not objects[saved]["sub/Short.ogg"] and objects[saved]["other_pack.ogg"])
assert(objects[saved]["other_pack.MP3"] and not objects[saved]["other_pack.flac"])
assert(objects[saved][3]==nil and objects[saved]["example_sound.ogg"]==nil,"retain only valid favorite entries")
assert(not f.play:IsEnabled() and not second.selected and #sent==0)
f.favorites:SetValue(false)
visible(true,true)
f.list:SortByColumn(3,true)
first.star:DoClick()
assert(f.list.Sorted[1]==second,"keep reverse sorting after a star click")
second.star:DoClick()
local favorites=objects[saved]
assert(writes==3 and favorites["example_sound.ogg"] and favorites["sub/Short.ogg"] and favorites["other_pack.ogg"])
assert(not favorites["phe_taunts/example_sound.ogg"] and not favorites["sub/short.ogg"])
assert(#sent==0,"starring a taunt must stay client-side")
f.favorites:SetValue(true)
typeQuery("short")
visible(false,true)
focus=nil
f.list:SelectItem(second)
f.play:DoClick()
expect("PH_TauntPlay,16/57,10/2,8/100")
wait(57,3)
f.clear:DoClick()
visible(true,true)
f.list:SelectItem(first)
assert(not f.play:IsEnabled(),"changing filters bypassed the cooldown")
f.list:DoDoubleClick(first.id,first)
assert(#sent==0)
focus=nil
f.pin:DoClick()
press()
assert(valid(f) and f.keyboard and f.favorites:GetChecked())
f:Close()

-- Reload the client callbacks to prove that a different role and an empty
-- server pack cannot erase a player's favorites.
me.side=1
assert(loadfile(root.."cl_taunts.lua","t",env))()
before=preferenceWrites
f=open(58,0,true)
assert(not f.favorites:GetChecked() and preferences.tauntFavoritesOnly and preferenceWrites==before)
assert(f.noResults:IsVisible() and not f.play:IsEnabled() and writes==3)
assert(f.noResults:GetText():find("Hunters") and f.status:GetText():find("team"))
f:Close()
f=open(59,0)
first,second=f.list.Lines[1],f.list.Lines[2]
assert(f.favorites:GetChecked() and preferenceWrites==before and f.list.descending and f.list.sortColumn==3)
assert(f.search:GetText()=="" and not f.selected and not f.pinned)
visible(true,true)
assert(writes==3)
f:Close()

-- Duplicate labels must distinguish formats without changing the server's
-- playback index or the legacy keys used by the favorites cookie.
local third
local function mixed(token)
    input={{16,token},{"float",0},{10,3},
        {"string","phe_taunts/sub/Short.ogg"},{16,9},
        {"string","prop_hunt/taunts/sub/Short.WaV"},{16,15},
        {"string","phe_taunts/sub/Short.Mp3"},{16,32}}
    receivers.PH_TauntList()
    assert(#input==0)
    f=gm.PHTauntMenu
    first,second,third=table.unpack(f.list.Lines)
end
mixed(62)
visible(true,false,false)
f.favorites:SetValue(false)
assert(first.columns[1]=="sub/Short.ogg" and second.columns[1]=="sub/Short.WaV")
assert(second.tooltip=="prop_hunt/taunts/sub/Short.WaV")
assert(first.sort[1]=="sub/short.ogg" and second.sort[1]=="sub/short.wav")
assert(third.columns[1]=="sub/Short.Mp3" and third.sort[1]=="sub/short.mp3")
second.star:DoClick()
third.star:DoClick()
assert(objects[saved]["sub/Short.WaV"] and objects[saved]["sub/Short.ogg"] and objects[saved]["other_pack.ogg"])
assert(objects[saved]["sub/Short.Mp3"] and objects[saved]["other_pack.MP3"])
f:Close()
mixed(63)
f.favorites:SetValue(true)
visible(true,true,true)
first.star:DoClick()
visible(false,true,true)
assert(objects[saved]["sub/Short.WaV"] and objects[saved]["sub/Short.Mp3"] and not objects[saved]["sub/Short.ogg"])
f.favorites:SetValue(false)
f.list:SortByColumn(1,true)
typeQuery("short.wav")
visible(false,true,false)
focus=nil
f.list:DoDoubleClick(second.id,second)
expect("PH_TauntPlay,16/63,10/2,8/100")
now=now+1
f.list:SortByColumn(1,false)
typeQuery("short.mp3")
visible(false,false,true)
focus=nil
f.list:DoDoubleClick(third.id,third)
expect("PH_TauntPlay,16/63,10/3,8/100")
local function reset(token)
    input={{16,token}}
    receivers.PH_TauntReset()
end
f.pin:DoClick()
reset(62)
assert(valid(f) and f.pinned and #hints==0,"stale reset closed a newer menu")
reset(63)
assert(not valid(f) and gm.PHTauntMenu==nil and #hints==1 and hints[1]:find("Reopen"))
reset(63)
assert(#hints==1 and #sent==0,"reset of an already closed menu should be silent")
me.side=2
f=open(64,0,true)
assert(f.noResults:GetText():find("Props") and not f.play:IsEnabled())
reset(64)
assert(not valid(f) and #hints==2 and writes==6)

saved="malformed"
assert(loadfile(root.."cl_taunts.lua","t",env))()
f=open(60,0)
first,second=f.list.Lines[1],f.list.Lines[2]
f.favorites:SetValue(true)
visible(false,false)
assert(writes==6 and #sent==0,"invalid saved data should be ignored on load")

-- A new team's list can be populated yet lack any of our stars. Temporarily
-- show the full catalog without clearing the preference for the original team.
before=preferenceWrites
f=open(65,0)
assert(not f.favorites:GetChecked() and preferences.tauntFavoritesOnly and preferenceWrites==before)
visible(true,true)
saved="legacy"
starRules={["sub/Short.ogg"]=false,["sub/Short.Mp3"]=true}
mixed(66)
visible(false,false,true)
assert(f.favorites:GetChecked() and preferenceWrites==before and writes==6 and #starWrites==6)
assert(#offered==3 and offered[2]=="sub/Short.WaV" and offered[3]=="sub/Short.Mp3")
f.favorites:SetValue(false)
second.star:DoClick()
assert(starWrites[7][1]=="sub/Short.WaV" and starWrites[7][2]==true and writes==7)
assert(objects[saved]["sub/Short.WaV"] and objects[saved]["other_pack.ogg"])
assert(objects[saved]["sub/Short.ogg"] and not objects[saved]["sub/Short.Mp3"],
    "only explicit star changes may mirror to the local cookie")

-- Consume the whole packet while waiting for the profile. Neither a stale
-- callback nor a retired window may save preferences, stars or play a clip.
local stale=f
feedback,frameNumber={},frameNumber+1
pending={}
before=preferenceWrites
local retired=open(67,0)
assert(not retired:IsVisible() and not retired.keyboard and #input==0 and #pending==1)
retired.list:DoDoubleClick(1,retired.list.Lines[1])
f=open(68,0)
assert(not valid(retired) and #input==0 and #pending==2)
pending[1]()
expectSound()
assert(not f:IsVisible() and gm.PHTauntMenu==f)
preferences={tauntSort=-2,tauntPitch=180,tauntFavoritesOnly=true}
pending[2]()
expectSound("garrysmod/ui_click.wav")
assert(f:IsVisible() and f.keyboard and not f.favorites:GetChecked() and f.pitch:GetValue()==180)
assert(f.list.sortColumn==2 and f.list.descending and not f.list.Columns[2].descending)
stale.pitch:SetValue(99)
stale.favorites:SetValue(true)
stale.list:SortByColumn(1,false)
second.star:DoClick()
stale.list:DoDoubleClick(second.id,second)
assert(preferenceWrites==before and writes==7 and #starWrites==7 and #sent==0)
f=open(69,0)
reset(69)
pending[3]()
expectSound()
assert(not valid(f) and gm.PHTauntMenu==nil)
f=open(70,0)
me.side=1
pending[4]()
assert(not f:IsVisible())
tick()
expectSound()
assert(not valid(f) and preferenceWrites==before and writes==7 and #starWrites==7 and #sent==0)

pending=nil
preferences={tauntSort="bad",tauntPitch=false,tauntFavoritesOnly=1}
f=open(71,0)
assert(not f.list.sortColumn and not f.favorites:GetChecked() and f.pitch:GetValue()==100)
assert(preferenceWrites==before and writes==7 and #starWrites==7 and #sent==0)
gm.disabled=true
tick()
assert(not valid(f) and not gm.PHTauntMenu and not open(72,0))
press()
assert(#sent==0)
gm.disabled=false

-- A tab switch must release the search box without clearing the query,
-- the selected audio row or its cooldown. Props can preview but cannot act.
me.side=2
f=open(73,0)
assert(f.tabs.fadeTime==0 and f.tabs:GetActiveTab()==f.audioTab and not f.animation:IsVisible())
assert(f.audioTab:GetText()=="Audio" and f.animationTab:GetText()=="Animation")
typeQuery("short")
second=f.list.Lines[2]
f.list:SelectItem(second)
assert(f.play:IsEnabled() and focus==f.search)
f.tabs:SetActiveTab(f.animationTab)
assert(f.animation:IsVisible() and not f.audio:IsVisible() and not focus)
assert(f.animation.modelPath=="models/player/kleiner.mdl" and f.animation.selected==1)
assert(f.play:GetText()=="Perform animation" and not f.play:IsEnabled())
f.list:DoDoubleClick(second.id,second)
f.play:DoClick()
assert(#sent==0 and #acts==0,"inactive sound row or Prop preview triggered a taunt")
wait(73,4)
local deadline=f.readyAt
assert(f.status:GetText():find("Hunters"),"audio cooldown replaced the animation hint")
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    w,h=table.unpack(size)
    tick()
    checkLayout(f)
end
f.tabs:SetActiveTab(f.audioTab)
checkLayout(f)
assert(f.audio:IsVisible() and not f.animation:IsVisible() and f.play:GetText()=="Play selected")
assert(f.search:GetText()=="short" and f.selected==second and f.readyAt==deadline and not f.play:IsEnabled())
tick(4.1)
f.pin:DoClick()
f.play:DoClick()
assert(#sent==0,"pinned audio played without input")
press()
assert(not f.pinned and f.play:IsEnabled())
f.play:DoClick()
expect("PH_TauntPlay,16/73,10/2,8/100")

-- A Hunter can perform an act even with no authorized sounds. Native
-- commands must be rechecked on click and cannot use the audio channel.
me.side,me.blind=1,true
f=open(74,10,true)
deadline=f.readyAt
f.tabs:SetActiveTab(f.animationTab)
assert(f.animation.modelPath==me:GetModel() and not f.play:IsEnabled())
f.play:DoClick()
assert(f.status:GetText():find("release") and #acts==0)
me.blind=false
tick(0.2)
assert(f.play:IsEnabled())
f.pin:DoClick()
f.play:DoClick()
assert(#acts==0 and not f.keyboard,"pinned preview performed an act")
press()
me.model="models/player/police.mdl"
f.play:DoClick()
assert(#acts==0,"ran an act on an outdated model")
tick(0.2)
assert(f.animation.modelPath==me.model and f.play:IsEnabled())
f.play:DoClick()
f.play:DoClick()
assert(#acts==1 and acts[1]=="dance" and f.animation.replays==1 and not f.play:IsEnabled())
assert(f.readyAt==deadline and #sent==0 and preferenceWrites==before and writes==7)
tick(0.6)
assert(f.play:IsEnabled())
me.blind=true
f.play:DoClick()
assert(#acts==1,"eligibility must be rechecked between updates")
me.blind=false
f.animation:Select(nil)
assert(not f.play:IsEnabled(),"empty preview enabled playback")
f.animation:Select(2)
assert(#acts==1 and f.play:IsEnabled(),"selecting a gesture performed it")
f.play:DoClick()
assert(#acts==2 and acts[2]=="wave","wrong act after preview selection")
tick(0.6)
round=round+1
f.play:DoClick()
assert(not valid(f) and #acts==2 and #sent==0,"stale animation after round end")
input={{16,75},{"float",0},{10,2},
    {"string","phe_taunts/Écho_ЁЖ.ogg"},{16,9},
    {"string","prop_hunt/taunts/écho_ёж.wav"},{16,15}}
receivers.PH_TauntList()
f=gm.PHTauntMenu
first,second=table.unpack(f.list.Lines)
assert(first.columns[1]=="Écho_ЁЖ.ogg" and second.columns[1]=="écho_ёж.wav")
assert(first.sort[1]=="écho_ёж.ogg" and first.sort[3]=="1écho_ёж.ogg")
typeQuery("ÉCHO ёж")
visible(true,true)
typeQuery("ёж.WAV")
visible(false,true)
assert(first.fileName=="Écho_ЁЖ.ogg" and second.fileName=="écho_ёж.wav")
print("PASS Taunt Menu Audio and Animation tabs, layout, input, playback, cooldown, pinning, search, favorites, saved preferences and stale offers")
