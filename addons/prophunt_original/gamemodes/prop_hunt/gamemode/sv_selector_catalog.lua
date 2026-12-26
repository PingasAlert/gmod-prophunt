-- Curated descriptions, material hints and lore come from the project's
-- custom Prop Selector. The original gamemode supplies eligibility and HP.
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
    { name = "Pop Can", model = "models/props_junk/popcan01a.mdl", weight = "0.2 lbs", material = "Aluminum", lore = "Found crushed behind a vending machine." },
    { name = "Glass Bottle", model = "models/props_junk/garbage_glassbottle003a.mdl", weight = "1.1 lbs", material = "Glass", lore = "Used for anomalous laboratory research." },
    { name = "Milk Carton", model = "models/props_junk/garbage_milkcarton002a.mdl", weight = "0.4 lbs", material = "Cardboard", lore = "Expired before the round started." },
    { name = "Cardboard Box 1", model = "models/props_junk/cardboard_box001a.mdl", weight = "2 lbs", material = "Cardboard", lore = "A classic hiding vessel." },
    { name = "Cardboard Box 2", model = "models/props_junk/cardboard_box002a.mdl", weight = "2.5 lbs", material = "Cardboard", lore = "Suspiciously box-shaped." },
    { name = "Cardboard Box 3", model = "models/props_junk/cardboard_box003a.mdl", weight = "3 lbs", material = "Cardboard", lore = "The box nobody remembers ordering." },
    { name = "Cardboard Box 4", model = "models/props_junk/cardboard_box004a.mdl", weight = "3.2 lbs", material = "Cardboard", lore = "A premium rectangle experience." },
    { name = "Wood Crate", model = "models/props_junk/wood_crate001a.mdl", weight = "18 lbs", material = "Wood", lore = "Definitely contained something illegal once." },
    { name = "Wood Crate Chunk", model = "models/props_junk/wood_crate002a.mdl", weight = "14 lbs", material = "Wood", lore = "Still trying to be a full crate." },
    { name = "Plastic Crate", model = "models/props_junk/plasticcrate01a.mdl", weight = "6 lbs", material = "Plastic", lore = "Has witnessed too many hunters walk past it." },
    { name = "Metal Barrel", model = "models/props_c17/oildrum001.mdl", weight = "35 lbs", material = "Metal", lore = "Still smells like industrial regret." },
    { name = "Explosive Barrel", model = "models/props_c17/oildrum001_explosive.mdl", weight = "42 lbs", material = "Metal", lore = "Emotionally unstable storage." },
    { name = "Traffic Cone", model = "models/props_junk/trafficcone001a.mdl", weight = "7 lbs", material = "Plastic", lore = "Stolen by unknown forces." },
    { name = "Sawblade", model = "models/props_junk/sawblade001a.mdl", weight = "4 lbs", material = "Metal", lore = "Not recommended as a pillow." },

    { name = "Chair", model = "models/props_c17/furniturechair001a.mdl", weight = "12 lbs", material = "Wood", lore = "A tired scientist sat here once." },
    { name = "Chair 2", model = "models/props_c17/chair02a.mdl", weight = "10 lbs", material = "Wood", lore = "Slightly more chair than expected." },
    { name = "Office Chair", model = "models/props_combine/breenchair.mdl", weight = "28 lbs", material = "Metal/Fabric", lore = "Authority in chair form." },
    { name = "Table", model = "models/props_c17/furnituretable001a.mdl", weight = "25 lbs", material = "Wood", lore = "A respectable table with no criminal record." },
    { name = "Drawer", model = "models/props_c17/furnituredrawer001a.mdl", weight = "30 lbs", material = "Wood", lore = "Contains exactly zero useful documents." },
    { name = "Shelf", model = "models/props_c17/shelfunit01a.mdl", weight = "38 lbs", material = "Metal", lore = "Organized on the outside only." },
    { name = "Suitcase", model = "models/props_c17/suitcase_passenger_physics.mdl", weight = "9 lbs", material = "Leather", lore = "Nobody knows where it was traveling." },
    { name = "Lamp", model = "models/props_interiors/furniture_lamp01a.mdl", weight = "8 lbs", material = "Metal/Fabric", lore = "Illuminated absolutely nothing useful." },
    { name = "Couch", model = "models/props_c17/furniturecouch001a.mdl", weight = "90 lbs", material = "Fabric/Wood", lore = "Too large to be innocent." },
    { name = "Bathtub", model = "models/props_c17/furniturebathtub001a.mdl", weight = "120 lbs", material = "Porcelain", lore = "The stealthiest bathroom fixture." },

    { name = "Monitor", model = "models/props_lab/monitor01a.mdl", weight = "14 lbs", material = "Plastic/Glass", lore = "Once displayed forbidden Windows XP errors." },
    { name = "Keyboard", model = "models/props_c17/computer01_keyboard.mdl", weight = "2 lbs", material = "Plastic", lore = "The W key has seen abuse." },
    { name = "Computer Tower", model = "models/props_lab/harddrive01.mdl", weight = "18 lbs", material = "Metal/Plastic", lore = "Runs de_dust2 at nine frames." },
    { name = "Hard Drive", model = "models/props_lab/harddrive02.mdl", weight = "3 lbs", material = "Metal", lore = "Contains 400 GB of screams." },
    { name = "Blue Binder", model = "models/props_lab/binderblue.mdl", weight = "1 lb", material = "Paper/Plastic", lore = "Tax documents nobody wants." },
    { name = "Red Binder", model = "models/props_lab/binderredlabel.mdl", weight = "1 lb", material = "Paper/Plastic", lore = "Marked urgent, ignored forever." },
    { name = "Clipboard", model = "models/props_lab/clipboard.mdl", weight = "0.6 lbs", material = "Wood/Paper", lore = "A portable authority symbol." },
    { name = "Hula Doll", model = "models/props_lab/huladoll.mdl", weight = "0.5 lbs", material = "Plastic", lore = "Vibrates with forbidden confidence." },
    { name = "Battery", model = "models/items/car_battery01.mdl", weight = "22 lbs", material = "Lead/Plastic", lore = "Absolutely not airline safe." },

    { name = "Paint Can", model = "models/props_junk/metal_paintcan001a.mdl", weight = "6 lbs", material = "Metal", lore = "Definitely not full of paint anymore." },
    { name = "Bucket", model = "models/props_junk/metalbucket01a.mdl", weight = "4 lbs", material = "Metal", lore = "A bucket with dreams." },
    { name = "Trash Bin", model = "models/props_junk/trashbin01a.mdl", weight = "10 lbs", material = "Plastic", lore = "Emotionally available garbage storage." },
    { name = "Watermelon", model = "models/props_junk/watermelon01.mdl", weight = "9 lbs", material = "Fruit", lore = "Round, vulnerable, suspicious." },
    { name = "Cinder Block", model = "models/props_junk/cinderblock01a.mdl", weight = "32 lbs", material = "Concrete", lore = "The least athletic prop." },
    { name = "Metal Can", model = "models/props_junk/garbage_metalcan001a.mdl", weight = "1 lb", material = "Metal", lore = "Loud even when standing still." },
    { name = "Plastic Jug", model = "models/props_junk/garbage_plasticbottle003a.mdl", weight = "0.8 lbs", material = "Plastic", lore = "Probably once held suspicious juice." },
    { name = "Takeout Carton", model = "models/props_junk/garbage_takeoutcarton001a.mdl", weight = "0.3 lbs", material = "Cardboard", lore = "The leftovers escaped first." },
    { name = "Newspaper", model = "models/props_junk/garbage_newspaper001a.mdl", weight = "0.2 lbs", material = "Paper", lore = "Yesterday's bad news." },

    { name = "Kitchen Pot", model = "models/props_c17/metalpot001a.mdl", weight = "5 lbs", material = "Metal", lore = "Soup residue unknown." },
    { name = "Frying Pan", model = "models/props_c17/metalpot002a.mdl", weight = "4 lbs", material = "Metal", lore = "Weaponized breakfast energy." },
    { name = "Wood Pallet", model = "models/props_junk/wood_pallet001a.mdl", weight = "22 lbs", material = "Wood", lore = "Warehouse camouflage specialist." },
    { name = "Gas Can", model = "models/props_junk/gascan001a.mdl", weight = "8 lbs", material = "Plastic", lore = "Concerningly flammable vibes." },
    { name = "Tire", model = "models/props_vehicles/tire001c_car.mdl", weight = "24 lbs", material = "Rubber", lore = "Dreams of rolling away." },
    { name = "Wheel", model = "models/props_vehicles/carparts_wheel01a.mdl", weight = "20 lbs", material = "Rubber/Metal", lore = "Retired from transportation." },
    { name = "Car Door", model = "models/props_vehicles/carparts_door01a.mdl", weight = "45 lbs", material = "Metal", lore = "Opens only emotionally." },
    { name = "Car Hood", model = "models/props_vehicles/carparts_hood01a.mdl", weight = "52 lbs", material = "Metal", lore = "Flat enough to be suspicious." },

    { name = "Wood Board", model = "models/props_debris/wood_board04a.mdl", weight = "7 lbs", material = "Wood", lore = "Once part of a larger bad decision." },
    { name = "Concrete Chunk", model = "models/props_debris/concrete_chunk05g.mdl", weight = "20 lbs", material = "Concrete", lore = "Hard to love, harder to move." },
    { name = "Metal Panel", model = "models/props_debris/metal_panel01a.mdl", weight = "16 lbs", material = "Metal", lore = "A wall fragment with ambition." },
    { name = "Wood Plank", model = "models/props_debris/wood_board06a.mdl", weight = "5 lbs", material = "Wood", lore = "Splinter enthusiast." },
    { name = "Rock", model = "models/props_wasteland/rockgranite03a.mdl", weight = "40 lbs", material = "Stone", lore = "Geologically committed to hiding." },
    { name = "Small Rock", model = "models/props_wasteland/rockgranite02a.mdl", weight = "18 lbs", material = "Stone", lore = "A pebble with main-character energy." },
    { name = "Barricade", model = "models/props_wasteland/barricade001a.mdl", weight = "55 lbs", material = "Wood/Metal", lore = "Blocks suspicion poorly." },
    { name = "Laundry Basket", model = "models/props_wasteland/laundry_basket001.mdl", weight = "3 lbs", material = "Plastic", lore = "Contains no clean getaway plans." },
    { name = "Kitchen Sink", model = "models/props_interiors/sinkkitchen01a.mdl", weight = "44 lbs", material = "Metal", lore = "Everything including this." },
    { name = "Toilet", model = "models/props_c17/furnituretoilet001a.mdl", weight = "70 lbs", material = "Porcelain", lore = "A bold tactical statement." }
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

