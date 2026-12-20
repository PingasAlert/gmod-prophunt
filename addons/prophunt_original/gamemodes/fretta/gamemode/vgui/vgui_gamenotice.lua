-- client cvars to control deathmsgs
local hud_deathnotice_time = CreateClientConVar( "hud_deathnotice_time", "6", true, false )
local hud_deathnotice_limit = CreateClientConVar( "hud_deathnotice_limit", "5", true, false )

--[[
	This is the player death panel. This should be parented to a DeathMessage_Panel. The DeathMessage_Panel that
	it's parented to controls aspects such as the position on screen. All this panel's job is to print the
	specific death it's been given and fade out before its RetireTime.
]]

local PANEL = {}

Derma_Hook( PANEL, 	"Paint", 				"Paint", 	"GameNotice" )
Derma_Hook( PANEL, 	"ApplySchemeSettings", 	"Scheme", 	"GameNotice" )
Derma_Hook( PANEL, 	"PerformLayout", 		"Layout", 	"GameNotice" )

function PANEL:Init()
	self.m_bHighlight = false
	self.Padding = 8
	self.Spacing = 8
	self.Items = {}
end

function PANEL:AddEntityText( txt )

	if txt == nil then
		self:AddText( "[Unknown Entity]", GAMEMODE.DeathNoticeDefaultColor )
		return true
	end

	if ( type( txt ) == "string" ) then return false end
	
	if ( type( txt ) == "Player" ) then 
		self:AddText( txt:Nick(), GAMEMODE:GetTeamColor( txt ) )
		if ( txt == LocalPlayer() ) then self.m_bHighlight = true end
		return true
	end

	if( txt.IsValid && txt:IsValid() ) then
		self:AddText( txt:GetClass(), GAMEMODE.DeathNoticeDefaultColor )	
	else
		self:AddText( tostring( txt ), GAMEMODE.DeathNoticeDefaultColor )
	end
	return true
end

function PANEL:AddItem( item )

	table.insert( self.Items, item )
	self:InvalidateLayout( true )
	
end

function PANEL:AddText( txt, color )

	if ( txt == "" ) then return end
	if ( self:AddEntityText( txt ) ) then return end
	
	local txt = tostring( txt )
	
	local lbl = vgui.Create( "DLabel", self )
	
	Derma_Hook( lbl, 	"ApplySchemeSettings", 	"Scheme", 	"GameNoticeLabel" )
	lbl:ApplySchemeSettings()
	lbl:SetText( txt )
	
	if( string.Left( txt , 1 ) == "#" && !color ) then color = GAMEMODE.DeathNoticeDefaultColor end // localised ent death
	if( GAMEMODE.DeathNoticeTextColor && !color ) then color = GAMEMODE.DeathNoticeTextColor end // something else
	if ( !color ) then color = color_white end
	
	lbl:SetTextColor( color )
	
	self:AddItem( lbl )

end

function PANEL:AddIcon( txt )

	if not killicon.Exists( txt ) then return self:AddText( "killed" ) end
	-- DKillIcon reports a five-pixel height and draws outside its bounds.
	local w, h = killicon.GetSize( txt )
	if not w or not h or w <= 0 or h <= 0 then return self:AddText( "killed" ) end
	local scale = math.min( 1, 22 / h, 72 / w )
	local icon = vgui.Create( "Panel", self )
	icon.isKillIcon = true
	icon:SetSize( math.ceil( w * scale ), math.ceil( h * scale ) )
	-- VGUI would clip the full-size source before the transform scales it down.
	icon:NoClipping( true )
	local transform = Matrix()
	transform:Scale( Vector( scale, scale, 1 ) )
	function icon:Paint()
		-- DNotify moves the row as older notices expire.
		local x, y = self:LocalToScreen( 0, 0 )
		transform:SetTranslation( Vector( x * (1-scale), y * (1-scale), 0 ) )
		cam.PushModelMatrix( transform, true )
		killicon.Render( 0, 0, txt, 255 )
		cam.PopModelMatrix()
	end
	self:AddItem( icon )
end

function PANEL:PerformLayout()

	local height = 0
	local maxName = math.floor( ScrW() * 0.21 )
	for _, item in ipairs( self.Items ) do
		if not item.isKillIcon then
			item:ApplySchemeSettings()
			item:SizeToContents()
			if item:GetWide() > maxName then item:SetWide( maxName ) end
		end
		height = math.max( height, item:GetTall() )
	end
	height = height + self.Padding
	local x = self.Padding
	for i, item in ipairs( self.Items ) do
		if i > 1 then x = x + self.Spacing end
		item:SetPos( x, math.floor( (height - item:GetTall()) / 2 ) )
		x = x + item:GetWide()
	end
	self:SetSize( x + self.Padding, height )
end

derma.DefineControl( "GameNotice", "", PANEL, "DPanel" )
