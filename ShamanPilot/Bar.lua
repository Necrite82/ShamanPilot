local _, SP = ...
local L = SP.L

local WIDTH, ROW = 210, 34
local white = "Interface\\Buttons\\WHITE8X8"
local bar, rows, extras = nil, {}, {}
local pending = false
local elapsed = 0

local function backdrop(frame, r, g, b, a)
    frame:SetBackdrop({ bgFile = white, edgeFile = white, edgeSize = 1 })
    frame:SetBackdropColor(r or .08, g or .1, b or .13, a or .92)
    frame:SetBackdropBorderColor(.17, .2, .25, 1)
end

local function label(parent, size, r, g, b)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetFont(STANDARD_TEXT_FONT, size or 11, "")
    text:SetTextColor(r or .9, g or .92, b or .94)
    return text
end

-- One clickable row. The secure template lets a left click cast the spell
-- set in its attributes, also during combat.
local function actionRow(name, height)
    local button = CreateFrame("Button", name, bar, "SecureActionButtonTemplate,BackdropTemplate")
    if SP.ShareButton then SP.ShareButton(button) end
    button:SetSize(WIDTH - 12, height or ROW)
    button:RegisterForClicks("AnyUp", "AnyDown")
    backdrop(button, .11, .13, .17, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize((height or ROW) - 6, (height or ROW) - 6)
    button.icon:SetPoint("LEFT", 3, 0)
    button.icon:SetTexCoord(.08, .92, .08, .92)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button.cooldown:SetDrawEdge(false)
    button.cooldown:SetHideCountdownNumbers(true)
    button.name = label(button, 11)
    button.name:SetPoint("TOPLEFT", button.icon, "TOPRIGHT", 6, -1)
    button.name:SetPoint("RIGHT", -44, 0)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.time = label(button, 11)
    button.time:SetPoint("RIGHT", -6, 0)
    button:SetScript("OnEnter", function(self)
        if not self.spell then
            -- nothing learned yet: the row is too narrow for the whole text
            SP.TooltipAt(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.name:GetText() or "")
            GameTooltip:Show()
            return
        end
        SP.TooltipAt(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spell)
        SP.BeatHint(self.entry)
        if self.hint then GameTooltip:AddLine(self.hint, .6, .65, .7, true) end
        if not SP.db.lockBar then GameTooltip:AddLine(L("Shift + drag moves the bar while it is unlocked."), .94, .82, .54, true) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

local function setSpell(button, id, fallbackIcon)
    button.spell = id
    button:SetAttribute("type", id and "spell" or nil)
    button:SetAttribute("spell", id)
    button.icon:SetTexture(id and SP.SpellIcon(id) or fallbackIcon or 134400)
    button.icon:SetDesaturated(id == nil)
end

-- attributes of secure buttons cannot change during combat
function SP.UpdateBarActions()
    if not bar then return end
    if SP.InCombat() then pending = true return end
    pending = false
    for _, slot in ipairs(SP.SlotOrder) do
        local row = rows[slot]
        local entry, id = SP.ChosenTotem(slot)
        setSpell(row, id)
        row.entry = entry
    end
    local all = extras.all
    if SP.Knows(SP.CALL_OF_THE_ELEMENTS) then
        SP.FillMultiCast()
        all:SetAttribute("type", "spell")
        all:SetAttribute("spell", SP.CALL_OF_THE_ELEMENTS)
        all.text:SetText(L("Drop all"))
    else
        local names = {}
        for _, slot in ipairs(SP.SlotOrder) do
            if rows[slot].spell then names[#names + 1] = SP.SpellName(rows[slot].spell) end
        end
        all:SetAttribute("type", #names > 0 and "macro" or nil)
        all:SetAttribute("macrotext", "/castsequence reset=combat/15 " .. table.concat(names, ", "))
        all.text:SetText(L("One by one"))
    end
    local ready = all:GetAttribute("type") ~= nil
    all:SetEnabled(ready)
    all.text:SetTextColor(ready and .9 or .45, ready and .92 or .47, ready and .94 or .5)
    local recall = SP.Knows(SP.TOTEMIC_RECALL)
    extras.recall:SetAttribute("type", recall and "spell" or nil)
    extras.recall:SetAttribute("spell", SP.TOTEMIC_RECALL)
    extras.recall:SetEnabled(recall)
    extras.recall.text:SetTextColor(recall and .9 or .45, recall and .92 or .47, recall and .94 or .5)
    extras.move:SetAttribute("type", SP.MoveShown() and "spell" or nil)
    extras.move:SetAttribute("spell", SP.TOTEMIC_CALL)
    extras.move.text:SetText(SP.SpellName(SP.TOTEMIC_CALL, L("Totemic Call")))
    local _, imbue = SP.ChosenImbue()
    setSpell(extras.weapon, imbue)
    local _, shieldId = SP.ChosenShield()
    setSpell(extras.shield, shieldId)
    -- a click on fish scales or fish oil casts their spell on you
    for _, reagent in ipairs(SP.Reagents) do
        local tile = extras.stock[reagent.item]
        tile:SetAttribute("type", SP.Knows(reagent.spell) and "spell" or nil)
        tile:SetAttribute("spell", reagent.spell)
        tile:SetAttribute("unit", "player")
    end
    SP.LayoutBar()
    SP.RefreshBar()
end

function SP.ActionsPending()
    return pending
end

-- Put the chosen totems on Blizzard's own multi-cast bar: page 1 is what
-- Call of the Elements drops (the active set), the next pages what the other
-- calls drop (their own four totems).
local called = {}

-- the totem a call drops in a slot: the one that was put there, not what the set says since
function SP.CalledTotem(slot, page)
    page = page or 1
    if called[page] and called[page][slot] then return called[page][slot] end
    local _, id = SP.ChosenTotem(slot, SP.Calls[page].set)
    return id
end

function SP.FillMultiCast()
    if type(SetMultiCastSpell) ~= "function" then return end
    for index = 1, 4 * #SP.Calls do
        local button = _G["MultiCastActionButton" .. index]
        local page = math.floor((index - 1) / 4) + 1
        local call = SP.Calls[page]
        if button and button.CalculateAction and (page == 1 or SP.Knows(call.spell)) then
            -- the button's id is the page's offset plus the totem slot
            local number = SP.Number(SP.Call(button.GetID, button))
            local slot = number and (number - 1) % 4 + 1
            local _, id = SP.ChosenTotem(slot or 0, call.set)
            local action = SP.Number(SP.Call(button.CalculateAction, button))
            if id and action then
                -- writing a slot sends an event that fills the bars again: only when it is something new
                local kind, there = SP.Call(GetActionInfo, action)
                if kind ~= "spell" or SP.Number(there) ~= id then pcall(SetMultiCastSpell, action, id) end
                called[page] = called[page] or {}
                called[page][slot] = id
            end
        end
    end
end

local function paintTotem(slot)
    local row = rows[slot]
    local color = SP.Elements[slot].color
    local state = SP.TotemState(slot)
    local entry = row.entry
    local standing = SP.StandingTotem(slot, state)
    row.standing = standing ~= entry and standing or nil
    if row.standing then
        row.name:SetText(SP.DisplayName(standing) .. " |cffa9adb6(" .. L("Set") .. ": " .. (entry and SP.DisplayName(entry) or "–") .. ")|r")
        row.icon:SetTexture(state.icon or SP.SpellIcon(standing.ranks[1][1]))
    elseif entry then
        row.name:SetText(SP.DisplayName(entry))
        if row.spell then row.icon:SetTexture(SP.SpellIcon(row.spell)) end
    else
        local first = SP.FirstTotemLevel(slot)
        local level = SP.Number(SP.Call(UnitLevel, "player")) or 1
        local note = first and (level >= first and L("learn at the trainer") or string.format(L("from level %d"), first)) or L("not learned yet")
        row.name:SetText(SP.ElementName(slot) .. " · " .. note)
    end
    row.name:SetTextColor(entry and .9 or .55, entry and .92 or .58, entry and .94 or .62)
    row.stripe:SetColorTexture(color[1], color[2], color[3], state.active and 1 or .35)
    if state.active and state.left then
        local ending = state.left <= 8
        row.time:SetText(SP.Duration(state.left))
        row.time:SetTextColor(ending and 1 or .9, ending and .35 or .92, ending and .25 or .94)
        row.fill:SetWidth(math.max(1, (WIDTH - 60) * (state.duration and state.duration > 0 and state.left / state.duration or 0)))
        row.fill:Show()
        row.cooldown:Hide()
    elseif state.active then
        row.time:SetText("")
        row.fill:Hide()
        local duration = SP.TotemDuration(slot)
        if duration and row.cooldown.SetCooldownFromDurationObject then
            pcall(row.cooldown.SetCooldownFromDurationObject, row.cooldown, duration)
            row.cooldown:Show()
        end
    else
        row.time:SetText("")
        row.fill:Hide()
        row.cooldown:Hide()
    end
    local missing = SP.db.warnTotemItem and entry and not SP.HasTotemItem(slot)
    row:SetBackdropBorderColor(missing and .79 or .17, missing and .54 or .2, missing and .17 or .25, 1)
    local out = SP.TotemOutOfRange(slot)
    SP.RangeSeen(slot, out)
    SP.FollowBeat(slot)
    if out then
        row:SetBackdropColor(.45, .08, .08, 1)
    else
        row:SetBackdropColor(.11, .13, .17, 1)
    end
    row.hint = missing and string.format(L("%s totem missing from your bags"), SP.ElementName(slot))
        or L("Left click: drop totem. Right click: choose.")
end

-- Ankh, Shiny Fish Scales and Fish Oil as tiles: icon and how many are left,
-- orange when they run low, red when they are gone. On the icon: the Ankh's
-- cooldown, or in green how long Water Breathing or Water Walking still runs.
local STOCK = { ok = { .56, .88, .68 }, low = { 1, .65, .15 }, gone = { 1, .3, .25 } }

local function stockShown()
    local list = {}
    for _, item in ipairs(SP.Stock()) do
        local wanted = SP.db.barReagents
        if item.item == SP.ANKH then wanted = SP.db.barAnkh end
        if wanted then list[#list + 1] = item end
    end
    return list
end

local function paintStock()
    local shown = {}
    -- the tiles are secure buttons: they only move, show or hide out of combat
    local locked = SP.InCombat()
    for index, item in ipairs(stockShown()) do
        local tile = extras.stock[item.item]
        shown[item.item] = true
        local color = STOCK[item.level]
        if not locked then tile:SetPoint("TOPLEFT", extras.strip, "TOPLEFT", (index - 1) * (tile:GetWidth() + 6), 0) end
        tile.icon:SetTexture(item.icon or 134400)
        tile.icon:SetDesaturated(item.count == 0)
        tile.count:SetText(tostring(item.count))
        tile.count:SetTextColor(color[1], color[2], color[3])
        local calm, red = item.level == "ok", item.level == "gone"
        tile:SetBackdropBorderColor(calm and .17 or color[1], calm and .2 or color[2], calm and .25 or color[3], 1)
        tile:SetBackdropColor(red and .35 or .11, red and .08 or .13, red and .08 or .17, 1)
        if item.active then
            tile.wait:SetText(item.buffLeft and SP.Duration(item.buffLeft) or "")
            tile.wait:SetTextColor(.56, .88, .68)
        else
            tile.wait:SetText(item.left and item.left > 0 and SP.Duration(item.left) or "")
            tile.wait:SetTextColor(1, 1, 1)
        end
        tile.data = item
        if not locked then tile:Show() end
    end
    for id, tile in pairs(extras.stock) do
        if not shown[id] and not locked then tile:Hide() end
    end
end

function SP.RefreshBar()
    if not bar then return end
    -- the bar holds secure buttons: it may only appear or vanish out of combat
    if not SP.InCombat() then bar:SetShown(SP.db.showBar) end
    if not bar:IsShown() then return end
    for _, slot in ipairs(SP.SlotOrder) do paintTotem(slot) end
    local imbues = SP.WeaponImbues()
    local text, warn = SP.ImbueLine(imbues.main)
    warn = warn and SP.db.warnImbue
    extras.weapon.name:SetText(L("Weapon"))
    extras.weapon.time:SetText(text)
    extras.weapon.time:SetTextColor(warn and .95 or .9, warn and .76 or .92, warn and .48 or .94)
    local shield = SP.ShieldState()
    extras.shield.name:SetText(L("Shield"))
    if shield then
        extras.shield.time:SetText(shield.charges and string.format(L("%d charges"), shield.charges) or SP.Duration(shield.left))
        extras.shield.time:SetTextColor(.9, .92, .94)
    else
        extras.shield.time:SetText(L("off"))
        extras.shield.time:SetTextColor(.95, .76, .48)
    end
    -- a missing shield or imbue colours its whole row
    local bare = not imbues.main and not imbues.hidden and extras.weapon.spell and SP.db.warnImbue
    extras.weapon:SetBackdropColor(bare and .45 or .11, bare and .08 or .13, bare and .08 or .17, 1)
    local open = not shield and extras.shield.spell and SP.db.warnShield
    extras.shield:SetBackdropColor(open and .45 or .11, open and .08 or .13, open and .08 or .17, 1)
    paintStock()
end

function SP.WarnBar(text, slot)
    if not text then return end
    if slot then SP.Alert("destroyed", slot) end
    if not bar then return end
    bar.warning:SetText(text)
    bar.warning:Show()
    bar.warningUntil = SP.Now() + 6
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, .55, .2) end
end

local function smallButton(name, text, anchor, x)
    local button = CreateFrame("Button", name, bar, "SecureActionButtonTemplate,BackdropTemplate")
    button:SetSize((WIDTH - 18) / 2, 24)
    button:RegisterForClicks("AnyUp", "AnyDown")
    backdrop(button, .09, .19, .32, 1)
    button.text = label(button, 11)
    button.text:SetPoint("CENTER")
    button.text:SetText(text)
    button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, -6)
    return button
end

-- Drag the corner to scale the whole bar, buttons included: the top left
-- corner stays put and the dragged corner follows the mouse.
local function scaleGrip()
    local grip = CreateFrame("Button", nil, bar)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -1, 1)
    grip:SetFrameLevel((bar:GetFrameLevel() or 1) + 5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function cursor()
        local x, y = SP.Call(GetCursorPosition)
        local ui = SP.Number(UIParent:GetEffectiveScale()) or 1
        return (SP.Number(x) or 0) / ui, (SP.Number(y) or 0) / ui
    end
    local function pin(value)
        bar:SetScale(value)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", grip.left / value, grip.top / value)
    end
    grip:SetScript("OnMouseDown", function(_, mouse)
        if mouse ~= "LeftButton" or SP.db.lockBar or SP.InCombat() then return end
        local left, top = SP.Number(bar:GetLeft()), SP.Number(bar:GetTop())
        if not left or not top then return end
        GameTooltip:Hide()
        local current = bar:GetScale()
        grip.left, grip.top = left * current, top * current
        grip.width, grip.height = bar:GetWidth(), bar:GetHeight()
        grip.sizing = true
        grip:SetScript("OnUpdate", function()
            if SP.InCombat() then grip:GetScript("OnMouseUp")(grip, "LeftButton") return end
            local x, y = cursor()
            local value = math.max((x - grip.left) / grip.width, (grip.top - y) / grip.height)
            value = math.floor(math.max(.6, math.min(2, value)) * 100 + .5) / 100
            if value ~= bar:GetScale() then pin(value) SP.KeepHandles(bar) end
        end)
    end)
    grip:SetScript("OnMouseUp", function(_, mouse)
        if mouse ~= "LeftButton" or not grip.sizing then return end
        grip:SetScript("OnUpdate", nil)
        grip.sizing = nil
        local value = bar:GetScale()
        SP.db.barScale = value
        SP.db.barPosition = { "TOPLEFT", "BOTTOMLEFT", grip.left / value, grip.top / value }
        SP.RenderWindow()
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Drag corner to resize"))
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", GameTooltip_Hide)
    return grip
end

function SP.CreateBar()
    bar = CreateFrame("Frame", "ShamanPilotBar", UIParent, "BackdropTemplate")
    bar:SetSize(WIDTH, 10)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    backdrop(bar)
    SP.PlaceBar()
    local head = CreateFrame("Button", nil, bar)
    head:SetPoint("TOPLEFT", 6, -4)
    head:SetPoint("TOPRIGHT", -6, -4)
    head:SetHeight(16)
    head:RegisterForDrag("LeftButton")
    SP.DragBar(head, bar, "barPosition")
    head:SetScript("OnClick", function() SP.ToggleWindow() end)
    bar.head = head
    local title = label(head, 11, .5, .71, 1)
    title:SetPoint("LEFT")
    title:SetText("ShamanPilot")
    local set = label(head, 10, .6, .65, .7)
    set:SetPoint("RIGHT")
    bar.setLabel = set

    local previous = head
    for _, slot in ipairs(SP.SlotOrder) do
        local row = actionRow("ShamanPilotTotem" .. slot)
        SP.WatchClicks(row)
        row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", previous == head and 0 or 0, -4)
        row:SetAttribute("type2", "pilot")
        SP.ShiftDrag(row, bar, "barPosition")
        row:HookScript("OnClick", function(_, button, down)
            if button == "RightButton" and not down then SP.OpenTotems() end
        end)
        SP.AddBeat(row, row.icon, ROW - 6)
        row.stripe = row:CreateTexture(nil, "BORDER")
        row.stripe:SetPoint("TOPLEFT", 1, -1)
        row.stripe:SetPoint("BOTTOMLEFT", 1, 1)
        row.stripe:SetWidth(2)
        row.track = row:CreateTexture(nil, "BORDER")
        row.track:SetColorTexture(.17, .2, .25, 1)
        row.track:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 2)
        row.track:SetSize(WIDTH - 60, 3)
        row.fill = row:CreateTexture(nil, "ARTWORK")
        local color = SP.Elements[slot].color
        row.fill:SetColorTexture(color[1], color[2], color[3], 1)
        row.fill:SetPoint("LEFT", row.track, "LEFT")
        row.fill:SetHeight(3)
        rows[slot] = row
        previous = row
    end
    extras.all = smallButton("ShamanPilotDropAll", L("Drop all"), previous, 0)
    extras.recall = smallButton("ShamanPilotRecall", L("Recall"), previous, (WIDTH - 18) / 2 + 6)
    extras.move = smallButton("ShamanPilotMove", L("Totemic Call"), previous, 0)
    extras.move:SetWidth(WIDTH - 12)
    extras.move:ClearAllPoints()
    extras.move:SetPoint("TOPLEFT", extras.all, "BOTTOMLEFT", 0, -4)
    SP.WatchClicks(extras.move)
    extras.weapon = actionRow("ShamanPilotImbue", 24)
    extras.weapon:SetPoint("TOPLEFT", extras.all, "BOTTOMLEFT", 0, -6)
    extras.shield = actionRow("ShamanPilotShield", 24)
    extras.shield:SetPoint("TOPLEFT", extras.weapon, "BOTTOMLEFT", 0, -4)
    extras.strip = CreateFrame("Frame", nil, bar)
    extras.strip:SetSize(WIDTH - 12, 28)
    extras.stock = {}
    for _, id in ipairs({ SP.ANKH, 17057, 17058 }) do
        local tile = CreateFrame("Button", "ShamanPilotStock" .. id, extras.strip, "SecureActionButtonTemplate,BackdropTemplate")
        tile:RegisterForClicks("AnyUp", "AnyDown")
        SP.WatchClicks(tile)
        tile:SetAttribute("type2", "pilot")
        tile:HookScript("OnClick", function(self, mouse, down)
            if not down and mouse == "LeftButton" and not IsShiftKeyDown() and self.data then SP.NoteBuffClick(self.data.spell) end
        end)
        SP.ShiftDrag(tile, bar, "barPosition")
        tile:SetSize((WIDTH - 24) / 3, 28)
        backdrop(tile, .11, .13, .17, 1)
        tile.icon = tile:CreateTexture(nil, "ARTWORK")
        tile.icon:SetSize(22, 22)
        tile.icon:SetPoint("LEFT", 3, 0)
        tile.icon:SetTexCoord(.08, .92, .08, .92)
        tile.count = tile:CreateFontString(nil, "OVERLAY")
        tile.count:SetFont(STANDARD_TEXT_FONT, 15, "OUTLINE")
        tile.count:SetPoint("RIGHT", -6, 0)
        tile.wait = tile:CreateFontString(nil, "OVERLAY")
        tile.wait:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
        tile.wait:SetPoint("CENTER", tile.icon, "CENTER", 0, 0)
        tile:SetScript("OnEnter", function(self)
            local item = self.data
            if not item then return end
            SP.TooltipAt(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(string.format("%s: %d", item.name, item.count))
            GameTooltip:AddLine(string.format(L("for %s"), SP.SpellName(item.spell, "")), .8, .83, .86, true)
            if item.left and item.left > 0 then GameTooltip:AddLine(string.format(L("Ready in %s"), SP.Duration(item.left)), .94, .82, .54) end
            if item.active then
                GameTooltip:AddLine(item.buffLeft and string.format(L("Active, %s left"), SP.Duration(item.buffLeft)) or L("Active"), .56, .88, .68)
            end
            if item.item ~= SP.ANKH then
                GameTooltip:AddLine(string.format(L("Click: cast %s on yourself."), SP.SpellName(item.spell, "")), .6, .65, .7, true)
            end
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", GameTooltip_Hide)
        extras.stock[id] = tile
    end
    bar.warning = label(bar, 11, .95, .76, .48)
    bar.warning:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 8, 6)
    bar.warning:SetWidth(WIDTH - 14)
    bar.warning:SetJustifyH("LEFT")
    bar.warning:Hide()
    bar:SetScript("OnUpdate", function(_, delta)
        -- every frame, so the beat moves smoothly
        for _, slot in ipairs(SP.SlotOrder) do
            local share, flash, _
            if SP.db.pulse then share, _, flash = SP.TotemBeat(slot) end
            SP.PaintBeat(rows[slot], share, flash)
        end
        elapsed = elapsed + delta
        if elapsed < .25 then return end
        elapsed = 0
        if bar.warningUntil and SP.Now() > bar.warningUntil then
            bar.warning:Hide()
            bar.warningUntil = nil
        end
        SP.RefreshBar()
    end)
    bar.grip = scaleGrip()
    SP.UpdateBarActions()
end

function SP.PlaceBar()
    if not bar then return end
    bar:ClearAllPoints()
    local spot = SP.db.barPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        bar:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        bar:SetPoint("LEFT", UIParent, "LEFT", 260, -80)
    end
end

-- which lines the bar shows and how big it is; secure buttons only move out of combat
function SP.LayoutBar()
    if not bar or SP.InCombat() then return end
    bar:SetScale(SP.db.barScale or 1)
    SP.KeepHandles(bar)
    bar.grip:SetShown(not SP.db.lockBar)
    -- each part hangs below the one before it, the hidden ones are skipped
    local totems, weapons = SP.db.barTotems, SP.db.barWeapons
    for _, slot in ipairs(SP.SlotOrder) do rows[slot]:SetShown(totems) end
    extras.all:SetShown(totems)
    extras.recall:SetShown(totems)
    local move = totems and SP.MoveShown()
    extras.move:SetShown(move)
    extras.weapon:SetShown(weapons)
    extras.shield:SetShown(weapons)
    local last, height = bar.head, 4 + 16
    if totems then last, height = extras.all, height + 4 * (ROW + 4) + 30 end
    if move then last, height = extras.move, height + 4 + (extras.move:GetHeight() or 0) end
    extras.weapon:ClearAllPoints()
    extras.weapon:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
    if weapons then last, height = extras.shield, height + 56 end
    extras.strip:ClearAllPoints()
    extras.strip:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
    if #stockShown() > 0 then height = height + 34 end
    bar:SetHeight(height + 22)
end

function SP.RefreshSetLabel()
    if not bar then return end
    for _, entry in ipairs(SP.Sets) do
        if entry[1] == SP.ActiveSet() then bar.setLabel:SetText(L("Set") .. ": " .. SP.SetName(entry)) end
    end
end
