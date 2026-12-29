local _, SP = ...
local L, fmt = SP.L, string.format

-- The window in Blizzard's look, the same as HunterPilot's: tabs below the
-- frame, the pages of the open tab as red buttons in the header and the
-- settings behind the gear.
local W, H, HEADER = 626, 535, 80
local palette = {
    window = { .082, .094, .114 }, panel = { .102, .122, .153 }, raised = { .137, .165, .200 },
    border = { .188, .216, .255 }, gold = { .937, .816, .541 }, muted = { .663, .678, .714 },
    green = { .553, .847, .667 }, red = { .96, .45, .42 }, blue = { .66, .8, 1 },
}
local white = "Interface\\Buttons\\WHITE8X8"
local icon = "Interface\\AddOns\\ShamanPilot\\Media\\ShamanPilot"
local backdrop = { bgFile = white, edgeFile = white, edgeSize = 1 }
local U = { rows = {}, page = "totems" }

local AREAS = {
    { key = "totems", label = "Totems", subs = { { "Solo", "totems", "solo" }, { "Group", "totems", "group" }, { "Healing", "totems", "heal" } } },
    { key = "weapons", label = "Weapon & shield", subs = { { "Weapon & shield", "weapons" } } },
    { key = "quests", label = "Quests", subs = { { "Class quests", "quests" } } },
    { key = "trainer", label = "Trainer", subs = { { "Next ranks", "trainer", "next" }, { "All ranks", "trainer", "all" } } },
    { key = "enemies", label = "Enemies", subs = { { "Target", "enemies", "target" }, { "Dungeons", "enemies", "dungeon" }, { "Raid", "enemies", "raid" } } },
    { key = "talents", label = "Talents", subs = { { "Leveling", "talents", "leveling" }, { "Dungeons", "talents", "dungeon" }, { "Raid", "talents", "raid" } } },
}
local SETTINGS = { { "General", "general" }, { "Totem bar", "bar" }, { "Alerts", "alerts" }, { "Extras", "extras" } }
-- only with the file behind it (see part() in Core.lua)
if SP.CreateBalance then table.insert(AREAS, 2, { key = "balance", label = "Balance", subs = { { "Balance", "balance" } } }) end
if SP.ShowGearSheet then
    local subs = {}
    for index, spec in ipairs(SP.GearSpecs) do subs[index] = { spec, "gear", spec } end
    if SP.SetPath then
        for _, sub in ipairs({ { "Tier 0.5", "sets", "path" }, { "Materials", "sets", "materials" }, { "Tier 1", "sets", "tier1" } }) do subs[#subs + 1] = sub end
    end
    table.insert(AREAS, 4, { key = "gear", label = "Gear", subs = subs })
end

local function tint(object, color)
    object:SetTextColor(color[1], color[2], color[3])
end

-- the dark blue-grey turned into a warm brown, for Blizzard's frame
local function warm(color)
    if color[3] > color[1] then return { color[3], color[2], color[1] } end
    return color
end

local function inWindow(frame)
    local parent = frame
    while parent do
        if parent == U.window then return true end
        parent = parent.GetParent and parent:GetParent() or nil
    end
    return false
end

local function shade(frame, color)
    local border, alpha = palette.border, 1
    if frame.inWindow == nil then frame.inWindow = inWindow(frame) end
    if frame.inWindow then color, border, alpha = warm(color), warm(border), .88 end
    frame:SetBackdropColor(color[1], color[2], color[3], alpha)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end

local function surface(kind, parent, name)
    local frame = CreateFrame(kind, name, parent, "BackdropTemplate")
    frame:SetBackdrop(backdrop)
    shade(frame, palette.panel)
    return frame
end

local function font(parent, template, x, y, width)
    local label = parent:CreateFontString(nil, "OVERLAY", template)
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    return label
end

-- Blizzard's red panel button, drawn in three parts so it stretches to any width
local RED = "Interface\\Buttons\\UI-Panel-Button-"
local RED_PARTS = { { 0, .09375 }, { .09375, .53125 }, { .53125, .625 } }

local function redButton(btn, pressed)
    if not btn.redParts then
        local parts = {}
        for i = 1, 3 do parts[i] = btn:CreateTexture(nil, "BACKGROUND", nil, 1) end
        parts[1]:SetPoint("TOPLEFT", btn, "TOPLEFT") parts[1]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT") parts[1]:SetWidth(12)
        parts[3]:SetPoint("TOPRIGHT", btn, "TOPRIGHT") parts[3]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT") parts[3]:SetWidth(12)
        parts[2]:SetPoint("TOPLEFT", parts[1], "TOPRIGHT") parts[2]:SetPoint("BOTTOMRIGHT", parts[3], "BOTTOMLEFT")
        btn.redParts = parts
        local glow = btn:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAllPoints(btn)
        glow:SetTexture(RED .. "Highlight")
        glow:SetTexCoord(0, .625, 0, .6875)
        glow:SetBlendMode("ADD")
        btn:SetBackdropColor(0, 0, 0, 0)
        btn:SetBackdropBorderColor(0, 0, 0, 0)
    end
    local file = RED .. (pressed and "Down" or "Up")
    for i, part in ipairs(btn.redParts) do
        part:SetTexture(file)
        part:SetTexCoord(RED_PARTS[i][1], RED_PARTS[i][2], 0, .6875)
    end
    local label = btn:GetFontString()
    if label then
        if pressed then label:SetTextColor(1, 1, 1) else tint(label, palette.gold) end
    end
end

local function button(parent, width, height, text, action)
    local btn = surface("Button", parent)
    btn:SetSize(width, height)
    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetAllPoints()
    btn:SetFontString(label)
    btn:SetText(text)
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetScript("OnClick", action)
    redButton(btn, false)
    return btn
end

local function tooltip(owner, data)
    if not GameTooltip or not data then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if data.item and GameTooltip.SetItemByID then
        pcall(GameTooltip.SetItemByID, GameTooltip, data.item)
    elseif data.spell and GameTooltip.SetSpellByID then
        pcall(GameTooltip.SetSpellByID, GameTooltip, data.spell)
    else
        GameTooltip:SetText(data.title or "ShamanPilot")
    end
    if data.detail and data.detail ~= "" then GameTooltip:AddLine(data.detail, .8, .83, .86, true) end
    GameTooltip:Show()
end

local function hideTooltip()
    if GameTooltip then GameTooltip:Hide() end
end

local function row(title, detail, options)
    options = options or {}
    U.used = U.used + 1
    local btn = U.rows[U.used]
    if not btn then
        btn = surface("Button", U.body)
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetSize(30, 30)
        btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 8, -7)
        btn.icon:SetTexCoord(.08, .92, .08, .92)
        btn.title = font(btn, "GameFontHighlight", 10, 10, U.contentWidth - 20)
        btn.detail = font(btn, "GameFontHighlightSmall", 10, 29, U.contentWidth - 20)
        btn.detail:SetSpacing(3)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:SetScript("OnClick", function(self) if self.action then self.action() end end)
        btn:SetScript("OnEnter", function(self) if self.tip then tooltip(self, self.tip) end end)
        btn:SetScript("OnLeave", hideTooltip)
        U.rows[U.used] = btn
    end
    local inset = options.inset or 0
    local rowWidth = U.contentWidth - inset
    local left = options.icon and 46 or 10
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", U.body, "TOPLEFT", inset, -U.y)
    btn.icon:SetShown(options.icon ~= nil)
    if options.icon then
        btn.icon:SetTexture(options.icon)
        btn.icon:SetDesaturated(options.dim == true)
    end
    local width = rowWidth - left - 10 - (options.button and 140 or 0) - (options.value and 110 or 0)
    btn.title:ClearAllPoints()
    btn.title:SetPoint("TOPLEFT", btn, "TOPLEFT", left, -10)
    btn.title:SetWidth(width)
    btn.detail:SetWidth(width)
    btn.title:SetText(title)
    tint(btn.title, options.color or palette.gold)
    btn.detail:SetText(detail or "")
    tint(btn.detail, options.detailColor or palette.muted)
    btn.detail:ClearAllPoints()
    local titleHeight = math.max(15, btn.title:GetStringHeight() or 0)
    btn.detail:SetPoint("TOPLEFT", btn, "TOPLEFT", left, -(titleHeight + 15))
    local detailHeight = detail and detail ~= "" and math.max(13, btn.detail:GetStringHeight() or 0) + 3 or 0
    local height = math.max(titleHeight + detailHeight + 24, options.icon and 44 or 0)

    if options.value then
        btn.value = btn.value or font(btn, "GameFontHighlightSmall", 0, 0, 110)
        btn.value:ClearAllPoints()
        btn.value:SetPoint("RIGHT", btn, "RIGHT", options.button and -150 or -12, 0)
        btn.value:SetJustifyH("RIGHT")
        btn.value:SetText(options.value)
        tint(btn.value, options.valueColor or palette.muted)
        btn.value:Show()
    elseif btn.value then
        btn.value:Hide()
    end
    if options.button then
        if not btn.control then
            btn.control = button(btn, 132, 24, "", function(self) if self.action then self.action() end end)
            btn.control:SetPoint("RIGHT", btn, "RIGHT", -9, 0)
        end
        btn.control.action = options.action
        btn.control:SetText(options.button)
        redButton(btn.control, options.pressed == true)
        btn.control:Show()
        height = math.max(height, 42)
    elseif btn.control then
        btn.control:Hide()
        btn.control.action = nil
    end
    btn:SetSize(rowWidth, height)
    btn.action, btn.tip = not options.button and options.action or nil, options.tip
    shade(btn, options.selected and palette.raised or palette.panel)
    if options.section then
        btn:SetBackdropColor(0, 0, 0, 0)
        btn:SetBackdropBorderColor(0, 0, 0, 0)
    end
    btn:Show()
    U.y = U.y + height + 6
    return btn
