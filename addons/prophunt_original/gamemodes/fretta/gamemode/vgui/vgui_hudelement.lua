local PANEL = {}

/*---------------------------------------------------------
   Name: Init
---------------------------------------------------------*/
function PANEL:Init()

end

function PANEL:SetLabel( text )

	self.LabelPanel = vgui.Create( "DLabel", self )
	self.LabelPanel:SetText( text )
	self.LabelPanel:SetTextColor( self:GetTextLabelColor() )
	self.LabelPanel:SetFont( self:GetTextLabelFont() )
	self.LabelPanel:SetContentAlignment( 5 )

end

/*---------------------------------------------------------
   Name: PerformLayout
---------------------------------------------------------*/
function PANEL:PerformLayout()

	local pad = self:GetPadding() * 0.5
	if not self.LabelPanel then
		self:SetContentAlignment( 5 )
		local w, h = self:GetContentSize()
		self:SetSize( w + pad * 2, h + pad * 2 )
		return
	end

	-- Give the label and value the same vertical center, even with different fonts.
	local labelW, labelH = self.LabelPanel:GetContentSize()
	self:SetContentAlignment( 4 )
	self:SetTextInset( pad + labelW + pad, 0 )
	local w, h = self:GetContentSize() -- Includes the left text inset.
	self:SetSize( w + pad, math.max( h, labelH ) + pad * 2 )
	self.LabelPanel:SetPos( pad, 0 )
	self.LabelPanel:SetSize( labelW, self:GetTall() )

end

derma.DefineControl( "DHudElement", "A HUD Element", PANEL, "HudBase" )
