-- Keep native act verbs paired with the activities used for model previews.
-- The engine spells the commands for Beckon and Persistence "becon" and "pers".
local acts = {
    {verb="dance",    name="Dance",       activity=ACT_GMOD_TAUNT_DANCE},
    {verb="agree",    name="Agree",       activity=ACT_GMOD_GESTURE_AGREE},
    {verb="becon",    name="Beckon",      activity=ACT_GMOD_GESTURE_BECON},
    {verb="bow",      name="Bow",         activity=ACT_GMOD_GESTURE_BOW},
    {verb="cheer",    name="Cheer",       activity=ACT_GMOD_TAUNT_CHEER},
    {verb="disagree", name="Disagree",    activity=ACT_GMOD_GESTURE_DISAGREE},
    {verb="forward",  name="Forward",     activity=ACT_SIGNAL_FORWARD},
    {verb="group",    name="Group up",    activity=ACT_SIGNAL_GROUP},
    {verb="halt",     name="Halt",        activity=ACT_SIGNAL_HALT},
    {verb="laugh",    name="Laugh",       activity=ACT_GMOD_TAUNT_LAUGH},
    {verb="muscle",   name="Muscle",      activity=ACT_GMOD_TAUNT_MUSCLE},
    {verb="pers",     name="Persistence", activity=ACT_GMOD_TAUNT_PERSISTENCE},
    {verb="robot",    name="Robot",       activity=ACT_GMOD_TAUNT_ROBOT},
    {verb="salute",   name="Salute",      activity=ACT_GMOD_TAUNT_SALUTE},
    {verb="wave",     name="Wave",        activity=ACT_GMOD_GESTURE_WAVE},
    {verb="zombie",   name="Zombie",      activity=ACT_GMOD_GESTURE_TAUNT_ZOMBIE}
}
GM.PHTauntActs = acts

-- The server also uses these checks to authorize native act commands.
local T = GM.PHText
local function deny(key, reason)
    return false, T and T(key) or reason
end

-- Previewing never touches the live player. The hidden Prop owner and
-- the separately posed ph_prop must both stay out of native taunts.
function GM:CanPerformTauntAct(pl, index)
    local act = acts[index]
    if not act or not act.activity then return deny("picker.choose_act", "Choose an animation.") end
    if not self:FeatureEnabled("taunts") then return deny("picker.taunts_disabled", "Taunts are disabled.") end
    if not GetGlobalBool("InRound", false) or GetGlobalBool("IsEndOfGame", false)
        or not IsValid(pl) or not pl:IsPlayer() or not pl:Alive() or pl:IsObserver() then
        return deny("picker.join_act", "Join a round to perform an animation.")
    end
    if pl:Team() ~= TEAM_HUNTERS then return deny("picker.hunters_only", "Only Hunters can perform animations.") end
    if pl.PHHunterHiding or CurTime() < GetGlobalFloat("RoundStartTime", 0) + HUNTER_BLINDLOCK_TIME then
        return deny("picker.wait_release", "Wait for Hunter release.")
    end
    if pl:IsFrozen() then return deny("picker.wait_move", "Wait until you can move.") end
    if pl:IsPlayingTaunt() then return deny("picker.already_acting", "An animation is already playing.") end
    -- Some rigs resolve missing acts to the default sequence. Sequence
    -- zero is only valid when it actually carries the requested activity.
    local sequence = pl:SelectWeightedSequence(act.activity)
    if not sequence or sequence < 0 or pl:GetSequenceActivity(sequence) ~= act.activity
        or pl:SequenceDuration(sequence) <= 0 then
        return deny("picker.model_lacks", "Your model lacks this animation.")
    end
    return true
end

if SERVER then
    -- Menu clicks and typed act commands both reach this hook. Native
    -- animation playback is independent of sound and auto-taunt timers.
    function GM:PlayerShouldTaunt(pl, activity)
        for index, act in ipairs(acts) do
            if act.activity == activity then
                local allowed = self:CanPerformTauntAct(pl, index)
                return allowed
            end
        end
        return false
    end
end
