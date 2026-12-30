-- Lua 5.4. Exercise the manual menu's server callbacks with a fixed clock.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_taunts.lua"
local catalog = {
    {path="phe_taunts/hello.ogg", key="hello.ogg", duration=0},
    {path="taunts/woohoo.wav", key="classic | woohoo.wav", menuName="Classic | Woohoo.wav", duration=2.67}
}
local gm = {PHRoundGeneration=1}
dofile("tests/support/notices.lua")(gm)
function gm:FeatureEnabled(key) assert(key=="taunts") return not self.disabled end
function gm:InRound() return not self.between end
local now, plays, messages = 50, {}, {}
local function player(side)
    local pl = {side=side}
    function pl:IsPlayer() return true end
    function pl:Team() return self.side end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return self.observer end
    function pl:ChatPrint(text) self.message = text end
    function pl:EmitSound(sound, level, pitch, volume, channel)
        assert(level == 100 and volume == 1 and channel == 0)
        plays[#plays+1] = {source=self, sound=sound, pitch=pitch}
    end
    return pl
end
local hunter, prop = player(1), player(2)
local hooks, commands, recv, registered = {}, {}, {}, {}
local packet, input
local function write(value) packet[#packet+1] = value end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_PROPS=2, TEAM_HUNTERS=1, CHAN_AUTO=0, TAUNT_DELAY=2,
    player={GetAll=function() return {hunter,prop} end},
    include=function(name)
        if name == "sv_taunt_access.lua" then
            return function(list) return {manual=function() return list end, auto=list} end
        end
        if name == "sv_auto_taunts.lua" then
            -- Integration with the automatic clock is covered in auto_taunts.lua.
            return function(sounds)
                assert(sounds.auto == catalog)
                return function() end
            end
        end
        assert(name == "sv_taunt_catalog.lua")
        return catalog
    end,
    IsValid=function(p) return p and not p.removed end,
    CurTime=function() return now end,
    math=setmetatable({Clamp=function(v,a,b) return math.max(a,math.min(b,v)) end},{__index=math}),
    util={AddNetworkString=function(name) registered[name]=true end},
    hook={Add=function(name, _, fn) hooks[name]=fn end},
    concommand={Add=function(name, fn) commands[name]=fn end},
    net={
        Receive=function(name, fn) assert(registered[name]) recv[name]=fn end,
        Start=function(name) assert(registered[name]) packet={name=name} end,
        WriteUInt=function(v, bits)
            assert(v%1 == 0 and v >= 0 and v < 2^bits)
            write(bits .. "/" .. v)
        end,
        WriteString=write, WriteFloat=write,
        Send=function(pl) packet.to=pl messages[#messages+1]=packet end,
        ReadUInt=function(bits)
            local field = table.remove(input, 1)
            assert(field[1] == bits)
            return field[2]
        end
    }
}, {__index=_G})
function string.Trim(s) return s:match("^%s*(.-)%s*$") end
local function loadMenu() assert(loadfile(path, "t", env))() end
local function received(name, pl, seconds)
    local msg = assert(table.remove(messages,1), "missing " .. name)
    assert(msg.name == name and msg.to == pl and msg[2] == seconds)
    return msg
end
local function list(pl, seconds)
    local msg = received("PH_TauntList", pl, seconds)
    assert(msg[3] == "10/2" and msg[4] == catalog[1].path and msg[5] == "16/0")
    assert(msg[6] == catalog[2].menuName and msg[7] == "16/27" and #msg == 7)
    return assert(tonumber(msg[1]:match("^16/(%d+)$")))
end
local function play(pl, token, id, pitch, bits)
    input = {{16,token}, {10,id}, {8,pitch}}
    recv.PH_TauntPlay(bits or 34, pl)
end
local function waitFor(pl, token, seconds)
    local msg = received("PH_TauntWait", pl, seconds)
    assert(msg[1] == "16/" .. token and #msg == 2)
end

loadMenu()
assert(gm.PHTauntFiles["classic | woohoo.wav"] and gm.PHTauntFiles["hello.ogg"])
hooks.Initialize() -- ULX absent.
assert(hooks.PlayerSay(prop, "!tauntmenu someone") == nil)
assert(hooks.PlayerSay(prop, "!unstuck") == nil)
recv.PH_TauntOpen(1, prop)
commands.ph_tauntmenu(nil)
play(prop, 1, 1, 100)
assert(#messages == 0 and #plays == 0)
assert(hooks.PlayerSay(prop, "  !TauntMenu ") == "")
local token = list(prop, 0)
recv.PH_TauntOpen(0, prop) -- Throttled, including requests via a different entry point.
play(prop, token, 1, 80, 33)
play(prop, token, 1, 80, 35)
play(prop, token, 0, 80)
play(prop, token, 3, 80)
play(prop, token+1, 1, 80)
play(hunter, token, 1, 80)
assert(#plays == 0 and #messages == 0)
play(prop, token, 2, 0)
assert(plays[1].source == prop and plays[1].sound == catalog[2].path and plays[1].pitch == 50)
waitFor(prop, token, 2)
play(prop, token, 2, 150)
waitFor(prop, token, 2)
assert(#plays == 1)

-- Hunter and Prop cooldowns are separate. Reopening keeps the remaining
-- time and invalidates the previous window's choice.
commands.ph_tauntmenu(hunter)
local hunterToken = list(hunter, 0)
play(hunter, hunterToken, 1, 255)
waitFor(hunter, hunterToken, 2)
assert(plays[2].source == hunter and plays[2].pitch == 255 and plays[2].sound == catalog[1].path)
now = now + 1
input = {{16,token}}
recv.PH_TauntOpen(15, prop)
recv.PH_TauntOpen(17, prop)
assert(#messages == 0 and #input == 1)
recv.PH_TauntOpen(16, prop)
local reused = received("PH_TauntReuse", prop, 1)
local nextToken = assert(tonumber(reused[1]:match("^16/(%d+)$")))
assert(#reused == 2 and #input == 0, "no catalog data on a matching reopen")
assert(nextToken ~= token)
now = now + 1
play(prop, token, 1, 100)
assert(#plays == 2 and #messages == 0)
env.TAUNT_DELAY = 5
play(prop, nextToken, 1, 110)
waitFor(prop, nextToken, 5)
assert(plays[3].pitch == 110)

-- Reject stale, inactive and spectator actions, even after the cooldown.
now = now + 6
for _,change in ipairs({"dead","observer","removed"}) do
    prop[change] = true
    play(prop, nextToken, 2, 100)
    recv.PH_TauntOpen(0, prop)
    prop[change] = nil
    now = now + 1
end
prop.side = 1002
recv.PH_TauntOpen(0, prop)
play(prop, nextToken, 2, 100)
prop.side = 1
play(prop, nextToken, 2, 100)
prop.side = 2
gm.between = true
now = now + 1
recv.PH_TauntOpen(0, prop)
play(prop, nextToken, 2, 100)
gm.between = false
gm.PHRoundGeneration = 2
play(prop, nextToken, 2, 100)
assert(#messages == 0 and #plays == 3 and prop.message)
for _,change in ipairs({"PlayerSpawn","PostPlayerDeath","OnPlayerChangedTeam"}) do
    now = now + 1
    recv.PH_TauntOpen(0, prop)
    token = list(prop, 0)
    hooks[change](prop)
    play(prop, token, 1, 100)
    assert(#plays == 3 and #messages == 0)
end

-- ULX is optional and only owns the admin console command.
local registrations = 0
env.ULib = {cmds={PlayerArg={}, optional={}}, ACCESS_ADMIN="admin"}
env.ulx = {command=function(category, name, fn, alias)
    assert(category == "Taunts" and name == "ulx tauntmenu" and fn == env.ulx.tauntmenu and alias == nil)
    registrations = registrations + 1
    return {
        addParam=function(_, arg) assert(arg.type == env.ULib.cmds.PlayerArg and arg[1] == env.ULib.cmds.optional) end,
        defaultAccess=function(_, role) assert(role == "admin") end,
        help=function() end
    }
end}
-- The API can still be loading during Initialize. Another add-on can also
-- own the command without defining a global ulx.tauntmenu function.
hooks.Initialize()
assert(registrations == 0 and not env.ulx.tauntmenu)
local foreign = {category="Other"}
env.ULib.cmds.translatedCmds = {["ulx tauntmenu"]=foreign}
hooks.Initialize()
assert(registrations == 0 and not env.ulx.tauntmenu and env.ULib.cmds.translatedCmds["ulx tauntmenu"] == foreign)
env.ULib.cmds.translatedCmds["ulx tauntmenu"] = nil
hooks.ULXLoaded()
assert(registrations == 1)
hooks.Initialize()
hooks.ULXLoaded()
assert(registrations == 1)
now = now + 1
env.ulx.tauntmenu(hunter, prop)
token = list(prop, 0)
env.ulx.tauntmenu(hunter)
list(hunter, 0)
gm.disabled=true
hooks.PHFeatureChanged("taunts",false)
now=now+1
env.ulx.tauntmenu(hunter,prop)
assert(prop.message:find("disabled") and not prop.PHTauntOffer and not hunter.PHTauntOffer)
play(prop, token, 1, 100)
gm.disabled=false
play(prop, token, 1, 100)
assert(#plays==3 and #messages==0)
now=now+1
commands.ph_tauntmenu(prop)
token=list(prop,0)
local old = catalog
catalog = {old[2], old[1]}
loadMenu()
play(prop, token, 1, 100)
assert(#plays == 3 and #messages == 0)
-- Same size, different row order. A token alone cannot authorize reuse.
now=now+1
input={{16,token}}
recv.PH_TauntOpen(16, prop)
local reordered = received("PH_TauntList", prop, 0)
assert(reordered[4] == catalog[1].menuName and reordered[6] == catalog[2].path)
now=now+1
input={{16,token}}
recv.PH_TauntOpen(16, prop)
assert(#received("PH_TauntList", prop, 0) == 7, "old token needs a full list")
catalog = {}
loadMenu()
now = now + 1
env.ulx.tauntmenu(hunter, prop)
local empty = received("PH_TauntList", prop, 0)
assert(empty[3] == "10/0" and #empty == 3 and registrations == 1)
play(prop, tonumber(empty[1]:match("^16/(%d+)$")), 1, 100)
assert(#plays == 3 and #messages == 0)
print("PASS manual taunts, cooldowns, both teams, stale requests, empty packs and optional ULX")
