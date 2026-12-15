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
    r.GetGlobalString = function(key, fallback) return replicated[key] or fallback end
    r.hook = {Add = function(_, key, fn) r.hooks[key] = fn end}
    r.concommand = {Add = function(key, fn) r.commands[key] = fn end}
    r.AddCSLuaFile = noop
    r.game = { GetMap = function() return "ph_urbandecay" end }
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
        WriteString = write, WriteUInt = write, WriteBool = function(value) write(value, 1) end,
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
local painting, clockText, roundText
c.draw = { RoundedBox = noop, SimpleText = function(text, font)
    if font == "PHDev.Clock" then clockText = text end
    if font == "PHDev.Key" and text:match("^ROUND %d") then roundText = text end
    if painting.kind == "DButton" then buttons[text] = painting end
end }
local widget = {
    SetMouseInputEnabled = noop, SetCursor = noop, MouseCapture = noop, SetTitle = noop,
    ShowCloseButton = noop, Center = noop, MakePopup = noop, SetText = noop, SetTooltip = noop,
    SetSize = function(self,w,h) self.w,self.h = w,h end,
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
assert(D.allowed(owner) and not D.allowed(guest))
lan = false
assert(not D.allowed(owner))
s.commands.phdev(owner)
assert(#messages == 0)
lan = true
s.commands.phdev_grant(guest, "phdev_grant", {"5"})
assert(not D.allowed(guest), "a client cannot grant privileges")
s.commands.phdev_grant(nil, "phdev_grant", {"5"})
assert(D.allowed(guest))
c.deliver()
s.commands.phdev_revoke(nil, "phdev_revoke", {"5"})
c.deliver()
assert(not D.allowed(guest) and ui.frame.removed)
nodes = {}
s.commands.phdev(owner)
c.deliver()
paint()
assert(ui.model.draft.hide == 30 and not buttons.Apply:IsEnabled())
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
buttons["+"]:DoClick()
assert(ui.model.draft.pause == 9)
buttons.Revert:DoClick()
assert(ui.model.draft.pause == 8)
local sliders = {}
for _,p in ipairs(nodes) do if p.OnCursorMoved then sliders[#sliders+1] = p end end
assert(#sliders == 4, "hide the inactive stock taunt cooldown")
ui.model.saved.taunt = 9
buttons.Defaults:DoClick()
assert(ui.model.draft.taunt == 9, "defaults preserve the hidden cooldown")
ui.model.saved.taunt = ui.model.initial.taunt
buttons.Revert:DoClick()
sliders[2].pointer = 0
sliders[2]:OnMousePressed(1)
sliders[2]:OnMouseReleased()
paint()
assert(ui.model.draft.duration == 30 and not buttons.Apply:IsEnabled())
sliders[3].pointer = 0
sliders[3]:OnMousePressed(1)
sliders[3]:OnMouseReleased()
paint()
assert(buttons.Apply:IsEnabled())
buttons.Apply:DoClick()
assert(messages[1].bits == 112)
s.deliver(guest)
assert(#messages == 0 and config.version == 0)
now = now + 3
paint()
buttons.Apply:DoClick()
s.deliver(owner)
c.deliver()
assert(ui.model.version == 1 and config.values.duration == 30)
assert(s.GAMEMODE.RoundLength == 300 and s.HUNTER_BLINDLOCK_TIME == 30)
assert(records[replicated["PHConfig.Active"]].hide == 30)
local late = realm(false)
late.include("prop_hunt/settings.lua").bindClient()
late.hooks["PHConfig.Active"]()
assert(late.HUNTER_BLINDLOCK_TIME == 30 and late.ROUND_TIME == 300)
assert(not D.apply(config.initial, 0))
config.startRound(s.GAMEMODE)
assert(s.GAMEMODE.RoundLength == 30 and records[replicated["PHConfig.Active"]].hide == 3)
late.hooks["PHConfig.Active"]()
assert(late.HUNTER_BLINDLOCK_TIME == 3 and late.GAMEMODE.RoundLength == 30)
late.ROUND_TIME = 300
late.hooks["PHConfig.Restore"]()
assert(late.ROUND_TIME == 30)
s.HUNTER_BLINDLOCK_TIME = 30
s.hooks["PHConfig.Restore"]()
assert(s.HUNTER_BLINDLOCK_TIME == 3)
buttons.Defaults:DoClick()
assert(ui.model.draft.hide == 30 and ui.model.draft.duration == 300)
buttons["+30 s"]:DoClick()
assert(messages[1].bits == 17)
s.deliver(guest)
assert(#messages == 0)
local profile = "prop_hunt/settings.json"
assert(not next(s.files), "Apply should never write to disk")
s.commands.ph_config_save(owner)
assert(not next(s.files), "Only the server console may save")
s.commands.ph_config_save(nil)
local saved = s.files[profile]
local fresh = realm(true, s.files)
local settings = fresh.GAMEMODE.PHConfig
assert(settings.version == 0 and fresh.ROUND_TIME == 30 and fresh.HUNTER_BLINDLOCK_TIME == 3)
for _, bad in ipairs({"broken", "{bad}", encode({oops = 1}), encode({penalty = -1}),
    encode({duration = 30, hide = 26}), encode({taunt = 1.5}), encode({hide = "10"})}) do
    s.files[profile] = bad
    fresh.commands.ph_config_reload(nil)
    assert(settings.version == 0 and fresh.ROUND_TIME == 30)
end
assert(realm(true, s.files).ROUND_TIME == 300)
s.files[profile] = encode({penalty = 8, duration = 120})
fresh.commands.ph_config_reload(owner)
assert(settings.version == 0)
fresh.commands.ph_config_reload(nil)
assert(fresh.HUNTER_FIRE_PENALTY == 8 and fresh.ROUND_TIME == 30 and settings.values.hide == 30)
fresh.hooks["PHConfig.Restore"]()
assert(fresh.HUNTER_BLINDLOCK_TIME == 3)
settings.startRound(fresh.GAMEMODE)
assert(fresh.ROUND_TIME == 120 and fresh.HUNTER_BLINDLOCK_TIME == 30)
s.files[profile] = saved
fresh.commands.ph_config_save(nil)
assert(s.files["prop_hunt/settings_previous.json"] == saved)
print("PASS permissions, menu, configuration, persistence, reload and round transitions")
