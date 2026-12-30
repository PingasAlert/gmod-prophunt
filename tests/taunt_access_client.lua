-- Lua 5.4. Drive the real F1 tab with a minimal Derma and network stand-in.
local gm, ui, sent, timers = {}, {}, {}, {}
local permitted = true
function gm:CanEditServerSettings() return permitted end
local function create(class, parent)
    local panel = setmetatable({class=class, children={}, scroll=0}, {__index=ui})
    if parent then table.insert(parent.children,panel) end
    return panel
end
local function noop() end
for name in ("SetDark SetIcon SetTextColor SetWrap SetContentAlignment SetPlaceholderText SetUpdateOnType Dock"):gmatch("%S+") do
    ui[name] = noop
end
function ui:SetText(text) self.text=text end
function ui:GetText() return self.text or "" end
function ui:SetTooltip(tip) self.tip=tip end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:SetTall(h) self.h=h end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:SetEnabled(on) self.enabled=on end
function ui:IsEnabled() return self.enabled~=false end
function ui:SetVisible(on) self.visible=on end
function ui:IsVisible() return self.visible~=false end
function ui:GetVBar() return self end
function ui:GetScroll() return self.scroll end
function ui:SetScroll(y) self.scroll=y end
function ui:SetChecked(on) self.checked=on end
function ui:Toggle()
    assert(self:IsEnabled())
    self:SetChecked(not self.checked)
    self:OnChange(self.checked)
end
function ui:AddSheet(name,panel)
    assert(name=="Taunt access" and panel.class=="DPanel")
    return {Tab=create("DTab")}
end
function ui:SetActiveTab(tab)
    self:OnActiveTabChanged(self.active,tab)
    self.active=tab
end

local receiver, packet, incoming
local net = {}
function net.Receive(name,fn) assert(name=="PH_TauntAccessResult") receiver=fn end
function net.Start(name) packet={name=name} end
function net.WriteUInt(value,width)
    local n=#packet
    assert(width==(n<2 and 32 or n==2 and 10 or 3) and value>=0 and value<2^width)
    table.insert(packet,value)
end
function net.SendToServer() table.insert(sent,packet) end
local function read(kind)
    local field=table.remove(incoming,1)
    assert(field and field[1]==kind,"wrong reply format")
    return field[2]
end
net.ReadUInt=read
function net.ReadString() return read("string") end
function net.ReadBool() return read("bool") end
local env=setmetatable({
    GM=gm, GAMEMODE=gm, net=net, vgui={Create=create}, Color=noop, TOP=1,
    IsValid=function(p) return p and not p.removed end,
    timer={Simple=function(seconds,fn) assert(seconds==5) table.insert(timers,fn) end}
},{__index=_G})
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local phrases={}
dofile("tests/support/localization.lua")(env,phrases)
assert(loadfile(root.."cl_derma.lua","t",env))()
assert(loadfile(root.."cl_taunt_access.lua","t",env))()

