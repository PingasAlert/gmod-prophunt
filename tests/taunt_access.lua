-- Lua 5.4. Exercise access rules, manual offers and automatic playback together.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local path, backup = "prop_hunt/taunt_access.json", "prop_hunt/taunt_access_previous.json"
local catalog = {
    {path="phe_taunts/A.ogg", key="a.ogg", duration=1},
    {path="prop_hunt/taunts/Sub/B.wav", key="sub/b.wav", duration=2},
    {path="phe_taunts/C.Mp3", key="c.mp3", duration=3}
}
local function copy(t)
    if not t then return end
    local result={}
    for k,v in pairs(t) do result[k]=v end
    return result
end
local files, records, failWrite = {}, {["{}"]={}}
local function encode(t)
    local fields={}
    for k,v in pairs(t) do fields[#fields+1]=('"%s":%s'):format(k,v) end
    table.sort(fields)
    local raw="{"..table.concat(fields,",").."}"
    records[raw]=copy(t)
    return raw
end
local function player(id,side,role)
    return {
        IsPlayer=function() return true end, IsBot=function() return role=="bot" end,
        UserID=function() return id end, IsSuperAdmin=function() return role=="admin" end,
        IsListenServerHost=function() return role=="host" end, Team=function() return side end,
        Alive=function() return true end, IsObserver=function() return false end,
        plays={}, EmitSound=function(self,sound) self.plays[#self.plays+1]=sound end
    }
end
local hunter, prop, guest, bot, now
local hooks, commands, recv, input, packet, channels = {}, {}, {}, {}, {}, {}
local function write(v,kind)
    packet[#packet+1]=v
    packet.types[#packet]=kind
end
local function noop() end
local function clock() return now end
local env=setmetatable({
    SERVER=true, TEAM_HUNTERS=1, TEAM_PROPS=2, TAUNT_DELAY=2, AUTO_TAUNT_DELAY=5, CHAN_AUTO=0,
    CurTime=clock, RealTime=clock, IsValid=function(pl) return pl~=nil end, print=noop,
    GetGlobalInt=function() return 1 end,
    player={GetAll=function() return {hunter,prop,guest,bot} end,
        Iterator=function() return ipairs({hunter,prop,guest,bot}) end,
        GetHumans=function() return {hunter,prop,guest} end},
    table=setmetatable({Copy=copy},{__index=table}),
    math=setmetatable({Clamp=function(n,a,b) return math.max(a,math.min(b,n)) end},{__index=math}),
    file={Exists=function(name) return files[name]~=nil end, CreateDir=noop,
        Read=function(name) return files[name] end,
        Write=function(name,bytes)
            assert(name==path or name==backup)
            if name==failWrite then return false end
            files[name]=bytes
            return true
        end},
    util={TableToJSON=encode, JSONToTable=function(raw) return copy(records[raw]) end,
        AddNetworkString=function(name) channels[name]=true end},
    hook={Add=function(event,key,fn) if event=="Think" then hooks[key]=fn end end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    net={
        Receive=function(name,fn) recv[name]=fn end,
        Start=function(name) assert(channels[name]) packet={name=name,types={}} end,
        WriteString=function(v) write(v,"s") end, WriteFloat=function(v) write(v,"f") end,
        WriteBool=function(v) write(v,"b") end, WriteUInt=write,
        ReadUInt=function(bits)
            local field=assert(table.remove(input,1))
            assert(field[1]==bits)
            return field[2]
        end,
        Send=function(pl)
            assert(not pl:IsBot())
            if packet.name=="PH_TauntReset" then assert(#packet==1 and packet.types[1]==16) end
            pl[packet.name]=packet
        end
    }
},{__index=_G})
function env.include(name)
    if name=="sv_taunt_catalog.lua" then return catalog end
    return assert(loadfile(root..name,"t",env))()
end
local function start()
    hunter,prop,guest,bot=player(1,1,"admin"),player(2,2,"host"),player(3,1),player(4,2,"bot")
    now=100
    env.GM={InRound=function() return true end, PHRoundGeneration=1}
    function env.GM:FeatureEnabled(key) assert(key=="taunts") return true end
    env.GAMEMODE=env.GM
    -- The gamemode loads server files before Fretta calls CreateTeams.
    env.TEAM_HUNTERS,env.TEAM_PROPS=nil,nil
    env.include("sv_taunts.lua")
    env.TEAM_HUNTERS,env.TEAM_PROPS=1,2
end
local function access(pl,version,masks,bits)
    pl.PH_TauntAccessResult=nil
    input={{32,47}}
    if masks then
        input[2],input[3]={32,version},{10,#masks}
        for _,mask in ipairs(masks) do input[#input+1]={3,mask} end
        recv.PH_TauntAccessSave(bits or 74+3*#masks,pl)
    else
        recv.PH_TauntAccessOpen(bits or 32,pl)
    end
    local p=pl.PH_TauntAccessResult
    if not p then return end
    assert(p[1]==47 and p[5]==3 and table.concat(p.types,",")=="32,b,s,32,10,s,3,s,3,s,3")
    for i,clip in ipairs(catalog) do assert(p[4+2*i]==clip.path) end
    return p[4],p[2],table.concat({p[7],p[9],p[11]})
end
local function offer(pl,...)
    pl.PH_TauntList=nil
    env.GM:OpenTauntMenu(pl)
    local p=assert(pl.PH_TauntList)
    assert(p[3]==select("#",...))
    for i,id in ipairs({...}) do assert(p[2+2*i]==catalog[id].path) end
    return p[1]
end
local function play(pl,token,id)
    input={{16,token},{10,id},{8,100}}
    recv.PH_TauntPlay(34,pl)
end

start()
assert(not access(guest) and not access(bot) and not access(hunter,nil,nil,31))
local rev,ok,masks=access(hunter)
assert(ok and masks=="777" and not access(hunter) and access(prop)==rev)
local h,p=offer(hunter,1,2,3),offer(prop,1,2,3)
local split={1,2,4}
assert(not access(guest,rev,split) and not access(hunter,rev,split,82) and not files[path])
now=100.5
local newer
newer,ok,masks=access(hunter,rev,split)
assert(ok and newer~=rev and masks=="124" and not access(hunter,newer,split))
assert(hunter.PH_TauntReset[1]==h and prop.PH_TauntReset[1]==p and not guest.PH_TauntReset)
local saved=encode({["a.ogg"]=1,["sub/b.wav"]=2,["c.mp3"]=4})
assert(files[path]==saved and not files[backup])
rev,ok,masks=access(prop,rev,{7,7,7})
assert(not ok and rev==newer and masks=="124" and files[path]==saved)

-- The same manual index can resolve to different files. The automatic-only
-- clip never appears in either menu and remains available to bots.
now=101
hunter.PH_TauntReset,prop.PH_TauntReset=nil,nil
local ht,pt=offer(hunter,1),offer(prop,2)
play(hunter,h,1) play(prop,p,1) play(prop,pt,3)
assert(#hunter.plays==0 and #prop.plays==0)
play(hunter,ht,1) play(prop,pt,1)
assert(hunter.plays[1]==catalog[1].path and prop.plays[1]==catalog[2].path)
hooks.PH_AutoTaunts()
now=104
rev,ok,masks=access(prop,rev,{0,3,4})
assert(ok and masks=="034" and files[backup]==saved)
assert(hunter.PH_TauntReset[1]==ht and not prop.PH_TauntReset)
play(hunter,ht,1)
assert(#hunter.plays==1,"old index switched to a different sound")
play(prop,pt,1)
assert(#prop.plays==2,"unaffected Prop offer was cancelled")
now=106 hooks.PH_AutoTaunts()
assert(bot.plays[1]==catalog[3].path and #prop.plays==2)
now=109 hooks.PH_AutoTaunts()
assert(prop.plays[3]==catalog[3].path and #hunter.plays==1)

-- An automatic-only edit should take effect on the next scheduled play.
hunter.PH_TauntReset=nil
offer(hunter,2)
rev,ok,masks=access(hunter,rev,{4,3,0})
assert(ok and masks=="430" and not hunter.PH_TauntReset and not prop.PH_TauntReset)
now=114 hooks.PH_AutoTaunts()
assert(bot.plays[2]==catalog[1].path and #prop.plays==3)

start()
rev,ok,masks=access(hunter)
assert(ok and masks=="430")
offer(hunter,2) offer(prop,2)
files[path]=saved
commands.ph_taunt_access_reload(hunter)
now=101
offer(hunter,2) -- Only the server console may reload.
rev,ok=access(hunter,rev,{7,7,7})
assert(not ok and files[path]==saved,"menu overwrote an external change")
files[path]="{bad}"
commands.ph_taunt_access_reload(nil)
now=102
offer(hunter,2) -- Invalid reload keeps the last valid rules.
start()
offer(hunter) offer(prop)
hooks.PH_AutoTaunts()
now=200 hooks.PH_AutoTaunts()
assert(#bot.plays==0 and #prop.plays==0,"invalid access file enabled playback")
files[path]=saved
commands.ph_taunt_access_reload(nil)
offer(hunter,1) offer(prop,2)
rev=access(hunter)
rev,ok,masks=access(hunter,rev,{7,7,7})
assert(ok and masks=="777" and files[path]=="{}" and files[backup]==saved)

-- Preserve assignments for an unmounted pack. Never apply a draft when the
-- previous file could not be backed up or the new one could not be written.
local missing=encode({["other/away.wav"]=3,["other/away.mp3"]=1})
files[path]=missing
start()
rev=access(hunter)
for _,file in ipairs({backup,path}) do
    failWrite=file
    now=now+1
    local after
    after,ok,masks=access(hunter,rev,split)
    assert(not ok and rev==after and masks=="777" and files[path]==missing)
end
failWrite=nil
now=now+1
rev,ok,masks=access(hunter,rev,split)
assert(ok and masks=="124" and files[backup]==missing and records[files[path]]["other/away.wav"]==3)
assert(records[files[path]]["other/away.mp3"]==1)
start()
rev,ok,masks=access(hunter)
assert(ok and masks=="124","saved MP3 settings did not survive restart")
for _,bad in ipairs({encode({["a.ogg"]=8}),encode({["a.ogg"]=2.5}),encode({["../b.wav"]=1}),
    encode({["../c.mp3"]=1}),encode({["other/away.flac"]=1}),""}) do
    files[path]=bad
    start()
    rev,ok,masks=access(hunter)
    assert(not ok and masks=="000")
end
print("PASS taunt access permissions, revisions, team offers, live resets, automatic clips and persistence")
