-- Lua 5.4. Exercise the round boundary and rotation independently of the ballot UI.
local root = "addons/prophunt_original/gamemodes/"
local gm, pool, humans, current, now
local flags, commands, hooks, timers, announcements, changed, ballot
local downloads
local previewDir="materials/prop_hunt/maps/"
local images={["cs_hall.png"]=true,["cs_hall.jpg"]=true,["ph_box.jpg"]=true,["gm_construct.jpg"]=true}
local vars = {fretta_voting_enabled=true, fretta_voting_gamemode=true,
    fretta_votetime=20, fretta_votesneeded=0.75, fretta_votegraceperiod=30}
local function actor(id,bot)
    return {Nick=function() return "Player "..id end,
        IsPlayer=function() return true end, IsBot=function() return bot end,
        SetNWBool=function(self,k,v) self[k]=v end, GetNWBool=function(self,k) return self[k] end,
        ConCommand=function(self,cmd) assert(cmd=="-showscores") self.released=true end}
end
local function start(files,name)
    downloads={}
    pool,current,now=files,name,0
    flags,commands,hooks,timers,announcements={},{},{},{},{}
    humans,changed,ballot={actor(1),actor(2),actor(3),actor(4)},nil,nil
    gm={VotingDelay=5,BaseClass={HasReachedRoundLimit=function(_,n) return n>10 end}}
    function gm:PHStartBallot(maps,seconds,finish)
        assert(not ballot and #maps>=2 and #maps<=12)
        ballot={maps=maps,seconds=seconds,finish=finish}
        return true
    end
    local env=setmetatable({
        GM=gm, GAMEMODE=gm, HUD_PRINTTALK=3,
        math=setmetatable({Clamp=function(n,lo,hi) return math.min(hi,math.max(lo,n)) end},{__index=math}),
        engine={ActiveGamemode=function() return "prop_hunt" end},
        game={GetMap=function() return current end},
        file={Find=function(pattern,area)
            assert(pattern=="maps/*.bsp" and area=="GAME")
            return pool,{}
        end,Exists=function(path,area)
            assert(area=="GAME" and path:sub(1,#previewDir)==previewDir)
            return images[path:sub(#previewDir+1)]
        end},
        resource={AddSingleFile=function(path)
            assert(not downloads[path],"duplicate preview download")
            downloads[path]=true
        end},
        hook={Add=function(event,_,fn) hooks[event]=fn end},
        concommand={Add=function(k,fn) commands[k]=fn end},
        player={GetHumans=function() return humans end},
        IsValid=function(pl) return pl~=nil end,
        CurTime=function() return now end,
        SetGlobalBool=function(k,v) flags[k]=v end,
        GetConVar=function(k)
            assert(vars[k]~=nil,k)
            return {GetFloat=function() return vars[k] end,GetBool=function() return vars[k] end}
        end,
        timer={Create=function(k,d,n,fn)
            assert(n==1 and not timers[k])
            timers[k]={fn=fn,delay=d}
        end},
        gamemode={Call=function(event,voting)
            assert(event=="OnEndOfGame" and gm.IsEndOfGame and flags.IsEndOfGame)
            gm.endingWithVote=voting
        end},
        RunConsoleCommand=function(k,v)
            assert(k=="changelevel" and not changed,"unexpected gamemode switch or duplicate map change")
            changed=v
        end
    },{__index=_G})
    dofile("tests/support/notices.lua")(gm, function(line) announcements[#announcements+1]=line end)
    assert(loadfile(root.."prop_hunt/gamemode/sv_map_vote.lua","t",env))()
    hooks.InitPostEntity()
end
local function fire(k,delay)
    local t=assert(timers[k],k)
    assert(t.delay==delay)
    timers[k]=nil
    t.fn()
end
local function finish()
    assert(not flags.PH_MapVotePending, "requests alone cannot schedule a vote")
    gm:EndOfGame(true)
    gm:EndOfGame(true)
    assert(flags.PH_MapVotePending == (gm.endingWithVote and #humans > 0))
    fire("PH_MapVoteStart",5)
    assert(not flags.PH_MapVotePending)
    for _,pl in ipairs(humans) do assert(pl.released) end
end

start({"gm_flatgrass.bsp","gm_construct.bsp"},"gm_construct")
assert(not flags.PH_MapVoteAvailable and gm:HasReachedRoundLimit(11))
finish()
assert(not ballot and changed=="gm_construct")
for _,map in ipairs({"ph_only","gm_construct"}) do
    start({"ph_only.bsp","gm_construct.bsp"},map)
    commands.voteforchange(humans[1])
    assert(not flags.PH_MapVoteAvailable and not humans[1].WantsVote)
    finish()
    assert(not ballot and changed=="ph_only")
end

local files={"ph_box.bsp","cs_hall.bsp","PH_BOX.bsp","de-yard.bsp","de_mill-2.bsp",
    "gm_construct.bsp","ph_bad;quit.bsp","ph_../bad.bsp","ph_.bsp","ph_box.bsp.bak"}
start(files,"ph_box")
assert(flags.PH_MapVoteAvailable and table.concat(gm.PHMapPool,",")=="cs_hall,de_mill-2,ph_box")
assert(downloads[previewDir.."cs_hall.png"] and downloads[previewDir.."ph_box.jpg"])
assert(not downloads[previewDir.."cs_hall.jpg"] and not downloads[previewDir.."gm_construct.jpg"])
images["de_mill-2.png"]=true
hooks.OnReloaded()
assert(downloads[previewDir.."de_mill-2.png"])
commands.voteforchange(nil)
commands.voteforchange(actor(5,true))
vars.fretta_voting_gamemode=false
commands.voteforchange(humans[1])
assert(#announcements==0 and not humans[1].WantsVote)
vars.fretta_voting_gamemode=true
for i=1,3 do commands.voteforchange(humans[i]) end
commands.voteforchange(humans[1])
assert(#announcements==3 and not gm:HasReachedRoundLimit(2),"duplicate or grace period")
now=30
assert(gm:HasReachedRoundLimit(2) and not gm.IsEndOfGame and not ballot,"exact quorum at break")
table.remove(humans,1)
assert(not gm:HasReachedRoundLimit(2),"disconnected voter counted")
commands.voteforchange(humans[3])
finish()
assert(gm.endingWithVote and ballot.seconds==20 and not changed)
ballot.finish("de_mill-2")
assert(not changed)
fire("PH_MapVoteChange",5)
assert(changed=="de_mill-2")

local many={}
for i=1,50 do many[i]="ph_room"..i..".bsp" end
start(many,"ph_room8")
finish()
local seen={}
for _,map in ipairs(ballot.maps) do assert(not seen[map]) seen[map]=true end
assert(#ballot.maps==12 and seen.ph_room8)
ballot.finish(ballot.maps[1])
pool={"cs_remaining.bsp"}
fire("PH_MapVoteChange",5)
assert(changed=="cs_remaining","removed map was launched")

start(files,"ph_box")
vars.fretta_voting_enabled=false
commands.voteforchange(humans[1])
assert(not humans[1].WantsVote)
finish()
assert(not ballot and changed=="cs_hall")
start(files,"cs_hall")
finish()
assert(not ballot and changed=="de_mill-2","disabled voting must cycle past the first two maps")
vars.fretta_voting_enabled=true
start(files,"ph_box")
gm:EndOfGame(false)
assert(not flags.PH_MapVotePending)
fire("PH_MapVoteStart",5)
assert(not ballot and changed=="cs_hall")
start(files,"ph_box")
gm:EndOfGame(true)
pool={"ph_box.bsp"}
hooks.OnReloaded()
fire("PH_MapVoteStart",5)
assert(not flags.PH_MapVotePending and not ballot and changed=="ph_box","lost all alternatives while the scores were showing")
start(files,"ph_box")
humans={}
now=40
assert(not gm:HasReachedRoundLimit(1))
finish()
assert(not ballot and changed=="cs_hall")

-- Use the actual HUD refresh logic. The replicated flag can change while
-- the observer and the round result stay exactly the same.
local viewer, client = {}, {RoundBased=true}
function viewer:GetNWString() return "Default" end
function viewer:GetNWFloat() return 0 end
function viewer:Alive() return false end
function viewer:Team() return 1002 end
function viewer:IsObserver() return true end
function viewer:GetObserverMode() return 6 end
function viewer:GetObserverTarget() end
function client:InGamemodeVote() return ballot~=nil end
local function panel()
    return {
        Remove=function(self) self.removed=true end,
        SetText=function(self,text) self.text=text end,
        SizeToContents=function() end,
        AddItem=function(self,item,_,pos)
            assert(not self.item,"duplicate HUD notice")
            self.item,self.pos=item,pos
        end
    }
end
local hud=setmetatable({
    GM=client,GAMEMODE=client,TEAM_SPECTATOR=1002,OBS_MODE_ROAMING=6,
    LocalPlayer=function() return viewer end,CurTime=function() return now end,
    IsValid=function(p) return p and not p.removed end,
    GetGlobalBool=function(k) return flags[k] or false end,
    GetGlobalInt=function(k) return flags[k] or 0 end,GetGlobalEntity=function() end,
    fretta_voting_enabled={GetBool=function() return vars.fretta_voting_enabled end},
    net={Receive=function() end},vgui={Create=panel},Color=function() end,
    team={GetAllTeams=function() return {} end},GetGlobalString=function() return "Props win!" end
},{__index=_G})
local path=root.."fretta/gamemode/cl_hud.lua"
local file=assert(io.open(path,"r"))
local code=file:read("*a"):gsub("//","--"):gsub("!=","~="):gsub("!([%a_(])","not %1")
file:close()
assert(load(code:gsub("&&"," and "):gsub("||"," or "),"@"..path,"t",hud))()
local function notice(text,pos)
    client:RefreshHUD()
    local layout=hud.g_FrettaHUD
    assert((layout.item and layout.item.text)==text and layout.pos==pos)
    assert(not client:HUDNeedsUpdate(),"vote state forces a rebuild every frame")
end
start(files,"ph_box")
notice("Waiting for round start",8)
flags.PH_WaitingForPlayers=true
notice("Waiting for players to join",8)
-- Prop Hunt supplies a font mapper. Run it after adding the translated
-- HUD items, and only when the HUD actually rebuilds.
local styled
function client.PHApplyFonts(layout)
    assert(layout.item and styled~=layout.item)
    styled=layout.item
end
client.PHLanguageRevision=1
notice("Waiting for players to join",8)
assert(styled==hud.g_FrettaHUD.item)
client:RefreshHUD()
gm:EndOfGame(true)
notice("Map vote imminent",2)
assert(styled==hud.g_FrettaHUD.item)
vars.fretta_voting_enabled=false
notice("Waiting for players to join",8)
flags.PH_WaitingForPlayers=false
notice("Waiting for round start",8)
fire("PH_MapVoteStart",5)
assert(not ballot and not flags.PH_MapVotePending and changed=="cs_hall")
vars.fretta_voting_enabled=true
start(files,"ph_box")
flags.RoundResult=2
notice("Props win!",8)
gm:EndOfGame(true)
notice("Map vote imminent",2)
pool={"ph_box.bsp"}
hooks.OnReloaded()
notice("Props win!",8)
pool=files
hooks.OnReloaded()
notice("Map vote imminent",2)
fire("PH_MapVoteStart",5)
notice(nil,nil)
print("PASS upcoming vote HUD, scoreboard position, cancellation and active ballot")
print("PASS original map pool, zero/one map skips, early requests, quorum, grace, disabled vote and safe transition")

-- The inherited hook must reach the engine base and refresh the HUD once.
local calls={}
client.BaseClass={HUDPaint=function() calls[#calls+1]="base" end}
local derived=setmetatable({BaseClass=client},{__index=client})
function derived:OnHUDPaint() calls[#calls+1]="paint" end
function derived:RefreshHUD() calls[#calls+1]="refresh" end
hud.GAMEMODE=derived
derived:HUDPaint()
assert(table.concat(calls,",")=="base,paint,refresh")

-- Exercise both layouts across the start boundary without rebuilding labels.
function hud.vgui.Create(kind)
    local p=panel()
    function p:SetLabel(label) self.label=label end
    function p:SetValueFunction(read) self.read=read end
    if kind=="DHudBar" then
        function p:AddItem(child) self[child.label]=child end
    end
    return p
end
local starts,ends,reads=now+5,now+65,0
function hud.GetGlobalFloat(key)
    if key=="RoundStartTime" then reads=reads+1 return starts end
    assert(key=="RoundEndTime")
    return ends
end
local live,dead,respawn=panel(),panel(),panel()
hud.g_FrettaHUD=live
derived:UpdateHUD_Alive(true)
hud.g_FrettaHUD=dead
derived:UpdateHUD_Dead(false,true)
hud.g_FrettaHUD=respawn
derived:UpdateHUD_Dead(true,true)
assert(live.pos==2 and live.item.ROUND and dead.pos==8 and dead.item.label=="TIME")
assert(respawn.pos==8 and respawn.item.label=="SPAWN IN" and respawn.item.read()==0)
local function clocks(deadline)
    reads=0
    assert(live.item.TIME.read()==deadline and dead.item.read()==deadline and reads==2)
end
clocks(starts)
now=starts
clocks(ends)
now,ends=now+1,-1
clocks(-1)
print("PASS single inherited HUD dispatch, live, dead, paused and respawn timers")
