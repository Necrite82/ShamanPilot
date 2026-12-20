local _, SP = ...
local Call, L = SP.Call, SP.L

-- Totem sets that change by themselves: one for dungeons, one for raids, one
-- for a certain instance, and the enemy set when you target a boss. Only out
-- of combat, and only where you asked for it. Outside, your old set returns.
local later = false
local bossSet = false
local tried = {}

local function store()
    SP.db.autoSets = type(SP.db.autoSets) == "table" and SP.db.autoSets or {}
    SP.db.autoSets.map = type(SP.db.autoSets.map) == "table" and SP.db.autoSets.map or {}
    return SP.db.autoSets
end

-- key: "dungeon", "raid" or the map number of an instance
function SP.AutoSet(key)
    local auto = store()
    local set = type(key) == "number" and auto.map[key] or auto[key]
    return set and SP.SetEntry(set) and set or nil
end

-- the next choice for a settings button: no change, then every set
function SP.NextAutoSet(key)
    local choices, index = { false }, 1
    for _, entry in ipairs(SP.Sets) do
        if entry[1] ~= "scan" then choices[#choices + 1] = entry[1] end
    end
    local current = SP.AutoSet(key) or false
    for i, value in ipairs(choices) do if value == current then index = i end end
    local value = choices[index % #choices + 1] or nil
    local auto = store()
    if type(key) == "number" then auto.map[key] = value else auto[key] = value end
    SP.db.autoPlace = nil
    SP.CheckPlace(true)
end

function SP.AutoSetName(key)
    local set = SP.AutoSet(key)
    return set and SP.SetName(SP.SetEntry(set)) or L("no change")
end

local function use(set, reason)
    if set == SP.ActiveSet() then return end
    SP.db.activeSet = set
    SP.SettingsChanged()
    SP.Print(string.format(L("%s: set \"%s\"."), reason, SP.SetName(SP.SetEntry(set))))
end

-- entering or leaving an instance
function SP.CheckPlace(changed)
    if SP.InCombat() then later = true return end
    later = false
    local name, kind, _, _, _, _, _, map = Call(GetInstanceInfo)
    if kind ~= "party" and kind ~= "raid" then
        if SP.db.autoPlace then
            local back = SP.db.autoBack
            SP.db.autoPlace, SP.db.autoBack = nil, nil
            if back and SP.SetEntry(back) then use(back, L("Back outside")) end
        end
        return
    end
    if SP.db.autoPlace == map then return end
    local wanted = map and SP.AutoSet(map) or SP.AutoSet(kind == "raid" and "raid" or "dungeon")
    if not wanted then
        -- switched off while you are in there: your own set returns right away
        local back = changed and SP.db.autoBack
        if changed then SP.db.autoBack = nil end
        if back and SP.SetEntry(back) then use(back, name or L("Dungeons")) end
        return
    end
    SP.db.autoBack = SP.db.autoBack or SP.ActiveSet()
    SP.db.autoPlace = map
    use(wanted, name or L("Dungeons"))
end

local bosses

function SP.IsBoss(npc)
    if not bosses then
        bosses = {}
        for _, dungeon in ipairs(SP.Dungeons) do
            for _, boss in ipairs(dungeon.bosses) do
                if boss.npc then bosses[boss.npc] = true end
            end
        end
    end
    return bosses[npc] == true
end

-- a boss in your target: the enemy set, until the fight is over
function SP.CheckBoss()
    if not SP.db.autoBoss or SP.InCombat() or Call(UnitCanAttack, "player", "target") ~= true then return end
    local npc = SP.NpcID("target")
    if not npc or not SP.IsBoss(npc) or tried[npc] then return end
    local advice = SP.EnemyAdvice(npc)
    local any = false
    for _, line in ipairs(advice and advice.lines or {}) do any = any or line.used end
    if not any then return end
    tried[npc] = true
    if SP.ApplyEnemySet(npc, SP.Text(Call(UnitName, "target"))) then bossSet = true end
end

function SP.AutoAfterCombat()
    if later then SP.CheckPlace() end
    if not bossSet then return end
    C_Timer.After(3, function()
        if not bossSet or SP.InCombat() then return end
        bossSet = false
        wipe(tried)
        local base = SP.db.scanBase
        if SP.ActiveSet() == "scan" and base and SP.SetEntry(base) then use(base, L("After the boss")) end
    end)
end
