local shop = GM.PHShop
local OPEN, BUY, EQUIP, REMOVE = 0, 1, 2, 3
local hints = {
    badge = "Your badge appears next to your name on the scoreboard.",
    trail = "Hunter trails show after release. Prop trails are private.",
    death = "Choose one effect to play where you are eliminated.",
    hat = "Select a hat to preview it. Only released Hunters wear hats.",
    tag = "Tags go before your name in chat. Staff tags are admin-only."
}
local deathHints = {
    [11] = "Scatter confetti around your last position.",
    [12] = "Send a burst of sparks into the air.",
    [13] = "Leave a cloud of rising bubbles.",
    [22] = "Fall sideways and break into blocks.",
    [23] = "Nearby players hear a short fart when you die."
}
local earnings = "Earn " .. shop.complete .. " GPoints per completed round, plus " .. shop.win .. " for a win."

local function current()
    if not GAMEMODE:FeatureEnabled("shop") then return end
    local frame = GAMEMODE.PHMainMenu
    if IsValid(frame) and IsValid(frame.shop) then return frame.shop end
end

local function previewWearable(panel, row)
    panel.list:ClearSelection()
    row:SetSelected(true)
    panel.wear = row
    local page = panel.page
    if not page.preview.hint or page.preview.hint == "" then page.caption:SetText(row.item.name) end
    page.preview:SetItem(row.item)
end

local function updateAction(panel, action, item, owned, equipped)
    action:SetText(equipped and "Remove" or owned and "Equip" or "Buy & equip")
    action:SetEnabled(panel.state and not panel.pending and not panel.selected
        and (not item.missing or equipped) and (owned or panel.state.balance >= item.price) or false)
end

local function update(panel, message)
    local state, selected = panel.state, panel.selected
    panel.balance:SetText(state and state.balance .. " GPoints" or "")
    panel.cancel:SetVisible(selected ~= nil)
    panel.confirm:SetVisible(selected ~= nil)
    panel.retry:SetVisible(panel.requested and not state and not panel.pending or false)
    if selected then
        message = "Spend " .. selected.price .. " GPoints on " .. selected.name .. " and equip it?"
    end
    panel.status:SetText(message and message ~= "" and message or earnings)
    for _, row in ipairs(panel.rows) do
        local item = row.item
        local equipped = state and state.equipped[item.slot] == item.id
        local owned = state and state.owned[item.id]
        if item.slot == "hat" then
            row:SetColumnText(3, equipped and "Equipped" or item.missing and "Unavailable"
                or owned and "Owned" or state and "Not owned" or "")
            if row == panel.wear then updateAction(panel, panel.page.action, item, owned, equipped) end
        else
            row.price:SetText(owned and (equipped and "Equipped" or "Owned") or item.price .. " GPoints")
            updateAction(panel, row.action, item, owned, equipped)
        end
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
        update(panel, "No reply. Retry to check your balance and items.")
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
        message = "Points Shop unavailable."
    end
    panel.pending, panel.selected, panel.state = nil, nil, state
    if state and panel.category.slot == "hat" and not panel.picked then
        for _, row in ipairs(panel.rows) do
            if state.equipped.hat == row.item.id then
                previewWearable(panel, row)
                break
            end
        end
    end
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

local function preview(row, item)
    if item.material or item.slot == "tag" then
        row.swatch = vgui.Create("DPanel", row)
        row.swatch:SetBackgroundColor(Color(48, 52, 58))
        row.swatchWidth = item.slot == "tag" and 144 or 120
    end
    if item.slot == "tag" then
        local sample = label(row.swatch, "[" .. item.name .. "]", true)
        sample:SetContentAlignment(5)
        sample:SetTextColor(Color(item.rgb[1], item.rgb[2], item.rgb[3]))
        place(sample, 0, 0, row.swatchWidth, 24)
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

