local PANEL = {}
local white = Color( 255, 255, 255 )
local background = Color( 0, 0, 0, 100 )

surface.CreateLegacyFont( "Trebuchet MS", 32, 800, true, false, "FHUDElement" )

AccessorFunc( PANEL, "m_bPartOfBar", 	"PartOfBar" )

function PANEL:Init()

	self:SetText( "-" )
	self:SetTextColor( self:GetDefaultTextColor() )
	self:SetFont( "FHUDElement" )

	self:ChooseParent()
	
end

// This makes it so that it's behind chat & hides when you're in the menu
// But it also removes the ability to click on it. So override it if you want to.
function PANEL:ChooseParent()
	self:ParentToHUD()
end

function PANEL:GetPadding()
	return 16
end

function PANEL:GetDefaultTextColor()
	return white
end

function PANEL:GetTextLabelColor()
	return Color( 255, 255, 0 )
end

function PANEL:GetTextLabelFont()
	return "HudSelectionText"
end

-- A resized label changes its bar's width. A resized bar needs recentering.
function PANEL:OnSizeChanged()
	if self.m_bPartOfBar or self.HUDPos then self:InvalidateParent() end
end

function PANEL:Paint()

	if ( !self.m_bPartOfBar ) then
		draw.RoundedBox( 4, 0, 0, self:GetWide(), self:GetTall(), background )
	end

end

derma.DefineControl( "HudBase", "A HUD Base Element (override to change the style)", PANEL, "DLabel" )
