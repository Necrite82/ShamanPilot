local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- main hand and off hand: has imbue, seconds left, charges
function SP.WeaponImbues()
    local result = {}
    local api = C_Item and C_Item.GetWeaponEnchantInfo
    if api and Enum and Enum.WeaponSlot then
        for key, slot in pairs({ main = Enum.WeaponSlot.MainHand, off = Enum.WeaponSlot.OffHand }) do
            local list = slot and Call(api, slot)
            if type(list) ~= "table" then
                result.hidden = result.hidden or key == "main"
            else
                for _, info in pairs(list) do
                    if type(info) == "table" and SP.Read(info.hasEnchant) then
                        local left = Number(info.timeLeft)
                        result[key] = { left = left and left / 1000, charges = Number(info.charges) }
                    end
                end
            end
        end
        return result
    end
    local main, mainLeft, mainCharges, _, off, offLeft, offCharges = Call(GetWeaponEnchantInfo)
    if main then result.main = { left = Number(mainLeft) and mainLeft / 1000, charges = Number(mainCharges) } end
    if off then result.off = { left = Number(offLeft) and offLeft / 1000, charges = Number(offCharges) } end
    return result
end

function SP.HasOffHandWeapon()
    local link = Call(GetInventoryItemLink, "player", 17)
    if not link then return false end
    local equip = select(9, Call(C_Item and C_Item.GetItemInfo or GetItemInfo, link))
    return equip == "INVTYPE_WEAPON" or equip == "INVTYPE_WEAPONOFFHAND"
end

-- In a fight the client may hide your buffs. Then the shield is counted here:
-- full when cast, and every hit you take burns a charge, at most one in 3.5 s.
local CHARGES, PAUSE = 3, 3.5
local own

local function hiddenAura(id)
    return Call(C_Secrets and C_Secrets.ShouldSpellAuraBeSecret, id) == true
end

function SP.ShieldCast(id)
    if not id then return end
    for _, entry in ipairs(SP.ShieldList()) do
        for _, rank in ipairs(entry.ranks) do
            if rank[1] == id then
                own = { entry = entry, id = id, charges = SP.db.shieldCharges or CHARGES, ends = SP.Now() + 600, hit = 0 }
            end
        end
    end
end

function SP.ShieldHit()
    if not own or not hiddenAura(own.id) or SP.Now() - own.hit < PAUSE then return end
    own.hit = SP.Now()
    own.charges = own.charges - 1
    if own.charges <= 0 then own = nil end
end

-- the shield that is up: name, icon, charges, seconds left
function SP.ShieldState()
    local api = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not api then return end
    local hidden = false
    for _, entry in ipairs(SP.ShieldList()) do
        for _, rank in ipairs(entry.ranks) do
            local id = rank[1]
            if SP.Knows(id) and hiddenAura(id) then
                hidden = true
            else
                local aura = Call(api, id)
                if type(aura) == "table" then
                    local expires = Number(aura.expirationTime)
                    expires = expires and expires > 0 and expires or nil
                    local charges = Number(aura.applications)
                    if not charges or charges == 0 then charges = Number(aura.charges) end
                    if charges == 0 then charges = nil end
                    if charges and charges > (SP.db.shieldCharges or CHARGES) then SP.db.shieldCharges = charges end
                    if not own or own.id ~= id then own = { entry = entry, id = id, hit = 0 } end
                    own.charges, own.ends = charges or CHARGES, expires or SP.Now() + 600
                    return {
                        name = SP.DisplayName(entry), icon = SP.SpellIcon(id), charges = charges,
                        left = expires and math.max(0, expires - SP.Now()) or nil,
                    }
                end
            end
        end
    end
    if not hidden then own = nil return end
    if own and own.ends > SP.Now() then
        return { name = SP.DisplayName(own.entry), icon = SP.SpellIcon(own.id), charges = own.charges, left = own.ends - SP.Now(), counted = true }
    end
end

function SP.AnkhState()
    local count = Number(Call(C_Item and C_Item.GetItemCount, SP.ANKH)) or Number(Call(GetItemCount, SP.ANKH))
    local known = SP.Knows(SP.REINCARNATION)
    local left
    local info = Call(C_Spell and C_Spell.GetSpellCooldown, SP.REINCARNATION)
    if type(info) == "table" then
        local start, duration = Number(info.startTime), Number(info.duration)
        if start and duration and duration > 2 then left = math.max(0, start + duration - SP.Now()) end
    end
    return { count = count, known = known, left = left }
end

-- Water Breathing takes Shiny Fish Scales, Water Walking takes Fish Oil
SP.Reagents = { { item = 17057, spell = 131, entry = "Water Breathing" }, { item = 17058, spell = 546, entry = "Water Walking" } }
local WATER_WALKING = 546

-- Water Breathing and Water Walking on you. Out of combat the client tells
-- how long they last; in a fight it may hide the buff, then the time runs
-- from the cast, with the length learned before or read from the spell.
local buffs = {}
local tileClick

function SP.NoteBuffClick(spell)
    tileClick = { spell = spell, time = SP.Now() }
end

