local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- The totem radar: you in the middle, your totems with their range around you
-- and your group as dots. It needs positions, and the client hands those out
-- in the open world only. In dungeons, raids and battlegrounds there is no
-- radar; it says so once and leaves.
local SIZE, REACH = 160, 45 -- pixels across, yards from the middle to the edge
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local frame
local elapsed = 0
local noteUntil, previewUntil

-- totems that do something for your group; the others need no head count
local ALONE = {
    ["Searing Totem"] = true, ["Magma Totem"] = true, ["Fire Nova Totem"] = true, ["Earthbind Totem"] = true,
    ["Stoneclaw Totem"] = true, ["Sentry Totem"] = true,
}

local function position(unit)
    local north, west, _, map = Call(UnitPosition, unit)
    north, west, map = Number(north), Number(west), Number(map)
    if north and west and map then return north, west, map end
end

local function inInstance()
    local inside, kind = Call(IsInInstance)
    return inside == true and kind ~= "none"
end

-- How many of your group stand in a totem's range. Also in a raid only your
-- own group counts, which is what the party units are.
function SP.GroupInRange(slot)
    local spot, reach = SP.TotemSpot(slot)
    if not spot or not reach then return end
    local entry = SP.StandingTotem(slot)
    if entry and ALONE[entry.name] then return end
    local near, total = 0, 0
    for index = 1, 4 do
        local unit = "party" .. index
        if Call(UnitExists, unit) == true and Call(UnitIsConnected, unit) ~= false then
            local north, west, map = position(unit)
            if north then
                total = total + 1
                if map == spot.instance and math.sqrt((north - spot.y) ^ 2 + (west - spot.x) ^ 2) <= reach then near = near + 1 end
            end
        end
    end
    if total > 0 then return near, total end
end

-- from world coordinates to the radar: up is where you look
local function project(here, facing, north, west)
    local n, w = north - here.north, west - here.west
    local forward = n * math.cos(facing) + w * math.sin(facing)
    local right = n * math.sin(facing) - w * math.cos(facing)
    local scale = SIZE / 2 / REACH
    return right * scale, forward * scale
end
SP.RadarProject = project

local function atEdge(x, y)
    local far = math.sqrt(x * x + y * y)
    local limit = SIZE / 2 - 9
    if far <= limit then return x, y, false end
    return x / far * limit, y / far * limit, true
end

local function dot(index)
    local d = frame.dots[index]
    if not d then
        d = frame:CreateTexture(nil, "OVERLAY", nil, 3)
        d:SetTexture(CIRCLE)
        d:SetSize(9, 9)
        frame.dots[index] = d
    end
    return d
end

