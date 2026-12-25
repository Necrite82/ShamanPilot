local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- Maelstrom Weapon and every other effect that makes a spell instant. The
-- client hides your buffs in a fight, but not what they do: cast time and mana
-- cost of a spell can always be read. A spell with a cast time that takes no
-- time right now is instant, whatever made it so.
local WIDTH, STEP, ICON = 204, 5, 28
local TALENT, MAELSTROM = 408498, 408505
local SHARE = .2 -- off cast time and mana of Lightning Bolt per stack, on every talent rank (client data)
local CLEAR_TALENT, CLEARCASTING = 16164, 16246
local BOLT, HEAL = "Lightning Bolt", "Healing Wave"
local CASTS = { BOLT, "Chain Lightning", "Lesser Healing Wave", HEAL, "Chain Heal" }
local BLUE, GOLD, EMPTY = { .3, .6, 1 }, { 1, .82, .3 }, { .13, .16, .21 }
local frame, previewUntil
-- what Lightning Bolt costs and takes without a stack, per rank
local plainCost, plainCast = {}, {}
local seen = {}

local function castTime(id)
    local info = Call(C_Spell and C_Spell.GetSpellInfo, id)
    return type(info) == "table" and Number(info.castTime) or nil
end

local function manaCost(id)
    local list = Call(C_Spell and C_Spell.GetSpellPowerCost, id)
    if type(list) ~= "table" then return end
    for _, power in ipairs(list) do
        if type(power) == "table" and Number(power.type) == 0 then return Number(power.cost) end
    end
end

-- A spell that costs nothing may have no entry at all. Healing Wave always
-- costs something: while its price can be read, a missing one is really zero.
local function priceNow(id)
    local cost = manaCost(id)
    if cost then return cost end
    local heal = SP.BestSpell(HEAL)
    if heal and heal ~= id and (manaCost(heal) or 0) > 0 then return 0 end
end

function SP.IsInstant(id)
    local cast = castTime(id)
    if cast then return cast == 0 end
    -- the client's own signal for a lit up button
    return Call(C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed, id) == true
end

local function auraStacks()
    local check = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    if check then
        if Call(check, MAELSTROM) ~= false then return end
    elseif SP.InCombat() then
        return
    end
    local api = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not api then return end
    local aura = Call(api, MAELSTROM)
    if type(aura) ~= "table" then return 0 end
    return math.min(STEP, math.max(1, Number(aura.applications) or 1))
end

local function fromShare(now, plain)
    if now and plain and plain > 0 then
        return math.max(0, math.min(STEP, math.floor((1 - now / plain) / SHARE + .5)))
    end
end

-- stacks of Maelstrom Weapon, or nothing when there is no way to tell
function SP.MaelstromStacks()
    local bolt = SP.Knows(TALENT) and SP.BestSpell(BOLT)
    if not bolt then return end
    local cost, cast = priceNow(bolt), castTime(bolt)
    local stacks = auraStacks()
    if stacks then
        -- the buff can be read: learn what the spell costs without it
        if stacks < STEP then
            local rest = 1 - SHARE * stacks
            if cost and cost > 0 then plainCost[bolt] = cost / rest end
            if cast and cast > 0 then plainCast[bolt] = cast / rest end
        end
        return stacks
    end
    -- logged in during a fight: the highest price so far is the plain one
    if cost and cost > (plainCost[bolt] or 0) * 1.01 then plainCost[bolt] = cost end
    if cast and cast > (plainCast[bolt] or 0) * 1.01 then plainCast[bolt] = cast end
    if cost and cost > 0 then return fromShare(cost, plainCost[bolt]) end
    -- free: five stacks, or Clearcasting and then the cast time tells
    if cast == 0 then
        -- Nature's Swiftness makes the heal instant as well
        local heal = SP.BestSpell(HEAL)
        if heal and castTime(heal) == 0 then return end
        return STEP
    end
    return fromShare(cast, plainCast[bolt])
