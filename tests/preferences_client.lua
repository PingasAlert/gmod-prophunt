-- Lua 5.4. Simulate independent clients, their archived controls and delayed replies.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local function copy(t)
    if type(t) ~= "table" then return t end
    local result = {}
    for k,v in pairs(t) do result[k] = copy(v) end
    return result
end
local function same(actual, expected)
    if type(expected) ~= "table" then return assert(actual == expected) end
    assert(type(actual) == "table")
    for k,v in pairs(expected) do same(actual[k],v) end
    for k in pairs(actual) do assert(expected[k] ~= nil, "unexpected "..k) end
end

local function client(missingChannel)
    local gm, hooks, receive, changes, timers, sent = {}, {}, {}, {}, {}, {}
    local now, input, packet, records = 0, nil, nil, {}
    local c = {gm=gm, warnings=0, controls={
        ph_hunter_model="police", ph_prop_use_hunter_model=true,
        ph_spray_design="spray_bullseye", ph_spray_color="10 20 30 40", ph_spray_motion="Orbit"
    }}
    -- Give each JSON message a token, preserving nested maps by value.
    local function encode(t)
        records[#records+1] = copy(t)
        return '{"record":'..#records..'}'
    end
    local function decode(raw) return copy(records[tonumber(raw:match("%d+"))]) end
    local env = setmetatable({
        CLIENT=true, GM=gm, GAMEMODE=gm, RealTime=function() return now end,
        hook={Add=function(event,_,fn) hooks[event]=fn end},
        cvars={AddChangeCallback=function(key, fn) changes[key]=fn end},
        GetConVar=function(key)
            if c.controls[key] == nil then return end
            local function read() return c.controls[key] end
            return {GetString=read, GetBool=read} -- Server data must never call setters.
        end,
        chat={AddText=function() c.warnings=c.warnings+1 end},
        timer={Simple=function(delay,fn) timers[#timers+1]={at=now+delay,fn=fn} end},
        util={TableToJSON=encode, JSONToTable=decode,
            NetworkStringToID=function() return missingChannel and 0 or 1 end},
        net={
            Receive=function(name,fn) receive[name]=fn end,
            Start=function(name) assert(not packet) packet={name=name} end,
            WriteString=function(raw) assert(not packet.raw) packet.raw=raw end,
            ReadString=function() return assert(input) end,
            SendToServer=function() sent[#sent+1]=assert(packet) packet=nil end
        }
    },{__index=_G})
    dofile("tests/support/localization.lua")(env)
    for _,name in ipairs({"sh_shop","sh_sprays","sh_preferences","cl_preferences"}) do
        assert(loadfile(root..name..".lua","t",env))()
    end
    function c.advance(seconds)
        now = now+seconds
        for i=#timers,1,-1 do
            if timers[i].at<=now then table.remove(timers,i).fn() end
        end
    end
    function c.state(data) input=encode(data) receive.PH_MenuPrefsState() input=nil end
    function c.unavailable() receive.PH_MenuPrefsUnavailable() end
    function c.change(key,value) c.controls[key]=value changes[key]() end
    function c.expect(delta)
        if delta then
            local message = assert(table.remove(sent,1),"missing update")
            assert(message.name=="PH_MenuPrefsUpdate")
            same(decode(message.raw),delta)
        end
        assert(#sent==0,"unexpected message")
    end
    hooks.InitPostEntity()
    if missingChannel then c.expect() return c end
    same(sent,{{name="PH_MenuPrefsRequest"}})
    table.remove(sent)
    return c
end

-- First join imports all five controls exactly once, including a legacy blank spray.
local a = client()
a.controls.ph_spray_design = ""
a.state({})
a.advance(0.3)
a.expect({hunterModel="police",propUseHunter=true,sprayDesign="personal",
    sprayColor="10 20 30 40",sprayMotion="Orbit"})
a.change("ph_spray_motion","Slide")
a.change("ph_prop_use_hunter_model",false)
-- The very next spawn must see the new choice, even in the same tick.
a.expect({sprayMotion="Slide",propUseHunter=false})
a.gm:SetMenuPreference("hunterModel","combine")
a.expect({hunterModel="combine"})
a.advance(0.3)
a.expect()
a.change("ph_spray_design","spray_bullseye")
a.advance(0.3)
a.expect({sprayDesign="spray_bullseye"})
a.change("ph_spray_design","")
a.advance(0.3)
a.expect({sprayDesign="personal"})

-- A different PC must respect false, zero and an explicit random Hunter.
local profile = {hunterModel="",propUseHunter=false,sprayDesign="personal",
    sprayColor="255 255 255 255",sprayMotion="Still",tauntSort=0,tauntFavoritesOnly=false,
    stars={["pack/old.ogg"]=false,["song.mp3"]=true}}
local b, callbacks = client(), 0
local function ready()
    for key,value in pairs(profile) do
        if key~="stars" then assert(b.gm:GetMenuPreference(key,"missing")==value) end
    end
    callbacks=callbacks+1
end
b.gm:WhenMenuPreferencesReady(ready)
b.change("ph_spray_motion","Bounce")
assert(callbacks==0 and b.gm:GetMenuPreference("tauntPitch",100)==100)
b.state(profile)
assert(callbacks==1)
b.gm:WhenMenuPreferencesReady(ready)
b.advance(6)
assert(callbacks==2 and b.warnings==0 and b.controls.ph_spray_motion=="Bounce")
b.expect()

local names = {"pack/Old.OGG","Song.mp3","New.WAV"}
local cookie = {["pack/Old.OGG"]=true,["New.WAV"]=true,["other_pack.wav"]=true}
local original = copy(cookie)
same(b.gm:GetTauntStars(names,cookie),{["Song.mp3"]=true,["New.WAV"]=true})
same(cookie,original)
b.advance(0.3)
b.expect({stars={["new.wav"]=true}})
b.gm:SetTauntStar("Song.mp3",false)
b.gm:SetMenuPreference("tauntPitch",110)
b.gm:SetMenuPreference("tauntPitch",125)
b.advance(0.1)
b.expect()
b.advance(0.2)
b.expect({tauntPitch=125,stars={["song.mp3"]=false}})
b.gm:SetMenuPreference("tauntPitch",125)
b.gm:SetMenuPreference("tauntPitch",256)
b.gm:SetMenuPreference("points",999)
b.gm:SetTauntStar("SONG.MP3",false)
b.gm:SetTauntStar("../invalid.ogg",true)
b.advance(1)
b.expect()

-- Explicit pre-reply edits win. Import only the one missing archived field.
local d, partial = client(), copy(profile)
partial.sprayColor = nil
partial.propUseHunter = true
d.gm:SetMenuPreference("propUseHunter",false)
d.gm:SetTauntStar("Song.mp3",false)
d.advance(1)
d.expect()
d.state(partial)
assert(d.gm:GetMenuPreference("propUseHunter",true)==false)
same(d.gm:GetTauntStars(names,{}),{})
d.advance(0.3)
d.expect({propUseHunter=false,sprayColor="10 20 30 40",stars={["song.mp3"]=false}})

-- Failed loads release waiting menus once and still permit session-only edits.
local missing = client(true)
assert(missing.warnings==1)
assert(missing.gm:WhenMenuPreferencesReady(function() return "opened" end)=="opened")
for _,failure in ipairs({"timeout","unavailable","invalid"}) do
    local c, calls = client(), 0
    c.gm:WhenMenuPreferencesReady(function() calls=calls+1 end)
    if failure=="unavailable" then c.unavailable()
    elseif failure=="invalid" then c.state({tauntPitch=-1}) end
    c.advance(6)
    assert(calls==1 and c.warnings==1)
    c.gm:SetMenuPreference("shopCategory","tag")
    c.state({shopCategory="badge"})
    c.advance(1)
    assert(c.gm:GetMenuPreference("shopCategory","badge")=="tag")
    c.expect()
end
print("Client menu preferences passed")