end

local function section(title, detail, color)
    row(title, detail, { section = true, color = color })
end

local function settingToggle(key, label, detail)
    row((SP.db[key] and "[x] " or "[ ] ") .. L(label), detail and L(detail), {
        selected = SP.db[key], action = function()
            SP.db[key] = not SP.db[key]
            SP.SettingsChanged()
        end,
    })
end

----------------------------------------------------------------------
-- pages
----------------------------------------------------------------------

-- asks for a set name; "data" says what to do with it
local function askName(text, current, done)
    StaticPopupDialogs.SHAMANPILOT_SET_NAME = StaticPopupDialogs.SHAMANPILOT_SET_NAME or {
        text = "%s", button1 = ACCEPT or "OK", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 24,
        timeout = 0, whileDead = true, hideOnEscape = true,
        OnShow = function(self, data)
            local box = self.editBox or self.EditBox
            if box then box:SetText(data.current or "") box:HighlightText() end
        end,
        OnAccept = function(self, data)
            local box = self.editBox or self.EditBox
            data.done(box and box:GetText())
        end,
        EditBoxOnEnterPressed = function(self)
            local popup = self:GetParent()
            popup.data.done(self:GetText())
            popup:Hide()
        end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    }
    StaticPopup_Show("SHAMANPILOT_SET_NAME", text, nil, { current = current, done = done })
end

local function confirm(text, done)
    StaticPopupDialogs.SHAMANPILOT_CONFIRM = StaticPopupDialogs.SHAMANPILOT_CONFIRM or {
        text = "%s", button1 = YES or "Yes", button2 = NO or "No", timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, data) data.done() end,
    }
    StaticPopup_Show("SHAMANPILOT_CONFIRM", text, nil, { done = done })
end

local function setRows(set)
    local entry = SP.SetEntry(set)
    if entry and entry.custom then
        row(L("Your own set"), L("Rename it or remove it. Its totems are picked below."), {
            button = L("Rename"), action = function()
                askName(L("New name for the set"), entry[2], function(text)
                    SP.RenameSet(set, SP.Text(text))
                    SP.SettingsChanged()
                end)
            end,
        })
        row(fmt(L("Remove \"%s\""), entry[2]), nil, {
            button = L("Remove"), action = function()
                if SP.InCombat() then SP.Print(L("Not possible in combat")) return end
                confirm(fmt(L("Remove the set \"%s\"?"), entry[2]), function()
                    SP.RemoveSet(set)
                    U.set = SP.ActiveSet()
                    SP.SettingsChanged()
                end)
            end,
        })
    end
    if #SP.Sets < SP.MAX_SETS then
        row(L("New set"), fmt(L("For a situation of your own, e.g. AoE or a boss. %d of %d sets in use."), #SP.Sets, SP.MAX_SETS), {
            button = L("Create set"), action = function()
                if SP.InCombat() then SP.Print(L("Not possible in combat")) return end
                askName(L("Name for the new set"), "", function(text)
                    local key = SP.AddSet(SP.Text(text))
                    if key then U.set = key end
                    SP.SettingsChanged()
                end)
            end,
        })
    end
end

