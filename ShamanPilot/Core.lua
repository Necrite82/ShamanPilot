local addon, SP = ...
local Call, L = SP.Call, SP.L

local events = CreateFrame("Frame")
local active = false
local queued = false

local watched = {
    "PLAYER_TOTEM_UPDATE", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP",
    "UNIT_SPELLCAST_SUCCEEDED", "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_LOG_UPDATE",
    "TRAINER_SHOW", "TRAINER_UPDATE", "PLAYER_ENTERING_WORLD", "UPDATE_MULTI_CAST_ACTIONBAR",
    "PLAYER_LEAVING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "UNIT_FACTION", "MERCHANT_SHOW",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "PLAYER_SWING", "PLAYER_LEAVE_COMBAT", "PLAYER_EQUIPMENT_CHANGED",
    "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
}

-- Parts in files of their own. A client that only reloaded after an update
-- has not read new files yet, so they may be missing until the next start.
local function part(name, ...)
    if SP[name] then return SP[name](...) end
end

local function later()
    if queued then return end
    queued = true
    C_Timer.After(.2, function()
        queued = false
        SP.UpdateBarActions()
        SP.UpdateCompactActions()
        SP.UpdateWeaponActions()
        SP.RefreshTalentBar()
        SP.RefreshSetLabel()
        SP.RenderWindow()
    end)
end

-- called by the window whenever a setting or a totem choice changes
function SP.SettingsChanged()
    if SP.InCombat() then SP.Print(L("Changes apply after combat.")) end
    SP.UpdateBarActions()
    SP.UpdateCompactActions()
    SP.UpdateWeaponActions()
    SP.RememberSetForSpec()
    SP.RefreshTalentBar()
    SP.RefreshScan()
    part("PlaceRadar")
    part("PlaceSwing")
    part("PlaceProcs")
    SP.RefreshSetLabel()
    SP.RefreshBar()
    SP.RenderWindow()
end

local function slash(message)
    message = strtrim and strtrim((message or ""):lower()) or (message or ""):lower()
    if message == "bar" then
        SP.db.showBar = not SP.db.showBar
        SP.SettingsChanged()
    elseif message == "lock" then
        SP.db.lockBar = not SP.db.lockBar
        SP.SettingsChanged()
    elseif message == "settings" or message == "einstellungen" or message == "options" then
        SP.OpenWindow("settings")
    elseif message == "sets" or message == "tier" then
        SP.OpenWindow("sets")
    elseif message == "debug" then
        SP.TotemDebug()
        SP.ScanDebug()
        part("SwingDebug")
        part("ProcDebug")
    elseif message == "help" then
        SP.Print(L("Commands: /shamanpilot (window), /shamanpilot bar, /shamanpilot lock, /shamanpilot settings"))
    else
        SP.ToggleWindow()
    end
end

local function initialize()
    local _, class = Call(UnitClass, "player")
    if class ~= "SHAMAN" then return end
    active = true
    SP.version = Call(C_AddOns and C_AddOns.GetAddOnMetadata, addon, "Version") or "?"
    ShamanPilotDB = type(ShamanPilotDB) == "table" and ShamanPilotDB or {}
    SP.db = ShamanPilotDB
    SP.db.sets = type(SP.db.sets) == "table" and SP.db.sets or {}
    SP.db.costs = type(SP.db.costs) == "table" and SP.db.costs or {}
    SP.db.customSets = type(SP.db.customSets) == "table" and SP.db.customSets or {}
    SP.db.setBySpec = type(SP.db.setBySpec) == "table" and SP.db.setBySpec or {}
    SP.RebuildSets()
    SP.db.totemDurations = type(SP.db.totemDurations) == "table" and SP.db.totemDurations or {}
    for _, key in ipairs({ "showBar", "warnDestroyed", "warnTotemItem", "warnImbue", "barWeapons", "barAnkh", "barReagents", "minimap", "warnRange", "compactBar", "talentBar", "barTotems", "weaponBar", "enemyScan", "soundAlerts", "flashAlerts", "specSets", "vendorReminder", "hideBlizzardTotems", "barMove", "bigWarnings", "warnShield", "warnReagents", "warnExpire", "pulse", "pulseFlash", "groupRange", "radar", "milestones", "maelstrom", "maelstromBlink", "procs", "swing", "swingBolt", "swingSpells" }) do
        if type(SP.db[key]) ~= "boolean" then SP.db[key] = true end
    end
    SP.db.lockBar = SP.db.lockBar == true
    SP.FindCalls()
    SP.db.balanceCard = SP.db.balanceCard or "long"
    SP.CreateBar()
    SP.CreateCompactBar()
    SP.CreateWeaponBar()
    SP.CreateTalentBar()
    SP.CreateScanHint()
    SP.CreateNotices()
    part("CreateRadar")
    part("CreateBalance")
    part("CreateSwing")
    part("CreateProcs")
    part("HookMaxDps")
    SP.CreateWindow()
    SP.RefreshSetLabel()
    for _, event in ipairs(watched) do pcall(events.RegisterEvent, events, event) end
    pcall(events.RegisterUnitEvent, events, "UNIT_COMBAT", "player")
    SLASH_SHAMANPILOT1 = "/shamanpilot"
    SLASH_SHAMANPILOT2 = "/spilot"
    SlashCmdList.SHAMANPILOT = slash
