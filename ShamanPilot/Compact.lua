local _, SP = ...
local L = SP.L

-- The single totem bar: set switch, one button per element, drop all and
-- recall. Each element has a button for every set; the set switch is a
-- secure handler, so it can change the set during combat as well.
local SIZE, GAP = 36, 4

-- names in the game's key binding window (Bindings.xml)
BINDING_HEADER_SHAMANPILOT = "ShamanPilot"
for name, text in pairs({
    ShamanPilotKey2 = "Drop earth totem", ShamanPilotKey1 = "Drop fire totem", ShamanPilotKey3 = "Drop water totem",
    ShamanPilotKey4 = "Drop air totem", ShamanPilotBarDropAll = "Drop all totems", ShamanPilotBarRecall = "Totemic Recall",
    ShamanPilotSetSwitch = "Next totem set", ShamanPilotweaponButton = "Cast weapon imbue", ShamanPilotshieldButton = "Cast shield",
}) do
    -- a mouse button of its own: "shift" on the bars belongs to dragging, a key binding may use it
    _G["BINDING_NAME_CLICK " .. name .. ":Keys"] = L(text)
end
_G["BINDING_NAME_CLICK ShamanPilotSetSwitch:KeysBack"] = L("Previous totem set")
local white = "Interface\\Buttons\\WHITE8X8"
local bar, switch, all, recall
local buttons = {}
local keys = {}
local flyouts = {}
-- Call of the Ancestors: a second button in this bar, or a bar of its own
local second, callBar, callDrop
local callButtons, callFlyouts = {}, {}
local FLYOUT = 7
local pending = false
local elapsed = 0

local function outlined(parent, size)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    text:SetTextColor(1, 1, 1)
    return text
end

local function iconButton(name, template, parent)
    local button = CreateFrame("Button", name, parent or bar, template)
    if template and SP.ShareButton then SP.ShareButton(button) end
    button:SetSize(SIZE, SIZE)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(.08, .92, .08, .92)
    button.range = button:CreateTexture(nil, "OVERLAY")
    button.range:SetAllPoints()
    button.range:SetColorTexture(.85, .1, .1, .45)
    button.range:Hide()
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints()
    button.cooldown:SetDrawEdge(false)
    button.cooldown:SetHideCountdownNumbers(true)
    button.time = outlined(button, 12)
    button.time:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
    -- the beat of totems that work in pulses, and how many of the group are in range
    button.beat = button:CreateTexture(nil, "OVERLAY")
    button.beat:SetPoint("TOPLEFT", 1, -1)
    button.beat:SetSize(1, 3)
    button.beat:SetColorTexture(1, .95, .6, .95)
    button.beat:Hide()
    button.near = outlined(button, 10)
    button.near:SetPoint("TOPRIGHT", -1, -4)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetPoint("TOPLEFT", -1, 1)
    button.border:SetPoint("BOTTOMRIGHT", 1, -1)
    button.border:SetColorTexture(.17, .2, .25, 1)
    return button
end

local function setIndex(key)
    for index, entry in ipairs(SP.Sets) do
        if entry[1] == key then return index end
    end
    return 1
end

-- what the set switch shows: the set's initial letter
local function paintSwitch()
    local index = SP.Number(switch:GetAttribute("set")) or 1
    local entry = SP.Sets[index] or SP.Sets[1]
    local name = SP.SetName(entry)
    -- the first letter, also for names that start with an umlaut
    switch.label:SetText(name:match("^[%z\1-\127\194-\244][\128-\191]*") or "")
    bar.setLabel:SetText(L("Set") .. ": " .. name)
end

