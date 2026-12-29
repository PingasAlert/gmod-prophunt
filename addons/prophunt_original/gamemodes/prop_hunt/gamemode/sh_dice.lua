-- Both the F1 preview and the server draw from this list. Indices are sent
-- to the owner only. Each pair contains one upside and one downside.
local dice = {cooldown = 60, duration = 12, Disabled = {}, customRaw = "[]"}
GM.PHDice = dice

dice.effects = {
    {name = "Quick Feet",    good = true,  speed = 1.2, description = "Walk and run 20% faster."},
    {name = "Heavy Boots",   good = false, speed = 0.8, description = "Walk and run 20% slower."},
    {name = "Spring Step",   good = true,  jump = 1.2,  description = "Gain 20% jump power."},
    {name = "Short Hop",     good = false, jump = 0.8,  description = "Lose 20% jump power."},
    {name = "Padded Shell",  role = "props", good = true,  incoming = 0.75, description = "Take 25% less damage from Hunters."},
    {name = "Fragile",       role = "props", good = false, incoming = 1.25, description = "Take 25% more damage from Hunters."},
    {name = "Free Pass",     role = "hunters", good = true,  penalty = 0, description = "Skip your next wrong-prop penalty."},
    {name = "Double Trouble", role = "hunters", good = false, penalty = 2, description = "Pay twice the next wrong-prop penalty."}
}

local descriptions = {
    speed = {"Walk and run %d%% faster.", "Walk and run %d%% slower."},
    jump = {"Gain %d%% jump power.", "Lose %d%% jump power."},
    health = {"Heal %d%% HP or move faster at full HP.", "Lose %d%% HP or move slower at 1 HP."},
    incoming = {"Take %d%% less damage from Hunters.", "Take %d%% more damage from Hunters."},
    outgoing = {"Deal %d%% more damage to Props.", "Deal %d%% less damage to Props."},
    gravity = {"Float with %d%% less gravity.", "Fall with %d%% more gravity."}
}

