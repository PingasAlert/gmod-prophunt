-- Lua 5.4. Exercise the real client shortcuts across reloads and input contexts.
local path="addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_keybinds.lua"
local vars,down,state,gm={},{},{},{}
local function convar(name,default,archive,userinfo)
    assert(archive and not userinfo,"shortcut preferences must stay local and persist")
    if vars[name] then return vars[name] end
    local v={value=assert(tonumber(default))}
    function v:GetInt() return self.value end
    function v:SetInt(n) self.value=n end
    function v:GetBool() return self.value~=0 end
    function v:SetBool(enabled) self.value=enabled and 1 or 0 end
    vars[name]=v
    return v
end
local selector=convar("ph_propselector_p_bind",0,true,false)
local taunts=convar("ulx_tauntmenu_c_bind",1,true,false)
local names={[67]="tab",[70]="escape",[76]="pgup",[77]="pgdn",[92]="f1",[107]="mouse1"}
for i=11,36 do names[i]=string.char(97+i-11) end
local commands={[13]="+menu_context",[26]="headtrack_reset_home_pos",[33]="+forward",
    [67]="+showscores",[92]="gm_showhelp"}
local env=setmetatable({
    GM=gm,GAMEMODE=gm,CLIENT=true,CreateClientConVar=convar,GetConVar=function(k) return vars[k] end,
    KEY_NONE=0,KEY_FIRST=0,KEY_LAST=106,KEY_ESCAPE=70,KEY_C=13,KEY_P=26,KEY_G=17,KEY_PAGEUP=76,KEY_PAGEDOWN=77,
    KEY_TAB=67,KEY_F1=92,KEY_F2=93,KEY_BACKQUOTE=57,MOUSE_FIRST=107,
    input={
        GetKeyName=function(k) return names[k] end,
        LookupKeyBinding=function(k) return commands[k] end,
        IsKeyDown=function(k) return down[k]==true end,
        IsKeyTrapping=function() return state.trap end
    },
    IsValid=function(p) return type(p)=="table" end,
    gui={IsGameUIVisible=function() return state.game end,IsConsoleVisible=function() return state.console end},
    vgui={GetKeyboardFocus=function() return state.focus end,CursorVisible=function() return false end},
    chat={IsOpen=function() return state.chat end}
},{__index=_G})
dofile("tests/support/localization.lua")(env)
local function loadKeys()
    assert(loadfile(path,"t",env))()
    return assert(gm.PHKeys)
end
local keys=loadKeys()
local function defaults()
    for id,pair in pairs({selector={26,"P"},taunts={13,"C"},sprays={17,"G"},previous={76,"Page Up"},next={77,"Page Down"}}) do
        assert(keys.Code(id)==pair[1] and keys.Name(id)==pair[2],id)
    end
end
defaults()
assert(not keys.Enabled("selector") and keys.Enabled("taunts"),"lost previous menu preferences")
selector:SetBool(true)
assert(keys.Set("selector",21))
assert(keys.Set("taunts",22))
assert(not keys.Set("previous",17))
assert(keys.Set("sprays",25))
assert(keys.Set("previous",23))
assert(keys.Set("next",24))
keys=loadKeys()
assert(keys.Name("selector")=="K" and keys.Name("taunts")=="L" and keys.Name("sprays")=="O","menu keys lost on reload")
assert(keys.Code("previous")==23 and keys.Code("next")==24,"paging keys lost on reload")

local function reject(id,code)
    local before,enabled=keys.Code(id),keys.Enabled(id)
    local ok,reason=keys.Set(id,code)
    assert(ok==false and type(reason)=="string" and #reason>0,"missing explanation for "..tostring(code))
    assert(keys.Code(id)==before and keys.Enabled(id)==enabled,"rejected key changed the existing shortcut")
end
for _,code in ipairs({-1,21.5,70,107,999,22,23,33,92}) do reject("selector",code) end
reject("next",0)
assert(keys.Set("selector",26) and keys.Set("taunts",13),"original P and C bindings should work")
assert(keys.Set("taunts",0))
assert(not taunts:GetBool() and not keys.Enabled("taunts") and keys.Name("taunts")=="C")
down[13]=true
assert(not keys.Pressed("taunts"),"disabled taunt key still opens menu")
taunts:SetBool(true)
assert(not keys.Pressed("taunts"),"re-enabling while held triggered a shortcut")
down[13]=false
assert(not keys.Pressed("taunts"))
down[22]=true
assert(keys.Set("taunts",22) and not keys.Pressed("taunts"),"captured key opened the Taunt Menu")
down[22]=false
assert(not keys.Pressed("taunts"))
taunts:SetBool(false)
assert(keys.Set("selector",0) and not selector:GetBool() and keys.Code("selector")==26)
keys.Reset()
defaults()
assert(selector:GetBool() and taunts:GetBool(),"Reset must restore disabled shortcuts")
commands[13]="+reload"
local canPin,reason=keys.Enabled("taunts")
assert(not canPin and reason,"pinned taunts need a working return key")
commands[13]="+menu_context"
assert(keys.Enabled("taunts"))

-- A press made while typing or changing keys must not leak through on release of focus.
local visible={IsVisible=function() return true end}
local function masked(label,owner,field,value)
    owner[field]=value
    down[26]=true
    assert(not keys.Pressed("selector"),"opened during "..label)
    owner[field]=nil
    assert(not keys.Pressed("selector"),"replayed held key after "..label)
    down[26]=false
    assert(not keys.Pressed("selector"))
end
for _,flag in ipairs({"trap","game","console","chat"}) do masked(flag,state,flag,true) end
for _,name in ipairs({"TextEntry","DTextEntry"}) do
    masked(name,state,"focus",{GetClassName=function() return name end})
end
masked("F1",gm,"PHMainMenu",visible)
masked("Moving Sprays",gm,"PHSprayMenu",visible)
gm.PHSprayMenu=visible
down[17]=true
assert(keys.Pressed("sprays") and not keys.Pressed("sprays"),"cannot close spray picker with its own key")
down[17]=false
assert(not keys.Pressed("sprays"))
gm.PHSprayMenu=nil
masked("TAB",env,"g_ScoreBoard",visible)
commands[26]="+attack"
reject("selector",26)
down[26]=true
assert(not keys.Pressed("selector"),"a new engine binding triggered the Prop Selector")
commands[26]="headtrack_reset_home_pos"
down[26]=false
assert(not keys.Pressed("selector"))
down[26]=true
assert(keys.Pressed("selector") and not keys.Pressed("selector"),"repeated a held menu key")
env.g_ScoreBoard=visible
down[77]=true
keys.Sync("next")
assert(not keys.Pressed("next"),"holding a key while opening TAB changed pages")
down[77]=false
assert(not keys.Pressed("next"))
down[77]=true
assert(keys.Pressed("next") and not keys.Pressed("next"),"paging unavailable or repeated while holding TAB")
print("PASS shortcut preferences, conflicts, reset, input focus, held keys and TAB paging")