-- Fill every set's buttons and show the active set. Attributes of secure
-- buttons only change out of combat.
-- set switch, the four elements, then drop all and recall
local function arrange()
    local items = { { switch } }
    for _, slot in ipairs(SP.SlotOrder) do items[#items + 1] = buttons[slot] end
    items[#items + 1] = { all, gap = 4 }
    if SP.CallMode() == "button" then items[#items + 1] = { second } end
    items[#items + 1] = { recall }
    SP.ArrangeBar(bar, items, SIZE, GAP)
end

local function arrangeCall()
    local items = {}
    for _, slot in ipairs(SP.SlotOrder) do items[#items + 1] = { callButtons[slot] } end
    items[#items + 1] = { callDrop, gap = 4 }
    SP.ArrangeBar(callBar, items, SIZE, GAP)
end

-- where Call of the Ancestors goes: "button" in this bar (the default), a "bar" of its own, or "off"
function SP.CallMode()
    local mode = SP.db and SP.db.callMode
    if mode == "bar" or mode == "off" then return mode end
    return "button"
end

-- The call button: Call of the Ancestors once it is learned, before that its
-- four totems one per click.
local function fillCall(button)
    local names = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local _, id = SP.ChosenTotem(slot, SP.CALL_SET)
        if id then names[#names + 1] = SP.SpellName(id) end
    end
    button.icon:SetTexture(SP.SpellIcon(SP.CALL_OF_THE_ANCESTORS) or 134400)
    if SP.Knows(SP.CALL_OF_THE_ANCESTORS) then
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", SP.CALL_OF_THE_ANCESTORS)
        button.spell = SP.CALL_OF_THE_ANCESTORS
    else
        button:SetAttribute("type", #names > 0 and "macro" or nil)
        button:SetAttribute("macrotext", "/castsequence reset=combat/15 " .. table.concat(names, ", "))
        button.spell = nil
    end
    button.title = SP.SpellName(SP.CALL_OF_THE_ANCESTORS, L("Call of the Ancestors"))
    button.totems = #names > 0 and table.concat(names, ", ") or nil
    button.icon:SetDesaturated(button:GetAttribute("type") == nil)
end

function SP.UpdateCompactActions()
    if not bar then return end
    if SP.InCombat() then pending = true return end
    pending = false
    bar:SetShown(SP.db.compactBar)
    SP.ApplyBlizzardTotemBar()
    bar:SetScale(SP.db.compactScale or 1)
    SP.KeepHandles(bar)
    arrange()
    bar.grip:SetShown(not SP.db.lockBar)
    -- unlocked, the strip on top is a visible handle
    bar.head.back:SetShown(not SP.db.lockBar)
    -- on a vertical bar the strip has only room for the name of the set
    bar.head.hint:SetShown(not SP.db.lockBar and not SP.Vertical())
    local active = setIndex(SP.ActiveSet())
    switch:SetAttribute("count", #SP.Sets)
    switch:SetAttribute("set", active)
    for _, slot in ipairs(SP.SlotOrder) do
        for index = 1, SP.MAX_SETS do
            local button = buttons[slot][index]
            local entry = SP.Sets[index]
            local totem, id
            if entry then totem, id = SP.ChosenTotem(slot, entry[1]) end
            button.spell = id
            button.entry = totem
            button:SetAttribute("type", id and "spell" or nil)
            button:SetAttribute("spell", id)
            button.icon:SetTexture(id and SP.SpellIcon(id) or 134400)
            button.icon:SetDesaturated(id == nil)
            button:SetShown(index == active)
            -- nothing learned yet: say what it is and from which level
            button.title = not id and SP.ElementName(slot) or nil
            if id then
                button.hint = L("Left click: drop totem. Right click: all totems of this element.")
            else
                local first = SP.FirstTotemLevel(slot)
                local level = SP.Number(SP.Call(UnitLevel, "player")) or 1
                button.hint = first and (level >= first and L("learn at the trainer") or string.format(L("from level %d"), first)) or L("not learned yet")
            end
        end
        keys[slot]:SetAttribute("spell", buttons[slot][active].spell)
    end
    -- the call's bar in place first: its fold-outs open by where it stands
    callBar:SetShown(SP.CallMode() == "bar")
    callBar:SetScale(SP.db.callScale or 1)
    SP.KeepHandles(callBar)
    arrangeCall()
    callBar.grip:SetShown(not SP.db.lockBar)
    callBar.head.back:SetShown(not SP.db.lockBar)
    callBar.head.hint:SetShown(not SP.db.lockBar and not SP.Vertical())
    SP.LayoutFlyouts()
    -- For a set chosen in combat: Blizzard's bar keeps the old totems until the fight is over, so "Drop all" casts the
    -- new ones in turn. The set switch exchanges the action by itself (its snippet below).
    for _, button in ipairs({ all, _G.ShamanPilotDropAll }) do
        for index = 1, SP.MAX_SETS do
            local entry, names = SP.Sets[index], {}
            for _, slot in ipairs(entry and SP.SlotOrder or {}) do
                local id = buttons[slot][index].spell
                if id then names[#names + 1] = SP.SpellName(id) end
            end
            button:SetAttribute("turn" .. index, #names > 0 and "/castsequence reset=combat/15 " .. table.concat(names, ", ") or nil)
        end
        button:SetAttribute("callset", SP.Knows(SP.CALL_OF_THE_ELEMENTS) and active or nil)
    end
    if SP.Knows(SP.CALL_OF_THE_ELEMENTS) then
        all:SetAttribute("type", "spell")
        all:SetAttribute("spell", SP.CALL_OF_THE_ELEMENTS)
        all.icon:SetTexture(SP.SpellIcon(SP.CALL_OF_THE_ELEMENTS))
        all.spell = SP.CALL_OF_THE_ELEMENTS
        all.hint = nil
    else
        local names = {}
        for _, slot in ipairs(SP.SlotOrder) do
            local button = buttons[slot][active]
            if button.spell then names[#names + 1] = SP.SpellName(button.spell) end
        end
        all:SetAttribute("type", #names > 0 and "macro" or nil)
        all:SetAttribute("macrotext", "/castsequence reset=combat/15 " .. table.concat(names, ", "))
        -- Call of the Elements' own icon, greyed until it is learned
        all.icon:SetTexture(SP.SpellIcon(SP.CALL_OF_THE_ELEMENTS) or 134400)
        all.spell = nil
        all.hint = L("One totem per click, one after the other. From level 20 Call of the Elements drops all four at once.")
    end
    all.icon:SetDesaturated(all:GetAttribute("type") == nil)
    local known = SP.Knows(SP.TOTEMIC_RECALL)
    recall:SetAttribute("type", known and "spell" or nil)
    recall:SetAttribute("spell", SP.TOTEMIC_RECALL)
    recall.spell = SP.TOTEMIC_RECALL
    recall.icon:SetTexture(SP.SpellIcon(SP.TOTEMIC_RECALL) or 134400)
    recall.icon:SetDesaturated(not known)
    local mode = SP.CallMode()
    second:SetShown(mode == "button")
    fillCall(second)
    second.hint = (second.spell and L("Drops the four totems chosen for this call.") or L("One totem per click. From level 30 Call of the Ancestors drops all four at once."))
        .. " " .. L("Right click: choose its totems.")
    for _, slot in ipairs(SP.SlotOrder) do
        local button = callButtons[slot]
        local totem, id = SP.ChosenTotem(slot, SP.CALL_SET)
        button.spell, button.entry = id, totem
        button:SetAttribute("type", id and "spell" or nil)
        button:SetAttribute("spell", id)
        button.icon:SetTexture(id and SP.SpellIcon(id) or 134400)
        button.icon:SetDesaturated(id == nil)
        button.title = not id and SP.ElementName(slot) or nil
        button.hint = id and L("Left click: drop totem. Right click: all totems of this element.") or L("not learned yet")
    end
    fillCall(callDrop)
    callDrop.hint = callDrop.spell and L("Drops the four totems chosen for this call.")
        or L("One totem per click. From level 30 Call of the Ancestors drops all four at once.")
    paintSwitch()
    SP.RefreshCompact()
end

-- Fill each element's fold-out with every totem of that element you know,
-- highest rank, and open it upwards or downwards.
local function layoutFlyouts(list, anchorOf, holder)
    for _, slot in ipairs(SP.SlotOrder) do
        local fly = list[slot]
        local used = 0
        for _, entry in ipairs(SP.TotemsFor(slot)) do
            local _, id = SP.KnownRank(entry)
            if id and used < FLYOUT then
                used = used + 1
                local button = fly.buttons[used]
                button.spell = id
                button.entry = entry
                button:SetAttribute("type", "spell")
                button:SetAttribute("spell", id)
                button.icon:SetTexture(SP.SpellIcon(id) or 134400)
                button:Show()
            end
        end
        for index = used + 1, FLYOUT do
            fly.buttons[index]:SetAttribute("type", nil)
            fly.buttons[index]:Hide()
        end
        local step = SIZE - 2 + GAP
        -- upwards the fold-out also spans the drag strip above the bar
        local direction = SP.FoldDirection(holder, used * step + 24)
        local pad = direction == "up" and (holder.head:GetHeight() + 2) or GAP
        fly:SetAttribute("hover", SP.db.flyoutHover == true)
        fly.count = used
        holder.direction = direction
        -- bags and quests refresh the bars all the time: an open fold-out with the same totems stays open
        local ids = { direction, tostring(pad), tostring(SP.db.flyoutHover) }
        for index = 1, used do ids[#ids + 1] = tostring(fly.buttons[index].spell) end
        local signature = table.concat(ids, ":")
        if fly.signature ~= signature then
            fly.signature = signature
            SP.ArrangeFold(fly, anchorOf(slot), fly.buttons, used, SIZE, step, pad, direction)
            fly:Hide()
        end
    end
end

function SP.LayoutFlyouts()
    layoutFlyouts(flyouts, function(slot) return buttons[slot][1] end, bar)
    if callBar then layoutFlyouts(callFlyouts, function(slot) return callButtons[slot] end, callBar) end
end

-- Blizzard's own totem bar is parked on a hidden frame while the single bar
-- is on; Call of the Elements still uses its slots.
local parking

function SP.ApplyBlizzardTotemBar()
    local blizzard = _G.MultiCastActionBarFrame
    if not blizzard or SP.InCombat() then return end
    local hide = SP.db.compactBar and SP.db.hideBlizzardTotems
    if hide and not parking then
        parking = CreateFrame("Frame")
        parking:Hide()
        parking.parent = blizzard:GetParent()
        blizzard:SetParent(parking)
    elseif not hide and parking then
        blizzard:SetParent(parking.parent)
        parking = nil
    end
end

function SP.CompactPending()
    return pending
end

-- A totem picked in combat: the secure click already put it on the element's
-- button, here only its icon follows. The rest waits for the end of the fight.
function SP.ShowPickedTotem(slot, set)
    if not bar or not buttons[slot] then return end
    local button = buttons[slot][setIndex(SP.ActiveSet())]
    if set == SP.CALL_SET then button = callButtons[slot] end
    local entry, id = SP.ChosenTotem(slot, set)
    if not button or not id then return end
    button.spell, button.entry = id, entry
    button.icon:SetTexture(SP.SpellIcon(id) or 134400)
    button.icon:SetDesaturated(false)
    pending = true
end

-- runs every frame, so the beat moves smoothly
local function paintBeats()
    for _, slot in ipairs(SP.SlotOrder) do
        local share
        if SP.db.pulse then share = SP.TotemBeat(slot) end
        local list = { callButtons[slot] }
        for _, button in ipairs(buttons[slot]) do list[#list + 1] = button end
        for _, button in ipairs(list) do
            if share and button:IsShown() then
                button.beat:SetWidth(math.max(1, share * (SIZE - 2)))
                button.beat:Show()
            else
                button.beat:Hide()
            end
        end
    end
end

local function paintButton(button, slot, look)
    local state, standing, color, near, total = look.state, look.standing, look.color, look.near, look.total
    do
        -- the button shows what really stands; gold edge when it is not the set's totem
        local other = standing and standing ~= button.entry
        button.standing = other and standing or nil
        if other then
            button.icon:SetTexture(state.icon or SP.SpellIcon(standing.ranks[1][1]))
            button.icon:SetDesaturated(false)
        elseif button.spell then
            button.icon:SetTexture(SP.SpellIcon(button.spell))
        end
        if other then
            button.border:SetColorTexture(.94, .76, .3, 1)
        else
            button.border:SetColorTexture(color[1] * (state.active and 1 or .45), color[2] * (state.active and 1 or .45), color[3] * (state.active and 1 or .45), 1)
        end
        button.range:SetShown(look.out)
        button.near:SetText(near and near .. "/" .. total or "")
        local full = near == total
        button.near:SetTextColor(full and .55 or 1, full and .9 or .65, full and .6 or .15)
        local ending = state.active and state.left and state.left <= 8
        button.time:SetTextColor(1, ending and .35 or 1, ending and .25 or 1)
        if state.active and state.left then
            button.time:SetText(SP.Duration(state.left))
            button.cooldown:Hide()
        elseif state.active then
            button.time:SetText("")
            local duration = SP.TotemDuration(slot)
            if duration and button.cooldown.SetCooldownFromDurationObject then
                pcall(button.cooldown.SetCooldownFromDurationObject, button.cooldown, duration)
                button.cooldown:Show()
            end
        else
            button.time:SetText("")
            button.cooldown:Hide()
        end
    end
end

local function paintSlot(slot, main, extra)
    local look = { color = SP.Elements[slot].color, state = SP.TotemState(slot), out = SP.TotemOutOfRange(slot) }
    if SP.db.groupRange and SP.GroupInRange then look.near, look.total = SP.GroupInRange(slot) end
    SP.RangeSeen(slot, look.out)
    look.standing = SP.StandingTotem(slot, look.state)
    if main then
        for _, button in ipairs(buttons[slot]) do paintButton(button, slot, look) end
    end
    if extra then paintButton(callButtons[slot], slot, look) end
end

function SP.RefreshCompact()
    if not bar then return end
    local main, extra = bar:IsShown(), callBar and callBar:IsShown()
    if not main and not extra then return end
    for _, slot in ipairs(SP.SlotOrder) do paintSlot(slot, main, extra) end
end

local function tooltip(self)
    SP.BarTooltip(self, (self.home or bar).direction or SP.FoldDirection(), self.inside)
    if self.spell then GameTooltip:SetSpellByID(self.spell) else GameTooltip:SetText(self.title or "ShamanPilot") end
    if self.totems then GameTooltip:AddLine(self.totems, .8, .83, .86, true) end
    if self.standing then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format(L("Standing now: %s"), SP.DisplayName(self.standing)), .94, .76, .3, true)
        GameTooltip:AddLine(L("A click drops the set's totem shown above."), .6, .65, .7, true)
    end
    if self.hint then GameTooltip:AddLine(self.hint, .6, .65, .7, true) end
    if not SP.db.lockBar then GameTooltip:AddLine(L("Shift + drag moves the bar while it is unlocked."), .94, .82, .54, true) end
    GameTooltip:Show()
end

local function place()
    bar:ClearAllPoints()
    local spot = SP.db.compactPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        bar:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        -- a vertical bar stands aside, its middle belongs to the enemy scan
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", SP.Vertical() and -190 or 0, 190)
    end
end

-- the bar of Call of the Ancestors starts above the totem bar, or beside a vertical one
local function placeCall()
    callBar:ClearAllPoints()
    local spot = SP.db.callPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        callBar:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        callBar:SetPoint("BOTTOM", UIParent, "BOTTOM", SP.Vertical() and -240 or 0, SP.Vertical() and 190 or 250)
    end
end

SP.PlaceCompactBar = function()
    if bar then place() end
    if callBar then placeCall() end
end

-- drag the corner to scale a bar; the top left corner stays put
local function scaleGrip(frame, scaleKey, positionKey, rearrange)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
    grip:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    local function cursor()
        local x, y = SP.Call(GetCursorPosition)
        local ui = SP.Number(UIParent:GetEffectiveScale()) or 1
        return (SP.Number(x) or 0) / ui, (SP.Number(y) or 0) / ui
    end
    grip:SetScript("OnMouseDown", function(_, mouse)
        if mouse ~= "LeftButton" or SP.db.lockBar or SP.InCombat() then return end
        local left, top = SP.Number(frame:GetLeft()), SP.Number(frame:GetTop())
        if not left or not top then return end
        local current = frame:GetScale()
        grip.left, grip.top = left * current, top * current
        grip.width, grip.height = frame:GetWidth(), frame:GetHeight()
        grip.sizing = true
        grip:SetScript("OnUpdate", function()
            if SP.InCombat() then grip:GetScript("OnMouseUp")(grip, "LeftButton") return end
            local x, y = cursor()
            local value = math.max((x - grip.left) / grip.width, (grip.top - y) / grip.height)
            value = math.floor(math.max(.6, math.min(2, value)) * 100 + .5) / 100
            if value ~= frame:GetScale() then
                frame:SetScale(value)
                SP.KeepHandles(frame)
                rearrange()
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", grip.left / value, grip.top / value)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function(_, mouse)
        if mouse ~= "LeftButton" or not grip.sizing then return end
        grip:SetScript("OnUpdate", nil)
        grip.sizing = nil
        local value = frame:GetScale()
        SP.db[scaleKey] = value
        SP.db[positionKey] = { "TOPLEFT", "BOTTOMLEFT", grip.left / value, grip.top / value }
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Drag corner to resize"))
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", GameTooltip_Hide)
    return grip
end

-- One fold-out per element of a bar; a right click on the element opens it,
-- a totem from it closes it again. In there a left click drops the totem and
-- a right click only picks it: for the active set, or for the call the bar
-- belongs to (set). All of it runs in the secure environment, so it works in
-- combat.
local function makeFlyouts(prefix, holder, set, list)
    for _, slot in ipairs(SP.SlotOrder) do
        local fly = CreateFrame("Frame", prefix .. slot, holder, "SecureHandlerEnterLeaveTemplate")
        fly:SetFrameStrata("HIGH")
        fly:EnableMouse(true)
        -- in hover mode it closes once the mouse is neither on it nor on its element
        fly:SetAttribute("_onleave", [=[
            if self:GetAttribute("hover") and not self:IsUnderMouse(true) and not self:GetFrameRef("zone"):IsUnderMouse(true) then
                self:Hide()
            end
        ]=])
        fly:Hide()
        fly.buttons = {}
        for index = 1, FLYOUT do
            local button = iconButton(prefix .. slot .. "Totem" .. index, "SecureActionButtonTemplate", fly)
            SP.WatchClicks(button)
            button:SetSize(SIZE - 2, SIZE - 2)
            button.hint = L("Left click: drop this totem now. Right click: pick it for this element, without dropping it.")
            button.inside = true
            button.home = holder
            -- a right click casts nothing, it only picks
            button:SetAttribute("type2", "pilot")
            button:SetScript("OnEnter", tooltip)
            button:SetScript("OnLeave", GameTooltip_Hide)
            -- The element's shown button and its key take the picked totem right here,
            -- so the pick works in combat as well. The saved choice follows in the hook below.
            SecureHandlerWrapScript(button, "OnClick", fly, [=[
                if down then return end
                local spell = self:GetAttribute("spell")
                if button == "RightButton" and spell then
                    local index = 1
                    local target = owner:GetFrameRef("set1")
                    while target do
                        if target:IsShown() then
                            target:SetAttribute("type", "spell")
                            target:SetAttribute("spell", spell)
                        end
                        index = index + 1
                        target = owner:GetFrameRef("set" .. index)
                    end
                    local key = owner:GetFrameRef("key")
                    if key then key:SetAttribute("spell", spell) end
                end
                owner:Hide()
            ]=])
            button:HookScript("OnClick", function(self, mouse, down)
                if not down and mouse == "RightButton" and self.entry then SP.PickTotem(slot, self.entry, set) end
            end)
            -- leaving a totem of the fold-out must close it as well, not only the frame around it;
            -- Blizzard runs a wrapped OnLeave only after a wrapped OnEnter on the same button
            SecureHandlerWrapScript(button, "OnEnter", fly, [=[ return ]=])
            SecureHandlerWrapScript(button, "OnLeave", fly, [=[
                if owner:GetAttribute("hover") and not owner:IsUnderMouse(true) and not owner:GetFrameRef("zone"):IsUnderMouse(true) then
                    owner:Hide()
                end
            ]=])
            button:Hide()
            fly.buttons[index] = button
        end
        list[slot] = fly
    end
    for _, slot in ipairs(SP.SlotOrder) do
        local count = 0
        for _, other in ipairs(SP.SlotOrder) do
            if other ~= slot then
                count = count + 1
                SecureHandlerSetFrameRef(list[slot], "other" .. count, list[other])
            end
        end
    end
end

-- an element's button: a right click opens its fold-out, in hover mode the mouse does
local function wireElement(button, fly)
    SecureHandlerWrapScript(button, "OnClick", fly, [=[
        if button ~= "RightButton" then return end
        if not down then
            for index = 1, 3 do
                local other = owner:GetFrameRef("other" .. index)
                if other then other:Hide() end
            end
            if owner:IsShown() then owner:Hide() else owner:Show() end
        end
        return false
    ]=])
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
    -- after the tooltip scripts: setting a script later would drop these wraps
    SecureHandlerWrapScript(button, "OnEnter", fly, [=[
        if not owner:GetAttribute("hover") then return end
        for index = 1, 3 do
            local other = owner:GetFrameRef("other" .. index)
            if other then other:Hide() end
        end
        owner:Show()
    ]=])
    SecureHandlerWrapScript(button, "OnLeave", fly, [=[
        if owner:GetAttribute("hover") and not owner:IsUnderMouse(true) then owner:Hide() end
    ]=])
end

-- The bar of Call of the Ancestors: its four totems, each with a fold-out, and the call itself.
local function createCallBar()
    callBar = CreateFrame("Frame", "ShamanPilotCallBar", UIParent)
    callBar:SetSize(5 * SIZE + 4 * GAP + 4, SIZE + 16)
    callBar:SetClampedToScreen(true)
    callBar:SetMovable(true)
    callBar:Hide()
    placeCall()
    local head = CreateFrame("Frame", nil, callBar)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(16)
    head:EnableMouse(true)
    head.back = head:CreateTexture(nil, "BACKGROUND")
    head.back:SetAllPoints()
    head.back:SetColorTexture(.94, .82, .54, .18)
    head.hint = outlined(head, 9)
    head.hint:SetPoint("RIGHT", -3, 0)
    head.hint:SetTextColor(.94, .82, .54)
    head.hint:SetText(L("drag"))
    callBar.head = head
    SP.DragBar(head, callBar, "callPosition")
    callBar.setLabel = outlined(head, 10)
    callBar.setLabel:SetPoint("LEFT", 2, 0)
    callBar.setLabel:SetTextColor(.94, .82, .54)
    callBar.setLabel:SetText(SP.SpellName(SP.CALL_OF_THE_ANCESTORS, L("Call of the Ancestors")))
    makeFlyouts("ShamanPilotCallFlyout", callBar, SP.CALL_SET, callFlyouts)
    for _, slot in ipairs(SP.SlotOrder) do
        local button = iconButton("ShamanPilotCallSlot" .. slot, "SecureActionButtonTemplate", callBar)
        button.home = callBar
        SP.WatchClicks(button)
        SP.ShiftDrag(button, callBar, "callPosition")
        wireElement(button, callFlyouts[slot])
        SecureHandlerSetFrameRef(callFlyouts[slot], "set1", button)
        SecureHandlerSetFrameRef(callFlyouts[slot], "zone", button)
        callButtons[slot] = button
    end
    callDrop = iconButton("ShamanPilotCallDrop", "SecureActionButtonTemplate", callBar)
    callDrop.home = callBar
    SP.WatchClicks(callDrop)
    SP.ShiftDrag(callDrop, callBar, "callPosition")
    callDrop:SetScript("OnEnter", tooltip)
    callDrop:SetScript("OnLeave", GameTooltip_Hide)
    callBar.grip = scaleGrip(callBar, "callScale", "callPosition", arrangeCall)
    local wait = 0
    callBar:SetScript("OnUpdate", function(_, delta)
        -- the totem bar paints both while it is shown
        if bar:IsShown() then return end
        paintBeats()
        wait = wait + delta
        if wait < .2 then return end
        wait = 0
        SP.RefreshCompact()
    end)
end

function SP.CreateCompactBar()
    bar = CreateFrame("Frame", "ShamanPilotTotemBar", UIParent)
    local count = #SP.SlotOrder + 4
    bar:SetSize(count * SIZE + (count - 1) * GAP, SIZE + 16)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    place()

    -- the set name on top is the handle to move the bar
    local head = CreateFrame("Frame", nil, bar)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(16)
    head:EnableMouse(true)
    head.back = head:CreateTexture(nil, "BACKGROUND")
    head.back:SetAllPoints()
    head.back:SetColorTexture(.94, .82, .54, .18)
    head.hint = outlined(head, 10)
    head.hint:SetPoint("RIGHT", -3, 0)
    head.hint:SetTextColor(.94, .82, .54)
    head.hint:SetText(L("drag to move"))
    bar.head = head
    SP.DragBar(head, bar, "compactPosition")
    bar.setLabel = outlined(head, 10)
    bar.setLabel:SetPoint("LEFT", 2, 0)
    bar.setLabel:SetTextColor(.94, .82, .54)

    switch = CreateFrame("Button", "ShamanPilotSetSwitch", bar, "SecureHandlerClickTemplate")
    switch:SetSize(SIZE, SIZE)
    switch:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    switch:RegisterForClicks("AnyUp")
    local back = switch:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(.09, .19, .32, 1)
    switch:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    -- two circling arrows: "switch", nothing that looks like a totem
    switch.art = switch:CreateTexture(nil, "ARTWORK")
    switch.art:SetSize(22, 22)
    switch.art:SetPoint("CENTER", 0, 2)
    switch.art:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    switch.label = outlined(switch, 11)
    switch.label:SetPoint("BOTTOMRIGHT", -2, 2)
    switch:SetAttribute("count", #SP.Sets)
    -- runs in the secure environment: next set, show its buttons
    switch:SetAttribute("_onclick", [=[
        if IsShiftKeyDown() and button ~= "Keys" and button ~= "KeysBack" then return end
        local count = self:GetAttribute("count")
        local set = (self:GetAttribute("set") or 1) % count + 1
        if button == "RightButton" or button == "KeysBack" then set = ((self:GetAttribute("set") or 1) - 2) % count + 1 end
        self:SetAttribute("set", set)
        local index = 1
        local other = self:GetFrameRef("totem1")
        while other do
            if other:GetAttribute("set") == set then other:Show() else other:Hide() end
            index = index + 1
            other = self:GetFrameRef("totem" .. index)
        end
        -- the key bindings follow the set
        for slot = 1, 4 do
            local key = self:GetFrameRef("key" .. slot)
            local target = self:GetFrameRef("slot" .. slot .. "set" .. set)
            if key and target then key:SetAttribute("spell", target:GetAttribute("spell")) end
        end
        for index = 1, 2 do
            local all = self:GetFrameRef("all" .. index)
            if all then
                local page = all:GetAttribute("callset")
                if page and page == set then
                    all:SetAttribute("type", "spell")
                else
                    all:SetAttribute("macrotext", all:GetAttribute("turn" .. set))
                    all:SetAttribute("type", all:GetAttribute("turn" .. set) and "macro" or nil)
                end
            end
        end
    ]=])
    switch:RegisterForClicks("AnyUp")
    switch:HookScript("OnAttributeChanged", function(_, name, value)
        if name ~= "set" then return end
        local entry = SP.Sets[SP.Number(value) or 1]
        if entry and SP.db.activeSet ~= entry[1] then
            SP.db.activeSet = entry[1]
            SP.RememberSetForSpec()
            if SP.InCombat() then
                pending = true
                -- until the fight is over "Drop all" places them one after the other
                all.hint = L("Set changed in combat: one totem per click. After the fight all four at once again.")
                all.spell = nil
            else
                SP.SettingsChanged()
            end
        end
        paintSwitch()
    end)
    switch.title = L("Set")
    switch.hint = L("Left click: next set. Right click: previous set. Works in combat too.")
    switch:SetScript("OnEnter", tooltip)
    switch:SetScript("OnLeave", GameTooltip_Hide)

    local previous = switch
    local refs = 0
    makeFlyouts("ShamanPilotFlyout", bar, nil, flyouts)
    for _, slot in ipairs(SP.SlotOrder) do
        buttons[slot] = {}
        for index = 1, SP.MAX_SETS do
            local button = iconButton("ShamanPilotSlot" .. slot .. "Set" .. index, "SecureActionButtonTemplate")
            SP.WatchClicks(button)
            SP.ShiftDrag(button, bar, "compactPosition")
            button:SetPoint("LEFT", previous, "RIGHT", GAP, 0)
            button:SetAttribute("set", index)
            wireElement(button, flyouts[slot])
            SecureHandlerSetFrameRef(flyouts[slot], "set" .. index, button)
            refs = refs + 1
            SecureHandlerSetFrameRef(switch, "totem" .. refs, button)
            SecureHandlerSetFrameRef(switch, "slot" .. slot .. "set" .. index, button)
            buttons[slot][index] = button
        end
        -- where the element sits, whichever set's button is shown there
        local zone = CreateFrame("Frame", nil, bar, "SecureFrameTemplate")
        zone:SetAllPoints(buttons[slot][1])
        SecureHandlerSetFrameRef(flyouts[slot], "zone", zone)
        previous = buttons[slot][1]
    end
    SP.ShiftDrag(switch, bar, "compactPosition")
    all = iconButton("ShamanPilotBarDropAll", "SecureActionButtonTemplate")
    SP.WatchClicks(all)
    SP.ShiftDrag(all, bar, "compactPosition")
    all:SetPoint("LEFT", previous, "RIGHT", GAP + 4, 0)
    all.title = L("Drop all")
    all:SetScript("OnEnter", tooltip)
    all:SetScript("OnLeave", GameTooltip_Hide)
    -- Call of the Ancestors as a second button; a right click opens the page to choose its totems
    second = iconButton("ShamanPilotBarCall2", "SecureActionButtonTemplate")
    SP.WatchClicks(second)
    SP.ShiftDrag(second, bar, "compactPosition")
    second:SetAttribute("type2", "pilot")
    second:HookScript("OnClick", function(_, mouse, down)
        if not down and mouse == "RightButton" and not IsShiftKeyDown() then SP.OpenTotems(SP.CALL_SET) end
    end)
    second:SetScript("OnEnter", tooltip)
    second:SetScript("OnLeave", GameTooltip_Hide)
    recall = iconButton("ShamanPilotBarRecall", "SecureActionButtonTemplate")
    SP.ShiftDrag(recall, bar, "compactPosition")
    recall:SetPoint("LEFT", all, "RIGHT", GAP, 0)
    recall.title = L("Recall")
    recall:SetScript("OnEnter", tooltip)
    recall:SetScript("OnLeave", GameTooltip_Hide)

    SecureHandlerSetFrameRef(switch, "all1", all)
    if _G.ShamanPilotDropAll then SecureHandlerSetFrameRef(switch, "all2", _G.ShamanPilotDropAll) end

    -- one key per element: a hidden button with the totem of the active set (Bindings.xml)
    for _, slot in ipairs(SP.SlotOrder) do
        local key = CreateFrame("Button", "ShamanPilotKey" .. slot, UIParent, "SecureActionButtonTemplate")
        key:RegisterForClicks("AnyUp", "AnyDown")
        key:SetAttribute("type", "spell")
        SP.WatchClicks(key)
        SecureHandlerSetFrameRef(switch, "key" .. slot, key)
        SecureHandlerSetFrameRef(flyouts[slot], "key", key)
        keys[slot] = key
    end

    bar.grip = scaleGrip(bar, "compactScale", "compactPosition", arrange)
    createCallBar()
    bar:SetScript("OnUpdate", function(_, delta)
        paintBeats()
        elapsed = elapsed + delta
        if elapsed < .2 then return end
        elapsed = 0
        SP.RefreshCompact()
    end)
    SP.UpdateCompactActions()
end
