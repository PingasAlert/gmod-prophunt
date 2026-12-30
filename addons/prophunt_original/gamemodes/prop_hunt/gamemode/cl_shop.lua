local shop = GM.PHShop
local OPEN, BUY, EQUIP, REMOVE = 0, 1, 2, 3
local T, findText, fontFor = GM.PHText, GM.PHFindText, GM.PHFont

-- Tags must preview exactly what appears in chat. Keep custom names and
-- the identifiers that drive sorting, purchases and ownership untouched.
local function itemName(item)
    if item.slot == "tag" or shop.CustomSlot(item.id) then return item.name end
    return findText("items.name." .. item.id) or item.name
end

local function rate(key, sign)
    local value = GetGlobalInt("ph_gpoints_" .. key, shop[key])
    return value == 0 and "0" or sign .. value
end

local function earnings()
    return T("shop.rates",
        rate("kill", "+"), rate("death", "-"), rate("win", "+"), rate("loss", "-"))
end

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
    if not page.preview.hint or page.preview.hint == "" then page.caption:SetText(itemName(row.item)) end
    page.preview:SetItem(row.item)
end

local function available(item)
    if item.personal then
        local sprays = GAMEMODE.PHSprays
        return GAMEMODE:FeatureEnabled("sprays") and sprays.Available(sprays.Personal)
    end
    return not item.missing
end

local function updateAction(panel, action, item, owned, equipped)
    action:SetText(equipped and T("shop.remove") or owned and T("shop.equip") or T("shop.buy"))
    action:SetEnabled(panel.state and not panel.pending and not panel.selected
        and (equipped or available(item)) and (owned or panel.state.balance >= item.price) or false)
end

local function update(panel, message)
    local state, selected = panel.state, panel.selected
    panel.balance:SetText(state and state.balance .. " GPoints" or "")
    panel.cancel:SetVisible(selected ~= nil)
    panel.confirm:SetVisible(selected ~= nil)
    panel.retry:SetVisible(panel.requested and not state and not panel.pending or false)
    if selected then
        message = T("shop.ask", selected.price, itemName(selected))
    end
    panel.showRates = not message or message == ""
    panel.status:SetText(panel.showRates and earnings() or message)
    for _, row in ipairs(panel.rows) do
        local item = row.item
        local equipped = state and state.equipped[item.slot] == item.id
        local owned = state and state.owned[item.id]
        if item.slot == "hat" then
            row:SetColumnText(3, equipped and T("shop.equipped") or item.missing and T("shop.unavailable")
                or owned and T("shop.owned") or state and T("shop.not_owned") or "")
            if row == panel.wear then updateAction(panel, panel.page.action, item, owned, equipped) end
        else
            -- A player who unmounted TF2 must still be able to remove an
            -- equipped trail. Hide other missing TF2 rows on that client.
            if item.tf2 and item.missing then row:SetVisible(equipped or false) end
            row.price:SetText(owned and (equipped and T("shop.equipped") or T("shop.owned")) or item.price .. " GPoints")
            updateAction(panel, row.action, item, owned, equipped)
        end
    end
end

local function request(panel, action, id)
    if current() ~= panel or panel.pending then return end
    if action ~= OPEN and (not panel.state or not shop.CategoryEnabled(panel.category.slot)) then return end
    local ticket = {item=shop.items[id]}
    panel.pending, panel.selected = ticket, nil
    update(panel, action == OPEN and T("shop.loading") or T("shop.updating"))
    net.Start("PH_ShopRequest")
    net.WriteUInt(action, 2)
    net.WriteUInt(id, 8)
    net.WriteUInt(action == OPEN and 0 or panel.state.revision, 32)
    net.SendToServer()
    timer.Simple(5, function()
        if current() ~= panel or panel.pending ~= ticket then return end
        panel.pending, panel.state = nil, nil
        update(panel, T("shop.timeout"))
    end)
end