local function totemsPage()
    local set = U.set or SP.ActiveSet()
    local _, call = SP.CallBySet(set)
    if not call and not SP.SetEntry(set) then set = SP.ActiveSet() U.set = set end
    local active = set == SP.ActiveSet()
    local chosen = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local entry = SP.ChosenTotem(slot, set)
        chosen[#chosen + 1] = SP.ElementName(slot) .. ": " .. (entry and SP.DisplayName(entry) or "–")
    end
    if call then
        -- no set to switch to: this call always drops these four
        local level = SP.Knows(call.spell) and "" or " (" .. fmt(L("from level %d"), call.level) .. ")"
        row(SP.CallName(call) .. level, table.concat(chosen, " · "))
        row(L("Its own four totems"), L("Dropped together by this call, whatever set is active."))
    else
        row(fmt(L("Set: %s"), SP.SetName(SP.SetEntry(set))), table.concat(chosen, " · "), {
            button = active and L("Active set") or L("Use this set"), pressed = active,
            action = function()
                SP.db.activeSet = set
                SP.SettingsChanged()
            end,
        })
        setRows(set)
    end
    for _, slot in ipairs(SP.SlotOrder) do
        local color = SP.Elements[slot].color
        section(SP.ElementName(slot), nil, color)
        local picked = SP.ChosenTotem(slot, set)
        for _, entry in ipairs(SP.TotemsFor(slot)) do
            local rank, id = SP.KnownRank(entry)
            local detail
            if rank then detail = fmt(L("Rank %d"), rank)
            elseif entry.talent then detail = L("Needs the talent")
            elseif (SP.Number(SP.Call(UnitLevel, "player")) or 1) >= SP.FirstLevel(entry) then detail = L("learn at the trainer")
            else detail = fmt(L("from level %d"), SP.FirstLevel(entry)) end
            local isPicked = picked == entry
            row(SP.DisplayName(entry), detail, {
                inset = 12, icon = SP.SpellIcon(entry.ranks[1][1]), dim = not rank,
                color = rank and palette.gold or palette.muted, selected = isPicked,
                button = rank and (isPicked and L("Chosen") or L("Choose")) or nil, pressed = isPicked,
                action = rank and function()
                    SP.SetTotemChoice(set, slot, entry.name)
                    SP.SettingsChanged()
                end or nil,
                tip = { spell = id or entry.ranks[1][1] },
            })
        end
    end
end

local function weaponsPage()
    local imbues = SP.WeaponImbues()
    local main, warnMain = SP.ImbueLine(imbues.main)
    section(L("Weapon imbue"), L("The bar casts the chosen imbue on a click."))
    row(L("Main hand"), nil, { value = main, valueColor = warnMain and palette.red or palette.green })
    if SP.HasOffHandWeapon() then
        local off, warnOff = SP.ImbueLine(imbues.off)
        row(L("Off hand"), nil, { value = off, valueColor = warnOff and palette.red or palette.green })
    end
    local chosen = SP.ChosenImbue()
    for _, entry in ipairs(SP.ByKind("imbue")) do
        local rank, id = SP.KnownRank(entry)
        row(SP.DisplayName(entry), rank and fmt(L("Rank %d"), rank) or fmt(L("from level %d"), SP.FirstLevel(entry)), {
            inset = 12, icon = SP.SpellIcon(entry.ranks[1][1]), dim = not rank, selected = chosen == entry,
            color = rank and palette.gold or palette.muted,
            button = rank and (chosen == entry and L("Chosen") or L("Choose")) or nil, pressed = chosen == entry,
            action = rank and function()
                SP.db.imbue = entry.name
                SP.SettingsChanged()
            end or nil,
            tip = { spell = id or entry.ranks[1][1] },
        })
    end
    section(L("Shield, Ankh and reagents"))
    local shield = SP.ShieldState()
    local entry = SP.ByKind("shield")[1]
    local rank = SP.KnownRank(entry)
    local value = shield and (shield.charges and fmt(L("%d charges"), shield.charges) or SP.Duration(shield.left)) or L("off")
    row(SP.DisplayName(entry), rank and fmt(L("Rank %d"), rank) or fmt(L("from level %d"), SP.FirstLevel(entry)), {
        icon = SP.SpellIcon(entry.ranks[1][1]), dim = not rank, value = value,
        valueColor = shield and palette.green or palette.red, tip = { spell = entry.ranks[rank or 1][1] },
    })
    local ankh = SP.AnkhState()
    if ankh.known then
        local cooldown = ankh.left and ankh.left > 0 and SP.Duration(ankh.left) or L("ready")
        row(L("Reincarnation"), fmt(L("%s Ankh in your bags"), ankh.count or "?"), {
            icon = SP.SpellIcon(SP.REINCARNATION), value = cooldown,
            valueColor = (ankh.count or 1) == 0 and palette.red or palette.green, tip = { spell = SP.REINCARNATION },
        })
    else
        row(L("Reincarnation"), fmt(L("from level %d"), 30), { icon = SP.SpellIcon(SP.REINCARNATION), dim = true, color = palette.muted })
    end
    for _, reagent in ipairs(SP.ReagentState()) do
        local spell = SP.SpellName(reagent.spell, "")
        local detail = reagent.known and fmt(L("for %s"), spell) or fmt(L("for %s, from level %d"), spell, reagent.level)
        row(reagent.name, detail, {
            icon = reagent.icon, dim = not reagent.known, color = reagent.known and palette.gold or palette.muted,
            value = tostring(reagent.count), valueColor = reagent.count == 0 and reagent.known and palette.red or palette.green,
            tip = { spell = reagent.spell },
        })
    end
end

local stateColors = { done = palette.green, active = palette.blue, open = palette.gold, locked = palette.muted }

local function questsPage()
    section(L("Totem quests"), L("Quest chains from ForeverDB. Which chain you get depends on your race."))
    for _, line in ipairs(SP.QuestProgress()) do
        local text
        -- the chain goes on with another quest: name it, so the first one does not look undone
        local coming = line.step > 1 and SP.QuestTitle(line.next)
        coming = coming and (": " .. coming) or ""
        if line.optional then text = L("done") .. " · " .. fmt(L("optional: step %d of %d"), line.step, line.steps) .. coming
        elseif line.state == "done" then text = L("done")
        elseif line.state == "active" then text = fmt(L("step %d of %d"), line.step, line.steps) .. coming
        elseif line.state == "locked" then text = fmt(L("from level %d"), line.level)
        else text = L("open") end
        local spot = SP.GiverSpot(line.giver)
        local place = spot and SP.MapName(spot.map)
        local title = SP.QuestTitle(line.quest) or fmt(L("Call of %s"), SP.ElementName(line.slot))
        local detail = fmt(L("Level %d"), line.level) .. (place and (" · " .. place) or "") .. " · " .. text
        row(title, detail, {
            icon = SP.SpellIcon(SP.Elements[line.slot].spell), color = stateColors[line.state] == palette.muted and palette.muted or palette.gold,
            detailColor = stateColors[line.state],
            button = spot and (line.state ~= "done" or line.optional) and L("Show on map") or nil,
            action = spot and (line.state ~= "done" or line.optional) and function()
                SP.ShowMap(title, { { map = spot.map, x = spot.x, y = spot.y, title = title, sub = place } })
            end or nil,
        })
    end
    local others = SP.ClassQuests()
    if #others > 0 then
        section(L("More shaman quests"))
        for _, quest in ipairs(others) do
            local spot = SP.GiverSpot(quest.giver)
            local place = spot and SP.MapName(spot.map)
            local title = SP.QuestTitle(quest.id) or quest.title
            local text = quest.done and L("done") or quest.inLog and fmt(L("step %d of %d"), quest.step, quest.steps) or
                (quest.locked and fmt(L("from level %d"), quest.level) or L("open"))
            row(title, fmt(L("Level %d"), quest.level) .. (place and (" · " .. place) or "") .. " · " .. text, {
                inset = 12, color = quest.done and palette.muted or palette.gold,
                detailColor = quest.done and palette.green or quest.inLog and palette.blue or palette.muted,
                button = spot and not quest.done and L("Show on map") or nil,
                action = spot and not quest.done and function()
                    SP.ShowMap(title, { { map = spot.map, x = spot.x, y = spot.y, title = title, sub = place } })
                end or nil,
            })
        end
    end
end

local function trainerLine(line)
    row(SP.DisplayName(line.entry) .. "  |cffa9adb6" .. fmt(L("Rank %d"), line.rank) .. "|r", fmt(L("Level %d"), line.level), {
        icon = SP.SpellIcon(line.id), value = line.cost and SP.Money(line.cost) or "—", valueColor = { 1, 1, 1 },
        tip = { spell = line.id },
    })
end

local function trainerPage()
    if U.trainerView == "all" then
        for _, entry in ipairs(SP.Spells) do
            local known = SP.KnownRank(entry) or 0
            local ranks = {}
            for index, rank in ipairs(entry.ranks) do
                ranks[#ranks + 1] = (index <= known and "|cff8dd8aa" or "|cffa9adb6") .. rank[2] .. "|r"
            end
            row(SP.DisplayName(entry), fmt(L("Ranks at level: %s"), table.concat(ranks, " · ")), {
                icon = SP.SpellIcon(entry.ranks[1][1]), dim = known == 0, color = known > 0 and palette.gold or palette.muted,
                tip = { spell = entry.ranks[math.max(1, known)][1] },
            })
        end
        return
    end
    local now, soon, total, missing = SP.TrainerList(4)
    section(L("Learnable now"), total > 0 and fmt(L("Total: %s"), SP.Money(total)) or nil)
    if #now == 0 then row(L("Nothing new to learn right now.")) end
    for _, line in ipairs(now) do trainerLine(line) end
    if #soon > 0 then
        section(L("Coming up"))
        for _, line in ipairs(soon) do trainerLine(line) end
    end
    if missing then section(L("Visit a trainer once to see the costs.")) end
end

local function talentsPage()
    local use = U.talentUse or (SP.ActiveBuild() and SP.ActiveBuild().use) or "leveling"
    local state = SP.TalentState()
    local active = SP.ActiveBuild()
    local builds = {}
    for _, build in ipairs(SP.TalentBuilds) do
        if build.use == use then builds[#builds + 1] = build end
    end
    section(L("Talent builds"), fmt(L("%d points spent · %d free"), state.spent, state.free) .. "\n" ..
        L("Recommendations from guides, not a must. You learn the talents in Blizzard's talent window."))
    if #builds == 0 then row(L("No build for this yet.")) end
    for _, build in ipairs(builds) do
        local isActive = active == build
        row(L(build.name), (build.source ~= "" and fmt(L("Source: %s"), build.source) or "") .. (build.spec ~= "" and (" · " .. L(SP.SectionNames[build.spec] or build.spec)) or ""), {
            selected = isActive, button = isActive and L("Active build") or L("Use this build"), pressed = isActive,
            action = function()
                SP.db.talentBuild = build.key
                SP.RefreshTalentBar()
                SP.RenderWindow()
            end,
        })
    end
    if not active then return end
    local steps, nextIndex = SP.BuildSteps(active, state)
    local off = SP.OffBuild(active, state)
    section(fmt(L("Plan: %s"), L(active.name)), off > 0 and fmt(L("%d of your points are outside this build. That is fine, it stays a recommendation."), off) or nil)
    if not nextIndex then row(L("Build complete."), nil, { color = palette.green }) end
    local shown = 0
    local lastNode
    for index, step in ipairs(steps) do
        if nextIndex and index >= nextIndex and shown < 14 then
            -- several points in a row into one talent make one line
            if step.node ~= lastNode then
                local count = 1
                while steps[index + count] and steps[index + count].node == step.node do count = count + 1 end
                local talent = step.talent
                local level = 9 + index
                local ranks = count > 1 and fmt(L("Rank %d–%d of %d"), step.rank, step.rank + count - 1, talent.max) or fmt(L("Rank %d of %d"), step.rank, talent.max)
                row(SP.TalentName(talent), ranks .. " · " .. fmt(L("from level %d"), level) .. " · " .. L(SP.SectionNames[talent.section] or ""), {
                    icon = SP.SpellIcon(talent.spell), selected = index == nextIndex, color = index == nextIndex and palette.gold or palette.muted,
                    value = index == nextIndex and L("next") or nil, valueColor = palette.green, tip = { spell = talent.spell },
                })
                shown = shown + 1
            end
            lastNode = step.node
        end
    end
    local done = nextIndex and nextIndex - 1 or #steps
    if done > 0 then section(fmt(L("%d points of this build already learned"), done)) end
    if active.url ~= "" then row(L("Guide"), active.url, { color = palette.muted }) end
end

local function adviceRows(npc, name)
    local advice = SP.EnemyAdvice(npc)
    if not advice then
        row(name or "?", L("Nothing in its spells that calls for a special totem."), { color = palette.muted })
        return
    end
    section(name or "?", #advice.spells > 0 and fmt(L("Casts: %s"), table.concat(advice.spells, ", ")) or nil)
    local any = false
    for _, line in ipairs(advice.lines) do
        any = any or line.used
        row(SP.DisplayName(line.entry), L(line.text) .. " · " .. SP.ElementName(line.slot), {
            inset = 12, icon = SP.SpellIcon(line.entry.ranks[1][1]), dim = not line.known,
            color = line.known and palette.gold or palette.muted,
            value = line.known and (line.used and L("in the set") or L("alternative")) or fmt(L("from level %d"), SP.FirstLevel(line.entry)),
            valueColor = line.used and palette.green or palette.muted, tip = { spell = line.entry.ranks[1][1] },
        })
    end
    if any then
        row(L("Enemy set"), L("Your active set, with these totems in their slots. Becomes the active set."), {
            button = L("Use as set"), action = function() SP.ApplyEnemySet(npc, name) end,
        })
    end
end

local function enemiesPage()
    local view = U.enemyView or "target"
    if view == "target" then
        local npc = SP.Call(UnitCanAttack, "player", "target") and SP.NpcID("target")
        if not npc then
            section(L("No enemy targeted"), L("Target an enemy: the scan shows what its spells mean for your totems. The hint also appears next to your bars."))
            return
        end
        adviceRows(npc, SP.Text(SP.Call(UnitName, "target")))
        return
    end
    local raid = view == "raid"
    section(L(raid and "Raid" or "Dungeons"), L("Open an instance to see its bosses. Recommendations from their spells (ForeverDB)."))
    for _, dungeon in ipairs(SP.Dungeons) do
        if (dungeon.raid == true) == raid then
            local open = U.openDungeon == dungeon.map
            local name = SP.Text(SP.Call(GetRealZoneText, dungeon.map)) or dungeon.name
            local info = (dungeon.level > 0 and (fmt(L("Level %d"), dungeon.level) .. " · ") or "") .. fmt(L("%d bosses"), #dungeon.bosses)
            row(name, info, {
                selected = open, value = open and "–" or "+", valueColor = palette.gold,
                action = function()
                    U.openDungeon = not open and dungeon.map or nil
                    SP.RenderWindow()
                end,
            })
            if open then
                if SP.AutoSet then
                    local own = SP.AutoSet(dungeon.map)
                    row(L("Set in here"), fmt(L("Switches when you enter: %s"), SP.AutoSetName(own and dungeon.map or (raid and "raid" or "dungeon"))), {
                        inset = 16, button = L("Change"), action = function()
                            if SP.InCombat() then return end
                            SP.NextAutoSet(dungeon.map)
                            SP.RenderWindow()
                        end,
                    })
                end
                for _, boss in ipairs(dungeon.bosses) do
                    local advice = SP.EnemyAdvice(boss.npc)
                    local traits = {}
                    for _, line in ipairs(advice and advice.lines or {}) do
                        traits[#traits + 1] = L(line.text) .. ": " .. SP.DisplayName(line.entry)
                    end
                    row(boss.name, #traits > 0 and table.concat(traits, "\n") or L("Nothing in its spells that calls for a special totem."), {
                        inset = 16, color = advice and palette.gold or palette.muted,
                        button = advice and L("Use as set") or nil,
                        action = function() SP.ApplyEnemySet(boss.npc, boss.name) end,
                        tip = advice and #advice.spells > 0 and { title = boss.name, detail = table.concat(advice.spells, ", ") } or nil,
                    })
                end
            end
        end
    end
end

-- what the totems cost and did: the last fight, then your shaman's whole life
local function balancePage()
    local last = SP.LastBalance()
    if last and #last.lines > 0 then
        local footer = SP.BalanceFooter(last)
        section(L("Last fight") .. " · " .. SP.Span(last.duration), footer ~= "" and footer or nil)
        for _, line in ipairs(last.lines) do
            local entry = SP.Entry(line.name)
            local text, r, g, b = SP.Verdict(line, last.yardstick)
            row(SP.DisplayName(entry), SP.BalanceDetail(line), {
                inset = 12, icon = SP.SpellIcon(entry.ranks[1][1]), value = text, valueColor = text and { r, g, b } or nil,
                tip = { title = SP.DisplayName(entry), detail = L("Green: more damage per mana than your own spells in that fight.") },
            })
        end
    else
        section(L("Last fight"), L("Fight once with a totem, then its balance is here."))
    end
    local sums = SP.CareerSums()
    section(L("Your totem career"), L("Since ShamanPilot counts, for this character."))
    if sums.casts == 0 then return end
    row(L("All totems"), fmt(L("%s placed · %s mana · stood %s · %s destroyed"), SP.Big(sums.casts), SP.Big(sums.mana), SP.Span(sums.up), SP.Big(sums.lost)), {
        icon = SP.SpellIcon(SP.CALL_OF_THE_ELEMENTS), value = sums.saved > 0 and fmt(L("%s mana saved by recall"), SP.Big(sums.saved)) or nil, valueColor = palette.blue,
    })
    local list = {}
    for name, line in pairs(SP.Career().totems) do list[#list + 1] = { name = name, line = line } end
    table.sort(list, function(a, b)
        if a.line.casts ~= b.line.casts then return a.line.casts > b.line.casts end
        return a.name < b.name
    end)
    for index, item in ipairs(list) do
        local entry = SP.Entry(item.name)
        if entry then
            row(SP.DisplayName(entry), SP.BalanceDetail(item.line), {
                inset = 12, icon = SP.SpellIcon(entry.ranks[1][1]), selected = index == 1,
                value = (index == 1 and L("Favourite") .. "\n" or "") .. fmt(L("%s times"), SP.Big(item.line.casts)), valueColor = index == 1 and palette.gold or palette.muted,
            })
        end
    end
    section(L("Milestones"))
    for _, line in ipairs(SP.Milestones()) do
        row(fmt(L(line.text), SP.Big(line.now)), line.next and fmt(L("next: %s"), SP.Big(line.next)) or L("all reached"), {
            inset = 12, color = line.reached and palette.gold or palette.muted, value = line.reached and SP.Big(line.reached) or "–",
            valueColor = line.reached and palette.green or palette.muted,
        })
    end
end

-- the best gear for level 60: the sheet, then the best three of the picked slot
local function gearPage()
    local spec, phase, slot = SP.GearSpec(), SP.GearPhase(), SP.PickedGearSlot()
    U.y = U.y + SP.ShowGearSheet(U.body, U.contentWidth, U.y) + 6
    section(SP.GearSlotName(slot) .. " · " .. L(spec) .. " · " .. L(phase == "raid" and "With raids" or "Before raids"),
        L("For level 60. The talent tree is your choice above, your own talents do not matter."))
    local better, lead = SP.GearWeapons(spec, phase)
    if (slot.key == 16 or slot.key == 17 or slot.key == 19) and better then
        local text = better == "two" and "Here a two-hand weapon is %.1f %% ahead of one hand and shield." or "Here one hand and shield are %.1f %% ahead of a two-hand weapon."
        row(L("Weapon choice"), fmt(L(text), lead), { color = palette.blue })
    end
    for rank, id in ipairs(SP.GearList(spec, phase, slot.key)) do
        local item = SP.GearItem(id)
        local lines = SP.GearSources(id)
        local _, gate = SP.GearAllowed(id)
        if gate then lines[#lines + 1] = L("Only with your profession") end
        local worn, owned = false, (SP.Number(SP.Call(C_Item and C_Item.GetItemCount, id, true)) or 0) > 0
        for _, inventory in ipairs(slot.worn) do worn = worn or SP.Call(GetInventoryItemID, "player", inventory) == id end
        local loss = SP.GearLoss(spec, phase, slot.key, rank)
        local state = worn and L("worn") or owned and L("in bags or bank") or nil
        row(rank .. ". " .. item.name, #lines > 0 and table.concat(lines, "\n") or L("Source unknown"), {
            icon = item.icon, color = { item.r, item.g, item.b }, tip = { item = id },
            value = (loss or L("best")) .. (state and "\n" .. state or ""), valueColor = worn and palette.green or loss and palette.muted or palette.gold,
            action = function() SP.GearClick(id) end,
        })
    end
    section(L("How the ranks are made"), fmt(L("Simulated fights with whole outfits (WoWSims Forever, %s), with hit caps, set bonuses and item effects as far as the simulator knows them. The percentages say what the whole outfit loses. PvP rank items and rare world drops are left out, profession items only show when you can use them."), SP.Gear.date))
end

local scales = { .8, .9, 1, 1.1, 1.25 }

local function generalSettings()
    settingToggle("minimap", "Show Minimap button")
    settingToggle("specSets", "Each talent group keeps its own set", "With dual spec, switching talent groups brings back the set you used there last.")
    row(L("Reset window positions"), nil, {
        action = function()
            if SP.InCombat() then SP.Print(L("Not possible in combat")) return end
            SP.db.talentBarPosition, SP.db.scanPosition = nil, nil
            SP.PlaceTalentBar()
            SP.PlaceScan()
            SP.db.windowPosition, SP.db.barPosition, SP.db.compactPosition, SP.db.mapWindow = nil, nil, nil, nil
            for _, call in ipairs(SP.Calls) do
                if call.save then SP.db[call.save .. "Position"] = nil end
            end
            SP.db.noticePosition = nil
            SP.PlaceNotice()
            SP.db.radarPosition, SP.db.balancePosition = nil, nil
            if SP.PlaceRadar then SP.PlaceRadar() SP.PlaceBalance() end
            SP.db.swingPosition = nil
            SP.db.procPosition = nil
            if SP.PlaceSwing then SP.PlaceSwing() end
            if SP.PlaceProcs then SP.PlaceProcs() end
            SP.db.weaponPosition = nil
            SP.PlaceWeaponBar()
            U.window:ClearAllPoints()
            U.window:SetPoint("CENTER")
            SP.PlaceBar()
            SP.PlaceCompactBar()
        end,
    })
    row(L("Key bindings"), L("Game menu: Options, Keybindings, AddOns, ShamanPilot. Totems, drop all, recall, sets, imbue and shield."))
    row(L("Commands"), "/shamanpilot · /spilot\n/spilot bar · /spilot lock · /spilot settings")
end

local function barSettings()
    settingToggle("compactBar", "Show the single totem bar", "Set switch, a button per element with its timer, drop all and recall.")
    settingToggle("hideBlizzardTotems", "Hide Blizzard's totem bar", "While the single totem bar is on. Drop all keeps working.")
    settingToggle("showBar", "Show the totem list", "The larger panel with names, weapon, shield and Ankh.")
    settingToggle("lockBar", "Lock the totem bars")
    local hover = SP.db.flyoutHover == true
    row(L("Fold-out opens"), L(hover and "When the mouse moves over the element; a click on a totem drops it." or "With a right click on the element."), {
        button = L(hover and "Open on right click" or "Open on mouseover"), action = function()
            if SP.InCombat() then return end
            SP.db.flyoutHover = not hover
            SP.SettingsChanged()
        end,
    })
    -- the calls with their own totems: in the single totem bar, on a bar of their own, or not at all
    local modes = {
        button = { "A button of its own in the single totem bar. Right click on it: choose its four totems.", "Own bar", "bar" },
        bar = { "A bar of its own with four totems. Right click in a fold-out picks, left click drops.", "Off", "off" },
        off = { "Not shown.", "Button in the single totem bar", "button" },
    }
    for _, call in ipairs(SP.Calls) do
        if call.set then
            local mode = SP.CallMode(call)
            local detail = L(modes[mode][1])
            if mode ~= "off" and not SP.CallShown(call, mode) then
                detail = detail .. " " .. fmt(L("Appears once you have learned the call (level %d)."), call.level)
            end
            row(SP.CallName(call), detail, {
                button = L(modes[mode][2]), action = function()
                    if SP.InCombat() then SP.Print(L("Not possible in combat")) return end
                    SP.db[call.save .. "Mode"] = modes[mode][3]
                    SP.SettingsChanged()
                end,
            })
        end
    end
    settingToggle("barMove", "Show Totemic Call", "Brings your standing totems to you. Appears once you have learned it (level 22).")
    settingToggle("tooltipCorner", "Tooltips at the screen edge", "Where the game shows its own tooltips (bottom right), so they never cover the totems.")
    local vertical = SP.Vertical()
    row(L("Bar orientation"), L(vertical and "Vertical" or "Horizontal") .. " · " .. L("For the totem bar and the weapon and shield bar."), {
        button = L(vertical and "Make horizontal" or "Make vertical"), action = function()
            if SP.InCombat() then return end
            SP.db.barOrientation = vertical and "horizontal" or "vertical"
            SP.PlaceCompactBar()
            SP.SettingsChanged()
        end,
    })
    -- a horizontal bar opens up or down, a vertical one left or right
    local direction = SP.FoldDirection()
    local names = { up = "Upwards", down = "Downwards", left = "To the left", right = "To the right" }
    local swap = { up = "down", down = "up", left = "right", right = "left" }
    row(L("Fold-out direction"), L(names[direction]), {
        button = L(names[swap[direction]]), action = function()
            if SP.InCombat() then return end
            SP.db.flyoutDirection = swap[direction]
            SP.SettingsChanged()
        end,
    })
    settingToggle("weaponBar", "Show the weapon and shield bar", "Its own buttons; a right click folds out every imbue or shield you know.")
    settingToggle("barTotems", "Show the totems in the totem list", "Off: the list only keeps weapon, shield, Ankh and reagents.")
    settingToggle("barWeapons", "Show weapon and shield on the bar")
    settingToggle("barAnkh", "Show Ankh on the bar")
    settingToggle("enemyScan", "Enemy scan next to the bars", "Shows what your target's spells mean for your totems.")
    settingToggle("talentBar", "Show the next talent (skill bar)", "Appears while you have free talent points.")
    settingToggle("talentBarAlways", "Show the skill bar without free points too")
    settingToggle("barReagents", "Show fish oil and fish scales on the bar", "Only once you know Water Walking or Water Breathing.")
    local scale = SP.db.barScale or 1
    row(L("Bar size"), fmt("%d %%", math.floor(scale * 100 + .5)) .. " · " .. L("or drag the corner of the unlocked bar"), {
        button = L("Change"), action = function()
            local index = 1
            for i, value in ipairs(scales) do if math.abs(value - scale) < .01 then index = i end end
            SP.db.barScale = scales[index % #scales + 1]
            SP.KeepSpot("barPosition", scale, SP.db.barScale)
            SP.PlaceBar()
            SP.SettingsChanged()
        end,
    })
end

local noticeSizes = { .8, 1, 1.25, 1.5 }
local CARD = { long = "After fights of 20 seconds or more", all = "After every fight", off = "Never" }
local CARD_NEXT = { long = "all", all = "off", off = "long" }

local function nextSize(key, position)
    local size, index = SP.db[key] or 1, 1
    for i, value in ipairs(noticeSizes) do if math.abs(value - size) < .01 then index = i end end
    SP.db[key] = noticeSizes[index % #noticeSizes + 1]
    SP.KeepSpot(position, size, SP.db[key])
end

local function extraSettings()
    if not SP.CreateRadar or not SP.CreateSwing or not SP.CreateProcs then
        section(L("Restart WoW once"), L("This update brings new files. WoW only reads them when it starts, a reload is not enough."))
        return
    end
    section(L("Swing timer"), L("For two-handers and for one hand with a shield."))
    settingToggle("swing", "Show the swing timer", "Fills up until your next blow. Red: your target is too far away.")
    settingToggle("swingBolt", "Mark the time for a Lightning Bolt", "Blue part: a Lightning Bolt started now is done before the next blow.")
    settingToggle("swingSpells", "Show shock and Stormstrike next to it", "Icons: your shock and Stormstrike. They light up when they are ready.")
    row(L("Look at the swing timer"), L("Shows it for twelve seconds. You can drag it to where you want it meanwhile."), {
        button = L("Show"), action = function() SP.PreviewSwing() end,
    })
    row(L("Size of the swing timer"), fmt("%d %%", math.floor((SP.db.swingScale or 1) * 100 + .5)), {
        button = L("Change"), action = function()
            nextSize("swingScale", "swingPosition")
            SP.PlaceSwing()
            SP.PlaceProcs()
            SP.PreviewSwing()
            SP.RenderWindow()
        end,
    })
    section(L("Maelstrom Weapon and instant spells"), L("Right above the swing timer. Read from cast time and mana cost, because WoW hides your buffs in a fight."))
    settingToggle("maelstrom", "Show the stacks of Maelstrom Weapon", "Five boxes, gold when Lightning Bolt is instant. Needs the talent.")
    settingToggle("maelstromBlink", "Blink with five stacks", "The boxes blink until you use Lightning Bolt or the stacks run out.")
    settingToggle("procs", "Show spells that are instant right now", "Maelstrom Weapon, Nature's Swiftness and anything else that takes away the cast time. Clearcasting shows as free.")
    row(L("Look at the instant spells"), L("Shows it for twelve seconds. You can drag it to where you want it meanwhile."), {
        button = L("Show"), action = function() SP.PreviewProcs() end,
    })
    section(L("Totem radar"), L("Open world only: in dungeons, raids and battlegrounds WoW gives addons no positions."))
    settingToggle("radar", "Show the totem radar", "While a totem stands: your totems with their range, and your group as dots.")
    row(L("Look at the radar"), L("Shows it for a few seconds. Drag it to where you want it while the bars are unlocked."), {
        button = L("Show"), action = function() SP.PreviewRadar() end,
    })
    row(L("Size of the radar"), fmt("%d %%", math.floor((SP.db.radarScale or 1) * 100 + .5)), {
        button = L("Change"), action = function()
            nextSize("radarScale", "radarPosition")
            SP.PlaceRadar()
            SP.PreviewRadar()
            SP.RenderWindow()
        end,
    })
    settingToggle("groupRange", "Count your group on the totem buttons", "3/4: three of four stand in range. Open world only, like the radar.")
    section(L("Totem balance"))
    row(L("Show the card"), L(CARD[SP.db.balanceCard] or CARD.long), {
        button = L("Change"), action = function()
            SP.db.balanceCard = CARD_NEXT[SP.db.balanceCard] or "long"
            SP.RenderWindow()
        end,
    })
    row(L("Look at the card"), L("Shows it for a few seconds. Drag it to where you want it while the bars are unlocked."), {
        button = L("Show"), action = function() SP.PreviewBalance() end,
    })
    settingToggle("milestones", "Celebrate milestones", "A large message when your totems reach one.")
    section(L("Sets that change by themselves"), L("Out of combat only. Outside, your old set comes back. Single instances: Enemies, Dungeons or Raid."))
    for _, place in ipairs({ { "dungeon", "In dungeons" }, { "raid", "In raids" } }) do
        row(L(place[2]), SP.AutoSetName(place[1]), {
            button = L("Change"), action = function()
                if SP.InCombat() then return end
                SP.NextAutoSet(place[1])
                SP.RenderWindow()
            end,
        })
    end
    settingToggle("autoBoss", "Enemy set when you target a boss", "Puts the totems against its spells into the set, and takes them out after the fight.")
end

local function alertSettings()
    settingToggle("bigWarnings", "Large warnings on the screen", "With a big icon. What is missing in a fight stays up until you renew it.")
    row(L("Place the large warnings"), L("Shows examples for a few seconds. Drag them to where you want them."), {
        button = L("Show"), action = function() SP.PreviewNotices() end,
    })
    local size = SP.db.noticeScale or 1
    row(L("Size of the large warnings"), fmt("%d %%", math.floor(size * 100 + .5)), {
        button = L("Change"), action = function()
            local index = 1
            for i, value in ipairs(noticeSizes) do if math.abs(value - size) < .01 then index = i end end
            SP.db.noticeScale = noticeSizes[index % #noticeSizes + 1]
            SP.KeepSpot("noticePosition", size, SP.db.noticeScale)
            SP.PlaceNotice()
            SP.PreviewNotices()
            SP.RenderWindow()
        end,
    })
    settingToggle("warnShield", "Warn when the shield runs out or is gone", "Last charge, last 30 seconds, and when you fight without it.")
    settingToggle("warnDestroyed", "Warn when a totem is destroyed", "Not for totems that run out or that you recall.")
    settingToggle("warnExpire", "Warn before a totem runs out", "In a fight, 8 seconds before. Not for totems you left behind.")
    settingToggle("pulse", "Show the beat of totems", "A bar on the icon fills until Tremor, Poison Cleansing, Healing Stream and others work again. Counted from the drop, so it can be slightly off.")
    settingToggle("pulseFlash", "Flash on every beat", "The icon lights up for a moment. Needs the beat above.")
    settingToggle("warnRange", "Red when you are out of a totem's range", "Measured from where you dropped it, with the range from the totem's description.")
    settingToggle("soundAlerts", "Play a sound with warnings", "Totem destroyed, out of range, shield and weapon imbue, reagents.")
    settingToggle("flashAlerts", "Let the button blink with warnings")
    settingToggle("vendorReminder", "Remind me at vendors", "Ankh, Fish Oil and Shiny Fish Scales when you are running low.")
    settingToggle("warnTotemItem", "Mark missing totem tools", "The row turns orange when the element's totem is not in your bags.")
    settingToggle("warnImbue", "Warn when the weapon imbue runs out or is gone", "In its last minute, and when you fight without it.")
    settingToggle("warnReagents", "Warn when reagents run low", "Ankh below 3, Fish Oil and Shiny Fish Scales below 5.")
end

----------------------------------------------------------------------
-- frame
----------------------------------------------------------------------

local function headerButton(index)
    U.headerButtons = U.headerButtons or {}
    local btn = U.headerButtons[index]
    if not btn then
        btn = button(U.window, 100, 24, "", function(self) if self.run then self.run() end end)
        U.headerButtons[index] = btn
    end
    return btn
end

local function areaFor()
    -- the way to the sets is part of the gear tab
    local key = U.page == "sets" and "gear" or U.page
    for _, area in ipairs(AREAS) do
        if area.key == key then return area end
    end
end

local function subActive(sub)
    if U.page ~= sub[2] then return false end
    if sub[2] == "totems" then return sub[3] == (U.set or SP.ActiveSet()) end
    if sub[2] == "trainer" then return sub[3] == (U.trainerView or "next") end
    if sub[2] == "talents" then return sub[3] == (U.talentUse or (SP.ActiveBuild() and SP.ActiveBuild().use) or "leveling") end
    if sub[2] == "enemies" then return sub[3] == (U.enemyView or "target") end
    if sub[2] == "gear" then return sub[3] == SP.GearSpec() end
    if sub[2] == "sets" then return sub[3] == (U.setView or "path") end
    return true
end

local function openSub(sub)
    if sub[2] == "totems" then U.set = sub[3] end
    if sub[2] == "trainer" then U.trainerView = sub[3] end
    if sub[2] == "talents" then U.talentUse = sub[3] end
    if sub[2] == "enemies" then U.enemyView = sub[3] end
    if sub[2] == "gear" then SP.db.gearSpec = sub[3] end
    if sub[2] == "sets" then U.setView = sub[3] end
    SP.OpenWindow(sub[2])
end

local function renderChrome()
    local settings = U.page == "settings"
    local area = not settings and areaFor()
    local x = 12
    for _, tab in ipairs(U.tabs) do
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", U.window, "BOTTOMLEFT", x, 2)
        local on = area and tab.area == area.key
        if tab.fallback then redButton(tab, on)
        elseif on and PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, tab)
        elseif PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
        x = x + (tab:GetWidth() or 110) - 2
    end
    redButton(U.gear, settings)
    local list = {}
    if settings then
        for _, entry in ipairs(SETTINGS) do
            list[#list + 1] = { label = entry[1], on = (U.settingsTab or "general") == entry[2],
                run = function() U.settingsTab = entry[2] SP.RenderWindow() end }
        end
    elseif area then
        local subs = area.subs
        if area.key == "totems" then
            subs = {}
            for _, entry in ipairs(SP.Sets) do subs[#subs + 1] = { SP.SetName(entry), "totems", entry[1], plain = true } end
            for _, call in ipairs(SP.Calls) do
                if call.set and SP.CallMode(call) ~= "off" then subs[#subs + 1] = { SP.CallName(call), "totems", call.set, plain = true } end
            end
        end
        for _, sub in ipairs(subs) do
            list[#list + 1] = { label = sub[1], on = subActive(sub), run = function() openSub(sub) end }
        end
    end
    if #list < 2 then list = {} end
    local bx = 16
    local widths, sum = {}, 0
    for index, entry in ipairs(list) do
        local btn = headerButton(index)
        btn.run = entry.run
        btn:SetText(L(entry.label))
        local label = btn:GetFontString()
        if label and label.SetWidth then label:SetWidth(0) end
        local width = label and label.GetStringWidth and label:GetStringWidth() or 0
        if type(width) ~= "number" or width <= 0 then width = #L(entry.label) * 6 end
        widths[index] = math.max(#list > 5 and 56 or 80, math.floor(width + (#list > 5 and 18 or 30)))
        sum = sum + widths[index] + 4
    end
    -- own sets with long names: all a little narrower, so the last one stays in the window
    local room = W - 32
    for index, entry in ipairs(list) do
        local btn = headerButton(index)
        local width = widths[index]
        if sum > room then
            width = math.floor(width * room / sum)
            local label = btn:GetFontString()
            if label and label.SetWidth then label:SetWidth(width - 8) label:SetWordWrap(false) end
        end
        btn:SetWidth(width)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", U.window, "TOPLEFT", bx, -48)
        bx = bx + width + 4
        redButton(btn, entry.on)
        btn:Show()
    end
    for index = #list + 1, #(U.headerButtons or {}) do U.headerButtons[index]:Hide() end
    U.title:SetText(settings and L("Settings") or L(area and area.label or "ShamanPilot"))
    local level = SP.Number(SP.Call(UnitLevel, "player")) or 1
    local setName
    setName = SP.SetName(SP.SetEntry(SP.ActiveSet()))
    U.sub:SetText(fmt(L("Shaman level %d · active set: %s"), level, setName or ""))
end

local pages = { totems = totemsPage, weapons = weaponsPage, quests = questsPage, trainer = trainerPage, talents = talentsPage, enemies = enemiesPage, balance = balancePage, gear = gearPage,
    sets = function() if SP.SetPage then SP.SetPage(U.setView or "path") else totemsPage() end end }
SP.Style = { palette = palette, row = row, section = section }

function SP.RenderWindow()
    if U.mini then U.mini:SetShown(SP.db.minimap) end
    if not U.window or not U.window:IsShown() then return end
    renderChrome()
    local place = U.page == "sets" and "sets:" .. (U.setView or "path") or U.page
    if U.lastPage ~= place then
        U.scroll:SetVerticalScroll(0)
        U.lastPage = place
    end
    U.y, U.used = 0, 0
    if SP.HideGearSheet then SP.HideGearSheet() end
    if U.page == "settings" then
        local part = U.settingsTab or "general"
        if part == "bar" then barSettings()
        elseif part == "alerts" then alertSettings()
        elseif part == "extras" then extraSettings()
        else generalSettings() end
    else
        (pages[U.page] or totemsPage)()
    end
    for i = U.used + 1, #U.rows do U.rows[i]:Hide() end
    U.body:SetHeight(math.max(30, U.y))
end

local function frame()
    local window = CreateFrame("Frame", "ShamanPilotWindow", UIParent, "BackdropTemplate")
    U.window = window
    window:SetSize(W, H)
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    if window.SetClampRectInsets then window:SetClampRectInsets(0, 0, 22, -32) end
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint(1)
        SP.db.windowPosition = { point, relative, x, y }
    end)
    local saved = SP.db.windowPosition
    if type(saved) == "table" and type(saved[1]) == "string" then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    tinsert(UISpecialFrames, "ShamanPilotWindow")
    window:Hide()

    local rock = window:CreateTexture(nil, "BACKGROUND", nil, -7)
    rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    if rock.SetHorizTile then rock:SetHorizTile(true) rock:SetVertTile(true) end
    rock:SetPoint("TOPLEFT", window, "TOPLEFT", 2, 20)
    rock:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -2, 2)
    local metal = CreateFrame("Frame", nil, window)
    metal:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 22)
    metal:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
    metal:SetFrameLevel((window:GetFrameLevel() or 1) + 40)
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
        pcall(NineSliceUtil.ApplyLayoutByName, metal, "ButtonFrameTemplateNoPortrait")
    end
    local wowTitle = metal:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wowTitle:SetPoint("TOP", metal, "TOP", 0, -5)
    wowTitle:SetText("ShamanPilot")
    -- the title bar sits above the window itself: dragging it moves the window
    local titleBar = CreateFrame("Frame", nil, metal)
    titleBar:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 22)
    titleBar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -26, 22)
    titleBar:SetHeight(22)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() window:GetScript("OnDragStart")(window) end)
    titleBar:SetScript("OnDragStop", function() window:GetScript("OnDragStop")(window) end)
    local ok, close = pcall(CreateFrame, "Button", nil, metal, "UIPanelCloseButton")
    if ok and close then
        close:SetPoint("TOPRIGHT", window, "TOPRIGHT", 3, 24)
        close:SetScript("OnClick", function() window:Hide() end)
    end
    local logo = window:CreateTexture(nil, "ARTWORK")
    logo:SetSize(28, 28)
    logo:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -8)
    logo:SetTexture(icon)
    U.title = font(window, "GameFontNormalLarge", 50, 9, W - 120)
    tint(U.title, palette.gold)
    U.sub = font(window, "GameFontHighlightSmall", 50, 27, W - 120)
    tint(U.sub, palette.muted)

    U.tabs = {}
    for index, area in ipairs(AREAS) do
        local made, tab = pcall(CreateFrame, "Button", "ShamanPilotTab" .. index, window, "PanelTabButtonTemplate")
        if not made or not tab then
            tab = button(window, 120, 30, "", nil)
            tab.fallback = true
        end
        tab:SetText(L(area.label))
        if not tab.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
        tab:SetScript("OnClick", function()
            -- the tab opens its page as it was; the totems start with the active set
            if area.key == "totems" then U.set = nil end
            SP.OpenWindow(area.subs[1][2])
        end)
        tab.area = area.key
        U.tabs[index] = tab
    end
    U.gear = button(window, 26, 24, "", function()
        if U.page == "settings" then SP.OpenWindow(U.lastArea or "totems") else SP.OpenWindow("settings") end
    end)
    U.gear:SetPoint("TOPRIGHT", window, "TOPRIGHT", -14, -10)
    local gear = U.gear:CreateTexture(nil, "OVERLAY")
    gear:SetSize(16, 16)
    gear:SetPoint("CENTER")
    gear:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
    U.gear:SetScript("OnEnter", function(self) tooltip(self, { title = L("Settings") }) end)
    U.gear:SetScript("OnLeave", hideTooltip)

    U.scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    U.scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 16, -HEADER)
    U.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -32, 12)
    U.body = CreateFrame("Frame", nil, U.scroll)
    U.contentWidth = W - 48
    U.body:SetSize(U.contentWidth, 60)
    U.scroll:SetScrollChild(U.body)
    window:SetBackdrop(nil)
end

local function minimapButton()
    if not Minimap then return end
    local mini = CreateFrame("Button", "ShamanPilotMinimap", Minimap)
    U.mini = mini
    mini:SetSize(26, 26)
    mini:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 26, -1)
    mini:SetNormalTexture(icon)
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mini:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then SP.MinimapMenu(self) else SP.ToggleWindow() end
    end)
    mini:SetScript("OnEnter", function(self) tooltip(self, { title = "ShamanPilot", detail = L("Left click: window. Right click: show and hide bars.") }) end)
    mini:SetScript("OnLeave", hideTooltip)
    mini:SetShown(SP.db.minimap)
end

-- the minimap button's menu: switch the bars on and off without the window
local MENU = {
    { "compactBar", "Single totem bar" }, { "weaponBar", "Weapon and shield bar" }, { "showBar", "Totem list" }, { "barTotems", "Totems in the totem list" }, { "barWeapons", "Weapon and shield in the totem list" },
    { "talentBar", "Skill bar (next talent)" }, { "enemyScan", "Enemy scan" }, { "radar", "Totem radar" }, { "swing", "Swing timer" }, { "lockBar", "Lock the totem bars" },
}

function SP.MinimapMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then SP.OpenWindow("settings") return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("ShamanPilot")
        for _, entry in ipairs(MENU) do
            local key = entry[1]
            root:CreateCheckbox(L(entry[2]), function() return SP.db[key] == true end, function()
                if SP.InCombat() and key ~= "talentBar" then SP.Print(L("Not possible in combat")) return end
                SP.db[key] = not SP.db[key]
                SP.SettingsChanged()
            end)
        end
        root:CreateDivider()
        root:CreateButton(L("Open settings"), function() SP.OpenWindow("settings") end)
        root:CreateButton(L("Hide minimap button"), function()
            SP.db.minimap = false
            SP.RenderWindow()
            SP.Print(L("Minimap button hidden. /spilot settings brings it back."))
        end)
    end)
end

function SP.CreateWindow()
    frame()
    minimapButton()
end

-- the totem page with the active set, not the one looked at last
function SP.OpenTotems(set)
    U.set = set
    SP.OpenWindow("totems")
end

function SP.OpenWindow(page)
    if not U.window then return end
    if page then
        U.page = page
        for _, area in ipairs(AREAS) do if area.key == page then U.lastArea = page end end
        if page == "sets" then U.lastArea = page end
    end
    U.window:Show()
    SP.RenderWindow()
end

-- bring a part further down the page into view
function SP.ScrollWindow(y)
    if not U.scroll then return end
    local range = SP.Number(SP.Call(U.scroll.GetVerticalScrollRange, U.scroll))
    if range then U.scroll:SetVerticalScroll(math.max(0, math.min(y, range))) end
end

function SP.ToggleWindow()
    if not U.window then return end
    if U.window:IsShown() then U.window:Hide() else SP.OpenWindow() end
end
