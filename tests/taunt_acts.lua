-- Lua 5.4. Test the Animation tab and native console command against the
-- same round state, without an audio offer or any custom net messages.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sh_taunt_acts.lua"
local constants = {
    ACT_SIGNAL_FORWARD=53, ACT_SIGNAL_GROUP=54, ACT_SIGNAL_HALT=55,
    ACT_GMOD_GESTURE_AGREE=1610, ACT_GMOD_GESTURE_BECON=1611, ACT_GMOD_GESTURE_BOW=1612,
    ACT_GMOD_GESTURE_DISAGREE=1613, ACT_GMOD_TAUNT_SALUTE=1614, ACT_GMOD_GESTURE_WAVE=1615,
    ACT_GMOD_TAUNT_PERSISTENCE=1616, ACT_GMOD_TAUNT_MUSCLE=1617, ACT_GMOD_TAUNT_LAUGH=1618,
    ACT_GMOD_TAUNT_CHEER=1620, ACT_GMOD_GESTURE_TAUNT_ZOMBIE=1641,
    ACT_GMOD_TAUNT_DANCE=1642, ACT_GMOD_TAUNT_ROBOT=1643
}
local expected = {
    dance=1642, agree=1610, becon=1611, bow=1612, cheer=1620, disagree=1613, forward=53,
    group=54, halt=55, laugh=1618, muscle=1617, pers=1616, robot=1643, salute=1614,
    wave=1615, zombie=1641
}
local now, enabled = 130, true
local flags = {InRound=true, IsEndOfGame=false}
local function loadActs(server)
    local gm = {}
    function gm:FeatureEnabled(key) assert(key=="taunts") return enabled end
    local env = setmetatable({
        GM=gm, GAMEMODE=gm, SERVER=server, CLIENT=not server,
        TEAM_HUNTERS=1, HUNTER_BLINDLOCK_TIME=30,
        IsValid=function(pl) return pl and not pl.removed end,
        GetGlobalBool=function(key) return flags[key] end,
        GetGlobalFloat=function(key) assert(key=="RoundStartTime") return 100 end,
        CurTime=function() return now end
    }, {__index=function(_, key) return constants[key] or _G[key] end})
    if not server then dofile("tests/support/localization.lua")(env) end
    assert(loadfile(path, "t", env))()
    return gm
end
local client, server = loadActs(false), loadActs(true)
local hunter = {side=1, PHNextTaunt=999, PHAutoTaunt={deadline=155}}
function hunter:IsPlayer() return not self.other end
function hunter:Team() return self.side end
function hunter:Alive() return not self.dead end
function hunter:IsObserver() return self.observer end
function hunter:IsFrozen() return self.frozen end
function hunter:IsPlayingTaunt() return self.playing end
function hunter:SelectWeightedSequence(id)
    assert(self.side==1, "looked up a gesture on a hidden Prop owner")
    if self.missing==id then return -1 end
    if self.fallback then return 0 end
    return id+5
end
function hunter:GetSequenceActivity(sequence)
    assert(sequence>=0)
    if sequence==0 then return self.default or 0 end
    return sequence-5
end
function hunter:SequenceDuration(sequence)
    assert(sequence>=0)
    return self.empty and 0 or 1
end

local function check(index, allowed)
    local clientOK, reason = client:CanPerformTauntAct(hunter, index)
    local serverOK = server:PlayerShouldTaunt(hunter, client.PHTauntActs[index].activity)
    assert(clientOK==allowed and serverOK==allowed, reason or "unexpected permission")
    if not allowed then assert(#reason>0 and #reason<=48) end
end
assert(not client.PlayerShouldTaunt and client.PHTauntActs[1].verb=="dance")
for i, act in ipairs(client.PHTauntActs) do
    assert(act.name~="" and expected[act.verb] and act.activity==expected[act.verb])
    assert(server.PHTauntActs[i].verb==act.verb)
    expected[act.verb]=nil
    check(i,true)
end
assert(not next(expected))
assert(not server:PlayerShouldTaunt(nil,1642) and not server:PlayerShouldTaunt(hunter,999))
assert(not client:CanPerformTauntAct(hunter,0) and not client:CanPerformTauntAct(hunter,999))
now=129.999
check(1,false)
now=130
check(1,true)
for _,field in ipairs({"PHHunterHiding","frozen","other","dead","observer","removed","playing","empty"}) do
    hunter[field]=true
    check(1,false)
    hunter[field]=nil
end
for _,team in ipairs({2,1002}) do hunter.side=team check(1,false) end
hunter.side=1
hunter.missing=1642
check(1,false)
check(2,true)
hunter.missing=nil
hunter.fallback=true
check(1,false)
hunter.default=1642
check(1,true)
check(2,false)
hunter.fallback=nil
client.PHTauntActs[1].activity=nil
assert(not client:CanPerformTauntAct(hunter,1))
client.PHTauntActs[1].activity=1642
enabled=false
check(1,false)
enabled=true
flags.InRound=false
check(1,false)
flags.InRound,flags.IsEndOfGame=true,true
check(1,false)
assert(hunter.PHNextTaunt==999 and hunter.PHAutoTaunt.deadline==155)
print("PASS native act catalog, Hunter release, console enforcement, model support and independent audio")
