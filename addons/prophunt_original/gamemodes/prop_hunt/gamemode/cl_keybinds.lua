-- Local shortcuts only. Never rewrite a player's Garry's Mod bindings.
local T = GM.PHText
local keys = {}
GM.PHKeys = keys

local actions = {
    selector = {title = "common.selector", default = KEY_P, toggle = "ph_propselector_p_bind"},
    taunts = {title = "menu.key.taunts", default = KEY_C, toggle = "ulx_tauntmenu_c_bind"},
    sprays = {title = "common.sprays", default = KEY_G, toggle = "ph_sprays_bind"},
    previous = {title = "menu.key.previous", default = KEY_PAGEUP},
    next = {title = "menu.key.next", default = KEY_PAGEDOWN}
}
for id, action in pairs(actions) do
    action.key = CreateClientConVar("ph_key_" .. id, tostring(action.default), true, false)
    if action.toggle then
        action.enabled = CreateClientConVar(action.toggle, "1", true, false)
    end
end

local function keyboard(code)
    return type(code) == "number" and code > 0 and code <= KEY_LAST and code % 1 == 0
        and code ~= KEY_ESCAPE and code ~= KEY_BACKQUOTE and code ~= KEY_TAB
        and code ~= KEY_F1 and code ~= KEY_F2
end

function keys.Code(id)
    local action = actions[id]
    local code = action.key:GetInt()
    return keyboard(code) and code or action.default
end

function keys.Name(id)
    local code = keys.Code(id)
    if code == KEY_PAGEUP then return T("menu.key.page_up") end
    if code == KEY_PAGEDOWN then return T("menu.key.page_down") end
    local name = input.GetKeyName(code)
    return name and name:upper() or T("menu.key.unknown")
end

function keys.Sync(id)
    actions[id].down = input.IsKeyDown(keys.Code(id))
end

-- P and C have harmless stock bindings in Garry's Mod. Leave them in place.
local function conflict(id, code)
    for other, entry in pairs(actions) do
        if other ~= id and keys.Code(other) == code then
            return T("menu.key.conflict", keys.Name(other), T(entry.title))
        end
    end
    local cmd = input.LookupKeyBinding(code)
    if cmd and cmd ~= "" and not (code == KEY_P and cmd == "headtrack_reset_home_pos")
        and not (code == KEY_C and cmd == "+menu_context") then
        return T("menu.key.bound")
    end
end

function keys.Enabled(id)
    local enabled = actions[id].enabled
    if enabled and not enabled:GetBool() then return false end
    -- Native bindings can change independently. Never pin a menu without a return key.
    local problem = conflict(id, keys.Code(id))
    return not problem, problem
end

function keys.Label(id)
    local enabled, problem = keys.Enabled(id)
    if problem then return T("menu.key.used", keys.Name(id)), 0 end
    if not enabled then return T("menu.key.disabled"), 0 end
    return keys.Name(id), keys.Code(id)
end

function keys.Set(id, code)
    local action = actions[id]
    if code == 0 then
        if not action.enabled then return false, T("menu.key.required") end
        -- The checkbox in the corresponding menu can restore this same key.
        action.enabled:SetBool(false)
        return true
    end
    if not keyboard(code) or not input.GetKeyName(code) then
        return false, T("menu.key.invalid")
    end
    local problem = conflict(id, code)
    if problem then return false, problem end
    action.key:SetInt(code)
    if action.enabled then action.enabled:SetBool(true) end
    keys.Sync(id)
    return true
end

function keys.Reset()
    for id, action in pairs(actions) do
        action.key:SetInt(action.default)
        if action.enabled then action.enabled:SetBool(true) end
        keys.Sync(id)
    end
end

local function visible(panel)
    return IsValid(panel) and panel:IsVisible()
end

function keys.Pressed(id)
    -- Record the edge even if input is blocked. Holding a key through the
    -- end of chat or binding capture must never fire a deferred action.
    local action = actions[id]
    local code = keys.Code(id)
    local down = input.IsKeyDown(code)
    local pressed = down and not action.down
    action.down = down
    if not pressed or not keys.Enabled(id) or input.IsKeyTrapping()
        or gui.IsGameUIVisible() or gui.IsConsoleVisible() or (chat.IsOpen and chat.IsOpen())
        or visible(GAMEMODE.PHMainMenu) then return false end
    if action.enabled and (GAMEMODE.ScoreboardVisible or visible(g_ScoreBoard)) then return false end
    if id ~= "sprays" and visible(GAMEMODE.PHSprayMenu) then return false end
    local focus = vgui.GetKeyboardFocus()
    if IsValid(focus) then
        local class = focus:GetClassName()
        if class == "TextEntry" or class == "DTextEntry" then return false end
    end
    return true
end

-- The Controls tab uses the same labels and defaults as the input handlers.
function keys.Title(id) return T(actions[id].title) end
function keys.Default(id) return actions[id].default end
