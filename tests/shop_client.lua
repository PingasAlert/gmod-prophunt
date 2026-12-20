-- Lua 5.4. Exercise F1 against the real catalog and the private shop wire format.
local gm, ui, handlers, commands, timers = {}, {}, {}, {}, {}
local voting, pending, replies, sent = false, nil, nil, {}
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local function create(class, parent)
    local p = setmetatable({class=class, children={}}, {__index=ui})
    if parent then table.insert(parent.children, p) end
    return p
end
local function noop() end
for f in ("SetDark SetFont SetContentAlignment SetIcon SetWrap Dock DockMargin"):gmatch("%S+") do
    ui[f] = noop
end
function ui:SetText(value) self.text = value end
function ui:SetImage(value) self.image = value end
function ui:SetEnabled(enabled) self.enabled = enabled end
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
local env = setmetatable({
    GM=gm, GAMEMODE=gm, net=net, vgui={Create=create}, TOP=1,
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
        replies[3], replies[4], replies[5] = {32, revision}, {32, balance}, {8, equipped}
        for _, badge in ipairs(gm.PHShop.badges) do
            table.insert(replies, {"bool", owned[badge.id] or false})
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
        local total = 0
        for i, row in ipairs(p.rows) do
            row:SetSize(p.list.w-16, row.h)
            row:PerformLayout(row.w, row.h)
            bounds(row)
            assert(row.icon.image==gm.PHShop.badges[i].icon and row.name.text==gm.PHShop.badges[i].name)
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
reply("", 0, 10, 0, {})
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
reply("Round reward", 1, 25, 0, {})
p.confirm:DoClick()
assert(#sent==1 and p.balance.text=="25 GPoints" and not p.selected)
box.action:DoClick()
p.confirm:DoClick()
p.confirm:DoClick()
assert(#sent==2 and sent[2]=="1,1,1" and p.pending and not box.action.enabled)
timers[1]()
reply("", 0, 10, 0, {})
assert(p.pending and p.state.revision==1, "stale response accepted")
reply("Bought.", 2, 15, 1, {true})
assert(box.price.text=="Equipped" and box.action.text=="Remove" and p.status.text=="Bought.")
box.action:DoClick()
assert(sent[3]=="3,1,2")
reply("", 3, 15, 0, {true})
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
reply("", 4, 15, 1, {true})
handlers.PH_OpenShop()
local reopened = gm.PHMainMenu.shop
timers[6]()
assert(reopened.pending and reopened~=p and not reopened.state)
reply("", 4294967295, 150, 0, {})
reply("", 0, 0, 6, {[6]=true})
assert(reopened.state.equipped==6 and reopened.rows[6].action.enabled)
print("PASS Points Shop F1, chat, layouts, confirmation, ownership, live rewards, revisions and retry")
