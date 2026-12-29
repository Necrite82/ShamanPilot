local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- The totem balance: what your totems cost and what they did for it. Damage
-- and healing come from the game's own damage meter, which addons may read
-- once the fight is over. Mana and standing time are counted here.
local LONG_FIGHT = 20
local card
local elapsed = 0

-- what a totem's spells are called when the meter does not name the totem
local BY_SPELL = {}
for name, list in pairs({
    ["Searing Totem"] = { 3606, 6350, 6351, 6352, 10435, 10436 },
    ["Magma Totem"] = { 8187, 10579, 10580, 10581 },
    ["Fire Nova Totem"] = { 8349, 8502, 8503, 11306, 11307 },
    ["Healing Stream Totem"] = { 5672, 6371, 6372, 10460, 10461 },
}) do
    for _, id in ipairs(list) do BY_SPELL[id] = name end
end

local bill = {}     -- totems cast since the last balance: name -> casts, mana
local other = {}    -- your other spells with a mana cost: spell -> mana
local up = {}       -- seconds each totem stood in this fight
local standing = {} -- slot -> name, mana and end of what stands, for the recall
local refund = 0
local fight
local last
local billed -- the newest meter session that is already in a balance

local function career()
    local own = SP.db.career
    if type(own) ~= "table" then
        own = { totems = {}, saved = 0, recalls = 0, reached = {} }
        SP.db.career = own
    end
    return own
end
SP.Career = career

local function total(name)
    local list = career().totems
    list[name] = list[name] or { casts = 0, mana = 0, up = 0, damage = 0, heal = 0, lost = 0 }
    return list[name]
end

local function manaCost(spell)
    local costs = Call(C_Spell and C_Spell.GetSpellPowerCost, spell)
    if type(costs) ~= "table" then return 0 end
    for _, cost in pairs(costs) do
        if type(cost) == "table" and (Number(cost.type) or 0) == 0 then return Number(cost.cost) or 0 end
    end
    return 0
end

----------------------------------------------------------------------
-- counting
----------------------------------------------------------------------

-- milestones over your shaman's whole life
local STEPS = {
    { key = "casts", text = "%s totems placed", at = { 10, 100, 500, 1000, 5000, 10000 } },
    { key = "damage", text = "%s damage by your totems", at = { 1000, 10000, 50000, 100000, 500000, 1000000 } },
    { key = "heal", text = "%s healed by your totems", at = { 1000, 10000, 50000, 100000, 500000 } },
    { key = "saved", text = "%s mana saved by recalling", at = { 500, 5000, 20000, 100000 } },
    { key = "hours", text = "%s hours of standing totems", at = { 1, 10, 50, 100, 500 } },
}

function SP.CareerSums()
    local own = career()
    local sums = { casts = 0, mana = 0, damage = 0, heal = 0, lost = 0, up = 0, saved = own.saved or 0 }
    for _, line in pairs(own.totems) do
        for _, key in ipairs({ "casts", "mana", "damage", "heal", "lost", "up" }) do sums[key] = sums[key] + (line[key] or 0) end
    end
    sums.hours = math.floor(sums.up / 3600)
    return sums
end

function SP.Big(value)
    local text = tostring(math.floor((value or 0) + .5))
    local mark = SP.DecimalComma() and "." or ","
    local out = text:reverse():gsub("(%d%d%d)", "%1" .. mark):reverse()
    return (out:gsub("^%" .. mark, ""))
end

function SP.DecimalComma()
    local locale = GetLocale and GetLocale() or "enUS"
    return locale == "deDE" or locale == "esES"
end

local function perMana(value)
    local text = string.format("%.1f", value)
    return SP.DecimalComma() and (text:gsub("%.", ",")) or text
end

