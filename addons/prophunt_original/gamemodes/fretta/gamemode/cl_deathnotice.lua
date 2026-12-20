include( 'vgui/vgui_gamenotice.lua' )

local function CreateDeathNotify()

	local x, y = ScrW(), ScrH()

	g_DeathNotify = vgui.Create( "DNotify" )
	
	g_DeathNotify:SetPos( 0, 25 )
	g_DeathNotify:SetSize( x - ( 25 ), y )
	g_DeathNotify:SetAlignment( 9 )
	g_DeathNotify:SetSkin( GAMEMODE.HudSkin )
	g_DeathNotify:SetLife( 4 )
	g_DeathNotify:ParentToHUD()

end

hook.Add( "InitPostEntity", "CreateDeathNotify", CreateDeathNotify )

local function reflow( feed )
	feed:Shuffle()
	-- DNotify animates toward the new positions. Snap to its destinations
	-- on a resize or an overflow without interrupting the normal fade.
	for _, row in ipairs( feed:GetItems() ) do
		if IsValid( row ) and row.SetPosReal then row:SetPosReal( row:GetPos() ) end
	end
end

hook.Add( "OnScreenSizeChanged", "Fretta.DeathNotify", function()
	if not IsValid( g_DeathNotify ) then return end
	g_DeathNotify:SetSize( ScrW() - 25, ScrH() )
	for _, item in ipairs( g_DeathNotify:GetItems() ) do
		if IsValid( item ) then item:InvalidateLayout( true ) end
	end
	reflow( g_DeathNotify )
end )

-- A centered HUD panel only needs clearance from notices that reach its
-- right edge. Keep the newest entries when the panel cannot move any lower.
function GM:DeathNoticeBottom( right, limit )
	local feed = g_DeathNotify
	if not IsValid( feed ) then return 0 end

	local rows, spacing = feed:GetItems(), feed:GetSpacing()
	local y, bottom, settled = feed.y, 0, 0
	for _, row in ipairs( rows ) do
		if IsValid( row ) then
			local height = row:GetTall()
			if row.x < right then
				bottom = math.max( bottom, feed.y + row.y + height )
				settled = y + height
			end
			y = y + height + spacing
		end
	end
	if math.max( bottom, settled ) <= limit then return math.max( bottom, settled ) end

	-- Expiring entries can leave temporary gaps while the stack slides up.
	-- Only retire rows that still overflow after those gaps close.
	while settled > limit and #rows > 0 do
		local oldest = table.remove( rows, 1 )
		if IsValid( oldest ) then
			settled = settled - oldest:GetTall() - spacing
			oldest:Remove()
		end
	end
	reflow( feed )
	return settled
end

local function RecvPlayerKilledByPlayer( length )

	local victim 	= net.ReadEntity()
	local inflictor	= net.ReadString()
	local attacker 	= net.ReadEntity()

	if not IsValid( attacker ) or not IsValid( victim ) then return end
	
	GAMEMODE:AddDeathNotice( attacker:Name(), attacker:Team(), inflictor, victim:Name(), victim:Team() )
end
	
net.Receive( "PlayerKilledByPlayer", RecvPlayerKilledByPlayer )


local function RecvPlayerKilledSelf( length )

	local victim 	= net.ReadEntity()

	if not IsValid( victim ) then return end

	GAMEMODE:AddPlayerAction( victim, GAMEMODE.SuicideString )

end
	
net.Receive( "PlayerKilledSelf", RecvPlayerKilledSelf )


local function RecvPlayerKilled( length )

	local victim 	= net.ReadEntity()
	local inflictor	= net.ReadString()
	local attacker 	= "#" .. net.ReadString()

	if not IsValid( victim ) then return end
			
	GAMEMODE:AddDeathNotice( attacker, -1, inflictor, victim:Name(), victim:Team() )

end
	
net.Receive( "PlayerKilled", RecvPlayerKilled )

local function RecvPlayerKilledNPC( length )

	local victim 	= "#" .. net.ReadString()
	local inflictor	= net.ReadString()
	local attacker 	= net.ReadEntity()

	if not IsValid( attacker ) then return end
			
	GAMEMODE:AddDeathNotice( attacker:Name(), attacker:Team(), inflictor, victim, -1 )

end
	
net.Receive( "PlayerKilledNPC", RecvPlayerKilledNPC )


local function RecvNPCKilledNPC( length )

	local victim 	= "#" .. net.ReadString()
	local inflictor	= net.ReadString()
	local attacker 	= "#" .. net.ReadString()
		
	GAMEMODE:AddDeathNotice( attacker, -1, inflictor, victim, -1 )

end

net.Receive( "NPCKilledNPC", RecvNPCKilledNPC )


function GM:AddDeathNotice( attacker, attackerTeam, inflictor, victim, victimTeam )

	if not IsValid( g_DeathNotify ) then return end

	local pnl = vgui.Create( "GameNotice", g_DeathNotify )
	
	pnl.m_bHighlight = LocalPlayer():Name() == victim or LocalPlayer():Name() == attacker
	
	if attacker and inflictor ~= "suicide" then
		pnl:AddText( attacker, GAMEMODE:GetTeamNumColor(attackerTeam) )
	end
	pnl:AddIcon( inflictor )
	pnl:AddText( victim or "", GAMEMODE:GetTeamNumColor(victimTeam) )
	
	g_DeathNotify:AddItem( pnl )

end

function GM:AddPlayerAction( ... )
	
	if not IsValid( g_DeathNotify ) then return end

	local pnl = vgui.Create( "GameNotice", g_DeathNotify )

	for k, v in ipairs({...}) do
		pnl:AddText( v )
	end
	
	g_DeathNotify:AddItem( pnl )
	
end
