-- Adapted from the project's custom Prop Selector. Model IDs and the number
-- of changes left come from the server. A card never sends a model path.
local keys, ui = GM.PHKeys, GM.PHDerma
local T, english, lower = GM.PHText, GM.PHEnglish, GM.PHLower
local logical, fontFor = GM.PHLogicalText, GM.PHFont
local selector, details
local nextRequest = 0

local function canOpen()
    local pl = LocalPlayer()
    return GAMEMODE:FeatureEnabled("selector") and GetGlobalBool("InRound", false)
        and IsValid(pl) and pl:Team() == TEAM_PROPS and pl:Alive() and not pl:IsObserver()
end

local function send(action, id)
    if not canOpen() then return end
    net.Start(action)
    if id then net.WriteUInt(id, 16) end
    net.SendToServer()
    ui.Sound("select")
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

-- Preserve manual sizing across a temporary reduction in screen space.
-- A dimension the player hasn't changed still follows its usual default.
local function fit(frame, w, h)
    -- Mouse capture and drag offsets belong to the old screen coordinates.
    if frame.Dragging or frame.Sizing then frame:OnMouseReleased() end
    local bar = frame.scrollBar
    if IsValid(bar) and bar.Dragging then bar:OnMouseReleased() end
    local width, height = frame:GetSize()
    if frame.fitW and width ~= frame.fitW then frame.preferredW = width end
    if frame.fitH and height ~= frame.fitH then frame.preferredH = height end
    frame.fitW = math.min(frame.preferredW or w, ScrW()-16)
    frame.fitH = math.min(frame.preferredH or h, ScrH()-16)
    frame:SetSize(frame.fitW, frame.fitH)
    -- Use the viewport that supplied the size, even while the parent is resizing.
    frame:SetPos(math.floor((ScrW()-frame.fitW)/2), math.floor((ScrH()-frame.fitH)/2))
    frame.link = nil
end

local function layoutDetails()
    fit(details, 340, 470)
    local x, y = selector:GetPos()
    local right = x + selector:GetWide() + 8
    if right + details:GetWide() <= ScrW() then
        position(details, right, y)
    elseif x >= details:GetWide() + 8 then
        position(details, x-details:GetWide()-8, y)
    end
end

local function layoutWindows()
    if not IsValid(selector) then return end
    -- Combo menus are separate popups anchored to the old screen position.
    if IsValid(selector.material) then selector.material:CloseMenu() end
    if IsValid(selector.sort) then selector.sort:CloseMenu() end
    -- Leave the original bottom HUD visible when the screen has room.
    fit(selector, 960, math.Clamp(ScrH()-176, 456, 740))
    if IsValid(details) then layoutDetails() end
end
hook.Add("OnScreenSizeChanged", "PH_SelectorWindows", layoutWindows)

local function window(title, minW, minH)
    local frame = vgui.Create("DFrame")
    frame:SetSkin("Default")
    frame:SetIcon("icon16/box.png")
    frame:SetTitle(title)
    frame:SetMinWidth(math.min(minW, ScrW()-16))
    frame:SetMinHeight(math.min(minH, ScrH()-16))
    frame:SetSizable(true)
    frame:SetScreenLock(true)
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
        local dragged = self.Dragging or self.Sizing
        released(self, key)
        -- A resize cancels the drag without a mouse button release.
        if key and dragged then snap(self) end
    end
    return frame
end

local label, button = GM.PHDerma.Label, GM.PHDerma.Button

-- Keep the grid still until a prop is hovered. The larger preview always turns.
local function modelPreview(parent, rotate)
    local preview = vgui.Create("DModelPanel", parent)
    preview:SetMouseInputEnabled(false)
    preview:SetKeyboardInputEnabled(false)
    preview:SetFOV(34)

    function preview:ShowModel(path)
        self:SetModel(path)
        local ent = self:GetEntity()
        if not IsValid(ent) then return end
        local low, high = ent:GetRenderBounds()
        self.center = (low + high) * 0.5
        self.yaw = 0
        local d = math.max(6, (high-low):Length()*0.5) * 2.5
        self:SetLookAt(vector_origin)
        self:SetCamPos(Vector(d, d, d*0.45))
    end

    function preview:LayoutEntity(ent)
        if rotate or parent:IsHovered() then
            self.yaw = (self.yaw + RealFrameTime()*35) % 360
        end
        local angle = Angle(0, self.yaw, 0)
        ent:SetAngles(angle)
        -- Rotate around the visual center, including models with an offset origin.
        local center = Vector(self.center.x, self.center.y, self.center.z)
        center:Rotate(angle)
        ent:SetPos(-center)
    end
    return preview
