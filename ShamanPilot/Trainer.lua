local _, SP = ...
local Call, Number = SP.Call, SP.Number

local function key(name, rank)
    return (name or "") .. "|" .. (rank or "")
end

-- The trainer window only lists names, ranks and prices, so the prices are
-- kept by name and rank text and matched to the spell data later.
function SP.RecordTrainer()
    local count = Number(Call(GetNumTrainerServices))
    if not count or count == 0 then return end
    -- the second value is "available" or "used": prices stored under it can never be found
    for old in pairs(SP.db.costs) do
        if old:find("|available$") or old:find("|unavailable$") or old:find("|used$") then SP.db.costs[old] = nil end
    end
    for index = 1, count do
        local name, _, _, _, rank = Call(GetTrainerServiceInfo, index)
        local cost = Number(Call(GetTrainerServiceCost, index))
        if name and cost then SP.db.costs[key(name, rank)] = cost end
    end
end

local function cost(id)
    return SP.db.costs[key(SP.SpellName(id), SP.SpellRankText(id))]
end

-- Ranks the player could learn now and over the next few levels. A rank is
-- open when the one before it is known; the first rank of a talent spell
-- only once the talent is there.
function SP.TrainerList(ahead)
    local level = Number(Call(UnitLevel, "player")) or 1
    local now, soon = {}, {}
    for _, entry in ipairs(SP.Spells) do
        local known = SP.KnownRank(entry) or 0
        local index = known + 1
        local rank = entry.ranks[index]
        if rank and not (entry.talent and known == 0) then
            local line = { entry = entry, id = rank[1], rank = index, level = rank[2], cost = cost(rank[1]) }
            if rank[2] <= level then
                now[#now + 1] = line
            elseif rank[2] <= level + (ahead or 4) then
                soon[#soon + 1] = line
            end
        end
    end
    local function order(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.entry.name < b.entry.name
    end
    table.sort(now, order)
    table.sort(soon, order)
    local total, missing = 0, false
    for _, line in ipairs(now) do
        if line.cost then total = total + line.cost else missing = true end
    end
    return now, soon, total, missing
end
