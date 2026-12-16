
/*---------------------------------------------------------
   Name: gamemode:GetValidSpectatorModes( Player ply )
   Desc: Gets a table of the allowed spectator modes (OBS_MODE_INEYE, etc)
		 Player is the player object of the spectator
---------------------------------------------------------*/
function GM:GetValidSpectatorModes( ply )

	// Note: Override this and return valid modes per player/team

	return GAMEMODE.ValidSpectatorModes

end

/*---------------------------------------------------------
   Name: gamemode:GetValidSpectatorEntityNames( Player ply )
   Desc: Returns a table of entities that can be spectated (player etc)
---------------------------------------------------------*/
function GM:GetValidSpectatorEntityNames( ply )

	// Note: Override this and return valid entity names per player/team

	return GAMEMODE.ValidSpectatorEntities

end

/*---------------------------------------------------------
   Name: gamemode:IsValidSpectator( Player ply )
   Desc: Is our player spectating - and valid?
---------------------------------------------------------*/
function GM:IsValidSpectator( pl )
	return IsValid(pl) and pl:IsObserver() and pl:Team() ~= TEAM_CONNECTING
		and pl:Team() ~= TEAM_UNASSIGNED
end

function GM:IsValidSpectatorTarget( pl, ent )
	if not IsValid(ent) or ent == pl then return false end
	if not table.HasValue(self:GetValidSpectatorEntityNames(pl), ent:GetClass()) then return false end
	if not ent:IsPlayer() then return true end
	if not ent:Alive() or ent:IsObserver() then return false end
	local id = ent:Team()
	if id == TEAM_SPECTATOR or id == TEAM_UNASSIGNED or id == TEAM_CONNECTING then return false end
	return pl:Team() == TEAM_SPECTATOR or not self.CanOnlySpectateOwnTeam or pl:Team() == id
end

-- Filter once before cycling. Random retries can miss the only living teammate.
function GM:GetSpectatorTargets( pl )
	local targets = {}
	for _, class in ipairs(self:GetValidSpectatorEntityNames(pl)) do
		for _, ent in ipairs(ents.FindByClass(class)) do
			if self:IsValidSpectatorTarget(pl, ent) then targets[#targets+1] = ent end
		end
	end
	return targets
end

function GM:FindRandomSpectatorTarget( pl )
	local targets = self:GetSpectatorTargets(pl)
	if #targets > 0 then return table.Random(targets) end
end

local function cycleTarget(targets, current, step)
	if #targets == 0 then return end
	for i, ent in ipairs(targets) do
		if ent == current then return targets[(i - 1 + step) % #targets + 1] end
	end
	return targets[step == 1 and 1 or #targets]
end

function GM:FindNextSpectatorTarget( pl, ent )
	return cycleTarget(self:GetSpectatorTargets(pl), ent, 1)
end

function GM:FindPrevSpectatorTarget( pl, ent )
	return cycleTarget(self:GetSpectatorTargets(pl), ent, -1)
end

local function followsPlayer(mode)
	return mode == OBS_MODE_IN_EYE or mode == OBS_MODE_CHASE
end

function GM:ChangeObserverMode( pl, mode, target )
	local modes = self:GetValidSpectatorModes(pl)
	if not table.HasValue(modes, mode) then mode = modes[1] end
	if followsPlayer(mode) then
		target = target or pl:GetObserverTarget()
		if not self:IsValidSpectatorTarget(pl, target) then
			target = self:FindRandomSpectatorTarget(pl)
		end
		if not target then
			-- Keep the preferred follow mode for the next time a target exists.
			pl:Spectate(table.HasValue(modes, OBS_MODE_ROAMING) and OBS_MODE_ROAMING or OBS_MODE_FIXED)
			pl:SpectateEntity(NULL)
			return
		end
	end
	if not pl:IsBot() and pl:GetInfoNum("cl_spec_mode", 0) ~= mode then
		pl:ConCommand("cl_spec_mode " .. mode)
	end
	pl:Spectate(mode)
	pl:SpectateEntity(followsPlayer(mode) and target or NULL)
end

function GM:StartEntitySpectate( pl, target )
	local mode = pl:GetObserverMode()
	self:ChangeObserverMode(pl, followsPlayer(mode) and mode or OBS_MODE_CHASE, target)
end

function GM:NextEntitySpectate( pl )
	self:StartEntitySpectate(pl, self:FindNextSpectatorTarget(pl, pl:GetObserverTarget()))
end

function GM:PrevEntitySpectate( pl )
	self:StartEntitySpectate(pl, self:FindPrevSpectatorTarget(pl, pl:GetObserverTarget()))
end

function GM:BecomeObserver( pl )
	self:ChangeObserverMode(pl, pl:GetInfoNum("cl_spec_mode", OBS_MODE_CHASE))
end

-- A followed player can die, leave or change teams without a spectator keypress.
timer.Create("Fretta.ValidateSpectators", 0.25, 0, function()
	for _, pl in ipairs(player.GetHumans()) do
		if followsPlayer(pl:GetObserverMode()) and GAMEMODE:IsValidSpectator(pl)
			and not GAMEMODE:IsValidSpectatorTarget(pl, pl:GetObserverTarget()) then
			GAMEMODE:StartEntitySpectate(pl)
		end
	end
end)

local function spec_mode( pl, cmd, args )

	if ( !GAMEMODE:IsValidSpectator( pl ) ) then return end
	
	local mode = pl:GetObserverMode()
	local nextmode = table.FindNext( GAMEMODE:GetValidSpectatorModes( pl ), mode )
	
	GAMEMODE:ChangeObserverMode( pl, nextmode )

end

concommand.Add( "spec_mode",  spec_mode )

local function spec_next( pl, cmd, args )

	if ( !GAMEMODE:IsValidSpectator( pl ) ) then return end
	if ( !table.HasValue( GAMEMODE:GetValidSpectatorModes( pl ), pl:GetObserverMode() ) ) then return end
	
	GAMEMODE:NextEntitySpectate( pl )

end

concommand.Add( "spec_next",  spec_next )

local function spec_prev( pl, cmd, args )

	if ( !GAMEMODE:IsValidSpectator( pl ) ) then return end
	if ( !table.HasValue( GAMEMODE:GetValidSpectatorModes( pl ), pl:GetObserverMode() ) ) then return end
	
	GAMEMODE:PrevEntitySpectate( pl )

end

concommand.Add( "spec_prev",  spec_prev )
