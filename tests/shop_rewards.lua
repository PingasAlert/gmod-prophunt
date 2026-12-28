-- Use the actual starting roster, including players who die during the round.
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local H, P, S = 1, 2, 1002
local gm = {PHRoundGeneration=0}
function gm:FeatureEnabled(name) assert(name=="shop") return not self.disabled end
local hooks, players, result = {}, {}, 0
local env = setmetatable({
    GM=gm, GAMEMODE=gm, TEAM_HUNTERS=H, TEAM_PROPS=P, TEAM_SPECTATOR=S,
    hook={Add=function(event, _, fn) hooks[event]=fn end},
    player={GetAll=function() return players end},
    IsValid=function(pl) return not pl.removed end,
    GetGlobalInt=function(name) assert(name=="RoundResult") return result end
}, {__index=_G})
assert(loadfile(path.."sh_teams.lua", "t", env))()
assert(loadfile(path.."sh_shop.lua", "t", env))()
assert(loadfile(path.."sv_shop_rewards.lua", "t", env))()

function gm:InRound() return self.running end
function gm:CreditGPoints(pl, amount)
    assert(not self.running and not pl:IsBot() and not pl.removed)
    pl.points = pl.points + amount
end
local function actor(side, bot)
    local pl = {side=side, points=0, ph_prop={}}
    function pl:Team() return self.side end
    function pl:IsBot() return bot end
    function pl:Alive() return not self.dead end
    function pl:IsObserver() return false end
    return pl
end
local function start(...)
    players = {...}
    gm.PHRoundGeneration = gm.PHRoundGeneration + 1
    gm.running, result = true, 0
    gm:RecordPropHuntRoster()
end
local function finish(winner)
    gm.running, result = false, winner
    gm:AwardShopRound()
    gm:AwardShopRound() -- no duplicate credits
end

local h, p, bot = actor(H), actor(P), actor(P,true)
local spectator, late, waiting = actor(S), actor(H), actor(P)
local changed, returned, dropped, gone = actor(H), actor(P), actor(H), actor(P)
waiting.dead = true
start(h,p,bot,spectator,waiting,changed,returned,dropped,gone)
players[#players+1] = late
waiting.dead, changed.side, gone.removed = false, P, true
hooks.OnPlayerChangedTeam(returned,P,S)
hooks.OnPlayerChangedTeam(returned,S,P)
hooks.PlayerDisconnected(dropped)
h.dead, p.dead = true, true
result = H
gm:AwardShopRound()
assert(h.points==0 and p.points==0, "no payment during play")
finish(H)
assert(h.points==15 and p.points==10, "eliminated teammates earn full credit")
for _, pl in ipairs({bot,spectator,late,waiting,changed,returned,dropped,gone}) do
    assert(pl.points==0, "ineligible player credited")
end

h.dead, p.dead = false, false
start(h,p,returned)
finish(P)
assert(h.points==25 and p.points==25 and returned.points==15, "new round restores eligibility")
start(h,p)
finish(1001)
assert(h.points==35 and p.points==35, "draw only pays completion")
start(h,bot)
finish(H)
assert(h.points==50 and bot.points==0, "scored human vs bot round")
start(h)
finish(H)
start(h,p)
finish(0)
start(h,p)
finish(-1)
start(h,p)
gm.PHRoundRoster = nil
finish(P)
assert(h.points==50 and p.points==35, "unscored rounds and missing roster")
gm.disabled=true
start(h,p)
finish(P)
gm.disabled=false
gm:AwardShopRound()
assert(h.points==50 and p.points==35, "no retroactive credits after re-enabling the shop")
start(h,p)
finish(P)
assert(h.points==60 and p.points==50)
print("PASS shop rewards, team wins, draws, bots, eligibility and duplicate round results")
