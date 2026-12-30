local sprays, ui = GM.PHSprays, GM.PHDerma
local T, findText, fontFor = GM.PHText, GM.PHFindText, GM.PHFont
local design = CreateClientConVar("ph_spray_design", "", true, false)
local tint = CreateClientConVar("ph_spray_color", "255 255 255 255", true, false)
local motion = CreateClientConVar("ph_spray_motion", sprays.Motions[sprays.DefaultMotion], true, false)
local columns, gap = 6, 5
local grid = Material("gui/alpha_grid.png", "nocull")

local function channel(n)
    return math.Clamp(math.floor(tonumber(n) or 255), 0, 255)
end

local function savedColor()
    local saved = GAMEMODE:GetMenuPreference("sprayColor", tint:GetString())
    local r,g,b,a = saved:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$")
    return Color(channel(r), channel(g), channel(b), channel(a))
end

local function label(parent, text, bold, bright)
    local p = vgui.Create("DLabel", parent)
    p:SetText(text)
    if bold then p:SetFont("DermaDefaultBold") end
    if bright then p:SetBright(true) else p:SetDark(true) end
    return p
end

local button, place = ui.Button, ui.Place

local function sizeGallery(f, step, reveal)
    -- Keep the same part of the strip visible on resize and catalog sync.
    -- A newly restored choice might be at the far end of a server pack.
    local offset = f.step and f.bar:GetScroll()/f.step or 0
    if not f.step or reveal then
        offset = f.selection <= columns and 0 or f.selection - math.floor(columns/2)
    end
    f.step = step
    f.bar:SetUp(columns*step-gap, math.max(0,#f.visible*step-gap))
    if #f.visible > columns then
        f.bar:SetScroll(offset*step)
    else
        f.body:OnHScroll(0)
    end
end

local function layout(f, w, h)
    local bw, bh
    if f.frame then
        -- The property sheet sizes its active page after the tab changes.
        if w < 512 or h < 240 then return end
        bw, bh = w, h-64
        place(f.aim, 8, 3, w-16, 18)
        place(f.body, 0, 24, bw, bh)
    else
        f.sw, f.sh = ScrW(), ScrH()
        w, h = math.min(792, f.sw-16), math.min(524, f.sh-144)
        bw, bh = w-16, h-112
        f:SetSize(w, h)
        f:Center()
        place(f.aim, 12, 28, w-24, 17)
        place(f.rules, 12, 45, w-24, 17)
        place(f.body, 8, 68, bw, bh)
    end
    place(f.heading, 8, 2, 166, 20)
    place(f.status, 178, 2, bw-186, 20)
    local th = math.min(112, math.floor((bh-86)*0.36))
    local step = math.floor((bw-16+gap)/columns)
    local width = columns*step-gap
    place(f.strip, 8, 24, width, th)
    place(f.bar, 8, th+26, width, 14)
    sizeGallery(f, step)
    local y, split = th+43, math.floor(bw/2)+4
    local height = bh-y-35
    place(f.name, 8, y, split-16, 22)
    place(f.preview, 8, y+27, split-16, height)
    place(f.colorTitle, split, y, bw-split-126, 22)
    place(f.reset, bw-118, y, 110, 22)
    place(f.mixer, split, y+27, bw-split-8, height)
    -- Preserve the hue, alpha and four numeric controls at 640x480.
    f.mixer:SetPalette(height >= 184)
    local actionX = w-(f.cancel and 228 or 138)
    local motionX = actionX < 480 and 172 or 198
    place(f.remove, 8, h-36, motionX-62, 28)
    place(f.motionLabel, motionX-48, h-36, 46, 28)
    place(f.motionBox, motionX, h-36, math.min(160,actionX-motionX-122), 28)
    place(f.cooldown, actionX-116, h-36, 110, 28)
    place(f.place, actionX, h-36, 130, 28)
    if f.cancel then place(f.cancel, w-92, h-36, 84, 28) end
end

local function current(f)
    return IsValid(f) and GAMEMODE.PHSprayMenu == f
        and (not f.frame or GAMEMODE.PHMainMenu == f.frame)
end

local function missing(index)
    if not index then return T("picker.none_enabled") end
    if index == sprays.Personal then
        return T("picker.set_personal")
    end
    return T("picker.not_on_pc")
end

local function update(f)
    local can, reason, kind = sprays.CanPlace()
    local ready = not f.pending
    f.place:SetEnabled(ready and f.available and f.tint.a > 0 and can)
    if f.active ~= sprays.HasActive then
        f.active = sprays.HasActive
        f.place:SetText(f.active and T("picker.replace_spray") or T("picker.place"))
    end
    f.remove:SetEnabled(ready and sprays.HasActive)
    local timer = kind == "cooldown" and reason or ""
    if f.timerText ~= timer then
        f.timerText = timer
        f.cooldown:SetText(timer)
    end
    local status = f.pending or (f.tint.a == 0 and T("picker.opacity"))
        or (RealTime() < f.untilTime and f.message)
        or (not f.available and missing(f.index))
        or (kind == "cooldown" and "") or reason or T("picker.place_ready")
    if f.feedback ~= status then
        f.feedback = status
        f.status:SetText(status)
        f.status:SetTooltip(status)
    end
end

-- Preserve custom artwork labels and saved keys, including legacy entries.
local function designName(entry)
    if entry.custom then return entry.name end
    return findText("picker.art." .. entry.key) or entry.name
end

local function selectDesign(f, index)
    local entry = sprays.Catalog[index]
    f.index, f.available = index, entry and sprays.Available(index) or false
    local title = entry and designName(entry)
    f.name:SetText(title or T("picker.no_designs"))
    f.name:SetTooltip(title or "")
    update(f)
end

local function bindTile(b, index, entry, position)
    b.index, b.entry, b.position = index, entry, position
    b:SetVisible(entry ~= nil)
    b.available = entry and sprays.Available(index) or false
    if not entry then return end
    b:SetEnabled(b.available)
    local title = designName(entry)
    local caption = title
    if entry.shortName then
        surface.SetFont(fontFor("DermaDefault"))
        if surface.GetTextSize(title) > b:GetWide()-8 then
            caption = findText("picker.brief." .. entry.key) or entry.shortName
        end
    end
    b:SetText(caption)
    local hint = entry.custom and T("picker.custom", title) or title
    b:SetTooltip(b.available and hint or missing(index))
end

-- The native spray can finish downloading or be disabled while this
-- window is open. Its availability is independent of the server catalog.
local function refreshPersonal(f)
    local first = f.tiles[1]
    local visible = first.index == sprays.Personal and first.entry
    if not visible and f.index ~= sprays.Personal then return end
    local available = sprays.Available(sprays.Personal)
    if f.index == sprays.Personal then f.available = available end
    if visible and first.available ~= available then bindTile(first, first.index, first.entry, first.position) end
end

local function outline(w, h)
    surface.SetDrawColor(18, 89, 164)
    surface.DrawOutlinedRect(0, 0, w, h, 2)
end

local function gallery(f)
    f.name = label(f.body, "", true)
    f.preview = vgui.Create("DPanel", f.body)
    function f.preview:Paint(w, h)
        surface.SetDrawColor(210, 210, 210, 255)
        surface.SetMaterial(grid)
        -- The Derma grid clamps at its edges. Tile it within the preview.
        for x = 0, w-1, 256 do
            for y = 0, h-1, 256 do
                local tw, th = math.min(256,w-x), math.min(256,h-y)
                surface.DrawTexturedRectUV(x, y, tw, th, 0, 0, tw/256, th/256)
            end
        end
        if f.available then
            sprays.Draw(f.index, w/2, h/2, math.min(w,h)-12, CurTime(), f.tint, nil, f.motion)
        elseif f.index then
            local text = f.index == sprays.Personal and T("picker.no_personal") or T("picker.missing")
            draw.SimpleText(text, fontFor("DermaDefaultBold"), w/2, h/2, color_black, 1, 1)
        end
    end
    f.colorTitle = label(f.body, T("picker.color"), true)
    f.mixer = ui.Control("DColorMixer", f.body)
    f.mixer:SetAlphaBar(true)
    f.mixer:SetWangs(true)
    f.mixer:SetColor(f.tint)
    function f.mixer:ValueChanged(c)
        if not current(f) then return end
        -- DColorMixer edits its own Color in place. Save a separate snapshot.
        f.tint = Color(channel(c.r), channel(c.g), channel(c.b), channel(c.a))
        local value = ("%d %d %d %d"):format(f.tint.r, f.tint.g, f.tint.b, f.tint.a)
        GAMEMODE:SetMenuPreference("sprayColor", value)
        tint:SetString(value)
        update(f)
    end
    f.reset = button(f.body, T("picker.reset_color"), "arrow_refresh", function()
        if current(f) then f.mixer:SetColor(Color(255,255,255,255)) end
    end)
    f.reset:SetTooltip(T("picker.color_hint"))
    f.heading = label(f.body, "", true)
    f.strip = vgui.Create("Panel", f.body)
    f.bar = vgui.Create("DHScrollBar", f.body)
    f.bar:SetHideButtons(true)
    function f.strip:OnMouseWheeled(delta)
        return f.bar:OnMouseWheeled(delta)
    end
    -- Reuse one row plus an edge tile. Derma clips the two partial tiles
    -- while dragging, and offscreen server materials need no previews.
    function f.body:OnHScroll(offset)
        local scroll = math.floor(-offset+0.5)
        local start = math.floor(scroll/f.step)
        local lead = start*f.step-scroll
        local boundary = f.stock*f.step-scroll
        local heading = #f.visible == 0 and T("common.sprays")
            or boundary <= gap and T("picker.server_designs")
            or boundary >= f.strip:GetWide() and T("picker.stock_designs")
            or T("picker.mixed_designs")
        if heading ~= f.source then
            f.source = heading
            f.heading:SetText(heading)
        end
        for i, b in ipairs(f.tiles) do
            local x, position = lead+(i-1)*f.step, start+i
            local index = f.visible[position]
            local entry = x+f.step > gap and x < f.strip:GetWide() and sprays.Catalog[index] or nil
            local resized = entry and b:GetWide() ~= f.step-gap
            if entry then place(b, x, 0, f.step-gap, f.strip:GetTall()) end
            if resized or b.entry ~= entry or b.index ~= index or b.position ~= position then
                bindTile(b, index, entry, position)
            end
        end
    end
    f.tiles = {}
    for i = 1, columns+1 do
        local b = button(f.strip, "", nil, function(self)
            if not current(f) or not self.available or self.entry ~= sprays.Catalog[self.index]
                or self.entry.disabled then return end
            if self.Depressed and self.pressedEntry ~= self.entry then return end
            local key = self.entry.key
            GAMEMODE:SetMenuPreference("sprayDesign", key)
            design:SetString(key)
            if not f.pending then f.untilTime = 0 end
            f.selection = self.position
            selectDesign(f, self.index)
        end)
        f.tiles[i] = b
        b:SetContentAlignment(2)
        b:SetVisible(false)
        function b:OnDepressed() self.pressedEntry = self.entry end
        function b:PaintOver(w, h)
            if self.available then
                sprays.Draw(self.index, w/2, (h-16)/2, math.min(w,h-16)-10, CurTime(), f.tint, nil, f.motion)
            else
                local text = self.index == sprays.Personal and T("picker.no_spray") or T("picker.missing")
                draw.SimpleText(text, fontFor("DermaDefault"), w/2, (h-16)/2, color_black, 1, 1)
            end
            if self.index == f.index then outline(w, h) end
        end
    end
end

local function motionPicker(f)
    local saved = GAMEMODE:GetMenuPreference("sprayMotion", motion:GetString())
    f.motion = sprays.DefaultMotion
    f.motionLabel = label(f, T("picker.motion"), true, not f.frame)
    f.motionBox = ui.Control("DComboBox", f)
    f.motionBox:SetSortItems(false)
    for index, name in ipairs(sprays.Motions) do
        f.motionBox:AddChoice(T("picker.motion." .. name:lower()))
        if name == saved then f.motion = index end
    end
    f.motionBox:ChooseOptionID(f.motion)
    function f.motionBox:OnSelect(index)
        if not current(f) or not sprays.Motions[index] or f.motion == index then return end
        f.motion = index
        GAMEMODE:SetMenuPreference("sprayMotion", sprays.Motions[index])
        motion:SetString(sprays.Motions[index])
    end
end

local function submit(f, remove)
    if not current(f) or f.pending then return end
    refreshPersonal(f)
    if remove then
        if not sprays.HasActive then return end
    elseif not f.available or f.tint.a == 0 or not sprays.CanPlace() then return update(f) end
    f.removing = remove
    f.pending = remove and T("picker.removing") or T("picker.placing")
    f.untilTime = RealTime()+5
    update(f)
    if remove then sprays.Remove() else sprays.Place(f.index, f.tint, f.motion) end
end

local function build(f)
    GAMEMODE.PHSprayMenu = f
    f.untilTime, f.tint = 0, savedColor()
    if f.frame then
        f.aim = label(f, T("picker.aim"))
    else
        f:SetSkin("Default")
        f:SetScreenLock(true)
        f:SetTitle(T("common.sprays"))
        f:SetIcon("icon16/paintbrush.png")
        f.aim = label(f, T("picker.aim_first"), true, true)
        f.rules = label(f, T("picker.spray_rules"), false, true)
        f.cancel = button(f, T("common.close"), "cross", function() f:Close() end)
    end
    f.body = vgui.Create("DPanel", f)
    gallery(f)
    f.status = label(f.body, "")
    f.status:SetContentAlignment(6)
    f.cooldown = label(f, "", false, not f.frame)
    f.cooldown:SetContentAlignment(6)
    f.remove = button(f, T("picker.remove"), "delete", function() submit(f, true) end)
    motionPicker(f)
    f.place = button(f, T("picker.place"), "paintbrush", function() submit(f, false) end)
    function f:RefreshCatalog()
        if not current(self) then return end
        -- Only the gallery is compacted. Tiles still submit the server's
        -- original indices. A hidden choice stays saved for later.
        local saved = GAMEMODE:GetMenuPreference("sprayDesign", design:GetString())
        local previous = self.selection
        self.visible, self.stock, self.selection = {}, 0, 1
        for i, entry in ipairs(sprays.Catalog) do
            if not entry.disabled then
                self.visible[#self.visible+1] = i
                if i <= sprays.StockCount then self.stock = self.stock+1 end
                if entry.key == saved then self.selection = #self.visible end
            end
        end
        local index = self.visible[self.selection]
        local reveal = self.index ~= index or previous ~= self.selection
        selectDesign(self, index)
        if self.step then sizeGallery(self, self.step, reveal) end
    end
    function f:SprayStatus(action, message)
        if not current(self) or action == 0 then return end
        local pending, removing = self.pending, self.removing
        self.pending, self.removing = nil, nil
        if action == 1 and pending then
            -- A delayed reply should never dismiss a different F1 page.
            if not self.frame or self.frame.tabs:GetActiveTab() == self.tab then self:Close() end
            GAMEMODE.PHSprayConfirmation()
            return
        end
        -- The live clock supersedes a server rejection's frozen countdown.
        if action == 3 and not removing and select(3, sprays.CanPlace()) == "cooldown" then
            self.untilTime = 0
            return update(self)
        end
        if message == "" then
            self.message = action == 2 and T("picker.removed") or T("picker.try_again")
        else
            self.message = message
        end
        self.untilTime = RealTime()+3
        update(self)
    end
    function f:OnClose()
        if GAMEMODE.PHSprayMenu == self then GAMEMODE.PHSprayMenu = nil end
    end
    f.OnRemove = f.OnClose
    local think = f.Think
    function f:Think()
        if think then think(self) end
        if not current(self) then return end
        if GetGlobalBool("InGamemodeVote", false) then self:Close() return end
        if not self.frame and (self.sw ~= ScrW() or self.sh ~= ScrH()) then layout(self) end
        if self.pending and RealTime() >= self.untilTime then
            self:SprayStatus(3, T("picker.no_response"))
            sprays.Request()
        end
        refreshPersonal(self)
        update(self)
    end
    f:RefreshCatalog()
    if f.frame then
        GAMEMODE.PHApplyFonts(f)
        f.PerformLayout = layout
        f:InvalidateLayout()
    else
        layout(f)
        ui.Popup(f)
    end
    sprays.Request()
    return f
end

function GM:AddSpraysTab(frame)
    if frame.joining or not self:FeatureEnabled("sprays") then return end
    -- Keep a single owner for catalog updates and placement replies.
    local picker = self.PHSprayMenu
    if IsValid(picker) and not picker.frame then ui.CloseQuietly(picker) end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.sprays, panel.frame = panel, frame
    panel.tab = tabs:AddSheet(T("common.sprays"), panel, "icon16/paintbrush.png").Tab
    function panel:Close()
        if not current(self) then return end
        self:OnClose()
        -- Disabling sprays rebuilds the F1 pages without closing the menu.
        if GAMEMODE:FeatureEnabled("sprays") then frame:Close() end
    end
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if new == panel.tab and not panel.body and GAMEMODE.PHMainMenu == frame
            and GAMEMODE:FeatureEnabled("sprays") then build(panel) end
    end
end

local function open(self)
    if not self:FeatureEnabled("sprays") or GetGlobalBool("InGamemodeVote", false) then return end
    local frame = self.PHMainMenu
    if IsValid(frame) then
        if not IsValid(frame.sprays) then return end
        frame.tabs:SetActiveTab(frame.sprays.tab)
        ui.Popup(frame, true)
        return frame.sprays
    end
    local picker = self.PHSprayMenu
    if IsValid(picker) and not picker.frame then ui.Popup(picker) return picker end
    return build(vgui.Create("DFrame"))
end

function GM:OpenSprays()
    return self:WhenMenuPreferencesReady(function() return open(self) end)
end
