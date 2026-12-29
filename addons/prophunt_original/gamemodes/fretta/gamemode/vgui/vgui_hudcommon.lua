local PANEL = {}
AccessorFunc( PANEL, "m_Items", 	"Items" )
AccessorFunc( PANEL, "m_Horizontal", 	"Horizontal" )
AccessorFunc( PANEL, "m_Spacing", 		"Spacing" )

AccessorFunc( PANEL, "m_AlignBottom", 	"AlignBottom" )
AccessorFunc( PANEL, "m_AlignCenter", 	"AlignCenter" )

function PANEL:Init()
	self.m_Items = {}
	self:SetHorizontal( true )
	self:SetText( "" )
	self:SetAlignCenter( true )
	self:SetSpacing( 8 )
end

function PANEL:AddItem( item )
	item:SetParent( self )
	table.insert( self.m_Items, item )
	self:InvalidateLayout()
	item:SetPaintBackgroundEnabled( false )
	item.m_bPartOfBar = true
end

function PANEL:PerformLayout()

	if not self.m_Horizontal then return end

	-- Center children against this frame's height, including the first layout.
	local width = self.m_Spacing
	local tallest = 0
	for _, item in ipairs( self.m_Items ) do
		width = width + item:GetWide() + self.m_Spacing
		tallest = math.max( tallest, item:GetTall() )
	end
	self:SetSize( width, tallest )

	local x = self.m_Spacing
	for _, item in ipairs( self.m_Items ) do
		item:SetPos( x, 0 )
		if self.m_AlignBottom then item:AlignBottom() end
		if self.m_AlignCenter then item:CenterVertical() end
		x = x + item:GetWide() + self.m_Spacing
	end

end

derma.DefineControl( "DHudBar", "", PANEL, "HudBase" )

local PANEL = {}
AccessorFunc( PANEL, "m_ValueFunction", 	"ValueFunction" )
AccessorFunc( PANEL, "m_ColorFunction", 	"ColorFunction" )

/*---------------------------------------------------------
   Name: Init
---------------------------------------------------------*/
function PANEL:Init()
	
end

function PANEL:GetTextValueFromFunction()
	if (!self.m_ValueFunction) then return "-" end
	return tostring( self:m_ValueFunction() )
end

function PANEL:GetColorFromFunction()
	if (!self.m_ColorFunction) then return self:GetDefaultTextColor() end
	return self:m_ColorFunction()
end

local function updateColor( label )
	local col = label:GetColorFromFunction()
	-- Team colors can change in place.
	if label.lastR == col.r and label.lastG == col.g and label.lastB == col.b and label.lastA == col.a then return end
	label.lastR, label.lastG, label.lastB, label.lastA = col.r, col.g, col.b, col.a
	label:SetTextColor( col )
end

function PANEL:Think()
	updateColor( self )
	local text = self:GetTextValueFromFunction()
	if self:GetText() ~= text then self:SetText( text ) end
end

derma.DefineControl( "DHudUpdater", "A HUD Element", PANEL, "DHudElement" )


local PANEL = {}
AccessorFunc( PANEL, "m_Function", 	"Function" )

/*---------------------------------------------------------
   Name: Init
---------------------------------------------------------*/
function PANEL:Init()
	HudBase.Init( self )
end

function PANEL:Think()

	if ( !self.m_ValueFunction ) then return end
	
	updateColor( self )
	local deadline = self:m_ValueFunction()
	if deadline == -1 then return end
	local seconds = deadline and math.max( 0, math.floor( deadline - CurTime() ) ) or 0
	if self.lastSeconds == seconds then return end
	self.lastSeconds = seconds
	self:SetText( util.ToMinutesSeconds( seconds ) )

end

derma.DefineControl( "DHudCountdown", "A HUD Element", PANEL, "DHudUpdater" )
