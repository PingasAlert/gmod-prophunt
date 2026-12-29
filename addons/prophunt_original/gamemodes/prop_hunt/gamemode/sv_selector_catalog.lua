-- Descriptions are shared by named, map and mounted versions of each model.
local descriptions = include("sv_selector_lore.lua")
local MAX_MAP_PROPS = 256
local MAX_DISCOVERED_PROPS = 160
local MAX_PER_FOLDER = 39

local discoveredPropSearchPaths = {
    "models/props_c17/*.mdl",
    "models/props_junk/*.mdl",
    "models/props_lab/*.mdl",
    "models/props_wasteland/*.mdl",
    "models/props_interiors/*.mdl",
    "models/props_vehicles/*.mdl",
    "models/props_trainstation/*.mdl",
    "models/props_combine/*.mdl",
    "models/props_docks/*.mdl",
    "models/props_canal/*.mdl",
    "models/props_rooftop/*.mdl",
    "models/props_unique/*.mdl",
    "models/props_urban/*.mdl"
}

local propModels = {
    { name = "Pop Can", model = "models/props_junk/popcan01a.mdl", weight = "0.2 lbs", material = "Aluminum" },
    { name = "Glass Bottle", model = "models/props_junk/garbage_glassbottle003a.mdl", weight = "1.1 lbs", material = "Glass" },
    { name = "Milk Carton", model = "models/props_junk/garbage_milkcarton002a.mdl", weight = "0.4 lbs", material = "Cardboard" },
    { name = "Cardboard Box 1", model = "models/props_junk/cardboard_box001a.mdl", weight = "2 lbs", material = "Cardboard" },
    { name = "Cardboard Box 2", model = "models/props_junk/cardboard_box002a.mdl", weight = "2.5 lbs", material = "Cardboard" },
    { name = "Cardboard Box 3", model = "models/props_junk/cardboard_box003a.mdl", weight = "3 lbs", material = "Cardboard" },
    { name = "Cardboard Box 4", model = "models/props_junk/cardboard_box004a.mdl", weight = "3.2 lbs", material = "Cardboard" },
    { name = "Wood Crate", model = "models/props_junk/wood_crate001a.mdl", weight = "18 lbs", material = "Wood" },
    { name = "Wood Crate Chunk", model = "models/props_junk/wood_crate002a.mdl", weight = "14 lbs", material = "Wood" },
    { name = "Plastic Crate", model = "models/props_junk/plasticcrate01a.mdl", weight = "6 lbs", material = "Plastic" },
    { name = "Metal Barrel", model = "models/props_c17/oildrum001.mdl", weight = "35 lbs", material = "Metal" },
    { name = "Explosive Barrel", model = "models/props_c17/oildrum001_explosive.mdl", weight = "42 lbs", material = "Metal" },
    { name = "Traffic Cone", model = "models/props_junk/trafficcone001a.mdl", weight = "7 lbs", material = "Plastic" },
    { name = "Sawblade", model = "models/props_junk/sawblade001a.mdl", weight = "4 lbs", material = "Metal" },

    { name = "Chair", model = "models/props_c17/furniturechair001a.mdl", weight = "12 lbs", material = "Wood" },
    { name = "Chair 2", model = "models/props_c17/chair02a.mdl", weight = "10 lbs", material = "Wood" },
    { name = "Office Chair", model = "models/props_combine/breenchair.mdl", weight = "28 lbs", material = "Metal/Fabric" },
    { name = "Table", model = "models/props_c17/furnituretable001a.mdl", weight = "25 lbs", material = "Wood" },
    { name = "Drawer", model = "models/props_c17/furnituredrawer001a.mdl", weight = "30 lbs", material = "Wood" },
    { name = "Shelf", model = "models/props_c17/shelfunit01a.mdl", weight = "38 lbs", material = "Metal" },
    { name = "Suitcase", model = "models/props_c17/suitcase_passenger_physics.mdl", weight = "9 lbs", material = "Leather" },
    { name = "Lamp", model = "models/props_interiors/furniture_lamp01a.mdl", weight = "8 lbs", material = "Metal/Fabric" },
    { name = "Couch", model = "models/props_c17/furniturecouch001a.mdl", weight = "90 lbs", material = "Fabric/Wood" },
    { name = "Bathtub", model = "models/props_c17/furniturebathtub001a.mdl", weight = "120 lbs", material = "Porcelain" },

    { name = "Monitor", model = "models/props_lab/monitor01a.mdl", weight = "14 lbs", material = "Plastic/Glass" },
    { name = "Keyboard", model = "models/props_c17/computer01_keyboard.mdl", weight = "2 lbs", material = "Plastic" },
    { name = "Computer Tower", model = "models/props_lab/harddrive01.mdl", weight = "18 lbs", material = "Metal/Plastic" },
    { name = "Hard Drive", model = "models/props_lab/harddrive02.mdl", weight = "3 lbs", material = "Metal" },
    { name = "Blue Binder", model = "models/props_lab/binderblue.mdl", weight = "1 lb", material = "Paper/Plastic" },
    { name = "Red Binder", model = "models/props_lab/binderredlabel.mdl", weight = "1 lb", material = "Paper/Plastic" },
    { name = "Clipboard", model = "models/props_lab/clipboard.mdl", weight = "0.6 lbs", material = "Wood/Paper" },
    { name = "Hula Doll", model = "models/props_lab/huladoll.mdl", weight = "0.5 lbs", material = "Plastic" },
    { name = "Battery", model = "models/items/car_battery01.mdl", weight = "22 lbs", material = "Lead/Plastic" },

    { name = "Paint Can", model = "models/props_junk/metal_paintcan001a.mdl", weight = "6 lbs", material = "Metal" },
    { name = "Bucket", model = "models/props_junk/metalbucket01a.mdl", weight = "4 lbs", material = "Metal" },
    { name = "Trash Bin", model = "models/props_junk/trashbin01a.mdl", weight = "10 lbs", material = "Plastic" },
    { name = "Watermelon", model = "models/props_junk/watermelon01.mdl", weight = "9 lbs", material = "Fruit" },
    { name = "Cinder Block", model = "models/props_junk/cinderblock01a.mdl", weight = "32 lbs", material = "Concrete" },
    { name = "Metal Can", model = "models/props_junk/garbage_metalcan001a.mdl", weight = "1 lb", material = "Metal" },
    { name = "Plastic Jug", model = "models/props_junk/garbage_plasticbottle003a.mdl", weight = "0.8 lbs", material = "Plastic" },
    { name = "Takeout Carton", model = "models/props_junk/garbage_takeoutcarton001a.mdl", weight = "0.3 lbs", material = "Cardboard" },
    { name = "Newspaper", model = "models/props_junk/garbage_newspaper001a.mdl", weight = "0.2 lbs", material = "Paper" },

    { name = "Kitchen Pot", model = "models/props_c17/metalpot001a.mdl", weight = "5 lbs", material = "Metal" },
    { name = "Frying Pan", model = "models/props_c17/metalpot002a.mdl", weight = "4 lbs", material = "Metal" },
    { name = "Wood Pallet", model = "models/props_junk/wood_pallet001a.mdl", weight = "22 lbs", material = "Wood" },
    { name = "Gas Can", model = "models/props_junk/gascan001a.mdl", weight = "8 lbs", material = "Plastic" },
    { name = "Tire", model = "models/props_vehicles/tire001c_car.mdl", weight = "24 lbs", material = "Rubber" },
    { name = "Wheel", model = "models/props_vehicles/carparts_wheel01a.mdl", weight = "20 lbs", material = "Rubber/Metal" },
    { name = "Car Door", model = "models/props_vehicles/carparts_door01a.mdl", weight = "45 lbs", material = "Metal" },
    { name = "Car Hood", model = "models/props_vehicles/carparts_hood01a.mdl", weight = "52 lbs", material = "Metal" },

    { name = "Wood Board", model = "models/props_debris/wood_board04a.mdl", weight = "7 lbs", material = "Wood" },
    { name = "Concrete Chunk", model = "models/props_debris/concrete_chunk05g.mdl", weight = "20 lbs", material = "Concrete" },
    { name = "Metal Panel", model = "models/props_debris/metal_panel01a.mdl", weight = "16 lbs", material = "Metal" },
    { name = "Wood Plank", model = "models/props_debris/wood_board06a.mdl", weight = "5 lbs", material = "Wood" },
    { name = "Rock", model = "models/props_wasteland/rockgranite03a.mdl", weight = "40 lbs", material = "Stone" },
    { name = "Small Rock", model = "models/props_wasteland/rockgranite02a.mdl", weight = "18 lbs", material = "Stone" },
    { name = "Barricade", model = "models/props_wasteland/barricade001a.mdl", weight = "55 lbs", material = "Wood/Metal" },
    { name = "Laundry Basket", model = "models/props_wasteland/laundry_basket001.mdl", weight = "3 lbs", material = "Plastic" },
    { name = "Kitchen Sink", model = "models/props_interiors/sinkkitchen01a.mdl", weight = "44 lbs", material = "Metal" },
    { name = "Toilet", model = "models/props_c17/furnituretoilet001a.mdl", weight = "70 lbs", material = "Porcelain" }
}

