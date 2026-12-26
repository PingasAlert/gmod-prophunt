-- IDs are stored on the server. Keep them stable even when moving a row.
local shop = {complete=10, win=5, items={}}
GM.PHShop = shop
shop.categories = {
    {slot="badge", name="Badges", items={
        {id=1, name="Cardboard Box", icon="icon16/package.png",         price=10},
        {id=2, name="Detective",     icon="icon16/magnifier.png",       price=25},
        {id=3, name="Mechanic",      icon="icon16/wrench.png",          price=50},
        {id=4, name="Lightning",     icon="icon16/lightning.png",       price=75},
        {id=5, name="Ruby",          icon="icon16/ruby.png",            price=100},
        {id=6, name="Gold Star",     icon="icon16/award_star_gold_1.png", price=150}
    }},
    {slot="trail", name="Trails", items={
        {id=7, name="Smoke", icon="icon16/weather_clouds.png", price=30,
            material="trails/smoke", rgb={185,185,185}, width=16},
        {id=8, name="Laser", icon="icon16/weather_sun.png", price=50,
            material="trails/laser", rgb={255,60,60}, width=16},
        {id=9, name="Plasma", icon="icon16/wand.png", price=75,
            material="trails/plasma", rgb={80,190,255}, width=18},
        {id=10, name="Electric", icon="icon16/lightning.png", price=100,
            material="trails/electric", rgb={255,230,70}, width=16}
    }},
    {slot="death", name="Death effects", items={
        {id=11, name="Confetti", icon="icon16/rainbow.png", price=25},
        {id=12, name="Sparks", icon="icon16/lightning_go.png", price=50},
        {id=13, name="Bubbles", icon="icon16/water.png", price=75}
    }},
    {slot="hat", name="Accessories", items={
        {id=14, name="Traffic Cone", icon="icon16/error.png", price=40,
            model="models/props_junk/trafficcone001a.mdl", scale=0.55, height=14},
        {id=15, name="Watermelon", icon="icon16/sport_tennis.png", price=60,
            model="models/props_junk/watermelon01.mdl", scale=0.66, height=10},
        {id=16, name="Box Hat", icon="icon16/box.png", price=80,
            model="models/props_junk/cardboard_box004a.mdl", scale=0.92, height=9.5}
    }},
    {slot="tag", name="Chat tags", items={
        {id=17, name="Decoy",      icon="icon16/tag_blue.png",   price=10,  rgb={115,205,255}},
        {id=18, name="Sleuth",     icon="icon16/tag_green.png",  price=25,  rgb={120,235,165}},
        {id=19, name="Mimic",      icon="icon16/tag_purple.png", price=40,  rgb={205,165,255}},
        {id=20, name="Trickster",  icon="icon16/tag_pink.png",   price=60,  rgb={255,155,205}},
        {id=21, name="Mastermind", icon="icon16/tag_yellow.png", price=100, rgb={255,220,110}}
    }}
}

shop.badges = shop.categories[1].items
-- Keep all slots in the catalog and wire format even while their category
-- is disabled. An equipped item can remain owned across feature changes.
local features = {trail="cosmetics", death="cosmetics", hat="cosmetics", tag="tags"}
function shop.CategoryEnabled(slot)
    local feature = features[slot]
    return not feature or GAMEMODE:FeatureEnabled(feature)
end

for _, category in ipairs(shop.categories) do
    for _, item in ipairs(category.items) do
        item.slot = category.slot
        shop.items[item.id] = item
    end
end
