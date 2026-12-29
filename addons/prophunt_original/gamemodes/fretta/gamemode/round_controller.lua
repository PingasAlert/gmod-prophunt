
function GM:SetRoundWinner( ply, resulttext ) SetGlobalEntity( "RoundWinner", ply ) SetGlobalString( "RRText", tostring(resulttext) ) end
function GM:SetRoundResult( i, resulttext ) SetGlobalInt( "RoundResult", i ) SetGlobalString( "RRText", tostring(resulttext) ) end
function GM:ClearRoundResult() SetGlobalEntity( "RoundWinner", NULL ) SetGlobalInt( "RoundResult", 0 ) SetGlobalString( "RRText", "" ) end
function GM:SetInRound( b ) SetGlobalBool( "InRound", b ) end
function GM:InRound() return GetGlobalBool( "InRound", false ) end

function GM:OnRoundStart( num )

	UTIL_UnFreezeAllPlayers()

end

function GM:OnRoundEnd( num )
end

function GM:OnRoundResult( result, resulttext )

	// The fact that result might not be a team 
	// shouldn't matter when calling this..
	team.AddScore( result, 1 )

end

function GM:OnRoundWinner( ply, resulttext )

	// Do whatever you want to do with the winner here (this is only called in Free For All gamemodes)...
	ply:AddFrags( 1 )

end

function GM:OnPreRoundStart( num )

	game.CleanUpMap()
	
	UTIL_StripAllPlayers()
	UTIL_SpawnAllPlayers()
	UTIL_FreezeAllPlayers()

end

function GM:CanStartRound( iNum )
	return true
end

function GM:StartRoundBasedGame()
	
	GAMEMODE:PreRoundStart( 1 )
	
end

// Number of rounds
function GM:GetRoundLimit()
	return GAMEMODE.RoundLimit;
end

// Has the round limit been reached?
function GM:HasReachedRoundLimit( iNum )

	local iRoundLimit = GAMEMODE:GetRoundLimit();
	
	if( iRoundLimit > 0 && iNum > iRoundLimit ) then
		return true
	end
	
	return false
	
end

// This is for the timer-based game end. set this to return true if you want it to end mid-round
function GM:CanEndRoundBasedGame()
	return false
end

// You can add round time by calling this (takes time in seconds)
function GM:AddRoundTime( fAddedTime )
	if ( !GAMEMODE:InRound() || !timer.Exists( "RoundEndTimer" ) ) then return false end
	if ( !isnumber( fAddedTime ) || fAddedTime != fAddedTime || fAddedTime == 0 ) then return false end

	local now = CurTime()
	local oldEnd = GetGlobalFloat( "RoundEndTime", 0 )
	if ( oldEnd <= now ) then return false end
	local endTime = oldEnd + fAddedTime
	local remaining = endTime - now
	if ( remaining <= 0 || remaining == math.huge ) then return false end

	-- Keep the original callback. Some server builds adjust the timer without
	-- returning true, so verify the actual deadline to within one server tick.
	timer.Adjust( "RoundEndTimer", remaining, 1 )
	local actual = timer.TimeLeft( "RoundEndTimer" )
	if ( !actual || actual <= 0 || math.abs( actual - remaining ) > engine.TickInterval() ) then return false end
	SetGlobalFloat( "RoundEndTime", endTime )

	net.Start( "RoundAddedTime" )
		net.WriteFloat( fAddedTime )
	net.Broadcast()
	return true

end

// This gets the timer for a round (you can make round number dependant round lengths, or make it cvar controlled)
function GM:GetRoundTime( iRoundNumber )
	return GAMEMODE.RoundLength;
end

//
// Internal, override OnPreRoundStart if you want to do stuff here
//
function GM:QueueRoundStart( iNum, delay, generation )
	if ( self:InRound() || self.IsEndOfGame ) then return false end
	if ( self.PHQueuedRound == iNum && timer.Exists( "Fretta.NextRound" ) ) then return true end

	self.PHRoundQueue = ( self.PHRoundQueue or 0 ) + 1
	local queue = self.PHRoundQueue
	self.PHQueuedRound = iNum
	timer.Create( "Fretta.NextRound", math.max( 0, delay or 0 ), 1, function()
		if ( self.PHRoundQueue != queue || self.PHQueuedRound != iNum || self:InRound() ) then return end
		if ( generation && self.PHRoundGeneration != generation ) then return end
		self.PHQueuedRound = nil
		self:PreRoundStart( iNum )
	end )
	return true
end

