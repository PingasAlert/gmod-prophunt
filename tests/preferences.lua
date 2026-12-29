-- Lua 5.4. Drive the real server readers, account cache and private replies.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm = {
    PHSprays={
        Motions={"Still","Pulse","Spin","Sway","Bounce","Slide","Orbit"},
        Catalog={{key="personal"},{key="spray_bullseye"},{key="custom/sample.png"}}
    },
    PHTauntFiles={["sound.ogg"]=true, ["pack/beep.wav"]=true, ["song.mp3"]=true},
    GetHunterModels=function() return {{key="police"}} end
}
local channels, receivers, data, records = {}, {}, {}, {["{}"]={}}
local now, reads, writes, serial = 0, 0, 0, 0
local sender, input, packet, reply
local function copy(t)
    if type(t)~="table" then return t end
    local result={}
    for k,v in pairs(t) do result[k]=copy(v) end
    return result
end
-- Each JSON token decodes into fresh tables, including the nested favorites.
local function encode(t)
    serial=serial+1
    local raw='{"record":'..serial..'}'
    records[raw]=copy(t)
    return raw
end
local function decode(raw) return copy(records[raw]) end
local env=setmetatable({
    SERVER=true, GM=gm, GAMEMODE=gm, RealTime=function() return now end,
    IsValid=function(pl) return pl and not pl.left end,
    util={TableToJSON=encode, JSONToTable=decode, AddNetworkString=function(name) channels[name]=true end},
    net={
        Receive=function(name,fn) receivers[name]=fn end,
        ReadString=function() local raw=assert(input) input=nil return raw end,
        Start=function(name) assert(channels[name] and not packet) packet={name=name} end,
        WriteString=function(raw) assert(type(raw)=="string" and not packet.raw) packet.raw=raw end,
        Send=function(pl)
            assert(pl==sender and not pl.bot and not reply)
            reply,packet=packet,nil
        end
    }
},{__index=_G})
local function player(id)
    local pl={id=id}
    function pl:IsPlayer() return true end
    function pl:IsBot() return self.bot or false end
    function pl:SteamID64() return self.id end
    function pl:GetPData(key)
        assert(key=="prop_hunt.menu.v1")
        reads=reads+1
        if self.failRead then return false end
        return data[self.id]
    end
    function pl:SetPData(key,raw)
        assert(key=="prop_hunt.menu.v1" and records[raw])
        if self.failWrite then return false end
        data[self.id],writes=raw,writes+1
        return true
    end
    return pl
end
for _,name in ipairs({"sv_accounts","sh_shop","sh_preferences","sv_preferences"}) do
    assert(loadfile(root..name..".lua","t",env))()
end
assert(channels.PH_MenuPrefsRequest and channels.PH_MenuPrefsUpdate)
assert(channels.PH_MenuPrefsState and channels.PH_MenuPrefsUnavailable)

