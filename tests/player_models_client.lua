-- Lua 5.4. Drive the Player Model tab without writing real client preferences.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, ui, vars, handlers, commands, timers = {}, {}, {}, {}, {}, {}
function gm:FeatureEnabled(key) assert(key=="models") return not self.disabled end
local clock, sent, writes, previews, voting = 0, 0, 0, 0, false
local account, updates = {}, 0
function gm:WhenMenuPreferencesReady(callback) return callback() end
function gm:GetMenuPreference(key, fallback)
    if account[key]~=nil then return account[key] end
    return fallback
end
function gm:SetMenuPreference(key, value)
    assert(key=="hunterModel" and type(value)=="string" or key=="propUseHunter" and type(value)=="boolean")
    account[key], updates=value,updates+1
end
local function convar(key, default, archive, userinfo)
    local expected = {ph_hunter_model="", ph_prop_use_hunter_model="0"}
    assert(archive and userinfo and default==expected[key] and not vars[key])
    local var = {value=default}
    vars[key] = var
    function var:GetString() return self.value end
    function var:GetBool() return self.value=="1" end
    function var:SetString(value) self.value=value writes=writes+1 end
    function var:SetBool(value) self:SetString(value and "1" or "0") end
    return var
end
local function noop() end
local function create(class, parent)
    local panel = setmetatable({class=class, children={}, lines={}}, {__index=ui})
    if parent then table.insert(parent.children, panel) end
    if class=="DListView" then panel.VBar=create("DVScrollBar") end
    return panel
end
for name in ("SetFont SetDark SetIcon SetContentAlignment SetTextColor SetMouseInputEnabled SetKeyboardInputEnabled " ..
    "SetPlaceholderText SetUpdateOnType SetMultiSelect SetSortable SetHideHeaders SetHeaderHeight SetDataHeight " ..
    "SetFOV SetLookAt SetCamPos SetTooltip AddColumn"):gmatch("%S+") do ui[name]=noop end
function ui:SetText(text) self.text=text end
function ui:GetText() return self.text or "" end
function ui:SetChecked(b) self.checked=b end
function ui:SetVisible(b) self.hidden=not b end
function ui:SetEnabled(b) self.enabled=b end
function ui:SetScroll(n) self.scroll=n end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:Clear() self.lines={} end
function ui:GetLines() return self.lines end
function ui:GetLine(i) return self.lines[i] end
function ui:SetSelected(on) self.selected=on end
function ui:AddLine(name)
    local line=create("DListView_Line")
    line.text=name
    table.insert(self.lines,line)
    return line
end
function ui:Click(i)
    for j,line in ipairs(self.lines) do line:SetSelected(i==j) end
    self:OnRowSelected(i,assert(self.lines[i]))
end
function ui:SetModel(path) self.model=path previews=previews+1 end
function ui:GetEntity() return self end
function ui:LookupSequence(name) assert(name=="idle_all_01") return 1 end
function ui:ResetSequence(index) assert(index==1) end
function ui:GetModelBounds() return {x=-16,y=-16,z=0},{x=16,y=16,z=72} end
function ui:AddSheet(name,panel,icon)
    assert(self.class=="DPropertySheet" and not self[name])
    local sheet={Panel=panel,Tab=create("DTab",self),icon=icon}
    self[name]=sheet
    self.active=self.active or sheet.Tab
    return sheet
end
function ui:SetActiveTab(tab)
    if self.active==tab then return end
    self:OnActiveTabChanged(self.active,tab)
    self.active=tab
end
function gm:ShowHelp()
    if self.PHMainMenu then return end
    local f=create("DFrame")
    self.PHMainMenu=f
    f.tabs=create("DPropertySheet",f)
    function f.tabs:OnActiveTabChanged(old,new) self.last=new end
    f.tabs:AddSheet("Controls",create("DScrollPanel",f.tabs),"icon16/keyboard.png")
    self:AddPlayerModelsTab(f)
end

