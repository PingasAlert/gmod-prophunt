local shop = GM.PHShop
local OPEN, BUY, EQUIP, REMOVE = 0, 1, 2, 3

local function current()
    local frame = GAMEMODE.PHMainMenu
    if IsValid(frame) and IsValid(frame.shop) then return frame.shop end
end

local function update(panel, message)
    local state, selected = panel.state, panel.selected
    local ready = state and not panel.pending
    panel.balance:SetText(state and state.balance .. " GPoints" or "")
    panel.cancel:SetVisible(selected ~= nil)
    panel.confirm:SetVisible(selected ~= nil)
    panel.reload:SetVisible(not selected)
    panel.reload:SetEnabled(not panel.pending)
    if selected then
        message = "Spend " .. selected.price .. " GPoints on " .. selected.name .. " and equip it?"
    end
    panel.status:SetText(message and message ~= "" and message or
        "Your badge appears next to your name on the scoreboard.")
    for i, badge in ipairs(shop.badges) do
        local row = panel.rows[i]
        local equipped = state and state.equipped == badge.id
        local owned = state and state.owned[badge.id]
        row.price:SetText(owned and (equipped and "Equipped" or "Owned") or badge.price .. " GPoints")
        row.action:SetText(equipped and "Remove" or owned and "Equip" or "Buy & equip")
        row.action:SetEnabled(ready and not selected and (owned or state.balance >= badge.price) or false)
    end
end

local function request(panel, action, id)
    if current() ~= panel or panel.pending then return end
    if action ~= OPEN and not panel.state then return end
    local ticket = {}
    panel.pending, panel.selected = ticket, nil
    update(panel, action == OPEN and "Loading your badges..." or "Updating your badges...")
    net.Start("PH_ShopRequest")
    net.WriteUInt(action, 2)
    net.WriteUInt(id, 8)
    net.WriteUInt(action == OPEN and 0 or panel.state.revision, 32)
    net.SendToServer()
    timer.Simple(5, function()
        if current() ~= panel or panel.pending ~= ticket then return end
        panel.pending, panel.state = nil, nil
        update(panel, "No reply. Reload to check your balance and badges.")
    end)
end

-- Replies and round rewards both carry the server's complete account state.
-- A change invalidates any unanswered purchase prompt.
net.Receive("PH_ShopState", function()
    local panel = current()
    if not panel or not panel.requested then return end
    local available, message = net.ReadBool(), net.ReadString()
    local state
    if available then
        local revision = net.ReadUInt(32)
        -- The saved revision wraps from 2^32-1 back to zero.
        if panel.revision and (revision - panel.revision) % 2^32 >= 2^31 then return end
        panel.revision = revision
        state = {revision=revision, balance=net.ReadUInt(32), equipped=net.ReadUInt(8), owned={}}
        for _, badge in ipairs(shop.badges) do state.owned[badge.id] = net.ReadBool() end
    elseif not panel.pending then
        return
    elseif message == "" then
        message = "Points Shop unavailable. Reload to try again."
    end
    panel.pending, panel.selected, panel.state = nil, nil, state
    update(panel, message)
end)

local function label(parent, text, bold)
    local item = vgui.Create("DLabel", parent)
    item:SetText(text)
    item:SetDark(true)
    if bold then item:SetFont("DermaDefaultBold") end
    return item
end

local function button(parent, text, action)
    local item = vgui.Create("DButton", parent)
    item:SetText(text)
    item.DoClick = action
    return item
end

local function place(item, x, y, w, h)
    item:SetPos(x, y)
    item:SetSize(w, h)
end

local function badgeRow(panel, badge)
    local row = vgui.Create("DPanel", panel.list)
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 1)
    row:SetTall(29)
    row.icon = vgui.Create("DImage", row)
    row.icon:SetImage(badge.icon)
    row.name = label(row, badge.name, true)
    row.price = label(row, "")
    row.price:SetContentAlignment(6)
    row.action = button(row, "", function()
        local state = panel.state
        if not state or panel.pending or panel.selected or current() ~= panel then return end
        if state.owned[badge.id] then
            request(panel, state.equipped == badge.id and REMOVE or EQUIP, badge.id)
        elseif state.balance >= badge.price then
            panel.selected = badge
            update(panel)
        end
    end)
    function row:PerformLayout(w, h)
        place(self.icon, 8, 6, 16, 16)
        place(self.name, 32, 0, w-268, h)
        place(self.price, w-232, 0, 100, h)
        place(self.action, w-118, 3, 114, h-6)
    end
    return row
end

function GM:AddShopTab(frame)
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.shop = panel
    panel.title = label(panel, "Scoreboard badges", true)
    panel.balance = label(panel, "", true)
    panel.balance:SetContentAlignment(6)
    panel.hint = label(panel, "Earn " .. shop.complete .. " GPoints per completed round, plus " .. shop.win .. " for a win.")
    panel.list = vgui.Create("DScrollPanel", panel)
    panel.rows = {}
    for i, badge in ipairs(shop.badges) do panel.rows[i] = badgeRow(panel, badge) end
    panel.status = label(panel, "")
    panel.status:SetWrap(true)
    panel.reload = button(panel, "Reload", function() request(panel, OPEN, 0) end)
    panel.reload:SetIcon("icon16/arrow_rotate_clockwise.png")
    panel.confirm = button(panel, "Confirm", function()
        if panel.selected then request(panel, BUY, panel.selected.id) end
    end)
    panel.cancel = button(panel, "Cancel", function()
        panel.selected = nil
        update(panel)
    end)
    function panel:PerformLayout(w, h)
        place(self.title, 12, 4, w-224, 22)
        place(self.balance, w-208, 4, 196, 22)
        place(self.hint, 12, 26, w-24, 22)
        place(self.list, 8, 52, w-16, h-96)
        place(self.status, 12, h-40, w-216, 36)
        place(self.confirm, w-194, h-36, 92, 28)
        place(self.cancel, w-96, h-36, 88, 28)
        place(self.reload, w-100, h-36, 92, 28)
    end
    update(panel)
    panel.tab = tabs:AddSheet("Points Shop", panel, "icon16/coins.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if old == panel.tab and panel.selected then panel.cancel:DoClick() end
        if new ~= panel.tab or panel.requested then return end
        panel.requested = true
        request(panel, OPEN, 0)
    end
end

function GM:OpenPointsShop()
    if GetGlobalBool("InGamemodeVote", false) then return end
    self:ShowHelp()
    local panel = current()
    if panel then self.PHMainMenu.tabs:SetActiveTab(panel.tab) end
end

local function open() GAMEMODE:OpenPointsShop() end
concommand.Add("ph_shop", open)
net.Receive("PH_OpenShop", open)