local function receive(pl,raw,bits,delay)
    sender,input,reply=pl,raw,nil
    now=now+(delay or 1)
    if raw then receivers.PH_MenuPrefsUpdate(bits or (#raw+1)*8,pl)
    else receivers.PH_MenuPrefsRequest(bits or 0,pl) end
    return reply
end
local function state(pl)
    local p=assert(receive(pl))
    assert(p.name=="PH_MenuPrefsState")
    return assert(decode(p.raw))
end
local function unavailable(p) assert(p.name=="PH_MenuPrefsUnavailable" and p.raw==nil) end
local function update(pl,t) assert(not receive(pl,encode(t))) end

local a,b=player("76561198000000001"),player("76561198000000002")
local bot=player("76561198000000003")
bot.bot=true
assert(not receive(bot) and not receive(a,nil,1))
update(bot,{tauntPitch=120})
assert(gm:GetPlayerMenuPreference(bot,"hunterModel","random")=="random" and reads==0)
unavailable(receive(player("00000000000000000")))
assert(gm:GetPlayerMenuPreference(a,"propUseHunter",false)==false)
update(a,{tauntPitch=120}) -- First spawn alone doesn't authorize a patch.
assert(not next(state(a)) and reply.raw=="{}" and writes==0 and reads==1)
assert(not receive(a,nil,0,0)) -- Repeated request is throttled per player.
assert(not next(state(b)))

update(a,{selectorSort="low",selectorMaterial="Metal/Fabric",shopCategory="tag",
    tauntPitch=127,tauntFavoritesOnly=true,tauntSort=-3,stars={["sound.ogg"]=true},
    hunterModel="police",propUseHunter=true,sprayDesign="custom/sample.png",
    sprayColor="19 52 246 225",sprayMotion="Orbit"})
update(b,{selectorSort="high",hunterModel="",propUseHunter=false,stars={["song.mp3"]=true}})
update(a,{stars={["pack/beep.wav"]=true}})
assert(state(a).stars["sound.ogg"]==true)
update(a,{stars={["sound.ogg"]=false}})
assert(writes==4)
update(a,{selectorSort="low",stars={["sound.ogg"]=false}})
assert(writes==4,"unchanged settings should not rewrite PData")

-- A new player entity must see saved role choices even before the first request.
a,b=player(a.id),player(b.id)
assert(gm:GetPlayerMenuPreference(a,"hunterModel","")=="police")
assert(gm:GetPlayerMenuPreference(a,"propUseHunter",false)==true)
assert(gm:GetPlayerMenuPreference(b,"propUseHunter",true)==false)
local sa,sb=state(a),state(b)
assert(sa.selectorSort=="low" and sa.selectorMaterial=="Metal/Fabric" and sa.shopCategory=="tag")
assert(sa.tauntPitch==127 and sa.tauntFavoritesOnly and sa.tauntSort==-3)
assert(sa.stars["sound.ogg"]==false and sa.stars["pack/beep.wav"] and not sa.stars["song.mp3"])
assert(sa.sprayDesign=="custom/sample.png" and sa.sprayColor=="19 52 246 225" and sa.sprayMotion=="Orbit")
assert(sb.selectorSort=="high" and sb.hunterModel=="" and not sb.tauntPitch)
assert(sb.stars["song.mp3"] and sb.stars["sound.ogg"]==nil)

-- A missing pack or model must not erase old choices or block unrelated updates.
gm.PHTauntFiles["pack/beep.wav"]=nil
update(a,{hunterModel="unmounted",sprayDesign="custom/missing.png",selectorMaterial="",
    stars={["missing.ogg"]=true,["pack/beep.wav"]=false}})
sa=state(a)
assert(sa.hunterModel=="police" and sa.sprayDesign=="custom/sample.png" and sa.selectorMaterial=="")
assert(sa.stars["missing.ogg"]==nil and sa.stars["pack/beep.wav"]==true)

-- Disabled choices cannot replace saved designs. An existing preference
-- survives disabling or unmounting a pack, including a reconnect.
local extra={key="custom/extras/bird.png",disabled=true}
gm.PHSprays.Catalog[4]=extra
update(a,{sprayDesign=extra.key})
assert(state(a).sprayDesign=="custom/sample.png")
extra.disabled=false
update(a,{sprayDesign=extra.key})
extra.disabled=true
update(a,{sprayMotion="Still"})
gm.PHSprays.Catalog[4]=nil
assert(state(player(a.id)).sprayDesign==extra.key)

local saved=data[a.id]
for _,bad in ipairs({
    {isAdmin=true},{balance=900},{steamid=b.id},{tauntPitch=256},{tauntPitch=50.5},
    {tauntFavoritesOnly=1},{tauntSort=-4},{selectorSort="price"},{selectorMaterial=string.rep("x",65)},
    {shopCategory="staff"},{hunterModel="models/player.mdl"},{propUseHunter="true"},
    {sprayDesign="../sample.png"},{sprayMotion="Unknown"},{sprayColor="0 0 0 256"},
    {sprayDesign="custom/../sample.png"},{sprayDesign="custom/a/b/c.vmt"},
    {stars=true},{stars={["../beep.wav"]=true}},{stars={["sound.ogg"]=1}},{stars={["Song.mp3"]=true}}
}) do
    bad.selectorMaterial=bad.selectorMaterial or "changed"
    update(a,bad)
    assert(data[a.id]==saved,"invalid batches must be rejected in full")
end
assert(not receive(a,"{broken") and not receive(a,encode({tauntPitch=100}),24))
local huge=string.rep("x",gm.PHPreferences.maxBytes+1)
assert(not receive(a,huge) and input==huge and data[a.id]==saved)

-- An encoding failure must never turn the saved profile into an empty one.
env.util.TableToJSON=function() return nil end
unavailable(receive(a))
env.util.TableToJSON=encode
assert(state(a).hunterModel=="police" and data[a.id]==saved)

-- Use live role controls after a failed write and preserve the database.
a.failWrite=true
unavailable(receive(a,encode({hunterModel="",stars={["sound.ogg"]=true}})))
assert(data[a.id]==saved and gm:GetPlayerMenuPreference(a,"hunterModel","")=="")
assert(gm:GetPlayerMenuPreference(a,"propUseHunter",false)==false)
a.failWrite=false
update(a,{tauntPitch=110})
assert(data[a.id]==saved and state(a).stars["sound.ogg"]==false)
update(a,{hunterModel="",propUseHunter=false,stars={["sound.ogg"]=true}})
sa=state(player(a.id))
assert(sa.hunterModel=="" and sa.propUseHunter==false and sa.stars["sound.ogg"]==true)

local c=player("76561198000000004")
for _,raw in ipairs({"{damaged",encode({tauntPitch="loud"}),huge}) do
    data[c.id]=raw
    unavailable(receive(c))
    update(c,{tauntPitch=125})
    assert(data[c.id]==raw)
end
b=player(b.id)
b.failRead=true
unavailable(receive(b))
update(b,{selectorSort="catalog"})
b.failRead=false
assert(state(b).selectorSort=="high")
print("Server menu preferences, account isolation, validation and recovery passed")
