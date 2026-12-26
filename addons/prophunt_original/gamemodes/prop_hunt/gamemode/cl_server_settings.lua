-- The F1 admin tab edits the server's current map settings, including queued changes.
local rules = include("prop_hunt/settings.lua")
local fields = {}
for _, field in ipairs(rules.fields) do fields[field.key] = field end

local function label(parent, text, bold)
    local item = vgui.Create("DLabel", parent)
    item:SetDark(true)
    item:SetFont(bold and "DermaDefaultBold" or "DermaDefault")
    item:SetText(text)
    return item
end

local function button(parent, text, icon, tip, action)
    local item = vgui.Create("DButton", parent)
    item:SetText(text)
    item:SetIcon("icon16/" .. icon .. ".png")
    item:SetTooltip(tip)
    item.DoClick = action
    return item
end

local function place(item, x, y, w, h)
    item:SetPos(x, y)
    item:SetSize(w, h)
end

local function draft(panel)
    local values, changed = {}, false
    for _, field in ipairs(rules.fields) do
        -- DNumberWang:GetValue() treats empty or unfinished input as zero.
        local text = panel.inputs[field.key]:GetText()
        local value = text:match("^%d+$") and tonumber(text)
        if not value or value < field.min or value > field.max then
            return nil, true, field.label .. " must be a whole number from " .. field.min .. " to " .. field.max .. "."
        end
        values[field.key] = value
        if value ~= panel.saved[field.key] then changed = true end
    end
    local valid, reason = rules.validate(values)
    return valid and values or nil, changed, reason
end

local function update(panel, message, failed)
    local ready = panel.version ~= nil and not panel.pending
    local values, changed, problem
    if ready then values, changed, problem = draft(panel) end
    panel.apply:SetEnabled(values ~= nil and changed)
    panel.saveMap:SetEnabled(values ~= nil and not changed)
    panel.revert:SetEnabled(ready and changed)
    panel.defaults:SetEnabled(ready)
    panel.reload:SetEnabled(not panel.pending)
    for _, input in pairs(panel.inputs) do input:SetEnabled(ready) end

    local hint = changed and "Apply your edits before using Save for map."
        or "Apply is temporary. Save for map also saves feature switches set through ULX or the console."
    panel.status:SetText(problem or (message and message ~= "" and message) or hint)
    panel.status:SetTextColor((problem or failed) and Color(140, 28, 24) or Color(36, 36, 36))
end

local function fill(panel, values)
    panel.filling = true
    for key, input in pairs(panel.inputs) do
        input:SetText(tostring(values[key]))
    end
    panel.filling = false
end

local function request(panel, values, saveMap)
    if panel.pending then return end
    panel.pending = true
    panel.applying = values ~= nil
    update(panel, saveMap and "Saving map settings..." or values and "Applying changes..." or "Loading server settings...")
    local version = (values or saveMap) and panel.version
    if not GAMEMODE:RequestServerSettings(panel, values, version, saveMap) then
        panel:SettingsResult(false, "Cannot access server settings. Check your permissions and reload.")
    end
end

local function group(panel, title, keys, note)
    local box = vgui.Create("DPanel", panel)
    local heading = label(box, title, true)
    local rows = {}
    for _, key in ipairs(keys) do
        local field = fields[key]
        local input = vgui.Create("DNumberWang", box)
        input:SetDecimals(0)
        input:SetMinMax(field.min, field.max)
        input:SetTooltip(field.label .. " (" .. field.min .. " to " .. field.max .. ")\n" .. field.convar)
        input:SetText("")
        function input:OnValueChanged()
            if not panel.filling and not panel.pending and panel.version ~= nil then update(panel) end
        end
        panel.inputs[key] = input
        rows[#rows+1] = {name = label(box, field.label), input = input, unit = label(box, field.unit)}
    end
    local hint = note and label(box, note)
    function box:PerformLayout(w, h)
        place(heading, 12, 5, w-24, 24)
        local step = math.floor((h-34)/5)
        for i, row in ipairs(rows) do
            local y = 30 + (i-1)*step
            place(row.name, 12, y, w-122, 24)
            place(row.input, w-104, y, 66, 24)
            place(row.unit, w-32, y, 26, 24)
        end
        if hint then place(hint, 12, 30+4*step, w-24, 24) end
    end
    return box
end

function GM:AddServerSettingsTab(frame)
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.settings = panel
    panel.inputs = {}
    panel.pending = false
    local live = group(panel, "On Apply", {"penalty", "reward", "taunt", "autoTaunt"},
        "Set the interval to 0 to turn off auto-taunts.")
    local queued = group(panel, "Next round or break", {"hunterHealth", "hunterGrenades", "duration", "hide", "pause"})
    panel.status = label(panel, "")
    panel.status:SetWrap(true)
    panel.defaults = button(panel, "Defaults", "arrow_refresh", "Preview the original game defaults", function()
        if panel.pending or panel.version == nil then return end
        fill(panel, rules.defaults())
        update(panel)
    end)
    panel.revert = button(panel, "Revert", "arrow_undo", "Undo your edits", function()
        if panel.pending or panel.version == nil then return end
        fill(panel, panel.saved)
        update(panel)
    end)
    panel.reload = button(panel, "Reload", "arrow_rotate_clockwise", "Discard edits and fetch the latest server values", function()
        request(panel)
    end)
    panel.apply = button(panel, "Apply", "accept", "Apply these edits until the map changes or restarts", function()
        if panel.pending or panel.version == nil then return end
        local values, changed = draft(panel)
        if values and changed then request(panel, values) end
    end)
    panel.saveMap = button(panel, "Save for map", "disk", "Keep applied and queued settings, including feature switches, for future loads of this map", function()
        if panel.pending or panel.version == nil then return end
        local values, changed = draft(panel)
        if values and not changed then request(panel, nil, true) end
    end)

    function panel:SettingsResult(ok, message, values, version)
        local stale = self.version ~= nil and self.version ~= version
        self.pending = false
        self.version = version
        if values then
            -- Feature switches share this revision. Keep the draft when
            -- none of the fields the admin edited have changed on the server.
            local keep = not ok and stale and self.saved and self.applying
            if keep then
                for key in pairs(self.inputs) do
                    if self.saved[key] ~= values[key] then keep = false break end
                end
            end
            self.saved = values
            if keep then
                message = message .. " Your edits are still here. Review and apply again."
            else
                fill(self, values)
                if not ok and stale then message = message .. " Server values reloaded." end
            end
        end
        update(self, message, not ok)
    end
    function panel:PerformLayout(w, h)
        local half = math.floor((w-24)/2)
        place(live, 8, 8, half, h-80)
        place(queued, w-8-half, 8, half, h-80)
        place(self.status, 12, h-70, w-24, 30)
        place(self.defaults, 8, h-36, 104, 28)
        place(self.revert, 118, h-36, 90, 28)
        place(self.reload, 214, h-36, 94, 28)
        place(self.apply, w-238, h-36, 94, 28)
        place(self.saveMap, w-138, h-36, 130, 28)
    end
    update(panel)
    panel.tab = tabs:AddSheet("Server settings", panel, "icon16/cog.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if new ~= panel.tab or panel.requested then return end
        panel.requested = true
        request(panel)
    end
end
