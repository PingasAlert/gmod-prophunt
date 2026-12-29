-- Only install on a disposable listen server with the default features enabled.
if game.GetMap() ~= "gm_construct" or file.Read("prop_hunt_tabs_test.txt", "DATA") ~= "run" then return end
if SERVER then
    if not game.IsDedicated() and GetConVar("sv_lan"):GetBool()
        and GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185 then
        AddCSLuaFile()
    end
    return
end

local function after(delay, fn)
    timer.Simple(delay, function()
        if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test"
            or not IsValid(LocalPlayer()) or not LocalPlayer():IsListenServerHost() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH78] FAIL " .. tostring(err)) end
    end)
end

local function inspect()
    local frame = GAMEMODE.PHMainMenu
    local tabs = frame.tabs
    local sheets = tabs:GetItems()
    local byName = {}
    for _, sheet in ipairs(sheets) do byName[sheet.Name] = sheet end
    local pages = {"How to play", "Server rules", "Roll the Dice", "Points Shop", "Moving Sprays",
        "Server settings", "Taunt access", "Player Model", "Controls"}
    assert(#sheets == #pages, "unexpected host tab count")

    local function visit(i)
        local name = pages[i]
        local sheet = assert(byName[name], "missing tab " .. name)
        tabs:SetActiveTab(sheet.Tab)
        if name == "Controls" then
            -- A 3D model can still draw while its parent panel fades out.
            assert(not frame.models:IsVisible(), "Player Model still visible on switch to Controls")
        end
        after(0.5, function()
            assert(frame:IsVisible() and tabs:GetActiveTab() == sheet.Tab, "inactive " .. name)
            for _, item in ipairs(sheets) do
                assert(item.Panel:IsVisible() == (item == sheet), "wrong visibility for " .. item.Name)
            end
            if name == "Player Model" then
                local preview = frame.models.preview
                assert(preview:IsVisible() and IsValid(preview:GetEntity()), "missing 3D preview")
            end
            print("[PH78] PASS " .. name)
            if i < #pages then return visit(i + 1) end
            frame:Close()
            print("[PH78] DONE")
        end)
    end
    visit(1)
end

hook.Add("InitPostEntity", "PH78Tabs", function()
    after(1.5, function() GAMEMODE.PHMainMenu.teams:DoClick() end)
    after(2.2, function() GAMEMODE.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    after(7, function() GAMEMODE:ShowHelp() end)
    after(7.5, inspect)
end)
