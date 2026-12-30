-- Source's stock Derma faces have no Devanagari glyphs. Keep these names
-- private to Prop Hunt and register each size once, outside paint hooks.
local languageCode = GM.PHLanguageCode
local hindi = {}
local function register(base, size, weight)
    local name = "PH_Hindi_" .. base
    surface.CreateFont(name, {
        font="Nirmala UI", size=size, weight=weight, extended=true, antialias=true
    })
    hindi[base] = name
end
register("DermaDefault", 17, 400)
register("DermaDefaultBold", 17, 700)
register("DermaLarge", 32, 400)
register("Trebuchet24", 24, 700)
-- Fretta uses its own faces for the waiting banner and the round bar.
hindi.FHUDElement = hindi.DermaLarge
hindi.HudSelectionText = hindi.DermaDefaultBold

-- The picker also needs a Hindi sample when another language is selected.
function GM.PHFont(base, code)
    if (code or languageCode()) == "hi" then return hindi[base] or base end
    return base
end

-- Derma creates tooltips separately when hovering. Even an empty override
-- hides an ancestor's tooltip, so keep ours only while Devanagari is present.
local tooltip = "PH_HindiTooltip"
vgui.Register(tooltip, {Init=function(self) self:SetFont(hindi.DermaDefault) end}, "DTooltip")
local function updateTooltip(panel)
    local current = panel.pnlTooltipPanelOverride
    if current and current ~= tooltip then return end
    local text = panel:GetTooltip()
    if not panel:GetTooltipPanel() and type(text) == "string" and text:find("\224[\164\165][\128-\191]") then
        panel:SetTooltipPanelOverride(tooltip)
    elseif current == tooltip then
        panel:SetTooltipPanelOverride(nil)
    end
end

local setTooltip = FindMetaTable("Panel").SetTooltip
local function setTextTooltip(panel, text)
    setTooltip(panel, text)
    updateTooltip(panel)
end

-- Include the labels Derma creates inside tabs, checkboxes and list views.
-- Leave symbol fonts and any other custom fonts alone.
local function apply(panel)
    if panel.GetFont and panel.SetFont then
        local font = hindi[panel:GetFont()]
        if font then panel:SetFont(font) end
    end
    -- List rows and text controls can receive their first hint after opening.
    if panel.SetTooltip == setTooltip and not panel.pnlTooltipPanelOverride and not panel:GetTooltipPanel()
        and (panel:GetTooltip() or panel.GetFont or panel.ClassName == "DListView_Line") then
        panel.SetTooltip = setTextTooltip
        updateTooltip(panel)
    end
    for _, child in ipairs(panel:GetChildren()) do apply(child) end
end

function GM.PHApplyFonts(panel)
    if languageCode() == "hi" then apply(panel) end
end
