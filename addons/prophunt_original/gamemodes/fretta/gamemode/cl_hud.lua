
-- The VGUI panel survives Lua auto-refresh. Keep its handle across reloads too.
-- g_FrettaHUD is replaced on the first draw and on subsequent state changes.
local Alive = false
local Class = nil
local Team = 0
local WaitingToRespawn = false
local InRound = false
local WaitingForPlayers = false
local RoundResult = 0
local RoundWinner = nil
local IsObserver = false
local ObserveMode = 0
local ObserveTarget = NULL
local InVote = false
local VotePending = false
local LanguageRevision

local function votePending()
	-- The map pool or voting setting can change during the score screen.
	return GetGlobalBool( "PH_MapVotePending", false )
		and GetGlobalBool( "PH_MapVoteAvailable", false ) and fretta_voting_enabled:GetBool()
end

function GM:AddHUDItem( item, pos, parent )
	g_FrettaHUD:AddItem( item, parent, pos )
end

local function waitingForSpawn( pl )
	return not Alive and Team ~= TEAM_SPECTATOR and pl:GetNWFloat( "RespawnTime", 0 ) > CurTime()
end

function GM:HUDNeedsUpdate()

	local pl = LocalPlayer()
	if ( !IsValid( pl ) ) then return false end
	if ( LanguageRevision != self.PHLanguageRevision ) then return true end

	if ( Class != pl:GetNWString( "Class", "Default" ) ) then return true end
	if ( Alive != pl:Alive() ) then return true end
	if ( Team != pl:Team() ) then return true end
	if ( WaitingToRespawn != waitingForSpawn( pl ) ) then return true end
	if ( InRound != GetGlobalBool( "InRound", false ) ) then return true end
	if ( !InRound && WaitingForPlayers != GetGlobalBool( "PH_WaitingForPlayers", false ) ) then return true end
	if ( RoundResult != GetGlobalInt( "RoundResult", 0 ) ) then return true end
	if ( RoundWinner != GetGlobalEntity( "RoundWinner", nil ) ) then return true end
	if ( IsObserver != pl:IsObserver() ) then return true end
	-- A live observer panel follows the camera itself. Keep the round bar
	-- and its measured labels in place while switching targets or views.
	if ( !IsValid( g_FrettaHUD ) || !g_FrettaHUD.TracksObserverView ) then
		if ( ObserveMode != pl:GetObserverMode() ) then return true end
		if ( ObserveTarget != pl:GetObserverTarget() ) then return true end
	end
	if ( InVote != GAMEMODE:InGamemodeVote() ) then return true end
	if ( VotePending != votePending() ) then return true end
	
	return false
end

function GM:OnHUDUpdated()
	local pl = LocalPlayer()
	LanguageRevision = self.PHLanguageRevision
	Class = pl:GetNWString( "Class", "Default" )
	Alive = pl:Alive()
	Team = pl:Team()
	WaitingToRespawn = waitingForSpawn( pl )
	InRound = GetGlobalBool( "InRound", false )
	WaitingForPlayers = !InRound && GetGlobalBool( "PH_WaitingForPlayers", false )
	RoundResult = GetGlobalInt( "RoundResult", 0 )
	RoundWinner = GetGlobalEntity( "RoundWinner", nil )
	IsObserver = pl:IsObserver()
	ObserveMode = pl:GetObserverMode()
	ObserveTarget = pl:GetObserverTarget()
	InVote = GAMEMODE:InGamemodeVote()
	VotePending = votePending()
end

function GM:OnHUDPaint()

end

-- Fretta can run on its own or under another derived mode.
local function translated( key, fallback )
	return GAMEMODE.PHText and GAMEMODE.PHText( key ) or fallback
end

local function topMessage( text )
	local message = vgui.Create( "DHudElement" )
	message:SizeToContents()
	message:SetText( text )
	GAMEMODE:AddHUDItem( message, 8 )
end

function GM:RefreshHUD()

	if ( !GAMEMODE:HUDNeedsUpdate() ) then return end
	GAMEMODE:OnHUDUpdated()
	
	if ( IsValid( g_FrettaHUD ) ) then g_FrettaHUD:Remove() end
	g_FrettaHUD = vgui.Create( "DHudLayout" )
	
	if ( InVote ) then return end
	if ( VotePending ) then
		-- Fretta opens the scoreboard above this slot. Replace any leftover
		-- round result, waiting text or timer until the ballot takes over.
		local notice = vgui.Create( "DHudElement" )
		notice:SetText( translated( "round.imminent", "Map vote imminent" ) )
		GAMEMODE:AddHUDItem( notice, 2 )
	elseif ( RoundWinner and RoundWinner != NULL ) then
		GAMEMODE:UpdateHUD_RoundResult( RoundWinner, Alive )
	elseif ( RoundResult != 0 ) then
		GAMEMODE:UpdateHUD_RoundResult( RoundResult, Alive )
	elseif ( WaitingForPlayers ) then
		topMessage( translated( "round.wait_players", "Waiting for players to join" ) )
	elseif ( IsObserver ) then
		GAMEMODE:UpdateHUD_Observer( WaitingToRespawn, InRound, ObserveMode, ObserveTarget )
	elseif ( !Alive ) then
		GAMEMODE:UpdateHUD_Dead( WaitingToRespawn, InRound )
	else
		GAMEMODE:UpdateHUD_Alive( InRound )
	end

	-- Include the team and timer labels added after the bar was created.
	if GAMEMODE.PHApplyFonts then GAMEMODE.PHApplyFonts( g_FrettaHUD ) end
	
