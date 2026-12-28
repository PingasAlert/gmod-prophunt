local sprays = GM.PHSprays
local design = CreateClientConVar("ph_spray_design", "", true, false)
local tint = CreateClientConVar("ph_spray_color", "255 255 255 255", true, false)
local motion = CreateClientConVar("ph_spray_motion", sprays.Motions[sprays.DefaultMotion], true, false)
local perPage = 6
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

local function button(parent, text, icon, click)
    local p = vgui.Create("DButton", parent)
    p:SetText(text)
    if icon then p:SetIcon("icon16/" .. icon .. ".png") end
    p.DoClick = click
    return p
end

local function place(p, x, y, w, h)
    p:SetPos(x, y)
    p:SetSize(w, h)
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
    place(f.heading, 8, 5, 172, 22)
    place(f.status, 184, 5, bw-262, 22)
    place(f.prev, bw-68, 5, 28, 22)
    place(f.next, bw-36, 5, 28, 22)
    local th = math.min(116, math.floor((bh-75)*0.37))
    local step = (bw-11)/perPage
    for i, b in ipairs(f.tiles) do
        local x = math.floor((i-1)*step)
        place(b, 8+x, 32, math.floor(i*step)-x-5, th)
    end
    local y, split = th+38, math.floor(bw/2)+4
    local height = bh-y-35
    place(f.name, 8, y, split-16, 22)
    place(f.preview, 8, y+27, split-16, height)
    place(f.colorTitle, split, y, bw-split-126, 22)
    place(f.reset, bw-118, y, 110, 22)
    place(f.mixer, split, y+27, bw-split-8, height)
    -- Preserve the hue, alpha and four numeric controls at 640x480.
    f.mixer:SetPalette(height >= 184)
    place(f.remove, 8, h-36, 128, 28)
    place(f.motionLabel, 148, h-36, 48, 28)
    place(f.motionBox, 198, h-36, 160, 28)
    place(f.place, w-(f.cancel and 228 or 138), h-36, 130, 28)
    if f.cancel then place(f.cancel, w-92, h-36, 84, 28) end
end

local function current(f)
    return IsValid(f) and GAMEMODE.PHSprayMenu == f
        and (not f.frame or GAMEMODE.PHMainMenu == f.frame)
end

local function missing(index)
    if index == sprays.Personal then
        return "Set your spray in Options > Multiplayer or choose another design."
    end
    return "This design isn't installed on your computer."
end

local function update(f)
    local can, reason = sprays.CanPlace()
    local ready = not f.pending
    f.place:SetEnabled(ready and f.available and f.tint.a > 0 and can)
    if f.active ~= sprays.HasActive then
        f.active = sprays.HasActive
        f.place:SetText(f.active and "Replace spray" or "Place spray")
    end
    f.remove:SetEnabled(ready and sprays.HasActive)
    local status = f.pending or (f.tint.a == 0 and "Raise opacity above zero to place your spray.")
        or (RealTime() < f.untilTime and f.message)
        or (not f.available and missing(f.index))
        or reason or "Ready to place."
    if f.feedback ~= status then
        f.feedback = status
        f.status:SetText(status)
        f.status:SetTooltip(status)
    end
end

local function selectDesign(f, index)
    local entry = sprays.Catalog[index]
    f.index, f.available = index, sprays.Available(index)
    f.name:SetText(entry.name)
    f.name:SetTooltip(entry.name)
    update(f)
end

-- Start the server collection on its own page, even for a partial stock row.
local function pageFor(index)
    if index <= sprays.StockCount then return math.ceil(index/perPage) end
    return math.ceil(sprays.StockCount/perPage) + math.ceil((index-sprays.StockCount)/perPage)
end

