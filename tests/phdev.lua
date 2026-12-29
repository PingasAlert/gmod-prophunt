-- Run with Lua 5.4 from the repository root. These checks simulate the two
-- Lua realms and Derma events. Dedicated server timing is tested separately.
local source = "addons/ph_dev_menu/lua/"
local original = "addons/prophunt_original/"
local mode = original .. "gamemodes/prop_hunt/gamemode/"
local function noop() end
local function copy(t)
    local result = {}
    for k,v in pairs(t) do result[k] = v end
    return result
end
local now, lan, messages = 10, true, {}
local function actor(id, role)
    return {
        UserID = function() return id end, IsBot = function() return false end,
        IsSuperAdmin = function() return role == "superadmin" end,
        IsListenServerHost = function() return false end,
        IsPlayer = function() return true end, ChatPrint = noop
    }
end
local owner, guest = actor(4, "superadmin"), actor(5, "user")
-- Stand-in for Garry's Mod JSON serialization. The dedicated test uses real JSON.
local records, replicated, serial = {}, {}, 0
local function encode(values)
    serial = serial + 1
    local id = "{" .. serial .. "}"
    records[id] = copy(values)
    return id
end
local function realm(server, files)
    local r = setmetatable({ SERVER = server, CLIENT = not server }, {__index = _G})
    r.receivers, r.commands, r.hooks = {}, {}, {}
    r.engine = {ActiveGamemode = function() return "prop_hunt" end}
    r.GAMEMODE = {Name = "Prop Hunt (Hide'n'Seek)", RoundLength = 300, RoundPostLength = 8,
        RefreshPropHuntHelp = noop, InRound = function() return true end}
    r.player = {GetHumans = function() return {owner, guest} end}
    r.IsValid = function(p) return p and not p.removed end
    r.GetConVar = function() return {GetBool = function() return lan end} end
    r.util = {AddNetworkString = noop, TableToJSON = encode,
        JSONToTable = function(id) return records[id] and copy(records[id]) end}
    r.table = setmetatable({ Copy = copy }, {__index = table})
    r.files = files or {}
    r.file = {
        Exists = function(name, realm)
            return (realm == "LUA" and name == "prop_hunt/settings.lua") or r.files[name] ~= nil
        end,
        Read = function(name) return r.files[name] end,
        Write = function(name, value) r.files[name] = value end,
        CreateDir = noop
    }
    r.RealTime = function() return now end
    r.CurTime = r.RealTime
    r.GetGlobalFloat = function(key) return key == "RoundEndTime" and 300 or 0 end
    r.GetGlobalBool = function() return true end
    r.GetGlobalInt = function(_, fallback) return fallback end
    r.SetGlobalString = function(key, value) replicated[key] = value end
    r.SetGlobalInt = function(key, value) replicated[key] = value end
    r.GetGlobalString = function(key, fallback) return replicated[key] or fallback end
    r.hook = {Add = function(_, key, fn) r.hooks[key] = fn end}
    r.concommand = {Add = function(key, fn) r.commands[key] = fn end}
    r.AddCSLuaFile = noop
    r.game = { GetMap = function() return "gm_construct" end }
    local packet
    local function write(value, size)
        packet.bits = packet.bits + (size or 0)
        table.insert(packet.items, value)
    end
    local function read() return table.remove(packet.items, 1) end
    local function send() messages[#messages + 1] = packet end
    r.net = {
        Start = function(name) packet = {name = name, items = {}, bits = 0} end,
        Send = send, SendToServer = send,
        Receive = function(name, fn) r.receivers[name] = fn end,
        WriteString = function(value) write(value, (#value + 1) * 8) end,
        WriteUInt = write, WriteBool = function(value) write(value, 1) end,
        ReadUInt = read, ReadString = read, ReadBool = read
    }
    function r.deliver(to)
        packet = assert(table.remove(messages, 1), "missing message")
        r.receivers[packet.name](packet.bits, to)
    end
    r.include = function(path)
        local dir = path == "prop_hunt/settings.lua" and (original .. "lua/") or source
        return assert(loadfile(dir .. path, "t", r))()
    end
    assert(loadfile(mode .. "sh_config.lua", "t", r))()
    r.GAMEMODE.RoundLength, r.GAMEMODE.RoundPostLength = r.ROUND_TIME, r.ROUND_POST_TIME
    if server then assert(loadfile(mode .. "sv_config.lua", "t", r))() end
    return r
end

local s, c = realm(true), realm(false)
local nodes, buttons = {}, {}
c.ScrW, c.ScrH = function() return 1280 end, function() return 720 end
c.Color = function(...) return {...} end
c.surface = {CreateFont = noop, SetDrawColor = noop, DrawRect = noop}
c.TEXT_ALIGN_LEFT, c.TEXT_ALIGN_CENTER, c.TEXT_ALIGN_RIGHT = 0, 1, 2
c.math = setmetatable({Clamp = function(v, low, high) return math.max(low, math.min(v, high)) end,
    Round = function(n) return math.floor(n + 0.5) end}, {__index = math})
local painting, clockText, roundText, autoText
c.draw = { RoundedBox = noop, SimpleText = function(text, font)
    if font == "PHDev.Clock" then clockText = text end
    if font == "PHDev.Key" and text:match("^ROUND %d") then roundText = text end
    if painting.kind == "DButton" then buttons[text] = painting end
    if text == "+" then painting.parent.addButton = painting end
    if text == "-" then painting.parent.subtractButton = painting end
    if text == "Auto-taunt interval" then painting.auto = true
    elseif painting.auto then autoText = text end
end }
local widget = {
    SetMouseInputEnabled = noop, SetCursor = noop, SetTitle = noop,
    MouseCapture = function(self,active) self.captured = active end,
    OnMouseReleased = function(self)
        assert(self.Dragging, "released an idle control during layout")
        self.Dragging = nil
        self:MouseCapture(false)
    end,
    GetVBar = function(self) return self.vbar end,
    ShowCloseButton = noop, SetScreenLock = noop, MakePopup = noop, SetTooltip = noop,
    SetFont = noop, SetContentAlignment = noop, SetTextColor = noop,
    SetText = function(self,text) self.text = text end, GetText = function(self) return self.text end,
    SetWrap = function(self,wrap) self.wrap = wrap end,
    SetSize = function(self,w,h) self.w,self.h = w,h end,
    SetWide = function(self,w) self.w = w end,
    SetPos = function(self,x,y) self.x,self.y = x,y end,
    GetCanvas = function(self) return self end, IsHovered = function() return false end,
    GetWide = function(self) return self.w end, CursorPos = function(self) return self.pointer,0 end,
    IsEnabled = function(self) return self.enabled ~= false end,
    SetEnabled = function(self,b) self.enabled = b end,
    Remove = function(self) self.removed = true end
}
c.MOUSE_LEFT = 1
c.vgui = {Create = function(kind,parent)
    local p = setmetatable({kind = kind,parent = parent}, {__index = widget})
    if kind == "DScrollPanel" then p.vbar = setmetatable({}, {__index = widget}) end
    nodes[#nodes+1] = p
    return p
end}
local function paint()
    for _,p in ipairs(nodes) do
        painting = p
        if p.Think then p:Think() end
        if p.Paint then p:Paint(p.w,p.h) end
    end
end

s.include("autorun/phdev_boot.lua")
c.include("autorun/phdev_boot.lua")
local D, ui = s.PHDevMenu, c.PHDevMenu
local config = s.GAMEMODE.PHConfig
assert(s.HUNTER_KILL_BONUS == 100 and config.values.reward == 100)
assert(s.AUTO_TAUNT_DELAY == 45 and config.values.autoTaunt == 45)
assert(#D.fields == 9 and D.fields[6].key == "reward" and D.fields[7].key == "hunterHealth"
    and D.fields[8].key == "hunterGrenades" and D.fields[9].key == "autoTaunt", "retain the wire order")
assert(D.allowed(owner) and not D.allowed(guest))
lan = false
assert(not D.allowed(owner))
s.commands.phdev(owner)
assert(#messages == 0)
lan = true
-- During a live upgrade either menu or the map's settings can be stale.
local function legacyFields(fields)
    local old = copy(fields)
    old[9] = nil
    return old
end
local currentFields = D.fields
D.fields = legacyFields(D.fields)
s.commands.phdev(owner)
assert(#messages == 0, "do not send an eight-field state on the new channel")
D.fields = currentFields
for _, values in ipairs({config.values, config.initial}) do
    local interval = values.autoTaunt
    values.autoTaunt = nil
    s.commands.phdev(owner)
    assert(#messages == 0, "both state arrays must be ready before sending")
    values.autoTaunt = interval
end
currentFields = ui.fields
ui.fields = legacyFields(ui.fields)
s.commands.phdev(owner)
c.deliver()
assert(not ui.frame, "a stale client must not decode the expanded state")
ui.fields = currentFields
s.commands.phdev(owner)
messages[1].bits = 32 + 32 * 8 + 8
c.deliver()
assert(not ui.frame, "reject truncated state")
s.commands.phdev_grant(guest, "phdev_grant", {"5"})
assert(not D.allowed(guest), "a client cannot grant privileges")
s.commands.phdev_grant(nil, "phdev_grant", {"5"})
assert(D.allowed(guest))
c.deliver()
s.commands.phdev_revoke(nil, "phdev_revoke", {"5"})
c.deliver()
assert(not D.allowed(guest) and ui.frame.removed)
local removed = ui.frame
c.hooks["PHDev.Resize"]()
assert(ui.frame == removed and removed.removed and #messages == 0, "resize reopened a closed menu")
nodes = {}
s.commands.phdev(owner)
assert(messages[1].name == "PHDev.Open4", "old clients must not read a nine-field snapshot")
c.deliver()
paint()
assert(ui.model.draft.hide == 30 and ui.model.draft.reward == 100 and not buttons.Apply:IsEnabled())
assert(ui.model.draft.hunterHealth == 100 and ui.model.draft.hunterGrenades == 1)
assert(ui.model.draft.autoTaunt == 45 and autoText == "45 s")
-- Match Fretta's DHudCountdown with fractional time remaining and during pre-start.
local oldFloat, oldBool = c.GetGlobalFloat, c.GetGlobalBool
now = 10.25
paint()
assert(clockText == "04:49" and roundText:find("HIDING") and buttons["+30 s"]:IsEnabled())
c.GetGlobalFloat = function(key) return key == "RoundStartTime" and 14 or -1 end
paint()
assert(clockText == "00:03" and roundText:find("STARTING") and not buttons["-30 s"]:IsEnabled())
c.GetGlobalBool = function() return false end
paint()
assert(clockText == "--:--" and roundText:find("WAITING") and not buttons["+30 s"]:IsEnabled())
c.GetGlobalFloat, c.GetGlobalBool = oldFloat, oldBool
now = 38.1
paint()
assert(clockText == "04:21" and roundText:find("HUNTING") and buttons["-30 s"]:IsEnabled())
local function checkLayout(scrolling)
    local frame = ui.frame
    assert(frame.x >= 12 and frame.y >= 12 and math.abs(frame.x*2+frame.w-c.ScrW()) <= 1
        and math.abs(frame.y*2+frame.h-c.ScrH()) <= 1, "menu outside the new screen")
    local bars, status = {}, nil
    for _,p in ipairs(nodes) do
        if p.OnCursorMoved then bars[#bars+1] = p end
        if p.kind == "DLabel" then status = p end
        if p.parent then
            assert(p.x >= 0 and p.w > 0 and p.x+p.w <= p.parent.w, "clipped "..p.kind)
            assert(p.y >= 0 and p.h > 0 and (p.parent.kind == "DScrollPanel" or p.y+p.h <= p.parent.h),
                "control outside "..p.parent.kind)
        end
    end
    assert(#bars == 9, "show both Hunter settings and both taunt controls")
    -- Wire order and visual order differ. Exercise controls in top-to-bottom order.
    table.sort(bars, function(a,b) return a.parent.y < b.parent.y end)
    local body = bars[1].parent.parent
    local scroll = body.parent
    assert(scroll.kind == "DScrollPanel" and (body.h > scroll.h) == scrolling)
    assert(body.w <= scroll.w - (scrolling and 16 or 0), "leave room for scrollbar")
    assert(scroll.y + scroll.h <= buttons.Apply.parent.y, "keep the footer visible")
    assert(status.parent == buttons.Apply.parent and status.wrap and status.h >= 45)
    local edge = status.x + status.w
    for _,name in ipairs({"Defaults", "Revert", "Apply"}) do
        local button = buttons[name]
        assert(edge+8 <= button.x, "status or previous button covers "..name)
        edge = button.x + button.w
    end
    local bottom = 0
    for _, bar in ipairs(bars) do
        local row = bar.parent
        assert(row.y >= bottom and row.w <= body.w, "overlapping setting rows")
        assert(bar.y >= 0 and bar.y + bar.h <= row.h and bar.w > 16, "clipped slider")
        assert(bar.x+bar.w < row.subtractButton.x and row.addButton.x+row.addButton.w == row.w,
            "slider and stepper layout")
        bottom = row.y + row.h
    end
    local hull = buttons["Show my prop's movement bounds"]
    assert(hull.parent == body and hull.y >= bottom and hull.y + hull.h <= body.h, "clipped hull toggle")
    return bars, status, scroll:GetVBar()
end
local function resize(w,h,scrolling)
    local frame,model,count,packets = ui.frame,ui.model,#nodes,#messages
    local draft,version,note,pending,hull = model.draft,model.version,model.note,model.pending,ui.showHull
    c.ScrW, c.ScrH = function() return w end, function() return h end
    c.hooks["PHDev.Resize"]()
    paint()
    assert(ui.frame == frame and #nodes == count and c.IsValid(frame), "resize replaced or duplicated controls")
    assert(ui.model == model and model.draft == draft and model.version == version and model.note == note
        and model.pending == pending and ui.showHull == hull, "resize lost menu state")
    assert(#messages == packets, "resize sent a request")
    local _,status = checkLayout(scrolling)
    return status:GetText()
end
local sliders, _, scrollbar = checkLayout(false)
local function slide(i, fraction)
    local bar = sliders[i]
    bar.pointer = 8 + (bar:GetWide() - 16) * fraction
    bar:OnMousePressed(1)
    bar:OnMouseReleased()
    paint()
end
sliders[9].parent.addButton:DoClick()
assert(ui.model.draft.pause == 9)
slide(3, 0)
assert(ui.model.draft.taunt == 1)
slide(3, 1)
sliders[3].parent.addButton:DoClick()
assert(ui.model.draft.taunt == 30, "cap taunt cooldown at 30 seconds")
slide(4, 1)
sliders[4].parent.addButton:DoClick()
assert(ui.model.draft.autoTaunt == 600 and autoText == "600 s")
slide(4, 0)
sliders[4].parent.subtractButton:DoClick()
assert(ui.model.draft.autoTaunt == 0 and autoText == "Off")
sliders[4].parent.addButton:DoClick()
paint()
assert(ui.model.draft.autoTaunt == 1 and autoText == "1 s")
slide(5, 0)
slide(6, 1)
assert(ui.model.draft.hunterHealth == 1 and ui.model.draft.hunterGrenades == 3)
sliders[6].parent.addButton:DoClick()
assert(ui.model.draft.hunterGrenades == 3, "cap grenade stepper")
slide(2, 0.37)
assert(ui.model.draft.reward == 37 and buttons.Apply:IsEnabled())
buttons.Revert:DoClick()
assert(ui.model.draft.pause == 8 and ui.model.draft.reward == 100)
assert(ui.model.draft.hunterHealth == 100 and ui.model.draft.hunterGrenades == 1)
assert(ui.model.draft.taunt == 2 and ui.model.draft.autoTaunt == 45)
sliders[3].parent.addButton:DoClick()
paint()
assert(ui.model.draft.taunt == 3 and buttons.Apply:IsEnabled())
slide(1, 0.2)
assert(ui.model.draft.penalty == 10)
slide(2, 0)
assert(ui.model.draft.reward == 0)
slide(4, 0)
slide(5, 1)
slide(6, 0)
assert(ui.model.draft.hunterHealth == 200 and ui.model.draft.hunterGrenades == 0)
slide(7, 0)
assert(ui.model.draft.duration == 30 and not buttons.Apply:IsEnabled())
sliders[7]:OnMousePressed(1)
assert(resize(640,480,true) == "Leave 5 s to hunt after hiding.")
sliders[7].pointer = sliders[7]:GetWide()
sliders[7]:OnCursorMoved()
assert(not sliders[7].drag and not sliders[7].captured and ui.model.draft.duration == 30, "resize moved a held slider")
slide(8, 0)
assert(buttons.Apply:IsEnabled())
buttons["Show my prop's movement bounds"]:DoClick()
assert(ui.showHull)
ui.frame.Dragging = {200, 12}
ui.frame:MouseCapture(true)
resize(800,600,true)
assert(not ui.frame.Dragging and not ui.frame.captured, "window drag kept the old screen offsets")
scrollbar.Dragging = true
scrollbar:MouseCapture(true)
resize(1280,720,false)
assert(not scrollbar.Dragging and not scrollbar.captured, "hidden scrollbar kept the mouse")
for _,size in ipairs(dofile("tests/support/display_sizes.lua")) do
    local w,h = table.unpack(size)
    assert(resize(w,h,h<720) == "Apply changes this map only")
    assert(ui.model.draft.duration == 30 and ui.model.draft.hide == 3 and ui.model.saved.duration == 300)
    assert(buttons.Apply:IsEnabled())
end
ui.model.note = "hunterGrenades must be an integer from 0 to 3."
assert(resize(640,480,true) == ui.model.note, "long server response was lost")
buttons.Apply:DoClick()
assert(resize(1920,1080,false) == "Saving..." and not buttons.Apply:IsEnabled())
assert(messages[1].name == "PHDev.Apply" and messages[1].bits == 176)
assert(table.concat(messages[1].items, ",") == "0,10,3,30,3,8,0,200,0,0", "Apply wire order")
s.deliver(guest)
assert(#messages == 0 and config.version == 0)
-- Even authorized clients must send the complete current layout.
for _, items in ipairs({{0,10,2,30,3,8}, {0,10,2,30,3,8,0}, {0,10,2,30,3,8,0,100},
        {0,10,2,30,3,8,0,100,1}, {0,10,2,30,3,8,0,100,1,45,1}}) do
    messages[1] = {name = "PHDev.Apply", bits = 32 + 16 * (#items - 1), items = items}
    s.deliver(owner)
    assert(#messages == 0 and config.version == 0 and config.active.reward == 100)
    now = now + 1
end
-- A complete packet can still contain invalid values. Reject the entire
-- draft, including live penalty and reward changes, and return fresh state.
for _, items in ipairs({{0,10,2,30,3,8,0,0,1,45}, {0,10,2,30,3,8,0,201,1,45}, {0,10,2,30,3,8,0,100,4,45},
        {0,10,0,30,3,8,0,100,1,45}, {0,10,31,30,3,8,0,100,1,45}, {0,10,3,30,3,8,0,100,1,601}}) do
    messages[1] = {name = "PHDev.Apply", bits = 176, items = items}
    s.deliver(owner)
    local response = table.remove(messages, 1)
    assert(response.name == "PHDev.Result4" and response.items[1] == 0)
    assert(config.version == 0 and config.active.reward == 100 and config.active.penalty == 5)
    assert(config.active.taunt == 2 and s.TAUNT_DELAY == 2)
    assert(config.active.autoTaunt == 45 and s.AUTO_TAUNT_DELAY == 45)
    assert(config.values.hunterHealth == 100 and config.values.hunterGrenades == 1)
    now = now + 1
end
now = now + 3
paint()
buttons.Apply:DoClick()
s.deliver(owner)
assert(messages[1].name == "PHDev.Result4")
assert(resize(640,480,true) == "Saving..." and not buttons.Apply:IsEnabled())
c.deliver()
assert(resize(1280,720,false) == "Applied until the map changes." and not ui.model.pending and not buttons.Apply:IsEnabled())
assert(ui.model.version == 1 and config.values.duration == 30)
assert(ui.model.saved.reward == 0 and ui.model.initial.reward == 100)
assert(ui.model.saved.taunt == 3 and config.active.taunt == 3 and s.TAUNT_DELAY == 3, "taunt delay is live")
assert(ui.model.saved.autoTaunt == 0 and config.active.autoTaunt == 0 and s.AUTO_TAUNT_DELAY == 0)
assert(ui.model.saved.hunterHealth == 200 and ui.model.saved.hunterGrenades == 0)
assert(config.values.hunterHealth == 200 and config.values.hunterGrenades == 0)
assert(config.active.hunterHealth == 100 and config.active.hunterGrenades == 1, "loadout staged until next round")
assert(s.HUNTER_KILL_BONUS == 0 and config.active.reward == 0 and s.HUNTER_FIRE_PENALTY == 10)
assert(s.GAMEMODE.RoundLength == 300 and s.HUNTER_BLINDLOCK_TIME == 30)
local active = records[replicated["PHConfig.Active4"]]
assert(active.hide == 30 and active.reward == 0 and active.hunterHealth == 100 and active.hunterGrenades == 1)
assert(active.autoTaunt == 0, "replicate Off to late joiners")
local manualOnly = records[replicated["PHConfig.Active3"]]
assert(manualOnly.autoTaunt == nil and manualOnly.taunt == 3 and manualOnly.hunterGrenades == 1)
local oldClient = records[replicated["PHConfig.Active"]]
assert(oldClient.reward == 0 and oldClient.penalty == 10 and oldClient.hide == 30)
assert(active.taunt == 3 and oldClient.taunt == 3)
assert(oldClient.hunterHealth == nil and oldClient.hunterGrenades == nil, "keep six-field clients in sync")
assert(oldClient.autoTaunt == nil)
local late = realm(false)
-- Feature-only changes leave the nine-field snapshot byte-for-byte identical.
local originalFeatures = replicated["PHConfig.Features"]
local disabled = copy(records[originalFeatures])
assert(disabled.shop == 1 and active.shop == nil)
disabled.shop = 0
replicated["PHConfig.Features"] = encode(disabled)
local changes = {}
late.hook.Run = function(event, key, enabled)
    assert(event == "PHFeatureChanged" and key == "shop" and late.GAMEMODE.PHFeatures.shop == enabled)
    changes[#changes+1] = enabled
end
late.include("prop_hunt/settings.lua").bindClient()
late.hooks["PHConfig.Active"]()
assert(#changes == 1 and changes[1] == false, "late joiners receive disabled features")
replicated["PHConfig.Features"] = originalFeatures
late.hooks["PHConfig.Active"]()
late.hooks["PHConfig.Active"]()
assert(#changes == 2 and changes[2] == true, "deliver a switch-only edit exactly once")
-- Category switches share one snapshot, even when only those four change.
-- A client refreshing against an older server must also clear stale opt-outs.
local categories = {"badges", "trails", "deathEffects", "hats"}
local switches = copy(records[originalFeatures])
local observed = {}
late.hook.Run = function(event, key, enabled)
    assert(event == "PHFeatureChanged" and not observed[key])
    observed[key] = true
    for _, category in ipairs(categories) do
        assert(late.GAMEMODE.PHFeatures[category] == enabled, "partial category snapshot")
    end
end
for _, value in ipairs({0, 1}) do
    observed = {}
    for _, key in ipairs(categories) do switches[key] = value == 0 and 0 or nil end
    replicated["PHConfig.Features"] = encode(switches)
    late.hooks["PHConfig.Active"]()
    late.hooks["PHConfig.Active"]()
    for _, key in ipairs(categories) do
        assert(observed[key] and late.GAMEMODE.PHFeatures[key] == (value == 1) and active[key] == nil)
    end
end
replicated["PHConfig.Features"] = originalFeatures
late.hooks["PHConfig.Active"]()
assert(late.HUNTER_BLINDLOCK_TIME == 30 and late.ROUND_TIME == 300 and late.HUNTER_KILL_BONUS == 0)
assert(late.TAUNT_DELAY == 3 and late.AUTO_TAUNT_DELAY == 0)
assert(late.HUNTER_START_HEALTH == 100 and late.HUNTER_SMG_GRENADES == 1)
assert(not D.apply(config.initial, 0))
assert(config.active.reward == 0 and config.version == 1, "stale edits cannot re-enable rewards")
assert(config.active.autoTaunt == 0, "stale edits cannot re-enable automatic taunts")
config.startRound(s.GAMEMODE)
assert(s.GAMEMODE.RoundLength == 30 and records[replicated["PHConfig.Active3"]].hide == 3)
assert(s.AUTO_TAUNT_DELAY == 0 and records[replicated["PHConfig.Active4"]].hide == 3)
assert(s.HUNTER_START_HEALTH == 200 and s.HUNTER_SMG_GRENADES == 0)
late.hooks["PHConfig.Active"]()
assert(late.HUNTER_BLINDLOCK_TIME == 3 and late.GAMEMODE.RoundLength == 30 and late.HUNTER_KILL_BONUS == 0)
assert(late.HUNTER_START_HEALTH == 200 and late.HUNTER_SMG_GRENADES == 0)
late.ROUND_TIME = 300
late.HUNTER_KILL_BONUS = 100
late.hooks["PHConfig.Restore"]()
assert(late.ROUND_TIME == 30 and late.HUNTER_KILL_BONUS == 0)
s.HUNTER_BLINDLOCK_TIME = 30
s.hooks["PHConfig.Restore"]()
assert(s.HUNTER_BLINDLOCK_TIME == 3)
buttons.Defaults:DoClick()
assert(ui.model.draft.taunt == 2 and s.TAUNT_DELAY == 3, "defaults only stage the starting cooldown")
assert(ui.model.draft.autoTaunt == 45 and s.AUTO_TAUNT_DELAY == 0)
assert(ui.model.draft.hide == 30 and ui.model.draft.duration == 300 and ui.model.draft.reward == 100)
assert(ui.model.draft.hunterHealth == 100 and ui.model.draft.hunterGrenades == 1)
buttons.Revert:DoClick()
assert(ui.model.draft.taunt == 3 and ui.model.draft.autoTaunt == 0)
assert(ui.model.draft.reward == 0 and ui.model.draft.hunterHealth == 200 and ui.model.draft.hunterGrenades == 0)
buttons["+30 s"]:DoClick()
assert(messages[1].bits == 17)
s.deliver(guest)
assert(#messages == 0)
for _, size in ipairs({{800,600}, {640,480}}) do
    nodes, buttons = {}, {}
    c.ScrW, c.ScrH = function() return size[1] end, function() return size[2] end
    s.commands.phdev(owner)
    c.deliver()
    paint()
    checkLayout(true)
    assert(ui.model.draft.taunt == 3 and not buttons.Apply:IsEnabled())
    assert(ui.model.draft.autoTaunt == 0 and autoText == "Off")
end
local profile = "prop_hunt/settings.json"
assert(not next(s.files), "Apply should never write to disk")
s.commands.ph_config_save(owner)
assert(not next(s.files), "Only the server console may save")
s.commands.ph_config_save(nil)
local saved = s.files[profile]
assert(records[saved].reward == 0)
assert(records[saved].hunterHealth == 200 and records[saved].hunterGrenades == 0)
local fresh = realm(true, s.files)
local settings = fresh.GAMEMODE.PHConfig
assert(settings.version == 0 and fresh.ROUND_TIME == 30 and fresh.HUNTER_BLINDLOCK_TIME == 3)
assert(settings.initial.reward == 0 and fresh.HUNTER_KILL_BONUS == 0)
assert(settings.initial.taunt == 3 and fresh.TAUNT_DELAY == 3)
assert(records[saved].autoTaunt == 0 and settings.initial.autoTaunt == 0 and fresh.AUTO_TAUNT_DELAY == 0)
assert(fresh.HUNTER_START_HEALTH == 200 and fresh.HUNTER_SMG_GRENADES == 0)
for _, bad in ipairs({"broken", "{bad}", encode({oops = 1}), encode({penalty = -1}),
    encode({hunterHealth = 0}), encode({hunterHealth = 201}), encode({hunterHealth = 1.5}),
    encode({hunterGrenades = -1}), encode({hunterGrenades = 4}), encode({hunterGrenades = "1"}),
    encode({duration = 30, hide = 26}), encode({taunt = 1.5}), encode({hide = "10"}),
    encode({autoTaunt = -1}), encode({autoTaunt = 601}), encode({autoTaunt = 1.5}), encode({autoTaunt = "0"}),
    encode({reward = -1}), encode({reward = 101}), encode({reward = 1.5}), encode({reward = "5"})}) do
    s.files[profile] = bad
    fresh.commands.ph_config_reload(nil)
    assert(settings.version == 0 and fresh.ROUND_TIME == 30 and fresh.HUNTER_KILL_BONUS == 0)
    assert(settings.values.hunterHealth == 200 and settings.active.hunterGrenades == 0)
    assert(fresh.AUTO_TAUNT_DELAY == 0)
end
assert(realm(true, s.files).ROUND_TIME == 300)
s.files[profile] = encode({penalty = 8, duration = 120})
fresh.commands.ph_config_reload(owner)
assert(settings.version == 0)
fresh.commands.ph_config_reload(nil)
assert(fresh.HUNTER_FIRE_PENALTY == 8 and fresh.ROUND_TIME == 30 and settings.values.hide == 30)
assert(settings.values.hunterHealth == 100 and settings.values.hunterGrenades == 1)
assert(fresh.HUNTER_START_HEALTH == 200 and fresh.HUNTER_SMG_GRENADES == 0, "reload must wait for round start")
assert(fresh.HUNTER_KILL_BONUS == 100, "partial profiles inherit the map's default bonus")
assert(fresh.AUTO_TAUNT_DELAY == 45, "partial profiles inherit the default interval")
fresh.hooks["PHConfig.Restore"]()
assert(fresh.HUNTER_BLINDLOCK_TIME == 3)
settings.startRound(fresh.GAMEMODE)
assert(fresh.ROUND_TIME == 120 and fresh.HUNTER_BLINDLOCK_TIME == 30)
assert(fresh.HUNTER_START_HEALTH == 100 and fresh.HUNTER_SMG_GRENADES == 1)
s.files[profile] = saved
fresh.commands.ph_config_save(nil)
assert(s.files["prop_hunt/settings_previous.json"] == saved)

-- The gamemode works without the optional LAN add-on or ULX. The original
-- menu used to silently replace 30 and 600 with its default interval.
for _, interval in ipairs({0, 1, 30, 600}) do
    local server = realm(true, {[profile] = encode({autoTaunt = interval})})
    assert(server.AUTO_TAUNT_DELAY == interval and server.GAMEMODE.PHConfig.active.autoTaunt == interval)
    late.hooks["PHConfig.Active"]()
    assert(late.AUTO_TAUNT_DELAY == interval)
end

-- A five-field profile and an old server snapshot must still load after a client refresh.
local legacyJSON = encode({penalty = 7, taunt = 4, duration = 250, hide = 15, pause = 7})
local legacy = realm(true, {[profile] = legacyJSON})
local current = legacy.GAMEMODE.PHConfig
assert(legacy.HUNTER_KILL_BONUS == 100 and legacy.HUNTER_FIRE_PENALTY == 7 and legacy.ROUND_TIME == 250)
assert(legacy.AUTO_TAUNT_DELAY == 45)
replicated["PHConfig.Features"] = nil
replicated["PHConfig.Active4"] = nil
replicated["PHConfig.Active3"] = encode(manualOnly)
late.hooks["PHConfig.Active"]()
assert(late.AUTO_TAUNT_DELAY == 0 and late.TAUNT_DELAY == 3 and late.HUNTER_KILL_BONUS == 0)
replicated["PHConfig.Active3"] = nil
replicated["PHConfig.Active"] = legacyJSON
late.hooks["PHConfig.Active"]()
assert(late.HUNTER_KILL_BONUS == 100 and late.HUNTER_FIRE_PENALTY == 7 and late.ROUND_TIME == 250)
assert(legacy.TAUNT_DELAY == 4 and late.TAUNT_DELAY == 4)
assert(late.AUTO_TAUNT_DELAY == 0, "earlier servers have no automatic playback")
assert(late.HUNTER_START_HEALTH == 100 and late.HUNTER_SMG_GRENADES == 1)

-- Simulate a running map with queued times and the old in-memory storage format.
local tables = {"base", "initial", "values", "active"}
for _, key in ipairs(tables) do
    current[key].reward, current[key].hunterHealth, current[key].hunterGrenades = nil, nil, nil
    current[key].autoTaunt = nil
end
current.values.duration, current.values.hide, current.version = 180, 10, 7
legacy.HUNTER_KILL_BONUS = nil
-- A gamemode refresh creates a new GM while GAMEMODE still points at the old table.
legacy.GM = {RefreshPropHuntHelp = noop}
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(legacy.GM.PHConfig == current)
legacy.GAMEMODE, legacy.GM = legacy.GM, nil
assert(current.version == 8 and legacy.HUNTER_KILL_BONUS == 100)
for _, key in ipairs(tables) do
    assert(current[key].reward == 100 and current[key].hunterHealth == 100 and current[key].hunterGrenades == 1)
    assert(current[key].autoTaunt == 45)
end
assert(current.values.duration == 180 and current.values.hide == 10)
assert(legacy.ROUND_TIME == 250 and legacy.HUNTER_BLINDLOCK_TIME == 15)
local changed = copy(current.values)
changed.reward = 37
assert(not current.apply(changed, 7), "reject pre-upgrade drafts")
assert(current.apply(changed, 8))
assert(legacy.HUNTER_KILL_BONUS == 37 and legacy.ROUND_TIME == 250)
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(current.version == 9 and legacy.HUNTER_KILL_BONUS == 37, "upgrade only once")
current.startRound(legacy.GAMEMODE)
assert(legacy.ROUND_TIME == 180 and legacy.HUNTER_BLINDLOCK_TIME == 10 and legacy.HUNTER_KILL_BONUS == 37)

-- Phase 3.5 had the bonus but no loadout. A refresh must retain a zero
-- bonus and queued settings, including across a second refresh.
for _, key in ipairs(tables) do
    current[key].hunterHealth, current[key].hunterGrenades = nil, nil
    current[key].reward = 0
end
current.values.duration = 220
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(current.version == 10 and legacy.HUNTER_KILL_BONUS == 0 and legacy.ROUND_TIME == 180)
assert(current.values.duration == 220 and current.active.hunterHealth == 100 and current.base.hunterGrenades == 1)
changed = copy(current.values)
changed.hunterHealth, changed.hunterGrenades = 120, 0
assert(not current.apply(changed, 9) and current.apply(changed, 10))
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(current.version == 11 and current.values.hunterGrenades == 0 and current.active.hunterGrenades == 1)
assert(legacy.HUNTER_START_HEALTH == 100 and legacy.ROUND_TIME == 180)
current.startRound(legacy.GAMEMODE)
assert(legacy.HUNTER_START_HEALTH == 120 and legacy.HUNTER_SMG_GRENADES == 0 and legacy.ROUND_TIME == 220)

-- On an eight-field map, retain queued Hunter changes and reject old drafts.
for _, key in ipairs(tables) do current[key].autoTaunt = nil end
current.values.hunterHealth = 150
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(current.version == 12 and legacy.AUTO_TAUNT_DELAY == 45)
assert(current.values.hunterHealth == 150 and legacy.HUNTER_START_HEALTH == 120)
changed = copy(current.values)
changed.autoTaunt = 600
assert(not current.apply(changed, 11) and current.apply(changed, 12))
assert(legacy.AUTO_TAUNT_DELAY == 600 and legacy.HUNTER_START_HEALTH == 120)
assert(loadfile(mode .. "sv_config.lua", "t", legacy))()
assert(current.version == 13 and legacy.AUTO_TAUNT_DELAY == 600)
print("PASS permissions, live menu resizing, packet validation, live taunt settings, Hunter loadouts, persistence, reload and round transitions")
