-- Lua 5.4. Exercise the stock Derma settings tab without the optional LAN add-on.
local root="addons/prophunt_original/"
local gm,ui={},{}
local function create(class,parent)
    local item=setmetatable({class=class,children={}},{__index=ui})
    if parent then table.insert(parent.children,item) end
    return item
end
local function noop() end
for method in ("SetDark SetFont SetContentAlignment SetTextColor SetIcon"):gmatch("%S+") do
    ui[method]=noop
end
function ui:SetText(text) self.text=tostring(text) end
function ui:SetTooltip(text) self.tooltip=text end
function ui:SetWrap(wrap) self.wrap=wrap end
function ui:GetText() return self.text or "" end
function ui:SetEnabled(v) self.enabled=v end
function ui:IsEnabled() return self.enabled~=false end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetDecimals(n) self.decimals=n end
function ui:SetMinMax(min,max) self.min,self.max=min,max end
function ui:GetValue() return tonumber(self:GetText()) or 0 end
-- The number arrows clamp and fire OnValueChanged. Typing can leave an
-- empty string, a fractional value or an out-of-range number in the box.
function ui:SetValue(n)
    local old=self:GetValue()
    n=math.max(self.min,math.min(self.max,n))
    self:SetText(n)
    if n~=old then self:OnValueChanged(n) end
end
local function typeInto(box,text)
    assert(box:IsEnabled())
    box:SetText(text)
    box:OnValueChanged(box:GetValue())
end
function ui:AddSheet(name,panel)
    local sheet={Name=name,Panel=panel,Tab=create("DTab",self)}
    self.active=self.active or sheet.Tab
    return sheet
end
function ui:GetActiveTab() return self.active end
function ui:SetActiveTab(tab)
    if self.active~=tab then
        self:OnActiveTabChanged(self.active,tab)
        self.active=tab
    end
end
local function layout(panel,w,h)
    panel:PerformLayout(w,h)
    for i,item in ipairs(panel.children) do
        local x,y=item.x,item.y
        assert(x>=0 and y>=0 and item.w>0 and item.h>0 and x+item.w<=w and y+item.h<=h,"clipped "..item.class)
        for j=1,i-1 do
            local other=panel.children[j]
            assert(x+item.w<=other.x or other.x+other.w<=x or y+item.h<=other.y or other.y+other.h<=y,
                "overlapping settings controls")
        end
        if item.PerformLayout then layout(item,item.w,item.h) end
    end
end
local env=setmetatable({
    GM=gm,GAMEMODE=gm,CLIENT=true,vgui={Create=create},Color=noop,IsValid=function(p) return p~=nil end,
    table=setmetatable({Copy=function(t) local c={} for k,v in pairs(t) do c[k]=v end return c end},{__index=table})
},{__index=_G})
function env.include(path) return assert(loadfile(root.."lua/"..path,"t",env))() end
local rules=env.include("prop_hunt/settings.lua")
local phrases={}
dofile("tests/support/localization.lua")(env,phrases)
assert(loadfile(root.."gamemodes/prop_hunt/gamemode/cl_derma.lua","t",env))()
assert(loadfile(root.."gamemodes/prop_hunt/gamemode/cl_server_settings.lua","t",env))()

local frame=create("DFrame")
local tabs=create("DPropertySheet",frame)
frame.tabs=tabs
local guide=tabs:AddSheet("How to play",create("DPanel",tabs)).Tab
local request,denied
local opens=0
function gm:CanEditServerSettings() return not denied end
function gm:OpenContentEditor() opens=opens+1 end
function gm:RequestServerSettings(panel,draft,version,saveMap)
    assert(panel==frame.settings and not request,"wrong panel or duplicate request")
    if denied then return false end
    request={values=draft,version=version,saveMap=saveMap}
    return true
end
gm:AddServerSettingsTab(frame)
local p=assert(frame.settings)
assert(p.saveMap.tooltip:find("feature switches",1,true))
local function reply(ok,message,values,version)
    assert(request and p.pending)
    request=nil
    p:SettingsResult(ok,message,values,version)
    assert(not p.pending and not request)
