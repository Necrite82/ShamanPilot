local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- Solo, group and healing are always there; your own sets follow, up to
-- eight in all (the single bar holds a button per set and element).
SP.MAX_SETS = 8
-- "No set" just follows you: each element drops the totem you placed last.
local BUILT_IN = { { "solo", "Solo" }, { "group", "Group" }, { "heal", "Healing" }, { "free", "No set" } }
SP.Sets = {}
-- the four totems of Call of the Ancestors: a set of their own, never the active one
SP.CALL_SET = "ancestors"

function SP.RebuildSets()
    wipe(SP.Sets)
    for _, entry in ipairs(BUILT_IN) do SP.Sets[#SP.Sets + 1] = entry end
    for _, own in ipairs(SP.db and SP.db.customSets or {}) do
        if #SP.Sets < SP.MAX_SETS then SP.Sets[#SP.Sets + 1] = { own.key, own.name, custom = true } end
    end
end
SP.RebuildSets()

function SP.SetName(entry)
    if not entry then return "" end
    return entry.custom and entry[2] or L(entry[2])
end

function SP.SetEntry(key)
    for _, entry in ipairs(SP.Sets) do
        if entry[1] == key then return entry end
    end
end

-- a new set starts with the totems of the active set
function SP.AddSet(name)
    if #SP.Sets >= SP.MAX_SETS or not SP.Text(name) then return end
    SP.db.nextSet = (SP.db.nextSet or 0) + 1
    local key = "own" .. SP.db.nextSet
    local start = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local entry = SP.ChosenTotem(slot)
        start[slot] = entry and entry.name
    end
    SP.db.sets[key] = start
    table.insert(SP.db.customSets, { key = key, name = name })
    SP.RebuildSets()
    return key
end

function SP.RenameSet(key, name)
    if not SP.Text(name) then return end
    for _, own in ipairs(SP.db.customSets) do
        if own.key == key then own.name = name end
    end
    SP.RebuildSets()
end

function SP.RemoveSet(key)
    for index, own in ipairs(SP.db.customSets) do
        if own.key == key then table.remove(SP.db.customSets, index) break end
    end
    SP.db.sets[key] = nil
    if SP.db.activeSet == key then SP.db.activeSet = "solo" end
    SP.RebuildSets()
end

-- What each set starts with. A totem the player does not know yet is
-- replaced by the first one of that slot they do know.
local defaults = {
    solo = { [2] = "Stoneskin Totem", [1] = "Searing Totem", [3] = "Healing Stream Totem", [4] = "Windfury Totem" },
    group = { [2] = "Strength of Earth Totem", [1] = "Flametongue Totem", [3] = "Mana Spring Totem", [4] = "Grace of Air Totem" },
    heal = { [2] = "Tremor Totem", [1] = "Flametongue Totem", [3] = "Mana Spring Totem", [4] = "Grounding Totem" },
}
defaults[SP.CALL_SET] = defaults.group

local placed = {}
local dropped = {}
local records = {}
local recalled = 0
local moved = -10
local visit = 0 -- counts loading screens, so a check that was waiting does not outlive one

-- How long a totem lasts: measured out of combat, else read from the spell's
-- description ("Hält 5 Min. lang an", "Lasts 2 min"), else two minutes.
local function lasts(spell, fallback)
    local known = SP.db.totemDurations[spell]
    if known then return known end
    local text = SP.Text(Call(C_Spell and C_Spell.GetSpellDescription, spell)) or ""
    -- "every 10 seconds ... Lasts 45 sec": the time that matters follows the word, or else stands last
    local from = text:find("[Ll]asts") or text:find("[Hh]ält") or text:find("[Dd]ura")
    local tail = from and text:sub(from) or ""
    local function read(part, last)
        local lead = last and ".*%f[%d]" or ""
        local minutes = part:match(lead .. "(%d+)%s*[Mm]in")
        if minutes then return tonumber(minutes) * 60 end
        local seconds = part:match(lead .. "(%d+)%s*[Ss]e[ck]") or part:match(lead .. "(%d+)%s*s[%s%.,]")
        return seconds and tonumber(seconds)
    end
    return read(tail) or read(text, true) or fallback or 120
end

SP.TotemLasts = lasts

-- In combat the client keeps the totem times secret. ShamanPilot then runs
-- its own clock from the moment the totem was cast.
local function record(slot, spell)
    if not spell then return end
    records[slot] = { start = SP.Now(), duration = lasts(spell), spell = spell }
    -- the end of the totem that stands now, not of the one it replaced in the fight
    placed[slot] = SP.Now() + records[slot].duration
end

local function playerSpot()
    local y, x, _, instance = SP.Call(UnitPosition, "player")
    x, y, instance = SP.Number(x), SP.Number(y), SP.Number(instance)
    if x and y and instance then return { x = x, y = y, instance = instance } end
end

-- UNIT_SPELLCAST_SUCCEEDED: remember where a totem went down. Call of the
-- Elements and Call of the Ancestors drop all four at once.
function SP.TotemCast(spell)
    spell = SP.Number(spell)
    if not spell then return end
    local spot = playerSpot()
    if spell == SP.CALL_OF_THE_ELEMENTS or spell == SP.CALL_OF_THE_ANCESTORS then
        local page = spell == SP.CALL_OF_THE_ELEMENTS and 1 or 2
        for slot = 1, 4 do
            dropped[slot] = spot and { x = spot.x, y = spot.y, instance = spot.instance, any = true }
            -- what lies on Blizzard's bar: a set chosen in combat is not there yet
            record(slot, SP.CalledTotem(slot, page))
        end
        return
    end
    if spell == SP.TOTEMIC_CALL then
        moved = SP.Now()
        for slot = 1, 4 do
            local old = dropped[slot]
            if old and spot and SP.TotemState(slot).active then
                dropped[slot] = { x = spot.x, y = spot.y, instance = spot.instance, any = old.any, reach = old.reach }
            end
        end
        return
    end
    local slot = SP.TotemSlotBySpell[spell]
    if slot then
        record(slot, spell)
        SP.FollowTotem(slot, spell)
        dropped[slot] = spot
        if spot then
            for _, entry in ipairs(SP.TotemsFor(slot)) do
                for _, rank in ipairs(entry.ranks) do
                    if rank[1] == spell then spot.reach = SP.TotemReach(entry, spell) end
                end
            end
        end
    end
end

-- yards between you and a totem, if both positions are known
function SP.TotemDistance(slot)
    local spot = dropped[slot]
    if not spot or not SP.TotemState(slot).active then return end
    local here = playerSpot()
    if not here or here.instance ~= spot.instance then return end
    return math.sqrt((here.x - spot.x) ^ 2 + (here.y - spot.y) ^ 2), spot.reach
end

-- where a standing totem was dropped and how far it reaches
function SP.TotemSpot(slot)
    local spot = dropped[slot]
    if not spot or not SP.TotemState(slot).active then return end
    local reach = spot.reach
    if reach == nil and spot.any then
        local own = records[slot]
        local entry, id = SP.ChosenTotem(slot)
        if own and SP.TotemBySpell[own.spell] then entry, id = SP.TotemBySpell[own.spell], own.spell end
        reach = entry and SP.TotemReach(entry, id)
    end
    return spot, reach
end

function SP.TotemOutOfRange(slot)
    if not SP.db.warnRange then return false end
    local distance = SP.TotemDistance(slot)
    if not distance then return false end
    local _, reach = SP.TotemSpot(slot)
    return reach ~= nil and distance > reach
end

-- How often a totem does its work, in seconds: the period of the spell its
-- creature runs (client data of build 1.60.1.71619, the same for every rank).
-- None of these spells is marked to work at once, so the first beat comes one
-- period after the drop. Searing Totem has no period there and gets no beat.
local BEATS = {
    ["Tremor Totem"] = 4,             -- 8145
    ["Earthbind Totem"] = 3,          -- 6474
    ["Stoneclaw Totem"] = 2,          -- 5728
    ["Magma Totem"] = 2,              -- 8188
    ["Poison Cleansing Totem"] = 5,   -- 8167
    ["Disease Cleansing Totem"] = 5,  -- 8172
    ["Grounding Totem"] = 10,         -- 8179
    ["Healing Stream Totem"] = 2,     -- 5672
    ["Mana Spring Totem"] = 2,        -- 5677
    ["Mana Tide Totem"] = 3,          -- 16191
}
-- These put an aura on you that ticks by itself: it ends when you leave the
-- range and starts over when you come back.
local AURAS = { ["Healing Stream Totem"] = true, ["Mana Spring Totem"] = true, ["Mana Tide Totem"] = true }
local FLASH = .35
local rhythm = {}

function SP.BeatOf(entry)
    return entry and BEATS[entry.name]
end

-- the beat of the totem that stands in a slot, and since when it counts
local function beating(slot)
    local own = records[slot]
    local entry = own and SP.TotemBySpell[own.spell]
    local beat = SP.BeatOf(entry)
    if not beat or own.start + own.duration <= SP.Now() then rhythm[slot] = nil return end
    local run = rhythm[slot]
    -- after a fight the client's own start time replaces ours: still the same totem
    if not run or run.spell ~= own.spell or math.abs(run.start - own.start) > .5 then
        run = { spell = own.spell }
        rhythm[slot] = run
    end
    run.start = own.start
    return beat, run, entry
end

-- called a few times a second: did you leave the range of an aura totem, or come back?
function SP.FollowBeat(slot)
    local _, run, entry = beating(slot)
    if not run or not AURAS[entry.name] then return end
    local distance = SP.TotemDistance(slot)
    local _, reach = SP.TotemSpot(slot)
    if not distance or not reach then return end
    if distance > reach then
        run.away = true
    elseif run.away then
        run.away, run.from = nil, SP.Now()
    end
end

-- How far the current beat is, 0 to 1, its length, and how strong the flash
-- of the last one still is. Counted from the drop: close, not exact.
function SP.TotemBeat(slot)
    local beat, run = beating(slot)
    if not beat or run.away then return end
    local passed = math.max(0, SP.Now() - (run.from or run.start))
    local since = passed % beat
    local flash = passed >= beat and since < FLASH and 1 - since / FLASH or 0
    return since / beat, beat, flash
end

function SP.ActiveSet()
    local set = SP.db.activeSet
    for _, entry in ipairs(SP.Sets) do
        if entry[1] == set then return set end
    end
    return "solo"
end

-- Each talent group (dual spec from level 40) keeps the set it used last
-- and gets it back when you switch.
local function specGroup()
    return Number(Call(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup))
        or Number(Call(GetActiveTalentGroup)) or 1
end

function SP.RememberSetForSpec()
    if SP.db.specSets then SP.db.setBySpec[specGroup()] = SP.ActiveSet() end
end

function SP.SpecChanged()
    if not SP.db.specSets then return end
    local group = specGroup()
    local wanted = SP.db.setBySpec[group]
    if not wanted or not SP.SetEntry(wanted) or wanted == SP.ActiveSet() then return end
    SP.db.activeSet = wanted
    SP.SettingsChanged()
    SP.Print(string.format(L("Talent group %d: set \"%s\"."), group, SP.SetName(SP.SetEntry(wanted))))
end

function SP.SetTotemChoice(set, slot, name)
    SP.db.sets[set] = SP.db.sets[set] or {}
    SP.db.sets[set][slot] = name
end

-- the totem picked for a slot and the rank to cast, or nothing at all
function SP.ChosenTotem(slot, set)
    set = set or SP.ActiveSet()
    local picked = SP.db.sets[set] and SP.db.sets[set][slot] or defaults[set] and defaults[set][slot]
    local id = SP.BestSpell(picked)
    if id then return SP.Entry(picked), id end
    for _, entry in ipairs(SP.TotemsFor(slot)) do
        local _, known = SP.KnownRank(entry)
        if known and not entry.talent then return entry, known end
    end
    for _, entry in ipairs(SP.TotemsFor(slot)) do
        local _, known = SP.KnownRank(entry)
        if known then return entry, known end
    end
end

-- Live state of one totem slot. Out of combat the client tells; in combat,
-- when its answers are secret, ShamanPilot's own clock does.
function SP.TotemState(slot)
    local have, name, start, duration, icon, _, spell = Call(GetTotemInfo, slot)
    local now = SP.Now()
    if have ~= nil then
        start, duration, spell = Number(start), Number(duration), Number(spell)
        local active = have == true and name ~= nil and name ~= ""
        local left
        if active and start and duration and duration > 0 then
            left = math.max(0, start + duration - now)
            if spell then
                SP.db.totemDurations[spell] = duration
                records[slot] = { start = start, duration = duration, spell = spell }
                placed[slot] = start + duration
            end
        elseif not active then
            records[slot] = nil
        end
        return { active = active, name = name, icon = icon, left = left, duration = duration, spell = spell }
    end
    local own = records[slot]
    if own and own.start + own.duration > now then
        return { active = true, icon = SP.SpellIcon(own.spell), left = own.start + own.duration - now, duration = own.duration, own = true, spell = own.spell }
    end
    return { active = false, secret = true }
end

-- the duration object Blizzard hands out for secret timers, if any
function SP.TotemDuration(slot)
    if type(GetTotemDuration) ~= "function" then return end
    local ok, duration = pcall(GetTotemDuration, slot)
    if ok then return duration end
end

function SP.HasTotemItem(slot)
    local count = Number(Call(C_Item and C_Item.GetItemCount, SP.Elements[slot].item))
        or Number(Call(GetItemCount, SP.Elements[slot].item))
    if count == nil then return true end
    return count > 0
end

-- the totem button clicked last, for casts whose spell the client hides
local clicked

function SP.NoteClick(button)
    local spell = button and (Number(Call(button.GetAttribute, button, "spell")) or button.spell)
    if spell then clicked = { spell = spell, time = SP.Now() } end
end

function SP.RecentClick()
    if clicked and SP.Now() - clicked.time < 1.5 then
        local spell = clicked.spell
        clicked = nil
        return spell
    end
end

-- every totem button reports its clicks
function SP.WatchClicks(button)
    button:HookScript("OnClick", function(self, mouse, down)
        -- "Keys" is a key binding, which may well contain Shift
        if not down and (mouse == "Keys" or mouse == "LeftButton" and not IsShiftKeyDown()) then SP.NoteClick(self) end
    end)
end

function SP.NoteRecall()
    recalled = SP.Now()
    wipe(records)
end

-- PLAYER_TOTEM_UPDATE: a totem that vanishes long before its time ran out
-- was killed. Returns the slot name to warn about.
-- the totem entry that stands in a slot right now, if ShamanPilot can tell
function SP.StandingTotem(slot, state)
    state = state or SP.TotemState(slot)
    if not state.active then return end
    if state.spell and state.spell > 0 then
        local entry = SP.TotemBySpell[state.spell]
        if entry then return entry end
    end
    local name = SP.Text(state.name)
    if not name then return end
    for _, entry in ipairs(SP.TotemsFor(slot)) do
        local shown = SP.DisplayName(entry)
        if name == shown or name:sub(1, #shown) == shown then return entry end
    end
end

-- "No set" remembers the totem you placed for each element
function SP.FollowTotem(slot, spell)
    local entry = SP.TotemBySpell[spell]
    if not entry then return end
    SP.db.sets.free = SP.db.sets.free or {}
    if SP.db.sets.free[slot] == entry.name then return end
    SP.db.sets.free[slot] = entry.name
    if SP.ActiveSet() == "free" then
        SP.UpdateBarActions()
        SP.UpdateCompactActions()
    end
end

-- A right click in a fold-out picks the totem without dropping it: for the
-- active set, or on the bar of Call of the Ancestors for that call. In combat
-- the element's button already has it (secure click); the calls and the list
-- bar only follow after the fight.
function SP.PickTotem(slot, entry, set)
    if not entry or entry.slot ~= slot then return end
    SP.SetTotemChoice(set or SP.ActiveSet(), slot, entry.name)
    if not SP.InCombat() then
        SP.SettingsChanged()
        return
    end
    SP.ShowPickedTotem(slot, set)
    SP.UpdateBarActions()
    local call = set == SP.CALL_SET and SP.SpellName(SP.CALL_OF_THE_ANCESTORS, L("Call of the Ancestors")) or L("Drop all")
    SP.Print(string.format(L("%s picked. %s uses it after the fight."), SP.DisplayName(entry), call))
end

-- they all go when you die: nobody destroyed them
local function dead()
    return Call(UnitIsDeadOrGhost, "player") == true
end

function SP.TotemChanged(slot)
    slot = Number(slot)
    if not slot or not SP.Elements[slot] then return end
    if Call(GetTotemInfo, slot) == nil then return SP.SecretTotemChanged(slot) end
    local state = SP.TotemState(slot)
    local before = placed[slot]
    if state.active then
        placed[slot] = state.left and (SP.Now() + state.left) or nil
        return
    end
    placed[slot] = nil
    -- Replacing a totem reports the slot empty for a moment, often after the
    -- new cast was seen. Only if it is still empty a moment later is the
    -- totem really gone: then forget its spot and, if it died early, warn.
    local spot = dropped[slot]
    local here = visit
    C_Timer.After(.4, function()
        if here ~= visit or SP.TotemState(slot).active then return end
        if dropped[slot] == spot then dropped[slot] = nil end
        local now = SP.Now()
        local early = before and before - now > 2 and now - recalled > 2 and not dead()
        if early and SP.TotemLost then SP.TotemLost(slot) end
        if early and SP.db.warnDestroyed then
            SP.WarnBar(string.format(L("%s totem destroyed"), SP.ElementName(slot)), slot)
        end
    end)
end

-- In combat a change can be a new totem or a lost one. Wait a moment: a cast
-- in between means a new totem, none means the old one is gone.
function SP.SecretTotemChanged(slot)
    local own = records[slot]
    if not own then return end
    -- a change right after the cast is the new totem showing up, not a loss
    if SP.Now() - own.start < 1.5 then return end
    -- Totemic Call moves them, they still stand
    if SP.Now() - moved < 1.5 then return end
    local start = own.start
    local here = visit
    C_Timer.After(.4, function()
        if here ~= visit then return end
        local now = SP.Now()
        local current = records[slot]
        if not current or current.start ~= start then return end
        records[slot] = nil
        dropped[slot] = nil
        placed[slot] = nil
        local left = start + current.duration - now
        local early = left > 2 and now - recalled > 2 and not dead()
        if early and SP.TotemLost then SP.TotemLost(slot) end
        if early and SP.db.warnDestroyed then
            SP.WarnBar(string.format(L("%s totem destroyed"), SP.ElementName(slot)), slot)
        end
        SP.RefreshBar()
        SP.RefreshCompact()
    end)
end

-- /spilot debug: what ShamanPilot knows about each totem
function SP.TotemDebug()
    local y, x, _, instance = Call(UnitPosition, "player")
    SP.Print(string.format("pos %s / %s · map %s · combat %s", tostring(x), tostring(y), tostring(instance), tostring(SP.InCombat())))
    for _, slot in ipairs(SP.SlotOrder) do
        local state = SP.TotemState(slot)
        local spot = dropped[slot]
        local distance, reach = SP.TotemDistance(slot)
        SP.Print(string.format("%s: active %s · left %s · own clock %s · drop spot %s · distance %s · reach %s · out %s",
            SP.ElementName(slot), tostring(state.active), tostring(state.left and math.floor(state.left)), tostring(state.own == true),
            tostring(spot ~= nil), tostring(distance and math.floor(distance)), tostring(reach or (spot and spot.reach)), tostring(SP.TotemOutOfRange(slot))))
    end
end

function SP.ResetTotems()
    visit = visit + 1
    wipe(records)
    wipe(rhythm)
    wipe(placed)
    wipe(dropped)
end