end

-- Only curated names have translation keys. Keep auto-generated map and
-- Workshop filenames intact, omitting their source prefixes on the cards.
local function displayName(data)
    if not data.name:find(":", 1, true) then
        local key = "picker.prop." .. data.name:lower():gsub(" ", "_")
        return english(key) == data.name and T(key) or data.name
    end
    return (data.name:gsub("^Map Prop:%s*", ""):gsub("^Prop:%s*", ""))
end

local function materialName(value)
    if value == "Map prop material" then return T("picker.material.default") end
    return (value:gsub("[^/]+", function(part)
        local key = "picker.material." .. part:lower()
        return english(key) == part and T(key) or part
    end))
end

local function weightText(value)
    if value == "Map detected" then return T("picker.weight.map") end
    if value == "Auto detected" then return T("picker.weight.auto") end
    if value == "Static map prop" then return T("picker.weight.static") end
    return value
end

-- Generated map and Workshop props share stock lines across many paths.
-- Match the server's exact text instead of guessing from its model name.
local generated
local function generatedFlavor(text)
    if not generated then
        generated = {}
        local function index(suffix)
            local key = "lore.generated." .. suffix
            local source = english(key)
            if source then generated[source] = key end
        end
        local words = "bag snow ice eye spooky soda can drink box crate chair table desk barrel drum "
            .. "bucket bottle glass plant tree rock paper lamp clock toilet fridge vending"
        for word in words:gmatch("%S+") do index(word) end
        for i = 1, 12 do index(i) end
    end
    local key = generated[text]
    return key and T(key) or text
end

local function flavor(data)
    local path = data.model:lower():match("^models/([%w_/-]+)%.mdl$")
    if path then
        local slug = path:gsub("/", "."):gsub("-", "_")
        local key = "lore." .. slug
        if not english(key) then key = "stories." .. slug end
        -- A host may have written its own description for this same prop.
        if english(key) == data.lore then return T(key) end
    end
    return generatedFlavor(data.lore)
end

local function showInfo(data, title)
    if IsValid(details) then ui.CloseQuietly(details) end
    details = window(T("picker.details"), 300, 340)
    details.OnClose = function() details = nil end
    layoutDetails()
    ui.Popup(details)

    local choose = button(details, T("picker.choose"), "accept", function()
        send("PH_SelectorChoose", data.id)
    end)
    choose:Dock(BOTTOM)
    choose:DockMargin(3, 8, 18, 3)
    choose:SetTall(28)
    choose:SetEnabled(selector.grid.canChoose)
    choose:SetTooltip(selector.grid.canChoose and T("picker.cost") or T("picker.no_changes"))

    local panel = vgui.Create("DPanel", details)
    panel:Dock(FILL)
    panel:DockMargin(3, 3, 3, 0)
    panel:DockPadding(12, 8, 12, 10)
    local stage = vgui.Create("Panel", panel)
    stage:Dock(TOP)
    local preview = modelPreview(stage, true)
    preview:ShowModel(data.model)
    function panel:PerformLayout(w, h)
        stage:SetTall(math.min(w-24, math.floor(h*0.47)))
    end
    function stage:PerformLayout(w, h)
        preview:SetSize(h, h)
        preview:SetPos(math.floor((w-h)/2), 0)
    end

    local scroll = vgui.Create("DScrollPanel", panel)
    details.scrollBar = scroll:GetVBar()
    scroll:Dock(FILL)
    local function line(text, font)
        local lbl = label(scroll, text, font or "DermaDefault")
        lbl:Dock(TOP)
        lbl:DockMargin(0, 0, 6, 8)
        ui.WrapLabel(lbl)
    end
    line(title, "DermaLarge")
    local stats = vgui.Create("Panel", scroll)
    stats:Dock(TOP)
    stats:DockMargin(0, 0, 6, 8)
    local keys = label(stats, T("picker.stats"), "DermaDefaultBold")
    keys:SizeToContents()
    keys:Dock(LEFT)
    keys:DockMargin(0, 0, 14, 0)
    stats:SetTall(keys:GetTall())
    local values = {T("picker.health", data.health), materialName(data.material), weightText(data.weight)}
    label(stats, table.concat(values, "\n"), "DermaDefault"):Dock(FILL)
    line(flavor(data))
    line(data.model)
    local path = button(scroll, T("picker.copy_path"), "page_copy", function()
        SetClipboardText(data.model)
        ui.Sound("select")
    end)
    path:Dock(TOP)
    path:SetTall(24)
