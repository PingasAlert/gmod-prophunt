-- Lua 5.4. Exercise the server's real request reader, private replies and PData writes.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, hooks, channels, receivers = {}, {}, {}, {}
local features, humans = {shop=true, tags=true, cosmetics=true, sprays=true}, {}
function gm:FeatureEnabled(name) return features[name] end
local function toggle(name, enabled)
    features[name] = enabled
    hooks.PHFeatureChanged(name, enabled)
end
local data, records, reads, writes, now = {}, {}, 0, 0, 50
local packet, input
local function copy(t)
    if type(t) ~= "table" then return t end
    local result = {}
    for k,v in pairs(t) do result[k]=copy(v) end
    return result
end
-- As with JSON, decoding a saved value must yield an independent table.
local function encode(t)
    records[#records+1]=copy(t)
    return tostring(#records)
end
local env = setmetatable({
    SERVER=true, GM=gm, GAMEMODE=gm, CurTime=function() return now end,
    file={Exists=function() return false end},
    player={GetHumans=function() return humans end},
    IsValid=function(pl) return pl~=nil end,
    util={TableToJSON=encode, JSONToTable=function(raw) return copy(records[tonumber(raw)]) end,
        AddNetworkString=function(name) channels[name]=true end},
    hook={Add=function(name,_,fn) hooks[name]=fn end},
    net={
        Receive=function(name,fn) receivers[name]=fn end,
        ReadUInt=function(bits)
            local field=assert(table.remove(input,1))
            assert(field[1]==bits)
            return field[2]
        end,
        Start=function(name) assert(channels[name]) packet={name=name} end,
        WriteBool=function(v) assert(type(v)=="boolean") packet[#packet+1]=v end,
        WriteString=function(v)
            if packet.name=="PH_ShopCatalog" then packet[1]=v return end
            assert(#packet==1 and type(v)=="string") packet[2]=v
        end,
        WriteUInt=function(n,bits)
            assert(bits==(#packet < 4 and 32 or 8) and n>=0 and n<2^bits)
            packet[#packet+1]=n
        end,
        Send=function(pl)
            assert(not pl.bot)
            if packet.name=="PH_ShopCatalog" then
                pl.catalog,pl.syncs,packet=packet[1],(pl.syncs or 0)+1,nil
                return
            end
            pl.reply,packet=packet,nil
        end
    }
},{__index=_G})
function string.Trim(s) return s:match("^%s*(.-)%s*$") end
local function player(id)
    local pl={id=id}
    function pl:IsPlayer() return true end
    function pl:IsBot() return self.bot or false end
    function pl:SteamID64() return self.id end
    function pl:ChatPrint(message) self.chat=message end
    function pl:SetNWInt(key,n)
        local slot = assert(({PH_ShopBadge="badge",PH_ShopTrail="trail",PH_ShopHat="hat",PH_ShopTag="tag"})[key])
        self[slot]=n
    end
    function pl:GetPData(key)
        assert(key=="prop_hunt.shop.v1")
        reads=reads+1
        if self.failRead then return false end
        return data[id]
    end
    function pl:SetPData(key,raw)
        assert(key=="prop_hunt.shop.v1" and records[tonumber(raw)])
        if self.failWrite then return false end
        data[id],writes=raw,writes+1
        return true
    end
    return pl
end
dofile("tests/support/notices.lua")(gm)
for _,name in ipairs({"sv_accounts","sh_shop","sv_shop"}) do assert(loadfile(root..name..".lua","t",env))() end
local shop=gm.PHShop
local function request(pl,action,id,revision,bits)
    input={{2,action or 0},{8,id or 0},{32,revision or 0}}
    pl.reply=nil
    receivers.PH_ShopRequest(bits or 42,pl)
    if pl.reply then assert(#input==0 and pl.reply.name=="PH_ShopState") end
    return pl.reply
end
local function state(p,revision,balance,equipped,owned)
    if type(equipped)=="number" then equipped={badge=equipped} end
    if type(owned)=="string" then
        local ids={}
        for n in owned:gmatch("%d") do ids[tonumber(n)]=true end
        owned=ids
    end
    local offset=4+#shop.categories
    assert(p[1] and #p==offset+#shop.ordered and p[3]==revision and p[4]==balance)
    for i,category in ipairs(shop.categories) do
        assert(p[4+i]==(equipped[category.slot] or 0),"wrong equipped "..category.slot)
    end
    for i,item in ipairs(shop.ordered) do
        assert(p[offset+i]==(owned[item.id]==true),"wrong ownership for "..item.id)
    end
end
local function denied(p)
    assert(p[1]==false and #p==2 and p[2]~="")
end

local a,b=player("76561198000000001"),player("76561198000000002")
hooks.PlayerInitialSpawn(a)
state(request(a),0,0,0,"")
state(request(a,1,1),0,0,0,"") -- cannot afford it
assert(writes==0 and a.badge==0 and not b.reply)
assert(shop.complete==nil and shop.win==5 and shop.loss==5 and shop.kill==1 and shop.death==1)
assert(gm:CreditGPoints(a,15))
assert(gm:CreditGPoints(b,10))
state(a.reply,1,15,0,"")
state(b.reply,1,10,0,"")
state(request(a,1,1,0),1,15,0,"") -- stale after earning
state(request(a,1,1,1),2,5,1,"1")
state(request(a,1,1,1),2,5,1,"1") -- replay
assert(writes==3 and a.badge==1 and b.badge==0)

-- Reconnect to the same account, then switch badges without paying twice.
a=player(a.id)
hooks.PlayerAuthed(a)
assert(a.badge==1)
state(request(a),2,5,1,"1")
assert(gm:CreditGPoints(a,20))
state(request(a,1,1,3),3,25,1,"1") -- already owned
state(request(a,2,2,3),3,25,1,"1") -- unowned
state(request(a,1,255,3),3,25,1,"1")
state(request(a,1,2,3),4,0,2,"12")
assert(a.badge==2 and writes==5)
state(request(a,3,2,4),5,0,0,"12")
assert(a.badge==0 and writes==6)
local before=reads
assert(not request(a,2,1,5) and reads==before,"seventh request reached storage")
state(request(b),1,10,0,"")
now=now+1
state(request(a,2,1,5),6,0,1,"12")
assert(a.badge==1 and writes==7)

local bot=player(b.id)
bot.bot=true
before=reads
assert(not request(a,3,1,6,41) and not request(a,3,1,6,43))
assert(not request(bot) and not gm:CreditGPoints(bot,15))
for _,pl in ipairs({player(nil),player("0"),player("00000000000000000"),player("not-a-steam-id")}) do
    hooks.PlayerInitialSpawn(pl)
    denied(request(pl))
    assert(not gm:CreditGPoints(pl,10))
end
assert(reads==before and writes==7)
local say=hooks.PlayerSay
assert(say(a,"!shop extra")==nil and say(a,"  !SHOP ")=="" and a.reply.name=="PH_OpenShop")
a.reply=nil
assert(say(a,"!shop")=="" and not a.reply)
now=now+0.5
assert(say(a,"!shop")=="" and a.reply.name=="PH_OpenShop")

-- Storage failures cannot debit, award, change TAB or overwrite a broken record.
local saved=data[b.id]
b.failWrite=true
denied(request(b,1,1,1))
assert(not gm:CreditGPoints(b,10) and b.badge==0 and data[b.id]==saved)
b.failWrite,b.failRead=false,true
denied(request(b,1,1,1))
assert(not gm:CreditGPoints(b,10) and data[b.id]==saved)
b.failRead=false
local function record(owned,equipped,balance)
    return encode({revision=1,balance=balance or 10,owned=owned,equipped=equipped or 0})
end
for _,raw in ipairs({
    "broken", record({},0,-1), record({255}), record({},1), record({1,1}),
    record({1},255), record({bogus=1}), record({[1]=1,[3]=2}),
    record({1,7},1), record({7},{badge=7}), record({1},{trail=7}), record({1},{invalid=1}),
    record({17},17), record({1},{tag=1}), record({17},{badge=17}), record({17},{tag=18}),
    record({"Admin"},{tag="Admin"}), record({17},{tag="Superadmin"}), record({17},{staff=17})
}) do
    now=now+1
    data[b.id]=raw
    b.tag=17
    hooks.PlayerAuthed(b)
    assert(b.tag==0,"invalid record left a tag visible")
    denied(request(b,1,1,1))
    assert(not gm:CreditGPoints(b,10) and data[b.id]==raw and writes==7)
end

-- One signed change per round. A loss can empty the wallet without
-- creating debt, invalidating equipment or hiding the true amount lost.
local wallet=player("76561198000000009")
data[wallet.id]=record({1},{badge=1},4)
local savedWallet=data[wallet.id]
assert(not gm:CreditGPoints(wallet,-1))
for _,n in ipairs({0, 1.5, -0.1, math.huge, -math.huge, "3", 0/0}) do
    assert(not gm:AdjustGPoints(wallet,n))
end
wallet.failWrite=true
assert(not gm:AdjustGPoints(wallet,-2) and data[wallet.id]==savedWallet)
wallet.failWrite=false
assert(gm:AdjustGPoints(wallet,-6,"Round loss"))
state(wallet.reply,2,0,1,"1")
assert(wallet.chat:find("Round loss  -4 GPoints",1,true) and wallet.badge==1)
local lastWrites=writes
assert(gm:AdjustGPoints(wallet,-5) and writes==lastWrites)
assert(gm:AdjustGPoints(wallet,4,"Round win"))
state(wallet.reply,3,4,1,"1")
assert(gm:AdjustGPoints(wallet,-1))
assert(wallet.chat:find("-1 GPoint  (3 total)",1,true))
wallet=player(wallet.id)
state(request(wallet),4,3,1,"1")
data[wallet.id]=record({},0,4294967295)
assert(not gm:AdjustGPoints(wallet,1))
assert(gm:AdjustGPoints(wallet,-5))
state(wallet.reply,2,4294967290,0,"")

-- Phase 5.6 records upgrade on the next successful write, not on inspection.
local c=player("76561198000000003")
local old=record({1,2},2,200)
data[c.id]=old
local equipped,owned={badge=2},{true,true}
hooks.PlayerInitialSpawn(c)
state(request(c),1,200,equipped,owned)
assert(data[c.id]==old and c.badge==2 and c.trail==0 and c.hat==0 and c.PHShopDeath==0 and c.tag==0)
local builtins=#shop.ordered
assert(builtins==154 and #shop.categories==5)
local expected={badge=28,trail=33,death=19,hat=47,tag=27}
local names,icons={},{}
for _,category in ipairs(shop.categories) do
    assert(#category.items==expected[category.slot])
end
for i,item in ipairs(shop.ordered) do
    local id = i <= 99 and i or i+100
    assert(item.id==id and shop.items[id]==item and not shop.CustomSlot(id))
    assert(item.price>0 and item.price%1==0 and not names[item.name:lower()])
    names[item.name:lower()]=true
    if item.slot=="badge" then
        assert(shop.badges[id]==item and not icons[item.icon])
        icons[item.icon]=true
    else
        assert(not shop.badges[id])
    end
end
for i=100,199 do assert(not shop.items[i] and shop.CustomSlot(i)) end
assert(not shop.items[255] and not shop.CustomSlot(255))
local balance,revision=200,1
local function change(action,id)
    local item=shop.items[id]
    if action==1 then
        balance=balance-item.price
        owned[id]=true
    end
    if action==3 then equipped[item.slot]=nil else equipped[item.slot]=id end
    state(request(c,action,id,revision),revision+1,balance,equipped,owned)
    revision=revision+1
end
for _,id in ipairs({7,11,14,8}) do change(1,id) end
assert(balance==55 and c.badge==2 and c.trail==8 and c.hat==14 and c.PHShopDeath==11)
state(request(c,3,7,revision),revision,balance,equipped,owned) -- cannot clear a different trail
c=player(c.id)
hooks.PlayerAuthed(c)
assert(c.badge==2 and c.trail==8 and c.hat==14 and c.PHShopDeath==11 and c.tag==0)
change(2,7)
change(3,11)
assert(c.trail==7 and c.PHShopDeath==0 and c.badge==2 and c.hat==14)
change(2,11)
c.failWrite=true
denied(request(c,3,14,revision))
assert(c.hat==14 and c.PHShopDeath==11)
state(request(c),revision,balance,equipped,owned)

-- A four-slot account can buy and switch chat tags without disturbing other cosmetics.
for i,name in ipairs({"Decoy","Sleuth","Mimic","Trickster","Mastermind"}) do
    local item=shop.items[16+i]
    assert(item.slot=="tag" and item.name==name and item.price==({10,25,40,60,100})[i])
end
c=player(c.id)
hooks.PlayerInitialSpawn(c)
assert(c.tag==0)
change(1,17)
change(1,18)
assert(c.tag==18 and balance==20)
state(request(c,1,19,revision),revision,balance,equipped,owned) -- unaffordable
state(request(c,2,19,revision),revision,balance,equipped,owned) -- unowned
state(request(c,3,17,revision),revision,balance,equipped,owned) -- inactive
assert(c.tag==18)
c=player(c.id)
hooks.PlayerAuthed(c)
assert(c.tag==18 and c.badge==2 and c.trail==7 and c.hat==14 and c.PHShopDeath==11)
c.failWrite=true
denied(request(c,2,17,revision))
assert(c.tag==18)
c.failWrite=false
change(2,17)
assert(c.tag==17)
change(3,17)
assert(c.tag==0 and c.badge==2 and c.trail==7 and c.hat==14 and c.PHShopDeath==11)
hooks.PlayerAuthed(c)
assert(c.tag==0 and balance==20)

-- Both new effects use the existing death slot. Switching effects after a
-- reconnect must preserve the other purchases and the cosmetic tag.
local buyer=player("76561198000000006")
assert(shop.items[22].name=="Block Fall" and shop.items[23].name=="Last Fart")
assert(shop.items[24].name=="MR HIGGLESWORTH")
assert(gm:CreditGPoints(buyer,150))
state(request(buyer,1,22,1),2,75,{death=22},{[22]=true})
state(request(buyer,1,23,2),3,50,{death=23},{[22]=true,[23]=true})
local newItems={[22]=true,[23]=true,[24]=true}
state(request(buyer,1,24,3),4,0,{death=23,tag=24},newItems)
buyer=player(buyer.id)
hooks.PlayerAuthed(buyer)
assert(buyer.PHShopDeath==23 and buyer.tag==24)
state(request(buyer,2,22,4),5,0,{death=22,tag=24},newItems)
assert(buyer.PHShopDeath==22 and buyer.tag==24)

-- The expanded inventory includes IDs above 31. Preserve the older slots,
-- one ownership flag per item and the same balances when reconnecting.
local collector=player("76561198000000007")
local price=shop.items[62].price
data[collector.id]=record({1,24},{badge=1,tag=24},price+75)
local collection={ [1]=true, [24]=true }
local worn={badge=1,tag=24}
toggle("sprays",false)
state(request(collector,1,29,1),1,price+75,worn,collection)
toggle("sprays",true)
worn.trail,collection[29]=29,true
state(request(collector,1,29,1),2,price,worn,collection)
worn.hat,collection[62]=62,true
state(request(collector,1,62,2),3,0,worn,collection)
collector=player(collector.id)
hooks.PlayerAuthed(collector)
assert(collector.badge==1 and collector.tag==24 and collector.trail==29 and collector.hat==62)
state(request(collector),3,0,worn,collection)
toggle("sprays",false)
worn.trail=nil
state(request(collector,3,29,3),4,0,worn,collection)
state(request(collector,2,29,4),4,0,worn,collection)
toggle("sprays",true)

-- Turning the store off stops all actions and rewards, without removing
-- equipped items. Cosmetic and tag switches also work with a closed shop.
local d = player("76561198000000004")
humans = {d}
local slots = {badge=1, trail=7, death=11, hat=14, tag=17}
local inventory = {[1]=true,[7]=true,[11]=true,[14]=true,[17]=true}
local account = record({1,7,11,14,17}, slots, 200)
data[d.id] = account
hooks.PlayerAuthed(d)
local initialReads, initialWrites = reads, writes
toggle("shop",false)
assert(say(d,"!shop")=="" and not d.reply)
assert(not request(d) and not request(d,1,2,1) and not request(d,3,1,1))
assert(not gm:CreditGPoints(d,10) and not d.reply)
assert(d.badge==1 and d.tag==17 and d.trail==7 and d.hat==14 and d.PHShopDeath==11)
toggle("cosmetics",false)
assert(d.badge==1 and d.tag==17 and d.trail==0 and d.hat==0 and d.PHShopDeath==0)
toggle("tags",false)
assert(d.tag==0 and d.badge==1 and reads==initialReads and writes==initialWrites)
hooks.PlayerAuthed(d)
assert(d.badge==1 and d.tag==0 and d.trail==0 and d.hat==0 and d.PHShopDeath==0)
toggle("shop",true)
for _,action in ipairs({{1,8},{3,11},{3,14},{1,18},{3,17}}) do
    state(request(d,action[1],action[2],1),1,200,slots,inventory)
end
assert(writes==initialWrites and data[d.id]==account)
slots.badge,inventory[2]=2,true
state(request(d,1,2,1),2,175,slots,inventory)
assert(d.badge==2 and d.tag==0 and d.trail==0)
toggle("cosmetics",true)
assert(d.tag==0 and d.trail==7 and d.hat==14 and d.PHShopDeath==11)
toggle("tags",true)
assert(d.tag==17 and d.badge==2 and writes==initialWrites+1)
now=now+1
slots.tag, inventory[18]=18,true
state(request(d,1,18,2),3,150,slots,inventory)
assert(d.tag==18 and d.hat==14)
d.PHShopEquipment=nil -- a player connected before Lua refresh
toggle("tags",false)
assert(d.tag==0 and d.hat==14)
toggle("tags",true)
assert(d.tag==18 and writes==initialWrites+2)

-- A custom pack can change row order, disappear for a map and return.
-- Inactive IDs survive rewards, ordinary purchases and equipment changes.
local decode=env.util.JSONToTable
local pack,content
env.util.JSONToTable=function(raw)
    if raw==pack then return copy(content) end
    return decode(raw)
end
env.file={
    Exists=function(path,realm)
        assert(path=="prop_hunt/shop.json" and realm=="DATA")
        return pack~=nil
    end,
    Size=function() return #pack end,Read=function() return pack end
}
local function restart(entries)
    now=now+2
    pack,content=entries and "[catalog]",entries
    for _,name in ipairs({"sh_shop","sv_shop"}) do assert(loadfile(root..name..".lua","t",env))() end
    shop=gm.PHShop
end
local badge={id=118,base=1,name="Scout",icon="icon16/flag_blue.png",price=20}
local tag={id=189,base=18,name="Finder",rgb={80,200,255},price=35}
local e=player("76561198000000005")
restart({tag,badge})
receivers.PH_ShopCatalog(1,e)
receivers.PH_ShopCatalog(0,bot)
assert(not e.catalog and not bot.catalog)
receivers.PH_ShopCatalog(0,e)
assert(e.catalog==pack and e.syncs==1 and shop.badges[118].icon==badge.icon)
assert(shop.ordered[builtins+1].id==118 and shop.ordered[builtins+2].id==189)
assert(gm:CreditGPoints(e,100))
state(request(e),1,100,{}, {})
assert(e.syncs==1)
state(request(e,1,118,1),2,80,{badge=118},{[118]=true})
state(request(e,1,189,2),3,45,{badge=118,tag=189},{[118]=true,[189]=true})
assert(e.badge==118 and e.tag==189)
restart(nil)
hooks.PlayerAuthed(e)
assert(e.badge==0 and e.tag==0 and gm:CreditGPoints(e,10))
state(request(e,1,118,4),4,55,{}, {})
state(request(e,1,1,4),5,45,1,"1")
local stored=decode(data[e.id])
assert(stored.equipped.tag==189 and table.concat(stored.owned,",")=="1,118,189")
restart({badge,tag})
hooks.PlayerAuthed(e)
assert(e.tag==189 and e.badge==1)
local all={[1]=true,[118]=true,[189]=true}
state(request(e),5,45,{badge=1,tag=189},all)
state(request(e,2,118,5),6,45,{badge=118,tag=189},all)
assert(e.syncs==2 and e.badge==118 and e.tag==189)
restart({badge,{id=189,base=17,name="Admin",price=5}})
assert(not shop.custom and #shop.ordered==builtins)
assert(gm:CreditGPoints(e,10))
state(request(e),7,55,{}, "1")
restart({badge,tag})
state(request(e),7,55,{badge=118,tag=189},all)

-- Custom values are data only. Reject the whole file on a bad row and
-- never let a dropped item change the order of another ownership flag.
restart(nil)
pack="[catalog]"
assert(not shop.InstallCustom("["..string.rep(" ",shop.maxBytes).."]"))
-- A decoded null can leave a hole on either side of Lua's array boundary.
for _,sparse in ipairs({{tag,nil,badge,{id=101,base=1,name="Extra",price=5}}, {tag,[99]=badge}}) do
    content=sparse
    assert(not shop.InstallCustom(pack) and not shop.custom and #shop.ordered==builtins)
end
for _,bad in ipairs({
    {id=1}, {id=99}, {id=200}, {id=100.5}, {id="100"}, {base=7}, {base=100},
    {price=0}, {price=-1}, {price=1.5}, {price="20"}, {name="Ruby"}, {name="Scout\n"},
    {name="[Owner]"}, {icon="../icon16/bug.png"}, {icon="icon16/dot.txt"},
    {rgb={100,190,50}}, {hp=100}, {run="no"}, {id=189},
    {id=128,base=7,width=100}, {id=130,base=8,material="../../error"},
    {id=165,base=14,model="models/../model.mdl"}, {id=161,base=15,scale=-1},
    {id=164,base=16,height=500}, {id=180,base=17,rgb={200,3}},
    {id=180,base=18,rgb={-1,0,200}}, {id=180,base=20,rgb={255,0,260}},
    {id=180,base=17,rgb={[1]=80,[3]=90}}, {id=180,base=17,rgb={20,80,125,other=true}},
    {id=180,base=19,name="Super Admin"}, {id=181,base=17,name="ADMIN"},
    {id=182,base=19,name="Owner"}, {id=183,base=17,name="sTaFf"},
    {id=140,base=23,rgb={128,128,128}}, {id=141,base=23,sound="example.wav"},
    {id=184,base=24,name="ThirteenChars"}
}) do
    local invalid=copy(badge)
    for k,v in pairs(bad) do invalid[k]=v end
    content={tag,invalid}
    assert(not shop.InstallCustom(pack) and not shop.custom and #shop.ordered==builtins)
end
content={badge,copy(badge)}
content[2].name="Another"
assert(not shop.InstallCustom(pack))
content={tag,badge,
    {id=125,base=9,price=40,name="Mint Plasma",width=12,rgb={80,255,165}},
    {id=150,base=13,price=35,name="Sea Foam",rgb={115,200,255}},
    {id=161,base=15,price=40,name="Tiny Melon",height=7,scale=0.4},
    {id=142,base=22,price=60,name="Blue Blocks",rgb={30,150,220}},
    {id=143,base=23,price=20,name="Last Laugh"},
    {id=191,base=24,price=55,name="Undercover"}}
assert(shop.InstallCustom(pack) and not shop.InstallCustom(pack))
assert(#shop.ordered==builtins+#content and shop.badges[118].name=="Scout" and not shop.badges[7])
assert(shop.items[142].base==22 and shop.items[142].rgb[2]==150)
assert(shop.items[143].base==23 and not shop.items[143].rgb)
assert(shop.items[191].base==24 and table.concat(shop.items[191].rgb,",")==table.concat(shop.items[24].rgb,","))
assert(shop.items[125].material=="trails/plasma" and shop.items[125].width==12)
assert(shop.items[9].width==18 and shop.items[9].rgb[2]==190)
assert(shop.items[150].slot=="death" and shop.items[150].base==13)
assert(shop.items[161].model==shop.items[15].model and shop.items[161].height==7)
assert(shop.items[189].slot=="tag" and shop.items[189].rgb[1]==80)

-- Exercise the two ends of both built-in ranges and the full custom
-- namespace at once, including a reconnect with high IDs in all five slots.
local complete, baseBySlot={}, {badge=84,trail=99,death=213,hat=233,tag=254}
for id=199,100,-1 do
    complete[#complete+1]={id=id,base=baseBySlot[shop.CustomSlot(id)],name="Pack "..id,price=5}
end
restart(complete)
assert(#shop.ordered==254 and shop.ordered[154].id==254 and shop.ordered[155].id==100 and shop.ordered[254].id==199)
local full=player("76561198000000008")
local purchases={63,99,200,100,199,84,213,233,254}
local remaining,gear,bought=0,{},{}
for _,id in ipairs(purchases) do remaining=remaining+shop.items[id].price end
assert(gm:CreditGPoints(full,remaining))
for rev,id in ipairs(purchases) do
    now=now+1
    local item=shop.items[id]
    remaining,gear[item.slot],bought[id]=remaining-item.price,id,true
    state(request(full,1,id,rev),rev+1,remaining,gear,bought)
end
full=player(full.id)
hooks.PlayerAuthed(full)
assert(full.badge==84 and full.trail==99 and full.PHShopDeath==213 and full.hat==233 and full.tag==254)
state(request(full),#purchases+1,0,gear,bought)

-- A disabled item stays owned and equipped in storage. It cannot be
-- bought, shown, or switched back on by a client that missed the update.
local online=player("76561198000000010")
local offline=player("76561198000000011")
local previous=player("76561198000000012")
local newcomer=player("76561198000000013")
local wearing,paid={badge=100},{[100]=true}
for _,pl in ipairs({online,offline}) do
    assert(gm:CreditGPoints(pl,100))
    state(request(pl,1,100,1),2,95,wearing,paid)
    assert(decode(data[pl.id]).paid.item100==5)
end
assert(gm:CreditGPoints(newcomer,100))
-- An older account has no per-item purchase price.
data[previous.id]=record({1,100},wearing,7)
humans={online,newcomer}
local unchanged=data[online.id]
shop.disabled[100]=true
gm:RefreshShopAccounts()
assert(online.badge==0 and data[online.id]==unchanged)
state(online.reply,2,95,{},paid)
state(request(online,2,100,2),2,95,{},paid)
state(request(newcomer,1,100,1),1,100,{}, {})
shop.disabled[100]=nil
gm:RefreshShopAccounts()
assert(online.badge==100 and data[online.id]==unchanged)
state(online.reply,2,95,wearing,paid)

-- The pack changes price before removal. Modern accounts receive what
-- they paid. Older ones use the removal price from the refund event.
shop.items[100].price=25
shop.disabled[100]=true
shop.refundSerial,shop.refunds=1,{[100]={serial=1,price=25}}
online.failWrite=true
local beforeRefund=writes
gm:RefreshShopAccounts()
denied(online.reply)
assert(data[online.id]==unchanged and writes==beforeRefund and online.badge==0)
online.failWrite=false
state(request(online),3,100,{}, {})
local settled=decode(data[online.id])
assert(settled.refundSerial==1 and not settled.paid.item100 and #settled.owned==0)
gm:RefreshShopAccounts()
assert(writes==beforeRefund+1 and newcomer.badge==0)
state(online.reply,3,100,{}, {})
state(request(newcomer),1,100,{}, {})

-- An offline refund still applies after the entry is restored. Rebuying
-- the same ID and reconnecting cannot reapply the first refund.
shop.disabled[100]=nil
offline=player(offline.id)
hooks.PlayerAuthed(offline)
assert(offline.badge==0)
state(request(offline),3,100,{}, {})
state(request(offline,1,100,3),4,75,wearing,paid)
assert(decode(data[offline.id]).paid.item100==25)
offline=player(offline.id)
hooks.PlayerInitialSpawn(offline)
assert(offline.badge==100)
state(request(offline),4,75,wearing,paid)
hooks.PlayerAuthed(previous)
assert(previous.badge==0)
state(request(previous),2,32,{}, "1")
state(request(previous),2,32,{}, "1")
assert(writes==beforeRefund+4)

-- A second removal has a fresh serial and refunds only the new purchase.
shop.refundSerial,shop.refunds[100]=2,{serial=2,price=40}
humans={online,offline,previous}
gm:RefreshShopAccounts()
state(offline.reply,5,100,{}, {})
state(online.reply,3,100,{}, {})
state(previous.reply,2,32,{}, "1")
assert(writes==beforeRefund+5)
print("PASS Points Shop upgrades, 254 items, equipment, private accounts, purchase limits, storage failures and refunds")
