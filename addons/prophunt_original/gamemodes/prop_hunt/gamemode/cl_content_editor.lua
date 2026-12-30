-- Stock Derma, separate from the nine-field gameplay draft on the F1 tab.
local T, lower, logical = GM.PHText, GM.PHLower, GM.PHLogicalText
local c, ui = GM.PHContent, GM.PHDerma
local label, button, place = ui.DefaultLabel, ui.ButtonWithTip, ui.Place

local function groupTitle(group)
    if group == "spray" then return T("common.sprays") end
    if group == "rtd" then return T("common.dice") end
    return T("shop." .. group)
end

local function current()
    local f = GAMEMODE.PHContentEditor
    if IsValid(f) and GAMEMODE:CanEditServerSettings() then return f end
end

local function note(f, text, failed)
    f.status:SetText(text)
    f.status:SetTooltip(text)
    f.status:SetTextColor(failed and Color(140,28,24) or Color(36,36,36))
end

-- The editor shares its server responses with console and ULX commands.
-- Resolve only known replies here. Leave custom text and diagnostics intact.
local replies = {}
for _, key in ipairs({
    "editor.access", "editor.busy", "editor.waiting", "editor.details", "editor.timeout",
    "editor.catalog_large", "editor.file_large", "editor.disk", "editor.backup", "editor.save",
    "editor.missing", "editor.spray_added", "editor.rolls_added", "editor.limit",
    "editor.automatic", "editor.category", "editor.pick_id", "editor.only_shop",
    "editor.limit_rate", "editor.persist", "editor.stale", "editor.rolls_invalid",
    "editor.spray_limit", "editor.spray_order", "editor.shop_large", "admin.invalid_spray",
    "editor.blocked_enabled", "editor.blocked_disabled", "editor.blocked_removed"
}) do
    replies[GM.PHEnglish(key)] = key
end
local resultKeys = {
    enable="editor.enabled", restore="editor.enabled", disable="editor.disabled",
    remove="editor.removed", refund="editor.refund"
}
local function resultText(message, pending)
    local key = replies[message]
    if key then return T(key) end
    if not pending then return message end
    local result = resultKeys[pending.action]
    if result and pending.name then
        local expected = GAMEMODE.PHEnglish(result):gsub("{1}", function() return pending.name end)
        if message == expected then return T(result, pending.name) end
    elseif pending.action == "add" then
        if pending.file then
            local path = "materials/prop_hunt/sprays/" .. pending.file
            if message == "Missing " .. path then return T("editor.spray_missing", path) end
            if message == "Duplicate spray file " .. pending.file then return T("editor.spray_duplicate", pending.file) end
        elseif c.ranges[pending.group] then
            local id = message:match("^Added item #(%d+)%.$")
            if id then return T("editor.added", id) end
            local suffix = "(%d+)%. Check the name, price and asset path%.$"
            local invalid = message:match("^Shop: invalid item at row " .. suffix)
            if invalid then return T("editor.shop_invalid", invalid) end
            local duplicate = message:match("^Shop: duplicate at row " .. suffix)
            if duplicate then return T("editor.shop_duplicate", duplicate) end
        end
    end
    return message
end

local function actions(f)
    local ready = c.ready and not f.pending
    local row = f.selected
    local removed = row and row.state == "removed"
    f.reload:SetEnabled(not f.pending)
    f.add:SetEnabled(ready and true or false)
    f.toggle:SetText(removed and T("admin.restore") or row and row.state == "disabled" and T("admin.enable") or T("admin.disable"))
    f.toggle:SetEnabled(ready and row ~= nil or false)
    f.archive:SetEnabled(ready and row ~= nil and not removed or false)
    f.details:SetText(row and (row.name .. "    " .. row.detail) or T("admin.select"))
    f.details:SetTooltip(f.details:GetText())
    if f.form then
        for _, control in ipairs(f.form.controls) do
            control:SetEnabled(ready and not control.locked and not control.fixed or false)
        end
        f.form.cancel:SetEnabled(not f.pending)
    end
end

