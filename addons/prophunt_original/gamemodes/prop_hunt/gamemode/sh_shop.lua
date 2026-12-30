-- IDs are stored on the server. Keep them stable even when moving a row.
local shop = {kill=1, death=1, win=5, loss=5, items={}}
GM.PHShop = shop
-- The shop state and the server's reward API use these English values.
-- Translate recognized results on the recipient only. Keep custom reasons.
shop.rewards = {
    ["Round win"]="shop.win", ["Round loss"]="shop.loss", Draw="shop.draw",
    ["Round result"]="shop.result", Reward="shop.reward"
}
shop.accountErrors = {
    ["A Steam account is required to save GPoints."]="shop.need_steam",
    ["Refund pending. Retry to refresh your account."]="shop.refund",
    ["Could not load your Points Shop data."]="shop.load_error"
}
shop.categories = {
    {slot="badge", name="Badges", items={
        {id=1, name="Cardboard Box", icon="icon16/package.png",         price=10},
        {id=2, name="Detective",     icon="icon16/magnifier.png",       price=25},
        {id=3, name="Mechanic",      icon="icon16/wrench.png",          price=50},
        {id=4, name="Lightning",     icon="icon16/lightning.png",       price=75},
        {id=5, name="Ruby",          icon="icon16/ruby.png",            price=100},
        {id=6, name="Gold Star",     icon="icon16/award_star_gold_1.png", price=150},
        {id=63, name="Lucky 8",       icon="icon16/sport_8ball.png",  price=10},
        {id=64, name="Cheeky Monkey", icon="icon16/monkey.png",       price=10},
        {id=65, name="Door Camper",   icon="icon16/door_open.png",    price=15},
        {id=66, name="Brick Wall",    icon="icon16/bricks.png",       price=15},
        {id=67, name="Sneaky Wink",   icon="icon16/emoticon_wink.png", price=20},
        {id=68, name="Night Shift",   icon="icon16/cup.png",          price=20},
        {id=69, name="Party Animal",  icon="icon16/cake.png",         price=25},
        {id=70, name="Backseat Pro",  icon="icon16/controller.png",   price=30},
        {id=71, name="Last Second",   icon="icon16/hourglass.png",    price=35},
        {id=72, name="Spy Camera",    icon="icon16/camera.png",       price=35},
        {id=73, name="Sharp Eye",     icon="icon16/eye.png",          price=40},
        {id=74, name="Panic Button",  icon="icon16/exclamation.png",  price=40},
        {id=75, name="Pirate Radio",  icon="icon16/transmit.png",     price=45},
        {id=76, name="Prop Painter",  icon="icon16/palette.png",      price=50},
        {id=77, name="Explorer",      icon="icon16/map.png",          price=55},
        {id=78, name="Master Key",    icon="icon16/key.png",          price=60},
        {id=79, name="Hot Streak",    icon="icon16/fire.png",         price=65},
        {id=80, name="Formal Penguin", icon="icon16/tux.png",         price=70},
        {id=81, name="High Roller",   icon="icon16/coins.png",        price=75},
        {id=82, name="Illusionist",   icon="icon16/wand.png",         price=85},
        {id=83, name="World Champ",   icon="icon16/world.png",        price=100},
        {id=84, name="Full Spectrum", icon="icon16/rainbow.png",      price=125}
    }},
    {slot="trail", name="Trails", items={
        {id=7, name="Smoke", icon="icon16/weather_clouds.png", price=30,
            material="trails/smoke", rgb={185,185,185}, width=16},
        {id=8, name="Laser", icon="icon16/weather_sun.png", price=50,
            material="trails/laser", rgb={255,60,60}, width=16},
        {id=9, name="Plasma", icon="icon16/wand.png", price=75,
            material="trails/plasma", rgb={80,190,255}, width=18},
        {id=10, name="Electric", icon="icon16/lightning.png", price=100,
            material="trails/electric", rgb={255,230,70}, width=16},
        {id=25, name="Tube", icon="icon16/link.png", price=30,
            material="trails/tube", rgb={255,255,255}, width=16},
        {id=26, name="Physics Beam", icon="icon16/wand.png", price=50,
            material="trails/physbeam", rgb={255,255,255}, width=16},
        {id=27, name="Hearts", icon="icon16/heart.png", price=50,
            material="trails/love", rgb={255,255,255}, width=18},
        {id=28, name="LOL", icon="icon16/emoticon_grin.png", price=50,
            material="trails/lol", rgb={255,255,255}, width=18},
        {id=29, name="My GMod spray", icon="icon16/paintbrush.png", price=75,
            personal=true, rgb={255,255,255}, width=16},
        -- Sandbox also offers these nine trails when Team Fortress 2 is mounted.
        {id=30, name="BLU Tube", icon="icon16/link.png", price=50,
            material="effects/beam001_blu", tf2=true, rgb={255,255,255}, width=16},
        {id=31, name="RED Tube", icon="icon16/link.png", price=50,
            material="effects/beam001_red", tf2=true, rgb={255,255,255}, width=16},
        {id=32, name="White Tube", icon="icon16/link.png", price=50,
            material="effects/beam001_white", tf2=true, rgb={255,255,255}, width=16},
        {id=33, name="BLU Arrow Trail", icon="icon16/arrow_right.png", price=50,
            material="effects/arrowtrail_blu", tf2=true, rgb={255,255,255}, width=16},
        {id=34, name="RED Arrow Trail", icon="icon16/arrow_right.png", price=50,
            material="effects/arrowtrail_red", tf2=true, rgb={255,255,255}, width=16},
        {id=35, name="BLU Wave", icon="icon16/lightning.png", price=50,
            material="effects/repair_claw_trail_blue", tf2=true, rgb={255,255,255}, width=16},
        {id=36, name="RED Wave", icon="icon16/lightning.png", price=50,
            material="effects/repair_claw_trail_red", tf2=true, rgb={255,255,255}, width=16},
        {id=37, name="Australium", icon="icon16/weather_sun.png", price=50,
            material="effects/australiumtrail_red", tf2=true, rgb={255,255,255}, width=16},
        {id=38, name="Generic", icon="icon16/shading.png", price=50,
            material="effects/beam_generic01", tf2=true, rgb={255,255,255}, width=16},
        -- These stock materials support vertex color and alpha, so the
        -- same fading beam can draw ribbons, rings and repeating shapes.
        {id=85, name="Chalk Dust", icon="icon16/pencil.png", price=15,
            material="particles/smokey", rgb={244,234,204}, width=12},
        {id=86, name="Bubblegum", icon="icon16/emoticon_tongue.png", price=20,
            material="effects/bubble", rgb={255,138,210}, width=22},
        {id=87, name="Lime Dots", icon="icon16/bullet_green.png", price=20,
            material="effects/select_dot", rgb={135,255,85}, width=12},
        {id=88, name="Frostbite", icon="icon16/weather_snow.png", price=25,
            material="particle/snow", rgb={182,232,255}, width=20},
        {id=89, name="Sea Spray", icon="icon16/water.png", price=30,
            material="effects/splashwake4", rgb={100,240,220}, width=22},
        {id=90, name="Paint Roller", icon="icon16/paintcan.png", price=35,
            material="particle/particle_glow_04", rgb={235,80,245}, width=20},
        {id=91, name="Sunbeam", icon="icon16/weather_sun.png", price=40,
            material="effects/lamp_beam", rgb={255,198,75}, width=20},
        {id=92, name="Comet Tail", icon="icon16/star.png", price=45,
            material="effects/tool_tracer", rgb={90,235,255}, width=14},
        {id=93, name="Moon Slice", icon="icon16/contrast.png", price=50,
            material="particle/particle_crescent_additive", rgb={189,145,255}, width=22},
        {id=94, name="Hot Coals", icon="icon16/fire.png", price=55,
            material="effects/fire_embers1", rgb={255,130,45}, width=18},
        {id=95, name="Gold Links", icon="icon16/link.png", price=60,
            material="particle/particle_ring_sharp_additive", rgb={255,210,74}, width=19},
        {id=96, name="Fairy Dust", icon="icon16/wand.png", price=65,
            material="particle/sparkles", rgb={255,160,230}, width=24},
        {id=97, name="Jet Stream", icon="icon16/control_fastforward_blue.png", price=75,
            material="particle/particle_glow_03", rgb={62,132,255}, width=20},
        {id=98, name="Solar Flare", icon="icon16/lightbulb.png", price=85,
            material="effects/fire_cloud1", rgb={255,165,93}, width=24},
        {id=99, name="Sonic Ripple", icon="icon16/feed.png", price=100,
            material="particle/particle_ring_wave_additive", rgb={83,255,191}, width=24}
    }},
    {slot="death", name="Death effects", items={
        {id=11, name="Confetti", icon="icon16/rainbow.png", price=25},
        {id=12, name="Sparks", icon="icon16/lightning_go.png", price=50},
        {id=13, name="Bubbles", icon="icon16/water.png", price=75},
        {id=22, name="Block Fall", icon="icon16/bricks.png", price=75},
        {id=23, name="Last Fart", icon="icon16/sound_low.png", price=25},
        -- IDs 100 through 199 are reserved for server packs.
        {id=200, name="Snow Day", icon="icon16/weather_snow.png", price=15,
            hint="Leave a flurry of snow drifting in the wind."},
        {id=201, name="Fireflies", icon="icon16/lightbulb.png", price=20,
            hint="Set a swarm of tiny lights free."},
        {id=202, name="Fountain", icon="icon16/water.png", price=25,
            hint="Send two tiers of water jets arching overhead."},
        {id=203, name="Petal Dance", icon="icon16/weather_sun.png", price=30,
            hint="Scatter spinning petals on a gentle breeze."},
        {id=204, name="Campfire", icon="icon16/fire.png", price=35,
            hint="Leave a little circle of flickering flames."},
        {id=205, name="Sonar", icon="icon16/feed.png", price=40,
            hint="Send three expanding rings through the air."},
        {id=206, name="Meteor Shower", icon="icon16/weather_rain.png", price=45,
            hint="Draw bright diagonal streaks across the sky."},
        {id=207, name="Pinwheel", icon="icon16/color_wheel.png", price=50,
            hint="Unfurl five spinning arms of colored lights."},
        {id=208, name="Whirlpool", icon="icon16/arrow_rotate_clockwise.png", price=55,
            hint="Pull a spiral of sea foam into a rising column."},
        {id=209, name="Rainbow Arch", icon="icon16/rainbow.png", price=60,
            hint="Raise a rainbow arch of lights."},
        {id=210, name="Double Helix", icon="icon16/link.png", price=65,
            hint="Send two intertwined strands of light upward."},
        {id=211, name="Curtain Call", icon="icon16/film.png", price=70,
            hint="Part two curtains of falling golden sparks."},
        {id=212, name="Stargazer", icon="icon16/star.png", price=80,
            hint="Trace a five-pointed star that floats up and fades."},
        {id=213, name="Parting Gift", icon="icon16/heart.png", price=90,
            hint="Leave a glowing heart that grows as it rises."}
    }},
    {slot="hat", name="Cosmetics", items={
        {id=14, name="Traffic Cone", icon="icon16/error.png", price=40,
            model="models/props_junk/trafficcone001a.mdl", scale=0.55, height=15.5},
        {id=15, name="Watermelon", icon="icon16/sport_tennis.png", price=60,
            model="models/props_junk/watermelon01.mdl", scale=0.66, height=10},
        {id=16, name="Box Hat", icon="icon16/box.png", price=80,
            model="models/props_junk/cardboard_box004a.mdl", scale=0.92, height=9.5},
        -- Height is measured from the head bone to the model origin. Most
        -- props sit on the crown, while hollow hats fit over the helmet.
        {id=39, name="Pop Can", icon="icon16/drink.png", price=10,
            model="models/props_junk/popcan01a.mdl", scale=1, height=10.5},
        {id=40, name="Coffee Break", icon="icon16/cup.png", price=15,
            model="models/props_junk/garbage_coffeemug001a.mdl", scale=1, height=10},
        {id=41, name="Old Boot", icon="icon16/user_suit.png", price=20,
            model="models/props_junk/shoe001a.mdl", scale=0.95, height=11.25},
        {id=42, name="Takeout", icon="icon16/basket.png", price=20,
            model="models/props_junk/garbage_takeoutcarton001a.mdl", scale=1, height=12.25},
        {id=43, name="Milk Jug", icon="icon16/drink.png", price=25,
            model="models/props_junk/garbage_milkcarton001a.mdl", scale=0.72, height=12.25},
        {id=44, name="Paint Can", icon="icon16/paintcan.png", price=25,
            model="models/props_junk/metal_paintcan001a.mdl", scale=0.85, height=12},
        {id=45, name="Mini Crate", icon="icon16/package.png", price=30,
            model="models/props_junk/wood_crate001a.mdl", scale=0.26, height=11.5},
        {id=46, name="Potted Cactus", icon="icon16/weather_sun.png", price=30,
            model="models/props_lab/cactus.mdl", scale=0.95, height=11.5},
        {id=47, name="Hat Trick", icon="icon16/sport_soccer.png", price=35,
            model="models/props_phx/misc/soccerball.mdl", scale=0.61, height=11},
        {id=48, name="Lampshade", icon="icon16/lightbulb.png", price=35,
            model="models/props_c17/lampshade001a.mdl", scale=0.88, height=9.75},
        {id=49, name="Bucket Helm", icon="icon16/shield.png", price=40,
            model="models/props_junk/metalbucket01a.mdl", scale=0.72, height=9.75, roll=180},
        {id=50, name="Chef Hat", icon="icon16/cake.png", price=40,
            model="models/chefhat.mdl", scale=1, height=7.35, roll=-8},
        {id=51, name="Checkmate", icon="icon16/rosette.png", price=45,
            model="models/props_phx/games/chess/white_king.mdl", scale=0.31, height=7},
        {id=52, name="Fire Hazard", icon="icon16/fire.png", price=45,
            model="models/props_c17/oildrum001_explosive.mdl", scale=0.32, height=6.5, yaw=90},
        {id=53, name="Channel 17", icon="icon16/television.png", price=50,
            model="models/props_c17/tv_monitor01.mdl", scale=0.6, height=11.25},
        {id=54, name="World Tour", icon="icon16/world.png", price=50,
            model="models/props_combine/breenglobe.mdl", scale=0.76, height=13.5},
        {id=55, name="Propeller", icon="icon16/arrow_rotate_clockwise.png", price=55,
            model="models/maxofs2d/hover_propeller.mdl", scale=0.62, height=11.75, yaw=90, roll=90, forward=-11},
        {id=56, name="Rebel Radio", icon="icon16/music.png", price=55,
            model="models/props_lab/citizenradio.mdl", scale=0.48, height=6.75},
        {id=57, name="Rollermine", icon="icon16/cog.png", price=60,
            model="models/roller.mdl", scale=0.52, height=11.75},
        {id=58, name="Spin Cycle", icon="icon16/arrow_refresh.png", price=60,
            model="models/props_wasteland/laundry_dryer002.mdl", scale=0.14, height=13.75},
        {id=59, name="Cash Register", icon="icon16/money.png", price=65,
            model="models/props_c17/cashregister01a.mdl", scale=0.46, height=12.75, yaw=-90},
        {id=60, name="Soda Machine", icon="icon16/coins.png", price=70,
            model="models/props_interiors/vendingmachinesoda01a.mdl", scale=0.16, height=14.25},
        {id=61, name="Breen Bust", icon="icon16/user_suit.png", price=75,
            model="models/props_combine/breenbust.mdl", scale=0.5, height=14.5},
        {id=62, name="GMod Logo", icon="icon16/controller.png", price=80,
            model="models/maxofs2d/logo_gmod_b.mdl", scale=0.1, height=13.5},
        {id=214, name="Good Egg", icon="icon16/bullet_white.png", price=10,
            model="models/props_phx/misc/egg.mdl", scale=1, height=6.75},
        {id=215, name="Hot Potato", icon="icon16/fire.png", price=15,
            model="models/props_phx/misc/potato.mdl", scale=1, height=9.5},
        {id=216, name="Pet Rock", icon="icon16/emoticon_happy.png", price=15,
            model="models/props_junk/rock001a.mdl", scale=0.8, height=10.25},
        {id=217, name="Morning Paper", icon="icon16/newspaper.png", price=20,
            model="models/props_junk/garbage_newspaper001a.mdl", scale=0.54, height=7.75},
        -- The food models sit about 12 units above their origins.
        {id=218, name="Burger Stack", icon="icon16/basket.png", price=20,
            model="models/food/burger.mdl", scale=1, height=-5.25},
        {id=219, name="Hot Dog", icon="icon16/cart.png", price=25,
            model="models/food/hotdog.mdl", scale=1, height=-4.5, yaw=90},
        {id=220, name="Key Masher", icon="icon16/keyboard.png", price=25,
            model="models/props_c17/computer01_keyboard.mdl", scale=0.65, height=7.75},
        {id=221, name="Pot Luck", icon="icon16/cup.png", price=30,
            model="models/props_c17/metalpot001a.mdl", scale=0.76, height=10, roll=180},
        {id=222, name="Clay Crown", icon="icon16/weather_sun.png", price=30,
            model="models/props_junk/terracotta01.mdl", scale=0.72, height=14.75, roll=180},
        {id=223, name="Business Trip", icon="icon16/briefcase.png", price=35,
            model="models/props_c17/briefcase001a.mdl", scale=0.62, height=12.75, yaw=90},
        {id=224, name="Headcam", icon="icon16/camera.png", price=35,
            model="models/maxofs2d/camera.mdl", scale=1, height=7.25},
        {id=225, name="Desk Lamp", icon="icon16/lightbulb.png", price=40,
            model="models/props_lab/desklamp01.mdl", scale=0.63, height=12.25},
        {id=226, name="Balloon Dog", icon="icon16/emoticon_grin.png", price=45,
            model="models/balloons/balloon_dog.mdl", scale=0.54, height=7.25, yaw=90},
        {id=227, name="Bath Time", icon="icon16/water.png", price=45,
            model="models/props_c17/furniturebathtub001a.mdl", scale=0.21, height=9, yaw=90},
        {id=228, name="Couch Surfer", icon="icon16/television.png", price=50,
            model="models/props_c17/furniturecouch001a.mdl", scale=0.2, height=9.75},
        {id=229, name="Red Light", icon="icon16/stop.png", price=55,
            model="models/props_c17/traffic_light001a.mdl", scale=0.35, height=14.5},
        {id=230, name="Night Knight", icon="icon16/flag_purple.png", price=60,
            model="models/props_phx/games/chess/black_knight.mdl", scale=0.38, height=6.75, yaw=65},
        {id=231, name="Hatchback", icon="icon16/car.png", price=65,
            model="models/props_vehicles/car001a_hatchback.mdl", scale=0.11, height=9.5, yaw=90},
        {id=232, name="Bike Rack", icon="icon16/arrow_refresh.png", price=70,
            model="models/props_junk/bicycle01a.mdl", scale=0.22, height=11.25, yaw=90},
        {id=233, name="Balloon Star", icon="icon16/star.png", price=80,
            model="models/balloons/balloon_star.mdl", scale=0.45, height=9.75}
    }},
    {slot="tag", name="Chat tags", items={
        {id=17, name="Decoy",      icon="icon16/tag_blue.png",   price=10,  rgb={115,205,255}},
        {id=18, name="Sleuth",     icon="icon16/tag_green.png",  price=25,  rgb={120,235,165}},
        {id=19, name="Mimic",      icon="icon16/tag_purple.png", price=40,  rgb={205,165,255}},
        {id=20, name="Trickster",  icon="icon16/tag_pink.png",   price=60,  rgb={255,155,205}},
        {id=21, name="Mastermind", icon="icon16/tag_yellow.png", price=100, rgb={255,220,110}},
        {id=24, name="MR HIGGLESWORTH", icon="icon16/tag_orange.png", price=50, rgb={255,175,105}},
        {id=234, name="Just A Can",  icon="icon16/tag_blue.png",   price=10, rgb={165,219,255}},
        {id=235, name="Boxed In",    icon="icon16/tag_orange.png", price=10, rgb={242,182,117}},
        {id=236, name="Totally Real", icon="icon16/tag_green.png", price=15, rgb={158,246,170}},
        {id=237, name="Lamp Fan",    icon="icon16/tag_yellow.png", price=15, rgb={252,241,152}},
        {id=238, name="Hot Mic",     icon="icon16/tag_red.png",    price=20, rgb={255,133,123}},
        {id=239, name="Sneak",       icon="icon16/tag_purple.png", price=20, rgb={192,167,255}},
        {id=240, name="Wrong Room",  icon="icon16/tag_pink.png",   price=25, rgb={255,170,217}},
        {id=241, name="Prop Scout",  icon="icon16/tag_green.png",  price=30, rgb={130,244,204}},
        {id=242, name="Bait",        icon="icon16/tag_orange.png", price=30, rgb={255,158,101}},
        {id=243, name="Melon Main",  icon="icon16/tag_green.png",  price=35, rgb={185,239,109}},
        {id=244, name="On The Run",  icon="icon16/tag_blue.png",   price=40, rgb={121,183,255}},
        {id=245, name="False Alarm", icon="icon16/tag_red.png",    price=45, rgb={255,149,151}},
        {id=246, name="Taunt Pro",   icon="icon16/tag_pink.png",   price=50, rgb={255,147,226}},
        {id=247, name="High Ground", icon="icon16/tag_blue.png",   price=55, rgb={126,228,255}},
        {id=248, name="Prop Pilot",  icon="icon16/tag_purple.png", price=60, rgb={214,151,255}},
        {id=249, name="Speed Demon", icon="icon16/tag_orange.png", price=65, rgb={255,182,88}},
        {id=250, name="Eagle Eye",   icon="icon16/tag_yellow.png", price=70, rgb={255,224,137}},
        {id=251, name="Vanished",    icon="icon16/tag_blue.png",   price=75, rgb={184,241,255}},
        {id=252, name="Last Alive",  icon="icon16/tag_green.png",  price=80, rgb={107,255,151}},
        {id=253, name="Untouchable", icon="icon16/tag_purple.png", price=90, rgb={231,179,255}},
        {id=254, name="Prop Legend", icon="icon16/tag_yellow.png", price=100, rgb={255,210,70}}
    }}
}

