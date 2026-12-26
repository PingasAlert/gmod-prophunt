-- Lua 5.4. Exercise F1 against the real catalog and the private shop wire format.
local gm, ui, handlers, commands, timers = {}, {}, {}, {}, {}
local voting, pending, replies, sent = false, nil, nil, {}
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local savedCategory, writes = nil, 0
local features, hooks = {shop=true, cosmetics=true, tags=true}, {}
function gm:FeatureEnabled(name) return features[name] end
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
    local p = setmetatable({class=class, children={}}, {__index=ui})
    if parent then table.insert(parent.children, p) end
    return p
end
local function noop() end
for f in ("SetDark SetFont SetWrap Dock DockMargin " ..
    "SetMouseInputEnabled SetKeyboardInputEnabled SetFOV SetLookAt SetCamPos"):gmatch("%S+") do
    ui[f] = noop
end
local vec = {}
local function vector(x, y, z) return setmetatable({x=x, y=y, z=z}, vec) end
function vec.__add(a, b) return vector(a.x+b.x, a.y+b.y, a.z+b.z) end
function vec.__sub(a, b) return vector(a.x-b.x, a.y-b.y, a.z-b.z) end
function vec.__mul(a, n) return vector(a.x*n, a.y*n, a.z*n) end
vec.__index = {Length=function(a) return math.sqrt(a.x^2+a.y^2+a.z^2) end}
function ui:SetModel(model) self.model = model end
function ui:GetEntity() return self end
function ui:GetRenderBounds() return vector(-5,-4,-5), vector(5,4,8) end
function ui:SetIcon(icon) self.icon = icon end
function ui:SetBackgroundColor(color) self.background = color end
function ui:SetContentAlignment(align) self.align = align end
function ui:SetTextColor(color) self.textColor = color end
function ui:SetTextInset(x, y) self.inset = x end
function ui:GetText() return self.text or "" end
function ui:GetVBar() return self end
function ui:SetScroll(value) self.scroll = value end
function ui:Clear() self.children = {} end
function ui:SetImageColor(color) self.color = color end
function ui:SetText(value) self.text = value end
function ui:SetImage(value) self.image = value end
function ui:GetImageColor() return self.color end
function ui:GetMaterial() return self.image end
function ui:SetEnabled(enabled) self.enabled = enabled end
function ui:SetTooltip(text) self.tooltip = text end
function ui:SetVisible(visible) self.hidden = not visible end
function ui:SetSize(w, h) self.w, self.h = w, h end
function ui:SetTall(h) self.h = h end
function ui:SetPos(x, y) self.x, self.y = x, y end
function ui:AddSheet(name, panel)
    assert(name=="Points Shop" and panel.class=="DPanel")
    return {Tab=create("DTab")}
