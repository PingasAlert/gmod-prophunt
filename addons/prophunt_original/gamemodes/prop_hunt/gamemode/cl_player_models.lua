-- These preferences belong to Prop Hunt. A new choice takes effect on the
-- next spawn, without changing cl_playermodel or the current disguise.
local hunter = CreateClientConVar("ph_hunter_model", "", true, true)
local prop = CreateClientConVar("ph_prop_use_hunter_model", "0", true, true)
local random = {key="", name="Random (classic four)", path="models/player/combine_soldier.mdl"}
local perPage = 60
local nextRequest = 0

local function savedHunter()
    return GAMEMODE:GetMenuPreference("hunterModel", hunter:GetString())
end

local function current()
    if not GAMEMODE:FeatureEnabled("models") then return end
    local frame = GAMEMODE.PHMainMenu
    if IsValid(frame) and IsValid(frame.models) then return frame.models end
end

local function status(panel, message)
    panel.status:SetText(message or "Changes apply on your next spawn.")
    panel.status:SetTextColor(message and Color(125, 36, 22) or Color(36, 36, 36))
end

local function preview(panel, entry)
    local model = panel.preview
    local path = entry.path
    if not file.Exists(path, "GAME") or not util.GetModelInfo(path) then return false end
    model:SetModel(path)
    local ent = model:GetEntity()
    if not IsValid(ent) then
        model:SetVisible(false)
        return false
    end
    local idle = ent:LookupSequence("idle_all_01")
    if not idle or idle < 0 then
        model:SetVisible(false)
        return false
    end
    ent:ResetSequence(idle)
    local low, high = ent:GetModelBounds()
    local z = (low.z + high.z) * 0.5
    local distance = math.max(60, high.z-low.z, high.x-low.x, high.y-low.y) * 1.8
    model:SetLookAt(Vector(0, 0, z))
    model:SetCamPos(Vector(distance, -distance*0.42, z+6))
    model:SetVisible(true)
    panel.caption:SetText(entry.name)
    panel.caption:SetTooltip(entry.name)
    return true
end

-- Keep the number of live Derma controls bounded even on servers with
-- thousands of models. Searching always covers the entire catalog.
local function display(panel, page)
    local matches = panel.matches
    local count = #matches
    local pages = math.max(1, math.ceil(count / perPage))
    page = math.max(1, math.min(page, pages))
    panel.page = page
    panel.prev:SetEnabled(page > 1)
    panel.next:SetEnabled(page < pages)
    local first, last = (page-1)*perPage + 1, math.min(count, page*perPage)
    panel.count:SetText(count == 0 and "No matching models." or first .. " - " .. last .. " of " .. count)
    local list = panel.list
    list:Clear()
    list.VBar:SetScroll(0)
    local saved = savedHunter()
    for i = first, last do
        local entry = matches[i]
        local line = list:AddLine(entry.name)
        line.entry = entry
        line:SetTooltip(entry == random and "Combine, Prison Guard, Elite or Police" or entry.path)
        line:SetSelected(entry.key == saved)
    end
end

