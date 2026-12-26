local shop = GM.PHShop
local OPEN, BUY, EQUIP, REMOVE = 0, 1, 2, 3
local hints = {
    badge = "Your badge appears next to your name on the scoreboard.",
    trail = "Hunter trails show after release. Prop trails are private.",
    death = "An effect plays at the spot where you are eliminated.",
    hat = "Accessories appear only on living Hunters after release.",
    tag = "Tags go before your name in chat. Staff tags are admin-only."
}
local earnings = "Earn " .. shop.complete .. " GPoints per completed round, plus " .. shop.win .. " for a win."

local function current()
    if not GAMEMODE:FeatureEnabled("shop") then return end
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
    panel.status:SetText(message and message ~= "" and message or earnings)
    for _, row in ipairs(panel.rows) do
        local item = row.item
        local equipped = state and state.equipped[item.slot] == item.id
        local owned = state and state.owned[item.id]
        row.price:SetText(owned and (equipped and "Equipped" or "Owned") or item.price .. " GPoints")
        row.action:SetText(equipped and "Remove" or owned and "Equip" or "Buy & equip")
        row.action:SetEnabled(ready and not selected and (not item.missing or equipped)
            and (owned or state.balance >= item.price) or false)
    end
end

local function request(panel, action, id)
    if current() ~= panel or panel.pending then return end
    if action ~= OPEN and (not panel.state or not shop.CategoryEnabled(panel.category.slot)) then return end
    local ticket = {}
    panel.pending, panel.selected = ticket, nil
    update(panel, action == OPEN and "Loading the shop..." or "Updating your items...")
    net.Start("PH_ShopRequest")
    net.WriteUInt(action, 2)
    net.WriteUInt(id, 8)
    net.WriteUInt(action == OPEN and 0 or panel.state.revision, 32)
    net.SendToServer()
    timer.Simple(5, function()
        if current() ~= panel or panel.pending ~= ticket then return end
        panel.pending, panel.state = nil, nil
        update(panel, "No reply. Reload to check your balance and items.")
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
        state = {revision=revision, balance=net.ReadUInt(32), equipped={}, owned={}}
        for _, category in ipairs(shop.categories) do state.equipped[category.slot] = net.ReadUInt(8) end
        for _, item in ipairs(shop.ordered) do state.owned[item.id] = net.ReadBool() end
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

-- Only the visible category needs models. DModelPanel removes its client
-- entity when the list is cleared or the menu closes.
local function preview(row, item)
    if item.model then
        local model = vgui.Create("DModelPanel", row)
        model:SetMouseInputEnabled(false)
        model:SetKeyboardInputEnabled(false)
        model:SetModel(item.model)
        local ent = model:GetEntity()
        if IsValid(ent) then
            local low, high = ent:GetRenderBounds()
            local center = (low + high) * 0.5
            local d = math.max(6, (high-low):Length()*0.5) * 2.5
            model:SetFOV(34)
            model:SetLookAt(center)
            model:SetCamPos(center + Vector(d, d, d*0.45))
            function model:LayoutEntity() end
            return model, 52
        end
        model:Remove()
    end
    if item.material or item.slot == "tag" then
        row.swatch = vgui.Create("DPanel", row)
        row.swatch:SetBackgroundColor(Color(48, 52, 58))
    end
    if item.slot == "tag" then
        local sample = label(row.swatch, "[" .. item.name .. "]", true)
        sample:SetContentAlignment(5)
        sample:SetTextColor(Color(item.rgb[1], item.rgb[2], item.rgb[3]))
        place(sample, 0, 0, 120, 24)
    elseif item.material then
        local sample = vgui.Create("DImage", row.swatch)
        sample:SetImage(item.material)
        sample:SetImageColor(Color(item.rgb[1], item.rgb[2], item.rgb[3]))
        -- Trail textures run vertically. Rotate around the sample's center
        -- and swap the dimensions so the beam spans the whole swatch.
        function sample:Paint(w, h)
            surface.SetMaterial(self:GetMaterial())
            surface.SetDrawColor(self:GetImageColor())
            surface.DrawTexturedRectRotated(w/2, h/2, h, w, 90)
        end
        place(sample, 4, 3, 112, 18)
    end
    local icon = vgui.Create("DImage", row)
    icon:SetImage(item.icon)
    return icon, 16
end

local function itemRow(panel, item, height)
    local row = vgui.Create("DPanel", panel.list)
    row.item = item
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 1)
    row:SetTall(height)
    if item.missing then
        row.icon, row.iconSize = preview(row, {icon=item.icon})
        row:SetTooltip("Install the server's content pack to use this cosmetic.")
    else
        row.icon, row.iconSize = preview(row, item)
    end
    row.name = label(row, item.name, true)
    row.price = label(row, "")
    row.price:SetContentAlignment(6)
    row.action = button(row, "", function()
        local state = panel.state
        if not state or panel.pending or panel.selected or current() ~= panel
            or panel.category.slot ~= item.slot or not shop.CategoryEnabled(item.slot) then return end
        if item.missing and state.equipped[item.slot] ~= item.id then return end
        if state.owned[item.id] then
            request(panel, state.equipped[item.slot] == item.id and REMOVE or EQUIP, item.id)
        elseif state.balance >= item.price then
            panel.selected = item
            update(panel)
        end
    end)
    function row:PerformLayout(w, h)
        local left = 16 + self.iconSize
        local right = w - 236
        if self.swatch then
            right = right - 128
            place(self.swatch, right+8, math.floor((h-24)/2), 120, 24)
        end
        place(self.icon, 8, math.floor((h-self.iconSize)/2), self.iconSize, self.iconSize)
        place(self.name, left, 0, right-left, h)
        place(self.price, w-232, 0, 100, h)
        place(self.action, w-118, math.floor((h-23)/2), 114, 23)
    end
    return row