-- Match known replies and round rewards. Keep server-written explanations.
local replies = {
    ["Could not save changes. Retry to check your items."]="shop.save_error",
    ["Your shop changed. Check the new balance and try again."]="shop.changed",
    ["Unknown item."]="shop.unknown",
    ["This category is disabled."]="shop.category_off",
    ["Moving Sprays are disabled."]="picker.sprays_off",
    ["You already own this item."]="shop.already",
    ["Not enough GPoints."]="shop.insufficient",
    ["Choose an item you own."]="shop.pick_owned"
}
local function replyText(message, ticket, balance)
    local key = replies[message] or shop.accountErrors[message]
    if key then return T(key) end
    local reason, delta = message:match("^(.+)  ([+-]%d+ GPoints?)$")
    if balance and shop.rewards[reason] then return T(shop.rewards[reason], delta, balance) end
    local item = ticket and ticket.item
    if item then
        if message == "Bought and equipped " .. item.name .. "." then return T("shop.bought", itemName(item)) end
        if message == "Equipped " .. item.name .. "." then return T("shop.put_on", itemName(item)) end
        if message == item.name .. " removed. You still own it." then return T("shop.took_off", itemName(item)) end
    end
    return message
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
        message = T("shop.unreachable")
    end
    message = replyText(message, panel.pending, state and state.balance)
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

local ui = GM.PHDerma
local label, button, place = ui.Label, ui.Button, ui.Place

-- Refract materials sample the world and appear black in Derma. Use the
-- stock flat beam textures in the swatches only.
local swatches = {
    ["trails/tube"]="cable/xbeam",
    ["effects/beam001_blu"]="effects/beam001_blu_dx80",
    ["effects/beam001_red"]="effects/beam001_red_dx80",
    ["effects/beam001_white"]="effects/beam001_white_dx80"
}

local function preview(row, item)
    if item.slot == "trail" or item.slot == "tag" then
        row.swatch = vgui.Create("DPanel", row)
        row.swatch:SetBackgroundColor(Color(48, 52, 58))
        row.swatchWidth = item.slot == "tag" and 144 or 120
    end
    if item.slot == "tag" then
        local sample = label(row.swatch, "[" .. item.name .. "]", "DermaDefaultBold")
        sample:SetContentAlignment(5)
        sample:SetTextColor(Color(item.rgb[1], item.rgb[2], item.rgb[3]))
        place(sample, 0, 0, row.swatchWidth, 24)
    elseif item.personal then
        function row.swatch:PaintOver(w, h)
            local mat = row.ready and GAMEMODE.PHSprays.PersonalMaterial(LocalPlayer(), CurTime())
            if not mat then
                draw.SimpleText(T("shop.no_spray"), fontFor("DermaDefault"), w/2, h/2, color_white, 1, 1)
                return
            end
            local wide, tall = mat:Width(), mat:Height()
            local scale = (h-2) / math.max(1, wide, tall)
            surface.SetMaterial(mat)
            for i = 1, 4 do
                local size = scale * (i+1)/5
                surface.SetDrawColor(255, 255, 255, i*60)
                surface.DrawTexturedRect((i-0.5)*w/4-wide*size/2, (h-tall*size)/2, wide*size, tall*size)
            end
        end
    elseif item.material then
        local sample = vgui.Create("DImage", row.swatch)
        sample:SetImage(swatches[item.material] or item.material)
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
    if state.equipped[item.slot] ~= item.id and not available(item) then return end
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
        row:SetTooltip(item.tf2 and T("shop.tf2")
            or T("shop.missing"))
    else
        row.icon, row.iconSize = preview(row, item)
    end
    row.name = label(row, itemName(item), "DermaDefaultBold")
    row.price = label(row, "")
    row.price:SetContentAlignment(6)
    row.action = button(row, "", nil, function() useItem(panel, item) end)
    if item.personal then
        row.ready = available(item)
        row:SetTooltip(T("shop.personal"))
        -- The native logo can become available after opening the shop.
        function row:Think()
            if panel.page ~= self.page or CurTime() < (self.nextCheck or 0) then return end
            self.nextCheck = CurTime()+0.5
            local ready = available(item)
            if ready == self.ready then return end
            self.ready = ready
            if not ready and panel.selected == item then panel.selected = nil end
            update(panel, panel.pending and panel.status:GetText())
        end
        row.page = panel.page
    elseif item.slot == "death" and not item.missing then
        local effect = item.base or item.id
        local hint = findText("items.hint." .. effect) or item.hint
        row:SetTooltip(hint)
        row.action:SetTooltip(hint)
        if effect == 23 then
            row.preview = button(row, T("shop.preview"), nil, function()
                if current() ~= panel or not IsValid(row) or panel.category.slot ~= "death"
                    or not shop.CategoryEnabled("death") or item.missing
                    or GAMEMODE.PHMainMenu.tabs:GetActiveTab() ~= panel.tab then return end
                GAMEMODE:PreviewShopSound(item.id)
            end)
            row.preview.PHQuiet = true -- The preview itself is the feedback.
            row.preview:SetIcon("icon16/sound.png")
            row.preview:SetTooltip(T("shop.preview_tip"))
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
        place(self.price, w-232, 0, 98, h)
        place(self.action, w-128, math.floor((h-23)/2), 124, 23)
    end
    -- Switching categories creates new rows after the menu's initial layout.
    GAMEMODE.PHApplyFonts(row)
    return row