local function MakeModelName(model)
    local fileName = string.GetFileFromFilename(model or "") or model or "Map Prop"
    fileName = string.StripExtension(fileName)
    fileName = string.gsub(fileName, "_", " ")
    fileName = string.gsub(fileName, "%s+", " ")

    return string.Trim(fileName)
end

local function TitleCase(text)
    text = string.Trim(text or "")

    return string.gsub(text, "(%a)([%w_']*)", function(first, rest)
        return string.upper(first) .. string.lower(rest)
    end)
end

-- Rules match literal substrings of the normalized model path. Order matters
-- within each list. In generated entries, crate takes precedence over plastic.
local materialRules = {
    { { "wood", "crate", "pallet", "board" }, "Wood" },
    { { "metal", "barrel", "can", "pipe", "vent" }, "Metal" },
    { { "glass", "bottle", "window" }, "Glass" },
    { { "plastic", "cone", "jug" }, "Plastic" },
    { { "rock", "concrete", "brick", "stone" }, "Stone/Concrete" },
    { { "paper", "box" }, "Paper/Cardboard" },
    { { "rubber", "tire" }, "Rubber" },
    { { "snow", "ice" }, "Snow/Ice" },
    { { "plant", "tree" }, "Organic" }
}

-- Workshop maps can add their own models. Match whole filename words so
-- office isn't ice, garbage isn't a bag and props_canal isn't a can.
local customDetails = {
    bag = "The handles have one more trip in them. Make it count.",
    snow = "It's getting awfully warm by that radiator.",
    ice = "If they ask about the puddle, blame the plumbing.",
    eye = "We made eye contact. Neither of us is willing to admit it.",
    spooky = "The haunted house called. I'm late for my shift.",
    soda = "Quiet, please. I'm trying to keep the fizz in.",
    can = "Made it down two steps before the whole stairwell heard me.",
    drink = "Somebody took a sip and put me back in the wrong spot.",
    box = "FRAGILE on every side and they still kicked me down the stairs.",
    crate = "Some assembly required. The crowbar came free.",
    chair = "Pull me out a little. Nobody tucks a chair in that neatly.",
    table = "There's a whole second dinner happening under here.",
    desk = "All the pens rolled off at once. That was a close one.",
    barrel = "One little nudge and I'm halfway down the loading ramp.",
    drum = "Try the lid. It's got better acoustics.",
    bucket = "If you want to know where the leak is, look up.",
    bottle = "I'd have gotten away with it if I hadn't clinked.",
    glass = "The last thing I saw was a seagull coming in fast.",
    plant = "A little sun, a little water, and please stop checking the pot.",
    tree = "One more carving and I'm telling everybody who loves who.",
    rock = "The kids painted a face on me. Now I have to hold the expression.",
    paper = "Fold me twice and slide me under the door. I'll explain later.",
    lamp = "Pull the chain again. I like the little click.",
    clock = "Been stuck at five for years. The staff love me.",
    toilet = "You could at least knock.",
    fridge = "Go ahead, look again. You're the one who finished the leftovers.",
    vending = "Keep your dollar. I just want to hear you say please.",
}

