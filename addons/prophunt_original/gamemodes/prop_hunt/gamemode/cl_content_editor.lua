-- Stock Derma, separate from the nine-field gameplay draft on the F1 tab.
local c, ui = GM.PHContent, GM.PHDerma
local label, button, place = ui.DefaultLabel, ui.ButtonWithTip, ui.Place

local function current()
    local f = GAMEMODE.PHContentEditor
    if IsValid(f) and GAMEMODE:CanEditServerSettings() then return f end
end

local function note(f, text, failed)
    f.status:SetText(text)
    f.status:SetTooltip(text)
    f.status:SetTextColor(failed and Color(140,28,24) or Color(36,36,36))
end

local function actions(f)
    local ready = c.ready and not f.pending
    local row = f.selected
    local removed = row and row.state == "removed"
    f.reload:SetEnabled(not f.pending)
    f.add:SetEnabled(ready and true or false)
    f.toggle:SetText(removed and "Restore" or row and row.state == "disabled" and "Enable" or "Disable")
    f.toggle:SetEnabled(ready and row ~= nil or false)
    f.archive:SetEnabled(ready and row ~= nil and not removed or false)
    f.details:SetText(row and (row.name .. "    " .. row.detail) or "Select a row to manage it.")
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
    local needle = f.search:GetText():lower():match("^%s*(.-)%s*$")
    list:Clear()
    f.selected = nil
    local count = 0
    for _, row in ipairs(rows) do
        local source = row.custom and "Server" or "Built-in"
        local text = table.concat({row.id, row.name, row.state, source, row.detail}, " ")
        if text:lower():find(needle, 1, true) then
            local state = row.state:gsub("^%l", string.upper)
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
    f.count:SetText(count == 0 and "No matching entries." or count .. " of " .. #rows .. " entries")
    actions(f)
end

local function send(f, action, value)
    if current() ~= f or f.pending or (not c.ready and action ~= "list") then return end
    local ok, err = c.Send(action == "list" and "badge" or f.group, action, value)
    if not ok then return note(f, err or "Could not reach the server. Reload and try again.", true) end
    f.pending = action
    note(f, action == "list" and "Loading server content..." or "Saving changes...")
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
    place(f.search,178,10,w-320,26)
    place(f.clear,w-136,10,28,26)
    place(f.reload,w-102,10,92,26)
    place(f.list,10,44,w-20,h-126)
    place(f.details,12,h-78,w-24,32)
    place(f.count,12,h-38,w-344,28)
    place(f.toggle,w-328,h-38,100,28)
    place(f.archive,w-221,h-38,102,28)
    place(f.add,w-112,h-38,102,28)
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
    note(f, "Changes apply immediately. Disabling a shop item keeps players' purchases.")
end

local function dialog(f, title, hint, height)
    local form = vgui.Create("DPanel", f.body)
    f.form, form.height, form.controls = form, height, {}
    f.page:SetVisible(false)
    place(label(form,title,true),16,10,534,24)
    local description = label(form,hint)
    description:SetWrap(true)
    place(description,16,35,534,40)
    form.cancel = button(form,"Cancel","cross","Return without saving",function()
        if current() == f and f.form == form and not f.pending then browse(f) end
    end)
    place(form.cancel,16,height-44,90,28)
    note(f, "")
    layout(f)
    return form
end

local function remove(f, row)
    local shop = c.ranges[f.group]
    local warning = shop and "Remove this item from the shop and stop players using it. Choose what happens to existing purchases."
        or "Players will no longer be able to use this entry. You can restore it from the list."
    local form = dialog(f, "Remove " .. row.name .. "?", warning, shop and 226 or 134)
    local function confirm(action, title, icon, tip, x)
        local b = button(form,title,icon,tip,function()
            if current() ~= f or f.form ~= form or f.pending then return end
            local now = f.selected
            if not now or now.key ~= row.key or now.id ~= row.id or now.name ~= row.name
                or now.state ~= row.state or now.item.price ~= row.item.price then
                browse(f)
                return note(f,"The entry changed. Review it before removing it.",true)
            end
            send(f,action,tostring(row.id))
        end)
        form.controls[#form.controls+1] = b
        place(b,x,form.height-44,178,28)
    end
    if shop then
        place(label(form,"Keep ownership to let owners use the item again if you restore it."),16,81,534,22)
        local refund = label(form,"Refunds end ownership and return the price paid, or " .. row.item.price ..
            " GPoints for older purchases. Restoring the item won't reverse refunds.",true)
        refund:SetWrap(true)
        place(refund,16,108,534,50)
        confirm("refund","Remove and refund","coins","Cancel purchases and refund owners",372)
    end
    confirm("remove",shop and "Remove, keep ownership" or "Remove","delete","Remove this entry",shop and 186 or 372)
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
                    return nil, input.title .. " must be " .. (input.whole and "a whole number " or "") ..
                        "between " .. input.min .. " and " .. input.max .. "."
                end
                value = n
            elseif key == "rgb" then
                local r,g,b = value:match("^(%d+)[ ,]+(%d+)[ ,]+(%d+)$")
                if not r or tonumber(r)>255 or tonumber(g)>255 or tonumber(b)>255 then
                    return nil, "Enter red, green and blue as three numbers from 0 to 255."
                end
                value = {tonumber(r),tonumber(g),tonumber(b)}
            end
            row[key] = value
        elseif input.required then
            return nil, "Enter a value for " .. input.title .. "."
        end
    end
    if row.file then
        local ok, err = GAMEMODE.PHSprays.CheckExtra({row.file})
        if not ok then return nil, err end
    end
    return row
end

local function add(f)
    local group = f.group
    local spray, dice = group == "spray", group == "rtd"
    local hint = spray and "Mount the file on the server under materials/prop_hunt/sprays/ in one subfolder. Players may need to reconnect to download it."
        or dice and "Add a pair of outcomes. Give each a unique name up to 16 characters long. Some effects are limited to one team."
        or "Choose a built-in template. Give the item a new name and price. Leave optional fields blank to keep the template's settings."
    local count = ({spray=1,rtd=5,badge=4,tag=5,death=5,hat=7,trail=7})[group]
    local form = dialog(f, "Add to " .. c.titles[group], hint, 138+count*30)
    form.fields = {}
    local function field(key, title, input)
        local y = 80+#form.controls*30
        place(label(form,title),16,y,134,24)
        place(input,154,y,396,24)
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
        local input = field(key,title,vgui.Create("DComboBox",form))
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
        text("file","File","extras/bird.png or extras/bird.vmt",true)
    elseif dice then
        local effect = menu("effect","Effect",{{"Movement speed","speed"},{"Jump power","jump"},{"Health","health"},
            {"Damage taken by Props","incoming"},{"Gravity for Props","gravity"},{"Damage dealt by Hunters","outgoing"}})
        local role = menu("role","Team",{{"Both teams","both"},{"Props","props"},{"Hunters","hunters"}})
        effect.changed = function(value)
            local index = ({incoming=2,gravity=2,outgoing=3})[value]
            if index then role:ChooseOptionID(index) end
            role.fixed = index ~= nil
            role:SetEnabled(not index)
        end
        text("percent","Change (%)","5 to 30",true,15,5,30,true)
        text("benefit","Benefit name","Quick Dash",true)
        text("drawback","Drawback name","Slow Crawl",true)
    else
        local choices = {}
        for _, row in ipairs(c.Rows(group)) do
            local item = row.item
            if not item.base and not item.tf2 and not item.personal then
                choices[#choices+1] = {row.name, row.id}
            end
        end
        local base = menu("base","Template",choices,f.selected and f.selected.id)
        text("name","Name",group == "tag" and "Up to 12 characters" or "Up to 14 characters",true)
        text("price","Price (GPoints)","1 to 99999",true,25,1,99999,true)
        text("icon","Icon (optional)","icon16/star.png")
        if group == "hat" then
            text("model","Model (optional)","models/props_junk/watermelon01.mdl")
            text("scale","Scale (optional)","0.05 to 1",false,nil,0.05,1)
            text("height","Height (optional)","-6 to 24",false,nil,-6,24)
        elseif group ~= "badge" then
            text("rgb","RGB (optional)","255 170 30")
            if group == "trail" then
                text("width","Width (optional)","2 to 24",false,nil,2,24)
                text("material","Material (optional)","trails/laser")
            elseif group == "death" then
                base.changed = function(id)
                    form.fields.rgb.locked = id == 23
                    form.fields.rgb:SetEnabled(id ~= 23)
                end
                base.changed(base.choice)
            end
        end
    end
    local save = button(form,dice and "Add pair" or "Add","add","Save to the server",function()
        if current() ~= f or f.form ~= form or f.pending then return end
        local values, err = readForm(form)
        if not values then return note(f,err,true) end
        send(f,"add",values)
    end)
    place(save,434,form.height-44,116,28)
    form.controls[#form.controls+1] = save
end

function GM:OpenContentEditor()
    if not self:CanEditServerSettings() then return end
    local f = current()
    if f then f:MakePopup() return f end
    f = vgui.Create("DFrame")
    self.PHContentEditor = f
    f:SetSkin("Default")
    f:SetTitle("Manage server content")
    f:SetIcon("icon16/box.png")
    f:SetScreenLock(true)
    f.body = vgui.Create("DPanel",f)
    f.status = label(f.body,"")
    f.status:SetWrap(true)
    local page = vgui.Create("DPanel",f.body)
    f.page, f.group = page, "badge"
    f.category = vgui.Create("DComboBox",page)
    f.category:SetSortItems(false)
    for _, group in ipairs(c.groups) do f.category:AddChoice(c.titles[group],group) end
    f.category:ChooseOptionID(1)
    function f.category:OnSelect(_,_,group)
        if f.group == group then return end
        f.group, f.key = group, nil
        f.search:SetText("")
        refresh(f,true)
    end
    f.search = vgui.Create("DTextEntry",page)
    f.search:SetPlaceholderText("Search by name, ID, status or details")
    f.search:SetUpdateOnType(true)
    f.search.OnValueChange = function() refresh(f,true) end
    f.clear = button(page,"","cross","Clear search",function()
        f.search:SetText("")
        refresh(f,true)
    end)
    f.reload = button(page,"Reload","arrow_rotate_clockwise","Refresh all content",function() send(f,"list","") end)
    f.list = vgui.Create("DListView",page)
    f.list:SetMultiSelect(false)
    f.list:SetSortable(false)
    f.list:SetDataHeight(23)
    f.list:AddColumn("ID"):SetFixedWidth(42)
    f.list:AddColumn("Name"):SetFixedWidth(160)
    f.list:AddColumn("Status"):SetFixedWidth(78)
    f.list:AddColumn("Source"):SetFixedWidth(76)
    f.list:AddColumn("Details")
    function f.list:OnRowSelected(index,line)
        if current() ~= f or self:GetLine(index) ~= line or f.form then return end
        f.key, f.selected = line.row.key, line.row
        actions(f)
    end
    f.details = label(page,"",true)
    f.details:SetWrap(true)
    f.count = label(page,"")
    f.toggle = button(page,"Disable",nil,"Change availability without changing ownership",function()
        local row = f.selected
        if not row or f.form then return end
        local action = ({enabled="disable",disabled="enable",removed="restore"})[row.state]
        send(f,action,tostring(row.id))
    end)
    f.archive = button(page,"Remove...","delete","Review removal options",function()
        local row = f.selected
        if current() == f and not f.pending and c.ready and not f.form and row and row.state ~= "removed" then remove(f,row) end
    end)
    f.add = button(page,"Add...","add","Create a new entry",function()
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
    f:MakePopup()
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
    f.pending = nil
    if ok and f.form then browse(f) else refresh(f) end
    note(f,message,not ok)
end)
