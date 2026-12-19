-- Adapted from the project's custom Prop Selector. Model IDs and the number
-- of changes left come from the server. A card never sends a model path.
local replaceEnabled = false
local resetEnabled = false
local bind = CreateClientConVar("ph_propselector_p_bind", "1", true, false)
local selector, details
local nextRequest = 0
local ink = Color(32, 35, 39)
local paper = Color(238, 238, 238)

surface.CreateFont("PH_SelectorTitle", {font="Trebuchet MS", size=26, weight=800})
surface.CreateFont("PH_SelectorCard", {font="Trebuchet MS", size=15, weight=700})

local function canOpen()
    local pl = LocalPlayer()
    return IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
end

local function send(action, id)
    net.Start(action)
    if id then net.WriteUInt(id, 16) end
    net.SendToServer()
    surface.PlaySound("buttons/button14.wav")
    if IsValid(selector) then selector:Close() end
end

-- Snap a released window to the original 24-pixel grid. If the two windows
-- meet on an edge, carry the other window along when dragging.
local function position(frame, x, y)
    frame:SetPos(math.Clamp(x, 0, math.max(0, ScrW() - frame:GetWide())),
                 math.Clamp(y, 0, math.max(0, ScrH() - frame:GetTall())))
end

local function snap(frame)
    local x, y = frame:GetPos()
    local w, h = frame:GetSize()
    local other = frame == selector and details or selector
    if IsValid(other) and other ~= frame then
        local ox, oy = other:GetPos()
        local ow, oh = other:GetSize()
        frame.link, other.link = nil, nil
        if y < oy+oh and oy < y+h and math.abs(x+w-ox) <= 14 then
            x = ox-w
        elseif y < oy+oh and oy < y+h and math.abs(ox+ow-x) <= 14 then
            x = ox+ow
        elseif x < ox+ow and ox < x+w and math.abs(y+h-oy) <= 14 then
            y = oy-h
        elseif x < ox+ow and ox < x+w and math.abs(oy+oh-y) <= 14 then
            y = oy+oh
        else
            other = nil
        end
        if other then
            frame.link, other.link = other, frame
            position(frame, x, y)
            return
        end
    end
    position(frame, math.Round(x/24)*24, math.Round(y/24)*24)
end

local function window(title, w, h, minW, minH)
    local frame = vgui.Create("DFrame")
    frame:SetTitle(title)
    frame:SetSize(math.min(w, ScrW()-16), math.min(h, ScrH()-16))
    frame:SetMinWidth(math.min(minW, frame:GetWide()))
    frame:SetMinHeight(math.min(minH, frame:GetTall()))
    frame:SetSizable(true)
    frame:SetScreenLock(true)
    frame:Center()
    frame:MakePopup()
    local think, released = frame.Think, frame.OnMouseReleased
    function frame:Think()
        local x, y = self:GetPos()
        think(self)
        if self.Dragging and IsValid(self.link) then
            local ox, oy = self.link:GetPos()
            local nx, ny = self:GetPos()
            position(self.link, ox+nx-x, oy+ny-y)
        end
    end
    function frame:OnMouseReleased(key)
        released(self, key)
        snap(self)
    end
    return frame
end

local function showInfo(data)
    if IsValid(details) then details:Close() end
    details = window("Prop details", 420, 290, 320, 220)
    details.OnClose = function() details = nil end
    surface.PlaySound("buttons/button15.wav")

    local panel = vgui.Create("DPanel", details)
    panel:Dock(FILL)
    panel:DockMargin(10, 8, 10, 10)
    local scroll = vgui.Create("DScrollPanel", panel)
    scroll:Dock(FILL)
    scroll:DockMargin(12, 10, 12, 10)
    local function label(value, font)
        local text = vgui.Create("DLabel", scroll)
        text:Dock(TOP)
        text:DockMargin(0, 0, 6, 8)
        text:SetFont(font)
        text:SetTextColor(ink)
        text:SetWrap(true)
        text:SetAutoStretchVertical(true)
        text:SetText(value)
    end
    label(data.name, "PH_SelectorTitle")
    label("Max health  " .. data.health .. " HP\nWeight  " .. data.weight ..
          "\nMaterial  " .. data.material, "PH_SelectorCard")
    label(data.lore, "DermaDefault")
    label(data.model, "DermaDefault")
end

local function fitName(name, width)
    surface.SetFont("PH_SelectorCard")
    if surface.GetTextSize(name) <= width then return name end
    for i = #name-1, 1, -1 do
        local shortened = name:sub(1, i) .. "..."
        if surface.GetTextSize(shortened) <= width then return shortened end
    end
    return "..."
end