local fallback = {
    "I was here when you checked this corner the first three times.",
    "Somebody just said 'clear' over voice chat. Lovely word.",
    "My old spot was perfect until the floor started going up.",
    "One of us has to move first. I've got all round.",
    "I heard a Hunter say my name wrong and nearly corrected him.",
    "The room was empty when I got here. Where did all of you come from?",
    "I moved two inches to the left and now they're arguing.",
    "He looked straight at me and apologized for bumping into me.",
    "The guy next to me started laughing. Please don't start a chain.",
    "You should've seen how fast I got here during the countdown.",
    "We agreed on a signal. I've forgotten the signal.",
    "I can see the whole hallway through a gap in the shelves.",
}

local function modelLore(model)
    local folder, stem = model:match("^(.*)/([^/]+)%.mdl$")
    local entries = descriptions[folder]
    if entries and entries[stem] then return entries[stem] end

    for word in (stem or ""):gmatch("%a+") do
        if customDetails[word] then return customDetails[word] end
    end

    -- Each unknown model keeps the same line on every menu open.
    local index = 0
    for i = 1, #model do
        index = (index * 31 + model:byte(i)) % #fallback
    end
    return fallback[index + 1]
end

local function firstMatch(model, rules)
    for i = 1, #rules do
        local terms = rules[i][1]
        for j = 1, #terms do
            if model:find(terms[j], 1, true) then return rules[i][2] end
        end
    end
