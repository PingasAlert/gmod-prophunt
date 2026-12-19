-- Keep the last confirmed state on the player across client Lua refreshes.
net.Receive("PH_RotationHUD", function()
    local enabled, locked = net.ReadBool(), net.ReadBool()
    local pl = LocalPlayer()
    if not IsValid(pl) then return end
    pl.PHRotationEnabled = enabled
    pl.PHRotationLocked = locked
end)

-- Stock ClientScheme.res: BgColorHud, FgColorHud and DamagedFg.
local background = Color(0, 0, 0, 90)
local amber = Color(255, 220, 0, 220)
local red = Color(180, 0, 0, 230)
local muted = Color(189, 196, 199)

-- Cache the circular arrow and shackle as convex strips. The two silhouettes
-- keep the state readable independently of the highlight color.
local function makeIcon(x, y, size, locked)
    local parts = {}
    local s = size / 48
    local function point(u, v)
        return {x=x+u*s, y=y+v*s}
    end
    local function arc(cx, cy, radius, width, first, last, steps)
        local a, b
        for i=0,steps do
            local angle = math.rad(first + (last-first)*i/steps)
            local c, d = math.cos(angle), math.sin(angle)
            local outer = point(cx+radius*c, cy+radius*d)
            local inner = point(cx+(radius-width)*c, cy+(radius-width)*d)
            if a then parts[#parts+1] = {a, outer, inner, b} end
            a, b = outer, inner
        end
    end
    arc(0, 0, 22, 3.5, -55, 240, 34)
    parts[#parts+1] = {point(-15,-21), point(-3,-22), point(-9,-12)}
    local top = locked and -4 or -8
    arc(0, top, 7, 3, 180, 360, 12)
    local function bar(left, upper, right, lower)
        parts[#parts+1] = {point(left,upper), point(right,upper), point(right,lower), point(left,lower)}
    end
    bar(-7, top, -4, 0)
    bar(4, top, 7, locked and 0 or -6)
    bar(-9, -1, 9, 11)
    return parts
end

-- The stock health panel spans x=16..118 and y=432..468 in the
-- 480-high Source HUD. Leave the health text and damage effects intact.
local layout
local function measure(w, h, barWidth)
    local scale = h / 480
    local size = math.Round(36 * scale)
    local x = math.Round(120 * scale)
    local y = h - math.Round(48 * scale)
    -- Use the width of the original bar, including the current round digits.
    if x + size > (w - barWidth)/2 - 8 then
        x = math.Round(118 * scale) - size
        y = y - size - math.Round(2 * scale)
    end
    local cx, cy = x + size/2, y + size/2
    return {w=w, h=h, barWidth=barWidth, x=x, y=y, size=size,
        open=makeIcon(cx,cy,size*0.68,false), closed=makeIcon(cx,cy,size*0.68,true)}
end

hook.Add("HUDPaint", "PH_RotationHUD", function()
    local pl = LocalPlayer()
    if not IsValid(pl) or not pl.PHRotationEnabled or pl:Team() ~= TEAM_PROPS then return end
    if not pl:Alive() or pl:IsObserver() or not hook.Run("HUDShouldDraw", "CHudHealth") then return end

    local w, h = ScrW(), ScrH()
    local barWidth = IsValid(g_FrettaHUD) and g_FrettaHUD.BottomWidth or 364
    if not layout or layout.w ~= w or layout.h ~= h or layout.barWidth ~= barWidth then
        layout = measure(w,h,barWidth)
    end
    draw.RoundedBox(8, layout.x, layout.y, layout.size, layout.size, background)
    draw.NoTexture()
    local locked = pl.PHRotationLocked
    local healthColor = pl:Health() < 20 and red or amber
    surface.SetDrawColor(locked and healthColor or muted)
    for _, part in ipairs(locked and layout.closed or layout.open) do
        surface.DrawPoly(part)
    end
end)
