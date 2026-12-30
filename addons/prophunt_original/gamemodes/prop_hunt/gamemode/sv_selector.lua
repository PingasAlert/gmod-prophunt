-- Native server side of the project's custom Prop Selector.
local changesPerRound = 5
local measurements = {}

-- Measure each bundled model once, in the background catalog queue.
-- No Spawn call, map interaction, or client-provided model paths.
function GM:SelectorModelInfo(model)
    if measurements[model] ~= nil then return measurements[model] or nil end
    measurements[model] = false
    if not util.IsValidModel(model) or not util.IsValidProp(model) then return end
    local sample = ents.Create("prop_physics")
    if not IsValid(sample) then return end
    sample:SetModel(model)
    sample:PhysicsInit(SOLID_VPHYSICS)
    local phys = sample:GetPhysicsObject()
    local volume = IsValid(phys) and phys:GetVolume()
    local low, high = sample:OBBMins(), sample:OBBMaxs()
    sample:Remove()
    if not volume or not (volume > 0 and volume < math.huge) then return end
    local info = {mins=low, maxs=high, size=high-low, volume=volume}
    measurements[model] = info
    return info
end

local function quota(gm, pl)
    gm.PHSelectorUses = gm.PHSelectorUses or {}
    local uses = gm.PHSelectorUses
    local id = gm:PropHuntAccountID(pl)
    if not id then return uses, pl end
    -- Authentication can finish after the player's first change.
    if uses[pl] then
        uses[id] = (uses[id] or 0) + uses[pl]
        uses[pl] = nil
    end
    return uses, id
end

hook.Add("PlayerAuthed", "PH_SelectorQuota", function(pl)
    if GAMEMODE.PHSelectorUses and GAMEMODE.PHSelectorUses[pl] then quota(GAMEMODE, pl) end
end)
hook.Add("PlayerDisconnected", "PH_SelectorQuota", function(pl)
    if GAMEMODE.PHSelectorUses then GAMEMODE.PHSelectorUses[pl] = nil end
end)

function GM:SelectorUsesLeft(pl)
    local uses, key = quota(self, pl)
    return math.max(0, changesPerRound - (uses[key] or 0))
end

function GM:CanUseSelector(pl)
    if not self:FeatureEnabled("selector") then return false, "The Prop Selector is disabled." end
    if not self:InRound() or not self:HasLiveDisguise(pl) then
        return false, "Only living Props can use the selector during a round."
    end
    if self:SelectorUsesLeft(pl) == 0 then return false, "No selector changes left this round." end
    if not pl:IsOnGround() or pl:Crouching() then return false, "Stand on the ground to change props." end
    return true
end

function GM:FinishSelectorChange(pl)
    local uses, key = quota(self, pl)
    uses[key] = (uses[key] or 0) + 1
    pl.PHSelectorOffer = nil
    local left = self:SelectorUsesLeft(pl)
    return true, "Selector changes left this round: " .. left, left
end

-- Keep one presentation snapshot, never a map entity or a player's choices.
-- The same model can have a different source after a replacement or cleanup.
local snapshot
local function unchanged(items)
    if not snapshot or #items ~= #snapshot.items then return false end
    for i, row in ipairs(items) do
        local old = snapshot.items[i]
        if row.model ~= old.model or row.name ~= old.name or row.health ~= old.health
            or row.weight ~= old.weight or row.material ~= old.material or row.lore ~= old.lore then
            return false
        end
    end
    return true
end

-- Every opening gets fresh IDs and authoritative sources. Without a client
-- acknowledgement this always returns the full, original compressed format.
function GM:PrepareSelector(pl, cachedID)
    if not self:FeatureEnabled("selector") then return nil, "The Prop Selector is disabled." end
    if not self:InRound() or not self:HasLiveDisguise(pl) then
        return nil, "Only living Props can open the selector during a round."
    end
    local items = self:BuildSelectorCatalog()
    if #items == 0 then return nil, "The prop list is loading. Please try again shortly." end
    local same = unchanged(items)
    local base = pl.PHLastSelectorID or 0
    local choices, id = {}, base
    for _, item in ipairs(items) do
        id = id % 65535 + 1
        choices[id] = {model=item.model, source=item.source}
        item.source = nil
        item.id = id
    end
    local payload
    if same and cachedID == base and pl.PHSelectorVersion == snapshot.version then
        payload = "" -- The client can renumber its own matching rows.
    elseif same and snapshot.base == base then
        payload = snapshot.payload
    else
        payload = util.Compress(util.TableToJSON(items))
        if not payload or #payload > 60000 then return nil, "The prop list is too large to send." end
        snapshot = {items=items, base=base, payload=payload, version=same and snapshot.version or {}}
    end
    pl.PHSelectorVersion = snapshot.version
    pl.PHLastSelectorID = id
    pl.PHSelectorOffer = {prop=pl.ph_prop, choices=choices}
    return payload
end

function GM:ChooseSelectorProp(pl, id)
    local ready, reason = self:CanUseSelector(pl)
    if not ready then return false, reason end
    local offer = pl.PHSelectorOffer
    local entry = offer and offer.prop == pl.ph_prop and offer.choices[id]
    if not entry then return false, "Reopen the selector to refresh your choices." end
    local model = entry.model
    local allowed, denied = self:IsDisguiseModelAllowed(model)
    if not allowed then return false, denied or "That prop is no longer available." end
    if pl.ph_prop:GetModel():lower() == model then return false, "You are already that prop." end

    local ok, message
    if entry.source ~= nil then
        if not IsValid(entry.source) or (entry.source:GetModel() or ""):lower() ~= model
            or not self:SelectedObjectFits(entry.source) then
            return false, "That map prop is no longer available."
        end
        ok, message = self:TryPropDisguise(pl, entry.source)
    else
        local info = self:SelectorModelInfo(model)
        if not info then return false, "That model is unavailable." end
        ok, message = self:ApplyDisguiseShape(pl, model, 0, info.mins, info.maxs, info.volume)
    end
    if not ok then return false, message end
    return self:FinishSelectorChange(pl)
