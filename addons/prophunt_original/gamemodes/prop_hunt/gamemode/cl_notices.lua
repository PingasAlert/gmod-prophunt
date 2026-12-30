local T = GM.PHText

-- HUD_PRINTCENTER only works on the server. Draw the localized confirmation
-- for two seconds, replacing the previous one on rapid toggles.
local function rotationNotice(key)
    local untilTime = CurTime() + 2
    hook.Add("HUDPaint", "PH_RotationNotice", function()
        if CurTime() >= untilTime or not LocalPlayer():Alive() then
            hook.Remove("HUDPaint", "PH_RotationNotice")
            return
        end
        draw.SimpleTextOutlined(T(key), "Trebuchet24", ScrW()/2, ScrH()/2,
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
    chat.AddText(color_white, T(key, unpack(args)))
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
    chat.AddText(unpack(line))
    chat.PlaySound("buttons/button15.wav")
end
