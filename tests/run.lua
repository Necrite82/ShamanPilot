-- Simulated client: load the real TOC and run the public entry points.
local root = (arg and arg[1]) or "."
local frames, methods = {}, {}
local function noop() end
local meta = { __index = function(_, key) return methods[key] or (key:match("^[A-Z]") and noop or nil) end }

function CreateFrame(kind, name, parent, template)
    local frame = setmetatable({ kind = kind, parent = parent, scripts = {}, shown = true, attributes = {}, template = template, hooks = {} }, meta)
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
function methods:CreateFontString() local text = CreateFrame("FontString", nil, self) text.object = "FontString" return text end
function methods:CreateTexture() return CreateFrame("Texture", nil, self) end
function methods:HasScript(event) return event ~= "OnClick" or self.kind == "Button" or self.kind == "CheckButton" end
function methods:SetScript(event, fn)
    if not self:HasScript(event) then error(self.kind .. " has no " .. event .. " script") end
    self.scripts[event] = fn
    -- like the client: a new script replaces a secure wrap set before it
    if self.wrapped then self.wrapped[event] = nil end
end
-- like the client: every hook runs, in the order they were added
function methods:HookScript(event, fn)
    local before = self.hooks[event]
    self.hooks[event] = before and function(...) before(...) fn(...) end or fn
end
function methods:GetFrameRef(name) return self.refs and self.refs[name] end
function methods:SetText(text) self.text = text end
function methods:GetText() return self.text end
function methods:SetTextColor(r, g, b) self.color = { r, g, b } end
function methods:GetStringWidth() return #(self.text or "") * 6 end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:GetWidth() return self.width or 680 end
function methods:GetHeight() return self.height or 20 end
function methods:SetShown(on) self.shown = on and true or false end
function methods:Show() self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() self.shown = false end
function methods:IsShown() return self.shown end
function methods:SetAttribute(key, value)
    self.attributes[key] = value
    if self.hooks.OnAttributeChanged then self.hooks.OnAttributeChanged(self, key, value) end
end
function methods:GetAttribute(key) return self.attributes[key] end
function methods:SetPoint(...) self.anchor = { ... } end
function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function methods:SetChecked(on) self.checked = on end
function methods:GetChecked() return self.checked end
function methods:GetID() return self.id end
function methods:SetScale(value) self.scale = value end
function methods:GetScale() return self.scale or 1 end
function methods:SetDesaturated(on) self.desaturated = on end
function methods:SetTexture(file) self.file = file end
function methods:CalculateAction() return 132 + self.id end
function methods:RegisterEvent(event) self.events = self.events or {} self.events[event] = true end

UIParent = CreateFrame("Frame")
Minimap = CreateFrame("Frame")
UISpecialFrames = {}
SlashCmdList = {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
GameTooltip = CreateFrame("Frame")
function GameTooltip_SetDefaultAnchor(tip) tip.corner = true end
function methods:SetOwner(owner) self.owner = owner self.corner = nil end
GameTooltip_Hide = noop
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) printed = text end }
UIErrorsFrame = { AddMessage = function(_, text) errorText = text end }
function tinsert(list, value) table.insert(list, value) end
function wipe(list) for key in pairs(list) do list[key] = nil end return list end
function strtrim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
function GetLocale() return "deDE" end
function IsShiftKeyDown() return shiftDown end
local sounds = 0
function PlaySound() sounds = sounds + 1 end
local specGroupNow = 1
C_SpecializationInfo = { GetActiveSpecGroup = function() return specGroupNow end }
local merchant = {}
function GetMerchantNumItems() return #merchant end
function GetMerchantItemID(index) return merchant[index] end
local targetGUID
function UnitGUID(unit) if unit == "target" then return targetGUID end end
function UnitCanAttack() return targetGUID ~= nil end
function UnitName(unit) if unit == "target" and targetGUID then return "Mutanus" end end
function GetRealZoneText(map) return "Zone" .. map end
function SecureHandlerSetFrameRef(frame, name, ref) frame.refs = frame.refs or {} frame.refs[name] = ref end
function SecureHandlerWrapScript(frame, script, header, pre) frame.wrapped = frame.wrapped or {} frame.wrapped[script] = { header = header, pre = pre } end
local px, py = 100, 200
function UnitPosition() return py, px, 0, 1 end

local now, level, combat = 1000, 24, false
local known, completed, inlog, totems, bags = {}, {}, {}, {}, { [5175] = 1, [5176] = 1, [5177] = 0, [5178] = 1, [17030] = 3 }
local trainer = {}
function GetTime() return now end
function UnitClass() return "Schamane", "SHAMAN" end
function UnitLevel() return level end
function UnitRace() return "Orc", "Orc", 2 end
function UnitFactionGroup() return "Horde" end
function InCombatLockdown() return combat end
C_Timer = { After = function(_, fn) fn() end }
C_AddOns = { GetAddOnMetadata = function() return "1.0.0" end }
C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end }
C_Spell = {
    GetSpellName = function(id) return "Spell" .. id end,
    GetSpellTexture = function() return 1 end,
    GetSpellSubtext = function(id) return "Rang" .. id end,
    GetSpellDescription = function(id) if id == 8071 then return "Gruppenmitglieder innerhalb von 30 Metern" end end,
    GetSpellCooldown = function() return { startTime = now - 10, duration = 3600 } end,
}
C_Item = { GetItemCount = function(id) return bags[id] or 0 end }
local shieldAura, aurasHidden = { id = 905, applications = 3, left = 400 }, false
local buffAuras = {}
C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
    if aurasHidden then return nil end
    if shieldAura and id == shieldAura.id then return { applications = shieldAura.applications, expirationTime = now + shieldAura.left } end
    local buff = buffAuras[id]
    if buff then return { expirationTime = now + buff.left, duration = buff.duration } end
end }
C_Secrets = { ShouldSpellAuraBeSecret = function() return aurasHidden end }
local imbueLeft = 600000
function GetWeaponEnchantInfo() if imbueLeft then return true, imbueLeft, 0, 5, false end return false end
function GetInventoryItemLink(_, slot) if slot == 16 then return "weapon" end end
local resting = false
function IsResting() return resting end
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
    GetLogIndexForQuestID = function(id) return inlog[id] end,
    GetTitleForQuestID = function(id) return "Quest" .. id end,
}
C_Map = { GetMapInfo = function(id) return { name = "Map" .. id } end, SetUserWaypoint = function(point) waypoint = point end }
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
function GetTotemInfo(slot)
    local t = totems[slot]
    if not t then return false, "", 0, 0, 0 end
    return true, t.name, t.start, t.duration, 1
end
function SetMultiCastSpell(action, id) multicast = multicast or {} multicast[action] = id end
function GetNumTrainerServices() return #trainer end
function GetTrainerServiceInfo(i) return trainer[i][1], "available", nil, 1, trainer[i][2] end -- as in Blizzard_TrainerUI
function GetTrainerServiceCost(i) return trainer[i][3] end
-- a page per call, and one more call than the game has today; the id is the page's offset plus the totem slot
TOTEM_MULTI_CAST_SUMMON_SPELLS = { 66842, 66843, 66844, 999004 }
for i = 1, 16 do local b = CreateFrame("Button", "MultiCastActionButton" .. i) b.id = math.floor((i - 1) / 4) * 4 + ({ 2, 1, 3, 4 })[(i - 1) % 4 + 1] end
MultiCastActionBarFrame = CreateFrame("Frame", nil, UIParent)
function methods:SetParent(parent) self.parent = parent end
function methods:GetParent() return self.parent end
-- animations: only the calls the client really has
local function strict(allowed)
    local object = {}
    return setmetatable(object, { __index = function(_, key)
        if allowed[key] then return allowed[key] end
        error("no such animation method: " .. tostring(key), 2)
    end })
end
function methods:CreateAnimationGroup()
    local group
    group = strict({
        CreateAnimation = function() return strict({ SetFromAlpha = noop, SetToAlpha = noop, SetDuration = noop }) end,
        SetLooping = noop, SetScript = noop, Stop = noop, Play = function() group.played = true end,
    })
    return group
end
function methods:SetBlendMode() end
function methods:CreateMaskTexture() return CreateFrame("MaskTexture", nil, self) end
function methods:IsMouseOver() return false end
function methods:GetStringHeight() return 14 end
function methods:IsVisible() return self.shown ~= false and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) end

function hooksecurefunc(target, name, after)
    if type(target) == "string" then target, name, after = _G, target, name end
    local before = target[name]
    target[name] = function(...)
        local a, b, c, d = before(...)
        after(...)
        return a, b, c, d
    end
end

-- MaxDps, the rotation helper: it forgets every button, looks at the bars
-- and then lights up the next spell
MaxDps = { Spells = {}, rotationEnabled = true, fetches = 0 }
function MaxDps:AddButton(id, button)
    self.Spells[id] = self.Spells[id] or {}
    table.insert(self.Spells[id], button)
end
function MaxDps:FetchBlizzard() end
function MaxDps:Fetch() self.Spells = {} self:FetchBlizzard() end
function MaxDps:ButtonFetch() self.fetches = self.fetches + 1 self:Fetch() end

local SP = {}
local function load(file)
    local chunk = assert(loadfile(root .. "/ShamanPilot/" .. file:gsub("\\", "/")))
    chunk("ShamanPilot", SP)
end
local toc = assert(io.open(root .. "/ShamanPilot/ShamanPilot.toc"))
for line in toc:lines() do
    line = line:gsub("\r", "")
    if line ~= "" and not line:match("^#") then load(line) end
end
toc:close()

local failures = 0
local function check(cond, text)
    if not cond then failures = failures + 1 print("FAIL " .. text) end
end

-- data sanity
check(#SP.Spells > 40, "spell data loaded")
local totemCount = 0
for _, entry in ipairs(SP.Spells) do
    if entry.kind == "totem" then totemCount = totemCount + 1 check(entry.slot and entry.slot >= 1 and entry.slot <= 4, entry.name .. " has a slot") end
    for index = 2, #entry.ranks do check(entry.ranks[index][2] >= entry.ranks[index - 1][2], entry.name .. " ranks ordered") end
end
check(totemCount >= 20, "totems found")
check(#SP.TotemQuests >= 8, "totem quests loaded")

-- level 24 orc: earth and fire quests done, water started
local function learn(name, upto)
    local entry = SP.Entry(name)
    for _, rank in ipairs(entry.ranks) do if rank[2] <= upto then known[rank[1]] = true end end
end
for _, name in ipairs({ "Stoneskin Totem", "Searing Totem", "Healing Stream Totem", "Earthbind Totem", "Stoneclaw Totem",
    "Rockbiter Weapon", "Flametongue Weapon", "Lightning Shield", "Lightning Bolt", "Healing Wave", "Earth Shock",
    "Strength of Earth Totem", "Frost Resistance Totem", "Call of the Elements", "Totemic Recall" }) do learn(name, 22) end
for _, id in ipairs({ 1516, 1517, 1518, 2984, 1524, 1525, 1526, 1527, 2986 }) do completed[id] = true end
inlog[1530] = 4

PLAYER_LOGIN = true
_G.ShamanPilotDB = nil
local core
for _, frame in ipairs(frames) do if frame.events and frame.events.PLAYER_LOGIN then core = frame end end
core.scripts.OnEvent(core, "PLAYER_LOGIN")
check(SP.db and SP.db.showBar == true, "settings created")

-- totem choices: Windfury not learned, the air slot stays empty
local entry, id = SP.ChosenTotem(2)
check(entry and entry.name == "Stoneskin Totem" and id == 8154, "solo earth is Stoneskin rank 2")
check(SP.ChosenTotem(4) == nil, "no air totem known")
check(ShamanPilotTotem2:GetAttribute("spell") == 8154, "earth button casts the chosen rank")
check(ShamanPilotDropAll:GetAttribute("spell") == SP.CALL_OF_THE_ELEMENTS, "drop all uses Call of the Elements")
check(multicast and multicast[134] == 8154, "multicast page 1 earth filled")
SP.db.activeSet = "group"
SP.SettingsChanged()
entry = SP.ChosenTotem(2)
check(entry.name == "Strength of Earth Totem", "group set uses Strength of Earth")
entry = SP.ChosenTotem(1)
check(entry.name == "Searing Totem", "group fire falls back to a known totem")
known[8181] = true
SP.SetTotemChoice("group", 1, "Frost Resistance Totem")
check(SP.ChosenTotem(1).name == "Frost Resistance Totem", "picked totem is used")

-- without Call of the Elements the button casts in sequence
known[SP.CALL_OF_THE_ELEMENTS] = nil
SP.UpdateBarActions()
check(ShamanPilotDropAll:GetAttribute("type") == "macro" and ShamanPilotDropAll:GetAttribute("macrotext"):find("castsequence"), "fallback castsequence")
known[SP.CALL_OF_THE_ELEMENTS] = true

-- combat: attribute changes wait
combat = true
SP.SetTotemChoice("group", 2, "Stoneskin Totem")
SP.SettingsChanged()
check(SP.ActionsPending(), "changes wait for combat end")
check(ShamanPilotTotem2:GetAttribute("spell") ~= 8154, "earth button not changed in combat")
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(ShamanPilotTotem2:GetAttribute("spell") == 8154, "earth button updated after combat")

-- timers and destroyed warnings
totems[2] = { name = "Totem der Steinhaut", start = now - 20, duration = 120 }
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
SP.RefreshBar()
check(ShamanPilotTotem2.time.text == "1:40", "earth timer 1:40, got " .. tostring(ShamanPilotTotem2.time.text))
check(ShamanPilotTotem3.hint and ShamanPilotTotem3.hint:find("fehlt"), "missing water totem item noticed")
totems[2] = nil
now = now + 5
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
check(errorText == "Erde-Totem zerstört", "destroyed warning, got " .. tostring(errorText))
errorText = nil
totems[1] = { name = "Totem der Verbrennung", start = now - 10, duration = 30 }
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 1)
now = now + 25
totems[1] = nil
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 1)
check(errorText == nil, "expired totem does not warn")
totems[3] = { name = "x", start = now, duration = 60 }
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 3)
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", SP.TOTEMIC_RECALL)
totems[3] = nil
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 3)
check(errorText == nil, "recall does not warn")

