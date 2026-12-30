-- Lua 5.4. Drive server registration, spawn choices and the real catalog protocol.
local path="addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_player_models.lua"
local gm, hooks, channels, receivers, timers = {}, {}, {}, {}, {}
dofile("tests/support/notices.lua")(gm)
function gm:FeatureEnabled(key) assert(key=="models") return not self.disabled end
local now, packet, probes, removed = 0, nil, 0, 0
local checked, registry = {}, {
    combine="models/player/combine_soldier.mdl", police="models/player/police.mdl",
    combineelite="models/player/combine_super_soldier.mdl",
    combineprison="models/player/combine_soldier_prisonguard.mdl",
    kleiner="models/player/kleiner.mdl", ["Workshop Example"]="models/Custom/My Model.mdl",
    Alias="models/Custom/My Model.mdl", Mixed="models\\custom\\mixed.mdl",
    traversal="models/../other.mdl", absolute="C:/outside.mdl", wrong="models/not_a_model.wav",
    bad="models/error.mdl", invalid=true, ["unsafe;key"]="models/unsafe.mdl",
    ["models/player/kleiner.mdl"]="models/malicious.mdl",
    [string.rep("x",128)]="models/long.mdl", largePath="models/"..string.rep("x",235)..".mdl"
}
for _,key in ipairs({"missing","unusable","tiny","giant","idle","hand","badbox","few","nohead","noarm"}) do
    registry[key]="models/"..key..".mdl"
end
local bones={Head1=0,Pelvis=1,L_Calf=2,R_Calf=3,L_Forearm=4,R_Forearm=5}
local function probe(class)
    assert(class=="prop_dynamic")
    probes=probes+1
    local p={}
    function p:SetModel(model) self.key=model:match("^models/(.+)%.mdl$") end
    function p:LookupSequence(name) assert(name=="idle_all_01") return self.key=="idle" and -1 or 0 end
    function p:GetModelBounds()
        local height=self.key=="tiny" and 22 or self.key=="giant" and 135 or 72
        return {x=-13,y=-13,z=0},{x=13,y=13,z=height}
    end
    function p:LookupBone(name)
        local id=assert(name:match("^ValveBiped%.Bip01_(.+)$"))
        if self.key=="hand" and id=="R_Hand" then return end
        return bones[id] or 8
    end
    function p:GetHitBoxCount(set) assert(set==0) return self.key=="few" and 3 or 17 end
    function p:GetHitBoxBone(i,set)
        assert(set==0)
        if self.key=="nohead" and i==0 or self.key=="noarm" and i==4 then return 9 end
        return i
    end
    function p:GetHitBoxBounds(i)
        return {x=0,y=0,z=0},{x=self.key=="badbox" and 0 or 7,y=10,z=6}
    end
    function p:Remove() removed=removed+1 end
    return p