local function refresh(f, reset)
    local list = f.list
    local scroll = reset and 0 or list.VBar:GetScroll()
    local rows = c.Rows(f.group)
    local needle = lower(f.search:GetText()):match("^%s*(.-)%s*$")
    list:Clear()
    f.selected = nil
    local count = 0
    for _, row in ipairs(rows) do
        local source = row.custom and T("admin.server") or T("admin.builtin")
        -- Keep the catalog IDs, names and details identical to ULX and the
        -- console. Accept both the displayed status and the command token.
        local state = T("admin." .. row.state)
        local text = table.concat({row.id, row.name, row.state,
            logical(state), logical(source), row.detail}, " ")
        if lower(text):find(needle, 1, true) then
            local line = list:AddLine(row.id, row.name, state, source, row.detail)
            line.row = row
            -- Filtering or a catalog update can change the display index.
            if row.key == f.key then
                line:SetSelected(true)
                f.selected = row
            end
            count = count + 1
        end
    end
    list.VBar:SetScroll(scroll)
    f.count:SetText(count == 0 and T("admin.empty") or T("admin.matches", count, #rows))
    actions(f)
end

local function send(f, action, value)
    if current() ~= f or f.pending or (not c.ready and action ~= "list") then return end
    local ok, err = c.Send(action == "list" and "badge" or f.group, action, value)
    if not ok then return note(f, err and resultText(err) or T("admin.failure"), true) end
    -- A content sync or a changed filter can replace the selected row
    -- before the result arrives. Keep only the fields used by its message.
    f.pending = {action=action, group=f.group, name=f.selected and f.selected.name,
        file=type(value) == "table" and value.file or nil}
    note(f, action == "list" and T("admin.catalog") or T("admin.saving"))
    actions(f)
end

local function layout(f)
    f.sw, f.sh = ScrW(), ScrH()
    local w, h = math.min(832, f.sw-16), math.min(590, f.sh-20)
    f:SetSize(w,h)
    f:Center()
    w, h = w-16, h-38
    place(f.body,8,30,w,h)
    place(f.status,12,h-41,w-24,36)
    h = h-46
    place(f.page,0,0,w,h)
    place(f.category,10,10,160,26)
    place(f.search,178,10,w-334,26)
    place(f.clear,w-150,10,28,26)
    place(f.reload,w-116,10,106,26)
    place(f.list,10,44,w-20,h-126)
    place(f.details,12,h-78,w-24,32)
    place(f.count,12,h-38,w-390,28)
    place(f.toggle,w-376,h-38,124,28)
    place(f.archive,w-246,h-38,116,28)
    place(f.add,w-124,h-38,114,28)
    if f.form then
        local form = f.form
        place(form,math.floor((w-566)/2),math.floor((h-form.height)/2),566,form.height)
    end
end

local function browse(f)
    if f.form then f.form:Remove() end
    f.form = nil
    f.page:SetVisible(true)
    refresh(f)
    note(f, T("admin.instant"))
end

local function dialog(f, title, hint, height)
    local form = vgui.Create("DPanel", f.body)
    f.form, form.height, form.controls = form, height, {}
    f.page:SetVisible(false)
    place(label(form,title,true),16,8,534,24)
    local description = label(form,hint)
    ui.WrapLabel(description, true)
    place(description,16,32,534,46)
    form.cancel = button(form,T("common.cancel"),"cross",T("admin.back"),function()
        if current() == f and f.form == form and not f.pending then browse(f) end
    end)
    place(form.cancel,16,height-44,118,28)
    note(f, "")
    layout(f)
    return form
end

local function remove(f, row)
    local shop = c.ranges[f.group]
    local warning = shop and T("admin.remove_shop")
        or T("admin.remove_entry")
    local form = dialog(f, T("admin.ask", row.name), warning, shop and 226 or 134)
    local function confirm(action, title, icon, tip, x)
        local b = button(form,title,icon,tip,function()
            if current() ~= f or f.form ~= form or f.pending then return end
            local now = f.selected
            if not now or now.key ~= row.key or now.id ~= row.id or now.name ~= row.name
                or now.state ~= row.state or now.item.price ~= row.item.price then
                browse(f)
                return note(f,T("admin.stale"),true)
            end
            send(f,action,tostring(row.id))
        end)
        form.controls[#form.controls+1] = b
        place(b,x,form.height-44,178,28)
    end
    if shop then
        place(label(form,T("admin.keep_hint")),16,81,534,22)
        local refund = label(form,T("admin.refund_hint", row.item.price),true)
        ui.WrapLabel(refund, true)
        place(refund,16,108,534,50)
        confirm("refund",T("admin.refund"),"coins",T("admin.refund_tip"),372)
    end
    confirm("remove",shop and T("admin.keep") or T("admin.remove"),"delete",T("admin.remove_tip"),shop and 186 or 372)
end

local function trim(text) return text:match("^%s*(.-)%s*$") end

local function readForm(form)
    local row = {}
    for key, input in pairs(form.fields) do
        local value = input.choice or trim(input:GetText())
        if not input.locked and value ~= "" then
            if input.min then
                local n = tonumber(value)
                if not n or n < input.min or n > input.max or (input.whole and n%1 ~= 0) then
                    return nil, T(input.whole and "admin.integer" or "admin.range", input.title, input.min, input.max)
                end
                value = n
            elseif key == "rgb" then
                local r,g,b = value:match("^(%d+)[ ,]+(%d+)[ ,]+(%d+)$")
                if not r or tonumber(r)>255 or tonumber(g)>255 or tonumber(b)>255 then
                    return nil, T("admin.rgb_error")
                end
                value = {tonumber(r),tonumber(g),tonumber(b)}
            end
            row[key] = value
        elseif input.required then
            return nil, T("admin.required", input.title)
        end
    end
    if row.file then
        if not GAMEMODE.PHSprays.CheckExtra({row.file}) then return nil, T("admin.invalid_spray") end
    end
    return row
end

local function add(f)
    local group = f.group
    local spray, dice = group == "spray", group == "rtd"
    local hint = spray and T("admin.spray_hint")
        or dice and T("admin.dice_hint")
        or T("admin.template_hint")
    local count = ({spray=1,rtd=5,badge=4,tag=5,death=5,hat=7,trail=7})[group]
    local form = dialog(f, T("admin.add_to", groupTitle(group)), hint, 138+count*30)
    form.fields = {}
    local function field(key, title, input)
        local y = 80+#form.controls*30
        place(label(form,title),16,y,148,24)
        place(input,168,y,382,24)
        input.title = title
        form.fields[key] = input
        form.controls[#form.controls+1] = input
        return input
    end
    local function text(key,title,hint,required,default,min,max,whole)
        local input = field(key,title,vgui.Create("DTextEntry",form))
        input:SetPlaceholderText(hint)
        if default then input:SetText(tostring(default)) end
        input.required, input.min, input.max, input.whole = required,min,max,whole
    end
    local function menu(key,title,choices,selected)
        local input = field(key,title,ui.Control("DComboBox",form))
        input:SetSortItems(false)
        local first = 1
        for i, choice in ipairs(choices) do
            input:AddChoice(choice[1],choice[2])
            if choice[2] == selected then first = i end
        end
        function input:OnSelect(_,_,value)
            self.choice = value
            if self.changed then self.changed(value) end
        end
        input:ChooseOptionID(first)
        return input
    end
    if spray then
        text("file",T("admin.file"),T("admin.file_example"),true)
    elseif dice then
        local effect = menu("effect",T("admin.effect"),{{T("admin.speed"),"speed"},{T("admin.jump"),"jump"},{T("admin.health"),"health"},
            {T("admin.incoming"),"incoming"},{T("admin.gravity"),"gravity"},{T("admin.outgoing"),"outgoing"}})
        local role = menu("role",T("admin.team"),{{T("admin.both"),"both"},{T("common.props"),"props"},{T("common.hunters"),"hunters"}})
        effect.changed = function(value)
            local index = ({incoming=2,gravity=2,outgoing=3})[value]
            if index then role:ChooseOptionID(index) end
            role.fixed = index ~= nil
            role:SetEnabled(not index)
        end
        text("percent",T("admin.percent"),T("admin.number_hint", 5, 30),true,15,5,30,true)
        text("benefit",T("admin.benefit"),"Quick Dash",true)
        text("drawback",T("admin.drawback"),"Slow Crawl",true)
    else
        local choices = {}
        for _, row in ipairs(c.Rows(group)) do
            local item = row.item
            if not item.base and not item.tf2 and not item.personal then
                choices[#choices+1] = {row.name, row.id}
            end
        end
        local base = menu("base",T("admin.template"),choices,f.selected and f.selected.id)
        text("name",T("admin.name"),T("admin.length", group == "tag" and 12 or 14),true)
        text("price",T("admin.price"),T("admin.number_hint", 1, 99999),true,25,1,99999,true)
        text("icon",T("admin.icon"),"icon16/star.png")
        if group == "hat" then
            text("model",T("admin.model"),"models/props_junk/watermelon01.mdl")
            text("scale",T("admin.scale"),T("admin.number_hint", 0.05, 1),false,nil,0.05,1)
            text("height",T("admin.height"),T("admin.number_hint", -6, 24),false,nil,-6,24)
        elseif group ~= "badge" then
            text("rgb",T("admin.rgb"),"255 170 30")
            if group == "trail" then
                text("width",T("admin.width"),T("admin.number_hint", 2, 24),false,nil,2,24)
                text("material",T("admin.material"),"trails/laser")
            elseif group == "death" then
                base.changed = function(id)
                    form.fields.rgb.locked = id == 23
                    form.fields.rgb:SetEnabled(id ~= 23)
                end
                base.changed(base.choice)
            end
        end
    end
    local save = button(form,dice and T("admin.pair") or T("admin.add"),"add",T("admin.save_server"),function()
        if current() ~= f or f.form ~= form or f.pending then return end
        local values, err = readForm(form)
        if not values then return note(f,err,true) end
        send(f,"add",values)
    end)
    place(save,404,form.height-44,146,28)
    form.controls[#form.controls+1] = save
    GAMEMODE.PHApplyFonts(form)
end

function GM:OpenContentEditor()
    if not self:CanEditServerSettings() then return end
    local f = current()
    if f then ui.Popup(f) return f end
    f = vgui.Create("DFrame")
    self.PHContentEditor = f
    f:SetSkin("Default")
    f:SetTitle(T("admin.title"))
    f:SetIcon("icon16/box.png")
    f:SetScreenLock(true)
    f.body = vgui.Create("DPanel",f)
    f.status = label(f.body,"")
    ui.WrapLabel(f.status, true)
    local page = vgui.Create("DPanel",f.body)
    f.page, f.group = page, "badge"
    f.category = ui.Control("DComboBox",page)
    f.category:SetSortItems(false)
    for _, group in ipairs(c.groups) do f.category:AddChoice(groupTitle(group),group) end
    f.category:ChooseOptionID(1)
    function f.category:OnSelect(_,_,group)
        if f.group == group then return end
        f.group, f.key = group, nil
        f.search:SetText("")
        refresh(f,true)
    end
    f.search = vgui.Create("DTextEntry",page)
    f.search:SetPlaceholderText(T("admin.search"))
    f.search:SetUpdateOnType(true)
    f.search.OnValueChange = function() refresh(f,true) end
    f.clear = button(page,"","cross",T("menu.model.clear"),function()
        f.search:SetText("")
        refresh(f,true)
    end)
    f.reload = button(page,T("admin.reload"),"arrow_rotate_clockwise",T("admin.refresh"),function() send(f,"list","") end)
    f.list = ui.Control("DListView",page)
    f.list:SetMultiSelect(false)
    f.list:SetSortable(false)
    f.list:SetDataHeight(23)
    f.list:AddColumn("ID"):SetFixedWidth(42)
    f.list:AddColumn(T("admin.name")):SetFixedWidth(160)
    f.list:AddColumn(T("admin.status")):SetFixedWidth(78)
    f.list:AddColumn(T("admin.source")):SetFixedWidth(76)
    f.list:AddColumn(T("admin.details"))
    function f.list:OnRowSelected(index,line)
        if current() ~= f or self:GetLine(index) ~= line or f.form then return end
        f.key, f.selected = line.row.key, line.row
        actions(f)
    end
    f.details = label(page,"",true)
    ui.WrapLabel(f.details, true)
    f.count = label(page,"")
    f.toggle = button(page,T("admin.disable"),nil,T("admin.toggle_tip"),function()
        local row = f.selected
        if not row or f.form then return end
        local action = ({enabled="disable",disabled="enable",removed="restore"})[row.state]
        send(f,action,tostring(row.id))
    end)
    f.archive = button(page,T("admin.remove") .. "...","delete",T("admin.review_remove"),function()
        local row = f.selected
        if current() == f and not f.pending and c.ready and not f.form and row and row.state ~= "removed" then remove(f,row) end
    end)
    f.add = button(page,T("admin.add") .. "...","add",T("admin.new"),function()
        if current() == f and not f.pending and c.ready and not f.form then add(f) end
    end)
    function f:OnClose()
        if GAMEMODE.PHContentEditor == self then GAMEMODE.PHContentEditor = nil end
    end
    f.OnRemove = f.OnClose
    local baseThink = f.Think
    function f:Think()
        baseThink(self)
        if current() ~= self or GetGlobalBool("InGamemodeVote",false) then return self:Close() end
        if self.sw ~= ScrW() or self.sh ~= ScrH() then layout(self) end
    end
    layout(f)
    browse(f)
    ui.Popup(f)
    send(f,"list","")
    return f
end

local function changed()
    local f = current()
    if f then refresh(f) end
end
hook.Add("PHContentChanged","PH_ContentEditor",changed)
hook.Add("PHSprayCatalogReady","PH_ContentEditor",function()
    local f = current()
    if f and f.group == "spray" then refresh(f) end
end)
hook.Add("PHContentResult","PH_ContentEditor",function(ok,message)
    local f = current()
    if not f or not f.pending then return end
    local text = resultText(message, f.pending)
    f.pending = nil
    if ok and f.form then browse(f) else refresh(f) end
    note(f,text,not ok)
end)