local function reply(id,ok,message,revision,catalog,count)
    incoming={{32,id},{"bool",ok},{"string",message},{32,revision},{10,count or #catalog}}
    for _,sound in ipairs(catalog) do
        table.insert(incoming,{"string","phe_taunts/"..sound[1]})
        table.insert(incoming,{3,sound[2]})
    end
    receiver()
end
local function layout(p,w,h)
    p:SetSize(w,h)
    p:PerformLayout(w,h)
    p.grid:Think()
    for i,a in ipairs(p.children) do
        assert(a.x>=0 and a.y>=0 and a.w>0 and a.h>0 and a.x+a.w<=w and a.y+a.h<=h)
        for j=1,i-1 do
            local b=p.children[j]
            if a~=p.empty and b~=p.empty then
                assert(a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y,"overlap")
            end
        end
    end
    for _,row in ipairs(p.rows) do
        if row:IsVisible() then
            assert(row.item and row.name.tip==row.item.path)
            for i,box in ipairs(row.boxes) do
                local header=p.headers[i]
                assert(math.abs(header.x+header.w/2-(p.list.x+box.x+box.w/2))<=1,"misaligned column")
                assert(box.x>=row.name.x+row.name.w and box.x+box.w<=row.w)
            end
        end
    end
end
local function open()
    local frame=create("DFrame")
    gm.PHMainMenu=frame
    frame.tabs=create("DPropertySheet",frame)
    function frame.tabs:OnActiveTabChanged(old,new) self.last=new end
    local before=#sent
    gm:AddTauntAccessTab(frame)
    local p=frame.tauntAccess
    layout(p,592,280)
    local other=create("DTab")
    frame.tabs:SetActiveTab(other)
    assert(#sent==before and frame.tabs.last==other,"changed sibling tabs or fetched eagerly")
    frame.tabs:SetActiveTab(p.tab)
    assert(p.pending and #sent==before+1 and packet.name=="PH_TauntAccessOpen" and #packet==1)
    assert(not p.save:IsEnabled() and not p.reload:IsEnabled())
    frame.tabs:SetActiveTab(other)
    frame.tabs:SetActiveTab(p.tab)
    assert(frame.tabs.last==p.tab and #sent==before+1)
    return p
end
local function search(p,query)
    p.search:SetText(query)
    p.search:OnValueChange(query)
    p.grid:Think()
end
local sounds={{"one.ogg",7},{"Folder/two_words.ogg",2},{"Folder/three.ogg",4},{"four.ogg",0}}
local old=open()
local first=packet[1]
local p=open()
reply(first,true,"",1,sounds)
timers[1]()
assert(p.pending and #p.items==0 and old.pending,"late reply affected a reopened tab")
reply(packet[1],true,"",0,sounds)
assert(#incoming==0 and not p.pending and p.revision==0 and not p.save:IsEnabled())
layout(p,592,280)
layout(p,688,280)
assert(p.rows[2].boxes[2].checked and not p.rows[2].boxes[1].checked)
p.rows[1].boxes[1]:Toggle()
assert(p.items[1].mask==6 and p.save:IsEnabled())
p.rows[1].boxes[1]:Toggle()
assert(p.items[1].mask==7 and not p.save:IsEnabled())
search(p,"  PHE_TAUNTS/folder/TWO WoRDS ")
assert(#p.matches==1 and p.rows[1].item==p.items[2] and not p.rows[2]:IsVisible())
p.rows[1].boxes[3]:Toggle()
assert(p.items[2].mask==6)
search(p,"[.*")
assert(#p.matches==0 and p.empty:IsVisible() and not p.headers[2]:IsEnabled())
search(p,"Folder/")
p.headers[1]:DoClick()
p.headers[3]:DoClick()
p.grid:Think()
assert(p.items[2].mask==3 and p.items[3].mask==1 and not p.rows[2].boxes[3].checked)
p.save:DoClick()
assert(packet.name=="PH_TauntAccessSave" and packet[2]==0 and packet[3]==4 and #packet==7)
assert(packet[4]==7 and packet[5]==3 and packet[6]==1 and packet[7]==0,"wrong order or hidden edits")
p.grid:Think()
assert(not p.rows[1].boxes[1]:IsEnabled())
p.save:DoClick()
p.reload:DoClick()
assert(#sent==3,"pending request was duplicated")
reply(packet[1],false,"Settings changed.",3,sounds)
assert(p.status:GetText()=="Settings changed." and not p.save:IsEnabled() and p.items[2].mask==2)
p.clear:DoClick()
p.grid:Think()
assert(#p.matches==4 and not p.clear:IsEnabled())
p.rows[4].boxes[2]:Toggle()
p.save:DoClick()
assert(packet[2]==3 and packet[7]==2)
local late=packet[1]
timers[#timers]()
assert(not p.pending and p.reload:IsEnabled() and not p.save:IsEnabled())
p.reload:DoClick()
reply(late,true,"",4,sounds)
assert(p.pending,"timed-out response was reused")
reply(packet[1],true,"",4,{},513)
assert(not p.pending and not p.save:IsEnabled() and p.status:GetText():find("Invalid"))
p.reload:DoClick()
reply(packet[1],true,"",4,{})
p.grid:Think()
assert(p.empty:IsVisible() and not p.rows[1]:IsVisible() and not p.headers[3]:IsEnabled())

local full={}
for i=1,512 do full[i]={"pack/clip_"..i..".ogg",7} end
p.reload:DoClick()
reply(packet[1],true,"",4,full)
layout(p,592,280)
p.list:SetScroll(p.grid.h-p.list.h)
p.grid:Think()
assert(#p.rows<=10 and p.rows[1].item==p.items[506],"deep scroll did not recycle controls")
assert(p.rows[7].y+p.rows[7].h<=p.grid.h and p.list.h==7*24,"last row clipped")
p.rows[7].boxes[1]:Toggle()
assert(p.items[512].mask==6 and p.items[7].mask==7)
search(p,"clip_1.")
assert(p.list:GetScroll()==0 and p.rows[1].item==p.items[1])
p.save:DoClick()
assert(packet[3]==512 and #packet==515 and packet[515]==6)
full[512][2]=6
reply(packet[1],true,"Saved.",5,full)
assert(p.revision==5 and not p.save:IsEnabled() and p.status:GetText()=="Saved.")
local total=#sent
permitted=false
p.reload:DoClick()
assert(#sent==total)
permitted=true
p.reload:DoClick()
permitted=false
reply(packet[1],true,"",6,sounds)
assert(p.revision==5 and p.pending,"reply accepted after lost permissions")
permitted=true
p=open()
local messages={
    {"check_file",false,"Check taunt_access.json and run ph_taunt_access_reload on the server."},
    {"stale",false,"Taunt access changed. Review the latest settings."},
    {"unchanged",true,"No changes to save."},
    {"save_failed",false,"Could not save taunt access. Check the server files."},
    {"saved",true,"Taunt access saved for all maps."},
}
for _,case in ipairs(messages) do
    local suffix,ok,source=table.unpack(case)
    local key="prophunt.admin.access."..suffix
    reply(packet[1],ok,source,6,sounds)
    assert(p.status:GetText()==source,"English fallback changed "..key)
    p.reload:DoClick()
    phrases[key]=suffix=="check_file" and "Exécutez {2} après vérification de {1}." or "Traduit "..suffix
    reply(packet[1],ok,source,6,sounds)
    local expected=suffix=="check_file"
        and "Exécutez ph_taunt_access_reload après vérification de taunt_access.json." or "Traduit "..suffix
    assert(p.status:GetText()==expected,"untranslated message "..key)
    p.reload:DoClick()
end
local custom="No changes to save. 100% {1}"
local clip="Été/ЁЖ_100%_{1}.ogg"
reply(packet[1],false,custom,6,{{clip,7}})
search(p,"été/ёж 100%")
assert(p.status:GetText()==custom and #p.matches==1 and p.rows[1].name:GetText()==clip)
assert(p.rows[1].name.tip=="phe_taunts/"..clip)
print("PASS F1 taunt access, filtered bulk edits, scrolling, layout, request order, permissions and late replies")