end

-- An inheriting mode's BaseClass is Fretta itself. Go straight to its parent.
local fretta = GM
function GM:HUDPaint()
	fretta.BaseClass:HUDPaint()
	GAMEMODE:OnHUDPaint()
	GAMEMODE:RefreshHUD()
end

function GM:UpdateHUD_RoundResult( RoundResult, Alive )

	local txt = GetGlobalString( "RRText" )
	
	if ( type( RoundResult ) == "number" ) && ( team.GetAllTeams()[ RoundResult ] && txt == "" ) then
		local TeamName = team.GetName( RoundResult )
		if ( TeamName ) then txt = TeamName .. " Wins!" end
	elseif ( type( RoundResult ) == "Player" && IsValid( RoundResult ) && txt == "" ) then
		txt = RoundResult:Name() .. " Wins!"
	end

	topMessage( txt )
end

function GM:UpdateHUD_Observer( bWaitingToSpawn, InRound, ObserveMode, ObserveTarget )

	local lbl = nil
	local txt = nil
	local col = Color( 255, 255, 255 );

	if ( IsValid( ObserveTarget ) && ObserveTarget:IsPlayer() && ObserveTarget != LocalPlayer() && ObserveMode != OBS_MODE_ROAMING ) then
		lbl = "SPECTATING"
		txt = ObserveTarget:Nick()
		col = team.GetColor( ObserveTarget:Team() );
	end
	
	if ( ObserveMode == OBS_MODE_DEATHCAM || ObserveMode == OBS_MODE_FREEZECAM ) then
		txt = "You Died!" // were killed by?
	end
	
	if ( txt ) then
		local txtLabel = vgui.Create( "DHudElement" );
		txtLabel:SetText( txt )
		if ( lbl ) then txtLabel:SetLabel( lbl ) end
		txtLabel:SetTextColor( col )
		
		GAMEMODE:AddHUDItem( txtLabel, 2 )		
	end

	
	GAMEMODE:UpdateHUD_Dead( bWaitingToSpawn, InRound )

end

local function roundDeadline()
	local starts = GetGlobalFloat( "RoundStartTime", 0 )
	if starts > CurTime() then return starts end
	return GetGlobalFloat( "RoundEndTime" )
end

local function respawnDeadline()
	return LocalPlayer():GetNWFloat( "RespawnTime", 0 )
end

local function countdown( label, deadline )
	local timer = vgui.Create( "DHudCountdown" )
	timer:SizeToContents()
	timer:SetValueFunction( deadline )
	timer:SetLabel( label )
	return timer
end

function GM:UpdateHUD_Dead( bWaitingToSpawn, InRound )
	if not InRound and GAMEMODE.RoundBased then
		topMessage( translated( "round.wait_start", "Waiting for round start" ) )
	elseif bWaitingToSpawn then
		GAMEMODE:AddHUDItem( countdown( translated( "round.spawn", "SPAWN IN" ), respawnDeadline ), 8 )
	elseif InRound then
		GAMEMODE:AddHUDItem( countdown( translated( "round.time", "TIME" ), roundDeadline ), 8 )
	elseif Team ~= TEAM_SPECTATOR and not Alive then
		topMessage( translated( "round.press_fire", "Press Fire to Spawn" ) )
	end
end

function GM:UpdateHUD_Alive( InRound )

	if ( GAMEMODE.RoundBased || GAMEMODE.TeamBased ) then
	
		local Bar = vgui.Create( "DHudBar" )
		GAMEMODE:AddHUDItem( Bar, 2 )

		if ( GAMEMODE.TeamBased && GAMEMODE.ShowTeamName ) then
		
			local TeamIndicator = vgui.Create( "DHudUpdater" );
				TeamIndicator:SizeToContents()
				TeamIndicator:SetValueFunction( function()
					local id = LocalPlayer():Team()
					return GAMEMODE.PHTeamName and GAMEMODE.PHTeamName( id ) or team.GetName( id )
				end )
				TeamIndicator:SetColorFunction( function() 
													return team.GetColor( LocalPlayer():Team() )
												end )
				TeamIndicator:SetFont( "HudSelectionText" )
			Bar:AddItem( TeamIndicator )
			
		end
		
		if ( GAMEMODE.RoundBased ) then 
		
			local RoundNumber = vgui.Create( "DHudUpdater" );
				RoundNumber:SizeToContents()
				RoundNumber:SetValueFunction( function() return GetGlobalInt( "RoundNumber", 0 ) end )
				RoundNumber:SetLabel( translated( "round.label", "ROUND" ) )
			Bar:AddItem( RoundNumber )
			
			Bar:AddItem( countdown( translated( "round.time", "TIME" ), roundDeadline ) )

		end
		
	end

end

function GM:UpdateHUD_AddedTime( iTimeAdded )
	// to do or to override, your choice
end
net.Receive( "RoundAddedTime", function( length ) if ( GAMEMODE ) then GAMEMODE:UpdateHUD_AddedTime( net.ReadFloat() ) end end )
