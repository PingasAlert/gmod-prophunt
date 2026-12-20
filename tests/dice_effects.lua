-- Lua 5.4. Exercise movement cleanup without requiring the game engine.
local gm = {}
local env = {GM=gm, IsValid=function(pl) return pl and not pl.removed end}
local path = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/sv_dice_effects.lua"
assert(loadfile(path, "t", env))()

local pl = {walk=230, run=250, jump=201}
function pl:GetWalkSpeed() return self.walk end
function pl:GetRunSpeed() return self.run end
function pl:GetJumpPower() return self.jump end
function pl:SetWalkSpeed(n) self.walk=n end
function pl:SetRunSpeed(n) self.run=n end
-- Simulate an engine that rounds writes.
function pl:SetJumpPower(n) self.jump=math.floor(n) end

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
print("PASS dice movement, non-stacking, precise cleanup and invalid players")
