-- Classic clips ship with Hide'n'Seek or appeared in its original lists.
-- Stock voices and effects play from the client's mounted game content.
local classic = {
    {"Boom Headshot", "taunts/boom_headshot.wav"},
    {"D'oh", "taunts/doh.wav"},
    {"Go Away", "taunts/go_away_or_i_shall.wav"},
    {"I'll Be Back", "taunts/ill_be_back.wav"},
    {"Negative", "taunts/negative.wav"},
    {"He Will Pay", "taunts/oh_yea_he_will_pay.wav"},
    {"I'll Tell You", "taunts/ok_i_will_tell_you.wav"},
    {"Please Come Again", "taunts/please_come_again.wav"},
    {"Threat Neutralized", "taunts/threat_neutralized.wav"},
    {"What Is Wrong With You", "taunts/what_is_wrong_with_you.wav"},
    {"Woohoo", "taunts/woohoo.wav"},
    {"You Don't Know the Power", "taunts/hunters/you_dont_know_the_power.wav"},
    {"You Underestimate the Power", "taunts/hunters/you_underestimate_the_power.wav"},
    {"Over Here", "vo/npc/male01/overhere01.wav"},
    {"Over There", "vo/npc/male01/overthere01.wav"},
    {"Barney Laughs", "vo/npc/barney/ba_laugh01.wav"}
}

local gmod = {
    {"A Little Help", "vo/npc/barney/ba_littlehelphere.wav"},
    {"Better Reload", "vo/npc/male01/youdbetterreload01.wav"},
    {"Excuse Me", "vo/npc/male01/excuseme01.wav"},
    {"Fantastic", "vo/npc/male01/fantastic01.wav"},
    {"Oh Dear", "vo/k_lab/kl_ohdear.wav"},
    {"Oh No", "vo/npc/female01/ohno.wav"},
    {"Up There", "vo/npc/female01/upthere01.wav"},
    {"Whoops", "vo/npc/female01/whoops01.wav"},
    {"Crow Call", "npc/crow/alert1.wav"},
    {"Dog Laughs", "npc/dog/dog_laugh1.wav"},
    {"Headcrab Alert", "npc/headcrab/alert1.wav"},
    {"Klaxon", "ambient/alarms/klaxon1.wav"},
    {"Rollermine Chirp", "npc/roller/mine/rmine_chirp_quest1.wav"},
    {"Seagull", "ambient/creatures/seagull_idle1.wav"},
    {"Teddy Bear", "ambient/creatures/teddy.wav"},
    {"Wrong Button", "buttons/button10.wav"}
}

-- An optional selection only filters discovered files. Never open a path from
-- JSON. The old loose folder and an add-on can share the same relative names.
local config = "prop_hunt/taunt_pack.json"
local function readPack()
    if not file.Exists(config, "DATA") then return {} end
    local raw = file.Read(config, "DATA")
    if not raw or #raw > 256 * 1024 or not raw:match("^%s*{") then return end
    local pack = util.JSONToTable(raw)
    if type(pack) ~= "table" then return end
    for k, v in pairs(pack) do
        if k == "custom" then
            if type(v) ~= "table" or #v > 512 then return end
            local selected = {}
            for i in pairs(v) do
                if type(i) ~= "number" or i < 1 or i > #v or i % 1 ~= 0 then return end
            end
            for i = 1, #v do
                local name = v[i]
                if type(name) ~= "string" or name == "" or #name > 244 or name:find("..", 1, true)
                    or name:find("[%c\\]") or name:sub(1,1) == "/" then return end
                selected[name:lower()] = true
            end
            pack.custom = selected
        elseif (k ~= "classic" and k ~= "gmod") or type(v) ~= "boolean" then
            return
        end
    end
    -- Creating a selection file opts out of automatic discovery. A missing
    -- selection must never open the menu to every installed sound.
    pack.custom = pack.custom or {}
    return pack
end

local pack = readPack()
if not pack then
    print("[PH Taunts] Invalid " .. config .. ". Using starter taunts only.")
    pack = {custom={}}
end
return {classic=pack.classic ~= false and classic or {}, gmod=pack.gmod ~= false and gmod or {},
    custom=pack.custom}