local function useItem(panel, item)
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
    row.action = button(row, "", function() useItem(panel, item) end)
    if item.slot == "death" and not item.missing then
        local effect = item.base or item.id
        local hint = deathHints[effect]
        row:SetTooltip(hint)
        row.action:SetTooltip(hint)
        if effect == 23 then
            row.preview = button(row, "Preview", function()
                if current() ~= panel or not IsValid(row) or panel.category.slot ~= "death"
                    or not shop.CategoryEnabled("death") or item.missing
                    or GAMEMODE.PHMainMenu.tabs:GetActiveTab() ~= panel.tab then return end
                GAMEMODE:PreviewShopSound()
            end)
            row.preview:SetIcon("icon16/sound.png")
            row.preview:SetTooltip("Only you will hear this preview.")
        end
    end
    function row:PerformLayout(w, h)
        local left = 16 + self.iconSize
        local right = w - 236
        if self.swatch then
            right = right - self.swatchWidth - 8
            place(self.swatch, right+8, math.floor((h-24)/2), self.swatchWidth, 24)
        elseif self.preview then
            right = right - 112
            place(self.preview, right+8, math.floor((h-23)/2), 104, 23)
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

-- The list only selects a preview. One separate action always operates on
-- the selected item, including when a column has been sorted.
local function buildWearables(panel, page)
    local list = vgui.Create("DListView", page)
    page.list = list
    list:SetMultiSelect(false)
    list:SetDataHeight(24)
    list:AddColumn("Cosmetic")
    list:AddColumn("GPoints"):SetFixedWidth(74)
    list:AddColumn("Status"):SetFixedWidth(96)
    page.caption = label(page, "", true)
    page.caption:SetContentAlignment(5)
    page.preview = GAMEMODE:CreateShopWearablePreview(page, function()
        return current() == panel and panel.page == page
            and GAMEMODE.PHMainMenu.tabs:GetActiveTab() == panel.tab
            and panel.sheet:GetActiveTab() == page.tab
    end, function(hint)
        page.caption:SetText(hint ~= "" and hint or panel.wear and panel.wear.item.name or "")
    end)
    page.action = button(page, "", function()
        if panel.page == page and panel.wear then useItem(panel, panel.wear.item) end
    end)
    function list:OnRowSelected(id, row)
        if panel.page ~= page or self:GetLine(id) ~= row or current() ~= panel then return end
        panel.picked = true
        if panel.wear == row then return end
        panel.selected = nil
        previewWearable(panel, row)
        update(panel, (panel.pending or not panel.state) and panel.status:GetText())
    end
    function page:PerformLayout(w, h)
        if w < 400 or h < 120 then return end
        local split = math.floor(w * 0.4)
        local size = math.min(split-16, h-34)
        place(self.preview, math.floor((split-size)/2), math.floor((h-22-size)/2), size, size)
        place(self.caption, 4, h-24, split-8, 20)
        place(self.list, split, 6, w-split-6, h-44)
        place(self.action, w-130, h-32, 124, 26)
    end
end

-- A new category cancels the previous confirmation. All pages share one
-- account snapshot, so changing tabs never makes a server request.
local function showCategory(panel, tab)
    local category, page = tab.category, tab.page
    local message
    if panel.pending or not panel.state then message = panel.status:GetText() end
    if panel.page and panel.page.preview then panel.page.preview:SetItem(nil) end
    panel.category, panel.page, panel.rows = category, page, {}
    panel.selected, panel.wear, panel.picked = nil, nil, nil
    panel.hint:SetText(hints[category.slot])
    if category.slot == "hat" then
        if not page.list then buildWearables(panel, page) end
        panel.list = page.list
        page.list:Clear()
        page.list.VBar:SetScroll(0)
        for i, item in ipairs(category.items) do
            local row = page.list:AddLine(item.name, item.price, "")
            row:SetSortValue(2, item.price)
            row.item, panel.rows[i] = item, row
            if item.missing then
                row:SetTooltip("Install the server's content pack to use this cosmetic.")
            end
            if panel.state and panel.state.equipped.hat == item.id then panel.wear = row end
        end
        previewWearable(panel, panel.wear or panel.rows[1])
    else
        if not page.list then
            page.list = vgui.Create("DScrollPanel", page)
            function page:PerformLayout(w, h)
                place(self.list, 0, 0, w, h)
            end
        end
        panel.list = page.list
        page.list:Clear()
        page.list:GetVBar():SetScroll(0)
        local height = category.slot == "trail" and 44 or 29
        for i, item in ipairs(category.items) do panel.rows[i] = itemRow(panel, item, height) end
    end
    update(panel, message)
