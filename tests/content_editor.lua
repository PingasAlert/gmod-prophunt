-- Lua 5.4. Drive the Derma editor against the real shared catalog and
-- client network code. Packets, JSON, mounted content and time are local.
local root="addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, ui={}, {}
local allowed, sw, sh=false,640,480
function gm:CanEditServerSettings() return allowed end
local function noop() end
for name in ("SetSkin SetIcon SetScreenLock SetTitle SetDark SetFont SetWrap SetTextColor SetTooltip " ..
        "SetPlaceholderText SetUpdateOnType SetSortItems SetMultiSelect SetSortable SetDataHeight " ..
        "SetFixedWidth Center MakePopup Think"):gmatch("%S+") do ui[name]=noop end
local function create(class,parent)
    local panel=setmetatable({class=class,children={},choices={},lines={}},{__index=ui})
    if parent then table.insert(parent.children,panel) end
    if class=="DListView" then panel.VBar=create("VBar") end
    return panel
end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:SetVisible(v) self.hidden=not v end
function ui:SetEnabled(v) self.disabled=not v end
function ui:SetSelected(v) self.selected=v end
function ui:SetText(v) self.text=tostring(v) end
function ui:GetText() return self.text or "" end
function ui:GetScroll() return self.scroll or 0 end
function ui:SetScroll(y) self.scroll=y end
function ui:AddChoice(name,value) table.insert(self.choices,{name,value}) end
function ui:ChooseOptionID(i)
    local entry=assert(self.choices[i])
    self:SetText(entry[1])
    if self.OnSelect then self:OnSelect(i,entry[1],entry[2]) end
end
function ui:AddColumn() return create("Column") end
function ui:AddLine(...)
    local line=create("Line")
    line.values={...}
    table.insert(self.lines,line)
    return line
end
function ui:GetLine(i) return self.lines[i] end
function ui:Clear() self.lines={} end
function ui:Remove() self.removed=true end
function ui:Close() self:OnClose() self:Remove() end

local events, receivers, timers, records = {}, {}, {}, {}
local function fire(name,...) if events[name] then events[name](...) end end
local function encode(t)
    table.insert(records,t)
    return "["..#records.."]"
