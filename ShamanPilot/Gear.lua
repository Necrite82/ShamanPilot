local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L
local unpack = unpack or table.unpack

-- The gear sheet: every slot around your shaman with the best item for level
-- 60, before raids and with raids, for the talent tree you pick. It does not
-- look at your own talents. The ranks come from simulated fights with whole
-- outfits (tools/build_gear.py).
SP.GearSpecs = { "Elemental", "Enhancement", "Restoration" }
local HEIGHT, SIDE, ROW = 358, 190, 42

-- key is the slot in the data, n the place in its list (rings and trinkets have two)
local LEFT = {
    { key = 1, n = 1, worn = { 1 }, name = "HEADSLOT" }, { key = 2, n = 1, worn = { 2 }, name = "NECKSLOT" },
    { key = 3, n = 1, worn = { 3 }, name = "SHOULDERSLOT" }, { key = 15, n = 1, worn = { 15 }, name = "BACKSLOT" },
    { key = 5, n = 1, worn = { 5 }, name = "CHESTSLOT" }, { key = 9, n = 1, worn = { 9 }, name = "WRISTSLOT" },
    { key = 16, n = 1, worn = { 16 }, name = "MAINHANDSLOT" }, { key = 17, n = 1, worn = { 17 }, name = "SECONDARYHANDSLOT" },
}
local RIGHT = {
    { key = 10, n = 1, worn = { 10 }, name = "HANDSSLOT" }, { key = 6, n = 1, worn = { 6 }, name = "WAISTSLOT" },
    { key = 7, n = 1, worn = { 7 }, name = "LEGSSLOT" }, { key = 8, n = 1, worn = { 8 }, name = "FEETSLOT" },
    { key = 11, n = 1, worn = { 11, 12 }, name = "FINGER0SLOT" }, { key = 11, n = 2, worn = { 11, 12 }, name = "FINGER0SLOT" },
    { key = 13, n = 1, worn = { 13, 14 }, name = "TRINKET0SLOT" }, { key = 13, n = 2, worn = { 13, 14 }, name = "TRINKET0SLOT" },
}
local RELIC = { key = 18, n = 1, worn = { 18 }, name = "RELICSLOT" }
local TWO_HAND = { key = 19, n = 1, worn = { 16 }, name = "INVTYPE_2HWEAPON" }

local FALLBACK = {
    HEADSLOT = "Head", NECKSLOT = "Neck", SHOULDERSLOT = "Shoulders", BACKSLOT = "Back", CHESTSLOT = "Chest", WRISTSLOT = "Wrist",
    MAINHANDSLOT = "Main hand", SECONDARYHANDSLOT = "Off hand", HANDSSLOT = "Hands", WAISTSLOT = "Waist", LEGSSLOT = "Legs",
    FEETSLOT = "Feet", FINGER0SLOT = "Ring", TRINKET0SLOT = "Trinket", INVTYPE_2HWEAPON = "Two-hand", RELICSLOT = "Totem",
}

function SP.GearSlotName(slot)
    return SP.Text(_G[slot.name]) or FALLBACK[slot.name]
end

function SP.GearSpec()
    for _, spec in ipairs(SP.GearSpecs) do
        if SP.db.gearSpec == spec then return spec end
    end
    return "Enhancement"
end

function SP.GearPhase()
    return SP.db.gearPhase == "raid" and "raid" or "pre"
end

----------------------------------------------------------------------
-- professions: what this character can wear or make
----------------------------------------------------------------------

-- skill line -> rank, and the same by the name the game shows
local function professions()
    local lines, names = {}, {}
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return lines, names end
    for _, index in pairs({ GetProfessions() }) do
        local ok, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, index)
        if ok then
            rank = Number(rank) or 0
            if Number(line) then lines[line] = rank end
            if SP.Text(name) then names[name] = rank end
        end
    end
    return lines, names
end

-- "Requires Engineering (300)" in the game's own words, as a pattern
local function skillPattern()
    local text = SP.Text(ITEM_MIN_SKILL) or "Requires %s (%d)"
    text = text:gsub("%%%d%$", "%%"):gsub("([%(%)%.%-%+%[%]%^%$%?%*])", "%%%1")
    return "^" .. text:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
end

local asksFor = {} -- item -> profession and rank from its tooltip, or false

local function tooltipSkill(id)
    if asksFor[id] ~= nil then return asksFor[id] end
    local data = Call(C_TooltipInfo and C_TooltipInfo.GetItemByID, id)
    if type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines < 2 then return false end
    local pattern = skillPattern()
    asksFor[id] = false
    for _, line in ipairs(data.lines) do
        local name, rank = (SP.Text(line.leftText) or ""):match(pattern)
        if name then asksFor[id] = { name, tonumber(rank) } end
    end
    return asksFor[id]
end

