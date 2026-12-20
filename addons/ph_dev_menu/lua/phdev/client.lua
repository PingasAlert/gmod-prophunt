local D = PHDevMenu
local panel = Color(19, 25, 34)
local inset = Color(29, 38, 51)
local line = Color(54, 67, 84)
local ink = Color(239, 244, 250)
local muted = Color(166, 183, 205)
local mint = Color(100, 228, 192)
local hover = Color(150, 246, 216)
local amber = Color(255, 197, 106)

for name, spec in pairs({Title = {25, 800}, Clock = {28, 800}, Body = {17, 600}, Small = {15, 500}, Key = {14, 800}}) do
    surface.CreateFont("PHDev." .. name, {font = "Roboto", size = spec[1], weight = spec[2], extended = true})
end

local function label(text, font, x, y, color, align)
    draw.SimpleText(text, "PHDev." .. font, x, y, color or ink, align or TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local function create(kind, parent, x, y, w, h)
    local p = vgui.Create(kind, parent)
    p:SetPos(x, y)
    p:SetSize(w, h)
    return p
end

local function button(parent, x, y, w, h, text, action, primary)
    local b = create("DButton", parent, x, y, w, h)
    b:SetText("")
    b.DoClick = action
    b.Paint = function(self, width, height)
        local hot = self:IsHovered()
        local bg = primary and (hot and hover or mint) or (hot and line or inset)
        if not self:IsEnabled() then bg = line end
        draw.RoundedBox(6, 0, 0, width, height, bg)
        label(text, "Body", width / 2, height / 2, not self:IsEnabled() and muted or
            (primary and panel or ink), TEXT_ALIGN_CENTER)
    end
    return b
end


hook.Add("PostDrawTranslucentRenderables", "PHDev.OwnHull", function(depth, sky)
    if not D.showHull or depth or sky then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or ply:Team() ~= TEAM_PROPS then return end
    local mins, maxs
    if ply:Crouching() then mins, maxs = ply:GetHullDuck() else mins, maxs = ply:GetHull() end
    render.DrawWireframeBox(ply:GetPos(), angle_zero, mins, maxs, mint, false)
end)

-- Keep all nine settings and the hull toggle visible at 720p.
local rowHeight = 36
local function makeSlider(parent, y, f, model)
    local row = create("DPanel", parent, 0, y, 0, rowHeight)
    local center = math.floor(rowHeight / 2)
    local suffix = f.unit and f.unit ~= "" and " " .. f.unit or ""
    row.Paint = function(_, width)
        local changed = model.draft[f.key] ~= model.saved[f.key]
        label(f.label, "Body", 2, center, changed and mint or ink)
        local value = model.draft[f.key]
        local text = f.key == "autoTaunt" and value == 0 and "Off" or value .. suffix
        label(text, "Body", width - 66, center, ink, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(line)
        surface.DrawRect(0, rowHeight - 1, width, 1)
    end
    local function set(value)
        model.draft[f.key] = math.Clamp(math.Round(value), f.min, f.max)
        model.note = ""
    end
    local minus = button(row, 0, 0, 30, 30, "-", function() set(model.draft[f.key] - 1) end)
    local plus = button(row, 0, 0, 30, 30, "+", function() set(model.draft[f.key] + 1) end)
    local bar = create("DPanel", row, 179, 0, 0, rowHeight)
    bar:SetMouseInputEnabled(true)
    bar:SetCursor("hand")
    local function slide(self)
        local x = self:CursorPos()
        set(f.min + (x - 8) / (self:GetWide() - 16) * (f.max - f.min))
    end
    bar.OnMousePressed = function(self, key)
        if key ~= MOUSE_LEFT then return end
        self.drag = true
        self:MouseCapture(true)
        slide(self)
    end
    bar.OnCursorMoved = function(self) if self.drag then slide(self) end end
    bar.OnMouseReleased = function(self)
        self.drag = false
        self:MouseCapture(false)
    end
    bar.Paint = function(self, width)
        local pos = 8 + (width - 16) * (model.draft[f.key] - f.min) / (f.max - f.min)
        draw.RoundedBox(2, 8, center - 2, width - 16, 4, line)
        draw.RoundedBox(2, 8, center - 2, math.max(1, pos - 8), 4, mint)
        draw.RoundedBox(7, pos - 7, center - 7, 14, 14, self.drag and hover or ink)
    end
    return function(width)
        -- A resize can move the pointer independently of the player's drag.
        if bar.drag then bar:OnMouseReleased() end
        row:SetWide(width)
        bar:SetWide(width - 326)
        minus:SetPos(width - 132, center - 15)
        plus:SetPos(width - 30, center - 15)
    end
end

local function clockChange(add)
    net.Start("PHDev.Clock")
    net.WriteUInt(GetGlobalInt("RoundNumber", 0), 16)
    net.WriteBool(add)
    net.SendToServer()
end

local function show(model)
    if IsValid(D.frame) then D.frame:Remove() end
    local frame = vgui.Create("DFrame")
    D.frame = frame
    -- Display order is independent of the wire format.
    local sections = {
        { title = "LIVE", note = "Takes effect on Apply", keys = {"penalty", "reward", "taunt", "autoTaunt"} },
        { title = "HUNTER LOADOUT", note = "Starting next round", keys = {"hunterHealth", "hunterGrenades"} },
        { title = "ROUND TIMING", note = "Starting with the next round or break", keys = {"duration", "hide", "pause"} }
    }
    local headerHeight, y = 32, 0
    for _, section in ipairs(sections) do
        section.y = y
        y = y + headerHeight + #section.keys * rowHeight
    end
    local hullTop = y + 10
    local bodyHeight = hullTop + 46 + 10
    local fullHeight = bodyHeight + 205
    frame:SetTitle("")
    frame:ShowCloseButton(false)
    frame:SetScreenLock(true)
    frame.Paint = function(_, width, height)
        draw.RoundedBox(12, 0, 0, width, height, panel)
        label("Prop Hunt", "Title", 22, 26)
        label("Developer menu", "Body", 153, 27, muted)
        label("LAN ONLY", "Key", width - 68, 26, mint, TEXT_ALIGN_RIGHT)
        surface.SetDrawColor(line)
        surface.DrawRect(0, height - 69, width, 1)
    end
    local close = button(frame, 0, 0, 30, 30, "×", function() frame:Close() end)
    local card = create("DPanel", frame, 20, 55, 0, 67)
    card.Paint = function(_, width, height)
        local active = GetGlobalBool("InRound", false)
        local now, start = CurTime(), GetGlobalFloat("RoundStartTime", 0)
        -- Fretta's HUD counts down to the start first, then floors the time left.
        local deadline = start > now and start or GetGlobalFloat("RoundEndTime", 0)
        local left = math.max(0, math.floor(deadline - now))
        local hidden = start + (HUNTER_BLINDLOCK_TIME or 0) > now
        local phase = active and (start > now and "STARTING" or hidden and "HIDING" or "HUNTING") or "WAITING"
        draw.RoundedBox(8, 0, 0, width, height, inset)
        label(active and string.format("%02d:%02d", math.floor(left / 60), left % 60) or "--:--", "Clock", 16, 34)
        label("ROUND " .. GetGlobalInt("RoundNumber", 0) .. "   /   " .. phase, "Key", 116, 22, mint)
        label(string.sub(game.GetMap(), 1, 26), "Small", 116, 44, muted)
    end
    local minus = button(card, 0, 0, 80, 35, "-30 s", function() clockChange(false) end)
    local plus = button(card, 0, 0, 84, 35, "+30 s", function() clockChange(true) end)
    for _, b in ipairs({minus, plus}) do
        b:SetTooltip("Changes the current round immediately")
        b.Think = function(self)
            self:SetEnabled(GetGlobalBool("InRound", false) and GetGlobalFloat("RoundStartTime", 0) <= CurTime()
                and GetGlobalFloat("RoundEndTime", 0) > CurTime())
        end
    end

    local scroll = create("DScrollPanel", frame, 20, 130, 0, 0)
    local body = create("DPanel", scroll:GetCanvas(), 0, 0, 0, bodyHeight)
    body.Paint = function()
        for _, section in ipairs(sections) do
            label(section.title, "Key", 2, section.y + headerHeight / 2, mint)
            label(section.note, "Small", 151, section.y + headerHeight / 2, muted)
        end
    end
    local fields, sliders = {}, {}
    for _, f in ipairs(D.fields) do fields[f.key] = f end
    for _, section in ipairs(sections) do
        for i, key in ipairs(section.keys) do
            sliders[#sliders+1] = makeSlider(body, section.y + headerHeight + (i - 1) * rowHeight, fields[key], model)
        end
    end

    local hull = create("DButton", body, 0, hullTop, 0, 46)
    hull:SetText("")
    hull.DoClick = function() D.showHull = not D.showHull end
    hull.Paint = function(self, width)
        label("Show my prop's movement bounds", "Body", 2, 15)
        label("Local preview stays on when you close this menu.", "Small", 2, 35, muted)
        draw.RoundedBox(11, width - 48, 11, 46, 24, D.showHull and mint or line)
        draw.RoundedBox(9, width - (D.showHull and 29 or 45), 14, 18, 18, D.showHull and panel or ink)
    end

    local footer = create("Panel", frame, 0, 0, 0, 68)
    local status = create("DLabel", footer, 2, 4, 0, 60)
    status:SetFont("PHDev.Small")
    status:SetContentAlignment(4)
    status:SetWrap(true)
    local function stage(source)
        model.draft = table.Copy(source)
        model.note = ""
    end
    local defaults = button(footer, 0, 0, 95, 36, "Defaults", function() stage(model.initial) end)
    local revert = button(footer, 0, 0, 83, 36, "Revert", function() stage(model.saved) end)
    local apply = button(footer, 0, 0, 126, 36, "Apply", function()
        if not D.valid(model.draft) then return end
        net.Start("PHDev.Apply")
        net.WriteUInt(model.version, 32)
        D.write(model.draft)
        net.SendToServer()
        model.pending = RealTime() + 2
        model.note = "Saving..."
    end, true)
    apply.Think = function(self)
        if model.pending and model.pending < RealTime() then
            model.pending = nil
            model.note = "No response. Reopen the menu."
        end
        local changed = false
        for _, f in ipairs(D.fields) do
            if model.draft[f.key] ~= model.saved[f.key] then changed = true break end
        end
        local valid = D.valid(model.draft)
        self:SetEnabled(not model.pending and changed and valid)
        local text = model.note ~= "" and model.note or "Apply changes this map only"
        if not valid then text = "Leave 5 s to hunt after hiding." end
        if status:GetText() ~= text then
            status:SetText(text)
            status:SetTextColor(valid and muted or amber)
        end
    end

    -- Keep the same controls and draft, including any Apply awaiting a reply.
    function frame:FitScreen()
        -- Release native drags before moving the window or hiding the scrollbar.
        if self.Dragging then self:OnMouseReleased() end
        local scrollbar = scroll:GetVBar()
        if scrollbar.Dragging then scrollbar:OnMouseReleased() end
        local w, h = math.min(704, ScrW() - 24), math.min(fullHeight, ScrH() - 24)
        self:SetSize(w, h)
        self:SetPos(math.floor((ScrW() - w) / 2), math.floor((ScrH() - h) / 2))
        close:SetPos(w - 49, 11)
        card:SetWide(w - 40)
        minus:SetPos(w - 228, 16)
        plus:SetPos(w - 140, 16)
        scroll:SetSize(w - 40, h - 205)
        local width = w - (h < fullHeight and 61 or 40)
        body:SetWide(width)
        for _, resize in ipairs(sliders) do resize(width) end
        hull:SetWide(width)
        footer:SetPos(20, h - 69)
        footer:SetWide(w - 40)
        status:SetWide(w - 370)
        defaults:SetPos(w - 360, 16)
        revert:SetPos(w - 257, 16)
        apply:SetPos(w - 166, 16)
    end
    frame:FitScreen()
    frame:MakePopup()
end

hook.Add("OnScreenSizeChanged", "PHDev.Resize", function()
    if IsValid(D.frame) and D.frame.FitScreen then D.frame:FitScreen() end
end)

local function readState(bits)
    -- Version, two complete settings arrays and at least the note terminator.
    if #D.fields ~= D.stateFieldCount or bits < 32 + 32 * #D.fields + 8 then return end
    local version = net.ReadUInt(32)
    local saved = D.read()
    local initial = D.read()
    if not D.valid(saved) or not D.valid(initial) then return end
    return { version = version, saved = saved, draft = table.Copy(saved), initial = initial, note = net.ReadString() }
end

net.Receive("PHDev.Open4", function(bits)
    local m = readState(bits)
    if not m then return end
    D.model = m
    show(m)
end)
net.Receive("PHDev.Result4", function(bits)
    local m = readState(bits)
    if not m or not IsValid(D.frame) then return end
    D.model.pending = nil
    for k, v in pairs(m) do D.model[k] = v end
end)
net.Receive("PHDev.Close", function()
    if IsValid(D.frame) then D.frame:Remove() end
    D.showHull = false
end)
