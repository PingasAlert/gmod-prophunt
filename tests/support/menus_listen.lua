-- Disposable listen server only. See docs/phase7.md. Never changes maps.
if (SERVER and game.IsDedicated()) or game.GetMap() ~= "gm_construct"
    or file.Read("prop_hunt_menus_test.txt", "DATA") ~= "run" then return end
if SERVER then AddCSLuaFile() end

local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test" then return false end
    if CLIENT then return IsValid(LocalPlayer()) and LocalPlayer():IsListenServerHost() end
    return GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 1
end

local function check(ok, label)
    assert(ok, label)
    print("[PH75] PASS " .. label)
end

local function at(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH75] FAIL " .. tostring(err)) end
    end)
end

local can = "models/props_junk/popcan01a.mdl"
if SERVER then
    hook.Add("PlayerSpawn", "PH75", function(pl)
        if not isolated() or not pl:IsListenServerHost() or pl:Team() ~= TEAM_PROPS then return end
        hook.Remove("PlayerSpawn", "PH75")
        pl.PHLastSelectorID = 65534
        local builds = 0
        function GAMEMODE:BuildSelectorCatalog()
            builds = builds + 1
            return {
                {name=builds > 2 and "Changed" or "Can", model=can, weight="1 kg", material="Metal", lore="Can", health=1},
                {name="Drum", model="models/props_c17/oildrum001.mdl", weight="10 kg", material="Metal", lore="Drum", health=40}
            }
        end
    end)
    concommand.Add("ph75_test_ballot", function(pl)
        if not isolated() or not IsValid(pl) or not pl:IsListenServerHost() then return end
        at(0, function()
            local gm = GAMEMODE
            check(pl.ph_prop:GetModel():lower() == can and gm:SelectorUsesLeft(pl) == 4,
                "server applied the reused choice once")
            check(pl.PHCompactBallot, "client negotiated compact ballots")
            assert(gm:PHStartBallot({"gm_construct", "gm_flatgrass"}, 3, function() end))
        end)
    end)
    return
end

local function selector(id, name)
    for _, frame in ipairs(vgui.GetWorldPanel():GetChildren()) do
        if IsValid(frame.grid) and frame:IsVisible() then
            frame.grid:Think()
            for _, card in ipairs(frame.grid:GetChildren()) do
                if card.data and card.data.model == can then
                    assert(card.data.id == id and card.data.name == name, "wrong offer")
                    return frame, card
                end
            end
        end
    end
    error("missing selector")
end

hook.Add("InitPostEntity", "PH75", function()
    if not isolated() then return end
    local gm, bits = GAMEMODE, {}
    for _, name in ipairs({"ph_selectoropen", "ph_selectorreuse", "ph_mapvotestate", "ph_mapvotetally"}) do
        local receiver = assert(net.Receivers[name])
        net.Receive(name, function(length, ...)
            bits[name] = length
            return receiver(length, ...)
        end)
    end
    at(1.5, function() gm.PHMainMenu.teams:DoClick() end)
    at(2.2, function() gm.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    at(5, function() gm:RequestPropSelector() end)
    at(6, function()
        selector(65535, "Can"):Close()
        check(bits.ph_selectoropen > 24, "full offer at ID rollover")
        bits.ph_selectoropen = nil
        gm:RequestPropSelector()
    end)
    at(7, function()
        local _, card = selector(2, "Can")
        check(bits.ph_selectorreuse == 24 and not bits.ph_selectoropen, "fresh IDs from 24-bit reuse")
        card:DoClick()
    end)
    at(8, function() gm:RequestPropSelector() end)
    at(9, function()
        selector(4, "Changed"):Close()
        check(bits.ph_selectoropen and bits.ph_selectoropen > 24, "changed catalog sent in full")
        RunConsoleCommand("ph75_test_ballot")
    end)
    at(10, function()
        local frame = gm.PHMapVote
        check(bits.ph_mapvotestate and frame:IsVisible() and #frame.maps == 2, "full ballot opened")
        bits.ph_mapvotestate = nil
        frame.rows[2]:DoClick()
        frame.dismiss:DoClick()
    end)
    at(11, function()
        local frame = gm.PHMapVote
        check(not frame:IsVisible() and frame.choice == 2 and frame.rows[2].count:GetText() == "1 vote"
            and bits.ph_mapvotetally == 80 and not bits.ph_mapvotestate, "compact tally kept ballot minimized")
    end)
    at(13, function()
        check(bits.ph_mapvotestate and gm.PHMapVote:IsVisible() and gm.PHMapVote.winner == 2, "full winner reveal")
        print("[PH75] DONE")
    end)
end)