-- Reuse six buttons so large server packs never render offscreen designs.
local function page(f, number)
    local pages = pageFor(#sprays.Catalog)
    if number < 1 or number > pages then return end
    f.page = number
    local stockPages = pageFor(sprays.StockCount)
    local stock = number <= stockPages
    local offset = stock and (number-1)*perPage or sprays.StockCount + (number-stockPages-1)*perPage
    local title = stock and "Garry's Mod sprays" or "Server designs"
    f.heading:SetText(pages > 1 and title .. "  (" .. number .. " / " .. pages .. ")" or title)
    f.prev:SetVisible(pages > 1)
    f.next:SetVisible(pages > 1)
    f.prev:SetEnabled(number > 1)
    f.next:SetEnabled(number < pages)
    for i, b in ipairs(f.tiles) do
        b.index = offset+i
        local entry = (not stock or b.index <= sprays.StockCount) and sprays.Catalog[b.index] or nil
        b:SetVisible(entry ~= nil)
        b.available = entry and sprays.Available(b.index) or false
        if entry then
            b:SetEnabled(b.available)
            b:SetText(entry.name)
            b:SetTooltip(b.available and entry.name or missing(b.index))
        end
    end
end

-- The native spray can finish downloading or be disabled while this
-- window is open. Its availability is independent of the server catalog.
local function refreshPersonal(f)
    if f.page ~= 1 and f.index ~= sprays.Personal then return end
    local available = sprays.Available(sprays.Personal)
    if f.index == sprays.Personal then f.available = available end
    if f.page == 1 and f.tiles[sprays.Personal].available ~= available then page(f, 1) end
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
        else
            local text = f.index == sprays.Personal and "No personal spray" or "Not installed"
            draw.SimpleText(text, "DermaDefaultBold", w/2, h/2, color_black, 1, 1)
        end
    end
    f.colorTitle = label(f.body, "Color and opacity", true)
    f.mixer = vgui.Create("DColorMixer", f.body)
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
    f.reset = button(f.body, "Reset color", "arrow_refresh", function()
        if current(f) then f.mixer:SetColor(Color(255,255,255,255)) end
    end)
    f.reset:SetTooltip("Show the design's original colors at full opacity.")
    f.heading = label(f.body, "", true)
    f.prev = button(f.body, "", "arrow_left", function() page(f, f.page-1) end)
    f.next = button(f.body, "", "arrow_right", function() page(f, f.page+1) end)
    f.prev:SetTooltip("Previous page")
    f.next:SetTooltip("Next page")
    f.tiles = {}
    for i = 1, perPage do
        local b = button(f.body, "", nil, function(self)
            if not current(f) or not sprays.Catalog[self.index] or not self.available then return end
            local key = sprays.Catalog[self.index].key
            GAMEMODE:SetMenuPreference("sprayDesign", key)
            design:SetString(key)
            f.untilTime = 0
            selectDesign(f, self.index)
        end)
        f.tiles[i] = b
        b:SetContentAlignment(2)
        function b:PaintOver(w, h)
            if self.available then
                sprays.Draw(self.index, w/2, (h-16)/2, math.min(w,h-16)-10, CurTime(), f.tint, nil, f.motion)
            else
                local text = self.index == sprays.Personal and "No spray" or "Not installed"
                draw.SimpleText(text, "DermaDefault", w/2, (h-16)/2, color_black, 1, 1)
            end
            if self.index == f.index then outline(w, h) end
        end
    end
end

local function motionPicker(f)
    local saved = GAMEMODE:GetMenuPreference("sprayMotion", motion:GetString())
    f.motion = sprays.DefaultMotion
    f.motionLabel = label(f, "Motion", true, not f.frame)
    f.motionBox = vgui.Create("DComboBox", f)
    f.motionBox:SetSortItems(false)
    for index, name in ipairs(sprays.Motions) do
        f.motionBox:AddChoice(name)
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
    f.pending = remove and "Removing spray..." or "Placing spray..."
    f.untilTime = RealTime()+5
    update(f)
    if remove then sprays.Remove() else sprays.Place(f.index, f.tint, f.motion) end
end

local function build(f)
    GAMEMODE.PHSprayMenu = f
    f.untilTime, f.tint = 0, savedColor()
    if f.frame then
        f.aim = label(f, "Aim at a nearby wall or floor. Everyone sees your spray until you replace it or the round ends.")
    else
        f:SetSkin("Default")
        f:SetScreenLock(true)
        f:SetTitle("Moving Sprays")
        f:SetIcon("icon16/paintbrush.png")
        f.aim = label(f, "Aim at a nearby wall or floor before opening this menu.", true, true)
        f.rules = label(f, "Everyone sees your spray until the round ends. A new spray replaces your previous one.", false, true)
        f.cancel = button(f, "Close", "cross", function() f:Close() end)
    end
    f.body = vgui.Create("DPanel", f)
    gallery(f)
    f.status = label(f.body, "")
    f.status:SetContentAlignment(6)
    f.remove = button(f, "Remove mine", "delete", function() submit(f, true) end)
    motionPicker(f)
    f.place = button(f, "Place spray", "paintbrush", function() submit(f, false) end)
    function f:RefreshCatalog()
        if not current(self) then return end
        local saved, index = GAMEMODE:GetMenuPreference("sprayDesign", design:GetString()), 1
        for i, entry in ipairs(sprays.Catalog) do
            if entry.key == saved then index = i break end
        end
        -- A late sync should not turn the page out from under the player.
        local stay = self.index == index and self.page <= pageFor(#sprays.Catalog)
        page(self, stay and self.page or pageFor(index))
        selectDesign(self, index)
    end
    function f:SprayStatus(action, message)
        if not current(self) or action == 0 then return end
        local pending = self.pending
        self.pending = nil
        if action == 1 and pending then
            -- A delayed reply should never dismiss a different F1 page.
            if not self.frame or self.frame.tabs:GetActiveTab() == self.tab then self:Close() end
            notification.AddLegacy("Spray placed.", NOTIFY_GENERIC, 2)
            return
        end
        self.message = message ~= "" and message or (action == 2 and "Spray removed." or "Try again.")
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
            self:SprayStatus(3, "No response. Try again.")
            sprays.Request()
        end
        refreshPersonal(self)
        update(self)
    end
    f:RefreshCatalog()
    if f.frame then
        f.PerformLayout = layout
        f:InvalidateLayout()
    else
        layout(f)
        f:MakePopup()
    end
    sprays.Request()
    return f
end

function GM:AddSpraysTab(frame)
    if frame.joining or not self:FeatureEnabled("sprays") then return end
    -- Keep a single owner for catalog updates and placement replies.
    local picker = self.PHSprayMenu
    if IsValid(picker) and not picker.frame then picker:Close() end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.sprays, panel.frame = panel, frame
    panel.tab = tabs:AddSheet("Moving Sprays", panel, "icon16/paintbrush.png").Tab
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
        frame:MakePopup()
        return frame.sprays
    end
    local picker = self.PHSprayMenu
    if IsValid(picker) and not picker.frame then picker:MakePopup() return picker end
    return build(vgui.Create("DFrame"))
end

function GM:OpenSprays()
    return self:WhenMenuPreferencesReady(function() return open(self) end)
end
