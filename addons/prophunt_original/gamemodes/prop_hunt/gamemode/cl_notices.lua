local T, fontFor = GM.PHText, GM.PHFont
local languageCode = GM.PHLanguageCode

-- The built-in chat and legacy notification fonts can't display Devanagari.
-- Use a small stack of timed Derma labels for our Hindi notices only.
local feed
local function showHindi(text, seconds)
    if not IsValid(feed) then
        feed = vgui.Create("DNotify")
        feed:SetAlignment(1)
        feed:SetMouseInputEnabled(false)
        feed:SetKeyboardInputEnabled(false)
        hook.Add("PHLanguageChanged", "PH_ClearNotices", function()
            if IsValid(feed) then feed:Remove() end
            hook.Remove("PHLanguageChanged", "PH_ClearNotices")
        end)
    end
    local width = math.min(480, ScrW()-40)
    feed:SetPos(20, math.floor(ScrH() * 0.65) - 150)
    feed:SetSize(width, 150)
    local label = vgui.Create("DLabel", feed)
    local font = fontFor("DermaDefault")
    surface.SetFont(font)
    label:SetSize(math.min(width, surface.GetTextSize(text)+20), 26)
    label:SetFont(font)
    label:SetTextColor(color_white)
    label:SetContentAlignment(4)
    label:SetTextInset(6, 0)
    label:SetWrap(true)
    label:SetAutoStretchVertical(true)
    label:SetText(text)
    function label:Paint(w, h) draw.RoundedBox(3, 0, 0, w, h, Color(0, 0, 0, 185)) end
    function label:OnSizeChanged()
        if IsValid(feed) then feed:Shuffle() end
    end
    feed:AddItem(label, seconds)
end

function GM.PHChatNotice(...)
    if languageCode() ~= "hi" then return chat.AddText(...) end
    local parts = {}
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if type(part) == "string" then parts[#parts+1] = part end
    end
    showHindi(table.concat(parts), 7)
end

function GM.PHSprayConfirmation()
    local text = T("picker.placed")
    if languageCode() == "hi" then return showHindi(text, 2) end
    notification.AddLegacy(text, NOTIFY_GENERIC, 2)
end

-- HUD_PRINTCENTER only works on the server. Draw the localized confirmation
-- for two seconds, replacing the previous one on rapid toggles.
local function rotationNotice(key)
    local untilTime = CurTime() + 2
    hook.Add("HUDPaint", "PH_RotationNotice", function()
        if CurTime() >= untilTime or not LocalPlayer():Alive() then
            hook.Remove("HUDPaint", "PH_RotationNotice")
            return
        end
        draw.SimpleTextOutlined(T(key), fontFor("Trebuchet24"), ScrW()/2, ScrH()/2,
            color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
    end)
end

net.Receive("PH_Notice", function()
    local key, count = net.ReadString(), net.ReadUInt(2)
    if key == "notices.locked" or key == "notices.unlocked" then
        rotationNotice(key)
        return
    end
    local args = {}
    for i = 1, count do args[i] = net.ReadString() end
    if key:match("^notices%.rolled") and args[1] and args[1]:match("^rolls%.name%.%d+$") then
        args[1] = T(args[1])
        if key == "notices.rolled" then args[3] = T(args[3]) end
    end
    GAMEMODE.PHChatNotice(color_white, T(key, unpack(args)))
end)

-- Fretta already transmits both team IDs. Split the translated template
-- before inserting any names so each can keep its team color in any order.
function GM:TeamChangeNotification(ply, oldTeam, newTeam)
    if not IsValid(ply) then return end
    local format = T(newTeam == TEAM_SPECTATOR and "notices.spectating" or "notices.joined")
    local line, pos = {}, 1
    local function append(color, text)
        line[#line+1] = color
        line[#line+1] = text
    end
    for start, index, stop in format:gmatch("(){([12])}()") do
        if start > pos then append(color_white, format:sub(pos, start-1)) end
        if index == "1" then append(team.GetColor(oldTeam), ply:Nick())
        else append(team.GetColor(newTeam), self.PHTeamName(newTeam)) end
        pos = stop
    end
    if pos <= #format then append(color_white, format:sub(pos)) end
    self.PHChatNotice(unpack(line))
    chat.PlaySound("buttons/button15.wav")
end
