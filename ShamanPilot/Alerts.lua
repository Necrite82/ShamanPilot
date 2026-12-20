local _, SP = ...
local L = SP.L

-- Sound and a short blink for the warnings, so they are not missed in a fight.
local SOUNDS = {
    destroyed = function() return SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959 end,
    range = function() return SOUNDKIT and SOUNDKIT.UI_RAID_BOSS_WHISPER_WARNING or 37666 end,
    weapon = function() return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889 end,
    weaponGone = function() return SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959 end,
    shield = function() return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889 end,
    shieldGone = function() return SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959 end,
    expire = function() return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889 end,
    reagent = function() return SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889 end,
}
local last = {}
local outside = {}

local function blink(frame)
    if not (frame and frame.IsVisible and frame:IsVisible()) then return end
    if not frame.blink then
        local glow = frame:CreateTexture(nil, "OVERLAY", nil, 7)
        glow:SetAllPoints()
        glow:SetColorTexture(1, .8, .3, .55)
        glow:SetBlendMode("ADD")
        glow:SetAlpha(0)
        local group = glow:CreateAnimationGroup()
        local fade = group:CreateAnimation("Alpha")
        fade:SetFromAlpha(.9)
        fade:SetToAlpha(0)
        fade:SetDuration(.45)
        group:SetLooping("REPEAT")
        group:SetScript("OnLoop", function(self)
            self.loops = (self.loops or 0) + 1
            if self.loops >= 3 then self.loops = 0 self:Stop() end
        end)
        frame.blink = group
    end
    frame.blink:Stop()
    frame.blink:Play()
end

