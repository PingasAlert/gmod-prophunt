local deadColor, teamColor = Color(255, 30, 40), Color(30, 160, 40)
local superColor, adminColor = Color(255, 202, 89), Color(113, 224, 194)

-- Leave message delivery to the server and let other chat hooks run first.
function GM:OnPlayerChat(pl, text, teamOnly, dead)
    if not self:FeatureEnabled("tags") or not IsValid(pl) or not pl:IsPlayer() then
        return self.BaseClass.OnPlayerChat(self, pl, text, teamOnly, dead)
    end

    local item = self.PHShop.items[pl:GetNWInt("PH_ShopTag", 0)]
    local tag = item and item.slot == "tag" and item
    local super = pl:IsSuperAdmin()
    local admin = not super and pl:IsAdmin()
    if not super and not admin and not tag then
        return self.BaseClass.OnPlayerChat(self, pl, text, teamOnly, dead)
    end

    -- Match base chat's localized markers, player formatting and Steam filter.
    local line = {}
    local function prefix(color, label)
        line[#line + 1] = color
        line[#line + 1] = label .. " "
    end
    if dead then prefix(deadColor, language.GetPhrase("chat.dead")) end
    if teamOnly then prefix(teamColor, language.GetPhrase("chat.team")) end
    if super then
        prefix(superColor, "[Superadmin]")
    elseif admin then
        prefix(adminColor, "[Admin]")
    end
    if tag then prefix(Color(unpack(tag.rgb)), "[" .. tag.name .. "]") end

    local context = bit.band(GetConVarNumber("cl_chatfilters"), 64) ~= 0
        and TEXT_FILTER_CHAT or TEXT_FILTER_GAME_CONTENT
    line[#line + 1] = pl
    line[#line + 1] = color_white
    line[#line + 1] = ": " .. util.FilterText(text, context, pl)
    chat.AddText(unpack(line))
    return true
end
