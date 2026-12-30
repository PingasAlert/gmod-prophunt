-- Lua 5.4. Exercise Prop Hunt's font selection and Derma integration in isolation.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local language, registered, count = "en", {}, 0
local gm = {PHLanguageCode=function() return language end}
local function register(name, data)
    assert(name:match("^PH_") and not registered[name], "overwriting a font")
    assert(data.font == "Nirmala UI" and data.extended)
    registered[name], count = data, count + 1
end

local methods = {}
local function create(class, parent)
    local panel = setmetatable({ClassName=class, children={}, reads=0}, {__index=methods})
    if parent then table.insert(parent.children, panel) end
    if class == "DLabel" or class == "DButton" then panel.font = "DermaDefault" end
    return panel
end
function methods:GetChildren()
    self.reads = self.reads + 1
    return self.children
end
function methods:GetFont() return self.font end
function methods:SetFont(name) self.font = name end
function methods:SetText(text) self.text = text end
function methods:GetTooltip() return self.strTooltipText end
function methods:SetTooltip(text) self.strTooltipText = text end
function methods:GetTooltipPanel() return self.pnlTooltipPanel end
function methods:SetTooltipPanelOverride(name) self.pnlTooltipPanelOverride = name end
function methods:SetDark() end
function methods:MakePopup() end
function methods:GetSortable() return true end
function methods:AddColumn()
    local column = create("DListView_Column", self)
    column.Header = create("DButton", column)
    return column
end
function methods:AddLine()
    local line = create("DListView_Line", self)
    line.cell = create("DLabel", line)
    return line
end
local tooltipName, tooltipClass
local function registerTooltip(name, class, base)
    assert(not tooltipClass and name:match("^PH_") and base == "DTooltip")
    tooltipName, tooltipClass = name, class
end
local stockSetter = methods.SetTooltip
local env = setmetatable({
    GM=gm, GAMEMODE=gm, surface={CreateFont=register}, vgui={Create=create, Register=registerTooltip},
    FindMetaTable=function(name) assert(name=="Panel") return methods end
}, {__index=_G})
for _, file in ipairs({"cl_language_fonts", "cl_derma"}) do
    assert(loadfile(root .. file .. ".lua", "t", env))()
end
env.GM = nil
local ui, font = gm.PHDerma, gm.PHFont
local normal = font("DermaDefault", "hi")
assert(registered[normal].size == 17 and font("DermaDefault") == "DermaDefault")
local english = create("DFrame")
ui.Popup(english)
assert(english.reads == 0, "ordinary menus need no font traversal")

language = "hi"
local bold = font("DermaDefaultBold")
assert(font("DermaDefault") == normal and registered[bold].weight > registered[normal].weight)
assert(registered[font("DermaLarge")].size == 32 and registered[font("Trebuchet24")].size == 24)
assert(font("DermaDefault", "ar") == "DermaDefault")
local frame = create("DFrame")
local tab = create("DButton", create("DPanel", frame))
tab:SetTooltip("हिन्दी")
local image = create("DImage", tab)
local custom = create("DButton", frame)
custom:SetTooltip("हिन्दी")
custom:SetTooltipPanelOverride("CustomTooltip")
local content = create("DButton", frame)
content.pnlTooltipPanel = create("DPanel")
content:SetTooltip("हिन्दी")
local symbol = create("DLabel", frame)
symbol:SetFont("Marlett")
local timer = create("DHudCountdown", frame)
timer:SetFont("FHUDElement")
local caption = create("DLabel", timer)
caption:SetFont("HudSelectionText")
ui.Popup(frame)
ui.Popup(frame)
assert(frame.reads == 1 and tab.font == normal and symbol.font == "Marlett")
assert(timer.font == font("DermaLarge") and caption.font == bold)
assert(ui.Label(frame, "हिन्दी", "DermaDefaultBold").font == bold)
assert(ui.Button(frame, "हिन्दी").font == normal)

-- An override without text masks the tooltip of the nearest parent.
assert(tooltipClass and tab.pnlTooltipPanelOverride == tooltipName)
local tip = create("DTooltip")
tooltipClass.Init(tip)
assert(tip.font == normal and tab:GetTooltip() == "हिन्दी")
assert(not image.pnlTooltipPanelOverride and not frame.pnlTooltipPanelOverride)
assert(custom.pnlTooltipPanelOverride == "CustomTooltip" and not content.pnlTooltipPanelOverride)
local late = ui.DefaultLabel(frame, "हिन्दी")
late:SetTooltip("हिन्दी")
assert(late.pnlTooltipPanelOverride == tooltipName)
late:SetTooltip(nil)
assert(not late.pnlTooltipPanelOverride)
late:SetTooltip("models/props_c17/Chair02a.mdl")
assert(not late.pnlTooltipPanelOverride)
late:SetTooltipPanelOverride("OtherTooltip")
late:SetTooltip("हिन्दी")
assert(late.pnlTooltipPanelOverride == "OtherTooltip")
assert(methods.SetTooltip == stockSetter and english.SetTooltip == stockSetter)

-- Combo menus open outside the window hierarchy. Catalog data also arrives
-- after the window has been built.
local menu = create("DMenu")
local option = create("DButton", menu)
ui.Control("DComboBox", frame):OnMenuOpened(menu)
assert(option.font == normal)
local list = ui.Control("DListView", frame)
assert(list:AddColumn().Header.font == normal and list:AddLine().cell.font == normal)
language = "fr"
assert(ui.Label(english, "Retour", "DermaDefaultBold").font == "DermaDefaultBold")
assert(ui.Button(english, "Fermer").font == "DermaDefault")
assert(count == 4, "language changes must not create more fonts")
print("PASS Hindi fonts, picker sample, stock menus, dynamic controls and language changes")