-- weapon, shield, ankh
check(ShamanPilotImbue.time.text == "10:00", "imbue time, got " .. tostring(ShamanPilotImbue.time.text))
check(ShamanPilotShield.time.text == "3 Ladungen", "shield charges")

-- quests (the Air Totem only once Call of Air hands it out)
bags[5178] = 0
local progress = SP.QuestProgress()
check(#progress == 4, "four elements")
check(progress[1].slot == 2 and progress[1].state == "done", "earth done")
check(progress[2].state == "done", "fire done")
check(progress[3].state == "active", "water active")
check(progress[4].state == "locked", "air locked at 24")
check(progress[3].step == 2 and progress[3].next == 1530 and progress[3].giver == SP.StepGivers[1530], "water: the map shows where the quest in the log comes from")
-- Call of Air from Thunder Bluff turned in: the chain goes on at Freewind Post
level = 30
for _, id in ipairs({ 1531, 1532, 96136 }) do completed[id] = true end
local air = SP.QuestProgress()[4]
check(air.state == "done" and air.optional and air.step == 2 and air.next == 79360, "air: the totem came with the first quest, the rest is optional")
check(air.giver and air.giver.npc == 4722 and air.giver.map == 1441, "air: the map shows the giver of the next step")
SP.OpenWindow("quests")
local shownNext
for _, frame in ipairs(frames) do
    if frame.shown and type(frame.detail) == "table" and tostring(frame.detail.text):find("Quest79360", 1, true) then shownNext = frame.detail.text end
end
check(shownNext and shownNext:find("erledigt", 1, true) and shownNext:find("optional", 1, true), "air: done, the rest marked optional, got " .. tostring(shownNext))
-- a chain without known rewards: the totem in the bags counts
completed[1531], completed[1532] = nil, nil
air = SP.QuestProgress()[4]
check(air.state == "active" and not air.optional, "air: not done without the totem")
bags[5178] = 1
air = SP.QuestProgress()[4]
check(air.state == "done" and air.optional, "air: the Air Totem in the bags counts as done")
completed[96136] = nil
local water = SP.QuestProgress()[3]
check(water.state == "active" and not water.optional, "water: still running without the Water Totem")
level = 24
for _, chain in ipairs(SP.TotemQuests) do
    for index = 2, #chain.steps do check(SP.StepGivers[chain.steps[index]], "a giver for step " .. index .. " of " .. chain.title) end
end

-- trainer
trainer = { { "Spell8155", "Rang8155", 4000 }, { "Spell8046", "Rang8046", 4400 } }
core.scripts.OnEvent(core, "TRAINER_SHOW")
local now_, soon, total, missing = SP.TrainerList(4)
local names = {}
for _, line in ipairs(now_) do names[line.entry.name] = line end
check(names["Stoneskin Totem"] and names["Stoneskin Totem"].id == 8155 and names["Stoneskin Totem"].cost == 4000, "Stoneskin rank 3 learnable with cost")
check(names["Mana Tide Totem"] == nil, "talent totem not offered")
check(total >= 8400 and missing, "total and missing costs")
check(#soon > 0, "upcoming ranks")

-- window renders all pages
SP.OpenWindow("totems")
SP.OpenWindow("quests")
SP.OpenWindow("trainer")
SP.OpenWindow("weapons")
SP.OpenWindow("settings")
check(ShamanPilotMinimap ~= nil, "minimap button made")
SP.db.barWeapons = false
SP.SettingsChanged()
check(ShamanPilotImbue.shown == false, "weapon line hidden by setting")
SP.db.barWeapons = true
SP.db.barScale = 1.25
SP.SettingsChanged()
check(ShamanPilotBar.scale == 1.25, "bar scale applied")
SlashCmdList.SHAMANPILOT("settings")
check(ShamanPilotWindow.shown, "settings open by slash")
bags[17058] = 4
known[546] = true
SP.UpdateBarActions()
local reagents = SP.KnownReagents()
check(#reagents == 1 and reagents[1].item == 17058 and reagents[1].count == 4, "fish oil counted once Water Walking is known")
SP.ShowMap("Ruf der Erde", { { map = 1412, x = .4, y = .5, title = "Ruf der Erde" } })
check(SP.MapShown(), "map window opens")
check(not SP.ShowMap("x", { { map = 1412, x = 0, y = 0 } }), "no map without a position")
ShamanPilotWindow:Hide()
SlashCmdList.SHAMANPILOT("bar")
check(SP.db.showBar == false and ShamanPilotBar.shown == false, "bar hidden by slash")
SlashCmdList.SHAMANPILOT("bar")
check(ShamanPilotBar.shown == true, "bar shown again")

-- secrets in combat
issecretvalue = function(value) return value == "secret" end
totems[4] = { name = "secret", start = "secret", duration = "secret" }
local state = SP.TotemState(4)
check(state.left == nil, "secret timer is not used")
issecretvalue = nil

-- single totem bar
check(ShamanPilotTotemBar ~= nil, "single bar made")
SP.db.activeSet = "solo"
SP.SettingsChanged()
check(ShamanPilotSlot2Set1.shown and not ShamanPilotSlot2Set2.shown, "solo buttons shown")
check(ShamanPilotSlot2Set1:GetAttribute("spell") ~= nil, "solo earth button has a spell")
ShamanPilotSetSwitch:SetAttribute("set", 2)
check(SP.db.activeSet == "group", "switch changes the active set")
-- range
totems[2] = { name = "Totem", start = now, duration = 120 }
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 8071)
check(not SP.TotemOutOfRange(2), "in range at the drop spot")
px = px + 25
check(not SP.TotemOutOfRange(2), "Stoneskin still in range at 25 yards (30 in Forever)")
px = px + 10
check(SP.TotemOutOfRange(2), "out of range 35 yards away")
SP.RefreshCompact()
check(ShamanPilotSlot2Set1.range.shown, "red overlay shown")
px = px - 35
SP.RefreshCompact()
check(not ShamanPilotSlot2Set1.range.shown, "red overlay gone again")

-- fold-outs
SP.UpdateCompactActions()
check(ShamanPilotFlyout2.count >= 4 and ShamanPilotFlyout2Totem1:GetAttribute("spell") ~= nil, "earth fold-out filled with known totems")
check(ShamanPilotSlot2Set1.wrapped and ShamanPilotSlot2Set1.wrapped.OnClick.header == ShamanPilotFlyout2, "right click wired to the fold-out")
SP.db.flyoutDirection = "down"
SP.SettingsChanged()
check(ShamanPilotFlyout2.anchor[1] == "TOP", "fold-out opens downwards")
-- vertical bars open to the side
SP.db.barOrientation = "vertical"
SP.db.flyoutDirection = "left"
SP.SettingsChanged()
check(ShamanPilotTotemBar.width == 36 and ShamanPilotTotemBar.height > 36 * 7, "vertical bar is one button wide")
check(ShamanPilotSlot2Set1.anchor[1] == "TOPLEFT", "buttons stacked from the top")
check(ShamanPilotFlyout2.anchor[1] == "RIGHT" and ShamanPilotFlyout2.anchor[3] == "LEFT", "fold-out opens to the left")
check(ShamanPilotFoldweapon.anchor[1] == "RIGHT", "weapon fold-out opens to the left too")
SP.db.flyoutDirection = "up"
SP.SettingsChanged()
check(ShamanPilotFlyout2.anchor[1] == "LEFT", "up on a vertical bar falls back to the right")
SP.db.barOrientation = "horizontal"
SP.db.flyoutDirection = "down"
SP.SettingsChanged()
check(ShamanPilotTotemBar.height < 60 and ShamanPilotFlyout2.anchor[1] == "TOP", "horizontal again, opening down")
check(ShamanPilotSlot2Set1.wrapped.OnEnter and ShamanPilotSlot2Set1.wrapped.OnLeave, "hover wired on the element")
check(ShamanPilotFlyout2Totem1.wrapped.OnLeave and ShamanPilotFoldweapon1.wrapped.OnLeave, "leaving a fold-out totem closes it")
-- Blizzard only runs a wrapped OnLeave after a wrapped OnEnter on the same frame
for _, name in ipairs({ "ShamanPilotFlyout2Totem1", "ShamanPilotFoldweapon1", "ShamanPilotSlot2Set1", "ShamanPilotweaponButton" }) do
    local frame = _G[name]
    check(not frame.wrapped.OnLeave or frame.wrapped.OnEnter, name .. " has OnEnter wrapped with its OnLeave")
end
check(ShamanPilotFlyout2:GetAttribute("hover") == false and ShamanPilotFlyout2:GetAttribute("_onleave") ~= nil, "click mode by default")
SP.db.flyoutHover = true
SP.SettingsChanged()
check(ShamanPilotFlyout2:GetAttribute("hover") == true and ShamanPilotFoldweapon:GetAttribute("hover") == true, "hover mode for both bars")
SP.db.flyoutHover = false
SP.SettingsChanged()

-- totem rows in the list can go, the list keeps weapon and shield
SP.db.barTotems = false
SP.SettingsChanged()
check(not ShamanPilotTotem2.shown and not ShamanPilotDropAll.shown, "totem rows hidden in the list")
check(ShamanPilotImbue.anchor[2] == ShamanPilotBar.head, "weapon line moves up under the title")
SP.db.barTotems = true
SP.SettingsChanged()
check(ShamanPilotTotem2.shown, "totem rows back")
-- shift drag moves the bar, a plain drag does not
check(ShamanPilotSlot2Set1:GetAttribute("shift-type1") == "pilot", "shift click does not cast")
SP.db.lockBar = false
ShamanPilotSlot2Set1.scripts.OnDragStart()
check(not ShamanPilotTotemBar.moving, "plain drag does not move")
shiftDown = true
ShamanPilotSlot2Set1.scripts.OnDragStart()
check(ShamanPilotTotemBar.moving, "shift drag moves the bar")
ShamanPilotSlot2Set1.scripts.OnDragStop()
check(type(SP.db.compactPosition) == "table", "new position saved")
shiftDown = false

-- own sets
SP.db.activeSet = "solo"
local own = SP.AddSet("Ärger AoE")
check(own and #SP.Sets == 5 and SP.SetEntry(own).custom, "own set added")
check(SP.ChosenTotem(2, own) ~= nil, "own set starts with the active set's totems")
SP.SetTotemChoice(own, 2, "Earthbind Totem")
SP.db.activeSet = own
SP.SettingsChanged()
check(ShamanPilotSetSwitch:GetAttribute("count") == 5 and ShamanPilotSetSwitch:GetAttribute("set") == 5, "switch knows five sets")
check(ShamanPilotSlot2Set5.shown and ShamanPilotSlot2Set5:GetAttribute("spell") == 2484, "own set button casts Earthbind")
check(ShamanPilotSetSwitch.label.text == "Ä", "first letter with umlaut: " .. tostring(ShamanPilotSetSwitch.label.text))
SP.RenameSet(own, "Boss")
check(SP.SetName(SP.SetEntry(own)) == "Boss", "renamed")
SP.OpenWindow("totems")
SP.RemoveSet(own)
SP.SettingsChanged()
check(#SP.Sets == 4 and SP.db.activeSet == "solo" and not ShamanPilotSlot2Set5.shown, "own set removed, back to solo")
for i = 1, 6 do SP.AddSet("Set" .. i) end
check(#SP.Sets == SP.MAX_SETS, "no more than " .. SP.MAX_SETS .. " sets")
while #SP.db.customSets > 0 do SP.RemoveSet(SP.db.customSets[1].key) end
SP.SettingsChanged()

-- enemy scan
check(SP.Enemies[3654] and SP.Enemies[3654][1]:find("f"), "Mutanus casts fear")
known[8143] = true
targetGUID = "Creature-0-0-0-0-3654-0000000001"
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
check(ShamanPilotScan.shown and ShamanPilotScan.body.text:find("Erdstoß") == nil and ShamanPilotScan.body.text:find("Furcht"), "scan hint shows fear advice: " .. tostring(ShamanPilotScan.body.text))
local advice = SP.EnemyAdvice(3654)
local tremor
for _, line in ipairs(advice.lines) do if line.entry.name == "Tremor Totem" then tremor = line end end
check(tremor and tremor.used and tremor.slot == 2, "Tremor recommended for earth")
SP.db.activeSet = "solo"
check(SP.ApplyEnemySet(3654, "Mutanus"), "enemy set applied")
check(SP.ActiveSet() == "scan" and SP.ChosenTotem(2).name == "Tremor Totem", "enemy set active with Tremor")
check(SP.ChosenTotem(1).name == SP.ChosenTotem(1, "solo").name, "other slots keep the solo totems")
SP.OpenWindow("enemies")
targetGUID = "Creature-0-0-0-0-99999999-0000000001"
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
check(ShamanPilotScan.shown and ShamanPilotScan.body.text == "Nichts Besonderes, dein Set passt.", "plain enemy still gets a short hint")
targetGUID = nil
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
check(not ShamanPilotScan.shown, "hint hidden without a target")
SP.RemoveSet("scan")
SP.SettingsChanged()
check(#SP.Dungeons > 20, "dungeons loaded")

-- a small bar keeps its handle and corner grabbable
SP.db.compactScale = .6
SP.UpdateCompactActions()
check(ShamanPilotTotemBar.head.height > 26 and ShamanPilotTotemBar.grip.width > 19, "handle and corner grow when the bar shrinks")
SP.db.compactScale = 1
SP.UpdateCompactActions()
check(ShamanPilotTotemBar.head.height == 16, "normal size again")

-- weapon and shield bar
check(ShamanPilotWeaponBar ~= nil and ShamanPilotweaponButton:GetAttribute("spell") ~= nil, "weapon button casts the chosen imbue")
check(ShamanPilotFoldweapon.count == 2, "fold-out lists the two known imbues, got " .. tostring(ShamanPilotFoldweapon.count))
local pick = ShamanPilotFoldweapon1.entry.name == "Flametongue Weapon" and ShamanPilotFoldweapon1 or ShamanPilotFoldweapon2
pick.hooks.OnClick(pick, "LeftButton", false)
check(SP.db.imbue == "Flametongue Weapon", "pick from the fold-out becomes the choice")
check(ShamanPilotshieldButton:GetAttribute("spell") ~= nil, "shield button casts Lightning Shield")
local savedLS = {}
for _, rank in ipairs(SP.Entry("Lightning Shield").ranks) do savedLS[rank[1]] = known[rank[1]] known[rank[1]] = nil end
SP.UpdateWeaponActions()
check(ShamanPilotshieldButton.spell == 324 and ShamanPilotshieldButton.icon.desaturated ~= false and ShamanPilotshieldButton:GetAttribute("type") == nil, "unknown shield shows Lightning Shield greyed")
for id, value in pairs(savedLS) do known[id] = value end
SP.UpdateWeaponActions()
SP.db.weaponBar = false
SP.SettingsChanged()
check(not ShamanPilotWeaponBar.shown, "weapon bar can be hidden")
SP.db.weaponBar = true
SP.SettingsChanged()

-- A click as the client runs it: the secure wrap first (in an environment
-- without globals, as in the restricted one), then the hooks.
local function click(frame, mouse)
    for _, down in ipairs({ true, false }) do
        local wrap = frame.wrapped and frame.wrapped.OnClick
        local go = true
        if wrap then
            local env = { self = frame, owner = wrap.header, button = mouse, down = down }
            local chunk
            if setfenv then
                chunk = assert(loadstring(wrap.pre))
                setfenv(chunk, env)
            else
                chunk = assert(_G.load(wrap.pre, "snippet", "t", env))
            end
            go = chunk() ~= false
        end
        if go and frame.hooks.OnClick then frame.hooks.OnClick(frame, mouse, down) end
    end
end
local function flyoutTotem(slot, name)
    for index = 1, 7 do
        local button = _G["ShamanPilotFlyout" .. slot .. "Totem" .. index]
        if button.shown and button.entry and button.entry.name == name then return button end
    end
end

-- right click in a fold-out: pick the totem without dropping it
SP.db.activeSet = "free"
SP.db.sets.free = { [2] = "Stoneskin Totem" }
SP.SettingsChanged()
local freeIndex
for index, entry in ipairs(SP.Sets) do if entry[1] == "free" then freeIndex = index end end
local freeEarth = _G["ShamanPilotSlot2Set" .. freeIndex]
local earthbind = flyoutTotem(2, "Earthbind Totem")
check(earthbind and earthbind:GetAttribute("type2") == "pilot", "a right click in the fold-out casts nothing")
ShamanPilotFlyout2:Show()
click(earthbind, "RightButton")
check(SP.db.sets.free[2] == "Earthbind Totem", "right click picks the totem for \"No set\"")
check(freeEarth:GetAttribute("spell") == 2484 and ShamanPilotKey2:GetAttribute("spell") == 2484, "element button and key take the pick")
check(ShamanPilotTotem2:GetAttribute("spell") == 2484, "list bar follows the pick")
check(not ShamanPilotFlyout2.shown, "fold-out closes after the pick")
check(SP.ChosenTotem(2).name == "Earthbind Totem", "the pick is the saved choice")
-- a left click drops it and changes nothing else in a set of its own
SP.db.activeSet = "solo"
SP.SettingsChanged()
local soloEarth = ShamanPilotSlot2Set1:GetAttribute("spell")
click(flyoutTotem(2, "Stoneclaw Totem"), "LeftButton")
check(ShamanPilotSlot2Set1:GetAttribute("spell") == soloEarth and (SP.db.sets.solo or {})[2] == nil, "left click leaves the set alone")
-- in combat the secure click switches the button, the rest waits
SP.db.activeSet = "free"
SP.SettingsChanged()
combat = true
printed = nil
local stoneclaw = flyoutTotem(2, "Stoneclaw Totem")
click(stoneclaw, "RightButton")
check(SP.db.sets.free[2] == "Stoneclaw Totem", "pick in combat is saved")
check(freeEarth:GetAttribute("spell") == stoneclaw:GetAttribute("spell") and freeEarth.spell == stoneclaw.spell, "element button switches in combat")
check(ShamanPilotTotem2:GetAttribute("spell") == 2484, "list bar keeps its attribute in combat")
check(SP.CompactPending() and SP.ActionsPending(), "the rest waits for the end of the fight")
check(printed and printed:find("ausgewählt"), "a short note in combat: " .. tostring(printed))
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(ShamanPilotTotem2:GetAttribute("spell") == stoneclaw:GetAttribute("spell"), "list bar follows after the fight")
check(not SP.CompactPending(), "nothing left waiting")
SP.db.activeSet = "solo"
SP.SettingsChanged()

-- MaxDps finds the totems on our bars, and looks again only when they change
local function lit(id, frame)
    for _, button in ipairs(MaxDps.Spells[id] or {}) do if button == frame then return true end end
end
MaxDps:Fetch()
check(lit(ShamanPilotSlot2Set1:GetAttribute("spell"), ShamanPilotSlot2Set1), "MaxDps knows the earth button")
check(lit(2484, flyoutTotem(2, "Earthbind Totem")), "MaxDps knows the totems in the fold-out")
check(lit(ShamanPilotTotem2:GetAttribute("spell"), ShamanPilotTotem2), "MaxDps knows the list bar")
check(lit(ShamanPilotweaponButton:GetAttribute("spell"), ShamanPilotweaponButton), "MaxDps knows the imbue button")
check(not lit(ShamanPilotKey2:GetAttribute("spell"), ShamanPilotKey2), "the hidden key button stays ours")
local fetched = MaxDps.fetches
SP.SettingsChanged()
check(MaxDps.fetches == fetched, "nothing changed: MaxDps need not look again")
SP.db.activeSet = "free"
SP.SettingsChanged()
check(MaxDps.fetches > fetched, "another set: MaxDps looks again")
combat = true
click(flyoutTotem(2, "Earthbind Totem"), "RightButton")
check(lit(2484, freeEarth), "a pick in combat reaches MaxDps")
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
SP.db.activeSet = "solo"
SP.SettingsChanged()

-- weapon and shield fold-outs: right click picks, left click casts and keeps
local function foldButton(kind, name)
    for index = 1, 4 do
        local button = _G["ShamanPilotFold" .. kind .. index]
        if button.shown and button.entry and button.entry.name == name then return button end
    end
end
local rockbiter = foldButton("weapon", "Rockbiter Weapon")
check(rockbiter and rockbiter:GetAttribute("type2") == "pilot", "right click on an imbue casts nothing")
click(rockbiter, "RightButton")
check(SP.db.imbue == "Rockbiter Weapon" and ShamanPilotweaponButton:GetAttribute("spell") == rockbiter.spell, "right click picks the imbue")
combat = true
local flametongue = foldButton("weapon", "Flametongue Weapon")
click(flametongue, "RightButton")
check(SP.db.imbue == "Flametongue Weapon" and ShamanPilotweaponButton:GetAttribute("spell") == flametongue.spell, "imbue picked in combat")
check(ShamanPilotweaponButton.spell == flametongue.spell and SP.WeaponPending(), "icon follows, the rest waits")
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(not SP.WeaponPending() and ShamanPilotweaponButton:GetAttribute("spell") == flametongue.spell, "imbue kept after the fight")
known[408510] = true
SP.UpdateWeaponActions()
local water = foldButton("shield", "Water Shield")
check(water and water:GetAttribute("type2") == "pilot", "Water Shield in the shield fold-out")
click(water, "RightButton")
check(SP.db.shield == "Water Shield" and ShamanPilotshieldButton:GetAttribute("spell") == 408510, "right click picks the shield")
click(foldButton("shield", "Lightning Shield"), "LeftButton")
check(SP.db.shield == "Lightning Shield", "left click keeps the shield as well")
known[408510] = nil
SP.UpdateWeaponActions()

-- Call of the Ancestors: by default one bar, the second call a button in it
local function windowRow(title)
    for _, frame in ipairs(frames) do
        if type(frame.title) == "table" and frame.title.text == title and frame.shown then return frame end
    end
end
local function headerTab(label)
    for _, frame in ipairs(frames) do
        if frame.run and frame.text == label and frame.shown then return frame end
    end
end
local callName = "Spell" .. SP.CALL_OF_THE_ANCESTORS
check(SP.CallMode(SP.Calls[2]) == "button" and ShamanPilotBarCall2.shown and not ShamanPilotCallBar.shown, "one bar: the second call is a button in it")
SP.db.sets.ancestors = { [2] = "Earthbind Totem", [1] = "Searing Totem" }
SP.SettingsChanged()
local secondCall = ShamanPilotBarCall2
check(secondCall:GetAttribute("type") == "macro" and secondCall:GetAttribute("macrotext"):find("Spell2484"), "before level 30 one totem per click")
check(ShamanPilotSlot2Set1:GetAttribute("spell") == 8154, "the active set keeps its own totems")
known[SP.CALL_OF_THE_ANCESTORS] = true
SP.SettingsChanged()
check(secondCall:GetAttribute("type") == "spell" and secondCall:GetAttribute("spell") == SP.CALL_OF_THE_ANCESTORS, "the button casts Call of the Ancestors")
check(multicast[132 + 4 + 2] == 2484 and multicast[132 + 2] == 8154, "page 2 of the multi-cast bar holds the call's totems, page 1 the set's")
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", SP.CALL_OF_THE_ANCESTORS)
check(SP.CalledTotem(2, 2) == 2484 and SP.CalledTotem(2) == 8154, "each call knows what it dropped")
check(secondCall:GetAttribute("type2") == "pilot", "a right click on the call casts nothing")
click(secondCall, "RightButton")
local callHead = windowRow(callName)
check(ShamanPilotWindow.shown and callHead and callHead.detail.text:find("Erde: "), "right click opens the page of its totems")
-- settings: a bar of its own instead
SP.OpenWindow("settings")
headerTab("Totem-Leiste").run()
local modeRow = windowRow(callName)
check(modeRow and modeRow.control and modeRow.control.text == "Eigene Leiste", "setting for the second call")
modeRow.control.action()
check(SP.db.callMode == "bar" and ShamanPilotCallBar.shown and not secondCall.shown, "own bar for the second call, no button in the first")
check(ShamanPilotCallSlot2:GetAttribute("spell") == 2484 and ShamanPilotCallDrop:GetAttribute("spell") == SP.CALL_OF_THE_ANCESTORS, "the call's bar: its totems and the call")
local function callTotem(slot, name)
    for index = 1, 7 do
        local button = _G["ShamanPilotCallFlyout" .. slot .. "Totem" .. index]
        if button.shown and button.entry and button.entry.name == name then return button end
    end
end
check(ShamanPilotCallSlot2.wrapped.OnClick.header == ShamanPilotCallFlyout2, "right click on the call's element opens its fold-out")
ShamanPilotCallFlyout2:Show()
local claw = callTotem(2, "Stoneclaw Totem")
click(claw, "RightButton")
check(SP.db.sets.ancestors[2] == "Stoneclaw Totem" and ShamanPilotCallSlot2:GetAttribute("spell") == claw.spell, "right click picks for the call")
check(not ShamanPilotCallFlyout2.shown and ShamanPilotSlot2Set1:GetAttribute("spell") == 8154 and ShamanPilotKey2:GetAttribute("spell") == 8154, "the set and the key stay as they were")
check(multicast[138] == claw.spell, "the call drops the new pick")
-- in combat: the button switches at once, the call after the fight
combat = true
printed = nil
local skin = callTotem(2, "Stoneskin Totem")
click(skin, "RightButton")
check(ShamanPilotCallSlot2:GetAttribute("spell") == skin.spell and ShamanPilotCallSlot2.spell == skin.spell, "the call's button switches in combat")
check(multicast[138] == claw.spell and SP.CompactPending(), "the call waits for the end of the fight")
check(printed and printed:find(callName), "the note names the call: " .. tostring(printed))
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(multicast[138] == skin.spell, "the call follows after the fight")
-- the call's bar shows the timers also without the totem bar
SP.db.compactBar = false
SP.SettingsChanged()
totems[2] = { name = "Totem", start = now - 10, duration = 120 }
SP.RefreshCompact()
check(ShamanPilotCallSlot2.time.text == "1:50", "timer on the call's bar: " .. tostring(ShamanPilotCallSlot2.time.text))
totems[2] = nil
SP.db.compactBar = true
SP.OpenWindow("settings")
windowRow(callName).control.action()
check(SP.db.callMode == "off" and not ShamanPilotCallBar.shown and not secondCall.shown, "the second call can be switched off")
SP.db.callMode = nil
known[SP.CALL_OF_THE_ANCESTORS] = nil
SP.SettingsChanged()
ShamanPilotWindow:Hide()

-- Call of the Spirits, and a call the game may get later: the same again, each with its own four totems
check(#SP.Calls == 4 and SP.Calls[4].spell == 999004, "a new call in Blizzard's list is picked up")
for page = 3, 4 do
    local call = SP.Calls[page]
    local name, button = "Spell" .. call.spell, _G["ShamanPilotBarCall" .. page]
    local own, slot2 = _G["ShamanPilotCall" .. page .. "Bar"], _G["ShamanPilotCall" .. page .. "Slot2"]
    check(not button.shown and not own.shown, name .. " takes no room before it is learned")
    known[SP.CALL_OF_THE_ANCESTORS], known[call.spell] = true, true
    SP.db.sets[call.set] = { [2] = "Earthbind Totem", [1] = "Searing Totem" }
    SP.db.sets.ancestors = { [2] = "Stoneclaw Totem" }
    SP.SettingsChanged()
    check(button.shown and button:GetAttribute("spell") == call.spell and button:GetAttribute("type2") == "pilot", name .. " is a button in the bar")
    check(ShamanPilotBarCall2.shown and ShamanPilotBarCall2:GetAttribute("spell") == SP.CALL_OF_THE_ANCESTORS, "beside the second call")
    local claws = multicast[132 + 4 + 2]
    check(multicast[132 + (page - 1) * 4 + 2] == 2484 and claws ~= 2484 and multicast[132 + 2] == 8154, name .. " has a page of its own")
    core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", call.spell)
    check(SP.CalledTotem(2, page) == 2484 and SP.CalledTotem(2, 2) == claws, name .. " knows what it dropped")
    combat = true
    local realInfo = GetTotemInfo
    GetTotemInfo = function() return nil end
    check(SP.TotemState(2).spell == 2484, name .. " starts the clocks of its totems in combat")
    GetTotemInfo = realInfo
    combat = false
    SP.ResetTotems()
    click(button, "RightButton")
    check(ShamanPilotWindow.shown and windowRow(name) and headerTab(name), name .. " has a page to choose its totems")
    SP.OpenWindow("settings")
    headerTab("Totem-Leiste").run()
    windowRow(name).control.action()
    check(SP.db[call.save .. "Mode"] == "bar" and own.shown and not button.shown and not ShamanPilotCallBar.shown, name .. " on a bar of its own, the second call stays")
    check(slot2:GetAttribute("spell") == 2484 and _G["ShamanPilotCall" .. page .. "Drop"]:GetAttribute("spell") == call.spell, name .. ": the bar's totems and the call")
    local skin
    for index = 1, 7 do
        local fold = _G["ShamanPilotCall" .. page .. "Flyout2Totem" .. index]
        if fold.shown and fold.entry and fold.entry.name == "Stoneskin Totem" then skin = fold end
    end
    combat, printed = true, nil
    click(skin, "RightButton")
    check(slot2:GetAttribute("spell") == skin.spell and slot2.spell == skin.spell and printed and printed:find(name), name .. ": a pick in combat")
    check(SP.db.sets.ancestors[2] == "Stoneclaw Totem", "the second call keeps its totems")
    combat = false
    core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
    check(multicast[132 + (page - 1) * 4 + 2] == skin.spell and multicast[132 + 4 + 2] == claws, name .. " follows after the fight")
    windowRow(name).control.action()
    check(not own.shown and not button.shown, name .. " can be switched off")
    SP.db[call.save .. "Mode"] = nil
    known[SP.CALL_OF_THE_ANCESTORS], known[call.spell] = nil, nil
    SP.db.sets.ancestors, SP.db.sets[call.set] = nil, nil
    SP.SettingsChanged()
    ShamanPilotWindow:Hide()
end

-- Totemic Call: brings the standing totems to you
check(not ShamanPilotBarMove.shown and not ShamanPilotMove.shown, "no button before Totemic Call is learned")
local low = ShamanPilotBar.height
known[SP.TOTEMIC_CALL] = true
SP.SettingsChanged()
check(ShamanPilotBarMove.shown and ShamanPilotBarMove:GetAttribute("type") == "spell" and ShamanPilotBarMove:GetAttribute("spell") == SP.TOTEMIC_CALL, "Totemic Call in the totem bar")
check(ShamanPilotMove.shown and ShamanPilotMove:GetAttribute("spell") == SP.TOTEMIC_CALL and ShamanPilotBar.height > low, "and in the totem list")
local realCooldown = C_Spell.GetSpellCooldown
C_Spell.GetSpellCooldown = function() return { startTime = now, duration = 30 } end
SP.RefreshCompact()
check(ShamanPilotBarMove.icon.desaturated, "grey while on cooldown")
C_Spell.GetSpellCooldown = function() return { startTime = 0, duration = 0 } end
SP.RefreshCompact()
check(not ShamanPilotBarMove.icon.desaturated, "ready again")
C_Spell.GetSpellCooldown = realCooldown
totems[2] = { name = "Totem", start = now, duration = 120 }
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 8071)
px = px + 60
check(SP.TotemOutOfRange(2), "60 yards away: out of range")
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", SP.TOTEMIC_CALL)
check(not SP.TotemOutOfRange(2), "Totemic Call brought it along")
px = px - 60
totems[2] = nil
SP.ResetTotems()
SP.db.barMove = false
SP.SettingsChanged()
check(not ShamanPilotBarMove.shown and not ShamanPilotMove.shown and ShamanPilotBar.height == low, "Totemic Call can be hidden")
check(ShamanPilotBarMove:GetAttribute("type") == "spell", "its key still works then")
SP.db.barMove = true
known[SP.TOTEMIC_CALL] = nil
SP.SettingsChanged()
for language, texts in pairs(SP.Translations) do
    for _, text in ipairs({ "Call of the Spirits", "Totemic Call", "Show Totemic Call", "One totem per click. From level %d %s drops all four at once.",
        "Appears once you have learned the call (level %d).", "Dropped together by this call, whatever set is active.",
        "Brings your standing totems to you. Appears once you have learned it (level 22).",
        "A button of its own in the single totem bar. Right click on it: choose its four totems." }) do
        check(texts[text], language .. " has: " .. text)
    end
end

-- out of combat: replacing a totem reports the slot empty for a moment
local delayed = {}
local realAfter = C_Timer.After
C_Timer.After = function(_, fn) delayed[#delayed + 1] = fn end
totems[2] = { name = "Totem", start = now, duration = 120 }
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 8071)
local keep = totems[2]
totems[2] = nil
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
totems[2] = keep
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
for _, fn in ipairs(delayed) do fn() end
C_Timer.After = realAfter
px = px + 35
check(SP.TotemOutOfRange(2), "drop spot survives the short empty report, red out of combat")
check(errorText == nil, "replacing a totem is no destroyed warning: " .. tostring(errorText))
px = px - 35
totems[2] = nil
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)

-- in combat the totem times are secret: the own clock keeps running
issecretvalue = function(value) return value == "secret" end
totems[1] = { name = "secret", start = "secret", duration = "secret" }
local secretInfo = GetTotemInfo
GetTotemInfo = function(slot) if slot == 1 then return "secret", "secret", "secret", "secret", "secret" end return secretInfo(slot) end
known[3599] = true
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 3599)
local fire = SP.TotemState(1)
check(fire.active and fire.left and fire.left > 100, "own clock runs for a totem cast in combat")
now = now + 30
SP.RefreshCompact()
check(ShamanPilotSlot1Set2.time.text ~= "" and ShamanPilotSlot1Set2.time.text ~= nil, "timer shown in combat: " .. tostring(ShamanPilotSlot1Set2.time.text))
-- cast spell hidden too: the clicked button tells
ShamanPilotSlot1Set2.spell = 3599
ShamanPilotSlot1Set2.hooks.OnClick(ShamanPilotSlot1Set2, "LeftButton", false)
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", "secret")
check(SP.TotemState(1).left > 110, "clicked button restarts the clock when the spell is hidden")
-- the change that comes with the new totem is no loss
errorText = nil
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 3599)
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 1)
check(SP.TotemState(1).active and errorText == nil, "fresh totem in combat is not reported destroyed: " .. tostring(errorText))
now = now + 5
-- totem lost in combat: after a short wait it is gone and warned
errorText = nil
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 1)
check(not SP.TotemState(1).active and errorText == "Feuer-Totem zerstört", "lost totem noticed in combat: " .. tostring(errorText))
GetTotemInfo = secretInfo
issecretvalue = nil
totems[1] = nil

-- key bindings follow the active set
SP.db.activeSet = "group"
SP.SettingsChanged()
check(ShamanPilotKey2:GetAttribute("type") == "spell" and ShamanPilotKey2:GetAttribute("spell") == ShamanPilotSlot2Set2:GetAttribute("spell"), "earth key casts the totem of the group set")
check(BINDING_NAME_CLICK == nil and _G["BINDING_NAME_CLICK ShamanPilotKey2:Keys"] == "Erdtotem legen", "binding name translated")

-- warnings make a sound, once
local before = sounds
SP.RangeSeen(3, true)
SP.RangeSeen(3, true)
check(sounds == before + 1, "range sound once")
check(ShamanPilotSlot3Set2.blink and ShamanPilotSlot3Set2.blink.played, "the water button of the active set blinks")
SP.RangeSeen(3, false)

-- the big warnings: a tick of the watcher after some seconds
local function pass(seconds)
    now = now + (seconds or 1)
    ShamanPilotWatch.scripts.OnUpdate(ShamanPilotWatch, 1)
    ShamanPilotNotices.scripts.OnUpdate(ShamanPilotNotices, 1)
end
local function notice(key) return SP.ActiveNotice(key) end
pass(20)
check(not notice("weapon") and not notice("shield"), "all fine, no warning")
before = sounds
imbueLeft = 30000
pass() pass()
check(sounds == before + 1 and notice("weapon") and notice("weapon").title == "Waffenzauber läuft aus", "imbue warned once")
imbueLeft = nil
pass(6)
check(notice("weapon") and notice("weapon").level == "gone" and ShamanPilotNotice_weapon.shown, "imbue gone warned")
pass(9)
check(not notice("weapon") and not ShamanPilotNotices.shown, "out of combat the warning leaves again")
combat = true
pass()
check(notice("weapon") and notice("weapon").keep, "a fight without imbue warns")
pass(60)
check(notice("weapon"), "and stays up during the fight")
imbueLeft = 600000
pass()
check(not notice("weapon"), "renewed: warning gone at once")

-- shield: last charge shown without sound, gone with sound
before = sounds
shieldAura.applications = 1
pass(6)
check(notice("shield") and notice("shield").sub == "Letzte Ladung" and sounds == before, "last charge shown silently")
shieldAura = nil
pass(6)
check(notice("shield") and notice("shield").level == "gone" and notice("shield").keep and sounds == before + 1, "shield gone warned with a sound")
check(notice("shield").title:find("ist weg!", 1, true), "shield title, got " .. tostring(notice("shield").title))
SP.RefreshBar()
shieldAura = { id = 905, applications = 3, left = 600 }
pass()
check(not notice("shield"), "shield back, warning gone")

-- buffs hidden in combat: counted from the hits, no false alarm
aurasHidden = true
known[905] = true
pass(5)
check(SP.ShieldState() and SP.ShieldState().charges == 3 and not notice("shield"), "hidden buffs are no missing shield")
local function struck() core.scripts.OnEvent(core, "UNIT_COMBAT", "player", "WOUND", "", 10, 1) end
struck() struck()
check(SP.ShieldState().charges == 2, "one charge per 3.5 s")
now = now + 4 struck()
pass()
check(notice("shield") and notice("shield").level == "low", "last counted charge warns")
now = now + 4
core.scripts.OnEvent(core, "UNIT_COMBAT", "player", "MISS", "", 0, 1)
check(SP.ShieldState(), "a miss burns no charge")
struck()
pass()
check(not SP.ShieldState() and notice("shield").level == "gone", "counted down to nothing")
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 905)
pass()
check(SP.ShieldState().charges == 3 and not notice("shield"), "recast fills it up")
aurasHidden = false
combat = false
pass()

