local _, SP = ...
local L = SP.L

-- Weapon imbue and shield as their own bar, built like the single totem bar:
-- a left click casts the chosen spell, a right click folds out every imbue or
-- shield you know. In there a left click casts and keeps the spell as the new
-- choice, a right click only makes it the choice.
local SIZE, GAP, FOLD = 36, 4, 4
local WATER_SHIELD = 408510
local bar
local slots = {}
local pending = false
local elapsed = 0

-- Water Shield is a talent in Forever, so it is not in the spell list
local waterShield = { name = "Water Shield", kind = "shield", ranks = { { WATER_SHIELD, 20 } } }

function SP.ShieldList()
    local list = {}
    for _, entry in ipairs(SP.ByKind("shield")) do list[#list + 1] = entry end
    list[#list + 1] = waterShield
    return list
end

function SP.ChosenShield()
    local picked = SP.db.shield
    for _, entry in ipairs(SP.ShieldList()) do
        if entry.name == picked then
            local _, id = SP.KnownRank(entry)
            if id then return entry, id end
        end
    end
    for _, entry in ipairs(SP.ShieldList()) do
        local _, id = SP.KnownRank(entry)
        if id then return entry, id end
    end
end

local KINDS = {
    weapon = { choices = function() return SP.ByKind("imbue") end, chosen = SP.ChosenImbue, key = "imbue", title = "Weapon imbue" },
    shield = { choices = SP.ShieldList, chosen = SP.ChosenShield, key = "shield", title = "Shield" },
}

local function outlined(parent, size)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    text:SetTextColor(1, 1, 1)
    return text
end

local function tooltip(self)
    SP.BarTooltip(self, bar.direction or SP.FoldDirection(), self.inside)
    if self.spell then GameTooltip:SetSpellByID(self.spell) else GameTooltip:SetText(self.title or "ShamanPilot") end
    if self.hint then GameTooltip:AddLine(self.hint, .6, .65, .7, true) end
    if not SP.db.lockBar then GameTooltip:AddLine(L("Shift + drag moves the bar while it is unlocked."), .94, .82, .54, true) end
    GameTooltip:Show()
end

local function iconButton(name, parent, size)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    if SP.ShareButton then SP.ShareButton(button) end
    button:SetSize(size, size)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(.08, .92, .08, .92)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetPoint("TOPLEFT", -1, 1)
    button.border:SetPoint("BOTTOMRIGHT", 1, -1)
    button.border:SetColorTexture(.17, .2, .25, 1)
    button.time = outlined(button, 12)
    button.time:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

-- fill the main buttons and their fold-outs; secure attributes only out of combat
function SP.UpdateWeaponActions()
    if not bar then return end
    if SP.InCombat() then pending = true return end
    pending = false
    bar:SetShown(SP.db.weaponBar)
    bar:SetScale(SP.db.weaponScale or 1)
    local strip = SP.KeepHandles(bar)
    SP.ArrangeBar(bar, { { slots.weapon.main }, { slots.shield.main } }, SIZE, GAP)
    bar.grip:SetShown(not SP.db.lockBar)
    bar.head.back:SetShown(not SP.db.lockBar)
    bar.head.hint:SetShown(not SP.db.lockBar)
    for _, kind in ipairs({ "weapon", "shield" }) do
        local slot = slots[kind]
        local _, id = KINDS[kind].chosen()
        -- nothing learned yet: the first spell of its kind, greyed, with its level
        local first = KINDS[kind].choices()[1]
        slot.main.spell = id or (first and first.ranks[1][1])
        slot.main.known = id ~= nil
        slot.main.hint = id and L("Left click: cast. Right click: all you know, to pick another.")
            or (first and string.format(L("from level %d"), SP.FirstLevel(first)))
        slot.main:SetAttribute("type", id and "spell" or nil)
        slot.main:SetAttribute("spell", id)
        slot.main.icon:SetTexture(slot.main.spell and SP.SpellIcon(slot.main.spell) or 134400)
        slot.main.icon:SetDesaturated(id == nil)
        local used = 0
        for _, entry in ipairs(KINDS[kind].choices()) do
            local _, known = SP.KnownRank(entry)
            if known and used < FOLD then
                used = used + 1
                local button = slot.fold.buttons[used]
                button.spell = known
                button.entry = entry
                button:SetAttribute("type", "spell")
                button:SetAttribute("spell", known)
                button.icon:SetTexture(SP.SpellIcon(known) or 134400)
                button:Show()
            end
        end
        for index = used + 1, FOLD do
            slot.fold.buttons[index]:SetAttribute("type", nil)
            slot.fold.buttons[index]:Hide()
        end
        local step = SIZE - 2 + GAP
        local direction = SP.FoldDirection(bar, used * step + 24)
        local pad = direction == "up" and (strip + 2) or GAP
        slot.fold:SetAttribute("hover", SP.db.flyoutHover == true)
        slot.fold.count = used
        bar.direction = direction
        -- an open fold-out with the same spells stays open when bags or quests refresh the bars
        local ids = { direction, tostring(pad), tostring(SP.db.flyoutHover) }
        for index = 1, used do ids[#ids + 1] = tostring(slot.fold.buttons[index].spell) end
        local signature = table.concat(ids, ":")
        if slot.fold.signature ~= signature then
            slot.fold.signature = signature
            SP.ArrangeFold(slot.fold, slot.main, slot.fold.buttons, used, SIZE, step, pad, direction)
            slot.fold:Hide()
        end
    end
    SP.RefreshWeaponBar()
end

function SP.WeaponPending()
    return pending
end

function SP.RefreshWeaponBar()
    if not bar or not bar:IsShown() then return end
    local imbue = SP.WeaponImbues().main
    local weapon = slots.weapon.main
    if not weapon.known then
        weapon.time:SetText("")
        weapon.border:SetColorTexture(.17, .2, .25, 1)
    elseif imbue then
        local text, low = SP.ImbueLine(imbue)
        weapon.time:SetText(text)
        weapon.time:SetTextColor(1, (low and SP.db.warnImbue) and .55 or 1, (low and SP.db.warnImbue) and .35 or 1)
        weapon.border:SetColorTexture(.55, .8, .6, 1)
    else
        weapon.time:SetText("")
        weapon.border:SetColorTexture(.75, .25, .2, 1)
    end
    local shield = SP.ShieldState()
    local main = slots.shield.main
    if not main.known then
        main.time:SetText("")
        main.border:SetColorTexture(.17, .2, .25, 1)
    elseif shield then
        main.time:SetText(shield.charges and tostring(shield.charges) or SP.Duration(shield.left))
        main.border:SetColorTexture(.55, .8, .6, 1)
    else
        main.time:SetText("")
        main.border:SetColorTexture(.75, .25, .2, 1)
    end
    -- what is missing turns red, not only its frame
    local bare = weapon.known and not imbue
    weapon.icon:SetVertexColor(1, bare and .35 or 1, bare and .35 or 1)
    local open = main.known and not shield
    main.icon:SetVertexColor(1, open and .35 or 1, open and .35 or 1)
    local last = shield and shield.charges == 1
    main.time:SetTextColor(1, last and .6 or 1, last and .2 or 1)
end

local function place()
    bar:ClearAllPoints()
    local spot = SP.db.weaponPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        bar:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 230, 190)
    end
end
SP.PlaceWeaponBar = function() if bar then place() end end

local function scaleGrip()
    local grip = CreateFrame("Button", nil, bar)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
    grip:SetFrameLevel((bar:GetFrameLevel() or 1) + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function(_, mouse)
        if mouse ~= "LeftButton" or SP.db.lockBar or SP.InCombat() then return end
        local left, top = SP.Number(bar:GetLeft()), SP.Number(bar:GetTop())
        if not left or not top then return end
        local current = bar:GetScale()
        grip.left, grip.top = left * current, top * current
        grip.width, grip.height = bar:GetWidth(), bar:GetHeight()
        grip.sizing = true
        grip:SetScript("OnUpdate", function()
            if SP.InCombat() then grip:GetScript("OnMouseUp")(grip, "LeftButton") return end
            local x, y = SP.Call(GetCursorPosition)
            local ui = SP.Number(UIParent:GetEffectiveScale()) or 1
            x, y = (SP.Number(x) or 0) / ui, (SP.Number(y) or 0) / ui
            local value = math.max((x - grip.left) / grip.width, (grip.top - y) / grip.height)
            value = math.floor(math.max(.6, math.min(2, value)) * 100 + .5) / 100
            if value ~= bar:GetScale() then
                bar:SetScale(value)
                SP.KeepHandles(bar)
                SP.ArrangeBar(bar, { { slots.weapon.main }, { slots.shield.main } }, SIZE, GAP)
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", grip.left / value, grip.top / value)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function(_, mouse)
        if mouse ~= "LeftButton" or not grip.sizing then return end
        grip:SetScript("OnUpdate", nil)
        grip.sizing = nil
        local value = bar:GetScale()
        SP.db.weaponScale = value
        SP.db.weaponPosition = { "TOPLEFT", "BOTTOMLEFT", grip.left / value, grip.top / value }
    end)
    return grip
end

function SP.CreateWeaponBar()
    bar = CreateFrame("Frame", "ShamanPilotWeaponBar", UIParent)
    bar:SetSize(2 * SIZE + GAP, SIZE + 16)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    place()

    local head = CreateFrame("Frame", nil, bar)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(16)
    head:EnableMouse(true)
    SP.DragBar(head, bar, "weaponPosition")
    head.back = head:CreateTexture(nil, "BACKGROUND")
    head.back:SetAllPoints()
    head.back:SetColorTexture(.94, .82, .54, .18)
    head.hint = outlined(head, 9)
    head.hint:SetPoint("CENTER")
    head.hint:SetTextColor(.94, .82, .54)
    head.hint:SetText(L("drag"))
    bar.head = head

    local previous
    for _, kind in ipairs({ "weapon", "shield" }) do
        local fold = CreateFrame("Frame", "ShamanPilotFold" .. kind, bar, "SecureHandlerEnterLeaveTemplate")
        fold:SetFrameStrata("HIGH")
        fold:EnableMouse(true)
        fold:SetAttribute("_onleave", [=[
            if self:GetAttribute("hover") and not self:IsUnderMouse(true) and not self:GetFrameRef("zone"):IsUnderMouse(true) then
                self:Hide()
            end
        ]=])
        fold:Hide()
        fold.buttons = {}
        for index = 1, FOLD do
            local button = iconButton("ShamanPilotFold" .. kind .. index, fold, SIZE - 2)
            button.hint = L("Left click: cast it now and keep it. Right click: only pick it, without casting.")
            button.inside = true
            button:SetAttribute("type2", "pilot")
            -- the main button takes the pick at once, so it holds in combat too
            SecureHandlerWrapScript(button, "OnClick", fold, [=[
                if down then return end
                local spell = self:GetAttribute("spell")
                if spell and (button == "LeftButton" or button == "RightButton") then
                    local main = owner:GetFrameRef("main")
                    main:SetAttribute("type", "spell")
                    main:SetAttribute("spell", spell)
                end
                owner:Hide()
            ]=])
            SecureHandlerWrapScript(button, "OnEnter", fold, [=[ return ]=])
            SecureHandlerWrapScript(button, "OnLeave", fold, [=[
                if owner:GetAttribute("hover") and not owner:IsUnderMouse(true) and not owner:GetFrameRef("zone"):IsUnderMouse(true) then
                    owner:Hide()
                end
            ]=])
            -- remember the pick; in combat only the icon follows, the rest after the fight
            button:HookScript("OnClick", function(self, mouse, down)
                if down or (mouse ~= "LeftButton" and mouse ~= "RightButton") or not self.entry then return end
                SP.db[KINDS[kind].key] = self.entry.name
                if not SP.InCombat() then SP.UpdateWeaponActions() SP.SettingsChanged() return end
                pending = true
                local main = slots[kind].main
                main.spell, main.known = self.spell, true
                main.icon:SetTexture(SP.SpellIcon(self.spell) or 134400)
                main.icon:SetDesaturated(false)
                if SP.TellMaxDps then SP.TellMaxDps() end
            end)
            button:Hide()
            fold.buttons[index] = button
        end
        local main = iconButton("ShamanPilot" .. kind .. "Button", bar, SIZE)
        if previous then main:SetPoint("LEFT", previous, "RIGHT", GAP, 0) else main:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0) end
        main.title = L(KINDS[kind].title)
        main.hint = L("Left click: cast. Right click: all you know, to pick another.")
        SecureHandlerWrapScript(main, "OnClick", fold, [=[
            if button ~= "RightButton" then return end
            if not down then
                local other = owner:GetFrameRef("other")
                if other then other:Hide() end
                if owner:IsShown() then owner:Hide() else owner:Show() end
            end
            return false
        ]=])
        SecureHandlerWrapScript(main, "OnEnter", fold, [=[
            if not owner:GetAttribute("hover") then return end
            local other = owner:GetFrameRef("other")
            if other then other:Hide() end
            owner:Show()
        ]=])
        SecureHandlerWrapScript(main, "OnLeave", fold, [=[
            if owner:GetAttribute("hover") and not owner:IsUnderMouse(true) then owner:Hide() end
        ]=])
        SecureHandlerSetFrameRef(fold, "zone", main)
        SecureHandlerSetFrameRef(fold, "main", main)
        SP.ShiftDrag(main, bar, "weaponPosition")
        slots[kind] = { main = main, fold = fold }
        previous = main
    end
    SecureHandlerSetFrameRef(slots.weapon.fold, "other", slots.shield.fold)
    SecureHandlerSetFrameRef(slots.shield.fold, "other", slots.weapon.fold)

    bar.grip = scaleGrip()
    bar:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .5 then return end
        elapsed = 0
        SP.RefreshWeaponBar()
    end)
    SP.UpdateWeaponActions()
end