-- per milestone line: reached step, next step, where you are
function SP.Milestones()
    local sums, list = SP.CareerSums(), {}
    for _, step in ipairs(STEPS) do
        local line = { key = step.key, text = step.text, now = sums[step.key] }
        for _, value in ipairs(step.at) do
            if sums[step.key] >= value then line.reached = value elseif not line.next then line.next = value end
        end
        list[#list + 1] = line
    end
    return list
end

local function checkMilestones()
    local own = career()
    own.reached = own.reached or {}
    for _, line in ipairs(SP.Milestones()) do
        if line.reached and (own.reached[line.key] or 0) < line.reached then
            own.reached[line.key] = line.reached
            local text = string.format(L(line.text), SP.Big(line.reached))
            SP.Print(L("Milestone") .. ": " .. text)
            if SP.db.bigWarnings and SP.db.milestones then
                SP.Notice("career", { level = "good", icon = SP.SpellIcon(SP.CALL_OF_THE_ELEMENTS), title = L("Milestone") .. "!", sub = text })
            end
        end
    end
end

local function billTotem(slot, entry, spell)
    if not entry then return end
    local mana = manaCost(spell)
    local line = bill[entry.name] or { casts = 0, mana = 0 }
    bill[entry.name] = line
    line.casts, line.mana = line.casts + 1, line.mana + mana
    local sum = total(entry.name)
    sum.casts, sum.mana = sum.casts + 1, sum.mana + mana
    standing[slot] = { name = entry.name, mana = mana, ends = SP.Now() + SP.TotemLasts(spell) }
end

-- every cast of yours: totems go on the bill, other spells are the yardstick
local recent = {} -- casts just before a fight: the spell that pulled belongs to it
local called = -10

function SP.BillCast(spell)
    spell = Number(spell)
    if not spell then return end
    local page = SP.CallBySpell(spell)
    if page then
        called = SP.Now()
        for _, slot in ipairs(SP.SlotOrder) do
            local id = SP.CalledTotem(slot, page)
            if id then billTotem(slot, SP.TotemBySpell[id], id) end
        end
    elseif SP.TotemBySpell[spell] and SP.Now() - called < 1 then
        return -- one of the four that a call has dropped, billed already
    elseif spell == SP.TOTEMIC_RECALL then
        local text = SP.Text(Call(C_Spell and C_Spell.GetSpellDescription, spell)) or ""
        local share = (tonumber(text:match("(%d+)%s*%%")) or 25) / 100
        local mana = 0
        for slot, line in pairs(standing) do
            if line.ends > SP.Now() then mana = mana + line.mana * share end
            standing[slot] = nil
        end
        refund = refund + mana
        local own = career()
        own.saved, own.recalls = (own.saved or 0) + mana, (own.recalls or 0) + 1
    elseif SP.TotemBySpell[spell] then
        billTotem(SP.TotemSlotBySpell[spell], SP.TotemBySpell[spell], spell)
    else
        local mana = manaCost(spell)
        if mana > 0 and fight then
            other[spell] = (other[spell] or 0) + mana
        elseif mana > 0 then
            while recent[1] and SP.Now() - recent[1].time > 4 do table.remove(recent, 1) end
            recent[#recent + 1] = { spell = spell, mana = mana, time = SP.Now() }
        end
        return
    end
    checkMilestones()
end

-- destroyed before its time
function SP.TotemLost(slot)
    local line = standing[slot]
    if not line then return end
    standing[slot] = nil
    local sum = total(line.name)
    sum.lost = sum.lost + 1
end

----------------------------------------------------------------------
-- the game's damage meter
----------------------------------------------------------------------

local function newestSession()
    local list = Call(C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions)
    local newest = 0
    for _, session in ipairs(type(list) == "table" and list or {}) do
        local id = Number(session.sessionID)
        if id and id > newest then newest = id end
    end
    return newest
end

local function totemNamed(name)
    name = SP.Text(name)
    if not name then return end
    for _, entry in ipairs(SP.Spells) do
        if entry.slot then
            local shown = SP.DisplayName(entry)
            if name:sub(1, #shown) == shown then return entry.name end
        end
    end
end

-- damage or healing of the fight: per totem, and per spell of your own
local function readMeter(from, kind)
    local totems, spells, found = {}, {}, false
    local enum = Enum and Enum.DamageMeterType and Enum.DamageMeterType[kind]
    local me = SP.Text(Call(UnitGUID, "player"))
    if not enum or not me then return totems, spells, found end
    local list = Call(C_DamageMeter.GetAvailableCombatSessions)
    for _, session in ipairs(type(list) == "table" and list or {}) do
        local id = Number(session.sessionID)
        if id and id > from then
            local mine = Call(C_DamageMeter.GetCombatSessionSourceFromID, id, enum, me)
            local list = type(mine) == "table" and SP.Read(mine.combatSpells)
            for _, spell in ipairs(type(list) == "table" and list or {}) do
                local amount, spellID = Number(spell.totalAmount), Number(spell.spellID)
                if amount then
                    found = true
                    local name = totemNamed(spell.creatureName) or spellID and BY_SPELL[spellID]
                        or spellID and totemNamed(SP.SpellName(spellID))
                    if name then
                        totems[name] = (totems[name] or 0) + amount
                    elseif spellID then
                        spells[spellID] = (spells[spellID] or 0) + amount
                    end
                end
            end
        end
    end
    return totems, spells, found
end

----------------------------------------------------------------------
-- one fight
----------------------------------------------------------------------

function SP.BalanceStart()
    if fight then return end
    fight = { start = SP.Now(), before = 0 }
    wipe(up)
    wipe(other)
    for _, cast in ipairs(recent) do
        if SP.Now() - cast.time <= 4 then other[cast.spell] = (other[cast.spell] or 0) + cast.mana end
    end
    wipe(recent)
end

local function settle(done, damage, spells, heal)
    local names, lines = {}, {}
    for _, source in ipairs({ bill, done.up, damage, heal }) do
        for name in pairs(source) do names[name] = true end
    end
    for name in pairs(names) do
        local line = {
            name = name, casts = bill[name] and bill[name].casts or 0, mana = bill[name] and bill[name].mana or 0,
            up = done.up[name] or 0, damage = damage[name] or 0, heal = heal[name] or 0,
        }
        local sum = total(name)
        sum.up, sum.damage, sum.heal = sum.up + line.up, sum.damage + line.damage, sum.heal + line.heal
        lines[#lines + 1] = line
    end
    table.sort(lines, function(a, b)
        if a.damage + a.heal ~= b.damage + b.heal then return a.damage + a.heal > b.damage + b.heal end
        return a.name < b.name
    end)
    -- your own damage spells: what a point of mana did there
    local dealt, spent = 0, 0
    for spell, mana in pairs(done.other) do
        if spells[spell] then dealt, spent = dealt + spells[spell], spent + mana end
    end
    wipe(bill)
    last = { duration = done.duration, lines = lines, refund = refund, yardstick = spent > 0 and dealt / spent or nil }
    refund = 0
    checkMilestones()
    return last
end

function SP.BalanceEnd()
    if not fight then return end
    local done = { duration = SP.Now() - fight.start + fight.before, up = {}, other = {} }
    for name, seconds in pairs(up) do done.up[name] = seconds end
    for spell, mana in pairs(other) do done.other[spell] = mana end
    fight = nil
    -- The meter opens a session a moment before the game reports the fight, so
    -- what counts is which sessions were not billed yet. Its numbers may take
    -- a few seconds to show.
    local tries = 0
    local function ask()
        tries = tries + 1
        if fight then
            -- pulled the next one already: both fights make one balance
            fight.before = fight.before + done.duration
            for name, seconds in pairs(done.up) do up[name] = (up[name] or 0) + seconds end
            for spell, mana in pairs(done.other) do other[spell] = (other[spell] or 0) + mana end
            return
        end
        local newest = newestSession()
        if newest < (billed or 0) then billed = 0 end -- the meter was reset
        local damage, spells, found = readMeter(billed or 0, "DamageDone")
        local heal, _, healed = readMeter(billed or 0, "HealingDone")
        if not (found or healed) and tries < 8 and C_DamageMeter then
            C_Timer.After(1, ask)
            return
        end
        billed = newest
        local balance = settle(done, damage, spells, heal)
        local mode = SP.db.balanceCard
        if #balance.lines > 0 and (mode == "all" or mode == "long" and balance.duration >= LONG_FIGHT) then SP.ShowBalance(balance) end
        SP.RenderWindow()
    end
    C_Timer.After(1, ask)
end

function SP.LastBalance()
    return last
end

-- how a damage totem did against your own spells: text and color
function SP.Verdict(line, yardstick)
    if line.damage <= 0 or line.mana <= 0 then return end
    local value = line.damage / line.mana
    local text = string.format(L("%s per mana"), perMana(value))
    if not yardstick then return text, .9, .92, .94 end
    if value >= yardstick then return text, .55, .88, .68 end
    if value >= yardstick * .7 then return text, 1, .8, .35 end
    return text, 1, .45, .4
end

function SP.BalanceDetail(line)
    local parts = {}
    if line.damage > 0 then parts[#parts + 1] = string.format(L("%s damage"), SP.Big(line.damage)) end
    if line.heal > 0 then parts[#parts + 1] = string.format(L("%s healed"), SP.Big(line.heal)) end
    if line.mana > 0 then parts[#parts + 1] = string.format(L("%s mana"), SP.Big(line.mana)) end
    if line.up >= 1 then parts[#parts + 1] = string.format(L("stood %s"), SP.Span(line.up)) end
    return table.concat(parts, " · ")
end

function SP.Span(seconds)
    if seconds >= 3600 then return string.format("%d h %d min", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)) end
    if seconds >= 60 then return string.format("%d min", math.floor(seconds / 60 + .5)) end
    return string.format("%d s", math.floor(seconds + .5))
end

function SP.BalanceFooter(balance)
    local parts = {}
    if balance.yardstick then parts[#parts + 1] = string.format(L("Your spells: %s damage per mana"), perMana(balance.yardstick)) end
    if balance.refund > 0 then parts[#parts + 1] = string.format(L("Recall: %s mana back"), SP.Big(balance.refund)) end
    return table.concat(parts, "\n")
end

----------------------------------------------------------------------
-- the card after a fight
----------------------------------------------------------------------

function SP.ShowBalance(balance)
    if not card then return end
    card.title:SetText(L("Totem balance") .. " · " .. SP.Span(balance.duration))
    local y = 30
    for index = 1, 5 do
        local row, line = card.rows[index], balance.lines[index]
        row:SetShown(line ~= nil)
        if line then
            local entry = SP.Entry(line.name)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 8, -y)
            row.icon:SetTexture(SP.SpellIcon(entry.ranks[1][1]))
            row.name:SetText(SP.DisplayName(entry))
            row.detail:SetText(SP.BalanceDetail(line))
            local text, r, g, b = SP.Verdict(line, balance.yardstick)
            row.value:SetText(text or "")
            if text then row.value:SetTextColor(r, g, b) end
            y = y + 34
        end
    end
    local footer = SP.BalanceFooter(balance)
    card.footer:SetText(footer)
    card.footer:ClearAllPoints()
    card.footer:SetPoint("TOPLEFT", 10, -(y + 2))
    if footer ~= "" then y = y + 6 + (card.footer:GetStringHeight() or 14) end
    card:SetHeight(y + 8)
    card.ends = SP.Now() + 12
    card:SetAlpha(1)
    card:Show()
end

-- an example for the settings page
function SP.PreviewBalance()
    SP.ShowBalance(last and #last.lines > 0 and last or {
        duration = 48, refund = 45, yardstick = 2.4, lines = {
            { name = "Searing Totem", casts = 1, mana = 60, up = 35, damage = 210, heal = 0 },
            { name = "Healing Stream Totem", casts = 1, mana = 40, up = 48, damage = 0, heal = 380 },
            { name = "Stoneskin Totem", casts = 1, mana = 45, up = 48, damage = 0, heal = 0 },
        },
    })
end

function SP.PlaceBalance()
    if not card then return end
    card:ClearAllPoints()
    local spot = SP.db.balancePosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        card:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        card:SetPoint("RIGHT", UIParent, "RIGHT", -300, 160)
    end
end

function SP.CreateBalance()
    local white = "Interface\\Buttons\\WHITE8X8"
    card = CreateFrame("Button", "ShamanPilotBalance", UIParent, "BackdropTemplate")
    card:SetSize(320, 100)
    card:SetFrameStrata("MEDIUM")
    card:SetBackdrop({ bgFile = white, edgeFile = white, edgeSize = 1 })
    card:SetBackdropColor(.08, .1, .13, .94)
    card:SetBackdropBorderColor(.94, .82, .54, .8)
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:RegisterForDrag("LeftButton")
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card:SetScript("OnDragStart", function(self) if not SP.db.lockBar then self:StartMoving() end end)
    card:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.balancePosition = { point, relative, x, y }
    end)
    card:SetScript("OnClick", function(self, mouse)
        self:Hide()
        if mouse ~= "RightButton" then SP.OpenWindow("balance") end
    end)
    card:SetScript("OnUpdate", function(self)
        -- stays while the mouse is on it, then fades
        if self:IsMouseOver() then self.ends = math.max(self.ends, SP.Now() + 3) end
        local left = self.ends - SP.Now()
        if left <= 0 then self:Hide() else self:SetAlpha(math.min(1, left)) end
    end)
    local function text(parent, size, r, g, b)
        local label = parent:CreateFontString(nil, "OVERLAY")
        label:SetFont(STANDARD_TEXT_FONT, size, "")
        label:SetTextColor(r, g, b)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        return label
    end
    card.title = text(card, 13, .94, .82, .54)
    card.title:SetPoint("TOPLEFT", 10, -9)
    card.rows = {}
    for index = 1, 5 do
        local row = CreateFrame("Frame", nil, card)
        row:SetSize(304, 32)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(28, 28)
        row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetTexCoord(.08, .92, .08, .92)
        row.value = text(row, 11, .9, .92, .94)
        row.value:SetPoint("TOPRIGHT", -2, -2)
        row.value:SetJustifyH("RIGHT")
        row.name = text(row, 12, .9, .92, .94)
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, -1)
        row.name:SetWidth(180)
        row.detail = text(row, 10, .66, .68, .71)
        row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.detail:SetWidth(264)
        card.rows[index] = row
    end
    card.footer = text(card, 11, .66, .8, 1)
    card.footer:SetSpacing(3)
    card.footer:SetWordWrap(true)
    card.footer:SetWidth(300)
    card:Hide()
    SP.PlaceBalance()
    local driver = CreateFrame("Frame", "ShamanPilotBalanceWatch")
    driver:SetScript("OnUpdate", function(_, delta)
        if not fight then return end
        elapsed = elapsed + delta
        if elapsed < .5 then return end
        for slot = 1, 4 do
            local entry = SP.StandingTotem(slot)
            if entry then up[entry.name] = (up[entry.name] or 0) + elapsed end
        end
        elapsed = 0
    end)
    -- fights from before ShamanPilot was listening are not its business
    billed = newestSession()
    SP.db.meterLog, SP.db.meterSample, SP.db.meterNames = nil, nil, nil
    if SP.InCombat() then
        -- a reload in the middle of a fight: its session is already there
        billed = math.max(0, billed - 1)
        SP.BalanceStart()
    end
end
