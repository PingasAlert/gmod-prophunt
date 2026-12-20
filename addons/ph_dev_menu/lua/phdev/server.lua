local D = PHDevMenu
local lan = GetConVar("sv_lan")
local tag = "[PH Dev] "
local function enabled()
    return lan and lan:GetBool() and D.original() and GAMEMODE.PHConfig ~= nil
end

-- State messages contain two positional arrays. Use new channels whenever
-- their layout changes so old clients cannot misread the second array.
for _, name in ipairs({"Open4", "Apply", "Clock", "Result4", "Close"}) do
    util.AddNetworkString("PHDev." .. name)
end

-- Grants belong to player objects, never to a slot, Steam ID or permanent ULX role.
D.grants = D.grants or {}
local cooldown = {}
function D.allowed(ply)
    return enabled() and IsValid(ply) and ply:IsPlayer() and not ply:IsBot()
        and (ply:IsSuperAdmin() or ply:IsListenServerHost() or D.grants[ply] == true)
end

hook.Add("PlayerDisconnected", "PHDev.Clear", function(ply)
    D.grants[ply], cooldown[ply] = nil, nil
end)

local function state()
    return GAMEMODE.PHConfig
end

function D.apply(values, version)
    if not enabled() then return false, "LAN testing is unavailable." end
    return state().apply(values, version)
end

function D.clock(number, add)
    if not enabled() or not GAMEMODE:InRound() or number ~= GetGlobalInt("RoundNumber", 0)
        or not timer.Exists("RoundEndTimer") then return false, "No active round." end
    local now = CurTime()
    local ends = GetGlobalFloat("RoundEndTime", 0)
    local delta = add and 30 or -30
    local revisedEnd = ends + delta
    local remaining = revisedEnd - now
    if ends <= now or remaining < 5 or remaining > 3600
        or revisedEnd < GetGlobalFloat("RoundStartTime", now) + HUNTER_BLINDLOCK_TIME + 5 then
        return false, "Keep 5 seconds to hunt and under 1 hour left."
    end
    if not GAMEMODE:AddRoundTime(delta) then return false, "Could not update the round clock." end
    return true, add and "Added 30 seconds." or "Removed 30 seconds."
end

local function ready(ply)
    local s = state()
    if #D.fields ~= D.stateFieldCount or not D.valid(s.values) or not D.valid(s.initial) then
        ply:ChatPrint(tag .. "Settings are updating. Reopen the menu in a moment.")
        return false
    end
    return true
end

local function sendState(ply, message, note)
    local s = state()
    net.Start("PHDev." .. message)
    net.WriteUInt(s.version, 32)
    D.write(s.values)
    D.write(s.initial)
    net.WriteString(note or "")
    net.Send(ply)
end

local function open(ply)
    if not IsValid(ply) then
        print(tag .. "Use phdev_grant to list connected players.")
    elseif D.allowed(ply) then
        if ready(ply) then sendState(ply, "Open4") end
    elseif enabled() then
        ply:ChatPrint(tag .. "Ask the host to run phdev_grant " .. ply:UserID() .. " in the server console.")
    else
        ply:ChatPrint(tag .. "Requires the original Prop Hunt on LAN.")
    end
end

concommand.Add("phdev", open)
hook.Add("PlayerSay", "PHDev.Open", function(ply, text)
    if enabled() and string.Trim(string.lower(text)) == "!phdev" then
        open(ply)
        return ""
    end
end)

local function access(ply, command, args)
    if IsValid(ply) then return end -- dedicated server console only
    if not enabled() then print(tag .. "Requires the original Prop Hunt on LAN.") return end
    local id = tonumber(args[1])
    if not id then print(tag .. command .. " <user ID>") end
    for _, target in ipairs(player.GetHumans()) do
        if not id then
            print(tag .. target:UserID() .. "  " .. target:Nick())
        elseif target:UserID() == id then
            if command == "phdev_grant" then
                D.grants[target] = true
                open(target)
                target:ChatPrint(tag .. "Type !phdev to reopen your menu.")
            else
                D.grants[target] = nil
                net.Start("PHDev.Close")
                net.Send(target)
            end
            print(tag .. command .. " " .. id)
            return
        end
    end
    if id then print(tag .. "No matching player.") end
end
concommand.Add("phdev_grant", access)
concommand.Add("phdev_revoke", access)

local function accept(ply, action)
    if not D.allowed(ply) then return false end
    cooldown[ply] = cooldown[ply] or {}
    if (cooldown[ply][action] or 0) > RealTime() then return false end
    cooldown[ply][action] = RealTime() + 0.15
    return true
end

net.Receive("PHDev.Apply", function(bits, ply)
    if bits ~= 32 + 16 * #D.fields or not accept(ply, "settings") or not ready(ply) then return end
    local version = net.ReadUInt(32)
    local ok, note = D.apply(D.read(), version)
    if ok then print(tag .. "User " .. ply:UserID() .. " applied settings " .. state().version) end
    sendState(ply, "Result4", note)
end)

net.Receive("PHDev.Clock", function(bits, ply)
    if bits ~= 17 or not accept(ply, "clock") then return end
    local number = net.ReadUInt(16)
    local ok, note = D.clock(number, net.ReadBool())
    ply:ChatPrint(tag .. note)
    if ok then print(tag .. "User " .. ply:UserID() .. " " .. note) end
end)
