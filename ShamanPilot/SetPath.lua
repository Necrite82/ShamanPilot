local _, SP = ...
local L, fmt = SP.L, string.format
local Call, Number, Text = SP.Call, SP.Number, SP.Text

-- The way to the Tier 0.5 and Tier 1 set: which quest comes next, what it
-- wants and where to get that. The data is in Data/SetPath.lua.
local data = SP.SetPath
local style = SP.Style
local palette, row, section = style.palette, style.row, style.section
local blue = { .66, .8, 1 }
local open = {}

local function showMap(spot, title)
    SP.ShowMap(title, { { map = spot.map, x = spot.x, y = spot.y, title = title, sub = SP.MapName(spot.map) } })
end

----------------------------------------------------------------------
-- what you have and how far you are
----------------------------------------------------------------------

local function mine(value)
    if type(value) == "table" and value.A then
        return value[Call(UnitFactionGroup, "player") == "Horde" and "H" or "A"]
    end
    return value
end

local function forSpec(value)
    return value.all or value[SP.GearSpec()]
end

-- bags, bank and what you wear
local function owned(id)
    return Number(Call(C_Item and C_Item.GetItemCount, id, true)) or 0
end

local asked = {}
local function item(id)
    local known = data.items[id]
    local name, link, quality = Call(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
    name = Text(name)
    if not name and not asked[id] then
        asked[id] = true
        Call(C_Item and C_Item.RequestLoadItemDataByID, id)
    end
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[Number(quality) or known and known[2] or 1]
    return {
        name = name or known and known[1] or "#" .. id,
        icon = Call(C_Item and C_Item.GetItemIconByID, id) or 134400,
        color = color and { color.r, color.g, color.b } or palette.gold,
    }
end

local function setName(id, fallback)
    return Text(Call(C_Item and C_Item.GetItemSetInfo or GetItemSetInfo, id)) or fallback
end

local function instance(map)
    return Text(Call(GetRealZoneText, map)) or "?"
end

local function zone(spot)
    return SP.MapName(spot.map) or "?"
end

-- one of these quests done or in the log: old and new versions stand side by side
local function questState(quests)
    local active
    for _, id in ipairs(mine(quests)) do
        if Call(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted, id) == true then return "done", id end
        if (Number(Call(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, id)) or 0) > 0 then active = id end
    end
    return active and "log" or nil, active
end

-- how many steps lie behind you; a later quest that is done or taken counts for all before it
function SP.SetProgress()
    local reached = 0
    for index, step in ipairs(data.steps) do
        local state = questState(step.quests)
        if state == "done" then reached = math.max(reached, index)
        elseif state == "log" then reached = math.max(reached, index - 1) end
    end
    return reached, #data.steps
end

local function upgraded(piece)
    for _, id in ipairs(piece.any) do
        if owned(id) > 0 then return true end
    end
    -- sold or destroyed meanwhile: the quest that took the old piece still counts
    for _, step in ipairs(data.steps) do
        for _, need in ipairs(step.need or {}) do
            if need[1] == piece.old and questState(step.quests) == "done" then return true end
        end
    end
    return false
end

-- What is still to collect: the needs of all open steps, the same item once.
function SP.SetMaterials()
    local reached = SP.SetProgress()
    local list, gold = {}, 0
    for index = reached + 1, #data.steps do
        local step = data.steps[index]
        gold = gold + (step.gold or 0)
        for _, need in ipairs(step.need or {}) do
            if not need.old and not need.one then
                local id = mine(need[1])
                list[#list + 1] = { id = id, count = need[2], have = owned(id), source = data.sources[id], step = index }
            end
        end
    end
    return list, gold
end

----------------------------------------------------------------------
-- rows
----------------------------------------------------------------------

local function recipeText(recipe, times)
    local parts = {}
    for index, part in ipairs(recipe[1]) do parts[index] = part[2] * times .. "x " .. item(part[1]).name end
    return fmt("%s (%d): ", SP.SpellName(recipe.skill, L(recipe.name)), recipe.level) .. table.concat(parts, ", ")
end

local function needRow(id, count, inset)
    local thing, source = item(id), data.sources[id] or {}
    local have = owned(id)
    local lines = {}
    if source.hint then lines[1] = L(source.hint) end
    local spot = source.spots and source.spots[1]
    local place = spot and zone(spot) or source.instance and instance(source.instance)
    if place then lines[1] = (lines[1] and lines[1] .. " · " or "") .. place end
    if source.recipe then
        lines[#lines + 1] = recipeText(source.recipe, math.max(1, count - have))
    end
    local enough = count > 0 and have >= count
    local amount = count > 0 and math.min(have, count) .. " / " .. count or tostring(have)
    row(thing.name .. "  " .. amount, table.concat(lines, "\n"), {
        inset = inset, icon = thing.icon, color = enough and palette.green or thing.color, tip = { item = id },
        button = spot and not enough and L("Show on map") or nil,
        action = spot and not enough and function() showMap(spot, thing.name) end or nil,
    })
end

local function oldRow(piece, inset)
    local old = item(piece.old)
    local from = {}
    for index, source in ipairs(piece.from) do from[index] = source[1] .. " (" .. instance(source[2]) .. ")" end
    local finished, have = upgraded(piece), owned(piece.old) > 0
    row(L(piece.slot) .. ": " .. old.name, L("Drops from") .. " " .. table.concat(from, ", ") .. "\n"
        .. fmt(L("Becomes: %s"), item(forSpec(piece.new)).name), {
        inset = inset, icon = old.icon, color = old.color, tip = { item = finished and forSpec(piece.new) or piece.old },
        value = L(finished and "upgraded" or have and "you have it" or "missing"),
        valueColor = (finished or have) and palette.green or palette.muted,
    })
end

local function pieceOf(id)
    for _, piece in ipairs(data.pieces) do
        if piece.old == id then return piece end
    end
end

-- the goals of a quest in the log, in the client's own words
local function objectives(quest)
    local lines = {}
    local list = Call(C_QuestLog and C_QuestLog.GetQuestObjectives, quest)
    for _, goal in ipairs(type(list) == "table" and list or {}) do
        local text = Text(goal.text)
        if text then lines[#lines + 1] = (goal.finished == true and "|cff8dd8aa" or "|cffffffff") .. text .. "|r" end
    end
    return table.concat(lines, "\n")
end

local PARTS = { "Part 1: wrists", "Part 2: belt and gloves", "Part 3: boots, legs and shoulders", "Part 4: helm and chest" }

local function stepRows(index, step, current)
    local state, quest = questState(step.quests)
    local finished = index < current
    -- not taken yet: the way leads to whoever offers the quest
    local taker = mine(step.who)
    local giver = mine(step.giver) or taker
    local who = state and taker or giver
    local title = SP.QuestTitle(quest or mine(step.quests)[1]) or mine(step.title)
    local place = who.spot and zone(who.spot) or instance(who.instance)
    local shown = open[index]
    if shown == nil then shown = index == current end
    row(index .. ". " .. title, who.name .. " · " .. place, {
        inset = 12, selected = index == current, color = (finished or index > current) and palette.muted or palette.gold,
        value = finished and L("done") or state == "log" and L("in the log") or index == current and L("next") or shown and "–" or "+",
        valueColor = finished and palette.green or state == "log" and blue or index == current and palette.green or palette.muted,
        action = function() open[index] = not shown SP.RenderWindow() end,
    })
    if not shown then return end
    local text = L(step.text)
    if step.gold then text = text .. "\n" .. fmt(L("Costs about %d gold."), step.gold) end
    if not state and giver ~= taker then text = text .. "\n" .. fmt(L("%s has the quest, %s takes it."), giver.name, taker.name) end
    local goals = state == "log" and objectives(quest) or ""
    if goals ~= "" then text = text .. "\n" .. goals end
    row(L("What to do"), text, {
        inset = 28, color = palette.muted, detailColor = { .9, .9, .9 }, button = who.spot and L("Show on map") or nil,
        action = who.spot and function() showMap(who.spot, who.name) end or nil,
    })
    if finished then return end
    for _, need in ipairs(step.need or {}) do
        if need.old then oldRow(pieceOf(need[1]), 28)
        elseif need.one then for _, id in ipairs(need[1]) do needRow(id, 0, 28) end
        else needRow(mine(need[1]), need[2], 28) end
    end
end

----------------------------------------------------------------------
-- the three pages
----------------------------------------------------------------------

local function pathPage()
    local reached, total = SP.SetProgress()
    local current = reached + 1
    section(L("Tier 0.5") .. " · " .. setName(data.set, data.name), fmt(L("%d of %d quests done"), reached, total) .. ". "
        .. L("From level 58. Every part only wants the old pieces it improves. Click a quest for the details."))
    if reached == total then row(L("The whole set is done."), nil, { color = palette.green }) end
    local part
    for index, step in ipairs(data.steps) do
        if step.part ~= part then
            part = step.part
            section(L(PARTS[part]))
        end
        stepRows(index, step, current)
    end
    section(L("Your pieces"), L("The dungeon set is the base: the quests turn it into Tier 0.5. Keep spare old pieces in the bank, handing in uses them up."))
    for _, piece in ipairs(data.pieces) do oldRow(piece) end
end

local function materialsPage()
    local list, gold = SP.SetMaterials()
    section(L("Materials for Tier 0.5"), L("What the open quests still want. Bags and bank count.") .. "\n"
        .. fmt(L("Gold for the open quests: about %d."), gold))
    section(L("Buy or craft"), L("You can get these ahead of time, from your own professions or the auction house."))
    local some
    for _, need in ipairs(list) do
        if need.source.kind == "craft" then needRow(need.id, need.count) some = true end
    end
    if not some then row(L("Nothing left to get."), nil, { color = palette.green }) end
    section(L("Collect with the quest"), L("Take the quest first, many of these only drop while you are on it."))
    some = nil
    for _, need in ipairs(list) do
        if need.source.kind == "farm" then needRow(need.id, need.count) some = true end
    end
    if not some then row(L("Nothing left to get."), nil, { color = palette.green }) end
end

local function accessRow(entry, title, detail)
    local have = owned(entry.item) > 0
    local state = not have and questState(entry.quests)
    local thing = item(entry.item)
    row(title .. ": " .. thing.name, L(detail), {
        icon = thing.icon, color = thing.color, tip = { item = entry.item },
        value = L(have and "you have it" or state == "done" and "quest done" or state == "log" and "in the log" or "missing"),
        valueColor = (have or state == "done") and palette.green or state == "log" and blue or palette.muted,
    })
end

local function tokenRows(slot)
    local gear, token = item(forSpec(slot.gear)), item(slot.token)
    local state = questState({ slot.quest })
    local have = owned(forSpec(slot.gear)) > 0 or state == "done"
    local key = "t1" .. slot.slot
    row(L(slot.slot) .. ": " .. gear.name, slot.boss .. " (" .. instance(slot.raid) .. ")", {
        icon = gear.icon, color = gear.color, tip = { item = forSpec(slot.gear) }, selected = open[key],
        value = have and L("done") or state == "log" and L("in the log") or owned(slot.token) > 0 and L("token there") or open[key] and "–" or "+",
        valueColor = have and palette.green or state == "log" and blue or palette.muted,
        action = function() open[key] = not open[key] SP.RenderWindow() end,
    })
    if not open[key] then return end
    row("1. " .. token.name, fmt(L("Win it from %s."), slot.boss), {
        inset = 16, icon = token.icon, color = owned(slot.token) > 0 and palette.green or token.color, tip = { item = slot.token },
    })
    local spot = data.tier1.turnIn.spot
    row("2. " .. (SP.QuestTitle(slot.quest) or slot.title), fmt(L("Take the quest from %s before you enter the dungeon."), data.tier1.turnIn.name), {
        inset = 16, button = L("Show on map"), action = function() showMap(spot, data.tier1.turnIn.name) end,
    })
    for _, need in ipairs(slot.need) do
        local thing = item(need[1])
        local got = owned(need[1]) > 0
        row("3. " .. thing.name, need[3] .. " · " .. instance(need[2]), {
            inset = 16, icon = thing.icon, color = got and palette.green or thing.color, tip = { item = need[1] },
        })
    end
    row("4. " .. gear.name, L("Hand everything in and choose the piece for your spec."), {
        inset = 16, icon = gear.icon, color = gear.color, tip = { item = forSpec(slot.gear) },
    })
end

local function tier1Page()
    local tier = data.tier1
    local set = forSpec(tier.sets)
    section(L("Tier 1") .. " · " .. setName(set[1], set[2]), L("Level 60. Raid bosses drop tokens, a dungeon quest turns each one into a piece of the set. Click a piece for the steps."))
    for _, slot in ipairs(tier.slots) do tokenRows(slot) end
    section(L("Getting in"), L("Hyjal Summit needs no key. The last bosses of the Barrow Deeps are behind a door."))
    accessRow(tier.drakefire, instance(249), "Long quest line of your faction through Blackrock Spire, ends with General Drakkisath.")
    accessRow(tier.brooch, instance(3052), "Needs reputation with the Watchers, then the quest from Thera Duskwhisper in Winterspring.")
    section(L("Crafted pieces"), L("Weaker than the raid pieces, but no raid boss needed. According to guides you can only wear one of them, later two."))
    local spot = tier.recipes.spot
    row(L("Recipes"), fmt(L("%s sells them, reputation with the Guardians of Hyjal needed."), tier.recipes.name), {
        button = L("Show on map"), action = function() showMap(spot, tier.recipes.name) end,
    })
    for _, piece in ipairs(forSpec(tier.crafted)) do
        local thing = item(piece.item)
        local have = owned(piece.item) > 0
        row(L(piece.slot) .. ": " .. thing.name, recipeText(piece.recipe, 1), {
            icon = thing.icon, color = thing.color, tip = { item = piece.item }, value = have and L("you have it") or nil, valueColor = palette.green,
        })
    end
    row(L("Where the essence comes from"), L("Malleable Essence of Nature comes from disenchanting raid items from Hyjal Summit and the Barrow Deeps."), { color = palette.muted })
    section(L("Molten Core"), L("The old Tier 1 sets from there are not part of this way: the raid is not open in Forever yet (December 2026)."))
end

-- names of new items come in one after the other: draw again when they are there
local waiting = false
local events = CreateFrame("Frame", "ShamanPilotSetEvents")
pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, id)
    if waiting or not asked[id] then return end
    waiting = true
    C_Timer.After(.3, function()
        waiting = false
        SP.RenderWindow()
    end)
end)

function SP.SetPage(view)
    if view == "materials" then materialsPage()
    elseif view == "tier1" then tier1Page()
    else pathPage() end
end