end

local function FormatEntityWeight(ent)
    if not IsValid(ent) then return "Map detected" end

    local phys = ent:GetPhysicsObject()
    if not IsValid(phys) then return "Static map prop" end

    local mass = phys:GetMass()
    if not mass or mass <= 0 then return "Map detected" end

    return math.Round(mass, 1) .. " kg"
end

local blockedTerms = {
    "fragment", "frag", "chunk", "shard", "gib", "debris", "splinter", "board",
    "plank", "panel", "beam", "pipe", "railing", "fence", "pole", "rod",
    "wire", "cable", "strut", "support"
}

local function permittedName(model)
    for _, term in ipairs(blockedTerms) do
        if model:find(term, 1, true) then return false end
    end
    return true
end

-- These are the custom menu's limits only. The regular E interaction has
-- its own eligibility rules and still accepts smaller props.
local function fitsSelector(size)
    local shortest = math.min(size.x, size.y, size.z)
    local longest = math.max(size.x, size.y, size.z)
    return shortest >= 3 and longest <= 160 and longest <= shortest * 4.5
        and size.x * size.y * size.z >= 350
end

-- The replacement shortcut is another selector action. Apply the same
-- name and size limits even when the target isn't in the displayed list.
function GM:SelectedObjectFits(ent)
    return permittedName(ent:GetModel():lower()) and fitsSelector(ent:OBBMaxs() - ent:OBBMins())
end

local function health(volume)
    return math.ceil(math.Clamp(volume / 250, 1, 200))
end

local function generatedEntry(model, ent, volume)
    local name = TitleCase(MakeModelName(model))
    local material = firstMatch(model, materialRules) or "Map prop material"
    return {
        model = model, source = ent, name = (ent and "Map Prop: " or "Prop: ") .. name,
        weight = ent and FormatEntityWeight(ent) or "Auto detected",
        lore = modelLore(model), material = material, health = health(volume)
    }
end

local function byName(a, b)
    if a.name == b.name then return a.model < b.model end
    return a.name < b.name
end