local function addPair(effects, pair)
    local kind = pair.effect
    local positive = kind ~= "gravity" and kind ~= "incoming"
    for i, name in ipairs({pair.benefit, pair.drawback}) do
        local good = i == 1
        local delta = good == positive and pair.percent or -pair.percent
        local effect = {name=name, role=pair.role, good=good, description=descriptions[kind][i]:format(pair.percent)}
        if kind == "health" then
            -- When HP cannot change, apply an equally signed movement roll.
            effect.health, effect.speed = delta, 1 + delta/100
        else
            effect[kind] = 1 + delta/100
        end
        effects[#effects+1] = effect
    end
end

addPair(dice.effects, {role="both", effect="health", percent=15, benefit="Second Wind", drawback="Winded"})
addPair(dice.effects, {role="hunters", effect="outgoing", percent=20, benefit="Hot Shot", drawback="Dud Rounds"})
addPair(dice.effects, {role="props", effect="gravity", percent=15, benefit="Featherweight", drawback="Ballast"})

-- Keep the original 14 IDs in place. Pairs share eligibility, but hosts
-- may switch individual outcomes off by name without renumbering the rest.
local function outcome(role, name, good, description, fields)
    fields.role, fields.name, fields.good, fields.description = role, name, good, description
    dice.effects[#dice.effects + 1] = fields
end
outcome("both", "Low Profile", true, "Move 50% faster while crouching.", {crouch=1.5})
outcome("both", "Stiff Knees", false, "Move 50% slower while crouching.", {crouch=0.5})
outcome("both", "Silent Steps", true, "Your footsteps are silent.", {steps="silent"})
outcome("both", "Tin Soles", false, "Your footsteps clank on every surface.", {steps="metal"})
outcome("both", "Mending", true, "Heal 3% HP every 2s, up to five times.", {pulse=2, heal=3})
outcome("both", "Slow Leak", false, "Lose 3% HP every 2s. Stops at 1 HP.", {pulse=2, heal=-3})
outcome("both", "Night Sight", true, "See more detail in dark corners.", {vision="bright"})
outcome("both", "Gray Haze", false, "Colors fade and contrast drops.", {vision="haze"})
outcome("both", "Sonar", true, "Count enemies within 600 units three times.", {pulse=4, sonar=600})
outcome("both", "Beacon", false, "Emit three beeps that give you away.", {pulse=4, beacon=true})

outcome("hunters", "Ammo Cache", true, "Gain ammo in your held gun every 3s.", {pulse=3, clip=1})
outcome("hunters", "Leaky Mag", false, "Held gun loses ammo every 3s, down to 1.", {pulse=3, clip=-1})
outcome("hunters", "Tight Group", true, "Reduce bullet spread by 35%.", {spread=0.65})
outcome("hunters", "Wild Aim", false, "Increase bullet spread by 35%.", {spread=1.35})
outcome("hunters", "Point Blank", true, "Deal 35% more damage within 256 units.", {range=256, outgoing=1.35})
outcome("hunters", "Cold Feet", false, "Deal 35% less damage within 256 units.", {range=256, outgoing=0.65})

outcome("props", "Bubble Wrap", true, "Halve the next hit from a Hunter.", {once=true, incoming=0.5})
outcome("props", "Hairline Crack", false, "Take 50% more on the next Hunter hit.", {once=true, incoming=1.5})
outcome("props", "Statue", true, "Take 35% less Hunter damage while still.", {still=true, incoming=0.65})
outcome("props", "Sitting Duck", false, "Take 35% more Hunter damage while still.", {still=true, incoming=1.35})
outcome("props", "Quick Change", true, "Change disguise to move 30% faster.", {pulse=0.2, changeSpeed=1.3})
outcome("props", "Bad Fit", false, "Change disguise and move 30% slower.", {pulse=0.2, changeSpeed=0.7})

-- Only accept bounded data, never Lua callbacks, from a server profile.
-- Build a fresh catalog atomically so both realms assign identical IDs.
local defaults = dice.effects
dice.defaultCount = #defaults
local keys = {role=true, effect=true, percent=true, benefit=true, drawback=true}
local exclusive = {incoming="props", outgoing="hunters", gravity="props"}
function dice.ValidatePairs(raw)
    if type(raw) ~= "string" or #raw > 4096 or not raw:find("^%s*%[") then return nil end
    local pairsList = util.JSONToTable(raw)
    if type(pairsList) ~= "table" or #pairsList > 16 then return nil end
    -- A decoded array with a hole may also contain rows beyond #pairsList.
    for i in pairs(pairsList) do
        if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > #pairsList then return nil end
    end
    local effects, used = {}, {}
    local function reserve(name)
        if type(name) ~= "string" or #name > 16 or not name:match("^[%w][%w _%-]*$")
            or name:sub(-1) == " " or used[name:lower()] then return false end
        used[name:lower()] = true
        return true
    end
    for i, entry in ipairs(defaults) do
        effects[i] = entry
        reserve(entry.name)
    end
    for i = 1, #pairsList do
        local pair = pairsList[i]
        if type(pair) ~= "table" then return nil end
        for key in pairs(pair) do if not keys[key] then return nil end end
        local role, kind, percent = pair.role, pair.effect, pair.percent
        if role ~= "both" and role ~= "props" and role ~= "hunters" then return nil end
        if not descriptions[kind] or (exclusive[kind] and exclusive[kind] ~= role)
            or type(percent) ~= "number" or percent % 1 ~= 0 or percent < 5 or percent > 30
            or not reserve(pair.benefit) or not reserve(pair.drawback) then return nil end
        addPair(effects, pair)
    end
    return effects
end

function dice.loadPairs(raw)
    local effects = dice.ValidatePairs(raw)
    if not effects then return false end
    dice.effects, dice.customRaw = effects, raw
    return true
end

-- Fretta assigns the team IDs after loading the shared files.
function dice.choices(teamID, penalty)
    local role = teamID == TEAM_PROPS and "props" or teamID == TEAM_HUNTERS and "hunters"
    local choices = {}
    if not role then return choices end
    for i, effect in ipairs(dice.effects) do
        if not dice.Disabled[effect.name] and (not effect.role or effect.role == "both" or effect.role == role)
            and (effect.penalty == nil or penalty > 0) then choices[#choices+1] = i end
    end
    return choices
end

-- Predict the same cone locally. Leave perfect accuracy and precomputed
-- spread alone, and never short-circuit the Hunter's penalty bookkeeping.
function dice.adjustSpread(effect, bullet)
    if not effect or not effect.spread or not bullet.Spread then return end
    if bullet.Spread.x > 0 or bullet.Spread.y > 0 then bullet.Spread = bullet.Spread * effect.spread end
end
