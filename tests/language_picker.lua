-- Lua 5.4. Model a client with a French GMod installation and partial downloads.
local root = "addons/prophunt_original/gamemodes/prop_hunt/gamemode/"
local gm, queue, data, reads, saved = {PHDerma={}}, {}, {}, 0, "ar"
local preference = {value="auto"}
local change
function preference:GetString() return self.value end
function preference:SetString(value)
    local old = self.value
    self.value = value
    if change and value ~= old then change("ph_language", old, value) end
end
local env = setmetatable({
    GM=gm, GAMEMODE=gm,
    GetConVar=function(key)
        assert(key == "gmod_language")
        return {GetString=function() return "fr" end}
    end,
    CreateClientConVar=function(key, default, _, userInfo)
        assert(key == "ph_language" and default == "auto" and not userInfo)
        return preference
    end,
    cvars={AddChangeCallback=function(key, fn)
        assert(key == "ph_language")
        change = fn
    end},
    cookie={GetString=function() return saved end, Set=function(_, v) saved = v end},
    hook={
        Run=function(name) assert(name == "PHLanguageChanged") end,
        Add=function(event, id, fn) assert(event == "Think") queue[id] = fn end,
        Remove=function(event, id) assert(event == "Think") queue[id] = nil end
    },
    file={
        Find=function(pattern, realm)
            assert(realm == "GAME" and pattern:match("^resource/localization/[a-z%-]+/prophunt_%*%.properties$"))
            return {"prophunt_common.properties"}
        end,
        Read=function(path, realm)
            assert(realm == "GAME")
            reads = reads+1
            local source = assert(io.open("addons/prophunt_original/" .. path))
            local text = source:read("a")
            source:close()
            return text .. "\nprophunt.test.escape={1}\\:\\n{2}\n"
        end
    }
}, {__index=_G})
local function tick()
    assert(queue.PH_ApplyLanguage)()
    assert(not next(queue), "expected a single queued language refresh")
end
function gm:RefreshPropHuntHelp() self.title = self.PHText("common.hunters") end
function gm.PHDerma.Control(class)
    assert(class == "DComboBox")
    return {
        SetSortItems=function(_, sorted) assert(not sorted) end,
        AddChoice=function(self, label, code, current)
            if current then self.selected = code end
            data[#data+1] = code
            return #data
        end
    }
end
dofile("tests/support/localization.lua")(env, {["prophunt.common.hunters"]="Chasseurs"})
assert(loadfile(root .. "cl_language_picker.lua", "t", env))()
local T, visual = gm.PHText, gm.PHVisualText
assert(gm.PHLanguageCode() == "ar" and reads == 1)
assert(T("common.hunters") == "ﻥﻭﺩﺎﻴﺼﻟﺍ" and gm.PHIsRTL(T("common.hunters")))
assert(gm.PHLogicalText(T("common.hunters")) == "الصيادون")
assert(visual("لا") == "ﻻ" and visual("بلا") == "ﻼﺑ")
assert(visual("مُعطّل") == visual("معطل") and gm.PHLower("مُعطّل") == "معطل")
assert(visual("لعب [R]") == "[R] ﺐﻌﻟ")
assert(visual("لعب !rtd") == "!rtd ﺐﻌﻟ")
assert(T("test.escape", "100% {2}", "a") == "100% {2}:\na")
assert(T("picker.stats") == "Max health\nMaterial\nWeight")
env.changeLanguage()
assert(not next(queue), "GMod changes must not reset explicit overrides")
local picker = gm:CreatePHLanguagePicker({})
assert(#data == 35 and picker.selected == "ar")
for i=1,40 do picker:OnSelect(i, "", data[i%#data+1]) end
preference:SetString("hi")
assert(reads == 1 and saved == "hi" and gm.PHLanguageCode() == "ar")
tick()
assert(reads == 2 and gm.PHLanguageRevision == 1)
assert(gm.PHLanguageCode() == "hi" and gm.title == "िशकारी")
assert(gm.PHLogicalText(gm.title) == "शिकारी")
assert(visual("खिलाड़ी") == "िखलाड़ी" and visual("क्लिक") == "क्िलक")
assert(visual("फ़िल्म {1}") == "िफ़ल्म {1}")
preference:SetString("en")
tick()
assert(gm.title == "Hunters" and reads == 2)
preference:SetString("../../bad")
tick()
assert(gm.title == "Chasseurs" and saved == "auto" and reads == 2)
env.changeLanguage()
env.changeLanguage()
tick()
assert(gm.PHLanguageRevision == 4 and gm.PHLanguageCode() == "fr")
print("PASS local language selection, rapid changes, fallback, Arabic and Hindi")