-- a city stays quiet
resting = true
shieldAura = nil
pass(6)
check(not notice("shield"), "no warning in a city")
resting = false
shieldAura = { id = 905, applications = 3, left = 600 }
pass()

-- reagents: tiles and warnings while they are used up
bags[17058] = 6
core.scripts.OnEvent(core, "BAG_UPDATE_DELAYED")
check(not notice("item17058"), "stocking up does not warn")
bags[17058] = 4
core.scripts.OnEvent(core, "BAG_UPDATE_DELAYED")
check(notice("item17058") and notice("item17058").level == "low", "running low warns")
bags[17058] = 0
core.scripts.OnEvent(core, "BAG_UPDATE_DELAYED")
SP.RefreshBar()
check(notice("item17058").level == "gone" and ShamanPilotStock17058.count.text == "0" and ShamanPilotStock17058.icon.desaturated, "used up: red tile and warning")
check(not ShamanPilotStock17057.shown, "no tile for a spell you don't have")
bags[17058] = 20
core.scripts.OnEvent(core, "BAG_UPDATE_DELAYED")
pass(20)

-- fish oil and fish scales: a click casts their spell, the tile shows how long it runs
local savedShowBar = SP.db.showBar
SP.db.showBar, SP.db.barReagents = true, true
SP.SettingsChanged()
local oil = ShamanPilotStock17058
check(oil:GetAttribute("type") == "spell" and oil:GetAttribute("spell") == 546 and oil:GetAttribute("unit") == "player", "fish oil tile casts Water Walking on you")
check(ShamanPilotStock17057:GetAttribute("type") == nil, "no cast without Water Breathing")
check(_G["ShamanPilotStock" .. SP.ANKH]:GetAttribute("type") == nil, "the Ankh tile casts nothing")
check(oil.wait.text == "", "no timer without the buff")
buffAuras[546] = { left = 300, duration = 600 }
SP.RefreshBar()
check(oil.wait.text == "5:00" and oil.wait.color[1] < .6, "green timer while Water Walking runs: " .. tostring(oil.wait.text))
check(SP.db.buffDurations[546] == 600, "length learned from the buff")
-- in combat the buff is hidden: the own clock runs from the cast
buffAuras[546] = nil
aurasHidden, combat = true, true
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 546)
now = now + 60
SP.RefreshBar()
check(oil.wait.text == "9:00", "own clock in combat: " .. tostring(oil.wait.text))
SP.db.barReagents = false
SP.RefreshBar()
check(oil.shown, "secure tiles are not hidden in combat")
SP.db.barReagents = true
core.scripts.OnEvent(core, "UNIT_COMBAT", "player", "WOUND")
SP.RefreshBar()
check(oil.wait.text == "", "a hit ends Water Walking")
check(oil:GetAttribute("type2") == "pilot", "a right click on the tile casts nothing")
-- cast on a party member: no clock for you
UnitExists = function(unit) return unit == "target" end
UnitIsUnit = function() return false end
UnitIsFriend = function() return true end
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 546)
SP.RefreshBar()
check(oil.wait.text == "", "Water Walking on a friend starts no timer on your tile")
oil.hooks.OnClick(oil, "LeftButton", false)
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 546)
SP.RefreshBar()
check(oil.wait.text == "10:00", "from the tile it goes on you, whatever the target")
core.scripts.OnEvent(core, "UNIT_COMBAT", "player", "WOUND")
UnitExists, UnitIsUnit, UnitIsFriend = nil, nil, nil
now = now + 2
-- spell hidden too: the clicked tile tells
issecretvalue = function(value) return value == "secret" end
oil.hooks.OnClick(oil, "LeftButton", false)
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", "secret")
SP.RefreshBar()
check(oil.wait.text == "10:00", "clicked tile starts the clock: " .. tostring(oil.wait.text))
issecretvalue = nil
aurasHidden, combat = false, false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
SP.RefreshBar()
check(oil.wait.text == "", "after the fight the client tells again: no buff")
SP.db.showBar = savedShowBar
SP.SettingsChanged()
SP.PreviewNotices()
check(ShamanPilotNotices.shown and notice("shield") and notice("item17058"), "examples from the settings")
pass()
check(notice("shield"), "examples are not cleared by the watcher")
pass(10)
check(not ShamanPilotNotices.shown, "examples end")