local function targets(kind, slot)
    if kind == "weapon" or kind == "weaponGone" then
        return { _G.ShamanPilotweaponButton, _G.ShamanPilotImbue }
    elseif kind == "shield" or kind == "shieldGone" then
        return { _G.ShamanPilotshieldButton, _G.ShamanPilotShield }
    elseif kind == "reagent" then
        return { _G["ShamanPilotStock" .. slot] }
    end
    local list = { _G["ShamanPilotTotem" .. slot] }
    for index = 1, SP.MAX_SETS do
        local button = _G["ShamanPilotSlot" .. slot .. "Set" .. index]
        if button then list[#list + 1] = button end
    end
    return list
end

function SP.Alert(kind, slot)
    local id = kind .. (slot or "")
    local now = SP.Now()
    if last[id] and now - last[id] < 5 then return end
    last[id] = now
    if SP.db.soundAlerts then pcall(PlaySound, SOUNDS[kind](), "Master") end
    if SP.db.flashAlerts then
        for _, frame in ipairs(targets(kind, slot)) do blink(frame) end
    end
end

-- range: only the step from inside to outside makes a sound
function SP.RangeSeen(slot, out)
    if out and not outside[slot] then SP.Alert("range", slot) end
    outside[slot] = out
end

----------------------------------------------------------------------
-- large warnings
----------------------------------------------------------------------

-- The big warnings in the middle of the screen: shield or weapon imbue running
-- out or gone, reagents running low. One line each with a large icon. What is
-- missing stays up for as long as you fight without it.
local HEIGHT, ICON, WIDTH = 58, 50, 420
local SHORT, LONG = 5, 8
local ORDER = { "shield", "weapon", "totem2", "totem1", "totem3", "totem4", "item17030", "item17057", "item17058", "career" }
local COLORS = { gone = { 1, .25, .2 }, low = { 1, .65, .15 }, good = { .55, .9, .6 } }

local holder
local rows, active = {}, {}
local previewUntil

local function newRow(key)
    local row = CreateFrame("Frame", "ShamanPilotNotice_" .. key, holder)
    row:SetSize(WIDTH, HEIGHT)
    row.back = row:CreateTexture(nil, "BACKGROUND")
    row.back:SetAllPoints()
    row.back:SetColorTexture(.03, .04, .06, .72)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(4)
    row.badge = CreateFrame("Frame", nil, row)
    row.badge:SetSize(ICON, ICON)
    row.badge:SetPoint("CENTER", row, "LEFT", 8 + ICON / 2, 0)
    row.glow = row.badge:CreateTexture(nil, "BACKGROUND")
    row.glow:SetPoint("TOPLEFT", -3, 3)
    row.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    row.icon = row.badge:CreateTexture(nil, "ARTWORK")
    row.icon:SetAllPoints()
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.title = row:CreateFontString(nil, "OVERLAY")
    row.title:SetFont(STANDARD_TEXT_FONT, 22, "OUTLINE")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 20, -8)
    row.title:SetPoint("RIGHT", -10, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.sub = row:CreateFontString(nil, "OVERLAY")
    row.sub:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    row.sub:SetTextColor(.92, .94, .96)
    row.sub:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
    row.sub:SetJustifyH("LEFT")
    row:Hide()
    return row
end

local function layout()
    local index = 0
    for _, key in ipairs(ORDER) do
        local row, notice = rows[key], active[key]
        if notice then
            row = row or newRow(key)
            rows[key] = row
            row:ClearAllPoints()
            row:SetPoint("TOP", holder, "TOP", 0, -index * (HEIGHT + 5))
            local color = COLORS[notice.level]
            row.edge:SetColorTexture(color[1], color[2], color[3], 1)
            row.glow:SetColorTexture(color[1], color[2], color[3], 1)
            row.title:SetTextColor(color[1], color[2], color[3])
            row.icon:SetTexture(notice.icon or 134400)
            row.title:SetFont(STANDARD_TEXT_FONT, 22, "OUTLINE")
            row.title:SetText(notice.title)
            -- a long text gets smaller rather than losing its number at the end
            local wide = SP.Number(SP.Call(row.title.GetUnboundedStringWidth or row.title.GetStringWidth, row.title))
            local room = WIDTH - ICON - 32
            if wide and wide > room then row.title:SetFont(STANDARD_TEXT_FONT, math.max(13, math.floor(22 * room / wide)), "OUTLINE") end
            row.sub:SetText(notice.sub or "")
            row:Show()
            index = index + 1
        elseif row then
            row:Hide()
        end
    end
    holder:SetShown(index > 0)
end

-- notice: level ("gone" or "low"), icon, title, sub, keep (stays until cleared)
function SP.Notice(key, notice)
    if not holder then return end
    local now = SP.Now()
    notice.born = now
    notice.ends = not notice.keep and now + (notice.level == "gone" and LONG or SHORT) or nil
    active[key] = notice
    layout()
end

function SP.ClearNotice(key)
    if not active[key] then return end
    active[key] = nil
    layout()
end

function SP.ActiveNotice(key)
    return active[key]
end

local function animate()
    local now = SP.Now()
    local ended = false
    for key, notice in pairs(active) do
        if notice.ends and now >= notice.ends then
            active[key] = nil
            ended = true
        else
            local row = rows[key]
            local age = now - notice.born
            -- the icon jumps in, then its frame keeps pulsing
            row.badge:SetScale(age < .25 and 1 + .7 * (1 - age / .25) or 1)
            row.glow:SetAlpha(.55 + .45 * math.cos(age * 7))
            row:SetAlpha(notice.ends and math.min(1, math.max(0, (notice.ends - now) / .5)) or 1)
        end
    end
    if previewUntil and now >= previewUntil then
        previewUntil = nil
        holder:EnableMouse(false)
    end
    if ended then layout() end
end

function SP.PlaceNotice()
    if not holder then return end
    holder:SetScale(SP.db.noticeScale or 1)
    holder:ClearAllPoints()
    local spot = SP.db.noticePosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        holder:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        holder:SetPoint("TOP", UIParent, "CENTER", 0, 230)
    end
end

-- examples from the settings page; while they are up the warnings can be dragged
function SP.PreviewNotices()
    local entry, id = SP.ChosenShield()
    SP.Notice("shield", {
        level = "gone", icon = SP.SpellIcon(id or 324), sub = L("Drag me to where you want the warnings."),
        title = string.format(L("%s is gone!"), entry and SP.DisplayName(entry) or SP.SpellName(324, "Lightning Shield")),
    })
    local reagent = SP.ReagentState()[2]
    SP.Notice("item17058", {
        level = "low", icon = reagent.icon, title = string.format(L("%s: only %d left"), reagent.name, 3),
        sub = string.format(L("for %s"), SP.SpellName(reagent.spell, "")),
    })
    active.item17058.ends = active.shield.ends
    previewUntil = active.shield.ends
    holder:EnableMouse(true)
end

----------------------------------------------------------------------
-- what to warn about
----------------------------------------------------------------------

local seen = {} -- last level of shield and weapon: "ok", "low", "gone"
local counts = {}
local elapsed = 0

local function quiet()
    return SP.Call(UnitIsDeadOrGhost, "player") == true or SP.Call(UnitOnTaxi, "player") == true
end

-- A warning goes off when things get worse, and again when a fight starts
-- without shield or imbue. Outside of fights an inn or a city stays quiet.
local function step(key, level, sound, make)
    local before = seen[key]
    local combat = SP.InCombat()
    local started = combat and not seen.combat
    seen[key] = level
    if level == "ok" then
        if before ~= "ok" and not previewUntil then SP.ClearNotice(key) end
        return
    end
    if not combat then
        local shown = active[key]
        if shown and shown.keep then shown.keep, shown.ends = nil, SP.Now() + 2 end
        if SP.Call(IsResting) == true then return end
    end
    local worse = before and before ~= level and not (before == "gone" and level == "low")
    if not worse and not (started and level == "gone") then return end
    local notice = make()
    notice.level = level
    notice.keep = combat and level == "gone"
    if SP.db.bigWarnings then SP.Notice(key, notice) end
    if sound then SP.Alert(level == "gone" and key .. "Gone" or key) end
end

local function watchShield()
    local entry, id = SP.ChosenShield()
    if not (SP.db.warnShield and id) then
        seen.shield = nil
        if not previewUntil then SP.ClearNotice("shield") end
        return
    end
    local state = SP.ShieldState()
    if state then seen.shieldName, seen.shieldIcon = state.name, state.icon end
    local name = seen.shieldName or SP.DisplayName(entry)
    local level, short = "ok", false
    if not state then
        level = "gone"
    elseif state.left and state.left < 30 then
        level, short = "low", true
    elseif state.charges == 1 then
        level = "low"
    end
    -- the last charge comes up every few seconds in a fight: shown, but silent
    step("shield", level, level == "gone" or short, function()
        local icon = seen.shieldIcon or SP.SpellIcon(id)
        if level == "gone" then return { icon = icon, title = string.format(L("%s is gone!"), name), sub = L("Renew it now") } end
        return {
            icon = icon, sub = short and string.format(L("%s seconds left"), SP.Duration(state.left)) or L("Last charge"),
            title = string.format(L("%s is running out"), name),
        }
    end)
end

local function watchWeapon()
    local _, id = SP.ChosenImbue()
    local imbues = SP.WeaponImbues()
    if not (SP.db.warnImbue and id) or imbues.hidden or not SP.Call(GetInventoryItemLink, "player", 16) then
        seen.weapon = nil
        SP.ClearNotice("weapon")
        return
    end
    local main = imbues.main
    local level = not main and "gone" or main.left and main.left < 60 and "low" or "ok"
    step("weapon", level, true, function()
        local icon = SP.SpellIcon(id)
        if level == "gone" then return { icon = icon, title = L("Weapon imbue is gone!"), sub = L("Renew it now") } end
        return { icon = icon, title = L("Weapon imbue is running out"), sub = L("Less than a minute left") }
    end)
end

-- Ankh, Fish Oil and Shiny Fish Scales: when the last few are being used up
function SP.WatchReagents()
    if SP.leaving then return end -- at a loading screen the bags read empty
    for _, item in ipairs(SP.Stock()) do
        local before = counts[item.item]
        counts[item.item] = item.count
        if SP.db.warnReagents and before and item.count < before and item.level ~= "ok" then
            if SP.db.bigWarnings then
                SP.Notice("item" .. item.item, {
                    level = item.level, icon = item.icon, sub = string.format(L("for %s"), SP.SpellName(item.spell, "")),
                    title = item.count == 0 and string.format(L("Out of %s!"), item.name) or string.format(L("%s: only %d left"), item.name, item.count),
                })
            end
            SP.Alert("reagent", item.item)
        end
    end
end

-- Totems about to run out while you fight. Not the ones you left behind.
local EXPIRE = 8
local expiring = {}

local function watchTotems()
    for _, slot in ipairs(SP.SlotOrder) do
        local key = "totem" .. slot
        local state = SP.TotemState(slot)
        local ending = state.active and state.left and state.left > 0 and state.left <= EXPIRE and (state.duration or 60) > EXPIRE * 2
        if not ending then
            if expiring[slot] and state.active then SP.ClearNotice(key) end
            expiring[slot] = nil
        elseif not expiring[slot] and SP.db.warnExpire and SP.InCombat() and not SP.TotemOutOfRange(slot) then
            expiring[slot] = true
            local entry = SP.StandingTotem(slot, state)
            if SP.db.bigWarnings then
                SP.Notice(key, {
                    level = "low", icon = state.spell and SP.SpellIcon(state.spell) or state.icon,
                    title = string.format(L("%s is running out"), entry and SP.DisplayName(entry) or SP.ElementName(slot)),
                    sub = L("Drop it again"),
                })
            end
            SP.Alert("expire", slot)
        end
    end
end

function SP.WatchWarnings()
    if quiet() then
        seen = {}
        SP.ClearNotice("shield")
        SP.ClearNotice("weapon")
        return
    end
    watchShield()
    watchWeapon()
    watchTotems()
    seen.combat = SP.InCombat()
end

function SP.CreateNotices()
    holder = CreateFrame("Frame", "ShamanPilotNotices", UIParent)
    holder:SetSize(WIDTH, HEIGHT)
    holder:SetFrameStrata("HIGH")
    holder:SetClampedToScreen(true)
    holder:SetMovable(true)
    holder:EnableMouse(false)
    holder:RegisterForDrag("LeftButton")
    holder:SetScript("OnDragStart", function(self) self:StartMoving() end)
    holder:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.noticePosition = { point, relative, x, y }
    end)
    holder:SetScript("OnUpdate", animate)
    holder:Hide()
    SP.PlaceNotice()
    SP.WatchReagents()
    local driver = CreateFrame("Frame", "ShamanPilotWatch")
    driver:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .25 then return end
        elapsed = 0
        SP.WatchWarnings()
    end)
end
