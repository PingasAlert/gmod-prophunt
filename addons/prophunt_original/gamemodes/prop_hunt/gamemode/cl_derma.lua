-- Shared by the team picker and the client menus. Keep layout in the caller.
local ui = {}
GM.PHDerma = ui
local applyFonts = GM.PHApplyFonts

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
        applyFonts(frame)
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
        -- Some lists are populated after the popup, e.g. a catalog reply.
        local addColumn, addLine, onClickLine = panel.AddColumn, panel.AddLine, panel.OnClickLine
        function panel:AddColumn(...)
            local column = addColumn(self, ...)
            if column then applyFonts(column) end
            if column and column.Header and self:GetSortable() then column.Header.DoClickInternal = click end
            return column
        end
        function panel:AddLine(...)
            local line = addLine(self, ...)
            applyFonts(line)
            return line
        end
        function panel:OnClickLine(line, pressed)
            -- Dragging across rows also calls OnClickLine without a press.
            if pressed then click() end
            return onClickLine(self, line, pressed)
        end
    elseif class == "DCheckBoxLabel" then
        applyFonts(panel)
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
        applyFonts(panel)
        panel.DoClickInternal = click
        if class == "DComboBox" then
            function panel:OnMenuOpened(menu) applyFonts(menu) end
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
    applyFonts(label)
    label:SetText(text)
    return label
end

function ui.DefaultLabel(parent, text, bold)
    return ui.Label(parent, text, bold and "DermaDefaultBold" or "DermaDefault")
end

-- Right-to-left strings are already in visual order. The first words are on the
-- right, so fill each row from the end without reversing mixed runs like 100 HP.
local isRTL = GM.PHIsRTL
local function wrapRTL(line, width)
    if not isRTL(line) or surface.GetTextSize(line) <= width then return line end
    local words, latin = {}, false
    for word in line:gmatch("%S+") do
        local ltr = not isRTL(word)
        if latin and ltr then
            words[#words] = words[#words] .. " " .. word
        else
            words[#words+1] = word
        end
        latin = ltr
    end
    local rows, row = {}, words[#words]
    for i = #words-1, 1, -1 do
        local nextRow = words[i] .. " " .. row
        if surface.GetTextSize(nextRow) > width then
            rows[#rows+1], row = row, words[i]
        else
            row = nextRow
        end
    end
    rows[#rows+1] = row
    -- Derma aligns a multiline label as one block. Pad its shorter lines
    -- to the same right edge, leaving the original text intact for GetText.
    local space = surface.GetTextSize(" ")
    if space > 0 then
        for i, text in ipairs(rows) do
            local gap = math.max(0, width - surface.GetTextSize(text))
            rows[i] = string.rep(" ", math.floor(gap / space)) .. text
        end
    end
    return table.concat(rows, "\n")
end

function ui.WrapLabel(label, fixedHeight)
    label:SetWrap(true)
    if not fixedHeight then label:SetAutoStretchVertical(true) end
    local getText, setText, layout = label.GetText, label.SetText, label.PerformLayout
    local original, width, font
    -- Keep layout-only line breaks out of GetText and reflow from the full
    -- source when the panel is resized or the shortcut feedback changes.
    function label:GetText()
        return original or getText(self)
    end
    function label:SetText(text)
        if isRTL(text) then
            original, width = text, nil
            self:SetWrap(false)
            if not fixedHeight then self:SetAutoStretchVertical(false) end
            self:SetContentAlignment(6)
            self:InvalidateLayout()
        elseif original then
            original = nil
            self:SetWrap(true)
            if not fixedHeight then self:SetAutoStretchVertical(true) end
            self:SetContentAlignment(4)
        end
        setText(self, text)
    end
    function label:PerformLayout(w, h)
        if original and w > 0 and (width ~= w or font ~= self:GetFont()) then
            width, font = w, self:GetFont()
            surface.SetFont(font)
            local wrapped = original:gsub("[^\n]+", function(line)
                return wrapRTL(line, w-2)
            end)
            setText(self, wrapped)
            -- Without native wrapping DLabel sizes itself for one row,
            -- even when the text contains explicit line breaks.
            if not fixedHeight then
                local _, breaks = wrapped:gsub("\n", "")
                local _, lineHeight = surface.GetTextSize("Ag")
                self:SetTall((breaks + 1) * lineHeight + 2)
            end
        end
        if layout then return layout(self, w, h) end
    end
    local initial = getText(label)
    if isRTL(initial) then label:SetText(initial) end
end

function ui.Button(parent, text, icon, action)
    local button = vgui.Create("DButton", parent)
    applyFonts(button)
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
