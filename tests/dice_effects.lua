-- Lua 5.4. Exercise movement cleanup without requiring the game engine.
local gm = {}
local env = {GM=gm, IsValid=function(pl) return pl and not pl.removed end,
    TEAM_PROPS=2,HUNTER_START_HEALTH=80,math=math}
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_dice_effects.lua"
assert(loadfile(path, "t", env))()

local pl = {walk=230, run=250, jump=201, crouch=0.2}
function pl:GetWalkSpeed() return self.walk end
function pl:GetRunSpeed() return self.run end
function pl:GetJumpPower() return self.jump end
function pl:GetCrouchedWalkSpeed() return self.crouch end
function pl:SetCrouchedWalkSpeed(value) self.crouch=value end
function pl:SetWalkSpeed(n) self.walk=n end
function pl:SetRunSpeed(n) self.run=n end
-- Simulate an engine that rounds writes.
function pl:SetJumpPower(n) self.jump=math.floor(n) end
function pl:GetGravity() return self.gravity end
function pl:SetGravity(value) self.gravity=value end
function pl:Team() return self.team end
function pl:Health() return self.hp end
function pl:SetHealth(n) self.hp=n end
function gm:HasLiveDisguise(p) return p==pl and p.ph_prop~=nil end

for _,base in ipairs({0,0.75,1}) do
    pl.gravity=base
    local restore=gm:ApplyDiceMovement(pl,{gravity=0.85})
    assert(pl.gravity==(base==0 and 1 or base)*0.85)
    restore()
    assert(pl.gravity==base,"must preserve zero/default and map-specific gravity")
end
local restore=gm:ApplyDiceMovement(pl,{gravity=1.15})
pl.gravity=0.2
restore()
assert(pl.gravity==0.2,"an add-on's gravity change was lost")
restore=gm:ApplyDiceMovement(pl,{crouch=1.5})
assert(math.abs(pl.crouch-0.3)<1e-6 and pl.walk==230 and pl.run==250)
restore()
assert(pl.crouch==0.2)
restore=gm:ApplyDiceMovement(pl,{crouch=0.5})
assert(pl.crouch==0.1)
pl.crouch=0.25
restore()
assert(pl.crouch==0.25,"an add-on's crouch speed was lost")

pl.team,pl.hp=1,70
assert(gm:ApplyDiceHealth(pl,15) and pl.hp==80)
assert(not gm:ApplyDiceHealth(pl,15) and pl.hp==80)
pl.hp=90
assert(not gm:ApplyDiceHealth(pl,15) and pl.hp==90)
assert(gm:ApplyDiceHealth(pl,-15) and pl.hp==78)
pl.hp=3
assert(gm:ApplyDiceHealth(pl,-15) and pl.hp==1)
assert(not gm:ApplyDiceHealth(pl,-15) and pl.hp==1)
pl.team=2
assert(not gm:ApplyDiceHealth(pl,15))
local prop={health=2.25,max_health=5,healthFraction=0.45}
pl.ph_prop=prop
assert(gm:ApplyDiceHealth(pl,15) and prop.health==3 and prop.healthFraction==nil and pl.hp==3)
assert(gm:ApplyDiceHealth(pl,-15) and prop.health==2.25 and pl.hp==3)
prop.health=0.25
assert(not gm:ApplyDiceHealth(pl,-15) and prop.health==0.25)

assert(gm:ApplyDiceMovement(pl,{penalty=0})==nil)
local fast=gm:ApplyDiceMovement(pl,{speed=1.2})
assert(pl.walk==276 and pl.run==300 and pl.jump==201)
local slow=gm:ApplyDiceMovement(pl,{speed=0.8})
assert(pl.walk==184 and pl.run==200,"speed multipliers stacked")
fast()
assert(pl.walk==184 and pl.run==200,"stale cleanup changed a newer roll")
pl.run=321
slow()
assert(pl.walk==230 and pl.run==321,"another add-on's speed was overwritten")
local high=gm:ApplyDiceMovement(pl,{jump=1.2})
assert(pl.jump==241 and pl.walk==230 and pl.run==321)
high()
assert(pl.jump==201,"cleanup did not handle rounded jump power")
pl.jump=241
high()
assert(pl.jump==241,"repeated cleanup changed a later value")
local low=gm:ApplyDiceMovement(pl,{jump=0.8})
assert(pl.jump==192)
pl.jump=200
low()
assert(pl.jump==200,"another add-on's jump was overwritten")
local pending=gm:ApplyDiceMovement(pl,{speed=1.2})
pl.removed=true
pending()
assert(pl.walk==276 and not gm:ApplyDiceMovement(pl,{speed=1.2}))
print("PASS dice movement, gravity, instant health, non-stacking, precise cleanup and invalid players")
