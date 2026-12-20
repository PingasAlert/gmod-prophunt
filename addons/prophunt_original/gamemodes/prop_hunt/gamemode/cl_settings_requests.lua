local rules = include("prop_hunt/settings.lua")

-- This decides which F1 controls to show. The server checks each request.
function GM:CanEditServerSettings()
    local pl = LocalPlayer()
    return IsValid(pl) and (pl:IsSuperAdmin() or pl:IsListenServerHost())
end

local function currentPanel()
    local frame = GAMEMODE.PHMainMenu
    if IsValid(frame) and IsValid(frame.settings) then return frame.settings end
end

function GM:RequestServerSettings(panel, values, version, saveMap)
    if not IsValid(panel) or panel ~= currentPanel() or panel.requestID or not self:CanEditServerSettings() then
        return false
    end
    if (values or saveMap) and not version then return false end
    if values and (saveMap or not rules.validate(values)) then return false end

    -- A reply can arrive after closing F1, reopening it, or retrying a timeout.
    local id = ((self.PHSettingsRequestID or 0) + 1) % 4294967296
    self.PHSettingsRequestID = id
    panel.requestID = id
    net.Start(saveMap and "PH_SettingsSaveMap" or values and "PH_SettingsApply" or "PH_SettingsOpen")
    net.WriteUInt(id, 32)
    if values or saveMap then net.WriteUInt(version, 32) end
    if values then
        for _, field in ipairs(rules.fields) do net.WriteUInt(values[field.key], 16) end
    end
    net.SendToServer()
    timer.Simple(5, function()
        if currentPanel() ~= panel or panel.requestID ~= id then return end
        panel.requestID = nil
        panel:SettingsResult(false, "No reply. Reload to check the server settings.")
    end)
    return true
end

net.Receive("PH_SettingsResult", function()
    local id = net.ReadUInt(32)
    local panel = currentPanel()
    if not panel or panel.requestID ~= id or not GAMEMODE:CanEditServerSettings() then return end
    panel.requestID = nil
    local ok, message = net.ReadBool(), net.ReadString()
    local version = net.ReadUInt(32)
    local values = {}
    for _, field in ipairs(rules.fields) do values[field.key] = net.ReadUInt(16) end
    if not rules.validate(values) then
        panel:SettingsResult(false, "Invalid settings received. Reload to try again.")
        return
    end
    panel:SettingsResult(ok, message, values, version)
end)
