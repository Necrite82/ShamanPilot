local _, SP = ...
local Call, L = SP.Call, SP.L

-- Totem slots as the client numbers them. The bar and the window show them
-- in the order of the shaman's own totem bar: earth, fire, water, air.
SP.Elements = {
    [1] = { name = "Fire", color = { .90, .38, .23 }, item = 5176, spell = 3599 },
    [2] = { name = "Earth", color = { .78, .57, .23 }, item = 5175, spell = 8071 },
    [3] = { name = "Water", color = { .25, .65, .88 }, item = 5177, spell = 5394 },
    [4] = { name = "Air", color = { .71, .76, .83 }, item = 5178, spell = 8512 },
}
SP.SlotOrder = { 2, 1, 3, 4 }

SP.CALL_OF_THE_ELEMENTS = 66842
SP.CALL_OF_THE_ANCESTORS = 66843
SP.TOTEMIC_RECALL = 36936
SP.TOTEMIC_CALL = 437009 -- brings the standing totems to you
SP.REINCARNATION = 20608
SP.ANKH = 17030

local byName = {}
SP.TotemSlotBySpell = {}
SP.TotemBySpell = {}
for _, entry in ipairs(SP.Spells) do
    byName[entry.name] = entry
    if entry.slot then
        for _, rank in ipairs(entry.ranks) do
            SP.TotemSlotBySpell[rank[1]] = entry.slot
            SP.TotemBySpell[rank[1]] = entry
        end
    end
end

-- How far a totem reaches, in yards. Forever changed several ranges (Stoneskin
-- reaches 30 yards), so the number comes from the spell's own description;
-- the list is only the fallback. Sentry Totem has no area.
local REACH = {
    ["Earthbind Totem"] = 10, ["Magma Totem"] = 8, ["Stoneclaw Totem"] = 8, ["Sentry Totem"] = false,
    ["Searing Totem"] = 20,
}
local reaches = {}

function SP.TotemReach(entry, spell)
    if not entry then return end
    if REACH[entry.name] == false then return nil end
    spell = spell or entry.ranks[1][1]
    if reaches[spell] == nil then
        local text = SP.Text(Call(C_Spell and C_Spell.GetSpellDescription, spell))
        local yards = text and (text:match("(%d+)%s*[Mm]eter") or text:match("(%d+)%s*[Yy]ard") or text:match("(%d+)%s*m[%s%.,]"))
        -- without a text yet the client is still loading it: ask again next time
        if text then reaches[spell] = tonumber(yards) or false end
    end
    return reaches[spell] or REACH[entry.name] or 30
end

function SP.Entry(name)
    return byName[name]
end

function SP.Knows(id)
    if not id then return false end
    local api = C_SpellBook
    if api and api.IsSpellKnown and Call(api.IsSpellKnown, id) then return true end
    return Call(IsPlayerSpell, id) == true or Call(IsSpellKnown, id) == true
end

-- The highest rank the player has. Older clients drop the lower ranks from
-- the spellbook, so a rank counts as known when any higher one is.
function SP.KnownRank(entry)
    if not entry then return end
    for index = #entry.ranks, 1, -1 do
        local id = entry.ranks[index][1]
        if SP.Knows(id) then return index, id end
    end
end

function SP.BestSpell(name)
    local index, id = SP.KnownRank(byName[name])
    return id, index
end

function SP.FirstLevel(entry)
    return entry.ranks[1][2]
end

-- all totems of one slot, cheapest level first
function SP.TotemsFor(slot)
    local list = {}
    for _, entry in ipairs(SP.Spells) do
        if entry.kind == "totem" and entry.slot == slot then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b)
        local la, lb = SP.FirstLevel(a), SP.FirstLevel(b)
        if la ~= lb then return la < lb end
        return a.name < b.name
    end)
    return list
end

-- the level the first totem of a slot can be learned
function SP.FirstTotemLevel(slot)
    local level
    for _, entry in ipairs(SP.TotemsFor(slot)) do
        if not entry.talent and (not level or SP.FirstLevel(entry) < level) then level = SP.FirstLevel(entry) end
    end
    return level
end

function SP.ByKind(kind)
    local list = {}
    for _, entry in ipairs(SP.Spells) do
        if entry.kind == kind then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b) return SP.FirstLevel(a) < SP.FirstLevel(b) end)
    return list
end

-- the name the client shows, in the player's language
function SP.DisplayName(entry)
    return SP.SpellName(entry.ranks[1][1], entry.name)
end

function SP.ElementName(slot)
    return L(SP.Elements[slot].name)
end
