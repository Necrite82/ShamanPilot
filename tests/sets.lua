-- the way to the Tier 0.5 and Tier 1 set. run.lua calls this with its simulated client.
local SP, env = ...
local L, data = SP.L, SP.SetPath
local visible, open, press = env.visible, env.open, env.press
local bags, done, log, faction = {}, {}, {}, "Alliance"
local saved = { C_Item.GetItemCount, C_QuestLog, UnitFactionGroup, GetRealZoneText }
C_Item.GetItemCount = function(id) return bags[id] or 0 end
UnitFactionGroup = function() return faction end
GetRealZoneText = function(map) return "Instanz " .. map end
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return done[id] == true end,
    GetLogIndexForQuestID = function(id) return log[id] and 1 or 0 end,
    GetQuestObjectives = function() return { { text = "Probe: 3/15", finished = false } } end,
}

-- every text of the data and the page is translated, every item has a name
do
    local function texts(value)
        if type(value) ~= "table" then return end
        for key, entry in pairs(value) do
            if key == "text" or key == "hint" or key == "slot" then assert(L(entry) ~= entry or env.same[entry], "German for: " .. entry) end
            texts(entry)
        end
    end
    texts(data)
    local file = assert(io.open(env.folder .. "/SetPath.lua"))
    local source = file:read("*a")
    file:close()
    for text in source:gmatch('[^%w]L%("(.-[^\\])"%)') do assert(L(text) ~= text or env.same[text], "German for: " .. text) end
    for _, piece in ipairs(data.pieces) do
        assert(data.items[piece.old] and #piece.from > 0)
        for _, id in pairs(piece.new) do assert(data.items[id]) end
    end
    for _, step in ipairs(data.steps) do
        for _, need in ipairs(step.need or {}) do
            for _, id in pairs(type(need[1]) == "table" and need[1] or { need[1] }) do
                assert(data.items[id] and (need.old or data.sources[id]), "Source of item " .. id)
            end
        end
    end
    assert(#data.pieces == 8 and #data.steps == 29 and #data.tier1.slots == 6)
end

local function progress() return (SP.SetProgress()) end
local function material(id)
    for _, need in ipairs((SP.SetMaterials())) do if need.id == id then return need end end
end
local first = data.steps[1].quests

-- a fresh character: everything open, the samples of its own faction
assert(progress() == 0)
local _, gold = SP.SetMaterials()
assert(gold == 220 and material(21928).count == 15 and not material(22381))
open("path")
assert(visible("Teil 1: Handgelenke") and visible("0 von 29 Quests erledigt") and visible("Winterspring Blood Sample  0 / 15"))
faction = "Horde"
assert(material(22381) and not material(21928))
open("path")
assert(visible("Silithus Venom Sample  0 / 15") and visible("Mokvar"))
faction = "Alliance"

-- the quest in the log shows its goals, bags count, done quests move on
log[first.A[1]], bags[21928] = true, 20
open("path")
assert(visible("im Questlog") and visible("Probe: 3/15") and visible("Winterspring Blood Sample  15 / 15"))
log[first.A[1]], done[first.A[1]] = nil, true
assert(progress() == 1 and not material(21928))
local old = first.A[2] or first.A[1]
done = { [old] = true }
assert(progress() == 1, "the older version of the quest counts as well")
done = { [first.H[1]] = true }
assert(progress() == 0, "not the quest of the other faction")
log[8950] = true
assert(progress() == 14, "a later quest in the log: all before it are done")
_, gold = SP.SetMaterials()
assert(gold == 120 and material(20520).count == 4 and not material(16006))
log, done = {}, { [8964] = true }
assert(progress() == 20, "any of the four relic quests")

-- somebody else offers the quest than takes it: first to the one, then to the other
log, done = {}, { [8950] = true }
open("path")
assert(visible("Falrin Treeshaper · Instanz 429") and visible("Questgeber: Falrin Treeshaper. Abgeben bei: Anthion Harmon."))
log[9015] = true
open("path")
assert(not visible("Questgeber: Falrin Treeshaper. Abgeben bei"))
faction, log, done = "Horde", {}, { [8928] = true }
open("path")
assert(visible("Return to Mokvar") and not visible("Return to Deliana"))
-- Bodley's first quest comes from the capital of your own faction
for side, name in pairs({ Alliance = "Deliana", Horde = "Mokvar" }) do
    faction, done = side, { [data.steps[17].quests[side == "Horde" and "H" or "A"][1]] = true }
    open("path")
    assert(visible("Questgeber: " .. name .. ". Abgeben bei: Bodley."))
end
-- Anthion sends you to Ysida, Bodley to Valthalak's spirit: once accepted, the card leads there
for quest, names in pairs({ [8945] = { "Anthion Harmon", "Ysida Harmon" }, [8995] = { "Bodley", "Spirit of Lord Valthalak" } }) do
    faction, log, done = "Alliance", {}, {}
    for _, step in ipairs(data.steps) do
        local list = step.quests.A or step.quests
        if list[1] == quest then break end
        for _, id in ipairs(list) do done[id] = true end
    end
    open("path")
    assert(visible("Questgeber: " .. names[1] .. ". Abgeben bei: " .. names[2] .. "."), quest)
    log[quest] = true
    open("path")
    assert(visible(names[2] .. " · Instanz") and not visible("Questgeber: " .. names[1] .. ". Abgeben"), quest)
end
faction, log, done = "Alliance", {}, {}

-- materials: buy ahead or collect, recipes for what is missing
done, bags = {}, { [12810] = 15 }
open("materials")
assert(visible("Kaufen oder herstellen") and visible("Enchanted Leather  15 / 20") and visible("5x Rugged Leather"))
bags[12810] = 20
open("materials")
assert(visible("Enchanted Leather  20 / 20"))
local last = data.steps[29].quests.A
done = { [last[1]] = true }
open("materials")
assert(progress() == 29 and visible("Nichts mehr zu besorgen."))
open("path")
assert(visible("Das ganze Set ist fertig.") and visible("aufgewertet"))

-- Tier 1: one piece opened, token in the bags
done, bags = {}, {}
open("tier1")
local slot = data.tier1.slots[1]
assert(visible("Onyxia (Instanz 249)") and visible("Zugang") and visible("Drakefire Amulet") and not visible("1. " .. data.items[slot.token][1]))
bags[slot.token] = 1
open("tier1")
assert(visible("Marke vorhanden"))
press("Kopf: ")
assert(visible("1. " .. data.items[slot.token][1]) and visible("3. Eye of Blackhand") and visible("Loren Ravenlock"))
press("Kopf: ")
assert(not visible("3. Eye of Blackhand"))
done[slot.quest] = true
open("tier1")
assert(visible("erledigt"))

-- a client that hides or lacks values: the pages still draw
C_Item.GetItemCount, C_QuestLog = function() end, nil
for _, view in ipairs({ "path", "materials", "tier1" }) do open(view) end

C_Item.GetItemCount, C_QuestLog, UnitFactionGroup, GetRealZoneText = (unpack or table.unpack)(saved, 1, 4)
