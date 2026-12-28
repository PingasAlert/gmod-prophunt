-- Map selection belongs to Prop Hunt. Fretta still owns the round clock
-- and calls EndOfGame at the boundary between matches.
local enabled = GetConVar("fretta_voting_enabled")
local requests = GetConVar("fretta_voting_gamemode")
local fraction = GetConVar("fretta_votesneeded")
local grace = GetConVar("fretta_votegraceperiod")
local duration = GetConVar("fretta_votetime")

local function scanMaps()
    local pool, seen = {}, {}
    for _, filename in ipairs(file.Find("maps/*.bsp", "GAME")) do
        local name = filename:match("^([%w_%-]+)%.bsp$")
        local key = name and name:lower()
        if key and #key > 3 and #key <= 63 and not seen[key]
            and (key:match("^ph_") or key:match("^cs_") or key:match("^de_")) then
            seen[key] = true
            pool[#pool+1] = name
        end
    end
    table.sort(pool)
    return pool
end

-- Only send artwork for installed maps in the rotation. Clients without
-- a download can still use their local map icons or Workshop previews.
local registered = {}
local function registerPreview(name)
    local stem = "materials/prop_hunt/maps/" .. name:lower()
    for _, ext in ipairs({".png", ".jpg"}) do
        local path = stem .. ext
        if registered[path] then return end
        if file.Exists(path, "GAME") then
            resource.AddSingleFile(path)
            registered[path] = true
            return
        end
    end
end

local function refreshPool()
    local gm = GAMEMODE
    gm.PHMapPool = scanMaps()
    for _, name in ipairs(gm.PHMapPool) do registerPreview(name) end
    SetGlobalBool("PH_MapVoteAvailable", #gm.PHMapPool > 1)
end
hook.Add("InitPostEntity", "PH_MapRotation", refreshPool)
hook.Add("OnReloaded", "PH_MapRotation", refreshPool)

local function canRequest(gm)
    return not gm.IsEndOfGame and enabled:GetBool() and requests:GetBool()
        and gm.PHMapPool and #gm.PHMapPool > 1
end

local function needed()
    local humans = player.GetHumans()
    local required = math.max(1, math.ceil(#humans * math.Clamp(fraction:GetFloat(), 0, 1)))
    for _, pl in ipairs(humans) do
        if pl:GetNWBool("WantsVote", false) then required = required - 1 end
    end
    return required
end

function GM:VoteForChange(pl)
    if not IsValid(pl) or not pl:IsPlayer() or pl:IsBot() or not canRequest(self)
        or pl:GetNWBool("WantsVote", false) then return end
    pl:SetNWBool("WantsVote", true)
    local left = needed()
    local wait = math.ceil(grace:GetFloat() - CurTime())
    local message = pl:Nick() .. " requested a map vote. "
    if left > 0 then
        message = message .. left .. " more needed."
    elseif wait > 0 then
        message = message .. "Voting can start between rounds in " .. wait .. " seconds."
    else
        message = message .. "Voting will start between rounds."
    end
    PrintMessage(HUD_PRINTTALK, message)
end

concommand.Add("voteforchange", function(pl) GAMEMODE:VoteForChange(pl) end)

-- Recount at the boundary. Players may join or leave after a request.
function GM:HasReachedRoundLimit(number)
    return self.BaseClass.HasReachedRoundLimit(self, number)
        or (canRequest(self) and CurTime() >= grace:GetFloat() and needed() <= 0)
end

local function choices(pool)
    if #pool <= 12 then return pool end
    -- Keep replay available and sample the other slots without replacement.
    local selected, rest = {}, {}
    for _, name in ipairs(pool) do
        if name:lower() == game.GetMap():lower() then selected[1] = name
        else rest[#rest+1] = name end
    end
    while #selected < 12 do
        selected[#selected+1] = table.remove(rest, math.random(#rest))
    end
    table.sort(selected)
    return selected
end

local function fallback(pool)
    local current = game.GetMap():lower()
    for i, name in ipairs(pool) do
        if name:lower() == current then return pool[i+1] or pool[1] end
    end
    return pool[1] or game.GetMap()
end

local function changeMap(name)
    -- Recheck the mounted files at the point of use. Only ever pass a
    -- discovered map or the currently running level to the engine.
    local pool = scanMaps()
    for _, candidate in ipairs(pool) do
        if candidate == name then
            RunConsoleCommand("changelevel", candidate)
            return
        end
    end
    RunConsoleCommand("changelevel", fallback(pool))
end

function GM:EndOfGame(allowVote)
    if self.IsEndOfGame then return end
    self.IsEndOfGame = true
    SetGlobalBool("IsEndOfGame", true)
    refreshPool()
    local voting = allowVote and enabled:GetBool() and #self.PHMapPool > 1
    -- A request can lose quorum before the round boundary. Only announce
    -- the pending ballot once the match has actually ended.
    SetGlobalBool("PH_MapVotePending", voting and #player.GetHumans() > 0 or false)
    gamemode.Call("OnEndOfGame", voting)
    PrintMessage(HUD_PRINTTALK, voting and "Map voting starts shortly."
        or "Next map: " .. fallback(self.PHMapPool))

    timer.Create("PH_MapVoteStart", self.VotingDelay, 1, function()
        SetGlobalBool("PH_MapVotePending", false)
        -- Release the scoreboard that Fretta opens at the end of play.
        local humans = player.GetHumans()
        for _, pl in ipairs(humans) do pl:ConCommand("-showscores") end
        refreshPool()
        if not voting or not enabled:GetBool() or #self.PHMapPool < 2 or #humans == 0 then
            changeMap(fallback(self.PHMapPool))
            return
        end
        self:PHStartBallot(choices(self.PHMapPool), math.Clamp(duration:GetFloat(), 5, 120), function(name)
            timer.Create("PH_MapVoteChange", 5, 1, function() changeMap(name) end)
        end)
    end)
end