end
local function checkFields(values)
    for _,field in ipairs(rules.fields) do
        local box=assert(p.inputs[field.key])
        assert(box.class=="DNumberWang" and box.decimals==0 and box.min==field.min and box.max==field.max)
        assert(box.tooltip:find(field.convar,1,true), "missing server ConVar in tooltip")
        assert(tonumber(box:GetText())==values[field.key],field.key)
    end
end
assert(not request,"loading F1 should not fetch private settings")
tabs:SetActiveTab(p.tab)
assert(request and not request.values and not p.apply:IsEnabled() and not p.inputs.duration:IsEnabled())
assert(not p.saveMap:IsEnabled() and not request.saveMap)
p.saveMap:DoClick()
p.reload:DoClick()
p.apply:DoClick()
local saved=rules.defaults()
saved.duration=180
reply(true,"Loaded",saved,7)
checkFields(saved)
assert(not p.apply:IsEnabled() and p.saveMap:IsEnabled())
p.apply:DoClick()
assert(not request,"unchanged settings sent")

p.defaults:DoClick()
checkFields(rules.defaults())
assert(p.apply:IsEnabled() and not p.saveMap:IsEnabled() and not request)
p.saveMap:DoClick()
assert(not request,"save must wait for applied edits")
p.revert:DoClick()
checkFields(saved)
local inputs=p.inputs
for _,text in ipairs({"","1.5","601","-1"}) do
    typeInto(inputs.autoTaunt,text)
    assert(not p.apply:IsEnabled() and not p.saveMap:IsEnabled(),"accepted invalid text "..text)
    p.apply:DoClick()
    p.saveMap:DoClick()
    assert(not request)
end
typeInto(inputs.autoTaunt,"0")
inputs.duration:SetValue(30)
inputs.hide:SetValue(26)
assert(not p.apply:IsEnabled(),"must leave five seconds for hunting")
inputs.hide:SetValue(25)
assert(p.apply:IsEnabled())
tabs:SetActiveTab(guide)
layout(p,592,280)
tabs:SetActiveTab(p.tab)
layout(p,688,280)
p.content:DoClick()
denied=true
p.content:DoClick()
denied=false
assert(opens==1 and p.content:GetText()=="Manage content")
assert(not request and inputs.autoTaunt:GetText()=="0" and inputs.hide:GetValue()==25,"lost draft")

p.apply:DoClick()
assert(request.version==7 and request.values.autoTaunt==0 and request.values.hide==25 and not request.saveMap)
assert(rules.validate(request.values))
assert(not p.apply:IsEnabled() and not p.saveMap:IsEnabled() and not p.revert:IsEnabled() and not p.defaults:IsEnabled())
p.apply:DoClick()
p.saveMap:DoClick()
p.reload:DoClick()
p.defaults:DoClick()
p.revert:DoClick()
assert(inputs.hide:GetValue()==25 and not inputs.hide:IsEnabled(),"pending draft changed")
reply(true,"Applied",request.values,8)
assert(not p.apply:IsEnabled() and p.saveMap:IsEnabled() and p.version==8)
p.saveMap:DoClick()
assert(request.saveMap and request.version==8 and not request.values)
assert(not p.saveMap:IsEnabled() and not p.reload:IsEnabled() and not inputs.reward:IsEnabled())
p.saveMap:DoClick()
p.reload:DoClick()
reply(true,"Map settings saved.",p.saved,8)
assert(p.status:GetText()=="Map settings saved." and p.saveMap:IsEnabled())
inputs.penalty:SetValue(10)
p.apply:DoClick()
assert(request.version==8 and request.values.penalty==10)
saved.reward=42
reply(false,"Settings changed. Review values.",saved,9)
assert(p.version==9 and not p.apply:IsEnabled() and p.status:GetText():find("Settings changed",1,true))
checkFields(saved)