end

hook.Add("InitPostEntity", "PH_ShopCatalog", function()
    net.Start("PH_ShopCatalog")
    net.SendToServer()
end)

-- The list only selects a preview. One separate action always operates on
-- the selected item, including when a column has been sorted.
local function buildWearables(panel, page)
    local list = ui.Control("DListView", page)
    page.list = list
    list:SetMultiSelect(false)
    list:SetDataHeight(24)
    list:AddColumn(T("shop.cosmetic"))
    page.priceColumn = list:AddColumn("GPoints")
    page.priceColumn:SetFixedWidth(74)
    list:AddColumn(T("shop.status")):SetFixedWidth(96)
    page.caption = label(page, "", "DermaDefaultBold")
    page.caption:SetContentAlignment(5)
    page.preview = GAMEMODE:CreateShopWearablePreview(page, function()
        return current() == panel and panel.page == page
            and GAMEMODE.PHMainMenu.tabs:GetActiveTab() == panel.tab
            and panel.sheet:GetActiveTab() == page.tab
    end, function(hint)
        page.caption:SetText(hint ~= "" and hint or panel.wear and itemName(panel.wear.item) or "")
    end)
    page.action = button(page, "", nil, function()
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
    local entries = {}
    if shop.CategoryEnabled(category.slot) then
        for _,item in ipairs(category.items) do
            if not shop.disabled[item.id] then entries[#entries+1] = item end
        end
    end
    panel.hint:SetText(#entries > 0 and T("shop.hint." .. category.slot) or T("shop.empty"))
    if category.slot == "hat" then
        if not page.list then buildWearables(panel, page) end
        panel.list = page.list
        page.list:Clear()
        page.list.VBar:SetScroll(0)
        -- The catalog opens cheapest first, so the first click reverses it.
        page.priceColumn:SetDescending(true)
        for i, item in ipairs(entries) do
            local row = page.list:AddLine(itemName(item), item.price, "")
            row:SetSortValue(2, item.price)
            row.item, panel.rows[i] = item, row
            if item.missing then
                row:SetTooltip(T("shop.missing"))
            end
            if panel.state and panel.state.equipped.hat == item.id then panel.wear = row end
        end
        page.action:SetVisible(#entries > 0)
        if panel.rows[1] then previewWearable(panel, panel.wear or panel.rows[1])
        else page.caption:SetText("") end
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
        for i, item in ipairs(entries) do panel.rows[i] = itemRow(panel, item, height) end
    end
    update(panel, message)
end

net.Receive("PH_ShopCatalog", function()
    if not shop.InstallCustom(net.ReadString()) then return end
    local panel = current()
    if panel then showCategory(panel, panel.sheet:GetActiveTab()) end
end)

-- A live catalog change invalidates any purchase confirmation. Falling
-- back to the first enabled tab must not overwrite the saved preference.
local function refreshCategories(panel)
    local first
    for i, category in ipairs(shop.categories) do
        local enabled = shop.CategoryEnabled(category.slot)
        if enabled and not first then first = panel.categories[i] end
        panel.categories[i]:SetEnabled(enabled)
        panel.categories[i]:SetTooltip(not enabled and T("shop.disabled") or nil)
    end
    if first and not shop.CategoryEnabled(panel.category.slot) then panel.sheet:SetActiveTab(first) end
end

local function refreshShop()
    local panel = current()
    if not panel then return end
    refreshCategories(panel)
    showCategory(panel, panel.sheet:GetActiveTab())
end

hook.Add("PHContentChanged", "PH_ShopCatalog", refreshShop)
hook.Add("PHFeatureChanged", "PH_ShopCategories", function(feature)
    if feature == "cosmetics" or feature == "tags" or feature == "badges" or feature == "trails"
        or feature == "deathEffects" or feature == "hats" then refreshShop() end
end)

local categoryIcons = {
    badge = "award_star_gold_1", trail = "wand", death = "rainbow", hat = "user_suit", tag = "tag_blue"
}

function GM:AddShopTab(frame)
    if not self:FeatureEnabled("shop") then return end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.shop = panel
    local sheet = ui.Control("DPropertySheet", panel)
    sheet:SetFadeTime(0)
    panel.sheet, panel.categories = sheet, {}
    local saved = self:GetMenuPreference("shopCategory", "badge")
    for i, category in ipairs(shop.categories) do
        local page = vgui.Create("DPanel", sheet)
        local tab = sheet:AddSheet(T("shop." .. category.slot), page, "icon16/" .. categoryIcons[category.slot] .. ".png").Tab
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
    panel.balance = label(panel, "", "DermaDefaultBold")
    panel.balance:SetContentAlignment(6)
    panel.hint = label(panel, "")
    panel.status = label(panel, "")
    ui.WrapLabel(panel.status, true)
    -- The round may change while this tab stays open without an account update.
    function panel:Think()
        if not self.showRates or RealTime() < (self.nextRateCheck or 0) then return end
        self.nextRateCheck = RealTime() + 1
        local text = earnings()
        if self.status:GetText() ~= text then self.status:SetText(text) end
    end
    -- Purchases, equipment changes and rewards already push a full snapshot.
    -- After a timeout only retry the read, never the previous purchase.
    panel.retry = button(panel, T("common.retry"), nil, function()
        if not panel.state then request(panel, OPEN, 0) end
    end)
    panel.retry:SetIcon("icon16/arrow_refresh.png")
    panel.confirm = button(panel, T("shop.confirm"), nil, function()
        if panel.selected and available(panel.selected) then request(panel, BUY, panel.selected.id) end
    end)
    local function cancelPurchase()
        panel.selected = nil
        update(panel)
    end
    panel.cancel = button(panel, T("common.cancel"), nil, cancelPurchase)
    function panel:PerformLayout(w, h)
        if w < 400 or h < 120 then return end
        place(self.hint, 10, 3, w-168, 22)
        place(self.balance, w-150, 3, 140, 22)
        place(self.sheet, 6, 28, w-12, h-70)
        place(self.status, 10, h-39, w-226, 36)
        place(self.confirm, w-206, h-35, 104, 28)
        place(self.cancel, w-96, h-35, 88, 28)
        place(self.retry, w-122, h-35, 114, 28)
    end
    function sheet:OnActiveTabChanged(_, new)
        showCategory(panel, new)
    end
    showCategory(panel, sheet:GetActiveTab())
    refreshCategories(panel)
    panel.tab = tabs:AddSheet(T("common.shop"), panel, "icon16/coins.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if old == panel.tab and panel.selected then cancelPurchase() end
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