-- A cast from the tile goes on you. Any other only when no friendly target
-- other than you could have taken it.
local function onYou(id)
    if tileClick and tileClick.spell == id and SP.Now() - tileClick.time < 1.5 then return true end
    if Call(UnitExists, "target") ~= true or Call(UnitIsUnit, "target", "player") == true then return true end
    return Call(UnitIsFriend, "player", "target") == false
end

function SP.BuffCast(id)
    if not id then return end
    for _, reagent in ipairs(SP.Reagents) do
        if reagent.spell == id and onYou(id) then
            local known = type(SP.db.buffDurations) == "table" and SP.db.buffDurations[id]
            buffs[id] = { ends = SP.Now() + (known or SP.TotemLasts(id, 600)) }
        end
    end
end

-- any damage ends Water Walking; while the buff is hidden, a hit ends the own clock
function SP.BuffHit()
    if hiddenAura(WATER_WALKING) then buffs[WATER_WALKING] = nil end
end

-- is the buff up, and how many seconds are left (nil if the client does not say)
function SP.BuffLeft(id)
    local api = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    local own = buffs[id]
    if api and not hiddenAura(id) then
        local aura = Call(api, id)
        if type(aura) ~= "table" then
            buffs[id] = nil
            return false
        end
        local expires, duration = Number(aura.expirationTime), Number(aura.duration)
        if duration and duration > 0 then
            SP.db.buffDurations = type(SP.db.buffDurations) == "table" and SP.db.buffDurations or {}
            SP.db.buffDurations[id] = duration
        end
        if expires and expires > 0 then
            buffs[id] = { ends = expires }
            return true, math.max(0, expires - SP.Now())
        end
        return true, own and own.ends > SP.Now() and own.ends - SP.Now() or nil
    end
    if own and own.ends > SP.Now() then return true, own.ends - SP.Now() end
    buffs[id] = nil
    return false
end

function SP.ReagentState()
    local list = {}
    for _, reagent in ipairs(SP.Reagents) do
        local count = Number(Call(C_Item and C_Item.GetItemCount, reagent.item)) or Number(Call(GetItemCount, reagent.item)) or 0
        local active, left = SP.BuffLeft(reagent.spell)
        list[#list + 1] = {
            item = reagent.item, spell = reagent.spell, count = count, known = SP.Knows(reagent.spell),
            active = active, buffLeft = left,
            level = SP.Entry(reagent.entry) and SP.FirstLevel(SP.Entry(reagent.entry)) or 1,
            name = SP.Text(Call(C_Item and C_Item.GetItemNameByID, reagent.item)) or SP.SpellName(reagent.spell, tostring(reagent.item)),
            icon = Call(C_Item and C_Item.GetItemIconByID, reagent.item),
        }
    end
    return list
end

-- only the reagents of spells the player has
function SP.KnownReagents()
    local list = {}
    for _, reagent in ipairs(SP.ReagentState()) do
        if reagent.known then list[#list + 1] = reagent end
    end
    return list
end

-- Ankh and reagents in one list, with how they stand: ok, low or gone
local LOW = { [17030] = 3, [17057] = 5, [17058] = 5 }

function SP.Stock()
    local list = {}
    local ankh = SP.AnkhState()
    if ankh.known then
        list[1] = {
            item = SP.ANKH, spell = SP.REINCARNATION, name = L("Ankh"), count = ankh.count or 0, left = ankh.left,
            icon = Call(C_Item and C_Item.GetItemIconByID, SP.ANKH),
        }
    end
    for _, reagent in ipairs(SP.KnownReagents()) do list[#list + 1] = reagent end
    for _, item in ipairs(list) do
        item.level = item.count == 0 and "gone" or item.count < LOW[item.item] and "low" or "ok"
    end
    return list
end

-- At a vendor that sells them: a reminder when you are running low.

function SP.CheckMerchant()
    if not SP.db.vendorReminder then return end
    local sells = {}
    for index = 1, Number(Call(GetMerchantNumItems)) or 0 do
        local id = Number(Call(GetMerchantItemID, index))
        if id then sells[id] = true end
    end
    for _, item in ipairs(SP.Stock()) do
        if sells[item.item] and item.level ~= "ok" then
            local text = string.format(L("Only %d left: %s. This vendor sells it."), item.count, item.name)
            SP.Print(text)
            if SP.db.bigWarnings then
                SP.Notice("item" .. item.item, {
                    level = item.level, icon = item.icon, sub = L("This vendor sells it."),
                    title = string.format(L("%s: only %d left"), item.name, item.count),
                })
            elseif UIErrorsFrame then
                UIErrorsFrame:AddMessage(text, .5, .8, 1)
            end
        end
    end
end

function SP.ChosenImbue()
    local name = SP.db.imbue
    local id = name and SP.BestSpell(name)
    if id then return SP.Entry(name), id end
    local best
    for _, entry in ipairs(SP.ByKind("imbue")) do
        local _, known = SP.KnownRank(entry)
        if known then best = { entry, known } end
    end
    if best then return best[1], best[2] end
end

function SP.ImbueLine(info)
    if not info then return L("no imbue"), true end
    if info.charges and info.charges > 0 and not info.left then return string.format(L("%d charges"), info.charges) end
    return SP.Duration(info.left), info.left ~= nil and info.left < 60
end
