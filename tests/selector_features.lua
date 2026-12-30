-- Lua 5.4. Selector actions share a server gate, including the reset in sh_hulls.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, pl = {}, {ph_prop={}, id="76561198000000001"}
dofile("tests/support/notices.lua")(gm)
local now, catalogReads = 1, 0
local commands, hooks, receivers = {}, {}, {}
local function noop() end
function gm:FeatureEnabled(key) assert(key=="selector") return not self.disabled end
function gm:InRound() return true end
function gm:BuildSelectorCatalog()
    catalogReads=catalogReads+1
    return {{model="box"}}
end
function pl:IsOnGround() return true end
function pl:IsBot() return self.bot or false end
function pl:SteamID64() return self.id end
function pl:Crouching() return false end
function pl:Team() return 2 end
function pl:KeyDown() return true end
function pl:ChatPrint(text) self.message=text end
local env=setmetatable({
    GM=gm, GAMEMODE=gm, SERVER=true, TEAM_PROPS=2, IN_USE=1, IN_ATTACK=2,
    FindMetaTable=function() return {} end,
    IsValid=function(p) return p==pl end, CurTime=function() return now end,
    player={GetAll=function() return {pl} end},
    util={AddNetworkString=noop, TableToJSON=function() return "payload" end, Compress=function(raw) return raw end},
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    concommand={Add=function(name,fn) commands[name]=fn end},
    net={Receive=function(name,fn) receivers[name]=fn end,ReadUInt=function() return 1 end}
},{__index=_G})
for _,name in ipairs({"sv_accounts","sh_hulls","sv_selector"}) do
    assert(loadfile(root..name..".lua","t",env))()
end
function gm:HasLiveDisguise(p) return p==pl end
gm:SelectorUsesLeft(pl)
gm:FinishSelectorChange(pl)
assert(gm:PrepareSelector(pl) and pl.PHSelectorOffer.choices[1])
gm.disabled=true
hooks.PHFeatureChanged("selector",false)
assert(not pl.PHSelectorOffer)
commands.ph_propselector(pl)
assert(pl.message:find("disabled") and not gm:PrepareSelector(pl) and catalogReads==1)
for _,name in ipairs({"Request","Choose","Replace","Reset"}) do
    pl.message=nil
    now=now+1
    local receive = receivers["PH_Selector"..name]
    local bits = name=="Choose" and 16 or 0
    receive(bits+1,pl)
    if bits>0 then receive(bits-1,pl) end
    assert(not pl.message, name.." processed the wrong payload size")
    receive(bits,nil)
    receive(bits,pl)
    assert(pl.message:find("disabled"))
end
pl.message=nil
now=now+1
hooks.KeyPress(pl,1)
assert(not pl.message)
commands.phe_replaceprop(pl)
assert(pl.message:find("disabled"))
gm.disabled=false
hooks.PHFeatureChanged("selector",true)
assert(not gm:ChooseSelectorProp(pl,1) and gm:SelectorUsesLeft(pl)==4)
assert(gm:PrepareSelector(pl) and pl.PHSelectorOffer.choices[2])

-- A pending Steam ID is never a shared account. Late authentication must
-- retain earlier changes on this connection and on the same account.
local function guest(id)
    return {id=id, SteamID64=pl.SteamID64, IsBot=pl.IsBot}
end
for _,id in ipairs({"0","","00000000000000000"}) do
    local a,b=guest(id),guest(id)
    gm:FinishSelectorChange(a)
    assert(gm:SelectorUsesLeft(a)==4 and gm:SelectorUsesLeft(b)==5)
end
local late=guest(nil)
gm:FinishSelectorChange(late)
late.id=pl.id
hooks.PlayerAuthed(late)
hooks.PlayerAuthed(late)
hooks.PlayerDisconnected(late)
assert(gm:SelectorUsesLeft(late)==3 and gm:SelectorUsesLeft(guest(pl.id))==3)
local bot=guest(pl.id)
bot.bot=true
assert(gm:SelectorUsesLeft(bot)==5)

-- A disabled selector should not run the background model probes.
local created, paused, probe = 0, false
env.timer={
    Create=function(_,_,_,fn) created=created+1 probe=fn end,
    Remove=function() probe=nil end,
    Exists=function() return created>0 end,
    Pause=function() paused=true end,
    UnPause=function() paused=false end
}
local descriptions=assert(loadfile(root.."sv_selector_lore.lua","t",env))()
function env.include(file)
    assert(file=="sv_selector_lore.lua")
    return descriptions
end
assert(loadfile(root.."sv_selector_catalog.lua","t",env))()
gm.disabled=true
hooks.InitPostEntity()
assert(created==0)
gm.disabled=false
hooks.PHFeatureChanged("selector",true)
assert(created==1 and not paused)
gm.disabled=true
hooks.PHFeatureChanged("selector",false)
assert(paused)
gm.disabled=false
hooks.PHFeatureChanged("selector",true)
assert(created==1 and not paused)