local packet, hooks = nil, {}
local function read() return table.remove(packet,1) end
local env=setmetatable({
    GM=gm,GAMEMODE=gm,vgui={Create=create},Vector=noop,Color=noop,CreateClientConVar=convar,
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    IsValid=function(v) return v and not v.removed end,RealTime=function() return clock end,
    GetGlobalBool=function(k) assert(k=="InGamemodeVote") return voting end,
    file={Exists=function(path,realm) assert(realm=="GAME") return path~="models/missing.mdl" end},
    util={GetModelInfo=function(path) if path~="models/invalid.mdl" then return {} end end},
    timer={Simple=function(delay,fn) table.insert(timers,{delay=delay,fn=fn}) end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    net={Receive=function(name,fn) handlers[name]=fn end,ReadBool=read,ReadString=read,
        ReadUInt=function(bits) assert(bits==8) return read() end,
        Start=function(name) assert(name=="PH_RequestModels") end,
        SendToServer=function() sent=sent+1 end}
},{__index=_G})
local mounted = {}
dofile("tests/support/localization.lua")(env, mounted)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_player_models.lua","t",env))()
local function chunk(first, final, items)
    packet={first,final,#items}
    for _,item in ipairs(items) do
        table.insert(packet,item[1])
        table.insert(packet,item[2])
    end
    handlers.PH_PlayerModels()
end
local function search(p, text)
    p.search:SetText(text)
    p.search:OnValueChange(text)
end
voting=true
commands.ph_models()
assert(not gm.PHMainMenu)
voting=false
gm.disabled=true
commands.ph_models()
handlers.PH_OpenModels()
assert(not gm.PHMainMenu)
gm:ShowHelp()
assert(not gm.PHMainMenu.models and not gm.PHMainMenu.tabs["Player Model"] and sent==0)
gm.PHMainMenu,gm.disabled=nil,false
gm:ShowHelp()
local p=gm.PHMainMenu.models
local tabs=gm.PHMainMenu.tabs
local sheet=tabs["Player Model"]
assert(sheet.Panel==p and sheet.Tab==p.tab and sheet.icon=="icon16/user_suit.png")
assert(tabs.active==tabs.Controls.Tab and tabs.active~=p.tab)
assert(sent==0 and not p.prop.checked and previews==0 and writes==0)
tabs:SetActiveTab(p.tab)
assert(tabs.last==p.tab and sent==1 and p.pending)
tabs:SetActiveTab(tabs.Controls.Tab)
commands.ph_models()
assert(tabs.active==p.tab)
tabs:SetActiveTab(tabs.Controls.Tab)
handlers.PH_OpenModels()
assert(tabs.active==p.tab and tabs.last==p.tab and sent==1 and p.pending)
local function checkLayout(width,height)
    p:SetSize(width,height)
    p:PerformLayout(width,height)
    assert(p.list.h>=8*18 and p.preview.h>=200 and p.preview.w<p.preview.h and p.search.w>=260)
    for i,a in ipairs(p.children) do
        assert(a.x>=0 and a.y>=0 and a.w>0 and a.h>0 and a.x+a.w<=width and a.y+a.h<=p.h)
        for j=1,i-1 do
            local b=p.children[j]
            assert(a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y,"overlap")
        end
    end
end
checkLayout(592,284)
local smallList,smallPreview=p.list.h,p.preview.w
checkLayout(940,550)
assert(p.list.h>smallList and p.preview.w>smallPreview)
checkLayout(592,550)
checkLayout(940,284)
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    checkLayout(math.min(size[1]-48,940),math.min(size[2]-196,550))
end
local addon={"Workshop [Scout]","models/workshop/scout.mdl"}
chunk(false,true,{addon})
assert(not p.catalog)
chunk(true,false,{{"bad;cmd","models/unsafe.mdl"},{"bad path","models/../bad.mdl"},
    {"bad name.mdl","models/test.mdl"},{"error","models/error.mdl"},{"missing","models/missing.mdl"}})
assert(not p.catalog and previews==0)
chunk(false,true,{{"invalid","models/invalid.mdl"},addon})
assert(#p.catalog==4 and p.catalog[1].key=="" and p.list.lines[1].selected)
assert(previews==1 and writes==0 and not p.pending)
p.list:Click(2)
p.list:Click(3)
assert(previews==1 and writes==0 and p.list.lines[1].selected and p.status.text:find("unavailable"))
local stale=p.list.lines[1]
mounted["prophunt.menu.model.random"] = "אקראי"
search(p,"אקראי")
assert(#p.list.lines==1, "Search must accept the random option in reading order")
mounted["prophunt.menu.model.random"] = nil
search(p,"combine_soldier")
assert(#p.list.lines==0, "Random should not match its preview's file name")
search(p,"  [scout] ")
assert(#p.list.lines==1 and p.list.lines[1].entry.key==addon[1])
p.list:OnRowSelected(1,stale)
assert(writes==0)
p.list:Click(1)
assert(vars.ph_hunter_model.value==addon[1] and p.preview.model==addon[2] and p.status.text:find("next spawn"))
p.prop:OnChange(true)
assert(vars.ph_prop_use_hunter_model:GetBool() and writes==2)
assert(account.hunterModel==addon[1] and account.propUseHunter and updates==2)
search(p,"no such item")
assert(#p.list.lines==0 and p.count.text:find("No matching"))
p.clear:DoClick()
assert(p.list.lines[4].selected and writes==2)
gm.PHMainMenu=nil
handlers.PH_OpenModels()
p=gm.PHMainMenu.models
assert(p.prop.checked and sent==1 and p.pending)
-- A response to an earlier panel cannot satisfy a delayed request.
chunk(true,true,{addon})
assert(not p.catalog and p.pending)
clock=2
timers[2].fn()
timers[1].fn()
assert(sent==2 and p.pending)
chunk(true,true,{addon})
assert(p.caption.text==addon[1] and writes==2)
local function reopen()
    gm.PHMainMenu=nil
    gm:OpenPlayerModels()
    return gm.PHMainMenu.models
end
local before=sent
hooks.PHFeatureChanged("shop",false)
for i=1,5 do
    p=reopen()
    assert(sent==before and not p.pending and p.list.lines[2].selected and p.caption.text==addon[1])
end
local exists=env.file.Exists
env.file.Exists=function() return false end
p=reopen()
assert(sent==before and p.preview.hidden and p.status.text:find("missing on this computer"))
env.file.Exists=exists
account.hunterModel=""
p=reopen()
assert(sent==before and p.list.lines[1].selected and p.caption.text:find("Random") and writes==2)
account.hunterModel=addon[1]
p=reopen()
assert(sent==before and not p.preview.hidden and p.list.lines[2].selected)
p.list:Click(1)
assert(vars.ph_hunter_model.value=="" and writes==3)
clock=5
p.reload:DoClick()
assert(sent==before+1 and not p.catalog and p.pending)
for i=1,1024,100 do
    local items={}
    for n=i,math.min(1024,i+99) do items[#items+1]={"Model "..n,"models/custom/m"..n..".mdl"} end
    chunk(i==1,i+99>=1024,items)
end
assert(#p.catalog==1025 and #p.list.lines==60 and p.next.enabled and not p.prev.enabled)
for i=1,5 do
    clock=clock+2 -- Each opening is outside the request cooldown.
    p=reopen()
    assert(#p.catalog==1025 and #p.list.lines==60 and sent==before+1)
end
p.next:DoClick()
assert(p.page==2 and p.list.lines[1].entry.key=="Model 60")
search(p,"custom/M1024.")
assert(p.page==1 and #p.list.lines==1)
p.list:Click(1)
assert(vars.ph_hunter_model.value=="Model 1024")
clock=clock+2
p.reload:DoClick()
chunk(true,false,{addon})
timers[#timers].fn()
assert(not p.pending and p.reload.enabled and p.status.text:find("Could not load"))
chunk(false,true,{addon})
clock=clock+2
p=reopen()
assert(p.pending and not p.catalog and sent==before+3)
chunk(true,true,{})
assert(#p.catalog==1 and p.status.text:find("Using Random") and vars.ph_hunter_model.value=="Model 1024")

-- A new machine may have different archived choices. Opening the panel,
-- missing files and stale controls must not overwrite either set of values.
local old=p
account={hunterModel=addon[1], propUseHunter=false}
gm.PHMainMenu=nil
clock=clock+2
gm:OpenPlayerModels()
p=gm.PHMainMenu.models
assert(p.pending and not p.catalog and sent==before+4)
chunk(true,true,{addon,{"missing","models/missing.mdl"}})
assert(p.list.lines[2].selected and p.caption.text==addon[1] and not p.prop.checked)
p.list:Click(3)
assert(p.list.lines[2].selected and p.status.text:find("unavailable"))
old.prop:OnChange(true)
clock=clock+2
p.reload:DoClick()
chunk(true,true,{})
assert(p.status.text:find("Using Random") and account.hunterModel==addon[1])
assert(account.propUseHunter==false and vars.ph_prop_use_hunter_model:GetBool())
assert(vars.ph_hunter_model.value=="Model 1024" and writes==4 and updates==4)
p.list:Click(1)
assert(account.hunterModel=="" and vars.ph_hunter_model.value=="" and updates==5)

-- A complete fresh response is required after every model lifecycle change.
local function fresh()
    clock=clock+2
    local last=sent
    local panel=reopen()
    assert(sent==last+1 and panel.pending and not panel.catalog)
    return panel
end
p=fresh()
chunk(true,true,{addon,addon})
p=fresh()
chunk(true,true,{addon,{"bad;key","models/bad.mdl"}})
p=fresh()
chunk(true,false,{addon})
chunk(false,true,{{"other","models/other.mdl"}})
p=fresh()
chunk(true,false,{addon})
chunk(true,true,{addon})
assert(not p.pending and not p.catalog and p.reload.enabled)
p=fresh()
chunk(true,true,{addon})
assert(reopen().catalog==p.catalog)
gm.disabled=true
hooks.PHFeatureChanged("models",false)
gm.disabled=false
hooks.PHFeatureChanged("models",true)
p=fresh()
chunk(true,true,{addon})
hooks.OnReloaded()
assert(not p.catalog and #p.list.lines==0 and p.reload.enabled)
p=fresh()
chunk(true,true,{addon})
hooks.InitPostEntity()
p=fresh()
chunk(true,false,{addon})
hooks.OnReloaded()
chunk(false,true,{{"other","models/other.mdl"}})
assert(not p.pending and not p.catalog and #p.list.lines==0)
p=fresh()
assert(writes==5 and updates==5)
print("PASS player model selection, search, chunking, preview guards, archives, timing, resize and recovery")