end

util.AddNetworkString("PH_SelectorOpen")
util.AddNetworkString("PH_SelectorReuse")
util.AddNetworkString("PH_SelectorRequest")
util.AddNetworkString("PH_SelectorChoose")

-- Re-enabling the selector must not revive old offers or replenish uses.
hook.Add("PHFeatureChanged", "PH_Selector", function(key, enabled)
    if key ~= "selector" or enabled then return end
    snapshot = nil
    for _, pl in ipairs(player.GetAll()) do pl.PHSelectorOffer = nil end
end)

function GM:OpenSelector(pl, cachedID)
    if not IsValid(pl) or CurTime() < (pl.PHNextSelectorOpen or 0) then return end
    pl.PHNextSelectorOpen = CurTime() + 0.6
    local payload, reason = self:PrepareSelector(pl, cachedID)
    if not payload then self.PHPropNotice(pl, reason) return end
    net.Start(payload == "" and "PH_SelectorReuse" or "PH_SelectorOpen")
    net.WriteUInt(self:SelectorUsesLeft(pl), 8)
    if payload == "" then
        net.WriteUInt(cachedID, 16)
    else
        net.WriteUInt(#payload, 16)
        net.WriteData(payload, #payload)
    end
    net.Send(pl)
end

net.Receive("PH_SelectorRequest", function(bits, pl)
    if bits ~= 0 and bits ~= 16 then return end
    GAMEMODE:OpenSelector(pl, bits == 16 and net.ReadUInt(16) or nil)
end)
concommand.Add("ph_propselector", function(pl) GAMEMODE:OpenSelector(pl) end)
hook.Add("PlayerSay", "PH_SelectorChat", function(pl, text)
    local command = text:lower():Trim()
    if command == "!propselector" or command == "!phepropselector" then
        GAMEMODE:OpenSelector(pl)
        return ""
    end
end)

local function request(pl, action, arg)
    if not IsValid(pl) or CurTime() < (pl.PHNextSelectorAction or 0) then return end
    pl.PHNextSelectorAction = CurTime() + 0.25
    local changed, message, left = action(GAMEMODE, pl, arg)
    if changed and left then GAMEMODE.PHNotice(pl, "notices.selector_left", left)
    elseif message then GAMEMODE.PHPropNotice(pl, message) end
end

net.Receive("PH_SelectorChoose", function(bits, pl)
    if bits == 16 then request(pl, GAMEMODE.ChooseSelectorProp, net.ReadUInt(16)) end
end)

-- Resolve aim on the server for both the button and the two shortcuts.
-- A client cannot supply a destination, trace result, or entity index.
function GM:ReplaceLookedAtProp(pl)
    local ready, reason = self:CanUseSelector(pl)
    if not ready then return false, reason end
    local eye = pl:EyePos()
    local trace = util.TraceLine({
        start=eye, endpos=eye + pl:EyeAngles():Forward()*160,
        filter={pl, pl.ph_prop}, mask=MASK_SOLID
    })
    local target = trace.Entity
    local volume, why = self:DisguiseSourceVolume(target)
    if not volume then return false, why or "Look directly at a nearby physics prop." end
    if not self:SelectedObjectFits(target) then
        return false, "That object is outside the selector's limits."
    end
    if IsValid(target:GetOwner()) or IsValid(target:GetParent()) or target:GetName() ~= ""
        or #target:GetChildren() > 0 or target:IsPlayerHolding() or constraint.HasConstraints(target)
        or (target.CPPIGetOwner and IsValid(target:CPPIGetOwner())) then
        return false, "That object is owned or attached to something."
    end
    if target:GetUp().z < 0.999 or target:GetVelocity():LengthSqr() > 4
        or target:GetPhysicsObject():GetAngleVelocity():LengthSqr() > 4 then
        return false, "Choose a stationary, upright prop."
    end
    if target:GetColor().a < 255 then return false, "Choose an opaque prop." end

    local ok, message = self:ApplyDisguiseShape(pl, target:GetModel(), target:GetSkin(),
        target:OBBMins(), target:OBBMaxs(), volume, target)
    if not ok then return false, message end
    target:Remove()
    if pl.usesNewRotation and not pl.lockRotation then
        pl.lockRotation = true
        self:SyncRotationHUD(pl)
    end
    return self:FinishSelectorChange(pl)
end

util.AddNetworkString("PH_SelectorReplace")
util.AddNetworkString("PH_SelectorReset")
net.Receive("PH_SelectorReset", function(bits, pl)
    if bits == 0 then request(pl, GAMEMODE.ResetDefaultProp) end
end)
local function replace(pl)
    request(pl, GAMEMODE.ReplaceLookedAtProp)
end
net.Receive("PH_SelectorReplace", function(bits, pl)
    if bits == 0 then replace(pl) end
end)
concommand.Add("phe_replaceprop", replace)
hook.Add("KeyPress", "PH_ReplaceShortcut", function(pl, key)
    if (key == IN_USE or key == IN_ATTACK) and pl:KeyDown(IN_WALK) and pl:Team() == TEAM_PROPS
        and GAMEMODE:FeatureEnabled("selector") then
        replace(pl)
    end
end)
