-- Lua 5.4. Drive the real map ballot from typed server snapshots.
local path="addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_map_vote.lua"
local gm,hooks,receivers,sent={},{},{},{}
local w,h,now,active=640,480,10,false
local incoming,outgoing
local function read(kind)
    local field=assert(table.remove(incoming,1),"read past the map ballot")
    assert(field[1]==kind,"wrong map vote field type or width")
    return field[2]
end
local net={
    Receive=function(name,fn) receivers[name]=fn end,
    ReadUInt=read,ReadFloat=function() return read("float") end,ReadString=function() return read("string") end,
    Start=function(name) assert(not outgoing) outgoing={name} end,
    WriteUInt=function(n,bits)
        assert(n%1==0 and n>=0 and n<2^bits)
        outgoing[#outgoing+1]=bits.."/"..n
    end,
    SendToServer=function()
        sent[#sent+1]=table.concat(outgoing,",")
        outgoing=nil
    end
}
local function expect(message)
    assert(not outgoing and #sent==(message and 1 or 0) and sent[1]==message,
        "expected "..tostring(message)..", sent "..table.concat(sent,"; "))
    sent={}
end
local names={"ph_loft","cs_library","de_orchard"}
local function snapshot(id,choice,winner,counts,deadline)
    incoming={{32,id},{"float",deadline or (winner~=0 and 35 or 30)},{8,choice},{8,winner},{8,#names}}
    local bits=88
    for i,name in ipairs(names) do
        incoming[#incoming+1]={"string",name}
        incoming[#incoming+1]={16,counts[i]}
        bits=bits+(#name+1)*8+16
    end
    receivers.PH_MapVoteState(bits)
    assert(#incoming==0,"unread map vote fields")
    for i,row in ipairs(gm.PHMapVote.rows) do
        assert(row.count:GetText()==counts[i]..(counts[i]==1 and " vote" or " votes"),"stale tally on row "..i)
    end
    return gm.PHMapVote
end

local ui={}
local function noop() end
local function valid(p) return p and not p.removed and (not p.parent or valid(p.parent)) end
local function create(class,parent)
    local child=setmetatable({class=class,parent=parent},{__index=ui})
    if parent and parent.class=="DImage" then parent.symbol=child end
    return child
end
function ui:ScrollToChild(child) self.scrollTarget=child end
for method in ("SetFont SetDark SetBright SetContentAlignment SetScreenLock SetIcon SetTooltip "..
    "Dock DockMargin"):gmatch("%S+") do ui[method]=noop end
function ui:SetMouseInputEnabled(enabled) self.mouse=enabled end
function ui:SetKeepAspect(enabled) self.aspect=enabled end
function ui:SetImage(path) self.image=path end
function ui:SetMaterial(mat) self.image=mat.path end
function ui:SetSkin(s) self.skin=s end
function ui:SetTitle(s) self.title=s end
function ui:SetText(s) self.text=tostring(s) end
function ui:GetText() return self.text or "" end
function ui:SetEnabled(v) self.disabled=not v end
function ui:IsEnabled() return not self.disabled end
function ui:SetVisible(v) self.hidden=not v end
function ui:IsVisible() return valid(self) and not self.hidden and (not self.parent or self.parent:IsVisible()) end
function ui:SetPos(x,y) self.x,self.y=x,y end
function ui:SetSize(width,height) self.w,self.h=width,height end
function ui:SetZPos(z) self.z=z end
function ui:SetWide(width) self.w=width end
function ui:SetTall(height) self.h=height end
function ui:Think() self.baseThink=true end
function ui:MakePopup() self.popup=true end
function ui:SetDeleteOnClose(v) self.delete=v end
function ui:Remove() self.removed=true end
function ui:Close()
    self:SetVisible(false)
    if self.delete~=false then self:Remove() end
    if self.OnClose then self:OnClose() end
end
function gm:ScoreboardHide() self.boardHidden=true end
local hint
local previews={["maps/thumb/ph_loft.png"]=true,["maps/thumb/cs_library.png"]="broken",
    ["maps/cs_library.png"]=true,["maps/thumb/noicon.png"]=true}
local reads=0
local env=setmetatable({
    CLIENT=true,GM=gm,GAMEMODE=gm,net=net,IsValid=valid,vgui={Create=create},
    hook={Add=function(event,_,fn) hooks[event]=fn end},
    ScrW=function() return w end,ScrH=function() return h end,
    CurTime=function() return now end,RealTime=function() return now end,
    GetGlobalBool=function(key) return key=="InGamemodeVote" and active end,
    game={GetMap=function() return names[1] end},
    file={Exists=function(path,area) assert(area=="GAME") reads=reads+1 return previews[path]~=nil end},
    Material=function(path,flags)
        assert(flags=="smooth")
        return {path=path,IsError=function() return previews[path]~=true end}
    end,
    util={ToMinutesSeconds=function(s) return ("%02d:%02d"):format(math.floor(s/60),math.floor(s%60)) end},
    draw={SimpleTextOutlined=function(text) hint=text end},
    input={LookupBinding=function(cmd) assert(cmd=="gm_showhelp") return "f1" end},
    TOP=1,RIGHT=2,FILL=3,LEFT=4
},{__index=_G})
assert(loadfile(path,"t",env))()
hooks.InitPostEntity()
expect("PH_MapVoteSync")
hooks.OnReloaded()
assert(not gm:ShowMapVote())
expect()

-- A joining player can arrive after voting starts, with another menu open.
active=true
assert(not gm:ShowMapVote())
expect("PH_MapVoteSync")
for _,head in ipairs({{0,0,0},{0,0,13},{3,0,2},{0,3,2}}) do
    incoming={{32,4},{"float",30},{8,head[1]},{8,head[2]},{8,head[3]}}
    receivers.PH_MapVoteState(88)
    assert(not valid(gm.PHMapVote),"accepted invalid ballot header")
end
local welcome=create("DFrame")
gm.PHMainMenu=welcome
local f=snapshot(145,0,0,{3,1,0})
assert(f:IsVisible() and f.popup and f.skin=="Default" and gm.boardHidden)
assert(not welcome:IsVisible() and welcome.skipPicker,"vote opened the team picker under the ballot")
assert(#f.rows==#names and f.choice==0)
for i,path in ipairs({"maps/thumb/ph_loft.png","maps/cs_library.png","maps/thumb/noicon.png"}) do
    local icon=f.rows[i].icon
    assert(icon.class=="DImage" and icon.image==path and icon.aspect and icon.mouse==false)
    assert(icon.w==f.rows[i].h-6,"map image should fit the row")
    if i==3 then
        assert(icon.symbol.image=="icon16/map.png" and icon.symbol.mouse==false)
        assert(icon.symbol.x*2+icon.symbol.w==icon.w and icon.symbol.y*2+icon.symbol.h==icon.w)
    else
        assert(not icon.symbol)
    end
end
local firstReads=reads
assert(f.rows[1].name:GetText():find("Replay") and f.rows[2].name:GetText():find(names[2],1,true))
assert(f.clock:GetText():find("00:20",1,true))
local function resize(width,height)
    w,h=width,height
    f.baseThink=false
    f:Think()
    assert(f.baseThink and f.w>0 and f.h>0 and f.x>=0 and f.y>=0 and f.x+f.w<=w and f.y+f.h<=h)
    assert(math.abs(2*f.x+f.w-w)<=1 and f.y+f.h<=h-88,"off-center ballot or covered HUD")
    local controls={f.heading,f.clock,f.list,f.status,f.dismiss}
    assert(f.list.h%(f.rows[1].h+2)==0,"cut off a map icon at the bottom of the list")
    for i,p in ipairs(controls) do
        assert(p.w>0 and p.h>0 and p.x>=0 and p.y>=0 and p.x+p.w<=f.w and p.y+p.h<=f.h)
        for j=1,i-1 do
            local q=controls[j]
            assert(p.x+p.w<=q.x or q.x+q.w<=p.x or p.y+p.h<=q.y or q.y+q.h<=p.y,"overlap in ballot")
        end
    end
end
resize(640,480)
expect()
local function click(i) f.rows[i]:DoClick() end
click(2)
click(2)
click(1)
expect("PH_MapVoteCast,32/145,8/2")
assert(snapshot(145,2,0,{3,2,0})==f,"live tallies replaced the frame")
assert(not f.rows[2]:IsEnabled() and f.rows[1]:IsEnabled())
-- A reused ID cannot silently relabel a row under the cursor.
incoming={{32,145},{"float",30},{8,1},{8,0},{8,3}}
for i=3,1,-1 do
    incoming[#incoming+1]={"string",names[i]}
    incoming[#incoming+1]={16,7}
end
receivers.PH_MapVoteState()
assert(f.choice==2 and f.rows[1].count:GetText()=="3 votes","accepted reordered ballot")
now=11
click(2)
expect()
for _,size in ipairs({{1920,1080},{1280,1024},{3440,1440},{640,480}}) do
    resize(table.unpack(size))
    assert(f.choice==2 and f.rows[2].mark:GetText()=="Your vote","lost selection")
end
click(3)
expect("PH_MapVoteCast,32/145,8/3")
f.dismiss:DoClick()
assert(valid(f) and not f:IsVisible())
now=12
click(1)
hooks.HUDPaint()
assert(hint and hint:find("F1"),"no hint to reopen the ballot")
assert(snapshot(145,3,0,{3,1,1})==f and not f:IsVisible(),"tally reopened a dismissed ballot")
assert(gm:ShowMapVote())
assert(f:IsVisible() and f.choice==3 and f.rows[3].mark:GetText()=="Your vote")
assert(f.rows[2].mark:GetText()=="")
expect()

-- The local deadline closes the voting window before the final packet arrives.
now=30
f:Think()
click(1)
assert(not f.rows[1]:IsEnabled() and f.clock:GetText():find("00:00",1,true))
expect()
f:Close()
assert(snapshot(145,3,1,{4,1,1})==f and f:IsVisible(),"missed the result")
assert(f.winner==1 and f.rows[1].mark:GetText()=="Winner")
assert(f.list.scrollTarget==f.rows[1],"winner should be visible in a scrolled list")
assert(f.heading:GetText():find(names[1],1,true) and f.clock:GetText():find("00:05",1,true))
for _,row in ipairs(f.rows) do assert(not row:IsEnabled()) end
assert(snapshot(145,0,0,{4,1,1},50)==f and f.winner==1,"stale tally unlocked finished vote")
click(2)
expect()
-- A resync mid-ballot must also support a full 12-map slate at compact sizes.
now=36
hooks.OnReloaded()
expect("PH_MapVoteSync")
local counts={}
assert(reads==firstReads,"vote updates should reuse map icons")
previews["maps/thumb/noicon.png"]=nil
for i=1,12 do names[i]="ph_fixture_"..i counts[i]=i end
f=snapshot(240,12,0,counts,56)
assert(f.rows[1].icon.symbol.image=="icon16/map.png","missing fallback icon")
assert(#f.rows==12 and f:IsVisible() and f.rows[12].mark:GetText()=="Your vote")
for i,row in ipairs(f.rows) do assert(row.z==i,"unstable row order") end
resize(640,480)
resize(3840,2160)
expect()
print("PASS map vote sync, counts, choice, resizing, dismissal, F1 reopen, deadline and winner")
