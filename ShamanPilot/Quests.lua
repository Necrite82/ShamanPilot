local _, SP = ...
local Call, Number = SP.Call, SP.Number

local function hasBit(mask, bit)
    return math.floor(mask / 2 ^ (bit - 1)) % 2 == 1
end

local function fitsPlayer(chain)
    local _, _, race = Call(UnitRace, "player")
    race = Number(race)
    if race and chain.races > 0 and not hasBit(chain.races, race) then return false end
    local faction = Call(UnitFactionGroup, "player")
    if chain.faction == "A" and faction == "Horde" then return false end
    if chain.faction == "H" and faction == "Alliance" then return false end
    return true
end

local function done(id)
    local api = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    return Call(api or IsQuestFlaggedCompleted, id) == true
end

-- the totem of the element in your bags (or bank): the chain has done its job
local function holdsTotem(slot)
    local item = SP.Elements[slot] and SP.Elements[slot].item
    local count = item and (Number(Call(C_Item and C_Item.GetItemCount, item, true)) or Number(Call(GetItemCount, item, true)))
    return count ~= nil and count > 0
end

local function inLog(id)
    local api = C_QuestLog and C_QuestLog.GetLogIndexForQuestID
    local index = api and Number(Call(api, id))
    return index ~= nil and index > 0
end

-- Where the next step of a chain starts: its own giver, the chain's for the first.
local function stepGiver(chain, step)
    return step > 1 and SP.StepGivers and SP.StepGivers[chain.steps[step]] or chain.giver
end

-- One line per element: the chain that fits the player best, how far they
-- got and where the next step starts.
function SP.QuestProgress()
    local level = Number(Call(UnitLevel, "player")) or 1
    local result = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local best
        for _, chain in ipairs(SP.TotemQuests) do
            if chain.element == slot and fitsPlayer(chain) then
                local finished, current, rewarded = 0, nil, false
                for index, id in ipairs(chain.steps) do
                    if done(id) then
                        finished = index
                        if SP.TotemRewards and SP.TotemRewards[id] then rewarded = true end
                    end
                    if not current and inLog(id) then current = index end
                end
                local score = finished * 10 + (current and 5 or 0) + SP.GiverNearness(chain.giver)
                if not best or score > best.score then
                    best = { chain = chain, score = score, finished = finished, current = current, rewarded = rewarded }
                end
            end
        end
        if best then
            local chain = best.chain
            local state = "open"
            -- once the totem is yours, what is left of the chain is optional
            local optional = best.finished < #chain.steps and (best.rewarded or holdsTotem(slot))
            if best.finished == #chain.steps or optional then state = "done"
            elseif best.current or best.finished > 0 then state = "active"
            elseif level < chain.level then state = "locked" end
            local step = best.current or math.min(best.finished + 1, #chain.steps)
            result[#result + 1] = {
                slot = slot, level = chain.level, state = state, giver = stepGiver(chain, step),
                step = step, steps = #chain.steps, quest = chain.steps[1], next = chain.steps[step],
                optional = optional or nil,
            }
        end
    end
    return result
end

local function progress(chain)
    local finished, current = 0, nil
    for index, id in ipairs(chain.steps) do
        if done(id) then finished = index end
        if not current and inLog(id) then current = index end
    end
    return finished, current
end

-- The other shaman quests: one line per chain that fits the player.
function SP.ClassQuests()
    local level = Number(Call(UnitLevel, "player")) or 1
    local result = {}
    for _, chain in ipairs(SP.ClassQuestChains or {}) do
        if fitsPlayer(chain) then
            local finished, current = progress(chain)
            local steps = #chain.steps
            local step = current or math.min(finished + 1, steps)
            result[#result + 1] = {
                id = chain.steps[1], title = chain.title, level = chain.level, giver = stepGiver(chain, step), steps = steps,
                step = step, done = finished == steps, inLog = current ~= nil, locked = level < chain.level,
                next = chain.steps[step],
            }
        end
    end
    return result
end

-- Quest givers without a map spot carry the server's world position. The
-- client turns that into a spot on the continent, then on the zone below it.
local spots = {}

function SP.GiverSpot(giver)
    if type(giver) ~= "table" then return end
    if giver.map then return giver end
    if spots[giver] ~= nil then return spots[giver] or nil end
    spots[giver] = false
    local world = giver.world
    local api = C_Map
    if not (world and api and api.GetMapPosFromWorldPos and CreateVector2D) then return end
    local where = CreateVector2D(world[2], world[3])
    local ok, map, position = pcall(api.GetMapPosFromWorldPos, world[1], where)
    if not ok or not map or not position then return end
    local x, y = position:GetXY()
    local zone = api.GetMapInfoAtPosition and Call(api.GetMapInfoAtPosition, map, x, y)
    if type(zone) == "table" and zone.mapID and zone.mapID ~= map then
        local found, inner, place = pcall(api.GetMapPosFromWorldPos, world[1], where, zone.mapID)
        if found and inner and place then
            map = inner
            x, y = place:GetXY()
        end
    end
    if not (Number(x) and Number(y)) then return end
    spots[giver] = { map = map, x = x, y = y }
    return spots[giver]
end

local function continentOf(map)
    for _ = 1, 6 do
        local info = map and Call(C_Map and C_Map.GetMapInfo, map)
        if type(info) ~= "table" then return end
        if info.mapType == 2 or not info.parentMapID or info.parentMapID == 0 then return map end
        map = info.parentMapID
    end
end

-- how close a chain's quest giver is to the player: same zone, same continent
function SP.GiverNearness(giver)
    local spot = SP.GiverSpot(giver)
    if not spot then return 0 end
    local here = Number(Call(C_Map and C_Map.GetBestMapForUnit, "player"))
    if not here then return 0 end
    if here == spot.map then return 2 end
    local mine = continentOf(here)
    return mine and mine == continentOf(spot.map) and 1 or 0
end

function SP.QuestTitle(id)
    local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
    return SP.Text(Call(api, id))
end
