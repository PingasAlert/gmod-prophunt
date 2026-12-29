-- Disposable listen server only. Use the Phase 6 client options with this
-- script in lua/autorun, hunter_listen.lua in lua/autorun/server and
-- data/prop_hunt_selector_test.txt set to run.
if (SERVER and game.IsDedicated()) or game.GetMap() ~= "gm_construct"
    or file.Read("prop_hunt_selector_test.txt", "DATA") ~= "run" then return end
if SERVER then AddCSLuaFile() end

local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test" then return false end
    if CLIENT then return IsValid(LocalPlayer()) and LocalPlayer():IsListenServerHost() end
    return GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 1
end

local function check(ok, label)
    assert(ok, label)
    print("[PH73] PASS " .. label)
end

local function at(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH73] FAIL " .. tostring(err)) end
    end)
end

local can = "models/props_junk/popcan01a.mdl"
if SERVER then
    -- Only the catalog is synthetic. Use real offer IDs, compression,
    -- validation, quota and model placement. Only one entry uses the can.
    local function catalog()
        local items = {}
        local drum, melon = "models/props_c17/oildrum001.mdl", "models/props_junk/watermelon01.mdl"
        local function add(name, material, hp, model)
            items[#items+1] = {name=name, material=material, health=hp, model=model, weight="1 kg", lore="Test"}
        end
        add("Map Prop: Apple", "Metal", 30, drum)
        add("Prop: APPLE", "Wood", 10, melon)
        add("Berry", "Metal", 20, drum)
        for i=300,1,-1 do
            add(("Crate %03d"):format(i), "Wood", 15, i == 219 and can or i % 2 == 0 and drum or melon)
        end
        return items
    end

    hook.Add("PlayerSpawn", "PH73", function(pl)
        if not isolated() or not pl:IsListenServerHost() or pl:Team() ~= TEAM_PROPS then return end
        at(1, function()
            if not IsValid(pl) or not GAMEMODE:HasLiveDisguise(pl) then return end
            local gm = setmetatable({BuildSelectorCatalog=catalog}, {__index=GAMEMODE})
            pl.PHLastSelectorID = 65534
            local payload = assert(gm:PrepareSelector(pl))
            local left = GAMEMODE:SelectorUsesLeft(pl)
            net.Start("PH_SelectorOpen")
            net.WriteUInt(left, 8)
            net.WriteUInt(#payload, 16)
            net.WriteData(payload, #payload)
            net.Send(pl)
            at(8, function()
                check(IsValid(pl.ph_prop) and pl.ph_prop:GetModel():lower() == can
                    and not pl.PHSelectorOffer and GAMEMODE:SelectorUsesLeft(pl) == left-1,
                    "server applied the filtered offer ID and consumed one change")
                print("[PH73] DONE")
            end)
        end)
    end)
    return
end

local function inspect(frame)
    local grid = frame.grid
    local function cards()
        grid:Think()
        local visible, count = {}, 0
        for _, card in ipairs(grid:GetChildren()) do
            if card.index then
                count = count + 1
                if card:IsVisible() then
                    visible[card.index] = card
                    local ent
                    for _, child in ipairs(card:GetChildren()) do
                        if child.ShowModel then ent = child:GetEntity() end
                    end
                    assert(IsValid(ent) and ent:GetModel():lower() == card.data.model, "stale preview")
                end
            end
        end
        return visible, count
    end
    local function search(text)
        frame.search:SetText(text)
        frame.search:OnChange()
    end
    local function order(...)
        local visible = cards()
        for i, id in ipairs({...}) do
            assert(visible[i] and visible[i].data.id == id, "expected ID " .. id .. " at " .. i)
        end
        return visible
    end
    frame.material:ChooseOptionID(1)
    frame.sort:ChooseOptionID(1)
    local top, count = cards()
    check(top[1] and top[1].data.id == 65535 and count > 0 and count < 60, "bounded initial preview pool")
    frame.scrollBar:SetScroll(3000)
    local deep, reused = cards()
    check(not deep[1] and top[1].index > 1 and top[1]:IsVisible() and reused == count,
        "deep scrolling reused previews and rebound the first slot")
    frame.sort:ChooseOptionID(2)
    order(1, 65535, 2, 302)
    check(frame.scrollBar:GetScroll() == 0, "sort resets scroll and breaks name ties by wrapped ID")
    frame.sort:ChooseOptionID(3)
    order(1, 302, 301)
    frame.sort:ChooseOptionID(4)
    order(65535, 2, 302)
    frame.sort:ChooseOptionID(1)
    check(order(65535, 1, 2, 3)[1] == top[1], "both HP orders and original catalog order")
    frame.material:ChooseOptionID(2) -- Metal
    check(not order(65535, 2)[3], "material filter hides unused cards")
    frame.material:ChooseOptionID(1)
    frame.sort:ChooseOptionID(2)
    search("  /POPCAN01A.  ")
    check(not order(84)[2], "case-insensitive literal model path")
    search("c")
    order(65535, 2, 302) -- The two drum paths also match "props_c17".
    for _, text in ipairs({"cr", "cra", "crat", "crate"}) do
        search(text)
        order(302, 301, 300)
    end
    -- Time the warm filter path separately from preview rendering and the
    -- assertions above. No extra offers, preference writes or prop changes.
    local samples, terms = {}, {"c", "cr", "cra", "crat", "crate"}
    for i = 1, 21 do
        search("")
        local start = SysTime()
        for _, text in ipairs(terms) do search(text) end
        samples[i] = (SysTime() - start) * 1000
    end
    table.sort(samples)
    print(("[PH73] Five search updates median=%.3f ms p95=%.3f ms"):format(samples[11], samples[20]))
    search("crate 219")
    local selected = order(84)
    check(not selected[2] and selected[1] == top[1], "filtered card retains original ID in a recycled slot")
    selected[1]:DoClick()
end

hook.Add("InitPostEntity", "PH73", function()
    if not isolated() then return end
    print("[PH73] START")
    at(1.5, function() GAMEMODE.PHMainMenu.teams:DoClick() end)
    at(2.2, function() GAMEMODE.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    at(6, function()
        for _, panel in ipairs(vgui.GetWorldPanel():GetChildren()) do
            if IsValid(panel.grid) and IsValid(panel.sort) then return inspect(panel) end
        end
        error("no selector window")
    end)
end)
