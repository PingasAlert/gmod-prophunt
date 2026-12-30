-- Lua 5.4. Exercise the server receiver and count encoding work. The dedicated
-- fixture measures real compression, message sizes and elapsed time.
local file = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_selector.lua"
local benchmark = arg and arg[1] == "--benchmark"
local gm, hooks, recv, players, rows = {}, {}, {}, {}, {}
dofile("tests/support/notices.lua")(gm)
local now, builds, encodes, compressed, full, reused = 0, 0, 0, 0, 0, 0
local input, packet, oversized
local function noop() end
local function yes() return true end
local function prop()
    local pl = {ph_prop={GetModel=function() return "default" end}, IsOnGround=yes, Crouching=noop}
    function pl:ChatPrint(msg) self.message=msg end
    players[#players+1]=pl
    return pl
end
function gm:FeatureEnabled(key) assert(key=="selector") return not self.disabled end
gm.InRound, gm.HasLiveDisguise, gm.PropHuntAccountID = yes, yes, noop
gm.IsDisguiseModelAllowed, gm.SelectedObjectFits = yes, yes
function gm:TryPropDisguise(pl, source) pl.used=source return true end
function gm:BuildSelectorCatalog()
    builds=builds+1
    local items={}
    for i, row in ipairs(rows) do
        items[i]={}
        for k,v in pairs(row) do items[i][k]=v end
    end
    return items
end

local env=setmetatable({
    GM=gm, GAMEMODE=gm, CurTime=function() return now end, IsValid=function(e) return e and not e.removed end,
    player={GetAll=function() return players end}, concommand={Add=noop},
    hook={Add=function(key,_,fn) hooks[key]=fn end},
    util={
        AddNetworkString=noop,
        TableToJSON=function(items)
            encodes=encodes+1
            for _,row in ipairs(items) do assert(not row.source and row.id>0 and row.id<=65535) end
            return "encoded"..encodes
        end,
        Compress=function(raw)
            compressed=compressed+1
            return oversized and ("x"):rep(60001) or raw
        end
    },
    net={
        Receive=function(name,fn) recv[name]=fn end,
        ReadUInt=function(bits) assert(bits==16 and input) return input end,
        Start=function(name) packet={name=name} end,
        WriteUInt=function(n,bits)
            assert(bits==(#packet==0 and 8 or 16) and n>=0 and n<2^bits)
            packet[#packet+1]=n
        end,
        WriteData=function(data,bytes) assert(#data==bytes and packet[2]==bytes) packet.data=data end,
        Send=function(pl)
            assert(#packet==2 and packet[1]==gm:SelectorUsesLeft(pl))
            if packet.name=="PH_SelectorOpen" then
                assert(packet.data)
                full=full+1
            else
                assert(packet.name=="PH_SelectorReuse" and packet[2]==input and not packet.data)
                reused=reused+1
            end
            packet.to=pl
        end
    }
},{__index=_G})
assert(loadfile(file,"t",env))()
local function request(pl,id,expected)
    packet,input=nil,id
    recv.PH_SelectorRequest(id and 16 or 0,pl)
    if not expected then assert(not packet) return end
    assert(packet and packet.to==pl and packet.name=="PH_Selector"..expected)
    return packet.data
end

-- Acknowledge the last received offer on clients supporting the short reply.
for i=1,303 do rows[i]={name="Crate "..i, model="model"..i, health=15, material="Wood", weight="1 kg", lore="Test"} end
for _=1,8 do prop() end
for round=1,5 do
    now=now+1
    for _,pl in ipairs(players) do
        local id=gm.OpenSelector and pl.PHLastSelectorID
        request(pl,id,id and "Reuse" or "Open")
        local last=round*303
        local choices=pl.PHSelectorOffer.choices
        assert(pl.PHLastSelectorID==last and choices[last].model=="model303" and not choices[last-303])
    end
end
if benchmark then
    print(("8 Props x 5 opens, 303 rows: catalogs=%d encodes=%d compressions=%d full=%d reuse=%d")
        :format(builds,encodes,compressed,full,reused))
end
assert(builds==40 and encodes==compressed)
if benchmark and not gm.OpenSelector then
    assert(encodes==40 and full==40 and reused==0)
    print("PASS 7.4 full offers")
    return
end
assert(encodes==1 and full==8 and reused==32)

-- Equal display rows can refer to different map entities, even in one tick.
local p,q=prop(),prop()
local function source() return {GetModel=function() return "can" end} end
local old, replacement=source(),source()
rows={{name="Can", model="can", source=old},rows[2]}
local data=request(p,nil,"Open")
rows[1].source=replacement
assert(request(q,nil,"Open")==data)
assert(p.PHSelectorOffer.choices[1].source==old and q.PHSelectorOffer.choices[1].source==replacement)
request(p,2) -- Immediate repeat must leave the existing offer alone.
assert(p.PHLastSelectorID==2)
now=now+1
packet=nil
recv.PH_SelectorRequest(15,p)
assert(not packet)
request(p,2,"Reuse")
assert(not gm:ChooseSelectorProp(p,1) and gm:SelectorUsesLeft(p)==5)
assert(gm:ChooseSelectorProp(p,3) and p.used==replacement and gm:SelectorUsesLeft(p)==4)
now=now+1
request(p,4,"Reuse")
assert(packet[1]==4)
now=now+1
request(p,4,"Open") -- A stale acknowledgement requires a full response.
for _,key in ipairs({"name","model","health","material","weight","lore"}) do
    rows[2][key]=key=="health" and 40 or "changed"
    now=now+1
    request(p,p.PHLastSelectorID,"Open")
end
rows[1],rows[2]=rows[2],rows[1]
now=now+1
request(p,p.PHLastSelectorID,"Open")
now=now+1
request(q,q.PHLastSelectorID,"Open") -- q still has an older catalog version.

local prior, last = p.PHSelectorOffer, p.PHLastSelectorID
oversized=true
rows[1].name="too large"
now=now+1
request(p,last)
assert(p.PHSelectorOffer==prior and p.PHLastSelectorID==last and p.message:find("large"))
oversized=false
rows[1].name="changed"
now=now+1
request(p,last,"Reuse")
gm.disabled=true
hooks.PHFeatureChanged("selector",false)
now=now+1
request(p,p.PHLastSelectorID)
assert(not p.PHSelectorOffer and not q.PHSelectorOffer and p.message:find("disabled"))
gm.disabled=false
now=now+1
request(p,p.PHLastSelectorID,"Open")
assert(packet[1]==4)
p.PHLastSelectorID=65532
now=now+1
request(p,nil,"Open")
now=now+1
request(p,65534,"Reuse")
local choices=p.PHSelectorOffer.choices
assert(choices[65535] and choices[1].source==replacement and not choices[0] and p.PHLastSelectorID==1)
print("PASS selector full sharing, private choices, reuse, invalidation, quota, size limits and ID wrap")