end

-- the spells that take no time right now, best known rank each
function SP.InstantSpells()
    local list = {}
    for _, name in ipairs(CASTS) do
        local id = SP.BestSpell(name)
        if id and SP.IsInstant(id) and not (SP.SpellCooling and SP.SpellCooling(id)) then list[#list + 1] = id end
    end
    return list
end

-- Clearcasting: the next damage spell is free, a shock shows it
function SP.IsClearcasting()
    if not SP.Knows(CLEAR_TALENT) then return false end
    local id = SP.BestSpell("Earth Shock")
    return id ~= nil and priceNow(id) == 0
end

local function note(stacks, instant)
    if not SP.InCombat() then return end
    local bolt = SP.BestSpell(BOLT)
    if not bolt then return end
    local cast, cost = castTime(bolt), manaCost(bolt)
    seen.looks = (seen.looks or 0) + 1
    if cast then seen.cast = math.min(seen.cast or cast, cast) end
    if cost then seen.cost = math.min(seen.cost or cost, cost) end
    if stacks then seen.stacks = math.max(seen.stacks or 0, stacks) end
    seen.instant = math.max(seen.instant or 0, instant)
end

-- /shamanpilot debug
function SP.ProcDebug()
    local bolt = SP.BestSpell(BOLT)
    SP.Print(string.format("procs: talent %s, buff hidden %s, stacks %s, bolt %s: cast %s of %s, mana %s of %s", tostring(SP.Knows(TALENT)),
        tostring(Call(C_Secrets and C_Secrets.ShouldSpellAuraBeSecret, MAELSTROM)), tostring(SP.MaelstromStacks()), tostring(bolt),
        tostring(bolt and castTime(bolt)), tostring(plainCast[bolt or 0]), tostring(bolt and manaCost(bolt)), tostring(plainCost[bolt or 0])))
    SP.Print(string.format("procs in fights: %d looks, shortest cast %s, lowest mana %s, most stacks %s, instant spells %s", seen.looks or 0,
        tostring(seen.cast), tostring(seen.cost), tostring(seen.stacks), tostring(seen.instant)))
end

local function paint(stacks, spells, free)
    frame.track:SetShown(stacks ~= nil)
    if stacks then
        local color = stacks >= STEP and GOLD or BLUE
        for index, part in ipairs(frame.parts) do
            local on = index <= stacks and color or EMPTY
            part:SetColorTexture(on[1], on[2], on[3], 1)
        end
    end
    local shown = 0
    for index, icon in ipairs(frame.icons) do
        local id = spells[index]
        if not id and free then id, free = CLEARCASTING, false end
        icon:SetShown(id ~= nil)
        if id then
            shown = shown + 1
            if icon.spell ~= id then icon.spell = id icon.art:SetTexture(SP.SpellIcon(id)) end
            icon.text:SetText(id == CLEARCASTING and L("free") or "")
            icon.glow:SetAlpha(.22 + .16 * math.sin(SP.Now() * 6))
        end
    end
    -- centred, right above the stacks or in their place
    for index = 1, shown do
        frame.icons[index]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", (WIDTH - shown * (ICON + 4) + 4) / 2 + (index - 1) * (ICON + 4), stacks and 15 or 0)
    end
    return shown
end

function SP.RefreshProcs()
    if not frame then return end
    if previewUntil and SP.Now() >= previewUntil then previewUntil = nil SP.ProcMouse() end
    if previewUntil then
        frame:Show()
        local bolt = SP.Entry(BOLT).ranks[1][1]
        local step = math.floor(SP.Now()) % (STEP + 1)
        paint(SP.db.maelstrom and step or nil, SP.db.procs and step == STEP and { bolt } or {}, false)
        return
    end
    local stacks = SP.db.maelstrom and SP.MaelstromStacks() or nil
    local spells = SP.db.procs and SP.InstantSpells() or {}
    local free = SP.db.procs and SP.IsClearcasting() or false
    note(stacks, #spells)
    -- an empty row only matters in a fight
    if stacks == 0 and not SP.InCombat() then stacks = nil end
    frame:SetShown(paint(stacks, spells, free) > 0 or stacks ~= nil)
end

function SP.PreviewProcs()
    if not frame then return end
    if not SP.db.maelstrom and not SP.db.procs then SP.Print(L("Switch it on first.")) return end
    previewUntil = SP.Now() + 12
    SP.ProcMouse()
    SP.RefreshProcs()
end

-- locked, clicks go through to the world, as with the swing timer
function SP.ProcMouse()
    frame:EnableMouse(previewUntil ~= nil or not SP.db.lockBar)
    frame:SetFrameStrata(previewUntil and "DIALOG" or "MEDIUM")
end

function SP.PlaceProcs()
    if not frame then return end
    frame:SetScale(SP.db.swingScale or 1)
    SP.ProcMouse()
    frame:ClearAllPoints()
    local spot = SP.db.procPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        -- on top of the swing timer and wherever that goes
        frame:SetPoint("BOTTOM", ShamanPilotSwing or UIParent, ShamanPilotSwing and "TOP" or "BOTTOM", 0, ShamanPilotSwing and 4 or 290)
    end
end

local function procIcon()
    local icon = CreateFrame("Frame", nil, frame)
    icon:SetSize(ICON, ICON)
    local edge = icon:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    icon.art = icon:CreateTexture(nil, "ARTWORK")
    icon.art:SetPoint("TOPLEFT", 2, -2)
    icon.art:SetPoint("BOTTOMRIGHT", -2, 2)
    icon.art:SetTexCoord(.08, .92, .08, .92)
    icon.glow = icon:CreateTexture(nil, "OVERLAY")
    icon.glow:SetAllPoints()
    icon.glow:SetColorTexture(1, .85, .4, 1)
    icon.glow:SetBlendMode("ADD")
    icon.text = icon:CreateFontString(nil, "OVERLAY")
    icon.text:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    icon.text:SetPoint("BOTTOM", 0, 2)
    icon:Hide()
    return icon
end

function SP.CreateProcs()
    frame = CreateFrame("Frame", "ShamanPilotProcs", UIParent)
    frame:SetSize(WIDTH, ICON + 15)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if previewUntil or not SP.db.lockBar then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.procPosition = { point, relative, x, y }
    end)
    frame:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Maelstrom Weapon and instant spells"))
        GameTooltip:AddLine(L("Five boxes: stacks of Maelstrom Weapon. Icons: spells you can cast at once right now."), .8, .83, .86, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
    frame.track = CreateFrame("Frame", nil, frame)
    frame.track:SetPoint("BOTTOMLEFT")
    frame.track:SetSize(WIDTH, 11)
    local back = frame.track:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(.04, .05, .07, .9)
    frame.parts, frame.icons = {}, {}
    local size = (WIDTH - 2 - (STEP - 1) * 2) / STEP
    for index = 1, STEP do
        local part = frame.track:CreateTexture(nil, "ARTWORK")
        part:SetSize(size, 9)
        part:SetPoint("LEFT", 1 + (index - 1) * (size + 2), 0)
        frame.parts[index] = part
    end
    -- one more than the spells, for Clearcasting
    for index = 1, #CASTS + 1 do frame.icons[index] = procIcon() end
    frame:Hide()
    SP.PlaceProcs()
    -- a frame of its own: a hidden one gets no updates
    local wait = 0
    CreateFrame("Frame", "ShamanPilotProcWatch"):SetScript("OnUpdate", function(_, delta)
        wait = wait + (delta or 0)
        if wait < .1 then return end
        wait = 0
        if SP.db.maelstrom or SP.db.procs or previewUntil or frame:IsShown() then SP.RefreshProcs() end
    end)
end