end
local function decode(raw) return records[tonumber(raw:match("%d+"))] end
local packet, sent, input
local function receive(name,...)
    input={...}
    receivers[name]()
    assert(#input==0)
end
local function read() return table.remove(input,1) end
local env=setmetatable({
    CLIENT=true,GM=gm,GAMEMODE=gm,Color=noop,GetGlobalBool=function() return false end,
    IsValid=function(p) return p~=nil and not p.removed end,
    ScrW=function() return sw end,ScrH=function() return sh end,vgui={Create=create},
    file={Exists=function() return true end},util={TableToJSON=encode,JSONToTable=decode},
    timer={Simple=function(_,fn) timers[#timers+1]=fn end},
    hook={Add=function(name,_,fn) events[name]=fn end,Run=fire},
    net={
        Receive=function(name,fn) receivers[name]=fn end,
        Start=function(name) assert(not sent and not packet and name=="PH_ContentEdit") packet={} end,
        WriteUInt=function(n,bits) assert(bits==(packet.id and 32 or 8)) if bits==8 then packet.id=n else packet.version=n end end,
        WriteString=function(raw) packet.edit=assert(decode(raw)) end,
        SendToServer=function() sent,packet=packet,nil end,
        ReadString=read,ReadUInt=read,ReadBool=read
    }
},{__index=_G})
-- Mount only French replies so existing English labels also exercise fallback.
local mounted = {}
for line in io.lines("addons/prophunt_original/resource/localization/fr/prophunt_editor.properties") do
    local key, value = line:match("^([^=]+)=(.*)$")
    if key then mounted[key] = value:gsub("\\:", ":") end
end
dofile("tests/support/localization.lua")(env,mounted)
for _,name in ipairs({"cl_derma","sh_shop","sh_sprays","sh_dice","sh_content","cl_content","cl_content_editor"}) do
    assert(loadfile(root..name..".lua","t",env))()
end

local c=gm.PHContent
local version, states, items, rolls, sprays=0,{},{},{},{}
local function sync()
    version=version+1
    receive("PH_ContentSync",version,encode({shop=encode(items),dice=encode(rolls),sprays=sprays,states=states}))
end
local function reply(ok,message)
    local id=sent.id
    sent=nil
    if ok then sync() end
    receive("PH_ContentResult",id,ok,message or "Saved")
end
local function request(group,action,value)
    assert(sent and sent.version==version and sent.edit.group==group and sent.edit.action==action)
    assert(sent.edit.value==value or value==nil and type(sent.edit.value)=="table")
    return sent.edit.value
end
local function check(panel)
    local visible={}
    for _,child in ipairs(panel.children) do
        if not child.hidden and not child.removed then
            local x,y,w,h=child.x,child.y,child.w,child.h
            assert(x>=0 and y>=0 and w>0 and h>0 and x+w<=panel.w and y+h<=panel.h,"clipped "..child:GetText())
            for _,other in ipairs(visible) do
                assert(x+w<=other.x or other.x+other.w<=x or y+h<=other.y or other.y+other.h<=y,
                    "overlap "..child:GetText().." and "..other:GetText())
            end
            table.insert(visible,child)
            check(child)
        end
    end
end
assert(not gm:OpenContentEditor() and not sent)
allowed=true
local f=gm:OpenContentEditor()
assert(f==gm:OpenContentEditor() and f.add.disabled and f.reload.disabled)
request("badge","list","")
reply(true,"Changes are saved across maps.")
assert(f.status:GetText() == mounted["prophunt.editor.persist"])
assert(not f.add.disabled and f.toggle.disabled and f.archive.disabled)
local function sizes()
    for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
        sw,sh=size[1],size[2]
        f:Think()
        assert(f.w<sw and f.h<sh)
        check(f)
    end
end
local function button(title,optional)
    for _,panel in ipairs(f.form.children) do
        if panel.class=="DButton" and panel:GetText()==title then return panel end
    end
    assert(optional,"missing "..title)
end
local function choose(control,value)
    for i,choice in ipairs(control.choices) do
        if choice[2]==value then return control:ChooseOptionID(i) end
    end
    error("missing choice "..value)
end
local function selectLine(i) f.list:OnRowSelected(i,assert(f.list:GetLine(i))) end
sizes()
mounted["prophunt.admin.builtin"] = "מובנה"
f.search:SetText("מובנה")
f.search:OnValueChange()
assert(#f.list.lines>0, "Search must accept translated source names in reading order")
mounted["prophunt.admin.builtin"] = nil
f.search:SetText("detective")
f.search:OnValueChange()
assert(#f.list.lines==1 and f.list.lines[1].row.id==2)
selectLine(1)
f.list.VBar:SetScroll(37)
f.toggle:DoClick()
f.toggle:DoClick()
request("badge","disable","2")
states["badge/2"]="disabled"
reply(true,"Detective is disabled.")
assert(f.status:GetText() == "« Detective » est désactivé.")
assert(f.search:GetText()=="detective" and f.list.VBar:GetScroll()==37)
assert(f.selected.id==2 and f.list.lines[1].selected and f.toggle:GetText()=="Enable")
f.toggle:DoClick()
request("badge","enable","2")
states["badge/2"]=nil
reply(true)
f.archive:DoClick()
sizes()
assert(not sent)
button("Cancel"):DoClick()
assert(not sent and not f.form)
f.archive:DoClick()
states["badge/2"]="disabled"
sync()
button("Remove and refund"):DoClick()
assert(not sent and not f.form and f.status:GetText():find("changed"))
f.archive:DoClick()
button("Remove and refund"):DoClick()
request("badge","refund","2")
states["badge/2"]="removed"
reply(true,"Detective removed. Owners receive refunds on account access.")
assert(f.status:GetText() == gm.PHText("editor.refund", "Detective"))
assert(f.archive.disabled and f.toggle:GetText()=="Restore")
f.toggle:DoClick()
request("badge","restore","2")
states["badge/2"]=nil
reply(true)
f.archive:DoClick()
button("Remove, keep ownership"):DoClick()
request("badge","remove","2")
reply(true)
f.clear:DoClick()

-- Every form emits a typed definition that the shared validators accept.
for _,group in ipairs(c.groups) do
    choose(f.category,group)
    assert(#f.list.lines>0 and f.group==group)
    f.add:DoClick()
    sizes()
    local fields=f.form.fields
    if group=="spray" then
        fields.file:SetText("../bird.png")
        button("Add"):DoClick()
        assert(not sent)
        fields.file:SetText("extras/bird.png")
        for _, case in ipairs({
            {"Missing materials/prop_hunt/sprays/extras/bird.png", "Fichier manquant : materials/prop_hunt/sprays/extras/bird.png"},
            {"Duplicate spray file extras/bird.png", "Fichier de tag en double : extras/bird.png"},
            {"Duplicate spray file extras/bird.png (custom)", "Duplicate spray file extras/bird.png (custom)"}
        }) do
            button("Add"):DoClick()
            request(group,"add")
            reply(false,case[1])
            assert(f.status:GetText()==case[2])
        end
        button("Add"):DoClick()
        local row=request(group,"add")
        assert(row.file=="extras/bird.png")
        sprays[1]=row.file
    elseif group=="rtd" then
        choose(fields.effect,"outgoing")
        assert(fields.role.disabled and fields.role.choice=="hunters")
        choose(fields.effect,"jump")
        assert(not fields.role.disabled)
        choose(fields.effect,"gravity")
        fields.benefit:SetText("Moon Hop")
        fields.drawback:SetText("Extra Weight")
        fields.percent:SetText("31")
        button("Add pair"):DoClick()
        assert(not sent and fields.role.disabled)
        fields.percent:SetText("22")
        button("Add pair"):DoClick()
        local row=request(group,"add")
        assert(row.role=="props" and row.effect=="gravity" and row.percent==22)
        rolls[1]=row
        assert(gm.PHDice.ValidatePairs(encode(rolls)))
    else
        for _,choice in ipairs(fields.base.choices) do
            local item=gm.PHShop.items[choice[2]]
            assert(item.slot==group and not item.base and not item.tf2 and not item.personal)
        end
        fields.name:SetText("New "..group)
        if group=="badge" then
            fields.price:SetText("4.5")
            button("Add"):DoClick()
            assert(not sent)
            fields.price:SetText("35")
            fields.icon:SetText("icon16/star.png")
            button("Add"):DoClick()
            request(group,"add")
            reply(false,"Name already taken")
            assert(f.status:GetText()=="Name already taken")
            assert(fields==f.form.fields and fields.price:GetText()=="35" and not button("Add").disabled)
            for _, case in ipairs({
                {"invalid item at row 4", "editor.shop_invalid"},
                {"duplicate at row 4", "editor.shop_duplicate"}
            }) do
                button("Add"):DoClick()
                request(group,"add")
                reply(false,"Shop: " .. case[1] .. ". Check the name, price and asset path.")
                assert(f.status:GetText()==gm.PHText(case[2],4))
            end
            fields.name:SetText("Gold Leaf")
        elseif group=="trail" then
            fields.width:SetText("14")
            fields.material:SetText("trails/laser")
        elseif group=="hat" then
            fields.model:SetText("models/props_junk/watermelon01.mdl")
            fields.scale:SetText("0.7")
            fields.height:SetText("-5.25")
        elseif group=="death" then
            choose(fields.base,23)
            assert(fields.rgb.disabled)
            choose(fields.base,11)
            assert(not fields.rgb.disabled)
        end
        if fields.rgb then
            fields.rgb:SetText("256 40 90")
            button("Add"):DoClick()
            assert(not sent)
            fields.rgb:SetText("15, 50, 205")
        end
        button("Add"):DoClick()
        local row=request(group,"add")
        assert(not row.id and row.base and row.price==(group=="badge" and 35 or 25))
        if fields.height then assert(row.height==-5.25) end
        if fields.rgb then assert(table.concat(row.rgb,",")=="15,50,205") end
        row.id=c.ranges[group]
        items[#items+1]=row
        assert(gm.PHShop.ValidateCustom(encode(items)))
    end
    if group=="badge" then
        reply(true, "Added item #100.")
        assert(f.status:GetText()=="Article n° 100 ajouté.")
    else
        reply(true)
    end
    assert(not f.form and not f.pending)
    if group=="spray" or group=="rtd" then
        if group=="spray" then
            receive("PH_SprayCatalog",1,"automatic.png")
            assert(f.list.lines[#f.list.lines].row.item.key=="custom/extras/bird.png")
        end
        selectLine(1)
        f.archive:DoClick()
        sizes()
        assert(not button("Remove and refund",true))
        button("Remove"):DoClick()
        request(group,"remove","1")
        reply(true)
    end
end
f.reload:DoClick()
request("badge","list","")
timers[#timers]()
sent=nil
assert(not f.reload.disabled and f.status:GetText()==mounted["prophunt.editor.timeout"])
local original = c.Send
c.Send = function() return false,"Waiting for the previous change." end
f.reload:DoClick()
assert(f.status:GetText()==mounted["prophunt.editor.busy"] and not f.pending)
c.Send = original
f.reload:DoClick()
local diagnostic = "Check prop_hunt/content.json and reload the map. Invalid file."
reply(false, diagnostic)
assert(f.status:GetText()==diagnostic)
allowed=false
f.toggle:DoClick()
f:Think()
assert(f.removed and not gm.PHContentEditor and not sent)
print("PASS content editor permissions, all seven forms, filters, refresh, removal, refunds, layout and retry")