end
local function write(v) packet[#packet+1]=v end
local env=setmetatable({
    GM=gm,GAMEMODE=gm,SERVER=true,CurTime=function() return now end,
    IsValid=function(ent) return ent and not ent.left end,
    player_manager={AllValidModels=function() return registry end},ents={Create=probe},
    file={Exists=function(model,realm)
        assert(realm=="GAME" and not model:find("..",1,true))
        checked[model]=(checked[model] or 0)+1
        return model~=registry.missing
    end},
    util={IsValidModel=function(model) return model~=registry.unusable end,
        AddNetworkString=function(name) channels[name]=true end},
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    timer={Simple=function(_,fn) timers[#timers+1]=fn end},
    net={
        Receive=function(name,fn) receivers[name]=fn end,
        Start=function(name) assert(channels[name]) packet={name=name} end,
        WriteUInt=function(n,bits) assert(bits==8 and n<=100) write(n) end,
        WriteBool=write,WriteString=write,
        Send=function(pl) pl.messages[#pl.messages+1]=packet end
    }
},{__index=_G})
function string.Trim(text) return text:match("^%s*(.-)%s*$") end
local function player(key)
    local p={key=key,messages={},prop=0}
    function p:GetInfo(field) assert(field=="ph_hunter_model") return self.key end
    function p:GetInfoNum(field,default) assert(field=="ph_prop_use_hunter_model" and default==0) return self.prop end
    function p:IsBot() return self.bot or false end
    function p:ChatPrint(message) self.message=message end
    return p
end
function gm:GetPlayerMenuPreference(pl, key, fallback)
    assert(key=="hunterModel" or key=="propUseHunter")
    if pl.saved and pl.saved[key]~=nil then return pl.saved[key] end
    return fallback
end
local function start()
    assert(loadfile(path,"t",env))()
    hooks.InitPostEntity()
    return gm:GetHunterModels()
end
local function drain() while #timers>0 do table.remove(timers,1)() end end
local list=start()
assert(#list==8 and list[1].key=="Alias" and list[8].key=="Workshop Example")
assert(probes==1 and removed==1 and checked[registry.Alias]==1 and not checked["models/unsafe.mdl"])
local a,b=player("Workshop Example"),player("")
assert(gm:ChooseHunterModel(a)==registry.Alias and gm:ChooseDefaultPropModel(a)==registry.kleiner)
a.prop,b.prop=1,1
assert(gm:ChooseDefaultPropModel(a)==registry.Alias)
a.key="Mixed"
assert(gm:ChooseDefaultPropModel(a)=="models/custom/mixed.mdl")
local classic={[registry.combine]=true,[registry.combineprison]=true,[registry.combineelite]=true,[registry.police]=true}
local first=gm:ChooseDefaultPropModel(b)
assert(classic[first] and gm:ChooseDefaultPropModel(b)==first)
for _,key in ipairs({"","models/player/kleiner.mdl","unknown","missing","tiny","hand"}) do
    b.key=key
    local model=gm:ChooseHunterModel(b)
    assert(classic[model] and gm:ChooseDefaultPropModel(b)==model)
end
assert(probes==1 and gm:GetHunterModels()==list)

-- On the first spawn a returning player's saved key wins over this
-- computer's userinfo. Empty and false are intentional choices too.
local returning=player("police")
returning.saved={hunterModel="Workshop Example",propUseHunter=true}
assert(gm:ChooseDefaultPropModel(returning)==registry.Alias)
assert(gm:ChooseHunterModel(returning)==registry.Alias)
gm.disabled=true
assert(classic[gm:ChooseHunterModel(returning)] and gm:ChooseDefaultPropModel(returning)==registry.kleiner)
receivers.PH_RequestModels(0,returning)
assert(hooks.PlayerSay(returning,"!models")=="" and returning.message:find("disabled") and #returning.messages==0)
gm.disabled=false
assert(gm:ChooseDefaultPropModel(returning)==registry.Alias and gm:ChooseHunterModel(returning)==registry.Alias)
returning.prop,returning.saved.propUseHunter=1,false
assert(gm:ChooseDefaultPropModel(returning)==registry.kleiner)
returning.key,returning.saved.propUseHunter="Workshop Example",true
for _,saved in ipairs({"","missing","tiny","models/Custom/My Model.mdl"}) do
    returning.saved.hunterModel=saved
    local model=gm:ChooseHunterModel(returning)
    assert(classic[model] and gm:ChooseDefaultPropModel(returning)==model)
    assert(returning.saved.hunterModel==saved)
end
assert(gm:ChooseDefaultPropModel(a)=="models/custom/mixed.mdl")

local request=receivers.PH_RequestModels
request(1,a)
b.bot=true
request(0,b)
assert(#a.messages==0 and #b.messages==0)
b.bot=false
request(0,a)
request(0,a)
assert(#a.messages==1 and a.messages[1][1] and a.messages[1][2] and a.messages[1][3]==8)
local say=hooks.PlayerSay
assert(say(b,"!models other")==nil and say(b,"  !MODELS ")=="" and say(b,"!models")=="")
assert(#b.messages==1 and b.messages[1].name=="PH_OpenModels" and #b.messages[1]==0)

-- Oversized registries keep all four original choices, even after sorting.
for i=1,1100 do registry[("A%04d"):format(i)]="models/player/extra"..i..".mdl" end
list=start()
assert(#list==1024 and probes==2 and removed==2)
local restored=0
for _,entry in ipairs(list) do if classic[entry.path] then restored=restored+1 end end
assert(restored==4)
now=1
a.messages,b.messages={},{}
request(0,a)
request(0,b)
b.left=true
drain()
assert(#a.messages==11 and #b.messages==1)
local index=0
for i,msg in ipairs(a.messages) do
    assert(msg.name=="PH_PlayerModels" and msg[1]==(i==1) and msg[2]==(i==11))
    assert(msg[3]==(i==11 and 24 or 100) and #msg==3+2*msg[3])
    for j=1,msg[3] do
        index=index+1
        assert(msg[2*j+2]==list[index].key and msg[2*j+3]==list[index].path)
    end
end
-- A delayed batch from a previous request must not interleave with a reload.
a.messages={}
now=2
request(0,a)
now=3
request(0,a)
drain()
assert(#a.messages==12 and a.messages[1][1] and a.messages[2][1] and a.messages[12][2])
now=4
a.messages={}
request(0,a)
gm.disabled=true
drain()
assert(#a.messages==1, "disabled picker sent more catalog chunks")
print("PASS model registry, rig and hitbox checks, spawn preferences, classic fallback, chat and bounded catalog delivery")
