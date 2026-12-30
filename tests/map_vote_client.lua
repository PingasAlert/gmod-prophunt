-- Lua 5.4. Drive the real map ballot from typed server snapshots.
local path="addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm,hooks,receivers,sent={},{},{},{}
local w,h,now,active=640,480,7,false
local sounds,frameNumber={},1
local open,close,cast="garrysmod/ui_click.wav","garrysmod/ui_return.wav","ui/buttonclickrelease.wav"
local function expectSound(path)
    assert(#sounds==(path and 1 or 0) and sounds[1]==path,
        "expected "..(path or "silence")..", heard "..table.concat(sounds,", "))
    sounds,frameNumber={},frameNumber+1
end
local modern=false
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
local function tally(id,choice,counts,bits)
    incoming={{32,id},{8,choice},{8,#counts}}
    for _,n in ipairs(counts) do incoming[#incoming+1]={16,n} end
    receivers.PH_MapVoteTally(bits or 48+16*#counts)
end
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
    if class=="DFrame" then
        child.btnMinim=create("DButton",child)
        child.btnMinim:SetEnabled(false)
    end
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
    surface={PlaySound=function(sound) sounds[#sounds+1]=sound end},
    FrameNumber=function() return frameNumber end,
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
    util={ToMinutesSeconds=function(s) return ("%02d:%02d"):format(math.floor(s/60),math.floor(s%60)) end,
        NetworkStringToID=function(name) assert(name=="PH_MapVoteTally") return modern and 5 or 0 end},
    draw={SimpleTextOutlined=function(text) hint=text end},
    input={LookupBinding=function(cmd) assert(cmd=="gm_showhelp") return "f1" end},
    TOP=1,RIGHT=2,FILL=3,LEFT=4
},{__index=_G})
dofile("tests/support/localization.lua")(env)
assert(loadfile(path.."cl_derma.lua","t",env))()
assert(loadfile(path.."cl_map_vote.lua","t",env))()
hooks.InitPostEntity()
expect("PH_MapVoteSync")
hooks.OnReloaded()
assert(not gm:ShowMapVote())
expect()

-- A joining player can arrive after voting starts, with another menu open.
active=true
assert(not gm:ShowMapVote())
expect("PH_MapVoteSync")
-- A dropped opening packet needs one full sync, even in a burst of tallies.
modern=true
now=8
hooks.InitPostEntity()
expect("PH_MapVoteTally")
tally(145,0,{0,0,0})
expect()
now=9
for i=1,10 do tally(145,0,{1,0,i}) end
expect("PH_MapVoteTally")
assert(not valid(gm.PHMapVote))
now=10
for _,bits in ipairs({0,47,48,80,95,97,240,256}) do tally(145,0,{1,1,1},bits) end
tally(145,4,{1,1,1})
tally(145,0,{})
tally(0,0,{1,1,1})
expect()
for _,head in ipairs({{0,0,0},{0,0,13},{3,0,2},{0,3,2}}) do
    incoming={{32,4},{"float",30},{8,head[1]},{8,head[2]},{8,head[3]}}
    receivers.PH_MapVoteState(88)
    assert(not valid(gm.PHMapVote),"accepted invalid ballot header")
end
local welcome=create("DFrame")
gm.PHMainMenu=welcome
gm.PHDerma.Popup(welcome,true)
expectSound()
local f=snapshot(145,0,0,{3,1,0})
expectSound(open)
assert(f:IsVisible() and f.popup and f.skin=="Default" and gm.boardHidden)
assert(f.dismiss:GetText()=="Minimize" and f.btnMinim:IsEnabled() and f.delete==false)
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
-- The wrong ballot, row count, choice or wire size cannot touch live rows.
tally(144,1,{7,7,7})
tally(145,0,{7,7})
tally(145,4,{7,7,7})
tally(145,1,{7,7,7},95)
assert(f.choice==0 and f.rows[1].count:GetText()=="3 votes")
expect()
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
expectSound()
local function click(i) f.rows[i]:DoClick() end
click(2)
expectSound(cast)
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
expectSound()
for _,size in ipairs({{1920,1080},{1280,1024},{3440,1440},{640,480}}) do
    resize(table.unpack(size))
    assert(f.choice==2 and f.rows[2].mark:GetText()=="Your vote","lost selection")
end
click(3)
expect("PH_MapVoteCast,32/145,8/3")
expectSound(cast)
f.dismiss:DoClick()
expectSound(close)
assert(valid(f) and not f:IsVisible())
now=12
click(1)
hooks.HUDPaint()
assert(hint and hint:find("F1"),"no hint to reopen the ballot")
tally(145,3,{3,1,1})
assert(#incoming==0 and gm.PHMapVote==f and not f:IsVisible(),"tally reopened a dismissed ballot")
assert(f.rows[3].count:GetText()=="1 vote" and f.deadline==30)
expectSound()
assert(gm:ShowMapVote())
expectSound(open)
assert(gm:ShowMapVote())
expectSound()
assert(f:IsVisible() and f.choice==3 and f.rows[3].mark:GetText()=="Your vote")
assert(f.rows[2].mark:GetText()=="")
expect()
click(2)
expect("PH_MapVoteCast,32/145,8/2")
expectSound(cast)
-- Missed intermediate updates are harmless. All counts are absolute.
tally(145,2,{9,5,0})
assert(f.rows[1].count:GetText()=="9 votes" and f.rows[3].count:GetText()=="0 votes")
assert(gm.PHMapVote==f and f.rows[2].mark:GetText()=="Your vote")

-- The local deadline closes the voting window before the final packet arrives.
now=30
f:Think()
click(1)
assert(not f.rows[1]:IsEnabled() and f.clock:GetText():find("00:00",1,true))
expect()
expectSound()
f.btnMinim:DoClick()
expectSound(close)
assert(not f:IsVisible())
assert(snapshot(145,3,1,{4,1,1})==f and f:IsVisible(),"missed the result")
expectSound(open)
assert(f.winner==1 and f.rows[1].mark:GetText()=="Winner")
assert(f.list.scrollTarget==f.rows[1],"winner should be visible in a scrolled list")
assert(f.heading:GetText():find(names[1],1,true) and f.clock:GetText():find("00:05",1,true))
for _,row in ipairs(f.rows) do assert(not row:IsEnabled()) end
assert(snapshot(145,0,0,{4,1,1},50)==f and f.winner==1,"stale tally unlocked finished vote")
tally(145,2,{0,9,0})
assert(f.choice==3 and f.winner==1 and f.rows[1].count:GetText()=="4 votes")
click(2)
expect()
expectSound()
-- A resync mid-ballot must also support a full 12-map slate at compact sizes.
now=36
hooks.OnReloaded()
expect("PH_MapVoteTally")
local counts={}
assert(reads==firstReads,"vote updates should reuse map icons")
previews["maps/thumb/noicon.png"]=nil
for i=1,12 do names[i]="ph_fixture_"..i counts[i]=i end
f=snapshot(240,12,0,counts,56)
tally(240,1,{12,11,10,9,8,7,6,5,4,3,2,1})
assert(#incoming==0 and f.choice==1 and f.rows[12].count:GetText()=="1 vote")
tally(240,12,counts)
assert(f.rows[1].icon.symbol.image=="icon16/map.png","missing fallback icon")
assert(#f.rows==12 and f:IsVisible() and f.rows[12].mark:GetText()=="Your vote")
for i,row in ipairs(f.rows) do assert(row.z==i,"unstable row order") end
resize(640,480)
resize(3840,2160)
expect()

-- Host artwork works for any roster entry, including a mixed-case replay.
-- A bad thumbnail should not suppress a usable map browser preview.
names={"PH_ROOFTOP","cs_hall","de_new-map","ph_gallery"}
previews["materials/prop_hunt/maps/ph_rooftop.jpg"]=true
previews["prop_hunt/maps/ph_rooftop.jpg"]=true
previews["maps/thumb/PH_ROOFTOP.png"]=true
previews["prop_hunt/maps/cs_hall.png"]=true
previews["materials/maps/thumb/de_new-map.jpg"]=true
previews["maps/thumb/de_new-map.jpg"]=true
previews["prop_hunt/maps/ph_gallery.png"]="broken"
previews["maps/ph_gallery.png"]=true
f=snapshot(241,0,0,counts,56)
assert(f.rows[1].name:GetText():find("Replay") and f.rows[1].icon.image=="prop_hunt/maps/ph_rooftop.jpg")
assert(f.rows[2].icon.image=="prop_hunt/maps/cs_hall.png")
assert(f.rows[3].icon.image=="maps/thumb/de_new-map.jpg")
assert(f.rows[4].icon.image=="maps/ph_gallery.png")
local lastReads=reads
for _,bad in ipairs({"../bad", "", "ph_egg.jpg", string.rep("a",64)}) do
    incoming={{32,242},{"float",56},{8,0},{8,0},{8,2},{"string",bad},{16,0}}
    receivers.PH_MapVoteState()
    assert(gm.PHMapVote==f and reads==lastReads)
end

-- Mounted maps without local artwork can use the actual parent Workshop
-- item's preview. A similar title, disabled addon or loose BSP is insufficient.
local scans,requests,downloads,materials=0,{},{},0
env.engine={GetAddons=function()
    scans=scans+1
    return {
        {mounted=true,wsid="1234",title="Office Pack"},
        {mounted=true,wsid="0",title="Extra",file="cache\\workshop\\2345.gma"},
        {mounted=true,wsid="3000",title="ph_unknown"},
        {mounted=false,wsid="4000",title="Inactive"},
        {mounted=true,wsid="0",title="Local",file="addons/5000.gma"}
    }
end}
local mounted={
    ["Office Pack"]={"ph_office.bsp","ph_loft.bsp"},
    Extra={"ph_smallhouse.bsp"},ph_unknown={"ph_unrelated.bsp"},
    Inactive={"ph_unknown.bsp"},Local={"ph_unknown.bsp"}
}
env.file.Find=function(pattern,area)
    assert(pattern=="maps/*.bsp")
    return mounted[area]
end
local exists=env.file.Exists
env.file.Exists=function(name,area)
    if area=="WORKSHOP" then return name~="maps/ph_loose.bsp" end
    return exists(name,area)
end
env.steamworks={
    FileInfo=function(id,callback) requests[#requests+1]={id,callback} end,
    Download=function(id,uncompress,callback) downloads[id]={uncompress,callback} end
}
env.AddonMaterial=function(path)
    materials=materials+1
    return {path=path,IsError=function() return path=="bad.cache" end}
end
names={"ph_loose","ph_loft"}
snapshot(246,0,0,counts,56)
assert(scans==0 and #requests==0)
names={"ph_office","ph_smallhouse","ph_unknown","ph_loft"}
f=snapshot(242,0,0,counts,56)
assert(scans==1 and #requests==2 and requests[1][1]=="1234" and requests[2][1]=="2345")
assert(f.rows[1].name:GetText():find("Replay") and valid(f.rows[1].icon.symbol))
requests[1][2]({previewid="9001234567890123456"})
requests[2][2]({previewid="6"})
local preview=downloads["9001234567890123456"]
assert(preview[1]==false)
preview[2]("office.cache")
downloads["6"][2]("bad.cache")
assert(f.rows[1].icon.image=="office.cache" and not valid(f.rows[1].icon.symbol))
assert(valid(f.rows[2].icon.symbol) and valid(f.rows[3].icon.symbol))
snapshot(242,1,0,counts,56)
assert(scans==1 and #requests==2)

-- Ignore pending metadata and preview callbacks when another ballot replaces this one.
snapshot(243,0,0,counts,56)
requests[3][2]({previewid="7"})
f=snapshot(244,0,0,counts,56)
downloads["7"][2]("late.cache")
requests[4][2]({previewid="8"})
assert(materials==2 and not downloads["8"] and valid(f.rows[1].icon.symbol))
requests[5][2](nil)
requests[6][2]({previewid="0"})
assert(not downloads["0"] and valid(f.rows[2].icon.symbol))
env.steamworks.FileInfo=function() error("offline") end
assert(valid(snapshot(245,0,0,counts,56).rows[1].icon.symbol))
expect()
print("PASS map vote sync, counts, choice, resizing, dismissal, F1 reopen, deadline and winner")