local function GuessMaterial(model)
    model = string.lower(model or "")

    if string.find(model, "wood", 1, true)
    or string.find(model, "crate", 1, true)
    or string.find(model, "pallet", 1, true)
    or string.find(model, "board", 1, true) then
        return "Wood"
    end

    if string.find(model, "metal", 1, true)
    or string.find(model, "barrel", 1, true)
    or string.find(model, "can", 1, true)
    or string.find(model, "pipe", 1, true)
    or string.find(model, "vent", 1, true) then
        return "Metal"
    end

    if string.find(model, "glass", 1, true)
    or string.find(model, "bottle", 1, true)
    or string.find(model, "window", 1, true) then
        return "Glass"
    end

    if string.find(model, "plastic", 1, true)
    or string.find(model, "cone", 1, true)
    or string.find(model, "jug", 1, true)
    or string.find(model, "crate", 1, true) then
        return "Plastic"
    end

    if string.find(model, "rock", 1, true)
    or string.find(model, "concrete", 1, true)
    or string.find(model, "brick", 1, true)
    or string.find(model, "stone", 1, true) then
        return "Stone/Concrete"
    end

    if string.find(model, "paper", 1, true)
    or string.find(model, "cardboard", 1, true)
    or string.find(model, "box", 1, true) then
        return "Paper/Cardboard"
    end

    if string.find(model, "rubber", 1, true)
    or string.find(model, "tire", 1, true) then
        return "Rubber"
    end

    if string.find(model, "snow", 1, true)
    or string.find(model, "ice", 1, true) then
        return "Snow/Ice"
    end

    if string.find(model, "plant", 1, true)
    or string.find(model, "tree", 1, true) then
        return "Organic"
    end

    return "Map prop material"
