-- Shared by the team picker and the client menus. Keep layout in the caller.
local ui = {}
GM.PHDerma = ui

-- Local feedback only. A selection can also close a window and open the next
-- one in the same frame. Let the first, most specific cue play on its own.
local cues = {
    open = "garrysmod/ui_click.wav",
    close = "garrysmod/ui_return.wav",
    click = "ui/buttonclickrelease.wav",
    select = "buttons/button14.wav",
    team = "buttons/lightswitch2.wav"
}
local lastFrame
function ui.Sound(event)
    if ui.MenuSounds and not ui.MenuSounds:GetBool() then return end
    if not surface or not surface.PlaySound then return end
    local frame = FrameNumber()
    if lastFrame == frame then return end
    lastFrame = frame
    surface.PlaySound(cues[event])
end

-- Wire the instance once. The ballot reuses its frame after minimization.
function ui.Popup(frame, silent)
    if frame.PHOpened == nil then
        local onClose = frame.OnClose
        function frame:OnClose()
            if self.PHOpened then ui.Sound("close") end
            self.PHOpened = false
            if onClose then return onClose(self) end
        end
    end
    frame:MakePopup()
    if not frame.PHOpened and not silent then ui.Sound("open") end
    frame.PHOpened = true
end

function ui.CloseQuietly(frame)
    frame.PHOpened = false
    frame:Close()
end

local function click()
    ui.Sound("click")
end

-- Bind only the arrow buttons. Typing, scrolling and dragging a value
-- should not click for every intermediate number.
local function numberButtons(input)
    if not input then return end
    if input.Up then input.Up.DoClickInternal = click end
    if input.Down then input.Down.DoClickInternal = click end
end

-- Derma calls DoClickInternal on a completed left click. Changes from
-- restored preferences, network updates and layout passes stay silent.
function ui.Control(class, parent)
    local panel = vgui.Create(class, parent)
    if class == "DPropertySheet" then
        local addSheet = panel.AddSheet
        function panel:AddSheet(...)
            local sheet = addSheet(self, ...)
            if sheet then
                function sheet.Tab:DoClickInternal()
                    if panel:GetActiveTab() ~= self then click() end
                end
            end
            return sheet
        end
    elseif class == "DListView" then
        local addColumn, onClickLine = panel.AddColumn, panel.OnClickLine
        function panel:AddColumn(...)
            local column = addColumn(self, ...)
            if column and column.Header and self:GetSortable() then column.Header.DoClickInternal = click end
            return column
        end
        function panel:OnClickLine(line, pressed)
            -- Dragging across rows also calls OnClickLine without a press.
            if pressed then click() end
            return onClickLine(self, line, pressed)
        end
    elseif class == "DCheckBoxLabel" then
        if panel.Button then panel.Button.DoClickInternal = click end
        if panel.Label then panel.Label.DoClickInternal = click end
    elseif class == "DNumberWang" then
        numberButtons(panel)
    elseif class == "DColorMixer" then
        numberButtons(panel.txtR)
        numberButtons(panel.txtG)
        numberButtons(panel.txtB)
        numberButtons(panel.txtA)
    else
        panel.DoClickInternal = click
        if class == "DComboBox" then
            local choose = panel.ChooseOption
            function panel:ChooseOption(...)
                if IsValid(self.Menu) then click() end
                return choose(self, ...)
            end
        end
    end
    return panel
end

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
    function button:DoClick(...)
        local quiet = button.PHQuiet
        action(self, ...)
        -- Window transitions and custom selection sounds take precedence.
        if not quiet then click() end
    end
    return button
end

function ui.ButtonWithTip(parent, text, icon, tip, action)
    local button = ui.Button(parent, text, icon, action)
    button:SetTooltip(tip)
    return button
end