p.saveMap:DoClick()
assert(request.saveMap and request.version==9)
saved.duration=210
reply(false,"Settings changed. Review values.",saved,10)
assert(p.status:GetText():find("Server values reloaded.",1,true) and p.version==10)
checkFields(saved)
p.saveMap:DoClick()
local diskError="Check the profiles and run ph_config_reload in the server console."
reply(false,diskError,saved,10)
assert(p.status.wrap and p.status:GetText()==diskError,"file error suggested the server reloaded")
inputs.reward:SetValue(1)
p.apply:DoClick()
assert(request.version==10)
reply(false,"Timed out")
assert(not p.apply:IsEnabled() and p.reload:IsEnabled() and inputs.reward:GetValue()==1)
p.apply:DoClick()
p.saveMap:DoClick()
assert(not request,"retry must first confirm the server state")
denied=true
p.reload:DoClick()
assert(not request and not p.pending,"failed request left the panel waiting")
denied=false
p.reload:DoClick()
assert(request and not request.values and not request.saveMap)
reply(true,"Reloaded",saved,10)
checkFields(saved)
assert(p.version==10 and not p.apply:IsEnabled())
inputs.reward:SetValue(13)
p.apply:DoClick()
assert(request.version==10)
reply(false,"Settings changed. Review values.",saved,11)
assert(inputs.reward:GetValue()==13 and p.apply:IsEnabled() and p.status:GetText():find("apply again",1,true))
p.apply:DoClick()
assert(request.version==11 and request.values.reward==13)
reply(true,"Applied",request.values,12)
p.saveMap:DoClick()
reply(false,"Timed out")
assert(not p.saveMap:IsEnabled() and p.reload:IsEnabled())

-- Switch the mounted phrases after creating the panel. Only the F1 display
-- should change. Request values, commands and custom text remain literal.
for line in io.lines(root.."resource/localization/fr/prophunt_settings.properties") do
    local id,value=line:match("^(prophunt%.[^=]+)=(.*)$")
    if id then phrases[id]=value:gsub("\\:",":") end
end
phrases["prophunt.admin.review"]="Vérifiez vos modifications."
phrases["prophunt.admin.reloaded"]="Valeurs actualisées."
phrases["prophunt.admin.hunt_time"]="Laissez 5 secondes."
phrases["prophunt.admin.field.hide"]="Cachette"
phrases["prophunt.admin.integer"]="{1} entre {2} et {3}"
local function status(ok,message,expected)
    p.reload:DoClick()
    reply(ok,message,saved,12)
    assert(p.status:GetText()==expected,p.status:GetText())
end
local T=gm.PHText
status(false,"No reply. Reload to check the server settings.",T("settings.timeout"))
status(false,"Invalid settings received. Reload to try again.",T("settings.invalid"))
status(false,diskError,T("settings.profiles","ph_config_reload"))
assert(p.status:GetText():find("ph_config_reload",1,true))
status(true,"Saved for future games on ph_test-2.","Paramètres enregistrés pour les prochaines parties sur ph_test-2.")
status(false,"Unknown setting: server_1",T("settings.unknown","server_1"))
status(false,"Prop Selector must be 0 or 1.",T("settings.toggle","ph_selector_enabled"))
status(false,"hide must be an integer from 3 to 120.","Cachette entre 3 et 120")
status(false,"pointsWin must be an integer from 0 to 1000.","ph_gpoints_win entre 0 et 1000")
for _,message in ipairs({"Saved for future games on {1}.","Save failed. Host override 100% {1}",
    "hide must be an integer from 4 to 17."}) do
    status(false,message,message)
end
typeInto(inputs.hide,"")
assert(p.status:GetText()=="Cachette entre 3 et 120")
typeInto(inputs.hide,"26")
inputs.duration:SetValue(30)
assert(p.status:GetText()=="Laissez 5 secondes.")
inputs.hide:SetValue(25)
p.apply:DoClick()
local stale="Settings changed. Review values."
reply(false,stale,saved,13)
assert(p.status:GetText()==T("settings.stale").." Vérifiez vos modifications." and inputs.hide:GetValue()==25)
p.reload:DoClick()
reply(false,stale,saved,14)
assert(p.status:GetText()==T("settings.stale").." Valeurs actualisées.")
print("PASS server settings tab, numeric edits, temporary apply, map save, stale revisions, timeout and localization")