-- each talent group keeps its set
SP.db.activeSet = "solo"
SP.SettingsChanged()
specGroupNow = 2
SP.db.activeSet = "heal"
SP.SettingsChanged()
specGroupNow = 1
SP.SpecChanged()
check(SP.ActiveSet() == "solo", "group 1 gets solo back")
specGroupNow = 2
SP.SpecChanged()
check(SP.ActiveSet() == "heal", "group 2 gets healing back")
specGroupNow = 1

-- vendor reminder
errorText = nil
bags[17030] = 1
known[20608] = true
merchant = { 2901, 17030 }
core.scripts.OnEvent(core, "MERCHANT_SHOW")
check(printed:find("Nur noch 1") and SP.ActiveNotice("item17030") and SP.ActiveNotice("item17030").sub == "Gibt es bei diesem Händler.", "Ankh reminder at the vendor")
bags[17030] = 3
merchant = {}

-- the bars show the totem that really stands
SP.db.activeSet = "solo"
SP.SettingsChanged()
known[2484] = true
totems[2] = { name = "Totem der Erdbindung", start = now, duration = 45 }
local realInfo = GetTotemInfo
GetTotemInfo = function(slot)
    if slot == 2 then return true, "Totem der Erdbindung", now, 45, 9, 1, 2484 end
    return realInfo(slot)
