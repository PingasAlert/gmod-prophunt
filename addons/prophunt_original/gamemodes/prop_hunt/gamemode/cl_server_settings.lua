-- The F1 admin tab edits the server's current map settings, including queued changes.
local T = GM.PHText
local rules = include("prop_hunt/settings.lua")
local fields = {}
for _, field in ipairs(rules.fields) do fields[field.key] = field end

local ui = GM.PHDerma
local label, button, place = ui.DefaultLabel, ui.ButtonWithTip, ui.Place

local function fieldName(field)
    return T("admin.field." .. field.key:lower())
end

-- The developer menu and console share these English replies. Translate only
-- the built-in messages here, leaving custom server text and ConVars intact.
local replies = {
    ["No reply. Reload to check the server settings."] = "settings.timeout",
    ["Invalid settings received. Reload to try again."] = "settings.invalid",
    ["Map settings are updating. Try again shortly."] = "settings.updating",
    ["No changes to apply."] = "settings.unchanged",
    ["Settings changed. Review values."] = "settings.stale",
    ["Applied until the map changes."] = "settings.applied",
    ["Cannot save settings for this map name."] = "settings.map_name",
    ["Check the profiles and run ph_config_reload in the server console."] = "settings.profiles",
    ["This map already uses the inherited settings."] = "settings.inherited",
    ["Could not read existing settings."] = "settings.read_error",
    ["Backup failed. Save cancelled."] = "settings.backup_error",
    ["Save failed."] = "settings.write_error",
    ["Expected a settings object."] = "settings.expected",
    ["Leave 5 seconds to hunt after hiding."] = "admin.hunt_time"
}
local invalid = {}
for _, field in ipairs(rules.convars) do
    local reason = field.toggle and (field.label .. " must be 0 or 1.")
        or (field.key .. " must be an integer from " .. field.min .. " to " .. field.max .. ".")
    invalid[reason] = field
end

local function replyText(message)
    if not message or message == "" then return message end
    local key = replies[message]
    if key == "settings.profiles" then return T(key, "ph_config_reload") end
    if key then return T(key) end
    local field = invalid[message]
    if field then
        if field.toggle then return T("settings.toggle", field.convar) end
        local name = fields[field.key] and fieldName(field) or field.convar
        return T("admin.integer", name, field.min, field.max)
    end
    local map = message:match("^Saved for future games on ([a-z0-9_%-]+)%.$")
    if map and #map <= 63 then return T("settings.saved", map) end
    local unknown = message:match("^Unknown setting: ([%w_%-%.]+)$")
    if unknown then return T("settings.unknown", unknown) end
    return message
end

local function draft(panel)
    local values, changed = {}, false
    for _, field in ipairs(rules.fields) do
        -- DNumberWang:GetValue() treats empty or unfinished input as zero.
        local text = panel.inputs[field.key]:GetText()
        local value = text:match("^%d+$") and tonumber(text)
        if not value or value < field.min or value > field.max then
            return nil, true, T("admin.integer", fieldName(field), field.min, field.max)
        end
        values[field.key] = value
        if value ~= panel.saved[field.key] then changed = true end
    end
    local valid, reason = rules.validate(values)
    return valid and values or nil, changed, replyText(reason)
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

    local hint = changed and T("admin.first_apply")
        or T("admin.temporary")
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
    update(panel, saveMap and T("admin.saving_map") or values and T("admin.applying") or T("admin.loading"))
    local version = (values or saveMap) and panel.version
    if not GAMEMODE:RequestServerSettings(panel, values, version, saveMap) then
        panel:SettingsResult(false, T("admin.denied"))
    end
end

local function group(panel, title, keys, note)
    local box = vgui.Create("DPanel", panel)
    local heading = label(box, title, true)
    local rows = {}
    for _, key in ipairs(keys) do
        local field = fields[key]
        local input = ui.Control("DNumberWang", box)
        input:SetDecimals(0)
        input:SetMinMax(field.min, field.max)
        local name = fieldName(field)
        input:SetTooltip(T("admin.bounds", name, field.min, field.max) .. "\n" .. field.convar)
        input:SetText("")
        function input:OnValueChanged()
            if not panel.filling and not panel.pending and panel.version ~= nil then update(panel) end
        end
        panel.inputs[key] = input
        local unit = field.unit == "HP" and T("admin.unit.hp") or field.unit == "s" and T("admin.unit.seconds") or field.unit
        rows[#rows+1] = {name = label(box, name), input = input, unit = label(box, unit)}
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
    local live = group(panel, T("admin.live"), {"penalty", "reward", "taunt", "autoTaunt"},
        T("admin.zero"))
    local queued = group(panel, T("admin.queued"), {"hunterHealth", "hunterGrenades", "duration", "hide", "pause"})
    panel.status = label(panel, "")
    ui.WrapLabel(panel.status, true)
    panel.content = button(panel, T("admin.manage"), "box", T("admin.manage_tip"), function()
        if GAMEMODE:CanEditServerSettings() then GAMEMODE:OpenContentEditor() end
    end)
    panel.defaults = button(panel, T("admin.defaults"), "arrow_refresh", T("admin.default_tip"), function()
        if panel.pending or panel.version == nil then return end
        fill(panel, rules.defaults())
        update(panel)
    end)
    panel.revert = button(panel, T("admin.revert"), "arrow_undo", T("admin.revert_tip"), function()
        if panel.pending or panel.version == nil then return end
        fill(panel, panel.saved)
        update(panel)
    end)
    panel.reload = button(panel, T("admin.reload"), "arrow_rotate_clockwise", T("admin.reload_tip"), function()
        request(panel)
    end)
    panel.apply = button(panel, T("admin.apply"), "accept", T("admin.apply_tip"), function()
        if panel.pending or panel.version == nil then return end
        local values, changed = draft(panel)
        if values and changed then request(panel, values) end
    end)
    panel.saveMap = button(panel, T("admin.save"), "disk", T("admin.save_tip"), function()
        if panel.pending or panel.version == nil then return end
        local values, changed = draft(panel)
        if values and not changed then request(panel, nil, true) end
    end)

    function panel:SettingsResult(ok, message, values, version)
        message = replyText(message)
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
                message = message .. " " .. T("admin.review")
            else
                fill(self, values)
                if not ok and stale then message = message .. " " .. T("admin.reloaded") end
            end
        end
        update(self, message, not ok)
    end
    function panel:PerformLayout(w, h)
        local half = math.floor((w-24)/2)
        place(live, 8, 8, half, h-80)
        place(queued, w-8-half, 8, half, h-80)
        place(self.status, 12, h-70, w-166, 30)
        place(self.content, w-146, h-69, 138, 27)
        place(self.defaults, 8, h-36, 104, 28)
        place(self.revert, 118, h-36, 96, 28)
        place(self.reload, 220, h-36, 104, 28)
        place(self.apply, w-258, h-36, 106, 28)
        place(self.saveMap, w-146, h-36, 138, 28)
    end
    update(panel)
    panel.tab = tabs:AddSheet(T("common.settings"), panel, "icon16/cog.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if new ~= panel.tab or panel.requested then return end
        panel.requested = true
        request(panel)
    end
end
