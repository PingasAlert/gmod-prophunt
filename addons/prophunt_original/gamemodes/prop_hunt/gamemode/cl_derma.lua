-- Shared by the team picker and the client menus. Keep layout in the caller.
local ui = {}
GM.PHDerma = ui

function ui.Place(panel, x, y, w, h)
    panel:SetPos(x, y)
    panel:SetSize(w, h)
end

function ui.Label(parent, text, font)
    local label = vgui.Create("DLabel", parent)
    label:SetDark(true)
    if font then label:SetFont(font) end
    label:SetText(text)
    return label
end

function ui.DefaultLabel(parent, text, bold)
    return ui.Label(parent, text, bold and "DermaDefaultBold" or "DermaDefault")
end

function ui.Button(parent, text, icon, action)
    local button = vgui.Create("DButton", parent)
    button:SetText(text)
    if icon then button:SetIcon("icon16/" .. icon .. ".png") end
    button.DoClick = action
    return button
end

function ui.ButtonWithTip(parent, text, icon, tip, action)
    local button = ui.Button(parent, text, icon, action)
    button:SetTooltip(tip)
    return button
end
