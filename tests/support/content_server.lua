-- Run only on a disposable, clean loopback server with ULX/ULib, the marker
-- below and a test image at materials/prop_hunt/sprays/extras/test.png.
if not SERVER or not game.IsDedicated() then return end
local function isolated()
    return engine.ActiveGamemode() == "prop_hunt" and GetHostName() == "PH-Content-Test"
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27196
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 0
        and file.Read("prop_hunt_content_test.txt","DATA") == "run"
end
local function check(ok, label)
    assert(ok, label)
    print("[PHContent] PASS " .. label)
end
local function later(fn)
    timer.Simple(1,function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PHContent] FAIL " .. tostring(err)) end
    end)
end
local function command(pl, ...)
    local cmd, name, args = ULib.cmds.getCommandTableAndArgv("ulx", {"phcontent", ...}, true)
    assert(name == "ulx phcontent", "missing ULX command")
    ULib.cmds.execute(cmd, pl, name, args)
end
local function verify()
    local g = GAMEMODE
    check(#g.PHShop.ordered == 159 and g.PHShop.items[100].name == "Test Chief"
        and g.PHShop.items[180].rgb[2] == 50, "all five custom types")
    check(#g.PHDice.effects == 38 and g.PHDice.Disabled["Quick Lap"]
        and not g.PHDice.Disabled["Slow Lap"], "individual custom roll disabled")
    local catalog = g.PHSprays.Catalog
    check(catalog[#catalog].key == "custom/extras/test.png" and catalog[#catalog].disabled,
        "custom spray hidden by key")
    check(g.PHShop.disabled[100] and g.PHShop.disabled[1] and g.PHShop.refundSerial == 1
        and g.PHShop.refunds[100].price == 25 and not g.PHShop.refunds[1], "separate keep and refund policies")
end
local function run()
    if game.GetMap() == "gm_flatgrass" then
        verify()
        print("[PHContent] DONE")
        return
    end
    assert(game.GetMap() == "gm_construct" and not file.Exists("prop_hunt/content.json","DATA"),"expected clean server")
    local bot = player.CreateNextBot("Content test")
    later(function()
        local g = GAMEMODE
        local c, shop = g.PHContent, g.PHShop
        check(#shop.ordered == 154 and #g.PHDice.effects == 36,"default catalogs")
        command(bot,"badge","disable","1")
        check(not shop.disabled[1],"ordinary player denied")
        bot:SetUserGroup(ULib.ACCESS_SUPERADMIN,true)
        command(bot,"badge","disable","1")
        check(shop.disabled[1],"ULX disable")
        bot:SetUserGroup(ULib.ACCESS_ALL,true)
        command(bot,"badge","enable","1")
        check(shop.disabled[1],"recheck ULX access")
        assert(c.Command("badge","enable","1"))
        assert(c.Command("badge","remove","1"))
        assert(c.Command("badge","restore","1"))
        check(not shop.disabled[1],"restore")
        check(not c.Command("tag","add","17|15|Admin") and not c.Command("trail","add","1|40|Test")
            and not c.Command("spray","add","extras/missing.png"), "invalid additions rejected")
        command(NULL,"badge","add","1|25|Test Chief|icon16/star.png")
        check(shop.items[100] and shop.items[100].price == 25, "ULX add with spaces")
        assert(c.Command("trail","add","7|30|Test Beam|0,255,127|7|trails/laser"))
        assert(c.Command("death","add","11|35|Test Party|20,30,40"))
        assert(c.Command("hat","add","14|40|Test Cap"))
        assert(c.Command("tag","add","17|20|Test Tag|100,50,70"))
        assert(c.Command("rtd","add","both|speed|15|Quick Lap|Slow Lap"))
        assert(c.Command("rtd","disable","37"))
        assert(c.Command("spray","add","extras/test.png"))
        assert(c.Command("spray","disable",tostring(#g.PHSprays.Catalog)))
        check(not c.Command("rtd","refund","1"),"no refunds on rolls")
        assert(c.Command("badge","refund","100"))
        check(not c.Command("badge","refund","100"),"duplicate refund denied")
        RunConsoleCommand("ph_content","badge","remove","1")
        later(function()
            verify()
            check(file.Exists("prop_hunt/content_previous.json","DATA"),"backup created")
            RunConsoleCommand("changelevel","gm_flatgrass")
        end)
    end)
end
hook.Add("InitPostEntity","PH_ContentTest",function() later(run) end)