-- Run model probes only once per map, outside menu requests. Read one
-- directory per tick, then visit directories in rotation so the first
-- large folder can't crowd out the others.
local curated, discovered = {}, {}
local started = false
local timerName = "PH_SelectorCatalog"
local function startCatalog()
    if started or not GAMEMODE:FeatureEnabled("selector") then return end
    started = true
    local seen, folders = {}, {}
    local index, folder, row = 1, 1, 1
    timer.Create(timerName, 0.03, 0, function()
        if index > #propModels and #folders < #discoveredPropSearchPaths then
            local pattern = discoveredPropSearchPaths[#folders + 1]
            local files = file.Find(pattern, "GAME") or {}
            local candidates = {}
            local prefix = string.GetPathFromFilename(pattern)
            for _, fileName in ipairs(files) do
                local model = (prefix .. fileName):lower()
                if not seen[model] and permittedName(model) then
                    candidates[#candidates + 1] = model
                    if #candidates >= MAX_PER_FOLDER then break end
                end
            end
            folders[#folders + 1] = candidates
            return
        end

        local deadline = SysTime() + 0.001
        for _ = 1, 3 do
            local data, model
            if index <= #propModels then
                data = propModels[index]
                index = index + 1
                model = data.model
            elseif #folders < #discoveredPropSearchPaths then
                return
            elseif row > MAX_PER_FOLDER or #discovered >= MAX_DISCOVERED_PROPS then
                timer.Remove(timerName)
                return
            else
                model = folders[folder][row]
                folder = folder + 1
                if folder > #folders then folder, row = 1, row + 1 end
            end
            if model and not seen[model] and permittedName(model) then
                seen[model] = true
                local info = GAMEMODE:SelectorModelInfo(model)
                if info and fitsSelector(info.size) then
                    if data then
                        data.health = health(info.volume)
                        data.lore = modelLore(model)
                        curated[#curated + 1] = data
                    else
                        discovered[#discovered + 1] = generatedEntry(model, nil, info.volume)
                    end
                end
            end
            if SysTime() >= deadline then return end
        end
    end)
end
hook.Add("InitPostEntity", "PH_SelectorCatalog", startCatalog)
hook.Add("PHFeatureChanged", "PH_SelectorCatalog", function(key, enabled)
    if key ~= "selector" then return end
    if timer.Exists(timerName) then
        if enabled then timer.UnPause(timerName) else timer.Pause(timerName) end
    elseif enabled then
        startCatalog()
    end
end)

function GM:BuildSelectorCatalog()
    startCatalog() -- Also start after a Lua refresh.
    local result, seen, mapProps, extras = {}, {}, {}, {}
    local function include(data, list)
        if seen[data.model] or not self:IsDisguiseModelAllowed(data.model) then return end
        seen[data.model] = true
        -- The sender assigns IDs for this particular view. Never modify
        -- an earlier player's catalog when entries appear or disappear.
        list[#list + 1] = {
            name = data.name, model = data.model, weight = data.weight,
            material = data.material, lore = data.lore, health = data.health
        }
    end
    for _, data in ipairs(curated) do include(data, result) end

    -- Check map entities at request time so replacements and cleanup are
    -- reflected in the list. No temporary reference prop is needed here.
    for _, ent in ipairs(ents.FindByClass("prop_physics*")) do
        if #mapProps >= MAX_MAP_PROPS then break end
        if ent:CreatedByMap() then
            local model = (ent:GetModel() or ""):lower():gsub("\\", "/"):gsub("/+", "/")
            if not seen[model] and permittedName(model) then
                local volume = self:DisguiseSourceVolume(ent)
                if volume and fitsSelector(ent:OBBMaxs() - ent:OBBMins()) then
                    mapProps[#mapProps + 1] = generatedEntry(model, ent, volume)
                    seen[model] = true
                end
            end
        end
    end
    for _, data in ipairs(discovered) do include(data, extras) end
    for _, list in ipairs({mapProps, extras}) do
        table.sort(list, byName)
        for _, data in ipairs(list) do result[#result + 1] = data end
    end
    return result
end