end

hook.Add("InitPostEntity", "PH_ShopCatalog", function()
    net.Start("PH_ShopCatalog")
    net.SendToServer()
end)

-- All categories share one account snapshot. Keep a new row from accepting
-- a confirmation that belonged to a different item.
local function showCategory(panel, category)
    if panel.category == category then return end
    local message
    if panel.pending or not panel.state then message = panel.status:GetText() end
    panel.category, panel.selected = category, nil
    for i, control in ipairs(panel.categories) do
        local active = shop.categories[i] == category
        control:SetIcon(active and "icon16/tick.png" or nil)
        control:SetTextColor(active and Color(28, 28, 28) or nil)
        if not active then control:SetTextInset(0, 0) end
    end
    panel.hint:SetText(hints[category.slot])
    if panel.rows then panel.list:Clear() end
    panel.list:GetVBar():SetScroll(0)
    panel.rows = {}
    local height = category.slot == "hat" and 59 or category.slot == "trail" and 44 or 29
    for i, item in ipairs(category.items) do panel.rows[i] = itemRow(panel, item, height) end
    update(panel, message)
end

net.Receive("PH_ShopCatalog", function()
    if not shop.InstallCustom(net.ReadString()) then return end
    local panel = current()
    if not panel then return end
    local category = panel.category
    panel.category = nil
    showCategory(panel, category)
end)

-- Changing a feature can invalidate a purchase prompt. Fall back to badges
-- without overwriting the player's preferred category.
local function refreshCategories(panel)
    for i, category in ipairs(shop.categories) do
        local enabled = shop.CategoryEnabled(category.slot)
        panel.categories[i]:SetEnabled(enabled)
        panel.categories[i]:SetTooltip(not enabled and "Disabled on this server." or nil)
    end
    if not shop.CategoryEnabled(panel.category.slot) then showCategory(panel, shop.categories[1]) end
end

hook.Add("PHFeatureChanged", "PH_ShopCategories", function(feature)
    if feature ~= "cosmetics" and feature ~= "tags" then return end
    local panel = current()
    if panel then refreshCategories(panel) end
end)

function GM:AddShopTab(frame)
    if not self:FeatureEnabled("shop") then return end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.shop = panel
    panel.categories = {}
    local saved = self:GetMenuPreference("shopCategory", "badge")
    local initial = shop.categories[1]
    for i, category in ipairs(shop.categories) do
        if category.slot == saved and shop.CategoryEnabled(category.slot) then initial = category end
        panel.categories[i] = button(panel, category.name, function()
            if current() ~= panel or panel.category == category or not shop.CategoryEnabled(category.slot) then return end
            self:SetMenuPreference("shopCategory", category.slot)
            showCategory(panel, category)
        end)
    end
    panel.balance = label(panel, "", true)
    panel.balance:SetContentAlignment(6)
    panel.hint = label(panel, "")
    panel.list = vgui.Create("DScrollPanel", panel)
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
        local step = math.floor((w-12) / #self.categories)
        for i, control in ipairs(self.categories) do
            place(control, 8+(i-1)*step, 6, step-4, 24)
        end
        place(self.balance, w-152, 30, 140, 22)
        place(self.hint, 12, 30, w-172, 22)
        place(self.list, 8, 56, w-16, h-100)
        place(self.status, 12, h-40, w-216, 36)
        place(self.confirm, w-194, h-36, 92, 28)
        place(self.cancel, w-96, h-36, 88, 28)
        place(self.reload, w-100, h-36, 92, 28)
    end
    showCategory(panel, initial)
    refreshCategories(panel)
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
    self:WhenMenuPreferencesReady(function()
        if not self:FeatureEnabled("shop") or GetGlobalBool("InGamemodeVote", false) then return end
        self:ShowHelp()
        local panel = current()
        if panel then self.PHMainMenu.tabs:SetActiveTab(panel.tab) end
    end)
end

local function open() GAMEMODE:OpenPointsShop() end
concommand.Add("ph_shop", open)
net.Receive("PH_OpenShop", open)
