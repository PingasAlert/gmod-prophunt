-- Preview the player's rig on a separate client model. Selecting a row
-- never runs a command or changes the player or their disguise.
local T = GM.PHText
function GM:CreateTauntAnimation(parent, onSelect)
    local page = vgui.Create("DPanel", parent)
    local list = self.PHDerma.Control("DListView", page)
    local preview = vgui.Create("DModelPanel", page)
    local caption = vgui.Create("DLabel", page)
    page.list, page.preview = list, preview

    list:SetMultiSelect(false)
    list:SetDataHeight(20)
    list:AddColumn(T("picker.animation"))
    list:AddColumn(T("picker.length")):SetFixedWidth(72)
    preview:SetMouseInputEnabled(false)
    preview:SetKeyboardInputEnabled(false)
    preview:SetFOV(34)
    preview:SetVisible(false)
    caption:SetDark(true)
    caption:SetFont("DermaDefaultBold")
    caption:SetContentAlignment(5)
    caption:SetText("")

    local function active()
        local tab = parent:GetActiveTab()
        return IsValid(tab) and tab:GetPanel() == page
    end

    -- DModelPanel paints in 3D even during a property sheet transition.
    function preview:PreDrawModel()
        return active() and page.selected ~= nil
    end

    function preview:LayoutEntity(ent)
        -- A gesture normally stops on its final frame. Scrub the copy
        -- through the sequence at its native speed, then repeat.
        if page.selected then ent:SetCycle(((RealTime()-self.started) / self.duration) % 1) end
    end

    function page:Replay()
        local ent = preview:GetEntity()
        if not self.selected or not IsValid(ent) then return end
        preview.started = RealTime()
        ent:ResetSequence(preview.sequence)
        ent:SetCycle(0)
    end

    local function selectRow(row)
        page.selected = row and row.actIndex
        preview:SetVisible(row ~= nil)
        if row then
            preview.sequence, preview.duration = row.sequence, row.duration
            caption:SetText(row:GetColumnText(1))
            page:Replay()
        else
            caption:SetText(T("picker.no_acts"))
        end
        onSelect()
    end

    function list:OnRowSelected(id, row)
        if active() and self:GetLine(id) == row then selectRow(row) end
    end

    local acts = self.PHTauntActs
    function page:RefreshModel(path)
        if self.modelPath == path and IsValid(preview:GetEntity()) then return end
        list:Clear()
        list.VBar:SetScroll(0)
        self.modelPath = path
        if not path or not file.Exists(path, "GAME") or not util.GetModelInfo(path) then
            return selectRow(nil)
        end
        preview:SetModel(path)
        local ent = preview:GetEntity()
        if not IsValid(ent) then return selectRow(nil) end
        local low, high = ent:GetModelBounds()
        local z = (low.z + high.z) * 0.5
        local distance = math.max(60, high.z-low.z, high.x-low.x, high.y-low.y) * 2
        preview:SetLookAt(Vector(0, 0, z))
        preview:SetCamPos(Vector(distance, -distance*0.33, z+6))

        -- IDs differ between rigs. Keep the act index separate from the
        -- sorted row position and the model-specific animation sequence.
        local previous, dance, first
        for i, act in ipairs(acts) do
            local seq = act.activity and ent:SelectWeightedSequence(act.activity)
            local duration = seq and seq >= 0 and ent:SequenceDuration(seq)
            if duration and duration > 0 and ent:GetSequenceActivity(seq) == act.activity then
                local row = list:AddLine(T("picker.act." .. act.verb), ("%.1fs"):format(duration))
                row:SetSortValue(2, duration)
                row:SetTooltip("act " .. act.verb)
                row.actIndex, row.sequence, row.duration = i, seq, duration
                if i == self.selected then previous = row end
                if act.verb == "dance" then dance = row end
                first = first or row
            end
        end
        local row = previous or dance or first
        if row then row:SetSelected(true) end
        selectRow(row)
    end

    function page:PerformLayout(w, h)
        if w < 220 or h < 60 then return end
        local split = math.floor(w*0.44)
        list:SetPos(8, 8)
        list:SetSize(split-8, h-16)
        local width = w-split-16
        local size = math.min(width, h-38)
        preview:SetSize(size, size)
        preview:SetPos(split+8+math.floor((width-size)/2), 8+math.floor((h-38-size)/2))
        caption:SetPos(split+8, h-28)
        caption:SetSize(width, 20)
    end
    return page
end