function GM:PreRoundStart( iNum )
	if ( self:InRound() || self.IsEndOfGame || self.PHStartingRound ) then return false end
	timer.Remove( "Fretta.NextRound" )
	self.PHQueuedRound = nil
	self.PHRoundQueue = ( self.PHRoundQueue or 0 ) + 1

	// Should the game end?
	local timeLimit = GAMEMODE:GetTimeLimit()
	if ( ( timeLimit >= 0 && CurTime() >= timeLimit ) || GAMEMODE:HasReachedRoundLimit( iNum ) ) then
		GAMEMODE:EndOfGame( true );
		return false
	end
	
	local waiting = !GAMEMODE:CanStartRound( iNum )
	if ( GetGlobalBool( "PH_WaitingForPlayers", false ) != waiting ) then
		SetGlobalBool( "PH_WaitingForPlayers", waiting )
		if ( waiting && self.OnWaitingForPlayers ) then self:OnWaitingForPlayers() end
	end
	if ( waiting ) then
		-- The break is over, even if the next round has to wait for players.
		if ( GetGlobalInt( "RoundResult", 0 ) != 0 ) then GAMEMODE:ClearRoundResult() end
		self:QueueRoundStart( iNum, 1 )
		return false
		
	end

	self.PHStartingRound = true
	self.PHRoundGeneration = ( self.PHRoundGeneration or 0 ) + 1
	local generation = self.PHRoundGeneration
	self.PHRoundEnding = false
	local previousRound = GetGlobalInt( "RoundNumber", 0 )
	SetGlobalInt( "RoundNumber", iNum )
	SetGlobalFloat( "RoundStartTime", CurTime() + GAMEMODE.RoundPreStartTime )
	SetGlobalFloat( "RoundEndTime", -1 )
	
	GAMEMODE:ClearRoundResult()
	if ( GAMEMODE:OnPreRoundStart( iNum ) == false ) then
		-- An incomplete spawn is not a played round. Retry the same number
		-- without starting clocks, charging a round or awarding a result.
		self.PHStartingRound = false
		SetGlobalInt( "RoundNumber", previousRound )
		SetGlobalFloat( "RoundStartTime", -1 )
		self:QueueRoundStart( iNum, math.max( 1, self.RoundPostLength ), generation )
		return false
	end
	GAMEMODE:SetInRound( true )
	self.PHStartingRound = false

	timer.Create( "Fretta.RoundStart", math.max( 0, GAMEMODE.RoundPreStartTime ), 1, function()
		if ( self.PHRoundGeneration == generation && self:InRound()
			&& GetGlobalInt( "RoundNumber" ) == iNum ) then
			self:RoundStart( generation )
		end
	end )
	return true

end

//
// Internal, override OnRoundStart if you want to do stuff here
//
function GM:RoundStart( generation )
	if ( !self:InRound() || ( generation && generation != self.PHRoundGeneration ) ) then return false end
	if ( self.PHRoundStartedGeneration == self.PHRoundGeneration ) then return false end

	local roundNum = GetGlobalInt( "RoundNumber" );
	local roundDuration = math.max( 1, tonumber( GAMEMODE:GetRoundTime( roundNum ) ) or 1 )
	local generationNow = self.PHRoundGeneration
	self.PHRoundStartedGeneration = generationNow
	SetGlobalFloat( "RoundEndTime", CurTime() + roundDuration )
	timer.Create( "RoundEndTimer", roundDuration, 1, function()
		if ( GAMEMODE:InRound() && GAMEMODE.PHRoundGeneration == generationNow
			&& GetGlobalInt( "RoundNumber" ) == roundNum ) then
			GAMEMODE:RoundTimerEnd()
		end
	end )
	timer.Create( "CheckRoundEnd", 1, 0, function()
		if ( !GAMEMODE:InRound() || GAMEMODE.PHRoundGeneration != generationNow
			|| GetGlobalInt( "RoundNumber" ) != roundNum ) then
			timer.Remove( "CheckRoundEnd" )
			return
		end
		GAMEMODE:CheckRoundEnd()
	end )
	
	GAMEMODE:OnRoundStart( roundNum )
	return true
	
end

//
// Decide what text should show when a team/player wins
//
function GM:ProcessResultText( result, resulttext )

	if ( resulttext == nil ) then resulttext = "" end
	
	//the result could either be a number or a player!
	// for a free for all you could do... if type(result) == "Player" and IsValid( result ) then return result:Name().." is the winner" or whatever
	
	return resulttext

end

//
// Round Ended with Result
//
function GM:RoundEndWithResult( result, resulttext )
	if ( !GAMEMODE:InRound() || self.PHRoundEnding ) then return false end

	resulttext = GAMEMODE:ProcessResultText( result, resulttext )
	
	if type( result ) == "number" then // the result is a team ID

		GAMEMODE:SetRoundResult( result, resulttext )
		if ( !GAMEMODE:RoundEnd() ) then return false end
		GAMEMODE:OnRoundResult( result, resulttext )
		
	else // the result is a player
	
		GAMEMODE:SetRoundWinner( result, resulttext )
		if ( !GAMEMODE:RoundEnd() ) then return false end
		GAMEMODE:OnRoundWinner( result, resulttext )
	
	end
	return true
