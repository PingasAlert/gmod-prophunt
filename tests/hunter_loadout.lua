-- Lua 5.4. Run Fretta's actual PlayerLoadout -> OnLoadout -> Hunter class path.
-- Record grant requests, leaving weapon clips and pickup ammunition to engine tests.
local modes = "addons/prophunt_original/gamemodes/"
local gm, meta, classes, commands = {}, {}, {}, {}
local function noop() end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, SERVER=true, include=noop, AddCSLuaFile=noop,
    concommand={Add=function(name,fn) commands[name]=fn end},
    FindMetaTable=function(name) assert(name=="Player") return meta end,
    player_class={Register=function(name,c) classes[name]=c end, Get=function(name) return classes[name] end},
    team={GetClass=function() return {"Hunter"} end},
    table={HasValue=function(t,v) return t[1]==v end, Random=function(t) return t[1] end}
},{__index=_G})
local function loadGLua(file)
    local f=assert(io.open(modes..file))
    local code=f:read("a")
    f:close()
    code=code:gsub("/%*.-%*/",""):gsub("//","--"):gsub("!=","~=")
             :gsub("!([%a_(])","not %1"):gsub("&&"," and "):gsub("||"," or ")
    assert(load(code,"@"..file,"t",env))()
end
loadGLua("fretta/gamemode/init.lua")
loadGLua("fretta/gamemode/player_extension.lua")
loadGLua("prop_hunt/gamemode/player_class/class_hunter.lua")
loadGLua("prop_hunt/gamemode/player_class/class_prop.lua")

-- Only a player's single decimal class index can reach their team's class list.
local caller = {IsPlayer=function() return true end, Team=function() return 1 end, Alive=function() return false end}
function caller:SetPlayerClass(class) self.class=class end
env.IsValid=function(p) return p==caller end
local requests=0
env.hook={Call=function(name,mode,...)
    assert(name=="PlayerRequestClass" and mode==gm)
    requests=requests+1
    return mode[name](mode,...)
end}
commands.seensplash(nil)
commands.changeclass(nil,"changeclass",{"1"})
for _,args in ipairs({{},{"1","extra"},{"0"},{"-1"},{"0x1"},{"1.0"},{"1e0"}}) do
    commands.changeclass(caller,"changeclass",args)
end
assert(requests==0)
commands.changeclass(caller,"changeclass",{"2"})
assert(requests==1 and not caller.class)
commands.changeclass(caller,"changeclass",{"1"})
assert(requests==2 and caller.class=="Hunter")
gm.TeamBased=true
commands.seensplash(caller)
assert(caller.m_bSeenSplashScreen)

-- Fretta only resets these on a class change when both fields are present.
assert(classes.Prop.StartHealth==100 and classes.Prop.MaxHealth==100, "Props must not inherit Hunter health")

local weapons={"weapon_crowbar","weapon_shotgun","weapon_smg1","weapon_357"}
local function check(preference,expected,unavailable,grenades)
    env.HUNTER_SMG_GRENADES=grenades
    local grants, owned, ammo, selections = {}, {}, {}, {}
    local pl=setmetatable({class="Prop"},{__index=meta})
    function pl:Team() return 1 end
    function pl:GetNWString() return self.class end
    function pl:SetNWString(_,class) self.class=class end
    function pl:GetInfo(key) assert(key=="cl_defaultweapon") return preference end
    function pl:Give(name)
        grants[name]=(grants[name] or 0)+1
        -- Even a nonempty secondary reserve must end up at the configured amount.
        if name=="weapon_smg1" then ammo.SMG1_Grenade=2 end
        if name~=unavailable and name~="item_ar2_grenade" then owned[name]=true end
    end
    function pl:GiveAmmo(count,name) ammo[name]=(ammo[name] or 0)+count end
    function pl:SetAmmo(count,name) ammo[name]=count end
    function pl:HasWeapon(name) return owned[name] or false end
    function pl:SelectWeapon(name)
        assert(owned[name],"cannot select missing weapon")
        selections[#selections+1]=name
    end
    gm:PlayerLoadout(pl)
    assert(pl.class=="Hunter","class must switch before granting weapons")
    for _,name in ipairs(weapons) do assert(grants[name]==1,name) end
    assert(ammo.SMG1_Grenade==(grenades or 1) and not grants.item_ar2_grenade,"exact SMG grenade count")
    assert(ammo.Buckshot==64 and ammo.SMG1==255 and ammo["357"]==12,"reserve ammo requests")
    if expected then
        assert(#selections==1 and selections[1]==expected,
            ("expected one selection of %s, got %d"):format(expected,#selections))
    else
        assert(#selections==0,"leave fallback selection to the engine")
    end
end

check("")
check("weapon_rpg")
check("item_ar2_grenade")
check("weapon_shotgun",nil,"weapon_shotgun")
for _,name in ipairs(weapons) do check(name,name) end
for n=0,3 do check("weapon_smg1","weapon_smg1",nil,n) end
print("PASS Hunter equipment, SMG grenade settings, preferred weapons and Prop health defaults")
