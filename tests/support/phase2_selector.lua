-- Exercise the real catalog, menu and offer protocol on the disposable LAN pair.
local t = PH2
if not t then return end

if SERVER then
    local model, remaining
    t.Case("selector", function(pl)
        local ready, reason = GAMEMODE:CanUseSelector(pl)
        t.Check(ready, reason or "Living Prop ready for the selector")
        local catalog = GAMEMODE:BuildSelectorCatalog()
        model = nil
        for _, item in ipairs(catalog) do
            if item.health <= 15 and item.model ~= pl.ph_prop:GetModel():lower() then
                model = item.model
                break
            end
        end
        t.Check(model ~= nil, "Small disguise available in the live catalog")
        remaining = GAMEMODE:SelectorUsesLeft(pl)
        t.Log(("Selector catalog %d entries, choosing %s"):format(#catalog, model))
        t.Send("selectorStart", {model=model})
    end)
    t.On("selectorEcho", function(data) t.Send("selectorReply", data) end)
    t.On("selectorChosen", function(_, pl)
        t.Check(IsValid(pl.ph_prop) and pl.ph_prop:GetModel():lower() == model,
            "Server applied the selected model")
        t.Check(not pl.PHSelectorOffer and GAMEMODE:SelectorUsesLeft(pl) == remaining - 1,
            "Server consumed the offer and charged one change")
        t.Done()
    end)
    return
end

-- Budget a half-second for networked openings (including first card layout)
-- and 150 ms for local interactions. Include the action itself in each sample.
local function measure(label, budget, action, test, complete)
    local start = SysTime()
    action()
    local function poll()
        local result = test()
        local ms = (SysTime() - start) * 1000
        if ms > budget then
            return t.Fail(("Selector %s exceeded %d ms (%.1f ms)"):format(label, budget, ms))
        end
        if result then
            t.Log(("Selector %s in %.1f ms"):format(label, ms))
            complete(result)
        else
            t.After(0.01, poll)
        end
    end
    t.After(0.01, poll)
end

local function window(details)
    for _, panel in ipairs(vgui.GetWorldPanel():GetChildren()) do
        if panel:IsVisible() and IsValid(panel.scrollBar) then
            if details and IsValid(panel.lblTitle) and panel.lblTitle:GetText() == "Prop details" then
                return panel
            elseif not details and IsValid(panel.grid) and IsValid(panel.search) then
                return panel
            end
        end
    end
end

-- Supply drag offsets instead of moving the user's desktop cursor. DFrame
-- still computes positions, carries the linked window and handles release.
local function drag(frame, x, y)
    frame.Dragging = {math.Clamp(gui.MouseX(), 1, ScrW()-1)-x, math.Clamp(gui.MouseY(), 1, ScrH()-1)-y}
    frame:Think()
    frame:OnMouseReleased(MOUSE_LEFT)
end

local function shortcut()
    -- Inject a key edge for one selector input tick, preserving Derma focus.
    local code = GAMEMODE.PHKeys.Code("selector")
    local down = input.IsKeyDown
    input.IsKeyDown = function(key) return key == code end
    local ok, err = pcall(hook.GetTable().Think.PH_SelectorKey)
    input.IsKeyDown = down
    GAMEMODE.PHKeys.Sync("selector")
    if not ok then error(err) end
end

local model, firstID
local function choose(card)
    t.Check(card.data.id ~= firstID, "Reopening assigned a fresh offer ID")
    measure("close after choice", 150, function() card:DoClick() end, function() return not window() end, function()
        t.Send("selectorChosen", {})
    end)
end

local function inspect(frame, card, reopen)
    local search = frame.search
    firstID = card.data.id
    card:DoRightClick()
    local details = window(true)
    t.Check(IsValid(details), "Right-click opened details")
    details:RequestFocus()
    local width = frame:GetWide()
    drag(details, 24 + width + 10, 24)
    t.Check(frame.link == details and details.link == frame and details:GetX() == 24 + width,
        "Details snapped across a 10 px gap")
    drag(frame, 48, 48)
    t.Check(details:GetX() == 48 + width and details:GetY() == 48 and frame.link == details,
        "Dragging the selector carried the linked details panel")
    t.After(0.25, function()
        t.Shot("selector-linked")
        t.After(0.45, function()
            t.Check(vgui.GetKeyboardFocus() ~= search, "Switching to details released search focus")
            measure("shortcut closed both windows outside search", 150, shortcut, function()
                return not window() and not window(true) and vgui.GetKeyboardFocus() ~= search
            end, reopen)
        end)
    end)
end

local function open()
    measure(firstID and "reopen" or "first open", 500, function()
        GAMEMODE:RequestPropSelector()
    end, function()
        local frame = window()
        if not frame then return end
        for _, card in ipairs(frame.grid:GetChildren()) do
            if card.data and card:IsVisible() then return frame end
        end
    end, function(frame)
        frame:SetWide(math.min(frame:GetWide(), ScrW() - 408))
        drag(frame, 17, 29)
        t.Check(frame:GetX() == 24 and frame:GetY() == 24, "Selector snapped to the 24 px grid")
        if frame.material:GetSelectedID() ~= 1 then frame.material:ChooseOptionID(1) end
        local search = frame.search
        measure("keyboard focus", 150, function() search:RequestFocus() end, function()
            return vgui.GetKeyboardFocus() == search
        end, function()
            measure("filtered card", 150, function()
                shortcut()
                search:SetText(model)
                search:OnChange()
            end, function()
                local found
                for _, card in ipairs(frame.grid:GetChildren()) do
                    if card.data and card:IsVisible() then
                        if card.data.model ~= model then return end
                        found = card
                    end
                end
                return found
            end, function(card)
                t.Check(window() == frame and vgui.GetKeyboardFocus() == search and search:GetText() == model,
                    "Typing the shortcut in search kept the selector and focus")
                if firstID then return choose(card) end
                inspect(frame, card, open)
            end)
        end)
    end)
end

local lag, sent, baseline
local samples = {}
local function ping(delayed)
    sent = SysTime()
    t.Send("selectorEcho", {delayed=delayed})
end
t.On("selectorReply", function(data)
    samples[#samples+1] = (SysTime()-sent)*1000
    if #samples < 3 then return ping(data.delayed) end
    table.sort(samples)
    local median = samples[2]
    samples = {}
    t.Log(("Selector median of 3 echoes %.1f ms, ping %d ms, net_fakelag %s"):format(
        median, LocalPlayer():Ping(), lag:GetString()))
    if data.delayed then
        -- Require an actual increase beyond normal tick jitter, even if the
        -- engine accepts the setting but the transport bypasses the delay.
        t.Check(lag:GetInt() == 40 and median >= baseline + 20, "40 ms simulated lag engaged")
        return open()
    end
    t.Check(lag:GetInt() == 0, "Baseline measured without simulated lag")
    baseline = median
    RunConsoleCommand("net_fakelag", "40")
    t.After(1, function() ping(true) end)
end)
t.On("selectorStart", function(data)
    model, firstID = data.model, nil
    lag = GetConVar("net_fakelag")
    t.Check(lag ~= nil, "Client supports net_fakelag")
    local original = lag:GetString()
    t.Cleanup(function()
        RunConsoleCommand("net_fakelag", original)
        local frame = window()
        if IsValid(frame) then frame:Close() end
    end)
    RunConsoleCommand("net_fakelag", "0")
    t.After(1, function() ping(false) end)
end)