end

-- the addon compartment entry next to the minimap
-- the addon compartment entry next to the minimap: left click opens the
-- window, right click the same menu as the minimap button
function ShamanPilot_Toggle(_, mouse)
    if not active then SP.Print(L("Only for shamans.")) return end
    if mouse == "RightButton" then SP.MinimapMenu(UIParent) else SP.ToggleWindow() end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, unit, ...)
    if event == "PLAYER_LOGIN" then initialize() return end
    if not active then return end
    if event == "PLAYER_TOTEM_UPDATE" then
        SP.WarnBar(SP.TotemChanged(unit))
        SP.RefreshBar()
        SP.RefreshCompact()
        return
    end
    if event == "PLAYER_LEAVING_WORLD" then SP.leaving = true return end
    if event == "UNIT_FACTION" and unit ~= "target" then return end
    if event == "PLAYER_SWING" then part("RecordSwing", unit, ...) return end
    if event == "PLAYER_LEAVE_COMBAT" or event == "PLAYER_EQUIPMENT_CHANGED" then
        if event == "PLAYER_LEAVE_COMBAT" or unit == nil or unit == 16 then part("ResetSwing") end
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, spell = ...
        if unit == "player" then
            spell = SP.Read(spell) or SP.RecentClick()
            if SP.Read(spell) == SP.TOTEMIC_RECALL then SP.NoteRecall() end
            SP.TotemCast(spell)
            SP.ShieldCast(SP.Read(spell))
            SP.BuffCast(SP.Read(spell))
            part("ShockCast", spell)
            part("ProcCast", spell)
            part("BillCast", spell)
        end
        return
    end
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_REGEN_DISABLED" or (event == "UNIT_FACTION" and unit == "target") then
        if event == "PLAYER_REGEN_DISABLED" then
            SP.StopDrag()
            part("BalanceStart")
        end
        if event == "PLAYER_TARGET_CHANGED" then part("CheckBoss") end
        SP.RefreshScan()
        if event == "PLAYER_TARGET_CHANGED" then SP.RenderWindow() end
        return
    end
    if event == "UNIT_COMBAT" then
        -- a hit on you that did damage burns a shield charge
        if unit == "player" and SP.Read((...)) == "WOUND" then
            SP.ShieldHit()
            SP.BuffHit()
        end
        return
    end
    if event == "BAG_UPDATE_DELAYED" then SP.WatchReagents() end
    if event == "MERCHANT_SHOW" then SP.CheckMerchant() return end
    if event == "ACTIVE_TALENT_GROUP_CHANGED" or (event == "PLAYER_SPECIALIZATION_CHANGED" and (unit == nil or unit == "player")) then
        C_Timer.After(.5, SP.SpecChanged)
    end
    if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
        SP.RecordTrainer()
    end
    if event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(2, function() SP.leaving = nil end)
        SP.ResetTotems()
        part("ResetSwing")
        C_Timer.After(1, function() part("CheckPlace") end)
    end
    if event == "PLAYER_REGEN_ENABLED" then
        part("BalanceEnd")
        part("AutoAfterCombat")
        SP.RefreshScan()
        -- the real times of the totems can be read again
        for slot = 1, 4 do SP.TotemState(slot) end
    end
    if event == "PLAYER_REGEN_ENABLED" and not SP.ActionsPending() and not SP.CompactPending() and not SP.WeaponPending() then
        SP.RefreshBar()
        return
    end
    later()
end)
