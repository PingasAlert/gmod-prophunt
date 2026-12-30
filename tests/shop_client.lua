-- Lua 5.4. Exercise F1 against the real catalog and the private shop wire format.
local gm, ui, handlers, commands, timers = {}, {}, {}, {}, {}
local voting, pending, replies, sent = false, nil, nil, {}
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local savedCategory, writes = nil, 0
local rates = {}
local listens = 0
function gm:PreviewShopSound() listens=listens+1 end
local features, hooks = {shop=true, cosmetics=true, tags=true, sprays=true}, {}
function gm:FeatureEnabled(name) return features[name] end
gm.PHSprays={Personal=1, Available=function(id) return id==1 end}
local function toggle(name, enabled)
    features[name] = enabled
    hooks.PHFeatureChanged(name, enabled)
end
function gm:WhenMenuPreferencesReady(callback) return callback() end
function gm:GetMenuPreference(key, fallback)
    assert(key=="shopCategory" and fallback=="badge")
    return savedCategory or fallback
end
function gm:SetMenuPreference(key, value)
    assert(key=="shopCategory")
    savedCategory, writes = value, writes+1
end
local function create(class, parent)
    local p = setmetatable({class=class, children={}, parent=parent}, {__index=ui})
    if class=="DListView" then p.VBar, p.Lines = create("DVScrollBar"), {} end
    if parent then table.insert(parent.children, p) end
    return p
end
local function noop() end
for f in ("SetDark SetFont SetWrap Dock DockMargin SetMouseInputEnabled SetKeyboardInputEnabled"):gmatch("%S+") do
    ui[f] = noop
end
function ui:SetIcon(icon) self.icon = icon end
function ui:SetBackgroundColor(color) self.background = color end
function ui:SetContentAlignment(align) self.align = align end
function ui:SetTextColor(color) self.textColor = color end
function ui:SetTextInset(x, y) self.inset = x end
function ui:GetText() return self.text or "" end
function ui:GetVBar() return self end
function ui:SetScroll(value) self.scroll = value end
function ui:Clear()
    for _, child in ipairs(self.children) do child.removed = true end
    self.children, self.Lines = {}, {}
end
function ui:SetImageColor(color) self.color = color end
function ui:SetText(value) self.text = value end
function ui:SetImage(value) self.image = value end
function ui:GetImageColor() return self.color end
function ui:GetMaterial() return self.image end
function ui:SetEnabled(enabled) self.enabled = enabled end
function ui:IsEnabled() return self.enabled~=false end
function ui:SetTooltip(text) self.tooltip = text end
function ui:SetVisible(visible) self.hidden = not visible end
function ui:IsVisible() return not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetSize(w, h) self.w, self.h = w, h end
function ui:GetWide() return self.w end
function ui:GetTall() return self.h end
function ui:SetTall(h) self.h = h end
function ui:SetPos(x, y) self.x, self.y = x, y end
function ui:SetFadeTime(seconds) self.fadeTime=seconds end
function ui:GetPanel() return self.panel end
function ui:GetActiveTab() return self.active end
function ui:AddSheet(name, panel, icon)
    assert(self.class=="DPropertySheet" and panel.class=="DPanel")
    local tab = create("DTab", self)
    tab.text, tab.panel, tab.icon = name, panel, icon
    function tab:DoClick() self.parent:SetActiveTab(self) end
    self.active = self.active or tab
    panel:SetVisible(self.active == tab)
    return {Tab=tab, Panel=panel, Name=name}
end
function ui:SetActiveTab(tab)
    if self.active == tab then return end
    if self.OnActiveTabChanged then self:OnActiveTabChanged(self.active, tab) end
    if self.active.panel then self.active.panel:SetVisible(false) end
    self.active = tab
    if tab.panel then tab.panel:SetVisible(true) end
end
function ui:SetMultiSelect(multi) self.multi=multi end
function ui:SetDataHeight(h) self.dataHeight=h end
function ui:AddColumn(name)
    local column=create("DListView_Column")
    column.text=name
    return column
