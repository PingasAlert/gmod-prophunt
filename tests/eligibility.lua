-- Empty, disposable gm_flatgrass server only. See docs/disguises.md.
if not SERVER or not game.IsDedicated() then return end

local function inspect(pl)
    local gm, prop = GAMEMODE, pl.ph_prop
    local source = ents.Create("prop_physics")
    source:SetModel("models/props_junk/PopCan01a.mdl")
    source:SetPos(pl:GetPos() + Vector(0,0,150))
    source:Spawn()
    source:GetPhysicsObject():EnableMotion(false)
    pl:RemoveFlags(FL_DUCKING)
    assert(pl:IsOnGround() and not pl:Crouching())
    local model, hp, shape = prop:GetModel(), prop.health, prop.PHShape
    local function check(ok, name)
        print("[PH211] " .. (ok and "PASS " or "FAIL ") .. name)
    end
    local function unchanged()
        return prop:GetModel() == model and prop.health == hp and prop.PHShape == shape
    end

    local bans = BANNED_PROP_MODELS
    local id = #bans+1
    bans[id] = "  MODELS\\PROPS_JUNK//PopCan01a.MDL  "
    check(not gm:PlayerUse(pl, source) and unchanged(), "E respects normalized ban")
    check(not gm:TryPropDisguise(pl, source) and unchanged(), "direct copy respects normalized ban")
    bans[id] = source:GetModel()
    check(not gm:TryPropDisguise(pl, source) and unchanged(), "direct copy respects exact ban")
    bans[id] = nil
    source:SetNoDraw(true)
    check(not gm:TryPropDisguise(pl, source) and unchanged(), "hidden object")
    source:SetNoDraw(false)
    source:SetNotSolid(true)
    check(not gm:TryPropDisguise(pl, source) and unchanged(), "non-solid object")
    source:SetNotSolid(false)
    source:SetModelScale(2,0)
    check(not gm:TryPropDisguise(pl, source) and unchanged(), "unsupported scale")
    source:SetModelScale(1,0)
    check(gm:PlayerUse(pl, source) and prop:GetModel() == source:GetModel(), "ban removal and ordinary copy")
    local previous = prop.PHShape
    check(gm:PlayerUse(pl, source) and prop.PHShape == previous, "same model keeps disguise")
    source:Remove()
    check(not gm:TryPropDisguise(pl, source) and not gm:PlayerUse(pl, source), "removed source")
    check(not gm:TryPropDisguise(pl, prop), "cannot copy another disguise")
    local multi = ents.Create("prop_physics_multiplayer")
    multi:SetModel("models/props_c17/oildrum001.mdl")
    multi:SetPos(pl:GetPos() + Vector(0,0,150))
    multi:Spawn()
    check(gm:PlayerUse(pl, multi) and prop:GetModel() == multi:GetModel(), "multiplayer physics copy")
    multi:Remove()
    print("[PH211] DONE")
end

hook.Add("InitPostEntity","PH211",function()
    if GetHostName() ~= "PH-Eligibility-Test" or #player.GetAll() > 0 then return end
    if engine.ActiveGamemode() ~= "prop_hunt" or not GetConVar("sv_lan"):GetBool() then return end
    timer.Simple(1,function()
        if #player.GetAll() > 0 then return end
        player.CreateNextBot("CopyA")
        player.CreateNextBot("CopyB")
    end)
    timer.Create("PH211Ready",0.25,120,function()
        if #player.GetHumans()>0 then timer.Remove("PH211Ready") return end
        local pl = team.GetPlayers(TEAM_PROPS)[1]
        if not IsValid(pl) or not pl:IsBot() or not pl:Alive() or not pl:IsOnGround() then return end
        if not IsValid(pl.ph_prop) or not GAMEMODE:InRound() or not timer.Exists("RoundEndTimer") then return end
        timer.Remove("PH211Ready")
        inspect(pl)
    end)
end)
