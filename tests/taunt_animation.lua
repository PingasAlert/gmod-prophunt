-- Lua 5.4. Exercise the Animation page without a player or a network.
local gm = {PHTauntActs={
    {name="Wave", verb="wave", activity=1},
    {name="Dance", verb="dance", activity=2},
    {name="Laugh", verb="laugh", activity=3},
    {name="Cheer", verb="cheer", activity=4}
}}
local rigs = {
    classic={{9,1.5},{12,2},{22,0},{16,4,99}},
    custom={{0,2.5},{5,2},{1,3}},
    partial={nil,nil,{27,3.5}},
    none={}
}
local now, changes, models = 0, 0, 0
local ui = {}
local function create(kind, parent)
    local p=setmetatable({kind=kind,parent=parent,rows={}},{__index=ui})
    if kind=="DListView" then p.VBar=create("DVScrollBar",p) end
    return p
end
for name in ("SetMultiSelect SetDataHeight SetFixedWidth SetFOV SetDark SetFont " ..
    "SetContentAlignment SetScroll SetLookAt SetCamPos"):gmatch("%S+") do ui[name]=function() end end
function ui:SetMouseInputEnabled(on) self.mouse=on end
function ui:SetKeyboardInputEnabled(on) self.keyboard=on end
function ui:SetVisible(on) self.visible=on end
function ui:SetText(text) self.text=text end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:AddColumn() return self end
function ui:SetTooltip(text) self.tip=text end
function ui:SetSelected(on) self.selected=on end
function ui:SetSortValue(i,value) assert(i==2) self.seconds=value end
function ui:GetLine(i) return self.rows[i] end
function ui:GetColumnText(i) return self.columns[i] end
function ui:AddLine(...)
    local row=create("DListView_Line",self)
    row.columns={...}
    self.rows[#self.rows+1]=row
    return row
end
function ui:Clear() self.rows={} end
function ui:GetActiveTab() return self.active end
function ui:GetPanel() return self.panel end
function ui:GetEntity() return self.ent end
function ui:SetModel(path)
    models=models+1
    local rig=rigs[path]
    self.ent=nil
    if not rig then return end
    local ent={sequences={}}
    for activity,entry in pairs(rig) do
        ent.sequences[entry[1]]={duration=entry[2],activity=entry[3] or activity}
    end
    function ent:GetModelBounds() return {x=-16,y=-16,z=0},{x=16,y=16,z=72} end
    function ent:SelectWeightedSequence(act) return rig[act] and rig[act][1] or -1 end
    function ent:SequenceDuration(seq) return self.sequences[seq].duration end
    function ent:GetSequenceActivity(seq) return self.sequences[seq].activity end
    function ent:ResetSequence(seq) self.sequence=seq end
    function ent:SetCycle(cycle) self.cycle=cycle end
    self.ent=ent
end
local env=setmetatable({
    GM=gm,vgui={Create=create},IsValid=function(p) return p~=nil end,
    Vector=function() return {} end,RealTime=function() return now end,
    file={Exists=function(path,area) assert(area=="GAME") return path~="missing" end},
    util={GetModelInfo=function(path) if path~="broken" then return {} end end}
},{__index=_G})
local root="addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
dofile("tests/support/localization.lua")(env)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_taunt_animation.lua","t",env))()
local tabs=create("DPropertySheet")
local page=gm:CreateTauntAnimation(tabs,function() changes=changes+1 end)
local preview,list=page.preview,page.list
assert(not preview.mouse and not preview.keyboard and models==0 and changes==0)
for _,size in ipairs({{520,190},{596,384},{800,260}}) do
    local w,h=table.unpack(size)
    page:PerformLayout(w,h)
    assert(list.x+list.w<preview.x and list.y+list.h<=h)
    assert(preview.w==preview.h and preview.w>0 and preview.x+preview.w<=w and preview.y+preview.h<=h-28)
end
tabs.active=create("DTab")
tabs.active.panel=page
page:RefreshModel("classic")
assert(changes==1 and models==1 and preview.visible and preview:PreDrawModel())
assert(page.selected==2 and #list.rows==2 and list.rows[2].tip=="act dance")
local ent=preview:GetEntity()
assert(ent.sequence==12 and ent.cycle==0)
now=2.5
preview:LayoutEntity(ent)
assert(ent.cycle==0.25,"non-looping sequence must repeat at native speed")
page:RefreshModel("classic")
assert(changes==1 and models==1 and ent.cycle==0.25)
page:Replay()
assert(ent.cycle==0)
local wave=list.rows[1]
list:OnRowSelected(1,wave)
assert(page.selected==1 and ent.sequence==9 and changes==2)
tabs.active.panel={}
assert(not preview:PreDrawModel(),"preview visible over Audio")
list:OnRowSelected(2,list.rows[2])
assert(page.selected==1 and changes==2)
tabs.active.panel=page
page:RefreshModel("custom")
assert(page.selected==1 and preview:GetEntity().sequence==0 and changes==3)
list:OnRowSelected(1,wave)
assert(changes==3,"old row selected on another rig")
page:RefreshModel("partial")
assert(page.selected==3 and #list.rows==1 and list.rows[1].seconds==3.5)
for _,path in ipairs({"none","missing","broken","noentity",false}) do
    page:RefreshModel(path)
    assert(not page.selected and not preview.visible and not preview:PreDrawModel() and #list.rows==0)
    page:Replay()
end
print("PASS animation preview, looping, tab visibility, rig changes and unsupported gestures")