end
SP.RefreshCompact()
SP.RefreshBar()
check(ShamanPilotSlot2Set1.standing and ShamanPilotSlot2Set1.standing.name == "Earthbind Totem", "compact bar knows Earthbind stands")
check(ShamanPilotSlot2Set1.icon.file == 9, "compact bar shows the standing icon: " .. tostring(ShamanPilotSlot2Set1.icon.file))
check(ShamanPilotTotem2.standing and ShamanPilotTotem2.name.text:find("Set"), "list names the standing totem and the set's")
-- "No set" follows what you drop
SP.db.activeSet = "free"
core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 2484)
SP.SettingsChanged()
check(SP.ChosenTotem(2).name == "Earthbind Totem" and ShamanPilotKey2:GetAttribute("spell") == 2484, "no set casts the last dropped earth totem")
GetTotemInfo = realInfo
totems[2] = nil
SP.db.activeSet = "solo"
SP.SettingsChanged()

-- Blizzard's totem bar is parked while the single bar is on
check(MultiCastActionBarFrame.parent ~= UIParent, "Blizzard totem bar parked")
SP.db.hideBlizzardTotems = false
SP.SettingsChanged()
check(MultiCastActionBarFrame.parent == UIParent, "Blizzard totem bar back " .. tostring(combat) .. " " .. tostring(MultiCastActionBarFrame.parent))
SP.db.hideBlizzardTotems = true
SP.SettingsChanged()

-- tooltips: next to the button or at the screen edge
SP.db.tooltipCorner = false
ShamanPilotSlot2Set1.scripts.OnEnter(ShamanPilotSlot2Set1)
check(GameTooltip.owner == ShamanPilotSlot2Set1 and not GameTooltip.corner, "tooltip next to the button")
SP.db.tooltipCorner = true
ShamanPilotSlot2Set1.scripts.OnEnter(ShamanPilotSlot2Set1)
check(GameTooltip.corner, "tooltip at the screen edge")
SP.db.tooltipCorner = false

-- talents
check(#SP.TalentBuilds >= 6, "talent builds loaded")
local talentRanks = { [104773] = 3 }
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
    GetNodeInfo = function(_, node) return { ranksPurchased = talentRanks[node] or 0 } end,
    GetTreeCurrencyInfo = function() return { { quantity = 2 } } end,
}
SP.db.talentBuild = "elemental-leveling"
local tstate = SP.TalentState()
check(tstate.spent == 3 and tstate.free == 2, "talent points read")
local nextStep, run = SP.NextTalent(SP.ActiveBuild(), tstate)
check(nextStep and nextStep.node == 104773 and nextStep.rank == 4 and run == 2, "next talent is Convection rank 4")
SP.RefreshTalentBar()
check(ShamanPilotTalentBar.shown, "skill bar shown with free points")
talentRanks[104768] = 1
check(SP.OffBuild(SP.ActiveBuild()) == 0, "Elemental Focus is part of the build")
talentRanks[104757] = 2
check(SP.OffBuild(SP.ActiveBuild()) == 0, "Earth's Grasp later in the build")
C_Traits.GetTreeCurrencyInfo = function() return { { quantity = 0 } } end
SP.RefreshTalentBar()
check(not ShamanPilotTalentBar.shown, "skill bar hidden without free points")
SP.OpenWindow("talents")

----------------------------------------------------------------------
-- extras: expiry, beat, automatic sets, radar, balance
----------------------------------------------------------------------
combat = false
aurasHidden = false
shieldAura = { id = 905, applications = 3, left = 600 }
imbueLeft = 600000
resting = false
SP.db.activeSet = "solo"
SP.SettingsChanged()
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
totems = {}
pass(30)

local function cast(id) core.scripts.OnEvent(core, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id) end
local function place(slot, id, duration)
    cast(id)
    totems[slot] = { name = SP.DisplayName(SP.TotemBySpell[id]), start = now, duration = duration }
    core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", slot)
end

-- a totem running out warns once, in combat only
place(2, 8071, 120)
pass(113)
check(not notice("totem2"), "no expiry warning out of combat")
place(2, 8071, 120)
combat = true
pass(100)
check(not notice("totem2"), "not too early")
pass(14)
check(notice("totem2") and notice("totem2").sub == "Neu stellen", "expiry warning")
before = sounds
pass(1)
check(sounds == before, "expiry warned once")
place(2, 8071, 120)
pass(1)
check(not notice("totem2"), "dropped again, warning gone")
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")

-- the beat of Healing Stream: every two seconds
place(3, 5394, 60)
now = now + 3
local share, beat = SP.TotemBeat(3)
check(beat == 2 and math.abs(share - .5) < .01, "half a beat, got " .. tostring(share))
check(SP.TotemBeat(2) == nil, "Stoneskin has no beat")

-- the beat in a fight, where the client hides the totems: our own clock
local function frame(delta)
    now = now + (delta or 0)
    ShamanPilotBar.scripts.OnUpdate(ShamanPilotBar, .3)
    ShamanPilotTotemBar.scripts.OnUpdate(ShamanPilotTotemBar, .3)
end
local function near(value, wanted) return value and math.abs(value - wanted) < .01 end
local readable = GetTotemInfo
totems = {}
SP.ResetTotems()
now = now + 20
combat = true
GetTotemInfo = function() return nil end
cast(8143)
frame(.1)
local listed = ShamanPilotTotem2
local shownSlot = ShamanPilotSlot2Set1
check(listed.beat.shown and shownSlot.beat.shown, "Tremor: a bar on both bars")
check(not listed.flash.shown and not shownSlot.flash.shown, "no flash for the drop itself")
frame(1.9)
check(near(shownSlot.beat.width, .5 * 34) and near(listed.beat.width, .5 * 26), "half way after two of four seconds")
frame(2.1)
check(listed.flash.shown and shownSlot.flash.shown, "a flash when it works")
frame(.4)
check(not listed.flash.shown and listed.beat.shown, "the flash is short, the bar runs on")
SP.db.pulseFlash = false
frame(3.6)
check(not listed.flash.shown and listed.beat.shown, "the flash can be off")
SP.db.pulseFlash = true
SP.db.pulse = false
frame()
check(not listed.beat.shown and not shownSlot.beat.shown and not listed.beatTrack.shown and not listed.flash.shown, "all of it can be off")
SP.db.pulse = true
now = now + 1
cast(8143)
check(near(SP.TotemBeat(2), 0), "dropped again: the beat starts over")
cast(8071)
frame()
check(not listed.beat.shown, "another totem without a beat: the bar goes")
cast(8143)
now = now + 6
core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
frame()
check(SP.TotemBeat(2) == nil and not listed.beat.shown and not shownSlot.beat.shown, "destroyed in a fight: the bar goes")
cast(8143)
cast(SP.TOTEMIC_RECALL)
frame()
check(SP.TotemBeat(2) == nil and not listed.beat.shown, "recalled: the bar goes")
SP.db.totemDurations[8143] = 10
cast(8143)
now = now + 9
check(SP.TotemBeat(2) ~= nil, "still beating at the end")
now = now + 1.1
frame()
check(SP.TotemBeat(2) == nil and not listed.beat.shown, "run out: the bar goes")
SP.db.totemDurations[8143] = nil
-- the aura of Healing Stream ends out of range and starts over inside
local homeY = py
cast(5394)
now = now + 3
frame()
check(near(SP.TotemBeat(3), .5), "in range it counts from the drop")
py = homeY + 500
frame()
check(SP.TotemBeat(3) == nil, "out of range it does nothing for you")
now = now + 1.3
py = homeY
frame()
check(near(SP.TotemBeat(3), 0), "back in range it starts over")
now = now + 1
check(near(SP.TotemBeat(3), .5), "and counts from there")
now = now + .7
cast(5394)
check(near(SP.TotemBeat(3), 0), "a new one counts from its own drop again")
-- Tremor does not care where you stand
cast(8143)
now = now + 1
py = homeY + 500
frame()
check(near(SP.TotemBeat(2), .25), "Tremor keeps its beat while you are away")
py = homeY
-- after the fight the client's start time takes over, the beat runs on
now = now + 1
totems[2] = { name = SP.DisplayName(SP.TotemBySpell[8143]), start = now - 2.1, duration = 300 }
GetTotemInfo = function(slot)
    local t = totems[slot]
    if not t then return false, "", 0, 0, 0 end
    return true, t.name, t.start, t.duration, 1, 1, 8143
