AddCSLuaFile()

local support = GetConVar("ph_rotation_support") or CreateConVar("ph_rotation_support", "1",
    {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY})
if CLIENT then return end

-- Only the owner needs to know the lock state. Send it on transitions,
-- including the initial unlocked state, never on the movement tick.
util.AddNetworkString("PH_RotationHUD")
function GM:SyncRotationHUD(pl)
    if pl:IsBot() then return end
    net.Start("PH_RotationHUD")
    net.WriteBool(pl.usesNewRotation)
    net.WriteBool(pl.lockRotation)
    net.Send(pl)
end

-- The class calls this once the owned disguise exists. No delayed work can
-- re-enable a disabled lock or run against a later life.
function GM:SetupPropRotation(pl)
    local prop = pl.ph_prop
    pl.lockRotation = false
    pl.usesNewRotation = support:GetBool()
    self:SyncRotationHUD(pl)
    if not pl.usesNewRotation and not prop.PHShape then
        -- A parented model follows the player's own lag compensation.
        prop:SetLagCompensated(false)
        prop:SetParent(pl)
        prop:SetLocalPos(vector_origin)
        prop:SetLocalAngles(angle_zero)
        return
    end

    -- A copied model must remain independent for accurate hit traces.
    if IsValid(prop:GetParent()) then prop:SetParent(nil) end
    prop:SetLagCompensated(true)
    self:UpdatePropPose(pl, prop)
    if pl.usesNewRotation then
        pl:ChatPrint("Press Reload to lock or unlock your rotation.")
    end
end

hook.Add("KeyPress", "PH_RotationLock", function(pl, key)
    if key ~= IN_RELOAD or not pl.usesNewRotation or not support:GetBool() or pl:Team() ~= TEAM_PROPS then return end
    local prop = pl.ph_prop
    if not pl:Alive() or pl:IsObserver() or not IsValid(prop) or prop:GetOwner() ~= pl then return end

    -- Freeze the last safe pose, even if the player is looking into a wall.
    pl.lockRotation = not pl.lockRotation
    GAMEMODE:SyncRotationHUD(pl)
    if not pl.lockRotation then
        GAMEMODE:UpdatePropPose(pl, prop)
    end
    pl:PrintMessage(HUD_PRINTCENTER, pl.lockRotation and "Rotation locked" or "Rotation unlocked")
end)

-- Use the native checks directly in the two per-tick loops. The iterator
-- avoids building a second player list just for Props.
local playerMeta, entity = FindMetaTable("Player"), FindMetaTable("Entity")
local valid = entity.IsValid
hook.Add("Think", "PROPHUNTROTHOOK_Think", function()
    -- The replicated setting can change without a server-side callback.
    local enabled = support:GetBool()
    for _, pl in player.Iterator() do
        local prop = pl.ph_prop
        if prop and playerMeta.Team(pl) == TEAM_PROPS and playerMeta.Alive(pl) and valid(prop) then
            if pl.usesNewRotation ~= enabled then
                GAMEMODE:SetupPropRotation(pl)
            elseif enabled or prop.PHShape then
                GAMEMODE:UpdatePropPose(pl, prop)
            end
        end
    end
end)

-- Follow the final player position without changing the accepted rotation.
hook.Add("PlayerPostThink", "PH_FollowAfterMove", function(pl)
    local prop = pl.ph_prop
    if not prop or not valid(prop) or not playerMeta.Alive(pl) or valid(entity.GetParent(prop)) then return end
    GAMEMODE:FollowPropPosition(pl, prop, prop.PHShape)
end)