-- Profession items only for those who can use them: one that needs the skill
-- to be worn (most of engineering) with enough skill, one that is bound to its
-- maker with the profession. Crafted items anybody can buy and wear are free.
function SP.GearAllowed(id)
    local lines, names = professions()
    local gate = SP.Gear.gates[id]
    if gate then
        local rank = lines[gate[2]]
        if not rank or gate[1] == "wear" and rank < gate[3] then return false, gate end
    end
    local needs = tooltipSkill(id)
    if needs and (names[needs[1]] or -1) < needs[2] then return false, gate end
    return true, gate or needs or nil
end

-- The list of a slot for this character: { item, what the whole outfit loses
-- with it in percent }, best first. The first one or two make up the outfit.
function SP.GearRanks(spec, phase, key)
    local faction = SP.Text(Call(UnitFactionGroup, "player")) == "Alliance" and "Alliance" or "Horde"
    local data = SP.Gear[faction][spec][phase]
    local list = {}
    for _, entry in ipairs(data[key] or {}) do
        if SP.GearAllowed(entry[1]) then list[#list + 1] = entry end
    end
    return list
end

function SP.GearList(spec, phase, key)
    local list = {}
    for index, entry in ipairs(SP.GearRanks(spec, phase, key)) do
        if index <= 3 then list[index] = entry[1] end
    end
    return list
end

-- what an item costs against the best for its place, as text: "-1.3 %"
function SP.GearLoss(spec, phase, key, rank)
    local list = SP.GearRanks(spec, phase, key)
    local pair = key == 11 or key == 13
    local base = list[pair and math.min(2, #list) or 1]
    if rank == 1 or pair and rank == 2 or not list[rank] or not base then return end
    local loss = math.max(0, base[2] - list[rank][2])
    local text = loss < .05 and L("as good") or string.format("-%.1f %%", loss)
    return SP.DecimalComma and SP.DecimalComma() and (text:gsub("(%d)%.(%d)", "%1,%2")) or text
end

-- which weapons do more here: "two", "one" or nothing when it makes no difference
function SP.GearWeapons(spec, phase)
    local faction = SP.Text(Call(UnitFactionGroup, "player")) == "Alliance" and "Alliance" or "Horde"
    local lead = SP.Gear[faction][spec][phase].lead or 0
    return lead > .3 and "two" or lead < -.3 and "one" or nil, math.abs(lead)
end

local function wornIn(slot)
    local list = {}
    for _, inventory in ipairs(slot.worn) do
        local id = Number(Call(GetInventoryItemID, "player", inventory))
        if id then list[id] = true end
    end
    return list
end

-- How one place stands: "worn", "bags", "close" (another of the best three is
-- worn, with its rank) or "open". Two-hand and one-hand share the main hand.
function SP.GearState(slot, spec, phase)
    local list = SP.GearList(spec, phase, slot.key)
    local target = list[slot.n]
    if not target then return nil, "open" end
    local worn = wornIn(slot)
    if worn[target] then return target, "worn" end
    if (Number(Call(C_Item and C_Item.GetItemCount, target, true)) or 0) > 0 then return target, "bags" end
    for rank, id in ipairs(list) do
        -- with two rings, the other ring's target is not this one's
        if worn[id] and (slot.key ~= 11 and slot.key ~= 13 or rank > 2) then return target, "close", rank end
    end
    return target, "open"
end

-- fourteen places, the relic and the weapons: one- or two-handed, whatever you carry
function SP.GearProgress(spec, phase)
    local done, places = 0, 0
    for _, side in ipairs({ LEFT, RIGHT }) do
        for _, slot in ipairs(side) do
            if slot.key ~= 16 and slot.key ~= 17 then
                places = places + 1
                local _, state = SP.GearState(slot, spec, phase)
                if state == "worn" then done = done + 1 end
            end
        end
    end
    places = places + 1
    local _, relic = SP.GearState(RELIC, spec, phase)
    if relic == "worn" then done = done + 1 end
    local _, main = SP.GearState(LEFT[7], spec, phase)
    local _, off = SP.GearState(LEFT[8], spec, phase)
    local _, two = SP.GearState(TWO_HAND, spec, phase)
    if two == "worn" or main == "worn" and off == "worn" then done = done + 1 end
    return done, places + 1
end

----------------------------------------------------------------------
-- items
----------------------------------------------------------------------

local asked = {}

-- name, quality color, icon and link; the client may need a moment for new items
function SP.GearItem(id)
    local data = SP.Gear.items[id]
    local name, link, quality = Call(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
    name = SP.Text(name)
    if not name and not asked[id] then
        asked[id] = true
        Call(C_Item and C_Item.RequestLoadItemDataByID, id)
    end
    quality = Number(quality) or data and data[2] or 1
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return {
        id = id, name = name or data and data[1] or ("#" .. id), link = SP.Text(link), level = data and data[3],
        icon = Call(C_Item and C_Item.GetItemIconByID, id) or 134400,
        r = color and color.r or .9, g = color and color.g or .9, b = color and color.b or .9,
    }
end

local STANDING = { [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }

local function areaName(area)
    if not area or area == 0 then return end
    return SP.Text(Call(C_Map and C_Map.GetAreaInfo, area)) or SP.Gear.areas[area]
end

-- where an item comes from, one line per way
function SP.GearSources(id)
    local data = SP.Gear.items[id]
    local lines = {}
    local mine = SP.Text(Call(UnitFactionGroup, "player")) == "Alliance" and 1 or 2
    for _, source in ipairs(data and data[4] or {}) do
        local kind, area, who, number, side = unpack(source)
        if side == 0 or side == mine then
            local place = areaName(area)
            local tail = place and (" (" .. place .. ")") or ""
            if kind == "d" then
                if who == "" then who = L("various enemies") end
                lines[#lines + 1] = place and (place .. ": " .. L(who)) or (L("Drop") .. ": " .. L(who))
            elseif kind == "q" then
                local title = SP.Text(Call(C_QuestLog and C_QuestLog.GetTitleForQuestID, number)) or who
                lines[#lines + 1] = L("Quest") .. ": " .. title .. tail
            elseif kind == "v" then
                lines[#lines + 1] = L("Vendor") .. ": " .. who .. tail
            elseif kind == "r" then
                local faction = Call(C_Reputation and C_Reputation.GetFactionDataByID, math.floor(number / 10))
                local name = type(faction) == "table" and SP.Text(faction.name) or who
                lines[#lines + 1] = L("Reputation") .. ": " .. name .. ", " .. (SP.Text(_G["FACTION_STANDING_LABEL" .. number % 10]) or STANDING[number % 10] or "")
            elseif kind == "c" then
                lines[#lines + 1] = L("Crafted") .. ": " .. L(who)
            elseif kind == "p" then
                lines[#lines + 1] = L("PvP reward")
            end
        end
    end
    return lines
end

----------------------------------------------------------------------
-- the sheet
----------------------------------------------------------------------

local white = "Interface\\Buttons\\WHITE8X8"
local STATES = {
    worn = { .35, .85, .5, "worn" }, bags = { .4, .7, 1, "in bags or bank" }, close = { .95, .78, .3, "wearing no. %d" }, open = { .3, .33, .38 },
}
local sheet
local places = {}
local picked = LEFT[1]

local function tooltip(self)
    if not self.item then return end
    SP.TooltipAt(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetItemByID, GameTooltip, self.item) then GameTooltip:SetText(SP.GearItem(self.item).name) end
    GameTooltip:AddLine(" ")
    for _, line in ipairs(SP.GearSources(self.item)) do GameTooltip:AddLine(line, .94, .82, .54, true) end
    GameTooltip:AddLine(L("Click: the best three for this slot. Shift click: link in chat."), .6, .65, .7, true)
    GameTooltip:Show()
end

function SP.GearClick(id)
    local item = SP.GearItem(id)
    if item.link and HandleModifiedItemClick and IsModifiedClick and IsModifiedClick("CHATLINK") then
        return HandleModifiedItemClick(item.link) and true or false
    end
    return false
end

local function place(slot, width)
    local button = CreateFrame("Button", "ShamanPilotGear" .. slot.key .. "_" .. slot.n, sheet, "BackdropTemplate")
    button:SetSize(width, ROW - 4)
    button:SetBackdrop({ bgFile = white, edgeFile = white, edgeSize = 1 })
    button.slot = slot
    button.edge = button:CreateTexture(nil, "BORDER")
    button.edge:SetSize(34, 34)
    button.edge:SetPoint("LEFT", 2, 0)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(30, 30)
    button.icon:SetPoint("CENTER", button.edge, "CENTER")
    button.icon:SetTexCoord(.08, .92, .08, .92)
    button.name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.name:SetPoint("TOPLEFT", button.edge, "TOPRIGHT", 6, -3)
    button.name:SetWidth(width - 46)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.note = button:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    button.note:SetPoint("TOPLEFT", button.name, "BOTTOMLEFT", 0, -4)
    button.note:SetWidth(width - 46)
    button.note:SetJustifyH("LEFT")
    button.note:SetWordWrap(false)
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnClick", function(self)
        if self.item and SP.GearClick(self.item) then return end
        picked = self.slot
        SP.RenderWindow()
        SP.ScrollWindow(HEIGHT - 120)
    end)
    places[#places + 1] = button
    return button
end

local function create(parent, width)
    sheet = CreateFrame("Frame", "ShamanPilotGearSheet", parent)
    sheet:SetSize(width, HEIGHT)
    for index, slot in ipairs(LEFT) do place(slot, SIDE):SetPoint("TOPLEFT", 0, -(index - 1) * ROW) end
    for index, slot in ipairs(RIGHT) do place(slot, SIDE):SetPoint("TOPRIGHT", 0, -(index - 1) * ROW) end
    local middle = width - 2 * SIDE - 16
    place(TWO_HAND, middle):SetPoint("TOP", 0, -6 * ROW)
    place(RELIC, middle):SetPoint("TOP", 0, -7 * ROW)
    sheet.phases = {}
    for index, phase in ipairs({ { "pre", "Before raids" }, { "raid", "With raids" } }) do
        local button = CreateFrame("Button", nil, sheet, "UIPanelButtonTemplate")
        button:SetSize(middle / 2 - 2, 22)
        button:SetPoint("TOP", (index == 1 and -1 or 1) * (middle / 4 + 1), 0)
        button:SetText(L(phase[2]))
        button:SetScript("OnClick", function()
            SP.db.gearPhase = phase[1]
            SP.RenderWindow()
        end)
        sheet.phases[phase[1]] = button
    end
    sheet.model = CreateFrame("PlayerModel", nil, sheet)
    sheet.model:SetSize(middle, 160)
    sheet.model:SetPoint("TOP", 0, -26)
    sheet.progress = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sheet.progress:SetPoint("TOP", 0, -190)
    sheet.pilot = CreateFrame("Button", nil, sheet, "UIPanelButtonTemplate")
    sheet.pilot:SetSize(middle, 22)
    sheet.pilot:SetPoint("TOP", 0, -212)
    sheet.pilot:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("GearPilot")
        GameTooltip:AddLine(L("Shows upgrades for your level now, with quests, dungeons and your own weights."), .8, .83, .86, true)
        GameTooltip:Show()
    end)
    sheet.pilot:SetScript("OnLeave", GameTooltip_Hide)
    sheet.pilot:SetText(L("Open GearPilot"))
    sheet.pilot:SetScript("OnClick", function()
        if type(GearPilotPro_OnAddonCompartmentClick) == "function" then GearPilotPro_OnAddonCompartmentClick() end
    end)
end

-- draw the sheet at a height of the page; returns the room it takes
function SP.ShowGearSheet(parent, width, y)
    if not sheet then create(parent, width) end
    sheet:ClearAllPoints()
    sheet:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
    if not sheet:IsShown() or not sheet.drawn then
        sheet.drawn = true
        pcall(sheet.model.SetUnit, sheet.model, "player")
    end
    sheet:Show()
    local spec, phase = SP.GearSpec(), SP.GearPhase()
    for key, button in pairs(sheet.phases) do button:SetEnabled(key ~= phase) end
    for _, button in ipairs(places) do
        local target, state, rank = SP.GearState(button.slot, spec, phase)
        local look = STATES[state]
        button.item = target
        local label = SP.GearSlotName(button.slot)
        if target then
            local item = SP.GearItem(target)
            button.icon:SetTexture(item.icon)
            button.name:SetText(item.name)
            button.name:SetTextColor(item.r, item.g, item.b)
        else
            button.icon:SetTexture(134400)
            button.name:SetText("–")
        end
        button.note:SetText(look[4] and (label .. " · " .. string.format(L(look[4]), rank)) or label)
        local gray = state == "open"
        button.note:SetTextColor(gray and .62 or look[1], gray and .65 or look[2], gray and .7 or look[3])
        button.edge:SetColorTexture(look[1], look[2], look[3], 1)
        button.icon:SetDesaturated(false)
        local on = button.slot == picked
        button:SetBackdropColor(on and .2 or .1, on and .16 or .09, on and .1 or .08, .88)
        button:SetBackdropBorderColor(on and .94 or .25, on and .82 or .22, on and .54 or .19, 1)
    end
    local done, all = SP.GearProgress(spec, phase)
    sheet.progress:SetText(string.format(L("%d of %d best items worn"), done, all))
    sheet.pilot:SetShown(type(GearPilotPro_OnAddonCompartmentClick) == "function")
    return HEIGHT
end

function SP.HideGearSheet()
    if sheet then sheet:Hide() end
end

function SP.PickedGearSlot()
    return picked
end

-- item names come in one after the other: draw again when they are there
local waiting = false
local events = CreateFrame("Frame", "ShamanPilotGearEvents")
pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
pcall(events.RegisterEvent, events, "PLAYER_EQUIPMENT_CHANGED")
events:SetScript("OnEvent", function(_, event, id)
    if not sheet or not sheet:IsShown() or waiting then return end
    if event == "GET_ITEM_INFO_RECEIVED" and not asked[id] then return end
    waiting = true
    C_Timer.After(.3, function()
        waiting = false
        if sheet:IsVisible() then SP.RenderWindow() end
    end)
end)