-- Map prop descriptions should contain only the flavor text. Stats and
-- the model path have their own fields in the details panel.
local stove="models/props_wasteland/kitchen_stove002a.mdl"
local pot="models/props_c17/metalpot001a.mdl"
local function mapProp(model, class)
    local phys={GetMass=function() return 85 end}
    local bounds=setmetatable({}, {__sub=function() return {x=32,y=32,z=64} end})
    return {
        CreatedByMap=function() return true end, GetModel=function() return model end,
        GetClass=function() return class end, GetPhysicsObject=function() return phys end,
        OBBMins=function() return bounds end, OBBMaxs=function() return bounds end
    }
end
env.ents={FindByClass=function(pattern)
    assert(pattern=="prop_physics*")
    return {mapProp(stove,"prop_physics"), mapProp(pot,"prop_physics_multiplayer")}
end}
env.IsValid=function(o) return o~=nil end
env.math=setmetatable({
    Clamp=function(x,a,b) return math.min(b,math.max(a,x)) end,
    Round=function(x) return x end
},{__index=math})
env.string=setmetatable({
    GetFileFromFilename=function(s) return s:match("[^/]+$") end,
    StripExtension=function(s) return (s:gsub("%.mdl$","")) end,
    Trim=function(s) return s:match("^%s*(.-)%s*$") end
},{__index=string})
function gm:DisguiseSourceVolume() return 55000 end
local lines,seen,count={},{},0
for dir,entries in pairs(descriptions) do
    for stem,line in pairs(entries) do
        local model=dir.."/"..stem..".mdl"
        assert(model==model:lower() and not model:find("\\",1,true),model)
        assert(line:find("%a") and #line<=90 and not line:find("%c"),model)
        assert(not seen[line],"duplicate flavor text for "..model.." and "..tostring(seen[line]))
        lines[model],seen[line]=line,model
        count=count+1
    end
end
assert(count>=413,"missing selector descriptions")
local catalog=gm:BuildSelectorCatalog()
assert(#catalog==2)
for _,item in ipairs(catalog) do
    assert(item.lore==lines[item.model] and item.lore~=nil,item.model)
    assert(item.health==200 and item.weight=="85 kg" and item.source:GetModel()==item.model)
    assert(item.material==(item.model==stove and "Map prop material" or "Metal"))
end

-- Paths, rather than just the filename, distinguish different model packs.
local function details(path)
    env.ents.FindByClass=function()
        return {mapProp(path,"prop_physics")}
    end
    return gm:BuildSelectorCatalog()[1]
end
for _,path in ipairs({"models/props/cs_office/phone.mdl","models/props_interiors/phone.mdl"}) do
    assert(details(path:upper():gsub("/","\\")).lore==lines[path] and lines[path])
end

-- Custom props keep the material rules and a stable fallback without
-- accidentally treating 'office' as ice or 'garbage' as a bag.
local crate=details("models/test/Plastic_Crate.mdl")
assert(crate.material=="Wood" and crate.lore==details("models/props_canal/office_crate01.mdl").lore)
local bottle=details("models/test/metal%_paper_bottle.mdl")
assert(bottle.material=="Metal" and bottle.name:find("%",1,true))
assert(bottle.lore==details("models/test/paper.mdl").lore)
assert(details("models/test/garbage_bottle01.mdl").lore==details("models/test/bottle.mdl").lore)
local plain=details("models/test/plain.mdl")
assert(plain.material=="Map prop material" and plain.lore:find("%a"))
assert(plain.lore==details("models/test/plain.mdl").lore)

-- Let the background queue finish. The same stove should keep its copy
-- when discovered from disk and the pot should now use its named entry.
env.ents.FindByClass=function() return {} end
env.SysTime=function() return 0 end
env.file={Find=function(pattern)
    return pattern=="models/props_wasteland/*.mdl" and {"kitchen_stove002a.mdl"} or {}
end}
function env.string.GetPathFromFilename(path) return path:match("^.*/") end
function gm:IsDisguiseModelAllowed() return true end
function gm:SelectorModelInfo() return {size={x=16,y=16,z=16},volume=4096} end
for _=1,300 do
    if not probe then break end
    probe()
end
assert(not probe,"catalog probe never finished")
local names={}
for _,item in ipairs(gm:BuildSelectorCatalog()) do
    assert(lines[item.model] and item.lore==lines[item.model],item.model)
    names[item.model]=item.name
end
assert(names[pot]=="Kitchen Pot" and names[stove]:match("^Prop: "))
print(("PASS %d unique descriptions, named, map, mounted and custom props"):format(count))
print("PASS selector feature toggle, stale offers, replacement, reset, remaining changes and map prop details")