end
function ui:SetFixedWidth(w) self.w=w end
function ui:SetDescending(value) self.descending=value end
function ui:AddLine(...)
    local line=create("DListView_Line", self)
    line.id, line.columns, line.sort = #self.Lines+1, {...}, {}
    self.Lines[line.id]=line
    return line
end
function ui:GetLine(id) return self.Lines[id] end
function ui:GetID() return self.id end
function ui:SetColumnText(i, text) self.columns[i]=text end
function ui:GetColumnText(i) return self.columns[i] end
function ui:SetSortValue(i, key) self.sort[i]=key end
function ui:SetSelected(selected) self.selected=selected end
function ui:ClearSelection()
    for _, line in ipairs(self.Lines) do line:SetSelected(false) end
end
function ui:SelectItem(line)
    line:SetSelected(true)
    self:OnRowSelected(line.id, line)
end
function gm:CreateShopWearablePreview(parent, isActive, onHint)
    local preview=create("DModelPanel",parent)
    preview.active=isActive
    function preview:SetItem(item)
        self.item=item and not item.missing and item or nil
        onHint(item and item.missing and "Preview unavailable" or "")
    end
    return preview
end
local net = {}
function net.Receive(name, fn) handlers[name] = fn end
function net.Start(name)
    assert(name=="PH_ShopRequest" and not pending)
    pending = {}
