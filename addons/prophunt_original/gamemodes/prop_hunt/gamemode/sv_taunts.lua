-- Manual playback for the project's custom Taunt Menu. Only the server
-- selects the actual sound path and the player who emits it.
local catalog = include("sv_taunt_catalog.lua")
-- Preferences use stable filenames, never the transient menu row number.
GM.PHTauntFiles = {}
for _, sound in ipairs(catalog) do
    GM.PHTauntFiles[sound.path:sub(#"phe_taunts/" + 1):lower()] = true
end
local access = include("sv_taunt_access.lua")(catalog)
local installAutoTaunts = include("sv_auto_taunts.lua")
local manualPlayed = installAutoTaunts(access)

util.AddNetworkString("PH_TauntOpen")
util.AddNetworkString("PH_TauntList")
util.AddNetworkString("PH_TauntReuse")
util.AddNetworkString("PH_TauntPlay")
util.AddNetworkString("PH_TauntWait")

local function eligible(pl)
    if not GAMEMODE:FeatureEnabled("taunts") then return false, "Custom taunts are disabled." end
    if not GAMEMODE:InRound() or not pl:Alive() or pl:IsObserver()
        or (pl:Team() ~= TEAM_PROPS and pl:Team() ~= TEAM_HUNTERS) then
        return false, "Only living Props and Hunters can use taunts during a round."
    end
    return true
end

local function remaining(pl)
    return math.max(0, (pl.PHNextTaunt or 0) - CurTime())
end

function GM:OpenTauntMenu(pl, cachedToken)
    if not IsValid(pl) or not pl:IsPlayer() or CurTime() < (pl.PHNextTauntOpen or 0) then return end
    pl.PHNextTauntOpen = CurTime() + 0.6
    local allowed, reason = eligible(pl)
    if not allowed then pl:ChatPrint(reason) return end

    -- Bind choices to this menu, life, round and version of the sound list.
    local token = (pl.PHLastTauntToken or 0) % 65535 + 1
    pl.PHLastTauntToken = token
    local choices = access.manual(pl:Team())
    -- A client can only reuse the exact list from its own current offer.
    -- The server still issues a new token and computes the remaining cooldown.
    local prior = pl.PHTauntOffer
    local reuse = prior and prior.token == cachedToken and prior.team == pl:Team()
        and prior.round == self.PHRoundGeneration and prior.catalog == choices
    pl.PHTauntOffer = {token=token, team=pl:Team(), round=self.PHRoundGeneration, catalog=choices}
    net.Start(reuse and "PH_TauntReuse" or "PH_TauntList")
    net.WriteUInt(token, 16)
    net.WriteFloat(remaining(pl))
    if not reuse then
        net.WriteUInt(#choices, 10)
        for _, sound in ipairs(choices) do
            net.WriteString(sound.path)
            net.WriteUInt(math.floor(sound.duration * 10 + 0.5), 16)
        end
    end
    net.Send(pl)
end

net.Receive("PH_TauntOpen", function(bits, pl)
    if bits ~= 0 and bits ~= 16 then return end
    GAMEMODE:OpenTauntMenu(pl, bits == 16 and net.ReadUInt(16) or nil)
end)
concommand.Add("ph_tauntmenu", function(pl) GAMEMODE:OpenTauntMenu(pl) end)
hook.Add("PlayerSay", "PH_TauntMenu", function(pl, text)
    if text:lower():Trim() ~= "!tauntmenu" then return end
    GAMEMODE:OpenTauntMenu(pl)
    return ""
end)

net.Receive("PH_TauntPlay", function(bits, pl)
    if bits ~= 34 or not IsValid(pl) or not eligible(pl) then return end
    local offer = pl.PHTauntOffer
    if not offer or offer.catalog ~= access.manual(pl:Team()) or offer.team ~= pl:Team()
        or offer.round ~= GAMEMODE.PHRoundGeneration or offer.token ~= net.ReadUInt(16) then return end
    local sound = offer.catalog[net.ReadUInt(10)]
    if not sound then return end
    local pitch = math.Clamp(net.ReadUInt(8), 50, 255)
    local now = CurTime()
    if remaining(pl) == 0 then
        pl.PHNextTaunt = now + TAUNT_DELAY
        pl:EmitSound(sound.path, 100, pitch, 1, CHAN_AUTO)
        manualPlayed(pl)
    else
        -- Bound replies to repeated requests without delaying a ready taunt.
        if now < (pl.PHNextTauntReply or 0) then return end
        pl.PHNextTauntReply = now + 0.25
    end
    net.Start("PH_TauntWait")
    net.WriteUInt(offer.token, 16)
    net.WriteFloat(remaining(pl))
    net.Send(pl)
end)

local function invalidate(pl)
    pl.PHTauntOffer = nil
end
hook.Add("PlayerSpawn", "PH_TauntMenu", invalidate)
hook.Add("PostPlayerDeath", "PH_TauntMenu", invalidate)
hook.Add("OnPlayerChangedTeam", "PH_TauntMenu", invalidate)
hook.Add("PHFeatureChanged", "PH_TauntMenu", function(key, enabled)
    if key ~= "taunts" or enabled then return end
    for _, pl in ipairs(player.GetAll()) do invalidate(pl) end
end)

-- Keep the original optional admin command. The public chat shortcut above
-- is self-only and also works on servers without ULX.
local function registerULX()
    local args = ULib and ULib.cmds
    if not ulx or not ulx.command or ulx.tauntmenu or not args or not ULib.ACCESS_ADMIN then return end
    if not args.PlayerArg or not args.optional or not args.translatedCmds then return end
    local command = "ulx tauntmenu"
    if args.translatedCmds[command] then return end
    function ulx.tauntmenu(caller, target)
        GAMEMODE:OpenTauntMenu(target or caller)
    end
    local cmd = ulx.command("Taunts", command, ulx.tauntmenu)
    cmd:addParam{type=args.PlayerArg, args.optional}
    cmd:defaultAccess(ULib.ACCESS_ADMIN)
    cmd:help("Open the Taunt Menu for yourself or another player.")
end
hook.Add("Initialize", "PH_TauntMenu", registerULX)
hook.Add("ULXLoaded", "PH_TauntMenu", registerULX)
registerULX()