end

net.Receive("PH_ShopCatalog", function()
    if not shop.InstallCustom(net.ReadString()) then return end
    local panel = current()
    if panel then showCategory(panel, panel.sheet:GetActiveTab()) end
end)

-- Falling back to badges must not overwrite the player's saved category.
local function refreshCategories(panel)
    for i, category in ipairs(shop.categories) do
        local enabled = shop.CategoryEnabled(category.slot)
        panel.categories[i]:SetEnabled(enabled)
        panel.categories[i]:SetTooltip(not enabled and "Disabled on this server." or nil)
    end
    if not shop.CategoryEnabled(panel.category.slot) then panel.sheet:SetActiveTab(panel.categories[1]) end
end

hook.Add("PHFeatureChanged", "PH_ShopCategories", function(feature)
    if feature ~= "cosmetics" and feature ~= "tags" then return end
    local panel = current()
    if panel then refreshCategories(panel) end
end)

local categoryIcons = {
    badge = "award_star_gold_1", trail = "wand", death = "rainbow", hat = "user_suit", tag = "tag_blue"
}

function GM:AddShopTab(frame)
    if not self:FeatureEnabled("shop") then return end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.shop = panel
    local sheet = vgui.Create("DPropertySheet", panel)
    sheet:SetFadeTime(0)
    panel.sheet, panel.categories = sheet, {}
    local saved = self:GetMenuPreference("shopCategory", "badge")
    for i, category in ipairs(shop.categories) do
        local page = vgui.Create("DPanel", sheet)
        local tab = sheet:AddSheet(category.name, page, "icon16/" .. categoryIcons[category.slot] .. ".png").Tab
        tab.category, tab.page, page.tab = category, page, tab
        panel.categories[i] = tab
        if category.slot == saved and shop.CategoryEnabled(category.slot) then sheet:SetActiveTab(tab) end
        -- Derma's right-click menu can call DoClick on a disabled tab.
        tab.DoClick = function()
            if current() ~= panel or panel.category == category or not shop.CategoryEnabled(category.slot) then return end
            self:SetMenuPreference("shopCategory", category.slot)
            sheet:SetActiveTab(tab)
        end
    end
    panel.balance = label(panel, "", true)
    panel.balance:SetContentAlignment(6)
    panel.hint = label(panel, "")
    panel.status = label(panel, "")
    panel.status:SetWrap(true)
    -- Purchases, equipment changes and rewards already push a full snapshot.
    -- After a timeout only retry the read, never the previous purchase.
    panel.retry = button(panel, "Retry", function()
        if not panel.state then request(panel, OPEN, 0) end
    end)
    panel.retry:SetIcon("icon16/arrow_refresh.png")
    panel.confirm = button(panel, "Confirm", function()
        if panel.selected then request(panel, BUY, panel.selected.id) end
    end)
    panel.cancel = button(panel, "Cancel", function()
        panel.selected = nil
        update(panel)
    end)
    function panel:PerformLayout(w, h)
        if w < 400 or h < 120 then return end
        place(self.hint, 10, 3, w-168, 22)
        place(self.balance, w-150, 3, 140, 22)
        place(self.sheet, 6, 28, w-12, h-70)
        place(self.status, 10, h-39, w-214, 36)
        place(self.confirm, w-194, h-35, 92, 28)
        place(self.cancel, w-96, h-35, 88, 28)
        place(self.retry, w-100, h-35, 92, 28)
    end
    function sheet:OnActiveTabChanged(_, new)
        showCategory(panel, new)
    end
    showCategory(panel, sheet:GetActiveTab())
    refreshCategories(panel)
    panel.tab = tabs:AddSheet("Points Shop", panel, "icon16/coins.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if old == panel.tab and panel.selected then panel.cancel:DoClick() end
        if new ~= panel.tab or panel.state or panel.pending then return end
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