end
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
frame()
check(near(SP.TotemBeat(2), 2.1 / 4), "the client's own start time counts after the fight")
GetTotemInfo = readable
SP.ResetTotems()
totems = {}
frame()
check(not listed.beat.shown and SP.TotemBeat(3) == nil, "a loading screen clears it")
check(SP.BeatOf(SP.Entry("Grounding Totem")) == 10 and SP.BeatOf(SP.Entry("Searing Totem")) == nil, "a beat only where the client data has one")
SP.OpenWindow("settings")

-- radar: north of you and looking north is up, looking west puts it right
local here = { north = 0, west = 0 }
local x, y = SP.RadarProject(here, 0, 10, 0)
check(math.abs(x) < .01 and y > 0, "ahead is up")
x, y = SP.RadarProject(here, math.pi / 2, 10, 0)
check(x > 0 and math.abs(y) < .01, "looking west, north is on the right")
x, y = SP.RadarProject(here, 0, 0, 10)
check(x < 0 and math.abs(y) < .01, "looking north, west is on the left")

local party = { party1 = { py + 5, px }, party2 = { py + 100, px } }
local realPosition = UnitPosition
function UnitPosition(unit)
    if unit == "player" then return realPosition() end
    if party[unit] then return party[unit][1], party[unit][2], 0, 1 end
end
function UnitExists(unit) return party[unit] ~= nil end
function UnitIsConnected() return true end
local inside, instanceKind, instanceMap = false, "none", 0
function IsInInstance() return inside, instanceKind end
function GetInstanceInfo() return "Place", instanceKind, 1, "", 5, 0, false, instanceMap end
function GetPlayerFacing() return 0 end
place(2, 8071, 120)
local near, total = SP.GroupInRange(2)
check(near == 1 and total == 2, "one of two in range, got " .. tostring(near) .. "/" .. tostring(total))
SP.RefreshCompact()
check(ShamanPilotSlot2Set1.near.text == "1/2", "head count on the button")
SP.RefreshRadar()
check(ShamanPilotRadar.shown and ShamanPilotRadar.rings[2].shown, "radar up with a standing totem")
place(1, 3599, 30)
check(SP.GroupInRange(1) == nil, "Searing Totem needs no head count")

-- in an instance: no radar, said once
inside, instanceKind, instanceMap = true, "party", 36
SP.RefreshRadar()
check(ShamanPilotRadar.shown and ShamanPilotRadar.note.text:find("Hier kein Radar", 1, true) and not ShamanPilotRadar.rings[2].shown, "says there is no radar in here")
now = now + 9
SP.RefreshRadar()
check(not ShamanPilotRadar.shown, "and leaves")
now = now + 9
SP.RefreshRadar()
check(not ShamanPilotRadar.shown, "without coming back")
function UnitPosition() end
check(SP.GroupInRange(2) == nil, "no head count without positions")

-- sets change when entering and come back outside
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "solo", "nothing chosen, nothing changes")
inside, instanceKind, instanceMap = false, "none", 0
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
SP.NextAutoSet("dungeon")
SP.NextAutoSet("dungeon")
check(SP.AutoSet("dungeon") == "group", "group set for dungeons, got " .. tostring(SP.AutoSet("dungeon")))
inside, instanceKind, instanceMap = true, "party", 36
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "group", "dungeon set on entering")
SP.db.activeSet = "heal"
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "heal", "your own change inside stays")
inside, instanceKind, instanceMap = false, "none", 0
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "solo", "old set back outside, got " .. SP.ActiveSet())
SP.db.autoSets.map[43] = "heal"
inside, instanceKind, instanceMap = true, "party", 43
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "heal", "a single instance goes before the general choice")
inside, instanceKind, instanceMap = false, "none", 0
combat = true
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
check(SP.ActiveSet() == "heal", "not in combat")
combat = false
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(SP.ActiveSet() == "solo", "but right after it")

-- boss in the target
local boss
for _, dungeon in ipairs(SP.Dungeons) do
    for _, one in ipairs(dungeon.bosses) do
        local advice = SP.EnemyAdvice(one.npc)
        for _, line in ipairs(advice and advice.lines or {}) do if line.used then boss = boss or one end end
    end
end
check(boss ~= nil, "a boss with known answers")
targetGUID = "Creature-0-1-1-1-" .. boss.npc .. "-0000000000"
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
check(SP.ActiveSet() == "solo", "boss set is off by default")
SP.db.autoBoss = true
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
check(SP.ActiveSet() == "scan", "boss set on target")
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(SP.ActiveSet() == "solo", "and back after the fight")
targetGUID = nil

-- balance: meter numbers, mana, yardstick, recall
SP.db.career = nil
totems = {}
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
SP.BalanceStart() SP.BalanceEnd()
SP.db.career = nil
local sessions, sources = {}, {}
Enum = { DamageMeterType = { DamageDone = 0, HealingDone = 2 } }
C_DamageMeter = {
    GetAvailableCombatSessions = function() return sessions end,
    GetCombatSessionSourceFromID = function(id, kind) return { combatSpells = sources[id .. ":" .. kind] or {} } end,
}
function UnitGUID(unit) if unit == "player" then return "Player-1" end return targetGUID end
C_Spell.GetSpellPowerCost = function(id) return { { type = 0, cost = ({ [3599] = 60, [5394] = 40, [915] = 100 })[id] or 0 } } end
-- an earlier fight, billed and done
sessions[1] = { sessionID = 4 }
sources["4:0"] = { { spellID = 915, creatureName = "", totalAmount = 9999 } }
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
SP.db.career = nil
place(1, 3599, 60)
-- like the client: the session is there before the fight is reported
sessions[2] = { sessionID = 5 }
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
place(3, 5394, 60)
cast(915)
for _ = 1, 50 do now = now + .5 ShamanPilotBalanceWatch.scripts.OnUpdate(ShamanPilotBalanceWatch, .5) end
sources["5:0"] = { { spellID = 3606, creatureName = "", totalAmount = 1210 }, { spellID = 915, totalAmount = 300 } }
sources["5:2"] = { { spellID = 5672, creatureName = "", totalAmount = 380 } }
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
local last = SP.LastBalance()
check(last and #last.lines == 2 and last.lines[1].name == "Searing Totem", "two totems in the balance")
check(last.lines[1].damage == 1210 and last.lines[1].mana == 60, "only this fight's damage, with its mana")
check(last.lines[2].heal == 380 and math.abs(last.lines[2].up - 25) < 1, "healing and standing time")
check(last.yardstick == 3, "your own spells: 3 damage per mana, got " .. tostring(last.yardstick))
local verdict, red = SP.Verdict(last.lines[1], last.yardstick)
check(verdict == "20,2 pro Mana" and red < .6, "verdict, got " .. tostring(verdict))
check(SP.BalanceDetail(last.lines[1]) == "1.210 Schaden · 60 Mana · stand 25 s", "detail, got " .. SP.BalanceDetail(last.lines[1]))
check(ShamanPilotBalance.shown and ShamanPilotBalance.rows[2].shown and not ShamanPilotBalance.rows[3].shown, "card after a long fight")
cast(SP.TOTEMIC_RECALL)
check(math.abs(SP.Career().saved - 25) < .01, "a quarter of the mana back, got " .. tostring(SP.Career().saved))
local sums = SP.CareerSums()
check(sums.casts == 2 and sums.damage == 1210 and sums.heal == 380, "career adds up")
check(notice("career") and notice("career").sub == "1.000 Schaden durch deine Totems", "milestone, got " .. tostring(notice("career") and notice("career").sub))
check(SP.Big(1234567) == "1.234.567" and SP.Big(999) == "999" and SP.Big(100000) == "100.000", "thousands")
ShamanPilotBalance:Hide()
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
place(1, 3599, 60)
now = now + 5
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
check(not ShamanPilotBalance.shown, "no card after a short fight")
-- the numbers come late and the next fight comes first: one balance for both
local waiting
C_Timer.After = function(_, fn) waiting = fn end
sessions[3] = { sessionID = 6 }
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
now = now + 10
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
waiting()
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
waiting()
now = now + 15
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
sources["6:0"] = { { spellID = 3606, creatureName = "", totalAmount = 70 } }
waiting()
last = SP.LastBalance()
check(last.duration == 25 and last.lines[1].damage == 70, "two fights, one balance: " .. tostring(last.duration) .. " s")
C_Timer.After = function(_, fn) fn() end
-- a reload in the middle of a fight: its session is already there and still counts
do
    local lockdown = InCombatLockdown
    InCombatLockdown = function() return true end
    sessions[4] = { sessionID = 7 }
    SP.CreateBalance()
    InCombatLockdown = lockdown
    now = now + 12
    sources["7:0"] = { { spellID = 3606, creatureName = "", totalAmount = 90 } }
    core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
    last = SP.LastBalance()
    check(last.duration == 12 and last.lines[1] and last.lines[1].damage == 90, "the fight around a reload")
    -- a list of spells the client hides
    issecretvalue = function(value) return value == "secret" end
    sessions[5] = { sessionID = 8 }
    sources["8:0"] = "secret"
    core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
    now = now + 5
    core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
    issecretvalue = nil
    check(SP.LastBalance().duration == 5, "hidden numbers leave them out")
end
SP.PreviewBalance()
check(ShamanPilotBalance.shown, "example card")
SP.OpenWindow("balance")
SP.OpenWindow("settings")
SP.OpenWindow("enemies")

-- gear sheet: free choice of the tree, worn items, sources
local wornItems = {}
function GetInventoryItemID(_, slot) return wornItems[slot] end
C_Map.GetAreaInfo = function(id) return "Gebiet" .. id end
local function gear(spec, phase, key) return SP.GearList(spec, phase, key) end
for _, faction in ipairs({ "Horde", "Alliance" }) do
    for _, spec in ipairs(SP.GearSpecs) do
        for _, phase in ipairs({ "pre", "raid" }) do
            local lists = SP.Gear[faction][spec][phase]
            check(type(lists.lead) == "number", "weapon comparison")
            for _, key in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 15, 16, 17, 18, 19 }) do
                local last, free = math.huge, 0
                for _, entry in ipairs(lists[key] or {}) do
                    check(entry[2] <= last, "best first")
                    last = entry[2]
                    if not SP.Gear.gates[entry[1]] then free = free + 1 end
                    check(SP.Gear.items[entry[1]], "item " .. entry[1] .. " with name and source")
                end
                check(free >= (key == 11 and 2 or key == 13 and 2 or 1), faction .. " " .. spec .. " " .. phase .. " has slot " .. key)
            end
        end
    end