end
function net.WriteUInt(n, bits)
    assert(({2, 8, 32})[#pending+1] == bits and n >= 0 and n < 2^bits)
    table.insert(pending, n)
end
function net.SendToServer()
    assert(#pending == 3)
    table.insert(sent, table.concat(pending, ","))
    pending = nil
end
local function read(kind)
    local field = table.remove(replies, 1)
    assert(field[1] == kind, "unexpected shop field")
    return field[2]
end
net.ReadUInt = read
function net.ReadBool() return read("bool") end
function net.ReadString() return read("string") end
local surface = {}
function surface.SetMaterial(value) surface.material = value end
function surface.SetDrawColor(value) surface.color = value end
function surface.DrawTexturedRectRotated(x, y, w, h, angle)
    assert(x==56 and y==9 and w==18 and h==112 and angle==90, "trail sample must fill the horizontal swatch")
    surface.drawn = true
end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, net=net, vgui={Create=create}, TOP=1,
    hook={Add=function(name, _, fn) hooks[name]=fn end},
    surface=surface,
    Color=function(...) return {...} end,
    IsValid=function(p) return p and not p.removed end,
    concommand={Add=function(name, fn) commands[name] = fn end},
    GetGlobalBool=function(name) assert(name=="InGamemodeVote") return voting end,
    GetGlobalInt=function(name, fallback) return rates[name] or fallback end,
    RealTime=function() return 1 end,
    timer={Simple=function(t, fn) assert(t==5) table.insert(timers, fn) end}
}, {__index=_G})
local phrases = {}
dofile("tests/support/localization.lua")(env, phrases)
assert(loadfile(root.."cl_derma.lua", "t", env))()
assert(loadfile(root.."sh_shop.lua", "t", env))()
assert(loadfile(root.."cl_shop.lua", "t", env))()

local function reply(message, revision, balance, equipped, owned)
    replies = {{"bool", revision~=nil}, {"string", message}}
    if revision then
        replies[3], replies[4] = {32, revision}, {32, balance}
        for _, category in ipairs(gm.PHShop.categories) do
            table.insert(replies, {8, equipped[category.slot] or 0})
        end
        for _, item in ipairs(gm.PHShop.ordered) do
            table.insert(replies, {"bool", owned[item.id] or false})
        end
    end
    handlers.PH_ShopState()
end
function gm:ShowHelp()
    if self.PHMainMenu then return end
    local frame = create("DFrame")
    self.PHMainMenu = frame
    frame.tabs = create("DPropertySheet", frame)
    frame.tabs.active = create("DTab")
    function frame.tabs:OnActiveTabChanged(old, new) self.last = new end
    self:AddShopTab(frame)
end
local function bounds(parent)
    for i, a in ipairs(parent.children) do
        if not a.hidden then
            assert(a.x>=0 and a.y>=0 and a.w>0 and a.h>0 and a.x+a.w<=parent.w and a.y+a.h<=parent.h)
            for j=1,i-1 do
                local b = parent.children[j]
                assert(b.hidden or a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y, "overlap")
            end
        end
    end
end
local function checkRow(row, item, width)
    row:SetSize(width, row.h)
    row:PerformLayout(row.w, row.h)
    bounds(row)
    assert(row.name.text==item.name and #item.name*7<=row.name.w and row.icon.image==item.icon)
    if item.slot=="tag" then
        bounds(row.swatch)
        assert(table.concat(row.swatch.background, ",")=="48,52,58")
        local sample = row.swatch.children[1]
        assert(sample.class=="DLabel" and sample.text=="["..item.name.."]" and sample.align==5)
        assert(#sample.text*7<=sample.w and table.concat(sample.textColor,",")==table.concat(item.rgb,","))
    elseif item.slot=="death" then
        assert(row.tooltip and row.tooltip==row.action.tooltip)
        if item.id>=200 then assert(row.tooltip==item.hint and #item.hint>0) end
        if (item.base or item.id)==23 then
            assert(row.preview and row.preview.text=="Preview" and row.preview~=row.action)
        else
            assert(not row.preview)
        end
        if item.id==22 then assert(row.tooltip:find("blocks")) end
        if item.id==23 then assert(row.tooltip:find("hear")) end
    elseif item.personal then
        assert(row.ready and row.swatch.PaintOver, "missing personal spray preview")
    elseif item.material then
        bounds(row.swatch)
        local sample = row.swatch.children[1]
        surface.drawn = false
        sample:Paint(sample.w, sample.h)
        local material = item.material
        if item.id==25 then material="cable/xbeam" end
        if item.id>=30 and item.id<=32 then material=material.."_dx80" end
        assert(surface.drawn and surface.material==material and table.concat(surface.color)==table.concat(item.rgb))
    end
end
local function checkLayout(p)
    assert(p.sheet.class=="DPropertySheet" and p.sheet.fadeTime==0)
    assert(p.categories[4].text=="Cosmetics" and not p.reload)
    local pages, tabsWidth = {}, 11
    for i, tab in ipairs(p.categories) do
        assert(tab.class=="DTab" and tab.text==gm.PHShop.categories[i].name and tab.icon~="icon16/tick.png")
        assert(not pages[tab.panel], "every tab must have its own page")
        pages[tab.panel]=true
        local active=p.category==gm.PHShop.categories[i]
        assert((tab==p.sheet:GetActiveTab())==active and tab.panel:IsVisible()==active)
        if active then assert(tab.panel==p.page and p.list.parent==p.page) end
        tabsWidth=tabsWidth+#tab.text*6+(tab.icon and 31 or 15)
    end
    for _, size in ipairs(dofile("tests/support/display_sizes.lua")) do
        local width = math.min(960, size[1]-16)-32
        local height = math.min(640, size[2]-20)-174
        p:SetSize(width, height)
        p:PerformLayout(width, height)
        bounds(p)
        assert(tabsWidth<=p.sheet.w, "shop tabs clipped")
        p.page:SetSize(p.sheet.w-16, p.sheet.h-36)
        p.page:PerformLayout(p.page.w,p.page.h)
        bounds(p.page)
        assert(#p.hint.text*7<=p.hint.w, "hint clipped")
        local total = 0
        for i, row in ipairs(p.rows) do
            local item = p.category.items[i]
            assert(item==row.item)
            if i>1 then
                local previous = p.rows[i-1].item
                assert(previous.price < item.price or previous.price == item.price and previous.id < item.id)
            end
            if item.model then
                assert(p.list.class=="DListView" and not p.list.multi and p.list:GetLine(i)==row)
                assert(row:GetColumnText(1)==item.name and (row.selected==true)==(p.wear==row))
                assert(row:GetColumnText(2)==item.price and row.sort[2]==item.price)
                assert(p.page.preview.active() and p.page.preview.item==p.wear.item)
                assert(p.page.caption:IsVisible() and p.page.action:IsVisible())
                total = total + p.list.dataHeight
            else
                assert(p.list.class=="DScrollPanel")
                checkRow(row, item, p.list.w-16)
                total = total + row.h + 1
            end
        end
        assert(total>p.list.h and (p.list.VBar or p.list:GetVBar()), "expanded catalog must scroll")
    end
end
local function rowByID(panel, id)
    for i, row in ipairs(panel.rows) do
        if row.item.id==id then return row,i end
    end
    error("missing shop item "..id)
end

voting = true
commands.ph_shop()
assert(not gm.PHMainMenu)
voting = false
gm:ShowHelp()
local p, tabs = gm.PHMainMenu.shop, gm.PHMainMenu.tabs
local other = tabs.active
assert(not p.requested and #sent==0 and #p.rows==28)
commands.ph_shop()
handlers.PH_OpenShop()
assert(tabs.active==p.tab and tabs.last==p.tab and p.pending and sent[1]=="0,0,0" and #sent==1)
assert(p.retry.hidden)
local box, star = rowByID(p,1), rowByID(p,6)
reply("", 0, 10, {}, {})
assert(#replies==0 and p.balance.text=="10 GPoints" and box.action.enabled and not star.action.enabled and p.retry.hidden)
assert(p.status.text:find("Prop kill +1    Death -1    Win +5    Loss -5",1,true))
rates = {ph_gpoints_kill=3, ph_gpoints_death=0, ph_gpoints_win=25, ph_gpoints_loss=7}
p:Think()
assert(p.status.text:find("Prop kill +3    Death 0    Win +25    Loss -7",1,true))
rates = {}
checkLayout(p)
star.action:DoClick()
assert(not p.selected)
box.action:DoClick()
box.action:DoClick()
p.nextRateCheck = 0
p:Think()
assert(#sent==1 and p.selected.id==1 and not p.confirm.hidden and p.status.text:find("10 GPoints"))
checkLayout(p)
p.cancel:DoClick()
p.confirm:DoClick()
assert(#sent==1 and not p.selected and p.confirm.hidden)
box.action:DoClick()
tabs:SetActiveTab(other)
tabs:SetActiveTab(p.tab)
assert(not p.selected and #sent==1)
box.action:DoClick()
phrases["prophunt.shop.win"] = "Victoire  {1}  ({2} au total)"
reply("Round win  +15 GPoints", 1, 25, {}, {})
assert(p.status.text=="Victoire  +15 GPoints  (25 au total)")
reply("Custom reward  +15 GPoints", 1, 25, {}, {})
assert(p.status.text=="Custom reward  +15 GPoints")
p.confirm:DoClick()
assert(#sent==1 and p.balance.text=="25 GPoints" and not p.selected)
box.action:DoClick()
p.confirm:DoClick()
p.confirm:DoClick()
assert(#sent==2 and sent[2]=="1,1,1" and p.pending and not box.action.enabled)
timers[1]()
reply("", 0, 10, {}, {})
assert(p.pending and p.state.revision==1, "stale response accepted")
reply("Bought.", 2, 15, {badge=1}, {true})
assert(box.price.text=="Equipped" and box.action.text=="Remove" and p.status.text=="Bought.")
box.action:DoClick()
assert(sent[3]=="3,1,2")
reply("", 3, 15, {}, {true})
assert(box.price.text=="Owned" and box.action.text=="Equip")
box.action:DoClick()
assert(sent[4]=="2,1,3")
timers[4]()
assert(not p.pending and not p.state and p.retry:IsVisible() and p.retry:IsEnabled() and not box.action.enabled)
assert(#sent==4, "timeout repeated a write")
checkLayout(p)
p.retry:DoClick()
p.retry:DoClick()
assert(sent[5]=="0,0,0" and #sent==5 and p.retry.hidden)
reply("Steam account required.")
assert(not p.pending and p.retry:IsVisible() and p.status.text=="Steam account required.")
tabs:SetActiveTab(other)
tabs:SetActiveTab(p.tab)
assert(#sent==6 and sent[6]=="0,0,0" and p.retry.hidden, "revisiting an unavailable shop must request fresh state")
gm.PHMainMenu = nil
reply("", 4, 15, {badge=1}, {true})
handlers.PH_OpenShop()
local reopened = gm.PHMainMenu.shop
timers[6]()
assert(reopened.pending and reopened~=p and not reopened.state)
reply("", 4294967295, 150, {}, {})
reply("", 0, 0, {badge=6}, {[6]=true})
assert(reopened.state.equipped.badge==6 and rowByID(reopened,6).action.enabled)

-- Changing pages clears any outstanding purchase prompt. Category navigation
-- is local, and the action sent to the server uses the global item ID.
p = reopened
local owned, equipped = {[6]=true}, {badge=6}
local balance, revision = 500, 1
reply("", revision, balance, equipped, owned)
local stale = p.rows[1].action
stale:DoClick()
assert(p.selected.id==1)
local count = #sent
assert(#p.categories==5 and #gm.PHShop.ordered==154)
assert(writes==0,"opening and buying items must not store a category")
local function selectWear(panel, index)
    panel.list:ClearSelection()
    panel.list:SelectItem(panel.rows[index])
    assert(panel.wear==panel.rows[index], "preview selection did not follow the list")
end
local function action(panel, row) return row.item.model and panel.page.action or row.action end
local function status(row) return row.item.model and row:GetColumnText(3) or row.price.text end
for index, slot in ipairs({"badge","trail","death","hat","tag"}) do
    if index>1 then
        p.list:SetScroll(60)
        p.categories[index]:DoClick()
        assert(savedCategory==slot)
        local item = p.category.items[1]
        assert(p.category.slot==slot and (p.list.VBar or p.list).scroll==0 and not p.selected and p.confirm.hidden)
        stale:DoClick()
        p.confirm:DoClick()
        assert(not p.selected and #sent==count)
        checkLayout(p)
        if slot=="death" then
            local preview,outer=rowByID(p,23).preview,gm.PHMainMenu.tabs
            preview:DoClick()
            assert(listens==1 and not p.selected and #sent==count and p.state.balance==balance)
            outer:SetActiveTab(create("DTab"))
            preview:DoClick()
            outer:SetActiveTab(p.tab)
            assert(listens==1 and #sent==count)
        elseif slot=="hat" then
            local preview=p.page.preview
            assert(p.page.priceColumn.descending and p.rows[1].item.id==39)
            assert(preview.active() and p.wear==p.rows[1] and status(p.wear)=="Not owned")
            p.page.action:DoClick()
            assert(p.selected==item)
            selectWear(p,2)
            assert(not p.selected and p.confirm.hidden and preview.item==p.rows[2].item)
            p.confirm:DoClick()
            assert(#sent==count, "previewing a different item confirmed a purchase")
            local outer=gm.PHMainMenu.tabs
            local previous=outer.active
            outer:SetActiveTab(create("DTab"))
            assert(not preview.active(), "wearable preview visible on another F1 tab")
            outer:SetActiveTab(previous)
            assert(preview.active() and #sent==count)
            selectWear(p,1)
        end
        action(p,p.rows[1]):DoClick()
        assert(p.selected==item and p.status.text:find(item.name))
        checkLayout(p)
        p.confirm:DoClick()
        count = count + 1
        assert(#sent==count and sent[count]=="1,"..item.id..","..revision)
        local preview=p.page.preview
        p.categories[1]:DoClick()
        if preview then assert(not preview.active() and not preview.item, "wearable preview visible over badges") end
        assert(p.pending and not rowByID(p,6).action.enabled and p.status.text:find("Updating"))
        owned[item.id], equipped[slot] = true, item.id
        balance, revision = balance-item.price, revision+1
        reply("Purchased", revision, balance, equipped, owned)
        assert(#replies==0 and rowByID(p,6).price.text=="Equipped")
    end
end
for index, category in ipairs(gm.PHShop.categories) do
    p.categories[index]:DoClick()
    assert(p.state.equipped[category.slot]==equipped[category.slot])
    local row = rowByID(p,equipped[category.slot])
    assert(action(p,row).text=="Remove" and status(row)=="Equipped")
end
for _, index in ipairs({4,5}) do
    p.categories[index]:DoClick()
    local row, slot = p.rows[1], p.category.slot
    action(p,row):DoClick()
    assert(sent[#sent]=="3,"..row.item.id..","..revision)
    equipped[slot], revision = 0, revision+1
    reply("", revision, balance, equipped, owned)
    assert(action(p,row).text=="Equip" and status(row)=="Owned")
    for name, id in pairs(equipped) do assert(p.state.equipped[name]==id) end
    action(p,row):DoClick()
    assert(sent[#sent]=="2,"..row.item.id..","..revision)
    equipped[slot], revision = row.item.id, revision+1
    reply("", revision, balance, equipped, owned)
    assert(#replies==0 and action(p,row).text=="Remove" and p.state.balance==balance)
end
-- F1 builds all tabs in advance. Restoring a category must not request an
-- account, re-open a purchase prompt or overwrite an unavailable choice.
local previousWrites,previousSent = writes,#sent
assert(savedCategory=="tag")
gm.PHMainMenu=nil
gm:ShowHelp()
local restored=gm.PHMainMenu.shop
assert(restored.category.slot=="tag" and restored.rows[1].item.id==17)
assert(not restored.requested and not restored.selected and not restored.state)
p.categories[1]:DoClick()
restored.categories[5]:DoClick()
assert(savedCategory=="tag" and writes==previousWrites)
savedCategory="missing"
gm.PHMainMenu=nil
gm:ShowHelp()
assert(gm.PHMainMenu.shop.category.slot=="badge" and savedCategory=="missing")
assert(writes==previousWrites and #sent==previousSent)

-- An unavailable category falls back to badges without changing the saved
-- preference. An admin can switch it off while a purchase prompt is open.
savedCategory="tag"
gm.PHMainMenu=nil
toggle("tags",false)
gm:OpenPointsShop()
p=gm.PHMainMenu.shop
reply("",1,200,{}, {})
assert(not p.categories[5].enabled and p.categories[5].tooltip and p.categories[2].enabled and p.category.slot=="badge")
p.categories[5]:DoClick()
assert(p.category.slot=="badge" and savedCategory=="tag" and writes==previousWrites)
toggle("tags",true)
assert(p.categories[5].enabled and not p.categories[5].tooltip)
p.categories[5]:DoClick()
local old=p.rows[1].action
old:DoClick()
assert(p.selected.id==17)
count=#sent
toggle("tags",false)
old:DoClick()
p.confirm:DoClick()
assert(not p.selected and p.confirm.hidden and #sent==count and p.category.slot=="badge")
toggle("tags",true)
p.categories[4]:DoClick()
p.page.action:DoClick()
local hiddenPreview=p.page.preview
toggle("cosmetics",false)
for i=2,4 do
    assert(not p.categories[i].enabled)
    p.categories[i]:DoClick()
end
p.confirm:DoClick()
assert(p.category.slot=="badge" and savedCategory=="hat" and p.categories[5].enabled)
assert(not p.selected and #sent==count and not hiddenPreview.active())
toggle("cosmetics",true)
p.categories[4]:DoClick()
p.page.action:DoClick()
assert(p.selected.id==39)
toggle("shop",false)
p.confirm:DoClick()
p.retry:DoClick()
gm.PHMainMenu=nil
commands.ph_shop()
handlers.PH_OpenShop()
assert(not gm.PHMainMenu and #sent==count)
gm:ShowHelp()
assert(not gm.PHMainMenu.shop)
gm.PHMainMenu=nil
toggle("shop",true)
gm:OpenPointsShop()
assert(gm.PHMainMenu.shop.category.slot=="hat" and #sent==count+1)

-- A catalog arriving after F1 was constructed must populate its current
-- category before the account snapshot arrives, even for a missing asset.
env.CLIENT=true
env.file={Exists=function(path) return path~="models/does_not_exist.mdl" end}
env.util={JSONToTable=function() return {
    {id=165,base=14,price=30,name="Sun Hat",model="models/does_not_exist.mdl"},
    {id=148,base=23,price=95,name="Exit Sound"},
    {id=190,base=17,price=35,name="Tracker",rgb={120,225,255}},
    {id=101,base=1,price=20,name="Bug",icon="icon16/bug.png"}
} end}
p=gm.PHMainMenu.shop
local beforeCatalog=p.rows[3]
replies={{"string","[catalog]"}}
handlers.PH_ShopCatalog()
local customHat, customIndex = rowByID(p,165)
assert(customHat.item.missing and customHat.tooltip)
p.list:OnRowSelected(3, beforeCatalog)
reply("",13,80,{hat=15}, {[15]=true})
assert(p.wear==rowByID(p,15) and p.page.preview.item.id==15 and p.page.action.text=="Remove")
count=#sent
selectWear(p,customIndex)
assert(not p.page.preview.item and p.page.caption.text=="Preview unavailable")
p.page.action:DoClick()
assert(status(p.wear)=="Unavailable" and not p.page.action.enabled and #sent==count and not p.selected)
reply("",14,80,{hat=165},{[165]=true})
assert(p.page.action.enabled and p.page.action.text=="Remove")
p.page.action:DoClick()
assert(sent[#sent]=="3,165,14")
reply("",15,80,{},{[165]=true})
p.categories[5]:DoClick()
assert(#p.rows==28)
for i=2,#p.rows do assert(p.rows[i-1].item.price<=p.rows[i].item.price) end
local tag=rowByID(p,24)
assert(tag.swatch.children[1].text=="[MR HIGGLESWORTH]")
tag.action:DoClick()
assert(p.selected.id==24 and p.status.text:find("MR HIGGLESWORTH"))
p.cancel:DoClick()
local tracker=rowByID(p,190)
assert(tracker.item.id==190 and tracker.swatch.children[1].text=="[Tracker]")
tracker.action:DoClick()
assert(p.selected.id==190 and p.status.text:find("35 GPoints"))
p.confirm:DoClick()
assert(sent[#sent]=="1,190,15")
reply("",16,45,{tag=190},{[165]=true,[190]=true})
assert(tracker.price.text=="Equipped")
p.categories[1]:DoClick()
local bug=rowByID(p,101)
assert(bug.icon.image=="icon16/bug.png")
assert(gm.PHShop.badges[101]==bug.item and not gm.PHShop.badges[7])
p.categories[3]:DoClick()
local sound=rowByID(p,148)
count=#sent
assert(sound.item.id==148 and not sound.action.enabled)
checkRow(sound,sound.item,548)
sound.preview:DoClick()
assert(listens==2 and #sent==count and not p.selected, "preview must be free even below the item price")
toggle("cosmetics",false)
sound.preview:DoClick()
assert(listens==2 and #sent==count)
assert(#replies==0)

-- Empty categories must leave no stale buy button or wearable preview.
toggle("cosmetics",true)
p.categories[4]:DoClick()
p.page.action:DoClick()
assert(p.selected)
for _,item in ipairs(p.category.items) do gm.PHShop.disabled[item.id]=true end
hooks.PHContentChanged()
assert(not p.selected and not p.wear and not p.page.preview.item and not p.page.action:IsVisible())
assert(#p.rows==0 and p.hint.text:find("No items"))
p.confirm:DoClick()
assert(#sent==count)
gm.PHShop.disabled[233]=nil
hooks.PHContentChanged()
assert(#p.rows==1 and p.wear.item.id==233 and p.page.action:IsVisible())
toggle("hats",false)
assert(p.category.slot=="badge" and not p.categories[4].enabled)
toggle("badges",false)
assert(p.category.slot=="trail")
toggle("trails",false)
assert(p.category.slot=="death")
toggle("deathEffects",false)
assert(p.category.slot=="tag")
toggle("tags",false)
assert(#p.rows==0 and p.hint.text:find("No items"))
toggle("badges",true)
assert(p.category.slot=="badge" and #p.rows==29 and #sent==count)
print("PASS Points Shop F1, saved category, previews, private slots, purchase confirmation, rewards and retries")
