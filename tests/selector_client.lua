-- Run with Lua 5.4. Exercise the real client selector with mocked input, VGUI and networking.
local file = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_selector.lua"
local function noop() end
local hooks, commands, receivers, sent = {}, {}, {}, {}
local pl = {team=2, alive=true}
function pl:Team() return self.team end
function pl:Alive() return self.alive end
function pl:IsObserver() return self.observer end

local net = {Receive=function(name,cb) receivers[name]=cb end}
local packet, input
function net.Start(name) packet={name} end
function net.WriteUInt(n,bits) assert(bits==16) packet[2]=n end
function net.SendToServer() sent[#sent+1]=packet end
function net.ReadUInt(bits) return assert(input[bits]) end
function net.ReadData(n) assert(n==input[16]) return "compressed" end
local models = {
    {id=42,name="Barrel",model="models/props_c17/oildrum001.mdl",weight="12 lbs",health=40,material="Metal",lore="Oil"},
    {id=71,name="Pop can",model="models/props_junk/PopCan01a.mdl",weight="1 lb",health=1,material="Aluminum",lore="Soda"}
}
local function open(uses)
    input={[8]=uses,[16]=10}
    receivers.PH_SelectorOpen()
end

local panels, focus = {}
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local ui = {}
function ui:Remove() self.removed=true end
function ui:Close() self:Remove() if self.OnClose then self:OnClose() end end
function ui:GetClassName() return self.class end
function ui:GetText() return self.text or "" end
function ui:SetText(s) self.text=s end
function ui:SetSize(w,h) self.w,self.h=w,h end
function ui:GetWide() return self.w or 640 end
function ui:GetTall() return self.h or 480 end
function ui:SetVisible(v) self.hidden=not v end
function ui:SetEnabled(v) self.disabled=not v end
function ui:GetVBar() return self end
function ui:GetScroll() return self.scroll or 0 end
function ui:SetScroll(value) self.scroll=value end
-- The harness exercises input, filtering and actions, skipping paint and preview rendering.
for name in ("SetTitle SetMinWidth SetMinHeight SetSizable SetScreenLock Center MakePopup Think OnMouseReleased " ..
    "Dock DockMargin SetTall SetFont SetTextColor SetConVar SizeToContents SetPlaceholderText SetUpdateOnType " ..
    "SetContentAlignment SetMouseInputEnabled SetFOV SetTooltip SetModel GetEntity SetPos SetWrap SetAutoStretchVertical"):gmatch("%S+") do
    ui[name]=noop
end
local function create(class,parent)
    local p=setmetatable({class=class,parent=parent},{__index=ui})
    panels[#panels+1]=p
    return p
end
local function find(class, id)
    for i=#panels,1,-1 do
        local p=panels[i]
        if valid(p) and not p.hidden and p.class==class then
            if not id or p.data and p.data.id==id then return p end
            if type(id)=="string" and p:GetText():lower():find(id,1,true)==1 then return p end
        end
    end
end
local down, enabled, now = false, true, 0
local env=setmetatable({
    CLIENT=true, TEAM_PROPS=2, KEY_P=26, net=net,
    LocalPlayer=function() return pl end, IsValid=valid,
    Color=function(...) return {...} end, Vector=function(...) return {...} end,
    ScrW=function() return 1280 end, ScrH=function() return 720 end,
    math=setmetatable({Clamp=function(n,a,b) return math.min(math.max(n,a),b) end},{__index=math}),
    hook={Add=function(event,_,cb) hooks[event]=cb end},
    concommand={Add=function(name,cb) commands[name]=cb end},
    CreateClientConVar=function() return {GetBool=function() return enabled end} end,
    gui={IsGameUIVisible=noop}, chat={IsOpen=noop}, CurTime=function() return now end,
    surface={CreateFont=noop,PlaySound=noop,SetFont=noop,GetTextSize=function(s) return #s*8 end},
    vgui={Create=create,CursorVisible=noop,GetKeyboardFocus=function() return valid(focus) and focus end},
    input={IsKeyDown=function(key) return key==26 and down end},
    util={Decompress=function(s) assert(s=="compressed") return "json" end,
          JSONToTable=function(s) assert(s=="json") return models end},
},{__index=_G})
assert(loadfile(file,"t",env))()
local function press()
    now=now+1
    down=true hooks.Think()
    now=now+1 hooks.Think() -- Hold beyond the request cooldown.
    down=false hooks.Think()
end

pl.team=1 press() open(2)
assert(#sent==0 and not find("DFrame"), "Hunters cannot open")
pl.team=2 enabled=false press()
assert(#sent==0, "disabled P shortcut")
commands.ph_propselector_menu()
assert(#sent==1 and sent[1][1]=="PH_SelectorRequest", "console command works without P")
enabled=true
open(2)
focus=assert(find("DTextEntry"))
press()
assert(find("DFrame") and #sent==1, "typing P must not close search")
focus=nil
press()
assert(not find("DFrame") and #sent==1, "P closes the selector")
press()
assert(#sent==2 and sent[2][1]=="PH_SelectorRequest", "one request per key press")
open(2)
find("Panel"):Think()
local search=find("DTextEntry")
local function filter(s) search:SetText(s) search:OnChange() end
filter("no matches")
assert(not find("DButton",42) and not find("DButton",71))
filter("  AluMinUm ")
assert(not find("DButton",42), "filter by material")
local can=assert(find("DButton",71))
can:DoRightClick()
local details=assert(find("DFrame"))
assert(details~=search.parent and #sent==2, "details shouldn't spend a change")
can:DoClick()
assert(not find("DFrame") and #sent==3 and sent[3][1]=="PH_SelectorChoose" and sent[3][2]==71,
    "select the offered ID, not the filtered card index")

-- Optional arguments require the corresponding control to be present.
local required={}
for _,name in ipairs(arg or {}) do required[name]=true end
for name,channel in pairs({replace="PH_SelectorReplace",reset="PH_SelectorReset"}) do
    open(1)
    local action=find("DButton",name)
    assert(action or not required[name],"missing "..name)
    if action then
        assert(not action.disabled)
        action:DoClick()
        assert(not find("DFrame") and sent[#sent][1]==channel and not sent[#sent][2])
        open(0)
        assert(find("DButton",name).disabled)
        print("PASS "..name.." action")
    end
end
open(0)
find("Panel"):Think()
local before,selector=#sent,find("DFrame")
find("DButton",42):DoClick()
assert(#sent==before and valid(selector) and find("DFrame")~=selector, "browse when out of changes")
pl.alive=false hooks.Think()
assert(not find("DFrame"), "death closes selector and details")
print("PASS selector shortcut, command, focus, search, details, selection ID, out of changes and death")