end

local function fitName(name, width)
    surface.SetFont(fontFor("DermaDefaultBold"))
    if surface.GetTextSize(name) <= width then return name end
    for i = #name, 2, -1 do
        -- Trim only at UTF-8 character boundaries.
        local byte = name:byte(i)
        if byte < 128 or byte >= 192 then
            local shortened = name:sub(1, i-1) .. "..."
            if surface.GetTextSize(shortened) <= width then return shortened end
        end
    end
    return "..."
end

local function createCard(grid)
    local card = vgui.Create("DButton", grid)
    card:SetText("")
    local preview = modelPreview(card)
    local name = label(card, "", "DermaDefaultBold")
    name:SetContentAlignment(5)
    local heart = vgui.Create("DImage", card)
    heart:SetImage("icon16/heart.png")
    heart:SetSize(16, 16)
    local hp = label(card, "", "DermaDefault")
    local map = vgui.Create("DImage", card)
    map:SetImage("icon16/map.png")
    map:SetSize(16, 16)
    map:SetPos(6, 6)

    function card:Bind(data, title, w, h)
        if self.data == data and self.cardW == w and self.cardH == h then return end
        self.cardW, self.cardH = w, h
        if self.data ~= data then
            self.data, self.title = data, title
            preview:ShowModel(data.model)
            map:SetVisible(data.name:find("^Map Prop:") ~= nil)
        end
        local health = T("picker.health", data.health)
        local description = health .. "  ·  " .. materialName(data.material)
        surface.SetFont(fontFor("DermaDefault"))
        hp:SetText(surface.GetTextSize(description) <= w-32 and description or health)
        hp:SizeToContents()
        local size = math.min(w-10, h-46)
        preview:SetSize(size, size)
        preview:SetPos(math.floor((w-size)/2), math.floor((h-40-size)/2))
        name:SetText(fitName(title, w-12))
        name:SetPos(0, h-41)
        name:SetSize(w, 18)
        local left = math.floor((w-hp:GetWide()-20)/2)
        heart:SetPos(left, h-22)
        hp:SetPos(left+20, h-14-math.floor(hp:GetTall()/2))
    end

    -- Scrolling can reuse a button between mouse press and release.
    function card:OnDepressed() self.pressedData = self.data end
    function card:DoClick()
        if self.Depressed and self.pressedData ~= self.data then return end
        if grid.canChoose then send("PH_SelectorChoose", self.data.id)
        else showInfo(self.data, self.title) end
    end
    function card:DoRightClick()
        if self.Depressed and self.pressedData ~= self.data then return end
        showInfo(self.data, self.title)
    end
    return card
end