local function filter(panel)
    if not panel.catalog then return end
    local needle = panel.search:GetText():lower():match("^%s*(.-)%s*$")
    panel.matches = {}
    for _, entry in ipairs(panel.catalog) do
        if entry.name:lower():find(needle, 1, true)
            or (entry ~= random and entry.path:lower():find(needle, 1, true)) then
            panel.matches[#panel.matches+1] = entry
        end
    end
    display(panel, 1)
end

local function valid(key, path)
    if type(key) ~= "string" or type(path) ~= "string" then return false end
    local lower = path:lower()
    return #key <= 127 and key:find("%S") and not key:find('[%c/\\;"]') and not key:lower():match("%.mdl$")
        and #path <= 240 and lower:match("^models/.+%.mdl$") and lower ~= "models/error.mdl"
        and not path:find('[%c\\:*?"<>|;]') and not path:find("//", 1, true)
        and not path:find("..", 1, true) and not path:find("/./", 1, true)
end

-- Only server entries are reusable. Rebuild each panel against the current
-- account preferences and the files mounted on this computer.
local function show(panel, catalog)
    panel.catalog, panel.pending = catalog, nil
    panel.reload:SetEnabled(true)
    filter(panel)
    local saved = savedHunter()
    for _, entry in ipairs(panel.catalog) do
        if entry.key == saved then
            if preview(panel, entry) then status(panel) else
                panel.preview:SetVisible(false)
                panel.caption:SetText(entry.name)
                status(panel, "Your saved model is missing on this computer.")
            end
            return
        end
    end
    -- Keep an unavailable preference intact for the next server.
    preview(panel, random)
    status(panel, "Your saved model isn't on this server. Using Random.")
end

local function invalidate()
    GAMEMODE.PHModelCatalog = nil
    local frame = GAMEMODE.PHMainMenu
    local panel = IsValid(frame) and frame.models
    if not IsValid(panel) or not (panel.catalog or panel.pending) then return end
    panel.pending, panel.catalog, panel.matches = nil, nil, nil
    panel.list:Clear()
    panel.preview:SetVisible(false)
    panel.caption:SetText("")
    panel.prev:SetEnabled(false)
    panel.next:SetEnabled(false)
    panel.reload:SetEnabled(true)
    panel.count:SetText("Reload to refresh models.")
end
hook.Add("InitPostEntity", "PH_ModelCatalog", function()
    nextRequest = 0
    invalidate()
end)
hook.Add("OnReloaded", "PH_ModelCatalog", invalidate)
hook.Add("PHFeatureChanged", "PH_ModelCatalog", function(key)
    if key == "models" then invalidate() end
end)

local function failed(panel)
    panel.pending = nil
    panel.reload:SetEnabled(true)
    panel.count:SetText("Reload to try again.")
    status(panel, "Could not load the server's models.")
end

local function request(panel, reload)
    if panel ~= current() or panel.pending then return end
    if reload then invalidate() end
    if GAMEMODE.PHModelCatalog then return show(panel, GAMEMODE.PHModelCatalog) end
    local ticket = {}
    panel.pending = ticket
    panel.reload:SetEnabled(false)
    panel.count:SetText("Loading models...")
    local function send()
        if panel ~= current() or panel.pending ~= ticket then return end
        nextRequest = RealTime() + 1.1
        ticket.sent = true
        net.Start("PH_RequestModels")
        net.SendToServer()
        timer.Simple(8, function()
            if panel == current() and panel.pending == ticket then failed(panel) end
        end)
    end
    local delay = nextRequest - RealTime()
    if delay > 0 then timer.Simple(delay, send) else send() end
end

net.Receive("PH_PlayerModels", function()
    local panel = current()
    local ticket = panel and panel.pending
    if not ticket or not ticket.sent then return end
    local first, final, count = net.ReadBool(), net.ReadBool(), net.ReadUInt(8)
    if first then
        if ticket.entries then return failed(panel) end
        ticket.entries, ticket.seen, ticket.total = {random}, {}, 0
    elseif not ticket.entries then
        return
    end
    ticket.total = ticket.total + count
    if count > 100 or ticket.total > 1024 or (count == 0 and not (first and final)) then
        return failed(panel)
    end
    -- The server fills every non-final batch. Keep the old filtered display
    -- for malformed replies, but don't let one replace a future request.
    if count == 0 or (not final and count ~= 100) then ticket.invalid = true end
    for i = 1, count do
        local key, path = net.ReadString(), net.ReadString()
        if valid(key, path) and not ticket.seen[key] then
            ticket.seen[key] = true
            ticket.entries[#ticket.entries+1] = {key=key, name=key, path=path}
        else
            ticket.invalid = true
        end
    end
    if not final then return end
    if not ticket.invalid then GAMEMODE.PHModelCatalog = ticket.entries end
    show(panel, ticket.entries)
end)

local function label(parent, text, bold)
    local item = vgui.Create("DLabel", parent)
    item:SetDark(true)
    item:SetText(text)
    if bold then item:SetFont("DermaDefaultBold") end
    return item
end

local function button(parent, icon, tip, action)
    local item = vgui.Create("DButton", parent)
    item:SetText("")
    item:SetIcon("icon16/" .. icon .. ".png")
    item:SetTooltip(tip)
    item.DoClick = action
    return item
end

local function place(item, x, y, w, h)
    item:SetPos(x, y)
    item:SetSize(w, h)
end

function GM:AddPlayerModelsTab(frame)
    if not self:FeatureEnabled("models") then return end
    local tabs = frame.tabs
    local panel = vgui.Create("DPanel", tabs)
    frame.models = panel
    panel.title = label(panel, "Hunter model", true)
    panel.status = label(panel, "")
    panel.status:SetContentAlignment(6)
    status(panel)
    panel.preview = vgui.Create("DModelPanel", panel)
    panel.preview:SetMouseInputEnabled(false)
    panel.preview:SetKeyboardInputEnabled(false)
    panel.preview:SetFOV(32)
    function panel.preview:LayoutEntity() end
    panel.caption = label(panel, "", true)
    panel.caption:SetContentAlignment(5)
    panel.search = vgui.Create("DTextEntry", panel)
    panel.search:SetPlaceholderText("Search by model name or path")
    panel.search:SetUpdateOnType(true)
    panel.search.OnValueChange = function() filter(panel) end
    panel.clear = button(panel, "cross", "Clear search", function()
        panel.search:SetText("")
        filter(panel)
    end)
    panel.reload = button(panel, "arrow_rotate_clockwise", "Reload server models", function() request(panel, true) end)
    panel.list = vgui.Create("DListView", panel)
    panel.list:SetMultiSelect(false)
    panel.list:SetSortable(false)
    panel.list:SetHideHeaders(true)
    panel.list:SetHeaderHeight(0)
    panel.list:SetDataHeight(18)
    panel.list:AddColumn("Hunter model")
    function panel.list:OnRowSelected(index, line)
        if current() ~= panel or self:GetLine(index) ~= line then return end
        local entry = line.entry
        if not preview(panel, entry) then
            local saved = savedHunter()
            for _, row in ipairs(self:GetLines()) do row:SetSelected(row.entry.key == saved) end
            status(panel, "Model unavailable on this computer. Choice unchanged.")
            return
        end
        GAMEMODE:SetMenuPreference("hunterModel", entry.key)
        hunter:SetString(entry.key)
        status(panel)
    end
    panel.count = label(panel, "")
    panel.prev = button(panel, "arrow_left", "Previous page", function() display(panel, panel.page-1) end)
    panel.next = button(panel, "arrow_right", "Next page", function() display(panel, panel.page+1) end)
    panel.prev:SetEnabled(false)
    panel.next:SetEnabled(false)
    panel.prop = vgui.Create("DCheckBoxLabel", panel)
    panel.prop:SetText("Use my Hunter model as a Prop")
    panel.prop:SetDark(true)
    panel.prop:SetChecked(self:GetMenuPreference("propUseHunter", prop:GetBool()))
    function panel.prop:OnChange(value)
        if current() ~= panel then return end
        GAMEMODE:SetMenuPreference("propUseHunter", value)
        prop:SetBool(value)
    end
    panel.detail = label(panel, "Before copying a prop and after a reset.")
    function panel:PerformLayout(w, h)
        -- Keep the preview in portrait orientation, even in a short window.
        local previewW = math.floor(math.min(w * 0.4, (h-60) * 0.9))
        local left = previewW + 20
        place(self.title, 12, 4, 136, 22)
        place(self.status, 152, 4, w-164, 22)
        place(self.preview, 8, 30, previewW, h-60)
        place(self.caption, 8, h-28, previewW, 22)
        place(self.search, left, 30, w-left-74, 24)
        place(self.clear, w-70, 30, 28, 24)
        place(self.reload, w-38, 30, 28, 24)
        place(self.list, left, 60, w-left-10, h-136)
        place(self.count, left, h-72, w-left-74, 22)
        place(self.prev, w-70, h-72, 28, 22)
        place(self.next, w-38, h-72, 28, 22)
        place(self.prop, left, h-46, w-left-10, 20)
        place(self.detail, left+24, h-26, w-left-34, 20)
    end

    panel.tab = tabs:AddSheet("Player Model", panel, "icon16/user_suit.png").Tab
    local previous = tabs.OnActiveTabChanged
    function tabs:OnActiveTabChanged(old, new)
        if previous then previous(self, old, new) end
        if new == panel.tab and not panel.catalog then request(panel) end
    end
end

function GM:OpenPlayerModels()
    self:WhenMenuPreferencesReady(function()
        if not self:FeatureEnabled("models") or GetGlobalBool("InGamemodeVote", false) then return end
        self:ShowHelp()
        local panel = current()
        if panel then self.PHMainMenu.tabs:SetActiveTab(panel.tab) end
    end)
end

local function open() GAMEMODE:OpenPlayerModels() end
concommand.Add("ph_models", open)
net.Receive("PH_OpenModels", open)
