-- Disposable gm_construct client only. See the 7.4 checks in docs/phase7.md.
if (SERVER and game.IsDedicated()) or game.GetMap() ~= "gm_construct"
    or file.Read("prop_hunt_render_test.txt", "DATA") ~= "run" then return end
if SERVER then AddCSLuaFile() end

local function isolated()
    if engine.ActiveGamemode() ~= "prop_hunt" or GetHostName() ~= "PH-Client-Test" then return false end
    if CLIENT then return IsValid(LocalPlayer()) and LocalPlayer():IsListenServerHost() end
    return GetConVar("ip"):GetString() == "127.0.0.1" and GetConVar("hostport"):GetInt() == 27185
        and GetConVar("sv_lan"):GetBool() and #player.GetHumans() == 1
end

local function at(delay, fn)
    timer.Simple(delay, function()
        if not isolated() then return end
        local ok, err = pcall(fn)
        if not ok then print("[PH74] FAIL " .. tostring(err)) end
    end)
end

if SERVER then
    concommand.Add("ph74_sample_trail", function(pl)
        if not isolated() or not pl:IsListenServerHost() or pl:Team() ~= TEAM_PROPS then return end
        -- Exercise the real client draw hook without changing saved gear or GPoints.
        if pl:GetNWInt("PH_ShopTrail", 0) ~= 0 then return end
        pl:SetNWInt("PH_ShopTrail", 8)
        at(0.5, function() pl:SetVelocity(Vector(150, 0, 160)) end)
        at(2.5, function() pl:SetNWInt("PH_ShopTrail", 0) end)
    end)
    return
end

local function check(ok, label)
    assert(ok, label)
    print("[PH74] PASS " .. label)
end

local function centered(layout, bar)
    if math.abs(bar.x * 2 + bar:GetWide() - layout:GetWide()) > 1
        or bar.y + bar:GetTall() ~= layout:GetTall() then return false end
    local x = bar:GetSpacing()
    for _, item in ipairs(bar:GetItems()) do
        if item.x ~= x or math.abs(item.y * 2 + item:GetTall() - bar:GetTall()) > 1 then return false end
        x = x + item:GetWide() + bar:GetSpacing()
    end
    return x == bar:GetWide()
end

hook.Add("InitPostEntity", "PH74", function()
    if not isolated() then return end
    local gm, pl = GAMEMODE, LocalPlayer()
    local layout, bar, round, timerLabel, getRound, getTime
    local frames, layouts, writes, beams = 0, 0, 0, 0
    local refresh, lastFrame
    local refreshes, hudFrames = 0, 0
    local startBeam, perform
    local setters = {}
    at(1.5, function() gm.PHMainMenu.teams:DoClick() end)
    at(2.2, function() gm.PHTeamPicker.choices[TEAM_PROPS].button:DoClick() end)
    at(5, function()
        check(pl:Alive() and pl:Team() == TEAM_PROPS and GetGlobalBool("InRound")
            and gm:FeatureEnabled("cosmetics") and pl:GetNWInt("PH_ShopTrail", 0) == 0, "unequipped Prop")
        layout = g_FrettaHUD
        bar = layout.Items[1]
        local labels = bar:GetItems()
        round, timerLabel = labels[2], labels[3]
        check(labels[1]:GetText() == team.GetName(TEAM_PROPS) and centered(layout, bar), "team and bar position")
        getRound, getTime = round:GetValueFunction(), timerLabel:GetValueFunction()
        refresh = gm.RefreshHUD
        gm.RefreshHUD = function(self, ...)
            local frame = FrameNumber()
            if lastFrame ~= frame then
                lastFrame = frame
                hudFrames = hudFrames + 1
            end
            refreshes = refreshes + 1
            return refresh(self, ...)
        end
        perform = layout.PerformLayout
        layout.PerformLayout = function(self, ...)
            layouts = layouts + 1
            return perform(self, ...)
        end
        for _, label in ipairs(labels) do
            setters[label] = label.SetText
            label.SetText = function(self, ...)
                writes = writes + 1
                return setters[self](self, ...)
            end
        end
        hook.Add("PostRender", "PH74", function() frames = frames + 1 end)
        startBeam = render.StartBeam
        render.StartBeam = function(...)
            beams = beams + 1
            return startBeam(...)
        end
    end)
    at(7.5, function()
        hook.Remove("PostRender", "PH74")
        gm.RefreshHUD = refresh
        print(("[PH74] refreshes=%d hudFrames=%d"):format(refreshes, hudFrames))
        layout.PerformLayout = perform
        for label, setter in pairs(setters) do label.SetText = setter end
        print(("[PH74] %dx%d frames=%d layouts=%d textWrites=%d bar=%dx%d"):format(
            ScrW(), ScrH(), frames, layouts, writes, bar:GetWide(), bar:GetTall()))
        check(frames > 0 and layout == g_FrettaHUD and centered(layout, bar) and beams == 0, "stable idle HUD and no trail")
        RunConsoleCommand("ph74_sample_trail")
        round:SetValueFunction(function() return 9 end)
        timerLabel:SetValueFunction(function() return CurTime() + 60.5 end)
    end)
    local width, preview
    at(8.5, function()
        check(round:GetText() == "9" and timerLabel:GetText() == "01:00" and centered(layout, bar), "single-digit round")
        width = bar:GetWide()
        round:SetValueFunction(function() return 10 end)
        timerLabel:SetValueFunction(function() return CurTime() + 59.5 end)
    end)
    at(9.5, function()
        check(round:GetText() == "10" and timerLabel:GetText() == "00:59"
            and bar:GetWide() > width and centered(layout, bar), "round widened and timer rolled over")
        check(pl:GetNWInt("PH_ShopTrail", 0) == 8 and beams > 0, "moving Prop drew a trail")
        timerLabel:SetValueFunction(function() return -1 end)
        preview = gm:CreateShopWearablePreview(layout, function() return true end)
        preview:SetSize(200, 200)
        preview:SetItem(gm.PHShop.items[14])
    end)
    at(10.8, function()
        check(timerLabel:GetText() == "00:59", "paused countdown")
        beams = 0
        round:SetValueFunction(getRound)
        timerLabel:SetValueFunction(getTime)
    end)
    at(11.6, function()
        render.StartBeam = startBeam
        check(pl:GetNWInt("PH_ShopTrail", 0) == 0 and beams == 0, "unequipping stopped the trail")
        local head, hat = preview.head, preview.hat
        check(head and IsValid(hat) and math.abs(hat:GetPos().z - head.z - preview.item.height) < 0.01,
            "shop hat anchored to the preview head")
        preview:Remove()
        check(round:GetText() == tostring(GetGlobalInt("RoundNumber")) and centered(layout, bar), "live HUD restored")
        print("[PH74] DONE")
    end)
end)
