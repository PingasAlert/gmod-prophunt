-- Use the actual starting roster, including players who die during the round.
local path = "addons/prophunt_original/gamemodes/prop_hunt/"
local H, P, S = 1, 2, 1002
local gm = {PHRoundGeneration=0}
function gm:FeatureEnabled(name) assert(name=="shop") return not self.disabled end
local hooks, players, result, adjustments = {}, {}, 0, {}
local function noop() end
local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S,
    ENT={}, AddCSLuaFile=noop, include=noop, MsgAll=noop, HUNTER_KILL_BONUS=0,
    net={Start=noop, WriteEntity=noop, WriteString=noop, Broadcast=noop},
    hook={Add=function(event, _, fn) hooks[event]=fn end},
    player={GetAll=function() return players end},
    game={SinglePlayer=function() return #players == 1 end},
    IsValid=function(pl) return pl and not pl.removed end,
    GetGlobalInt=function(name) assert(name=="RoundResult") return result end
}, {__index=_G})
for _, name in ipairs({"gamemode/sh_teams.lua", "gamemode/sh_shop.lua", "gamemode/sv_shop_rewards.lua",
    "entities/entities/ph_prop/init.lua"}) do
    assert(loadfile(path..name, "t", env))()
end

function gm:InRound() return self.running end
function gm:AdjustGPoints(pl, amount, reason)
    assert(not self.running and not pl:IsBot() and not pl.removed)
    assert(not adjustments[pl] and amount ~= 0 and #reason > 0, "one nonzero adjustment per starter")
    adjustments[pl] = amount
    pl.points = math.max(0, pl.points + amount)
end
gm.AnnounceHazardDeath = noop
local function actor(side, bot)
    local pl = {side=side, points=0, HasGodMode=noop, GetActiveWeapon=noop, AddDeaths=noop, AddFrags=noop}
    function pl:IsPlayer() return true end
    function pl:GetClass() return "player" end
    function pl:Name() return "Test" end
    function pl:Health() return 100 end
    function pl:KillSilent() self.dead, self.ph_prop = true, nil end
    function pl:Team() return self.side end
    function pl:IsBot() return bot end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return self.observer end
    return pl
end
local function start(...)
    players, adjustments = {...}, {}
    for _, pl in ipairs(players) do
        pl.dead = false
        pl.ph_prop = setmetatable({health=1, GetOwner=function() return pl end}, {__index=env.ENT})
    end
    gm.PHRoundGeneration = gm.PHRoundGeneration + 1
    gm.running, result = true, 0
    assert(gm:RecordPropHuntRoster())
end
local function die(pl, attacker)
    pl.dead = true
    hooks.PlayerDeath(pl, attacker, attacker)
end
local function hit(pl, attacker)
    local source = attacker or {GetClass=function() return "trigger_hurt" end}
    local dmg = {GetDamage=function() return 1 end, GetAttacker=function() return source end,
        GetInflictor=function() return source end}
    if attacker then pl.ph_prop:OnTakeDamage(dmg) else pl.ph_prop:ApplyPropDamage(dmg) end
end
local function finish(winner)
    gm.running, result = false, winner
    gm:AwardShopRound()
    gm:AwardShopRound() -- no duplicate credits
end

local h, p, bot = actor(H), actor(P), actor(P,true)
local spectator, late, waiting = actor(S), actor(H), actor(P)
local changed, returned, dropped, gone = actor(H), actor(P), actor(H), actor(P)
waiting.observer = true
start(h,p,bot,spectator,waiting,changed,returned,dropped,gone)
players[#players+1] = late
waiting.observer, changed.side, gone.removed = false, P, true
hooks.OnPlayerChangedTeam(returned,P,S)
hooks.OnPlayerChangedTeam(returned,S,P)
hooks.PlayerDisconnected(dropped)
die(waiting,h)
die(changed,h)
die(returned,h)
die(spectator,h)
die(bot,late)
hit(p,h)
die(p,h) -- A second report of the same elimination must not pay twice.
die(h,h) -- Hunter suicide, including running out of health on a decoy.
result = H
gm:AwardShopRound()
assert(not next(adjustments), "no payment during play")
finish(H)
assert(adjustments[h]==5 and adjustments[p]==-6, "one valid Hunter kill and both deaths")
for _, pl in ipairs({bot,spectator,late,waiting,changed,returned,dropped,gone}) do
    assert(not adjustments[pl], "ineligible player balance changed")
end

start(h,p,returned)
hit(p)
finish(P)
assert(adjustments[h]==-5 and p.points==4 and adjustments[returned]==5, "hazard and win at zero, eligibility restored")
start(h,p)
finish(1001)
assert(not next(adjustments), "draw has no team reward")
start(h,p,bot)
hit(p,h)
hit(bot,h)
die(h,h)
finish(1001)
assert(adjustments[h]==1 and adjustments[p]==-1 and not adjustments[bot], "draw settles two kills and both deaths")
start(h,bot)
hit(bot,h)
finish(H)
assert(adjustments[h]==6 and not adjustments[bot], "scored human vs bot round")
start(h,p)
die(h,p)
die(p,p)
finish(1001)
assert(adjustments[h]==-1 and adjustments[p]==-1, "no Prop or suicide kill bonus")
start(h,p,returned)
h.observer = true
die(p,h)
h.observer, h.PHHunterHiding = false, true
die(returned,h)
h.PHHunterHiding = false
finish(1001)
assert(not adjustments[h], "no kill credit for observing or blinded Hunters")
start(h,p,returned)
die(p,h)
die(h,h)
finish(1001)
assert(not adjustments[h] and adjustments[p]==-1 and not adjustments[returned], "zero net needs no write")

gm.PHConfig = {active={pointsKill=7, pointsDeath=2, pointsLoss=3, pointsWin=9}, values={pointsKill=8}}
start(h,p)
hit(p,h)
finish(H)
assert(adjustments[h]==16 and adjustments[p]==-5, "use active rates, not pending ones")
gm.PHConfig.active = {pointsKill=0, pointsDeath=0}
start(h,p)
hit(p,h)
finish(H)
assert(adjustments[h]==5 and adjustments[p]==-5, "zero event rates, missing outcome rates")
gm.PHConfig.active = {pointsWin=0, pointsLoss=0}
start(h,p)
hit(p,h)
finish(H)
assert(adjustments[h]==1 and adjustments[p]==-1, "zero outcome rates, missing event rates")
gm.PHConfig = nil

start(h)
die(h,h)
finish(H)
assert(not next(adjustments), "solo practice")
start(h,p)
hit(p,h)
finish(0)
assert(not next(adjustments), "cancelled round")
start(h,p)
finish(-1)
assert(not next(adjustments), "invalid result")
start(h,p)
gm.PHRoundRoster = nil
finish(P)
assert(not next(adjustments), "missing roster")
gm.disabled=true
start(h,p)
hit(p,h)
finish(P)
gm.disabled=false
gm:AwardShopRound()
assert(not next(adjustments), "no retroactive settlement after re-enabling the shop")
start(h,p)
finish(P)
assert(adjustments[h]==-5 and adjustments[p]==5, "events never carry into the next round")
print("PASS net GPoints, disguise kills, deaths, draws, active rates, eligibility and single settlement")