local function paint()
    local north, west, map = position("player")
    if not north then
        frame.note:SetText(L("No position right now."))
        return
    end
    frame.note:SetText("")
    local here = { north = north, west = west }
    local facing = Number(Call(GetPlayerFacing)) or 0
    local nx, ny = math.sin(facing), math.cos(facing)
    frame.compass:ClearAllPoints()
    frame.compass:SetPoint("CENTER", frame, "CENTER", nx * (SIZE / 2 - 8), ny * (SIZE / 2 - 8))
    local lines = {}
    for _, slot in ipairs(SP.SlotOrder) do
        local ring, icon = frame.rings[slot], frame.icons[slot]
        local spot, reach = SP.TotemSpot(slot)
        local shown = spot and spot.instance == map
        ring:SetShown(shown and reach ~= nil)
        icon:SetShown(shown == true)
        if shown then
            local x, y = project(here, facing, spot.y, spot.x)
            local color = SP.Elements[slot].color
            local out = SP.TotemOutOfRange(slot)
            if reach then
                local size = reach * SIZE / REACH
                ring:SetSize(size, size)
                ring:ClearAllPoints()
                ring:SetPoint("CENTER", frame, "CENTER", x, y)
                ring:SetVertexColor(out and .9 or color[1], out and .15 or color[2], out and .15 or color[3], .28)
            end
            local ix, iy, outside = atEdge(x, y)
            -- four totems dropped at once share a spot: fan their icons out
            local fan = ({ [2] = { -8, 8 }, [1] = { 8, 8 }, [3] = { -8, -8 }, [4] = { 8, -8 } })[slot]
            if outside then fan = { 0, 0 } end
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", frame, "CENTER", ix + fan[1], iy + fan[2])
            local state = SP.TotemState(slot)
            icon:SetTexture(state.spell and SP.SpellIcon(state.spell) or state.icon or SP.SpellIcon(SP.Elements[slot].spell))
            icon:SetAlpha(outside and .5 or 1)
            local near, total = SP.GroupInRange(slot)
            if near then lines[#lines + 1] = string.format("|cff%02x%02x%02x%d/%d|r", math.floor(color[1] * 255), math.floor(color[2] * 255), math.floor(color[3] * 255), near, total) end
        end
    end
    frame.count:SetText(table.concat(lines, "  "))
    local used = 0
    for index = 1, 4 do
        local unit = "party" .. index
        local n, w, other = nil, nil, nil
        if Call(UnitExists, unit) == true then n, w, other = position(unit) end
        if n and other == map then
            used = used + 1
            local d = dot(used)
            local x, y, outside = atEdge(project(here, facing, n, w))
            local _, class = Call(UnitClass, unit)
            local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            d:SetVertexColor(color and color.r or .9, color and color.g or .9, color and color.b or .9, outside and .45 or 1)
            d:ClearAllPoints()
            d:SetPoint("CENTER", frame, "CENTER", x, y)
            d:Show()
        end
    end
    for index = used + 1, #frame.dots do frame.dots[index]:Hide() end
end

-- made-up totems and friends, for the settings page
local EXAMPLE = { [2] = { -14, 10, 30 }, [1] = { 34, 26, 20 }, [3] = { -14, 10, 30 } }
local FRIENDS = { { -30, 30, "WARRIOR" }, { 12, -26, "PRIEST" }, { 48, 44, "MAGE" } }

local function paintExample()
    local scale = SIZE / 160
    for slot = 1, 4 do
        local ring, icon, spot = frame.rings[slot], frame.icons[slot], EXAMPLE[slot]
        ring:SetShown(spot ~= nil)
        icon:SetShown(spot ~= nil)
        if spot then
            local color = SP.Elements[slot].color
            local out = slot == 1
            ring:SetSize(spot[3] * SIZE / REACH, spot[3] * SIZE / REACH)
            ring:ClearAllPoints()
            ring:SetPoint("CENTER", frame, "CENTER", spot[1] * scale, spot[2] * scale)
            ring:SetVertexColor(out and .9 or color[1], out and .15 or color[2], out and .15 or color[3], .28)
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", frame, "CENTER", (spot[1] + (slot == 3 and -9 or slot == 2 and 9 or 0)) * scale, spot[2] * scale)
            icon:SetTexture(SP.SpellIcon(SP.Elements[slot].spell))
            icon:SetAlpha(1)
        end
    end
    for index, friend in ipairs(FRIENDS) do
        local d, color = dot(index), RAID_CLASS_COLORS and RAID_CLASS_COLORS[friend[3]]
        d:SetVertexColor(color and color.r or .9, color and color.g or .9, color and color.b or .9, 1)
        d:ClearAllPoints()
        d:SetPoint("CENTER", frame, "CENTER", friend[1] * scale, friend[2] * scale)
        d:Show()
    end
    frame.compass:ClearAllPoints()
    frame.compass:SetPoint("CENTER", frame, "CENTER", 0, SIZE / 2 - 8)
    frame.count:SetText("|cffc6913a2/3|r  |cff40a5e02/3|r")
    frame.note:SetText("")
end

local function anyTotem()
    for slot = 1, 4 do if SP.TotemSpot(slot) then return true end end
    return false
end

local function clear()
    for slot = 1, 4 do frame.rings[slot]:Hide() frame.icons[slot]:Hide() end
    for _, d in ipairs(frame.dots) do d:Hide() end
    frame.count:SetText("")
end

function SP.RefreshRadar()
    if not frame then return end
    local now = SP.Now()
    if previewUntil and now >= previewUntil then previewUntil = nil end
    if not SP.db.radar then frame:Hide() return end
    if inInstance() then
        -- say it once per visit, then get out of the way
        if frame.inside ~= true then
            frame.inside = true
            noteUntil = now + 8
            clear()
            frame.note:SetText(L("No radar in here: in dungeons, raids and battlegrounds WoW gives addons no positions."))
        end
        frame:SetShown(now < noteUntil)
        return
    end
    frame.inside = false
    local wanted = previewUntil ~= nil or anyTotem()
    frame:SetShown(wanted)
    if not wanted then return end
    if anyTotem() then paint() else paintExample() end
end

function SP.PreviewRadar()
    if not frame then return end
    if not SP.db.radar then SP.Print(L("Switch it on first.")) return end
    if inInstance() then frame.inside = nil else previewUntil = SP.Now() + 12 end
    SP.RefreshRadar()
end

function SP.PlaceRadar()
    if not frame then return end
    frame:SetScale(SP.db.radarScale or 1)
    -- locked, clicks go through to the world
    frame:EnableMouse(not SP.db.lockBar)
    frame:ClearAllPoints()
    local spot = SP.db.radarPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -330, -60)
    end