end

local function FormatEntityWeight(ent)
    if not IsValid(ent) then return "Map detected" end

    local phys = ent:GetPhysicsObject()
    if not IsValid(phys) then return "Static map prop" end

    local mass = phys:GetMass()
    if not mass or mass <= 0 then return "Map detected" end

    return math.Round(mass, 1) .. " kg"
end

local function ModelLoreIndex(model, count)
    local total = 0

    for i = 1, string.len(model or "") do
        total = total + string.byte(model, i)
    end

    return (total % count) + 1
end

local function PickModelLore(model, lines)
    return lines[ModelLoreIndex(model, #lines)]
end

local function MakeCategoryLore(model, modelName)
    model = string.lower(model or "")

    if string.find(model, "paper", 1, true)
    or string.find(model, "bag", 1, true) then
        return PickModelLore(model, {
            modelName .. " looks like it has survived three lunches and one very suspicious getaway.",
            "A humble " .. modelName .. " with the confidence of a full grocery aisle.",
            modelName .. " still carries the faint aura of snacks nobody admits buying."
        })
    end

    if string.find(model, "snow", 1, true)
    or string.find(model, "ice", 1, true) then
        return PickModelLore(model, {
            modelName .. " was clearly built for seasonal confusion and terrible hiding spots.",
            "This chilly " .. modelName .. " looks harmless until it starts taunting.",
            modelName .. " brings winter energy to a map that probably did not ask for it."
        })
    end

    if string.find(model, "eye", 1, true)
    or string.find(model, "spooky", 1, true) then
        return PickModelLore(model, {
            modelName .. " watches hunters miss obvious clues and refuses to blink.",
            "This unsettling " .. modelName .. " has seen every bad hiding spot twice.",
            modelName .. " is less a prop and more a judgmental decoration."
        })
    end

    if string.find(model, "soda", 1, true)
    or string.find(model, "can", 1, true)
    or string.find(model, "drink", 1, true) then
        return PickModelLore(model, {
            modelName .. " is carbonated camouflage with a pull tab and a dream.",
            "This " .. modelName .. " has been shaken, abandoned, and promoted to prop duty.",
            modelName .. " contains zero refreshment and one hundred percent misdirection."
        })
    end

    if string.find(model, "box", 1, true)
    or string.find(model, "cardboard", 1, true)
    or string.find(model, "crate", 1, true) then
        return PickModelLore(model, {
            modelName .. " has the classic rectangular dignity hunters trust too much.",
            "A reliable " .. modelName .. " with strong warehouse alibi energy.",
            modelName .. " is proof that corners are a valid personality."
        })
    end

    if string.find(model, "chair", 1, true)
    or string.find(model, "table", 1, true)
    or string.find(model, "desk", 1, true) then
        return PickModelLore(model, {
            modelName .. " has furniture posture and absolutely no intention of helping hunters.",
            "This " .. modelName .. " spent years being useful before choosing deception.",
            modelName .. " blends in by looking mildly uncomfortable and extremely normal."
        })
    end

    if string.find(model, "barrel", 1, true)
    or string.find(model, "drum", 1, true)
    or string.find(model, "bucket", 1, true) then
        return PickModelLore(model, {
            modelName .. " sounds hollow because it is full of secrets.",
            "This sturdy " .. modelName .. " has industrial paperwork nobody can find.",
            modelName .. " is round enough to roll away, but proud enough not to."
        })
    end

    if string.find(model, "bottle", 1, true)
    or string.find(model, "glass", 1, true) then
        return PickModelLore(model, {
            modelName .. " is fragile, reflective, and suspiciously calm under pressure.",
            "This " .. modelName .. " once held something questionable and now holds a disguise.",
            modelName .. " has a tiny footprint and a dramatic backstory."
        })
    end

    if string.find(model, "plant", 1, true)
    or string.find(model, "tree", 1, true)
    or string.find(model, "grass", 1, true) then
        return PickModelLore(model, {
            modelName .. " practices photosynthesis and plausible deniability.",
            "This leafy " .. modelName .. " is rooted in lies.",
            modelName .. " brings natural cover to an extremely unnatural situation."
        })
    end

    if string.find(model, "rock", 1, true)
    or string.find(model, "stone", 1, true)
    or string.find(model, "concrete", 1, true) then
        return PickModelLore(model, {
            modelName .. " has been standing still since before the round started.",
            "This dense " .. modelName .. " believes movement is overrated.",
            modelName .. " is geologically committed to the bit."
        })
    end

    return PickModelLore(model, {
        modelName .. " was quietly promoted from background detail to tactical disguise.",
        "This map-born " .. modelName .. " knows exactly where it belongs and hopes hunters agree.",
        modelName .. " looks ordinary, which is exactly why it is dangerous.",
        "Someone placed " .. modelName .. " here for atmosphere. You are using it for survival.",
        modelName .. " has no official story, which makes its cover even better."
    })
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
    local material = GuessMaterial(model)
    local lore = MakeCategoryLore(model, name)
    if ent then
        lore = lore .. "\nDetected as " .. ent:GetClass() .. " with " .. material:lower() .. " characteristics."
    else
        lore = lore .. "\nDiscovered from mounted server model files."
    end
    return {
        model = model, source = ent, name = (ent and "Map Prop: " or "Prop: ") .. name,
        weight = ent and FormatEntityWeight(ent) or "Auto detected",
        lore = lore, material = material, health = health(volume)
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