end
check(SP.GearSpec() == "Enhancement" and SP.GearPhase() == "pre", "gear starts with Enhancement before raids")
SP.OpenWindow("gear")
check(ShamanPilotGearSheet.shown and ShamanPilotGear1_1.item == gear("Enhancement", "pre", 1)[1], "head slot shows the best item")
SP.db.gearSpec = "Restoration"
SP.RenderWindow()
check(ShamanPilotGear1_1.item == gear("Restoration", "pre", 1)[1], "another tree, whatever the talents")
SP.db.gearPhase = "raid"
check(#gear("Elemental", "raid", 11) >= 2, "rings with raids")
SP.db.gearPhase, SP.db.gearSpec = "pre", "Enhancement"
local rings = gear("Enhancement", "pre", 11)
wornItems = { [11] = rings[2], [12] = rings[1], [1] = gear("Enhancement", "pre", 1)[3] }
SP.RenderWindow()
check(ShamanPilotGear11_1.note.text:find("angelegt") and ShamanPilotGear11_2.note.text:find("angelegt"), "both rings found, in any order")
check(ShamanPilotGear1_1.note.text:find("du trägst Platz 3"), "third best helmet worn, got " .. ShamanPilotGear1_1.note.text)
check(SP.GearProgress("Enhancement", "pre") == 2, "two of the best worn")
wornItems[16] = gear("Enhancement", "pre", 19)[1]
check(SP.GearProgress("Enhancement", "pre") == 3, "a two-hander counts for the weapons")
wornItems[16] = gear("Enhancement", "pre", 16)[1]
check(SP.GearProgress("Enhancement", "pre") == 2, "one weapon without the other does not")
bags[gear("Enhancement", "pre", 2)[1]] = 1
SP.RenderWindow()
check(ShamanPilotGear2_1.note.text:find("in Tasche oder Bank"), "in the bags")
check(SP.GearSources(22267)[1] == "Gebiet1583: General Drakkisath", "drop, got " .. tostring(SP.GearSources(22267)[1]))
check(SP.GearSources(275981)[1]:find("^Ruf: The Watchers"), "reputation, got " .. tostring(SP.GearSources(275981)[1]))
ShamanPilotGear7_1.scripts.OnClick(ShamanPilotGear7_1)
check(SP.PickedGearSlot().key == 7, "a click picks the slot")
-- profession items only for those who can use them
local realGear, skills = SP.Gear, {}
SP.Gear = { items = {}, areas = {}, gates = { [71] = { "wear", 202, 225 }, [72] = { "craft", 165, 300 } }, Horde = { Enhancement = { pre = {
    lead = 2.4, [1] = { { 71, .6 }, { 72, .3 }, { 73, 0 }, { 74, -1.3 }, { 75, -2 } }, [11] = { { 81, 0 }, { 82, 0 }, { 83, -.5 } } } } } }
GetProfessions = function() return skills[1] and 1, nil, skills[2] and 2 end
GetProfessionInfo = function(i) return skills[i][3], nil, skills[i][2], 300, 0, 0, skills[i][1] end
check(gear("Enhancement", "pre", 1)[1] == 73 and #gear("Enhancement", "pre", 1) == 3, "nothing for professions you do not have")
check(SP.GearLoss("Enhancement", "pre", 1, 1) == nil and SP.GearLoss("Enhancement", "pre", 1, 2) == "-1,3 %", "loss in percent, got " .. tostring(SP.GearLoss("Enhancement", "pre", 1, 2)))
check(SP.GearLoss("Enhancement", "pre", 11, 2) == nil and SP.GearLoss("Enhancement", "pre", 11, 3) == "-0,5 %", "both rings belong to the outfit")
skills = { { 202, 200, "Ingenieurskunst" } }
check(gear("Enhancement", "pre", 1)[1] == 73, "not enough skill to wear it")
skills = { { 202, 225, "Ingenieurskunst" } }
check(gear("Enhancement", "pre", 1)[1] == 71 and SP.GearLoss("Enhancement", "pre", 1, 2) == "-0,6 %", "goggles for an engineer")
skills = { nil, { 165, 1, "Lederverarbeitung" } }
GetProfessions = function() return nil, 2 end
check(gear("Enhancement", "pre", 1)[1] == 72, "bound to its maker: the profession is enough")
C_TooltipInfo = { GetItemByID = function(id) return { lines = { { leftText = "Ding" }, { leftText = id == 72 and "Requires Engineering (300)" or "Kopf" } } } end }
check(gear("Enhancement", "pre", 1)[1] == 73, "the game's own tooltip has the last word")
local better, lead = SP.GearWeapons("Enhancement", "pre")
check(better == "two" and lead == 2.4, "two-hander ahead")
SP.Gear, GetProfessions, GetProfessionInfo, C_TooltipInfo = realGear, nil, nil, nil
SP.RenderWindow()
SP.OpenWindow("totems")
check(not ShamanPilotGearSheet.shown, "sheet only on its page")

-- swing timer: the client reports the blow, the bar counts to the next one
do
    local realTime, realTarget, realAttack, realInfo = GetTime, UnitExists, UnitCanAttack, C_Spell.GetSpellInfo
    local clock, reach = 500, true
    GetTime = function() return clock end
    UnitExists = function(unit) return unit == "target" end
    UnitCanAttack = function() return true end
    C_SwingTimer = { IsTargetWithinSwingRange = function() return reach end }
    C_Spell.GetSpellInfo = function() return { castTime = 2000 } end
    local bolt = SP.BestSpell
    SP.BestSpell = function(name) return name == "Lightning Bolt" and 403 or bolt(name) end
    SP.RefreshSwing()
    check(not ShamanPilotSwing.shown, "no bar before the first blow")
    core.scripts.OnEvent(core, "PLAYER_SWING", 3.5, 0)
    clock = 501
    SP.RefreshSwing()
    local left, length = SP.SwingTiming()
    check(ShamanPilotSwing.shown and left == 2.5 and length == 3.5, "a second into the swing")
    check(ShamanPilotSwing.time.text == "2,5 s" and ShamanPilotSwing.label.text == "Nächster Schlag", "time left, got " .. tostring(ShamanPilotSwing.time.text))
    check(ShamanPilotSwing.mark.shown and math.abs(ShamanPilotSwing.zone.width - 200 * 1.5 / 3.5) < .01, "a bolt fits in the first 1.5 s")
    -- shock and Stormstrike beside the bar
    local realKnows, realCooldown, realObject, cooling = SP.Knows, C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, {}
    SP.Knows = function(id) return id == 17364 or id == 8042 or id == 8050 end
    C_Spell.GetSpellCooldown = function(id) return cooling[id] or { isActive = false } end
    C_Spell.GetSpellCooldownDuration = function(id) return { id } end
    SP.BestSpell = function(name) return name == "Lightning Bolt" and 403 or bolt(name) end
    clock = 501.2
    SP.RefreshSwing()
    local shock, storm = ShamanPilotSwing.shock, ShamanPilotSwing.storm
    check(shock.shown and shock.spell == 8042 and storm.shown and not storm.cooling, "both ready, Earth Shock first")
    SP.ShockCast(8050)
    cooling[8050], cooling[17364] = { isActive = true, isOnGCD = false }, { isActive = true, isOnGCD = true }
    clock = 501.4
    SP.RefreshSwing()
    check(shock.spell == 8050 and shock.cooling and shock.cooldown.shown, "the shock cast last, on cooldown")
    check(not storm.cooling, "the global cooldown does not count")
    cooling[8050] = nil
    clock = 501.6
    SP.RefreshSwing()
    check(not shock.cooling and not shock.cooldown.shown, "ready again")
    SP.db.swingSpells = false
    clock = 501.8
    SP.RefreshSwing()
    check(not shock.shown and not storm.shown, "icons switched off")
    SP.db.swingSpells = true
    SP.Knows, C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration = realKnows, realCooldown, realObject
    clock = 501
    core.scripts.OnEvent(core, "PLAYER_SWING", 2, 1)
    check(select(2, SP.SwingTiming()) == 3.5, "only the main hand counts")
    reach = false
    SP.RefreshSwing()
    check(ShamanPilotSwing.label.text == "Zu weit weg", "out of reach")
    reach, clock = true, 504
    SP.RefreshSwing()
    check(ShamanPilotSwing.label.text == "Schlagbereit" and ShamanPilotSwing.time.text == "", "the blow is due")
    clock = 511
    SP.RefreshSwing()
    check(not ShamanPilotSwing.shown, "gone when you stopped fighting")
    core.scripts.OnEvent(core, "PLAYER_SWING", 1.5, 0)
    SP.RefreshSwing()
    check(ShamanPilotSwing.shown and not ShamanPilotSwing.mark.shown, "no mark when a bolt never fits")
    core.scripts.OnEvent(core, "PLAYER_EQUIPMENT_CHANGED", 1)
    check(SP.SwingTiming(), "a new helmet changes nothing")
    core.scripts.OnEvent(core, "PLAYER_EQUIPMENT_CHANGED", 16)
    check(not SP.SwingTiming(), "a new weapon starts over")
    core.scripts.OnEvent(core, "PLAYER_SWING", 3, 0)
    SP.db.swing = false
    SP.RefreshSwing()
    check(not ShamanPilotSwing.shown, "switched off")
    SP.db.swing = true
    local oldSecret, oldSpeed = issecretvalue, UnitAttackSpeed
    issecretvalue = function(value) return value == "secret" end
    UnitAttackSpeed = function() return 3.2 end
    SP.ResetSwing()
    core.scripts.OnEvent(core, "PLAYER_SWING", "secret", "secret")
    UnitAttackSpeed = function() return "secret" end
    check(select(2, SP.SwingTiming()) == 3.2, "hidden numbers: the speed of the weapon")
    clock = clock + 3
    core.scripts.OnEvent(core, "PLAYER_SWING", "secret", "secret")
    check(select(2, SP.SwingTiming()) == 3.2, "and the last one known when that is hidden too")
    issecretvalue, UnitAttackSpeed = oldSecret, oldSpeed
    SP.SwingDebug()
    SP.ResetSwing()
    SP.db.swingPosition = nil
    local anchor
    ShamanPilotSwing.SetPoint = function(_, _, to) anchor = to end
    SP.PlaceSwing()
    ShamanPilotSwing.SetPoint = nil
    check(anchor == ShamanPilotTotemBar, "sits on the totem bar, not behind the action bars")
    SP.db.lockBar = true
    local mouse
    ShamanPilotSwing.EnableMouse = function(_, on) mouse = on end
    SP.PreviewSwing()
    check(mouse == true, "can be dragged while you look at it")
    clock = clock + 13
    SP.RefreshSwing()
    check(mouse == false, "and lets clicks through afterwards")
    ShamanPilotSwing.EnableMouse = nil
    SP.db.lockBar = false
    SP.db.swing = true
    core.scripts.OnEvent(core, "PLAYER_LEAVE_COMBAT")
    SP.PreviewSwing()
    check(ShamanPilotSwing.shown, "preview")
    clock = 530
    SP.RefreshSwing()
    GetTime, UnitExists, UnitCanAttack, C_Spell.GetSpellInfo, C_SwingTimer, SP.BestSpell = realTime, realTarget, realAttack, realInfo, nil, bolt
    SP.OpenWindow("settings")
end

-- every German text has its key, every key used in the code has its German text
local files = { "Alerts", "AutoSet", "Balance", "Bar", "Compact", "Core", "Gear", "Radar", "Scan", "Swing", "Totems", "Trainer", "WeaponBar", "Weapons", "Window" }
for _, name in ipairs(files) do
    local source = assert(io.open(root .. "/ShamanPilot/" .. name .. ".lua")):read("*a")
    for key in source:gmatch('[^%w]L%("(.-[^\\])"%)') do
        key = key:gsub('\\"', '"')
        check(SP.Translations.deDE[key], name .. " has German for: " .. key)
    end
end
for _, step in ipairs(SP.Milestones()) do check(SP.Translations.deDE[step.text], "milestone translated: " .. step.text) end

-- after an update without a restart the new files are missing: no errors then
local old, keep = { "CreateRadar", "PlaceRadar", "CreateBalance", "PlaceBalance", "BillCast", "BalanceStart", "BalanceEnd", "TotemLost", "CheckPlace", "CheckBoss", "AutoAfterCombat", "AutoSet", "GroupInRange", "HideGearSheet", "CreateSwing", "PlaceSwing", "RecordSwing", "ResetSwing", "ShockCast" }, {}
for _, name in ipairs(old) do keep[name] = SP[name] SP[name] = nil end
core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD")
core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
cast(3599)
core.scripts.OnEvent(core, "PLAYER_TARGET_CHANGED")
core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
SP.SettingsChanged()
SP.RefreshCompact()
SP.OpenWindow("settings")
SP.OpenWindow("enemies")
for name, fn in pairs(keep) do SP[name] = fn end

-- Second look at the totems: moved ones, short ones in a fight, death, loading screens, texts
do
    local here, dead, errorNow = { 0, 0 }, false, nil
    local old = { UnitPosition, UnitIsDeadOrGhost, GetTotemInfo, issecretvalue, UIErrorsFrame, C_Spell.GetSpellDescription, C_Timer }
    local timers = {}
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = old[7].NewTicker, NewTimer = old[7].NewTimer }
    local function run() local list = timers timers = {} for _, fn in ipairs(list) do fn() end end
    UnitPosition = function() return here[2], here[1], 0, 1 end
    UnitIsDeadOrGhost = function() return dead end
    UIErrorsFrame = { AddMessage = function(_, text) errorNow = text end }
    C_Spell.GetSpellDescription = function(id)
        return ({ [8177] = "Redirects one harmful spell every 10 seconds to itself. Lasts 45 sec.", [8071] = "30 yards. Lasts 5 min.",
            [2484] = "Slows within 10 yards. Lasts 45 sec." })[id] or ""
    end
    SP.db.totemDurations = {}
    SP.ResetTotems()
    check(SP.TotemLasts(8177) == 45, "Grounding lasts 45 seconds, not 10: " .. SP.TotemLasts(8177))
    issecretvalue = function(value) return value == "secret" end
    GetTotemInfo = function() return "secret" end
    SP.TotemCast(8071)
    here = { 60, 0 }
    check(SP.TotemDistance(2) == 60, "sixty yards away")
    now = now + 5
    SP.TotemCast(SP.TOTEMIC_CALL)
    check(SP.TotemDistance(2) == 0, "Totemic Call brings them along")
    core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2) run()
    check(SP.TotemState(2).active and errorNow == nil, "and they still stand")
    -- a short totem that simply ran out after the fight
    now = now + 10
    SP.TotemCast(2484)
    now = now + 46
    GetTotemInfo = function() return false, "", 0, 0 end
    core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2) run()
    check(errorNow == nil, "running out is no destruction: " .. tostring(errorNow))
    -- death takes all of them
    GetTotemInfo = function() return "secret" end
    SP.TotemCast(8071)
    now, dead = now + 5, true
    core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2) run()
    check(errorNow == nil, "nobody destroyed the totems of a dead shaman")
    dead = false
    -- a loading screen in between
    SP.TotemCast(8071)
    now = now + 5
    core.scripts.OnEvent(core, "PLAYER_TOTEM_UPDATE", 2)
    SP.ResetTotems() run()
    check(errorNow == nil, "a loading screen destroys nothing")
    UnitPosition, UnitIsDeadOrGhost, GetTotemInfo, issecretvalue, UIErrorsFrame, C_Spell.GetSpellDescription, C_Timer = old[1], old[2], old[3], old[4], old[5], old[6], old[7]
    SP.ResetTotems()