end

function SP.CreateRadar()
    frame = CreateFrame("Frame", "ShamanPilotRadar", UIParent)
    frame:SetSize(SIZE, SIZE)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not SP.db.lockBar then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.radarPosition = { point, relative, x, y }
    end)
    frame:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L("Totem radar"))
        GameTooltip:AddLine(L("You are in the middle and look up. Circles are the range of your totems, red when you are outside. Dots are your group."), .8, .83, .86, true)
        GameTooltip:AddLine(L("Open world only: in dungeons, raids and battlegrounds WoW gives addons no positions."), .94, .82, .54, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints()
    local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    edge:SetTexture(CIRCLE)
    edge:SetPoint("TOPLEFT", -2, 2)
    edge:SetPoint("BOTTOMRIGHT", 2, -2)
    edge:SetVertexColor(.94, .82, .54, .85)
    local back = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    back:SetTexture(CIRCLE)
    back:SetAllPoints()
    back:SetVertexColor(.05, .07, .09, .95)
    -- a faint grid: circles at 15 and 30 yards and a cross
    for _, yards in ipairs({ 30, 15 }) do
        local grid = frame:CreateTexture(nil, "BORDER")
        grid:SetTexture(CIRCLE)
        grid:SetPoint("CENTER")
        grid:SetSize(yards * SIZE / REACH, yards * SIZE / REACH)
        grid:SetVertexColor(.55, .7, .9, .07)
    end
    for _, size in ipairs({ { SIZE - 8, 1 }, { 1, SIZE - 8 } }) do
        local line = frame:CreateTexture(nil, "BORDER", nil, 1)
        line:SetColorTexture(.55, .7, .9, .12)
        line:SetPoint("CENTER")
        line:SetSize(size[1], size[2])
    end
    frame.rings, frame.icons, frame.dots = {}, {}, {}
    for slot = 1, 4 do
        local ring = frame:CreateTexture(nil, "ARTWORK")
        ring:SetTexture(CIRCLE)
        ring:AddMaskTexture(mask)
        ring:Hide()
        frame.rings[slot] = ring
        local icon = frame:CreateTexture(nil, "OVERLAY", nil, 2)
        icon:SetSize(15, 15)
        icon:SetTexCoord(.08, .92, .08, .92)
        icon:Hide()
        frame.icons[slot] = icon
    end
    local me = frame:CreateTexture(nil, "OVERLAY", nil, 5)
    me:SetTexture("Interface\\Minimap\\MinimapArrow")
    me:SetSize(26, 26)
    me:SetPoint("CENTER")
    frame.compass = frame:CreateFontString(nil, "OVERLAY")
    frame.compass:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    frame.compass:SetTextColor(.94, .82, .54)
    frame.compass:SetText(L("N"))
    frame.count = frame:CreateFontString(nil, "OVERLAY")
    frame.count:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    frame.count:SetPoint("TOP", frame, "BOTTOM", 0, -5)
    frame.note = frame:CreateFontString(nil, "OVERLAY")
    frame.note:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    frame.note:SetPoint("CENTER", 0, 34)
    frame.note:SetWidth(SIZE - 36)
    frame:Hide()
    SP.PlaceRadar()
    local driver = CreateFrame("Frame", "ShamanPilotRadarWatch")
    driver:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .05 then return end
        elapsed = 0
        SP.RefreshRadar()
    end)
end