end

//
// Internal, override OnRoundEnd if you want to do stuff here
//
function GM:RoundEnd()

	if ( !GAMEMODE:InRound() || self.PHRoundEnding ) then return false end
	self.PHRoundEnding = true
	local roundNum = GetGlobalInt( "RoundNumber" )
	local generation = self.PHRoundGeneration
	self:SetInRound( false )
	
	timer.Destroy( "RoundEndTimer" )
	timer.Destroy( "CheckRoundEnd" )
	timer.Remove( "Fretta.RoundStart" )
	SetGlobalFloat( "RoundEndTime", -1 )
	GAMEMODE:OnRoundEnd( roundNum )
	self:QueueRoundStart( roundNum + 1, GAMEMODE.RoundPostLength, generation )
	return true
	
end

function GM:GetTeamAliveCounts()

	local TeamCounter = {}

	for k,v in pairs( player.GetAll() ) do
		if ( v:Alive() && v:Team() > 0 && v:Team() < 1000 ) then
			TeamCounter[ v:Team() ] = TeamCounter[ v:Team() ] or 0
			TeamCounter[ v:Team() ] = TeamCounter[ v:Team() ] + 1
		end
	end

	return TeamCounter

end

//
// For round based games that end when a team is dead
//
function GM:CheckPlayerDeathRoundEnd()

	if ( !GAMEMODE.RoundBased ) then return end
	if ( !GAMEMODE:InRound() ) then return end

	if ( GAMEMODE.RoundEndsWhenOneTeamAlive ) then
	
		local Teams = GAMEMODE:GetTeamAliveCounts()

		if ( table.Count( Teams ) == 0 ) then
		
			GAMEMODE:RoundEndWithResult( 1001, "Draw, everyone loses!" )
			return
			
		end
	
		if ( table.Count( Teams ) == 1 ) then
		
			local TeamID = table.GetFirstKey( Teams )
			GAMEMODE:RoundEndWithResult( TeamID )
			return
			
		end
		
	end

	
end

local function queueRoundCheck( ply )
	if ( !GAMEMODE:InRound() ) then return end

	-- PlayerJoinTeam can silently kill an observer before assigning the new team.
	local oldTeam = ply:Team()
	local round = GetGlobalInt( "RoundNumber" )
	timer.Simple( 0.2, function()
		if ( round == GetGlobalInt( "RoundNumber" ) ) then
			GAMEMODE:CheckPlayerDeathRoundEnd( oldTeam )
		end
	end )
end

hook.Add( "PlayerDisconnected", "RoundCheck_PlayerDisconnect", queueRoundCheck )
hook.Add( "PostPlayerDeath", "RoundCheck_PostPlayerDeath", queueRoundCheck )

//
// You should use this to check any round end conditions 
//
function GM:CheckRoundEnd()

	// Do checks.. 
	
	// if something then call GAMEMODE:RoundEndWithResult( TEAM_BLUE, "Team Blue Ate All The Mushrooms!" )
	// OR for a free for all you could do something like... GAMEMODE:RoundEndWithResult( SomePlayer )

end

function GM:CheckRoundEndInternal()

	if ( !GAMEMODE:InRound() ) then return end

	GAMEMODE:CheckRoundEnd()
	
	timer.Create( "CheckRoundEnd", 1, 0, function() GAMEMODE:CheckRoundEndInternal() end )

end

//
// This is called when the round time ends.
//
function GM:RoundTimerEnd()

	if ( !GAMEMODE:InRound() ) then return end
	
	if ( !GAMEMODE.TeamBased ) then
	
		local ply = GAMEMODE:SelectCurrentlyWinningPlayer()
		
		if ply then
			GAMEMODE:RoundEndWithResult( ply, "Time Up" )
		else
			GAMEMODE:RoundEndWithResult( -1, "Time Up" )
		end
	
	else
	
		GAMEMODE:RoundEndWithResult( -1, "Time Up" )
	
	end

end

//
// This is called when time runs out and there is no winner chosen yet (free for all gamemodes only)
// By default it chooses the player with the most frags but you can edit this to do what you need..
//
function GM:SelectCurrentlyWinningPlayer()
	
	local winner
	local topscore = 0

	for k,v in pairs( player.GetAll() ) do
	
		if v:Frags() > topscore and v:Team() != TEAM_CONNECTING and v:Team() != TEAM_UNASSIGNED and v:Team() != TEAM_SPECTATOR then
		
			winner = v
			topscore = v:Frags()
		
		end
	
	end
	
	return winner

end
