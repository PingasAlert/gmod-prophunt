-- Keep the server order in items. Filtering and scrolling only change the view.
local T, lower = GM.PHText, GM.PHLower
local columns = {"common.hunters", "common.props", "admin.access.auto"}
local descriptions = {"admin.access.hunters", "admin.access.props", "admin.access.automatic"}
local stride = 24

local function current()
    local frame = GAMEMODE.PHMainMenu
    if IsValid(frame) and IsValid(frame.tauntAccess) and GAMEMODE:CanEditServerSettings() then
        return frame.tauntAccess
    end
end

local function allowed(item, flag)
    return math.floor(item.mask / flag) % 2 == 1
end

local function setAllowed(item, flag, value)
    if allowed(item, flag) ~= value then
        item.mask = item.mask + (value and flag or -flag)
    end
end

local ui = GM.PHDerma
local label, button, place = ui.Label, ui.ButtonWithTip, ui.Place

local function update(panel, note, failed)
    local ready = panel.revision ~= nil and not panel.pending
    local changed = 0
    for _, item in ipairs(panel.items) do
        if item.mask ~= item.saved then changed = changed + 1 end
    end
    panel.save:SetEnabled(ready and changed > 0)
    panel.reload:SetEnabled(not panel.pending)
    for _, header in ipairs(panel.headers) do
        header:SetEnabled(ready and #panel.matches > 0)
    end
    local hint = changed == 0 and T("admin.access.global")
        or T(changed == 1 and "admin.access.changed_one" or "admin.access.changed", changed)
    panel.status:SetText(note and note ~= "" and note or hint)
    panel.status:SetTextColor(failed and Color(140, 28, 24) or Color(36, 36, 36))
    panel.first = nil
end

local function makeRow(panel)
    local row = vgui.Create("DPanel", panel.grid)
    row.name = label(row, "")
    row.boxes = {}
    for col, description in ipairs(descriptions) do
        local flag = 2 ^ (col-1)
        local box = ui.Control("DCheckBox", row)
        row.boxes[col] = box
        box:SetTooltip(T(description))
        function box:OnChange(value)
            if panel.pending or not panel.revision or not row.item then return end
            setAllowed(row.item, flag, value)
            update(panel)
        end
    end
    return row
end

-- Reuse visible checkboxes even with a full 512-sound catalog. SetChecked
-- refreshes the view without sending an OnChange event for recycled rows.
local function render(panel)
    local first = math.floor(panel.list:GetVBar():GetScroll() / stride) + 1
    if first == panel.first then return end
    panel.first = first
    local slots = math.ceil(panel.list:GetTall() / stride) + 1
    local w = panel:GetWide() - 32 -- reserve the scrollbar gutter even for short lists
    for i = 1, math.max(slots, #panel.rows) do
        local index = first + i - 1
        local item = i <= slots and panel.matches[index]
        local row = panel.rows[i]
        if item then
            row = row or makeRow(panel)
            panel.rows[i], row.item = row, item
            place(row, 0, (index-1)*stride, w, stride-1)
            row:SetVisible(true)
            row.name:SetText(item.name)
            row.name:SetTooltip(item.path)
            place(row.name, 6, 0, w-226, stride-1)
            for col, box in ipairs(row.boxes) do
                place(box, w-216+(col-1)*72+28, 4, 15, 15)
                box:SetChecked(allowed(item, 2 ^ (col-1)))
                box:SetEnabled(panel.revision ~= nil and not panel.pending)
            end
        elseif row then
            row.item = nil
            row:SetVisible(false)
        end
    end
end

local function filter(panel, reset)
    local text = panel.search:GetText()
    local needle = lower(text):match("^%s*(.-)%s*$")
    needle = needle:match("^prop_hunt/taunts/(.+)$") or needle:gsub("^phe_taunts/", "")
    panel.matches = {}
    for _, item in ipairs(panel.items) do
        if item.search:find(needle, 1, true) then
            panel.matches[#panel.matches+1] = item
        end
    end
    local count, total = #panel.matches, #panel.items
    panel.clear:SetEnabled(text ~= "")
    panel.count:SetText(T("admin.access.matches", count, total))
    panel.empty:SetVisible(count == 0 and panel.revision ~= nil)
    panel.empty:SetText(total == 0 and T("admin.access.none") or T("admin.access.no_matches"))
    panel.grid:SetTall(math.max(1, count * stride))
    if reset then panel.list:GetVBar():SetScroll(0) end
    for _, header in ipairs(panel.headers) do
        header:SetEnabled(panel.revision ~= nil and not panel.pending and count > 0)
    end
    panel.first = nil
end

local function fail(panel, message)
    panel.pending, panel.requestID, panel.revision = false, nil, nil
    update(panel, message, true)
end

local function request(panel, save)
    if panel ~= current() or panel.pending or (save and not panel.save:IsEnabled()) then return end
    local id = ((GAMEMODE.PHTauntAccessID or 0) + 1) % 4294967296
    GAMEMODE.PHTauntAccessID = id
    panel.requestID, panel.pending = id, true
    update(panel, save and T("admin.access.saving") or T("admin.access.loading"))
    net.Start(save and "PH_TauntAccessSave" or "PH_TauntAccessOpen")
    net.WriteUInt(id, 32)
    if save then
        net.WriteUInt(panel.revision, 32)
        net.WriteUInt(#panel.items, 10)
        for _, item in ipairs(panel.items) do net.WriteUInt(item.mask, 3) end
    end
    net.SendToServer()
    timer.Simple(5, function()
        if current() ~= panel or panel.requestID ~= id then return end
        fail(panel, T("admin.access.timeout"))
    end)
end

-- Match only stock replies. Custom server notes and the catalog's sound
-- names must stay literal, even when they contain a placeholder.
local replies = {
    ["Check taunt_access.json and run ph_taunt_access_reload on the server."] = "admin.access.check_file",
    ["Taunt access changed. Review the latest settings."] = "admin.access.stale",
    ["No changes to save."] = "admin.access.unchanged",
    ["Could not save taunt access. Check the server files."] = "admin.access.save_failed",
    ["Taunt access saved for all maps."] = "admin.access.saved",
}
local function replyText(message)
    local key = replies[message]
    if key == "admin.access.check_file" then
        return T(key, "taunt_access.json", "ph_taunt_access_reload")
    end
    return key and T(key) or message
end

net.Receive("PH_TauntAccessResult", function()
    local id = net.ReadUInt(32)
    local panel = current()
    if not panel or panel.requestID ~= id then return end
    local ok, message = net.ReadBool(), net.ReadString()
    local revision, count = net.ReadUInt(32), net.ReadUInt(10)
    if count > 512 then fail(panel, T("admin.access.invalid")) return end
    local items = {}
    for i = 1, count do
        local path, mask = net.ReadString(), net.ReadUInt(3)
        local name = path:match("^prop_hunt/taunts/(.+)$") or path:gsub("^phe_taunts/", "")
        local search = lower(name)
        items[i] = {path=path, name=name, mask=mask, saved=mask,
            search=search .. "\n" .. search:gsub("_", " ")}
    end
    panel.pending, panel.requestID = false, nil
    panel.revision, panel.items = revision, items
    filter(panel, false)
    update(panel, replyText(message), not ok)
end)

function GM:AddTauntAccessTab(frame)
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.tauntAccess = panel
    panel.items, panel.rows, panel.headers = {}, {}, {}
    panel.search = vgui.Create("DTextEntry", panel)
    panel.search:SetPlaceholderText(T("admin.access.search"))
    panel.search:SetUpdateOnType(true)
    panel.search.OnValueChange = function() filter(panel, true) end
    panel.clear = button(panel, T("admin.clear"), "cross", T("menu.model.clear"), function()
        panel.search:SetText("")
        filter(panel, true)
    end)
    local hint = label(panel, T("admin.access.auto_hint"))
    panel.count = label(panel, "")
    panel.list = vgui.Create("DScrollPanel", panel)
    panel.grid = vgui.Create("Panel", panel.list)
    panel.grid:Dock(TOP)
    panel.grid.Think = function() render(panel) end
    panel.empty = label(panel, "")
    panel.empty:SetContentAlignment(5)
    for col, title in ipairs(columns) do
        local flag = 2 ^ (col-1)
        panel.headers[col] = button(panel, T(title), nil, T("admin.access.toggle"), function()
            if panel.pending or not panel.revision then return end
            local enable = false
            for _, item in ipairs(panel.matches) do
                if not allowed(item, flag) then enable = true break end
            end
            for _, item in ipairs(panel.matches) do setAllowed(item, flag, enable) end
            update(panel)
        end)
    end
    panel.status = label(panel, "")
    ui.WrapLabel(panel.status, true)
    panel.reload = button(panel, T("admin.reload"), "arrow_rotate_clockwise", T("admin.access.reload_tip"),
        function() request(panel, false) end)
    panel.save = button(panel, T("admin.access.save"), "disk", T("admin.access.save_tip"),
        function() request(panel, true) end)
    function panel:PerformLayout(w, h)
        place(self.search, 8, 8, w-310, 24)
        place(self.clear, w-296, 8, 88, 24)
        place(hint, w-200, 8, 192, 24)
        place(self.count, 12, 38, w-258, 22)
        for col, header in ipairs(self.headers) do place(header, w-238+(col-1)*72, 38, 68, 22) end
        local listHeight = math.floor((h-108) / stride) * stride
        place(self.list, 8, 64, w-16, listHeight)
        place(self.empty, 8, 64, w-16, listHeight)
        place(self.status, 12, h-38, w-300, 30)
        place(self.reload, w-282, h-36, 110, 28)
        place(self.save, w-166, h-36, 158, 28)
        self.first = nil
    end
    filter(panel, true)
    update(panel)
    panel.tab = tabs:AddSheet(T("common.access"), panel, "icon16/sound.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if new ~= panel.tab or panel.requested then return end
        panel.requested = true
        request(panel, false)
    end
end