local function toolbar(frame, models, filter)
    local row = vgui.Create("Panel", frame)
    row:Dock(TOP)
    row:DockMargin(3, 3, 3, 8)

    local search = vgui.Create("DTextEntry", row)
    frame.search = search
    search:SetPlaceholderText(T("picker.search"))
    search:SetUpdateOnType(true)
    local clear = ui.Control("DImageButton", row)
    clear:SetImage("icon16/cross.png")
    clear:SetSize(16, 16)
    clear:SetTooltip(T("picker.clear_search"))
    clear:SetVisible(false)
    function clear:DoClick()
        search:SetText("")
        search:OnChange()
        search:RequestFocus()
    end

    local material = ui.Control("DComboBox", row)
    frame.material = material
    material:SetSortItems(false)
    local savedMaterial = GAMEMODE:GetMenuPreference("selectorMaterial", "")
    material:AddChoice(T("picker.materials"), "", true)
    local seen, materials = {}, {}
    for _, item in ipairs(models) do
        if not seen[item.material] then
            seen[item.material] = materialName(item.material)
            materials[#materials+1] = item.material
        end
    end
    table.sort(materials, function(a, b) return seen[a] < seen[b] end)
    for _, value in ipairs(materials) do material:AddChoice(seen[value], value, value == savedMaterial) end

    local sort = ui.Control("DComboBox", row)
    frame.sort = sort
    sort:SetSortItems(false)
    local savedSort = GAMEMODE:GetMenuPreference("selectorSort", "catalog")
    sort:AddChoice(T("picker.catalog"), "catalog", true)
    sort:AddChoice(T("picker.alphabetic"), "name", savedSort == "name")
    sort:AddChoice(T("picker.low"), "low", savedSort == "low")
    sort:AddChoice(T("picker.high"), "high", savedSort == "high")

    function row:PerformLayout(w)
        local compact = w < 570
        local offset = compact and 0 or w-302
        local width = compact and math.floor((w-6)/2) or 166
        local y = compact and 32 or 0
        self:SetTall(y+26)
        local searchW = compact and w or offset-6
        search:SetSize(searchW - (clear:IsVisible() and 22 or 0), 26)
        clear:SetPos(searchW-19, 5)
        material:SetPos(offset, y)
        material:SetSize(width, 26)
        sort:SetPos(offset+width+6, y)
        sort:SetSize(w-offset-width-6, 26)
    end
    row:SetTall(26)
    function search:OnChange()
        clear:SetVisible(self:GetText() ~= "")
        row:InvalidateLayout()
        filter()
    end
    -- Bind after restoring the dropdowns. A map missing a saved material
    -- shows all props without erasing the preference for other maps.
    local function selected(key, value)
        if selector ~= frame then return end
        GAMEMODE:SetMenuPreference(key, value)
        filter()
    end
    function material:OnSelect(_, _, value) selected("selectorMaterial", value) end
    function sort:OnSelect(_, _, value) selected("selectorSort", value) end
end

-- Each opening has its own IDs. Keep the original model rows and catalog
-- order intact, and build the other order only when the player asks for it.
local function catalogue(frame, models, usesLeft)
    local cards, filtered = {}, {}
    local lastW, lastH, lastRow
    local scroll
    local titles, searches = {}, {}
    local function title(item)
        if not titles[item] then titles[item] = displayName(item) end
        return titles[item]
    end

    local sorted, nameKeys, lastSort
    local function ordered(mode)
        if mode == "catalog" then return models end
        if sorted and mode == lastSort then return sorted end
        if not sorted then
            sorted, nameKeys = {}, {}
            for i, item in ipairs(models) do
                sorted[i] = item
                nameKeys[item] = lower(logical(title(item)))
            end
        end
        table.sort(sorted, function(a, b)
            if mode ~= "name" and a.health ~= b.health then
                if mode == "low" then return a.health < b.health end
                return a.health > b.health
            end
            local x, y = nameKeys[a], nameKeys[b]
            if x == y then return a.id < b.id end
            return x < y
        end)
        lastSort = mode
        return sorted
    end

    local function matches(item, needle)
        if needle == "" then return true end
        -- Keep source prefixes searchable even though cards omit them.
        if not searches[item] then
            local materials = materialName(item.material):gsub("[^/]+", logical)
            searches[item] = lower(item.name .. " " .. item.material .. " " .. item.model
                .. "\n" .. logical(title(item)) .. " " .. materials)
        end
        return searches[item]:find(needle, 1, true)
    end

    local function filter()
        local needle = lower(frame.search:GetText()):match("^%s*(.-)%s*$")
        local _, material = frame.material:GetSelected()
        local _, sort = frame.sort:GetSelected()
        local n = 0
        for _, item in ipairs(ordered(sort)) do
            if (material == "" or material == item.material) and matches(item, needle) then
                n = n + 1
                filtered[n] = item
            end
        end
        for i = n + 1, #filtered do filtered[i] = nil end
        local count = n == #models and n or T("picker.count", n, #models)
        local titleKey = #models == 1 and "picker.single" or "picker.multiple"
        frame:SetTitle(T(titleKey, T("common.selector"), count))
        scroll:GetVBar():SetScroll(0)
        lastRow = nil
    end

    toolbar(frame, models, filter)
    local panel = vgui.Create("DPanel", frame)
    panel:Dock(FILL)
    panel:DockMargin(3, 0, 3, 0)
    panel:DockPadding(6, 6, 6, 6)
    scroll = vgui.Create("DScrollPanel", panel)
    frame.scrollBar = scroll:GetVBar()
    scroll:Dock(FILL)
    local grid = vgui.Create("Panel", scroll)
    grid:Dock(TOP)
    frame.grid = grid
    grid.canChoose = usesLeft > 0
    local empty = label(grid, #models == 0 and T("picker.none") or T("picker.no_matches"), "DermaDefault")
    empty:Dock(FILL)
    empty:SetContentAlignment(5)

    -- Reuse only enough DModelPanels for the visible rows and one spare row.
    function grid:Think()
        local gap = 6
        local w = self:GetWide() - (scroll:GetVBar().Enabled and gap or 0)
        local h = scroll:GetTall()
        if w < 1 or h < 1 then return end
        local visible = math.Clamp(math.floor((h+gap)/142), 1, 5)
        local stride = math.min(214, math.floor((h+gap)/visible))
        local row = math.floor(scroll:GetVBar():GetScroll() / stride)
        if w == lastW and h == lastH and row == lastRow then return end
        lastW, lastH, lastRow = w, h, row

        local columns = math.Clamp(math.floor((w+gap)/144), 1, 8)
        local pitch = (w+gap)/columns
        local rows = math.ceil(#filtered / columns)
        self:SetTall(math.max(h, rows * stride - gap))
        empty:SetVisible(#filtered == 0)
        local slots = (math.ceil(h / stride)+1) * columns
        local first = row * columns + 1
        local last = math.min(#filtered, first + slots - 1)
        -- Resizing at the end of the list can leave gaps in the slot pool.
        for i, card in pairs(cards) do
            if card.index < first or card.index > last or (card.index-1) % slots + 1 ~= i then
                card:SetVisible(false)
            end
        end
        for i = first, last do
            local slot = (i-1) % slots + 1
            local card = cards[slot] or createCard(self)
            cards[slot], card.index = card, i
            local col = (i-1) % columns
            local x = math.floor(col*pitch)
            local width = math.floor((col+1)*pitch)-x-gap
            card:SetSize(width, stride-gap)
            card:SetPos(x, math.floor((i-1)/columns)*stride)
            local item = filtered[i]
            card:Bind(item, title(item), width, stride-gap)
            card:SetVisible(true)
        end
    end

    filter()
end

local function footer(frame, usesLeft)
    local row = vgui.Create("Panel", frame)
    row:Dock(BOTTOM)
    row:DockMargin(3, 8, 18, 3)
    row:SetTall(28)

    local status = vgui.Create("DLabel", row)
    status:SetFont(fontFor("DermaDefaultBold"))
    status:SetText(T(usesLeft == 1 and "picker.change" or "picker.changes", usesLeft))
    status:SetBright(true)
    status:SizeToContents()
    local hint = vgui.Create("DLabel", row)
    hint:SetFont(fontFor("DermaDefault"))
    hint:SetText(usesLeft > 0 and T("picker.click") or T("picker.inspect"))
    hint:SizeToContents()
    local toggle = ui.Control("DCheckBoxLabel", row)
    toggle:SetConVar("ph_propselector_p_bind")
    function frame:UpdateShortcut()
        local key = keys.Name("selector")
        if self.shortcutName == key then return end
        self.shortcutName = key
        toggle:SetText(T("picker.shortcut", key))
        toggle:SizeToContents()
        row:InvalidateLayout()
    end
    frame:UpdateShortcut()

    local replace = button(row, T("picker.replace"), "arrow_switch", function() send("PH_SelectorReplace") end)
    replace:SetTooltip(T("picker.replace_hint"))
    replace:SetEnabled(usesLeft > 0)
    local reset = button(row, T("picker.reset"), "arrow_undo", function() send("PH_SelectorReset") end)
    reset:SetTooltip(T("picker.reset_hint"))
    reset:SetEnabled(usesLeft > 0)

    function row:PerformLayout(w)
        local compact = w < 748
        self:SetTall(compact and 56 or 28)
        status:SetPos(2, math.floor((24-status:GetTall())/2))
        local start = status:GetWide()+20
        local checkX = w-toggle:GetWide()-(compact and 0 or 306)
        toggle:SetPos(checkX, math.floor((24-toggle:GetTall())/2))
        hint:SetVisible(start+hint:GetWide()+8 < checkX)
        hint:SetPos(start, math.floor((24-hint:GetTall())/2))
        local width = compact and math.floor((w-6)/2) or 142
        local y = compact and 28 or 0
        replace:SetPos(w-width*2-6, y)
        replace:SetSize(width, 28)
        reset:SetPos(w-width, y)
        reset:SetSize(width, 28)
    end
end

local function open(usesLeft, models)
    if IsValid(selector) then ui.CloseQuietly(selector) end
    selector = window(T("common.selector"), 420, 384)
    layoutWindows()
    selector.round = GetGlobalInt("RoundNumber", 0)
    function selector:OnClose()
        if IsValid(details) then ui.CloseQuietly(details) end
        selector = nil
    end
    footer(selector, usesLeft)
    catalogue(selector, models, usesLeft)
    ui.Popup(selector)
end

-- Keep just one compressed offer. Decode fresh rows so old cards and delayed
-- preference callbacks can never acquire a newer offer's IDs.
local cached
local function receive(usesLeft, payload, base)
    local content = util.Decompress(payload)
    local models = content and util.JSONToTable(content)
    if type(models) ~= "table" then cached = nil return end
    if base then
        for _, item in ipairs(models) do
            base = base % 65535 + 1
            item.id = base
        end
    end
    local round = GetGlobalInt("RoundNumber", 0)
    local offer = {payload=payload, id=models[#models] and models[#models].id, round=round}
    cached = offer
    GAMEMODE:WhenMenuPreferencesReady(function()
        if cached == offer and canOpen() and round == GetGlobalInt("RoundNumber", 0) then open(usesLeft, models) end
    end)
end

net.Receive("PH_SelectorOpen", function()
    if not canOpen() then return end
    local usesLeft, length = net.ReadUInt(8), net.ReadUInt(16)
    receive(usesLeft, net.ReadData(length))
end)

net.Receive("PH_SelectorReuse", function(bits)
    if bits ~= 24 or not canOpen() or not cached then return end
    local usesLeft, base = net.ReadUInt(8), net.ReadUInt(16)
    if cached.id ~= base or cached.round ~= GetGlobalInt("RoundNumber", 0) then
        cached = nil
        return
    end
    receive(usesLeft, cached.payload, base)
end)

function GM:RequestPropSelector()
    if not canOpen() or CurTime() < nextRequest then return end
    nextRequest = CurTime() + 0.5
    net.Start("PH_SelectorRequest")
    if cached and cached.id and cached.round == GetGlobalInt("RoundNumber", 0)
        and util.NetworkStringToID("PH_SelectorReuse") ~= 0 then
        net.WriteUInt(cached.id, 16)
    end
    net.SendToServer()
end

local function toggleMenu()
    if IsValid(selector) then selector:Close() return end
    GAMEMODE:RequestPropSelector()
end
concommand.Add("ph_propselector_menu", toggleMenu)

hook.Add("Think", "PH_SelectorKey", function()
    local pressed = keys.Pressed("selector")
    if IsValid(selector) then
        if not canOpen() or selector.round ~= GetGlobalInt("RoundNumber", 0) then
            selector:Close()
            return
        end
        selector:UpdateShortcut()
    end
    if not pressed or (IsValid(selector) and vgui.GetKeyboardFocus() == selector.search) then return end
    if not IsValid(selector) and vgui.CursorVisible() then return end
    toggleMenu()
end)
