-- Lua 5.4. Exercise the real Taunt Menu callbacks with simulated input and Derma.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_taunts.lua"
local gm, me = {}, {side=2}
function me:Team() return self.side end
function me:Alive() return not self.dead end
function me:IsObserver() return self.observer end

local receivers, sent, hooks = {}, {}, {}
local packet, input
local function read(kind)
    local field = assert(table.remove(input,1), "unexpected read")
    assert(field[1] == kind, "wrong net field")
    return field[2]
end
local net = {
    Receive=function(name,fn) receivers[name]=fn end,
    Start=function(name) packet={name} end,
    WriteUInt=function(n,bits)
        assert(n%1==0 and n>=0 and n<2^bits)
        packet[#packet+1]=bits.."/"..n
    end,
    SendToServer=function() sent[#sent+1]=table.concat(packet,",") end,
    ReadUInt=read, ReadFloat=function() return read("float") end, ReadString=function() return read("string") end
}
local function expect(message)
    assert(#sent==1 and sent[1]==message,"expected "..message..", got "..table.concat(sent,"; "))
    sent={}
end

local w,h = 640,480
local function noop() end
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local ui = {}
local function create(class,parent)
    local panel=setmetatable({class=class,parent=parent},{__index=ui})
    if class=="DListView" then panel.Lines,panel.Sorted={},{} end
    return panel
end
function ui:GetClassName() return self.class end
function ui:Close() self.removed=true if self.OnClose then self:OnClose() end end
function ui:SetSkin(s) self.skin=s end
function ui:SetText(text) self.text=text end
function ui:GetText() return self.text or "" end
function ui:SetValue(value) self.value=value end
function ui:GetValue() return self.value end
function ui:SetEnabled(enabled) self.disabled=not enabled end
function ui:IsEnabled() return not self.disabled end
function ui:SetConVar(name) self.convar=name end
function ui:SetSize(x,y) self.w,self.h=x,y end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:Center() self:SetPos(math.floor((w-self.w)/2),math.floor((h-self.h)/2)) end
function ui:SetMouseInputEnabled(on) self.mouse=on end
function ui:SetKeyboardInputEnabled(on) self.keyboard=on end
function ui:MakePopup() self.mouse,self.keyboard=true,true end
-- DListView keeps the server order in Lines while header clicks reorder Sorted.
function ui:AddColumn() return create("DListView_Column",self) end
function ui:AddLine(...)
    local row=create("DListView_Line",self)
    row.id,row.columns,row.sort=#self.Lines+1,{...},{}
    self.Lines[row.id],self.Sorted[row.id]=row,row
    return row
end
function ui:GetID() return self.id end
function ui:SetSortValue(i,v) self.sort[i]=v end
function ui:SortByColumn(i,desc)
    table.sort(self.Sorted,function(a,b)
        if desc then a,b=b,a end
        return (a.sort[i] or a.columns[i]) < (b.sort[i] or b.columns[i])
    end)
end
function ui:SelectItem(row)
    self:OnRowSelected(row.id,row)
end
for name in ("SetTitle SetIcon SetScreenLock SetTooltip SetBright SetMin SetMax SetDecimals " ..
    "SetDefaultValue SetMultiSelect SetFixedWidth SetZPos"):gmatch("%S+") do
    ui[name]=noop
end

local now,round,playing=10,1,true
local down,enabled,focus=false,true,nil
local blocked={}
local env=setmetatable({
    GM=gm,GAMEMODE=gm,CLIENT=true,TEAM_HUNTERS=1,TEAM_PROPS=2,KEY_C=13,net=net,
    IsValid=valid,LocalPlayer=function() return me end,
    ScrW=function() return w end,ScrH=function() return h end,
    CurTime=function() return now end,RealTime=function() return now end,
    GetGlobalBool=function(name) assert(name=="InRound") return playing end,
    GetGlobalInt=function(name) assert(name=="RoundNumber") return round end,
    math=setmetatable({Clamp=function(n,a,b) return math.min(math.max(n,a),b) end,
        Round=function(n) return math.floor(n+0.5) end},{__index=math}),
    hook={Add=function(_,name,fn) hooks[name]=fn end},
    CreateClientConVar=function(name)
        assert(name=="ulx_tauntmenu_c_bind")
        return {GetBool=function() return enabled end}
    end,
    gui={IsGameUIVisible=function() return blocked.game end,IsConsoleVisible=function() return blocked.console end},
    chat={IsOpen=function() return blocked.chat end},
    input={IsKeyDown=function(key) assert(key==13) return down end},
    vgui={Create=create,GetKeyboardFocus=function() return focus end,CursorVisible=function() return blocked.cursor end}
},{__index=_G})
assert(loadfile(path,"t",env))()

local function tick(delta)
    now=now+(delta or 0)
    hooks.PH_TauntKey()
end
local function press()
    down=true tick(1)
    tick(1) -- Holding C must not issue a second request.
    down=false tick()
end
local function open(token,seconds,empty)
    input={{16,token},{"float",seconds},{10,empty and 0 or 2}}
    if not empty then
        input[4],input[5]={"string","phe_taunts/example_sound.ogg"},{16,831}
        input[6],input[7]={"string","phe_taunts/sub/short.ogg"},{16,9}
    end
    receivers.PH_TauntList()
    tick()
    return gm.PHTauntMenu
end
local function checkLayout(f)
    assert(f.x>=0 and f.y>=0 and f.x+f.w<=w and f.y+f.h<=h)
    local controls={f.list,f.pitch,f.reset,f.shortcut,f.pin,f.status,f.play,f.cancel}
    for i,p in ipairs(controls) do
        assert(p.x>=0 and p.y>=0 and p.w>0 and p.h>0 and p.x+p.w<=f.w and p.y+p.h<=f.h)
        for j=1,i-1 do
            local b=controls[j]
            assert(p.x+p.w<=b.x or b.x+b.w<=p.x or p.y+p.h<=b.y or b.y+b.h<=p.y,"overlapping controls")
        end
    end
end
local function wait(token,seconds)
    input={{16,token},{"float",seconds}}
    receivers.PH_TauntWait()
    tick()
end

enabled=false press() enabled=true
for _,name in ipairs({"game","console","chat","cursor"}) do
    blocked[name]=true
    down=true tick(1)
    blocked[name]=false tick(1)
    down=false tick()
end
for _,class in ipairs({"DTextEntry","TextEntry"}) do focus=create(class) press() end
focus=nil
me.dead=true press() me.dead=false
me.observer=true press() me.observer=false
me.side=1002 press() me.side=2
playing=false press() playing=true
assert(#sent==0,"ignore C while typing, in another menu or ineligible")

press()
expect("PH_TauntOpen")
local f=open(50,0)
assert(valid(f) and f.skin=="Default" and #input==0)
checkLayout(f)
assert(f.shortcut.convar=="ulx_tauntmenu_c_bind")
assert(f.pitch:GetValue()==100 and not f.play:IsEnabled())
assert(f.list.Lines[1].columns[1]=="example sound" and f.list.Lines[1].columns[2]=="1:23")
f.list:SortByColumn(2,false)
local row=f.list.Sorted[1]
assert(row.tauntIndex==2 and row.columns[2]=="0.9s")
f.list:SelectItem(row)
f.pitch:SetValue(150)
f.reset:DoClick()
assert(f.pitch:GetValue()==100)
f.pitch:SetValue(122.75)
assert(f.play:IsEnabled() and #sent==0,"selection alone must not play")
f.play:DoClick()
f.play:DoClick()
expect("PH_TauntPlay,16/50,10/2,8/123")
wait(50,3)
assert(not f.play:IsEnabled())
f.list:DoDoubleClick(row:GetID(),row)
assert(#sent==0,"double-click must respect the cooldown")
tick(3.1)
assert(f.play:IsEnabled())

f.pin:DoClick()
assert(not f.mouse and not f.keyboard)
blocked.chat=true press() blocked.chat=false
focus=create("TextEntry") press() focus=nil
assert(valid(f) and not f.mouse and not f.keyboard,"typing C must not activate the pinned menu")
press()
assert(valid(f) and f.mouse and f.keyboard and #sent==0,"C returns to the pinned window")
f.pin:DoClick()
enabled=false tick(1)
assert(f.mouse and f.keyboard and not f.pin:IsEnabled(),"disabling C releases a pinned menu")
enabled=true
w,h=1920,1080
tick(1)
checkLayout(f)
press()
assert(not valid(f) and #sent==0,"C closes the open menu")

me.side=1
press()
expect("PH_TauntOpen")
f=open(51,2)
row=f.list.Lines[1]
f.list:SelectItem(row)
wait(50,0)
assert(not f.play:IsEnabled(),"a stale reply cannot clear a new cooldown")
wait(50,30)
tick(2.1)
assert(f.play:IsEnabled(),"a stale reply cannot extend a new cooldown")
f.list:DoDoubleClick(row:GetID(),row)
expect("PH_TauntPlay,16/51,10/1,8/100")
assert(not f.play:IsEnabled())
tick(1.1)
assert(f.play:IsEnabled(),"a lost server reply must not lock the menu")
round=round+1 tick()
assert(not valid(f))

f=open(52,0,true)
assert(valid(f) and not f.play:IsEnabled() and f.status:GetText()~="")
f.play:DoClick()
assert(#sent==0)
me.dead=true tick()
assert(not valid(f) and not valid(open(53,0)),"ignore an offer received after death")
me.dead=false
f=open(54,0)
f.list:SelectItem(f.list.Lines[1])
me.side=2
f.play:DoClick()
assert(#sent==0 and not valid(f),"reject a stale click before the next Think")
f=open(55,0)
me.side=1 tick()
assert(not valid(f),"team changes invalidate the menu")
f=open(56,0)
playing=false tick()
assert(not valid(f),"round end closes the menu")
print("PASS Taunt Menu layout, shortcut, pinning, eligibility, sorted selection, pitch, cooldown and stale replies")
