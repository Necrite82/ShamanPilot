local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- The enemy scan: what a target's spells mean for your totems. The data says
-- which spells an enemy casts; the hint only recommends, you still drop
-- every totem yourself.

-- per trait: the slot, the totem that answers it and how to say it
local ADVICE = {
    { trait = "f", slot = 2, totem = "Tremor Totem", text = "Fear, charm or sleep" },
    { trait = "p", slot = 3, totem = "Poison Cleansing Totem", text = "Poison" },
    { trait = "d", slot = 3, totem = "Disease Cleansing Totem", text = "Disease" },
    { trait = "F", slot = 3, totem = "Fire Resistance Totem", text = "Fire damage" },
    { trait = "R", slot = 1, totem = "Frost Resistance Totem", text = "Frost damage" },
    { trait = "N", slot = 4, totem = "Nature Resistance Totem", text = "Nature damage" },
    { trait = "C", slot = 4, totem = "Grounding Totem", text = "Casts damage spells" },
}

function SP.NpcID(unit)
    local guid = SP.Text(Call(UnitGUID, unit))
    return guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

-- the advice for one enemy: one line per trait, the first answer per slot wins
function SP.EnemyAdvice(npc)
    local data = npc and SP.Enemies[npc]
    if not data then return end
    local lines, taken = {}, {}
    for _, rule in ipairs(ADVICE) do
        if data[1]:find(rule.trait, 1, true) then
            local entry = SP.Entry(rule.totem)
            local _, id = SP.KnownRank(entry)
            local line = { trait = rule.trait, slot = rule.slot, entry = entry, known = id ~= nil, text = rule.text }
            if not taken[rule.slot] and id then
                taken[rule.slot] = true
                line.used = true
            end
            lines[#lines + 1] = line
        end
    end
    local spells = {}
    for _, spell in ipairs(data[2]) do spells[#spells + 1] = SP.SpellName(spell, tostring(spell)) end
    return { lines = lines, spells = spells }
end

local SCAN = "scan"

-- Build the enemy set: the active set, with the recommended totems you know
-- in their slots, and make it the active set. Out of combat only.
function SP.ApplyEnemySet(npc, name)
    if SP.InCombat() then SP.Print(L("Not possible in combat")) return false end
    local advice = SP.EnemyAdvice(npc)
    if not advice then return false end
    local base = SP.ActiveSet() == SCAN and (SP.db.scanBase or "solo") or SP.ActiveSet()
    SP.db.scanBase = base
    local picks = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local entry = SP.ChosenTotem(slot, base)
        picks[slot] = entry and entry.name
    end
    for _, line in ipairs(advice.lines) do
        if line.used then picks[line.slot] = line.entry.name end
    end
    local exists = SP.SetEntry(SCAN)
    if not exists then
        if #SP.Sets >= SP.MAX_SETS then SP.Print(L("All eight sets are in use. Remove one to use the enemy set.")) return false end
        table.insert(SP.db.customSets, { key = SCAN, name = L("Enemy") })
        SP.RebuildSets()
    end
    SP.db.sets[SCAN] = picks
    SP.db.scanTarget = name
    SP.db.activeSet = SCAN
    SP.SettingsChanged()
    SP.Print(string.format(L("Enemy set ready for %s."), name or "?"))
    return true
end

----------------------------------------------------------------------
-- the hint next to the bars
----------------------------------------------------------------------

local hint

local function paint(npc, name)
    if not SP.db.enemyScan then hint:Hide() return end
    local advice = SP.EnemyAdvice(npc)
    hint.npc, hint.name = npc, name
    hint.title:SetText(name or "")
    -- nothing to answer: say so briefly, so the scan never looks broken
    if not advice then
        hint.body:SetText(L("Nothing special, your set fits."))
        hint.spells = nil
        hint.apply:Hide()
        hint:SetHeight(46 + (hint.body:GetStringHeight() or 14))
        hint:Show()
        return
    end
    hint.apply:Show()
    local parts = {}
    for _, line in ipairs(advice.lines) do
        local totem = SP.DisplayName(line.entry)
        local color = line.known and "|cff8dd8aa" or "|cffa9adb6"
        parts[#parts + 1] = L(line.text) .. ": " .. color .. totem .. (line.known and "" or (" (" .. string.format(L("from level %d"), SP.FirstLevel(line.entry)) .. ")")) .. "|r"
    end
    hint.body:SetText(table.concat(parts, "\n"))
    hint.spells = advice.spells
    local any = false
    for _, line in ipairs(advice.lines) do any = any or line.used end
    hint.apply:SetEnabled(any and not SP.InCombat())
    hint:SetHeight(46 + (hint.body:GetStringHeight() or 14))
    hint:Show()
end

function SP.RefreshScan()
    if not hint then return end
    local hostile = Call(UnitCanAttack, "player", "target")
    local npc = hostile and SP.NpcID("target")
    if not npc then hint:Hide() return end
    paint(npc, SP.Text(Call(UnitName, "target")))
end

-- for /spilot debug
function SP.ScanDebug()
    local guid = SP.Text(Call(UnitGUID, "target"))
    local npc = SP.NpcID("target")
    local data = npc and SP.Enemies[npc]
    SP.Print(string.format("target %s · npc %s · hostile %s · data %s · scan %s", tostring(guid), tostring(npc),
        tostring(Call(UnitCanAttack, "player", "target")), data and data[1] or "none", tostring(SP.db.enemyScan)))
end

function SP.PlaceScan()
    if not hint then return end
    hint:ClearAllPoints()
    local spot = SP.db.scanPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        hint:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        hint:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 260)
    end
end

function SP.CreateScanHint()
    hint = CreateFrame("Frame", "ShamanPilotScan", UIParent, "BackdropTemplate")
    hint:SetSize(250, 60)
    hint:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    hint:SetBackdropColor(.08, .1, .13, .92)
    hint:SetBackdropBorderColor(.94, .82, .54, .8)
    hint:SetClampedToScreen(true)
    hint:SetMovable(true)
    hint:EnableMouse(true)
    hint:RegisterForDrag("LeftButton")
    SP.PlaceScan()
    hint:SetScript("OnDragStart", function(self) if not SP.db.lockBar then self:StartMoving() end end)
    hint:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.scanPosition = { point, relative, x, y }
    end)
    hint:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Enemy scan"))
        GameTooltip:AddLine(L("From the spells this enemy casts (ForeverDB). A recommendation, not a must."), .8, .83, .86, true)
        if self.spells and #self.spells > 0 then GameTooltip:AddLine(table.concat(self.spells, ", "), .94, .82, .54, true) end
        GameTooltip:Show()
    end)
    hint:SetScript("OnLeave", GameTooltip_Hide)
    hint.label = hint:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint.label:SetPoint("TOPLEFT", 8, -6)
    hint.label:SetText(L("Enemy scan"))
    hint.title = hint:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hint.title:SetPoint("TOPLEFT", hint.label, "BOTTOMLEFT", 0, -2)
    hint.title:SetPoint("RIGHT", -96, 0)
    hint.title:SetJustifyH("LEFT")
    hint.title:SetWordWrap(false)
    hint.body = hint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint.body:SetPoint("TOPLEFT", hint.title, "BOTTOMLEFT", 0, -4)
    hint.body:SetWidth(234)
    hint.body:SetJustifyH("LEFT")
    hint.body:SetSpacing(2)
    hint.apply = CreateFrame("Button", nil, hint, "UIPanelButtonTemplate")
    hint.apply:SetSize(88, 20)
    hint.apply:SetPoint("TOPRIGHT", -6, -6)
    hint.apply:SetText(L("Use as set"))
    local words = hint.apply:GetFontString()
    local wide = words and SP.Number(SP.Call(words.GetStringWidth, words))
    if wide then
        hint.apply:SetWidth(math.max(88, math.floor(wide + 18)))
        hint.title:SetPoint("RIGHT", -(hint.apply:GetWidth() or 88) - 8, 0)
    end
    hint.apply:SetScript("OnClick", function() SP.ApplyEnemySet(hint.npc, hint.name) end)
    hint:Hide()
end