end

-- Maelstrom Weapon and instant spells: read from cast time and mana cost in a fight
do
    local real = { C_Spell.GetSpellInfo, C_Spell.GetSpellPowerCost, C_UnitAuras.GetPlayerAuraBySpellID, C_Secrets.ShouldSpellAuraBeSecret, SP.BestSpell, SP.Knows, SP.SpellCooling, C_SpellActivationOverlay }
    local ids = { ["Lightning Bolt"] = 403, ["Healing Wave"] = 331, ["Chain Lightning"] = 421, ["Earth Shock"] = 8042 }
    local base = { [403] = { 2000, 50 }, [331] = { 2500, 80 }, [421] = { 1500, 120 }, [8042] = { 0, 60 } }
    local talents = { [408498] = true, [16164] = true }
    local ends
    local stacks, haste, swift, clear, cooling, listed, blocked = 0, 1, false, false, {}, true, false
    SP.BestSpell = function(name) return ids[name] end
    SP.Knows = function(id) return talents[id] == true end
    SP.SpellCooling = function(id) return cooling[id] == true end
    C_Spell.GetSpellInfo = function(id)
        if blocked then return nil end
        local cast = base[id][1] * haste
        if id == 403 then cast = cast * (1 - .2 * stacks) end
        if swift then cast = 0 end
        return { castTime = math.floor(cast + .5) }
    end
    C_Spell.GetSpellPowerCost = function(id)
        if blocked then return nil end
        local cost = base[id][2]
        if id == 403 then cost = cost * (1 - .2 * stacks) end
        if clear and id ~= 331 then cost = 0 end
        cost = math.floor(cost + .5)
        if cost == 0 and not listed then return nil end
        return { { type = 0, cost = cost } }
    end
    local secret = false
    C_Secrets.ShouldSpellAuraBeSecret = function() return secret end
    C_UnitAuras.GetPlayerAuraBySpellID = function(id)
        if secret then error("Auras cannot be accessed") end
        if id == 408505 and stacks > 0 then return { applications = stacks, expirationTime = ends } end
    end
    local function look() ShamanPilotProcWatch.scripts.OnUpdate(ShamanPilotProcWatch, .2) end
    local procs = ShamanPilotProcs

    combat = false
    look()
    check(not procs.shown, "no stacks out of a fight: nothing to see")
    stacks = 2
    check(SP.MaelstromStacks() == 2, "out of a fight the buff itself counts")
    -- in the fight only price and cast time are left; the price learned with two stacks holds
    combat, secret = true, true
    for _, count in ipairs({ 2, 3, 1, 4, 0, 5 }) do
        stacks = count
        check(SP.MaelstromStacks() == count, count .. " stacks from the price, got " .. tostring(SP.MaelstromStacks()))
    end
    look()
    check(procs.shown and procs.track.shown and procs.icons[1].shown and procs.icons[1].spell == 403 and not procs.icons[2].shown, "five stacks: Lightning Bolt lights up")
    listed = false
    check(SP.MaelstromStacks() == 5, "a free spell without a price is five stacks too")
    stacks, haste = 3, .7
    check(SP.MaelstromStacks() == 3, "haste does not disturb the count")
    look()
    check(procs.shown and procs.track.shown and not procs.icons[1].shown, "three stacks: boxes, no icon")
    haste, clear = 1, true
    check(SP.MaelstromStacks() == 3 and SP.IsClearcasting(), "Clearcasting: the cast time counts the stacks")
    look()
    check(procs.icons[1].shown and procs.icons[1].spell == 16246 and procs.icons[1].text.text == "gratis", "Clearcasting shows as free")
    clear, listed, swift, stacks = false, true, true, 2
    check(SP.MaelstromStacks() == 2, "Nature's Swiftness is no stack")
    check(#SP.InstantSpells() == 3, "Nature's Swiftness: every spell with a cast time")
    cooling[421] = true
    check(#SP.InstantSpells() == 2, "not the one on cooldown")
    cooling[421], swift, stacks = nil, false, 0
    look()
    check(procs.shown and procs.track.shown and not procs.icons[1].shown, "in a fight the empty boxes stay")
    -- the time left: 30 seconds from every new stack
    stacks = 1
    look()
    check(procs.time.text == "30", "a first stack: 30 seconds, got " .. tostring(procs.time.text))
    now = now + 10
    look()
    check(procs.time.text == "20", "it runs down")
    stacks = 2
    look()
    check(procs.time.text == "30", "a new stack starts it over")
    now = now + 26
    look()
    check(procs.time.text == "4", "the last seconds")
    stacks = 5
    look()
    now = now + 12
    look()
    check(procs.shine.shown and procs.blinking, "five stacks: the boxes blink")
    SP.db.maelstromBlink = false
    look()
    check(not procs.shine.shown and procs.track.shown, "the blinking can be off")
    SP.db.maelstromBlink = true
    look()
    check(procs.shine.shown, "and on again")
    check(procs.time.text == "18+" and procs.icons[1].time.text == "18+", "five stacks: at least this long, got " .. tostring(procs.time.text))
    now = now + 20
    look()
    check(procs.time.text == "" and procs.icons[1].shown, "still there after 30 seconds: no number rather than a wrong one")
    stacks = 1
    look()
    check(procs.time.text == "30" and not procs.icons[1].shown, "used and a new stack at once: starts over")
    check(not procs.shine.shown and not procs.blinking, "used: no more blinking")
    stacks = 0
    look()
    check(procs.time.text == "", "gone: no number")
    -- Clearcasting lasts 15 seconds; a new one right after a shock starts over
    clear = true
    look()
    now = now + 6
    look()
    check(procs.icons[1].spell == 16246 and procs.icons[1].time.text == "9", "Clearcasting: nine seconds left, got " .. tostring(procs.icons[1].time.text))
    SP.ProcCast(331)
    look()
    check(procs.icons[1].time.text == "9", "a heal does not use it up")
    SP.ProcCast(8042)
    look()
    check(procs.icons[1].time.text == "15", "a new one after a shock")
    clear = false
    look()
    -- out of a fight the client tells the time, and the fight goes on from there
    combat, secret, stacks, ends = false, false, 5, now + 22
    look()
    check(procs.time.text == "22", "read from the buff: exact, no plus")
    combat, secret = true, true
    now = now + 2
    look()
    check(procs.time.text == "20+", "the fight goes on from there")
    stacks = 0
    look()
    -- the client gives nothing at all: no guess, only its own signal
    blocked = true
    look()
    check(SP.MaelstromStacks() == nil and not procs.shown, "nothing readable, nothing shown")
    C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return id == 403 end }
    look()
    check(procs.shown and not procs.track.shown and procs.icons[1].spell == 403, "the client's own signal still counts")
    C_SpellActivationOverlay, blocked = nil, false
    talents[408498] = nil
    check(SP.MaelstromStacks() == nil, "no boxes without the talent")
    talents[408498] = true
    stacks = 5
    SP.db.maelstrom, SP.db.procs = false, false
    look()
    check(not procs.shown, "both off: nothing")
    SP.PreviewProcs()
    check(not procs.shown, "no preview while it is off")
    SP.db.maelstrom, SP.db.procs = true, true
    SP.ProcDebug()
    combat, secret, stacks = false, false, 0
    SP.PreviewProcs()
    check(procs.shown, "preview")
    now = now + 13
    look()
    check(not procs.shown, "preview ends")
    C_Spell.GetSpellInfo, C_Spell.GetSpellPowerCost, C_UnitAuras.GetPlayerAuraBySpellID, C_Secrets.ShouldSpellAuraBeSecret, SP.BestSpell, SP.Knows, SP.SpellCooling, C_SpellActivationOverlay = real[1], real[2], real[3], real[4], real[5], real[6], real[7], real[8]
    SP.OpenWindow("settings")
end

-- The set chosen in combat: "Drop all" has the new totems ready as a sequence, and Riptide is a talent
check(ShamanPilotBarDropAll:GetAttribute("turn1") and ShamanPilotBarDropAll:GetAttribute("turn1"):find("^/castsequence"), "a sequence for every set")
check(SP.Entry("Riptide").talent and SP.Entry("Mana Tide Totem").ranks[1][1] == 16190 and SP.Entry("Fire Nova") and SP.Entry("Totemic Call"), "spells trainers and talents teach")
SP.db.testSpot = { "CENTER", "CENTER", 100, 50 }
SP.KeepSpot("testSpot", 1, 2)
check(SP.db.testSpot[3] == 50 and SP.db.testSpot[4] == 25, "twice the size, half the offset: it stays")
SP.db.testSpot = nil

-- the way to the tier sets, part of the gear tab
do
    local function sees(text)
        for _, frame in ipairs(frames) do
            if type(frame.title) == "table" and type(frame.detail) == "table" and frame.shown then
                for _, label in ipairs({ frame.title, frame.detail, frame.value }) do
                    if type(label) == "table" and label.shown ~= false and type(label.text) == "string" and label.text:find(text, 1, true) then return true end
                end
            end
        end
    end
    local labels = { path = "Tier 0,5", materials = "Materialien", tier1 = "Tier 1" }
    for _, spec in ipairs(SP.GearSpecs) do
        SP.db.gearSpec = spec
        assert(loadfile(root .. "/tests/sets.lua"))(SP, {
            folder = root .. "/ShamanPilot", visible = sees,
            same = { ["Tier 1"] = true, ["Magma Lord Bokk"] = true, ["Lord Incendius"] = true, ["Pyroguard Emberseer"] = true, ["Orcs"] = true },
            open = function(view)
                SP.OpenWindow("gear")
                headerTab(labels[view]).run()
            end,
            press = function(text)
                for _, frame in ipairs(frames) do
                    if type(frame.title) == "table" and type(frame.title.text) == "string" and frame.title.text:find(text, 1, true) == 1 and frame.shown and frame.action then
                        return frame.scripts.OnClick(frame)
                    end
                end
            end,
        })
    end
    SP.db.gearSpec = "Elemental"
    SP.OpenWindow("gear")
    headerTab("Tier 0,5").run()
    check(sees("Bindings of The Five Thunders"), "Elemental pieces")
    SP.db.gearSpec = "Enhancement"
    SP.RenderWindow()
    check(sees("Bands of The Five Thunders"), "Enhancement pieces")
    SlashCmdList.SHAMANPILOT("tier")
    check(sees("29 Quests erledigt"), "slash command")
    SP.OpenWindow("settings")
end

-- Spanish: the esES file fills a table for esES and esMX, with every German key
for _, code in ipairs({ "esES", "esMX" }) do
    local saved = GetLocale
    GetLocale = function() return code end
    local probe = { Translations = {} }
    assert(loadfile(root .. "/ShamanPilot/Locales/esES.lua"))("ShamanPilot", probe)
    assert(loadfile(root .. "/ShamanPilot/Locales/deDE.lua"))("ShamanPilot", probe)
    GetLocale = saved
    local spanish = probe.Translations[code]
    check(spanish ~= nil and probe.Translations.deDE == nil, code .. " loads Spanish only")
    for key, german in pairs(SP.Translations.deDE) do
        local text = spanish and spanish[key]
        check(text ~= nil, code .. " has " .. key)
        if text then
            local a, b = {}, {}
            for spec in key:gmatch("%%[%d%.]*[dsf]") do a[#a + 1] = spec end
            for spec in text:gmatch("%%[%d%.]*[dsf]") do b[#b + 1] = spec end
            check(table.concat(a) == table.concat(b), code .. " keeps the placeholders of " .. key)
        end
    end
end
check(SP.L("Totems") == "Totems" and SP.L("Earth") == "Erde", "German still active")

if failures > 0 then error(failures .. " checks failed") end
-- using the game's world map from an addon taints it: no file of ours may touch it
do
    local files = 0
    for entry in io.lines("ShamanPilot/ShamanPilot.toc") do
        local file = entry:match("^([^#%s].-%.lua)%s*$")
        if file then
            file = "ShamanPilot/" .. file:gsub("\\", "/")
            files = files + 1
            for line in io.lines(file) do
                local code = line:gsub("%-%-.*", "")
                assert(not (code:find("WorldMapFrame", 1, true) or code:find("ToggleWorldMap", 1, true)
                    or code:find("OpenWorldMap", 1, true)), file .. " uses the world map: " .. line)
            end
        end
    end
    assert(files > 5, "files read from the TOC")
end
print("PASS ShamanPilot tests")