end
function ui:SetActiveTab(tab)
    if self.active == tab then return end
    self:OnActiveTabChanged(self.active, tab)
    self.active = tab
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
    Vector=vector, Color=function(...) return {...} end,
    IsValid=function(p) return p and not p.removed end,
    concommand={Add=function(name, fn) commands[name] = fn end},
    GetGlobalBool=function(name) assert(name=="InGamemodeVote") return voting end,
    timer={Simple=function(t, fn) assert(t==5) table.insert(timers, fn) end}
}, {__index=_G})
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
local function checkLayout(p)
    for _, size in ipairs(dofile("tests/support/display_sizes.lua")) do
        local width = math.min(720, size[1]-16)-32
        p:SetSize(width, 284)
        p:PerformLayout(width, 284)
        bounds(p)
        assert(#p.hint.text*7<=p.hint.w, "hint clipped")
        for i, control in ipairs(p.categories) do
            assert(control.text==gm.PHShop.categories[i].name)
            if p.category==gm.PHShop.categories[i] then
                assert(control.icon=="icon16/tick.png" and control.textColor[1]<60)
                assert(#control.text*6+22<=control.w)
            else
                assert(not control.icon and not control.textColor and control.inset==0)
            end
        end
        local total = 0
        for i, row in ipairs(p.rows) do
            row:SetSize(p.list.w-16, row.h)
            row:PerformLayout(row.w, row.h)
            bounds(row)
            local item = p.category.items[i]
            assert(item==row.item and row.name.text==item.name and #item.name*7<=row.name.w)
            if item.model then
                assert(row.icon.class=="DModelPanel" and row.icon.model==item.model)
            else
                assert(row.icon.image==item.icon)
            end
            if item.slot=="tag" then
                bounds(row.swatch)
                assert(table.concat(row.swatch.background, ",")=="48,52,58")
                local sample = row.swatch.children[1]
                assert(sample.class=="DLabel" and sample.text=="["..item.name.."]" and sample.align==5)
                assert(#sample.text*7<=sample.w and table.concat(sample.textColor,",")==table.concat(item.rgb,","))
            elseif item.material then
                bounds(row.swatch)
                local sample = row.swatch.children[1]
                surface.drawn = false
                sample:Paint(sample.w, sample.h)
                assert(surface.drawn and surface.material==item.material and table.concat(surface.color)==table.concat(item.rgb))
            end
            total = total + row.h + 1
        end
        assert(total<=p.list.h, "bottom row cut off")
    end
end

voting = true
commands.ph_shop()
assert(not gm.PHMainMenu)
voting = false
gm:ShowHelp()
local p, tabs = gm.PHMainMenu.shop, gm.PHMainMenu.tabs
local other = tabs.active
assert(not p.requested and #sent==0 and #p.rows==6)
commands.ph_shop()
handlers.PH_OpenShop()
assert(tabs.active==p.tab and tabs.last==p.tab and p.pending and sent[1]=="0,0,0" and #sent==1)
local box, star = p.rows[1], p.rows[6]
reply("", 0, 10, {}, {})
assert(#replies==0 and p.balance.text=="10 GPoints" and box.action.enabled and not star.action.enabled)
checkLayout(p)
star.action:DoClick()
assert(not p.selected)
box.action:DoClick()
box.action:DoClick()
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
reply("Round reward", 1, 25, {}, {})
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
assert(not p.pending and not p.state and p.reload.enabled and not box.action.enabled)
p.reload:DoClick()
assert(sent[5]=="0,0,0")
reply("Steam account required.")
assert(not p.pending and p.reload.enabled and p.status.text=="Steam account required.")
p.reload:DoClick()
gm.PHMainMenu = nil
reply("", 4, 15, {badge=1}, {true})
handlers.PH_OpenShop()
local reopened = gm.PHMainMenu.shop
timers[6]()
assert(reopened.pending and reopened~=p and not reopened.state)
reply("", 4294967295, 150, {}, {})
reply("", 0, 0, {badge=6}, {[6]=true})
assert(reopened.state.equipped.badge==6 and reopened.rows[6].action.enabled)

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
assert(#p.categories==5 and #gm.PHShop.items==21)
assert(writes==0,"opening and buying items must not store a category")
for index, slot in ipairs({"badge","trail","death","hat","tag"}) do
    if index>1 then
        p.list:SetScroll(60)
        p.categories[index]:DoClick()
        assert(savedCategory==slot)
        local item = p.category.items[1]
        assert(p.category.slot==slot and p.list.scroll==0 and not p.selected and p.confirm.hidden)
        stale:DoClick()
        p.confirm:DoClick()
        assert(not p.selected and #sent==count)
        checkLayout(p)
        p.rows[1].action:DoClick()
        assert(p.selected==item and p.status.text:find(item.name))
        checkLayout(p)
        p.confirm:DoClick()
        count = count + 1
        assert(#sent==count and sent[count]=="1,"..item.id..","..revision)
        p.categories[1]:DoClick()
        assert(p.pending and not p.rows[6].action.enabled and p.status.text:find("Updating"))
        owned[item.id], equipped[slot] = true, item.id
        balance, revision = balance-item.price, revision+1
        reply("Purchased", revision, balance, equipped, owned)
        assert(#replies==0 and p.rows[6].price.text=="Equipped")
    end
end
for index, category in ipairs(gm.PHShop.categories) do
    p.categories[index]:DoClick()
    assert(p.state.equipped[category.slot]==equipped[category.slot])
    local row = p.rows[index==1 and 6 or 1]
    assert(row.action.text=="Remove" and row.price.text=="Equipped")
end
for _, index in ipairs({4,5}) do
    p.categories[index]:DoClick()
    local row, slot = p.rows[1], p.category.slot
    row.action:DoClick()
    assert(sent[#sent]=="3,"..row.item.id..","..revision)
    equipped[slot], revision = 0, revision+1
    reply("", revision, balance, equipped, owned)
    assert(row.action.text=="Equip" and row.price.text=="Owned")
    for name, id in pairs(equipped) do assert(p.state.equipped[name]==id) end
    row.action:DoClick()
    assert(sent[#sent]=="2,"..row.item.id..","..revision)
    equipped[slot], revision = row.item.id, revision+1
    reply("", revision, balance, equipped, owned)
    assert(#replies==0 and row.action.text=="Remove" and p.state.balance==balance)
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
p.rows[1].action:DoClick()
toggle("cosmetics",false)
for i=2,4 do
    assert(not p.categories[i].enabled)
    p.categories[i]:DoClick()
end
p.confirm:DoClick()
assert(p.category.slot=="badge" and savedCategory=="hat" and p.categories[5].enabled)
assert(not p.selected and #sent==count)
toggle("cosmetics",true)
p.categories[4]:DoClick()
p.rows[1].action:DoClick()
assert(p.selected.id==14)
toggle("shop",false)
p.confirm:DoClick()
p.reload:DoClick()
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
    {id=190,base=17,price=35,name="Tracker",rgb={120,225,255}},
    {id=101,base=1,price=20,name="Bug",icon="icon16/bug.png"}
} end}
p=gm.PHMainMenu.shop
replies={{"string","[catalog]"}}
handlers.PH_ShopCatalog()
assert(p.rows[4].item.id==165 and p.rows[4].item.missing and p.rows[4].tooltip)
reply("",13,80,{}, {})
count=#sent
p.rows[4].action:DoClick()
assert(not p.rows[4].action.enabled and #sent==count and not p.selected)
reply("",14,80,{hat=165},{[165]=true})
assert(p.rows[4].action.enabled and p.rows[4].action.text=="Remove")
p.rows[4].action:DoClick()
assert(sent[#sent]=="3,165,14")
reply("",15,80,{},{[165]=true})
p.categories[5]:DoClick()
assert(p.rows[6].item.id==190 and p.rows[6].swatch.children[1].text=="[Tracker]")
p.rows[6].action:DoClick()
assert(p.selected.id==190 and p.status.text:find("35 GPoints"))
p.confirm:DoClick()
assert(sent[#sent]=="1,190,15")
reply("",16,45,{tag=190},{[165]=true,[190]=true})
assert(p.rows[6].price.text=="Equipped")
p.categories[1]:DoClick()
assert(p.rows[7].item.id==101 and p.rows[7].icon.image=="icon16/bug.png")
assert(gm.PHShop.badges[101]==p.rows[7].item and not gm.PHShop.badges[7])
assert(#replies==0)
print("PASS Points Shop F1, saved category, previews, private slots, purchase confirmation, rewards and retries")