local function createCard(grid)
    local card = vgui.Create("DButton", grid)
    card:SetText("")
    local preview = vgui.Create("DModelPanel", card)
    preview:Dock(FILL)
    preview:DockMargin(8, 8, 8, 70)
    preview:SetMouseInputEnabled(false)
    preview:SetFOV(34)

    function preview:LayoutEntity(ent)
        local angle = Angle(0, RealTime()*25 % 360, 0)
        ent:SetAngles(angle)
        -- Keep models with an off-center origin on the turntable.
        local center = Vector(self.center.x, self.center.y, self.center.z)
        center:Rotate(angle)
        ent:SetPos(-center)
    end

    function card:Bind(data, width)
        if self.data ~= data then
            self:SetTooltip(data.name)
            preview:SetModel(data.model)
            local ent = preview:GetEntity()
            if IsValid(ent) then
                local low, high = ent:GetRenderBounds()
                preview.center = (low + high) * 0.5
                local distance = math.max(6, (high-low):Length()*0.5) * 2.8
                preview:SetLookAt(vector_origin)
                preview:SetCamPos(Vector(distance, distance, distance*0.45))
            end
        end
        if self.data ~= data or self.width ~= width then
            self.data, self.width = data, width
            local mapName = data.name:match("^Map Prop:%s*(.+)$")
            self.prefix = mapName and "Map Prop" or nil
            self.caption = fitName(mapName or data.name, width-24)
            self.hp = data.health .. " HP"
        end
    end

    function card:Paint(w, h)
        surface.SetDrawColor(paper)
        surface.DrawRect(0, 0, w, h)
        if self:IsHovered() then surface.SetDrawColor(90, 150, 220)
        else surface.SetDrawColor(140, 140, 140) end
        surface.DrawOutlinedRect(0, 0, w, h)
        surface.SetDrawColor(200, 200, 200)
        surface.DrawRect(8, h-66, w-16, 58)
        surface.SetDrawColor(105, 105, 105)
        surface.DrawOutlinedRect(8, h-66, w-16, 58)
        local function line(text, y)
            draw.SimpleText(text, "PH_SelectorCard", w/2, y, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        if self.prefix then line(self.prefix, h-53) end
        line(self.caption, self.prefix and h-37 or h-46)
        line(self.hp, self.prefix and h-21 or h-28)
    end

    function card:DoClick()
        if grid.canChoose then send("PH_SelectorChoose", self.data.id)
        else showInfo(self.data) end
    end
    function card:DoRightClick() showInfo(self.data) end
    return card
end

-- Keep only enough DModelPanels for the visible rows. Reuse their slots
-- as rows scroll off screen, even when the catalogue has hundreds of items.
local function catalogue(frame, models, usesLeft)
    local search = vgui.Create("DTextEntry", frame)
    frame.search = search
    search:Dock(TOP)
    search:DockMargin(14, 0, 14, 8)
    search:SetTall(28)
    search:SetPlaceholderText("Search by name, material or model path")
    search:SetUpdateOnType(true)

    local scroll = vgui.Create("DScrollPanel", frame)
    scroll:Dock(FILL)
    scroll:DockMargin(14, 0, 14, 14)
    local grid = vgui.Create("Panel", scroll)
    grid:Dock(TOP)
    grid.canChoose = usesLeft > 0
    local cards, filtered = {}, models
    local stride = 206
    local lastW, lastH, lastRow
    local empty = vgui.Create("DLabel", grid)
    empty:Dock(TOP)
    empty:SetTall(42)
    empty:SetContentAlignment(5)

    function grid:Think()
        local w, h = self:GetWide(), scroll:GetTall()
        local row = math.floor(scroll:GetVBar():GetScroll() / stride)
        if w < 1 or h < 1 or (w == lastW and h == lastH and row == lastRow) then return end
        lastW, lastH, lastRow = w, h, row

        local columns = math.Clamp(math.floor((w+8)/144), 1, 8)
        local width = math.floor((w+8)/columns)-8
        local rows = math.ceil(#filtered / columns)
        self:SetTall(math.max(42, rows * stride - 8))
        empty:SetVisible(#filtered == 0)
        empty:SetText(#models == 0 and "No eligible props available" or "No matching props")
        local slots = (math.ceil(h / stride)+1) * columns
        local first = row * columns + 1
        local last = math.min(#filtered, first + slots - 1)
        for i, card in ipairs(cards) do
            if card.index < first or card.index > last or (card.index-1) % slots + 1 ~= i then
                card:SetVisible(false)
            end
        end
        for i = first, last do
            local slot = (i-1) % slots + 1
            local card = cards[slot] or createCard(self)
            cards[slot], card.index = card, i
            card:SetSize(width, stride-8)
            card:SetPos(((i-1)%columns)*(width+8), math.floor((i-1)/columns)*stride)
            card:Bind(filtered[i], width)
            card:SetVisible(true)
        end
    end

    function search:OnChange()
        local needle = self:GetText():lower():match("^%s*(.-)%s*$")
        filtered = {}
        for _, item in ipairs(models) do
            local haystack = (item.name .. " " .. item.material .. " " .. item.model):lower()
            if haystack:find(needle, 1, true) then filtered[#filtered+1] = item end
        end
        scroll:GetVBar():SetScroll(0)
        lastRow = nil
        grid:Think()
    end
end

local function open(usesLeft, models)
    if IsValid(selector) then selector:Close() end
    selector = window("Prop Selector", 780, 700, 420, 400)
    function selector:OnClose()
        if IsValid(details) then details:Close() end
        selector = nil
        surface.PlaySound("garrysmod/ui_return.wav")
    end
    surface.PlaySound("garrysmod/ui_click.wav")
    local header = vgui.Create("DPanel", selector)
    header:Dock(TOP)
    header:DockMargin(14, 10, 14, 8)
    header:SetTall(66)

    local title = vgui.Create("DLabel", header)
    title:Dock(TOP)
    title:DockMargin(12, 6, 12, 0)
    title:SetTall(30)
    title:SetFont("PH_SelectorTitle")
    title:SetTextColor(ink)
    title:SetText("Prop Selector")
    local status = vgui.Create("DLabel", header)
    status:Dock(TOP)
    status:DockMargin(12, 0, 12, 0)
    status:SetTall(22)
    status:SetTextColor(ink)
    status:SetText(usesLeft .. (usesLeft == 1 and " change" or " changes") .. " left    Right-click for details")
    local toggle = vgui.Create("DCheckBoxLabel", header)
    toggle:SetText("P shortcut")
    toggle:SetTextColor(ink)
    toggle:SetConVar("ph_propselector_p_bind")
    toggle:SizeToContents()
    function header:PerformLayout(w)
        toggle:SetPos(w-toggle:GetWide()-12, 13)
    end

    if replaceEnabled or resetEnabled then
        local row = vgui.Create("Panel", selector)
        row:Dock(TOP)
        row:DockMargin(14, 0, 14, 8)
        row:SetTall(36)
        local function action(label, tooltip, message)
            local button = vgui.Create("DButton", row)
            button:SetText(label)
            button:SetTooltip(tooltip)
            button:SetEnabled(usesLeft > 0)
            button.DoClick = function() send(message) end
            return button
        end
        local replace, reset
        if replaceEnabled then
            replace = action("Replace Looked-At Prop", "Take the place of the prop in your sights.", "PH_SelectorReplace")
        end
        if resetEnabled then
            reset = action("Reset to Default (Kleiner)", "Return to the default player model.", "PH_SelectorReset")
        end
        function row:PerformLayout(w, h)
            local width = replace and reset and math.floor((w-8)/2) or w
            if replace then replace:SetSize(width,h) end
            if reset then reset:SetPos(w-width,0) reset:SetSize(width,h) end
        end
    end
    catalogue(selector, models, usesLeft)
end

net.Receive("PH_SelectorOpen", function()
    if not canOpen() then return end
    local usesLeft = net.ReadUInt(8)
    local length = net.ReadUInt(16)
    local content = util.Decompress(net.ReadData(length))
    local models = content and util.JSONToTable(content)
    if type(models) == "table" then open(usesLeft, models) end
end)

local function toggleMenu()
    if IsValid(selector) then selector:Close() return end
    if not canOpen() or CurTime() < nextRequest then return end
    nextRequest = CurTime() + 0.5
    net.Start("PH_SelectorRequest")
    net.SendToServer()
end
concommand.Add("ph_propselector_menu", toggleMenu)

local wasDown = false
hook.Add("Think", "PH_SelectorKey", function()
    local down = input.IsKeyDown(KEY_P)
    local pressed = down and not wasDown
    wasDown = down
    if IsValid(selector) and not canOpen() then selector:Close() return end
    if not pressed or not bind:GetBool() or gui.IsGameUIVisible() then return end
    if chat.IsOpen and chat.IsOpen() then return end
    local focus = vgui.GetKeyboardFocus()
    if IsValid(focus) then
        if IsValid(selector) and focus == selector.search then return end
        local class = focus:GetClassName()
        if class == "TextEntry" or class == "DTextEntry" then return end
    end
    if not IsValid(selector) and vgui.CursorVisible() then return end
    toggleMenu()
end)