-- Category rows are dense for F1. TAB and saved inventories use permanent IDs.
shop.badges, shop.ordered = {}, {}
-- Keep all slots in the catalog and wire format even while their category
-- is disabled. An equipped item can remain owned across feature changes.
shop.features = {badge="badges", trail="trails", death="deathEffects", hat="hats", tag="tags"}
shop.disabled = {}
function shop.CategoryEnabled(slot)
    if (slot == "trail" or slot == "death" or slot == "hat") and not GAMEMODE:FeatureEnabled("cosmetics") then
        return false
    end
    return GAMEMODE:FeatureEnabled(shop.features[slot]) ~= false
end

local function register(category, item)
    item.slot = category.slot
    shop.items[item.id] = item
    shop.ordered[#shop.ordered+1] = item
    if item.slot == "badge" then shop.badges[item.id] = item end
end

-- Mounts differ between clients. Keep identical IDs and ownership bit order
-- everywhere, including on a dedicated server with no TF2 content.
local tf2 = CLIENT and IsMounted and IsMounted("tf")
local names = {}
for _, category in ipairs(shop.categories) do
    for _, item in ipairs(category.items) do
        if CLIENT and item.tf2 then
            item.missing = not tf2 or not file.Exists("materials/" .. item.material .. ".vmt", "GAME")
        end
        register(category, item)
        names[item.name:lower()] = true
    end
end

-- Ownership flags follow permanent ID order, even when a new effect
-- appears before older hats and tags in the menu.
local function byID(a, b) return a.id < b.id end
table.sort(shop.ordered, byID)

-- Sort menu rows once per catalog. Keep the ownership bits in permanent ID
-- order so prices and server additions cannot move an existing purchase.
local function byPrice(a, b)
    if a.price == b.price then return a.id < b.id end
    return a.price < b.price
end
local function sortCategories()
    for _, category in ipairs(shop.categories) do table.sort(category.items, byPrice) end
end
sortCategories()

-- Stable ranges keep the type of an owned item known while its pack is
-- uninstalled. Do not infer the type from the current menu row order.
local ranges = {[5]="badge", [6]="trail", [7]="death", [8]="hat", [9]="tag"}
function shop.CustomSlot(id)
    if type(id) == "number" and id % 1 == 0 then return ranges[math.floor(id/20)] end
end

local function number(n, low, high)
    return type(n) == "number" and n >= low and n <= high
end

local function rgb(color)
    if type(color) ~= "table" then return false end
    local count = 0
    for i, v in pairs(color) do
        if not number(i, 1, 3) or i % 1 ~= 0 or not number(v, 0, 255) or v % 1 ~= 0 then return false end
        count = count + 1
    end
    return count == 3
end

local function asset(path, prefix, suffix)
    return type(path) == "string" and #path <= 128 and not path:find("//", 1, true)
        and path:match("^" .. prefix .. "/[%w_/-]+" .. suffix .. "$")
end

local common = {id=true, base=true, price=true, name=true, icon=true}
local options = {
    badge={}, trail={rgb=true, width=true, material=true}, death={rgb=true},
    hat={model=true, scale=true, height=true}, tag={rgb=true}
}
local function variant(row)
    if type(row) ~= "table" then return end
    local slot, base = shop.CustomSlot(row.id), shop.items[row.base]
    if not slot or not base or base.slot ~= slot or base.base or base.tf2 or base.personal then return end
    for key in pairs(row) do if not common[key] and not options[slot][key] then return end end
    if not number(row.price, 1, 99999) or row.price % 1 ~= 0 or type(row.name) ~= "string"
        or #row.name > 14 or not row.name:match("^%w[%w %-]*$") or row.name:match(" $") then return end
    local tag = row.name:lower():gsub("[ %-]", "")
    if slot == "tag" and (#row.name > 12 or tag:find("admin") or tag:find("staff")
        or tag:find("owner") or tag:find("moderator") or tag == "mod") then return end
    -- Last Fart is audio only, so there is nothing to recolor.
    if row.rgb ~= nil and (base.id == 23 or not rgb(row.rgb)) then return end
    if row.width ~= nil and not number(row.width, 2, 24) then return end
    if row.scale ~= nil and not number(row.scale, 0.05, 1) then return end
    if row.height ~= nil and not number(row.height, -6, 24) then return end
    if row.icon ~= nil and not (asset(row.icon, "icon16", "%.png")
        or asset(row.icon, "prop_hunt/shop", "%.png")) then return end
    if row.material ~= nil and not (asset(row.material, "trails", "")
        or asset(row.material, "prop_hunt/shop", "")) then return end
    if row.model ~= nil and not asset(row.model, "models", "%.mdl") then return end
    local item = {}
    for key, value in pairs(base) do item[key] = value end
    for key, value in pairs(row) do item[key] = value end
    if row.model and row.model ~= base.model then item.yaw, item.roll, item.forward = nil, nil, nil end
    if CLIENT and ((row.model and not file.Exists(row.model, "GAME"))
        or (row.material and not file.Exists("materials/" .. row.material .. ".vmt", "GAME"))
        or (row.icon and not file.Exists("materials/" .. row.icon, "GAME"))) then
        item.missing, item.icon = true, "icon16/error.png"
    end
    return item
end

-- Validate the entire list before replacing rows in an active shop.
shop.maxBytes = 16384
function shop.ValidateCustom(raw)
    if type(raw) ~= "string" or #raw > shop.maxBytes
        or not raw:match("^%s*%[") or raw:find("%z") then return false, "expected a JSON array" end
    local rows = util.JSONToTable(raw)
    if type(rows) ~= "table" or #rows > 100 then return false, "invalid or oversized catalog" end
    for i in pairs(rows) do
        if not number(i, 1, #rows) or i % 1 ~= 0 then return false, "invalid item index" end
    end
    local accepted, ids, labels = {}, {}, {}
    -- Reject holes even when Lua counts past one in the decoded array.
    for i = 1, #rows do
        local item = variant(rows[i])
        if not item then return false, "invalid item at row " .. i end
        local label = item.name:lower()
        if names[label] or labels[label] or ids[item.id] then return false, "duplicate at row " .. i end
        labels[label], ids[item.id] = true, true
        accepted[i] = item
    end
    table.sort(accepted, byID)
    return accepted
end

local builtins = #shop.ordered
function shop.ReplaceCustom(raw)
    if raw == shop.custom then return true end
    local accepted, err = shop.ValidateCustom(raw)
    if not accepted then return false, err end
    for _, category in ipairs(shop.categories) do
        for i = #category.items, 1, -1 do
            if category.items[i].base then table.remove(category.items, i) end
        end
    end
    for i = #shop.ordered, builtins+1, -1 do
        local id = shop.ordered[i].id
        shop.items[id], shop.badges[id], shop.ordered[i] = nil, nil, nil
    end
    for _, item in ipairs(accepted) do
        for _, category in ipairs(shop.categories) do
            if category.slot == item.slot then
                category.items[#category.items+1] = item
                register(category, item)
                break
            end
        end
    end
    sortCategories()
    shop.custom = raw
    return true, #accepted
end

function shop.InstallCustom(raw)
    if shop.custom then return false, "already installed" end
    return shop.ReplaceCustom(raw)
end
