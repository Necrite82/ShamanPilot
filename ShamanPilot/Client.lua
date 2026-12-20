local _, SP = ...

-- Values the client hides during combat come back as secrets. Everything
-- below reads them as missing, so the addon never does math on them.
function SP.Read(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

function SP.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
    if ok then return SP.Read(a), SP.Read(b), SP.Read(c), SP.Read(d), SP.Read(e), SP.Read(f), SP.Read(g), SP.Read(h) end
end

function SP.Number(value)
    value = SP.Read(value)
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

function SP.Text(value)
    value = SP.Read(value)
    if type(value) == "string" and value ~= "" then return value end
end

function SP.Now()
    return SP.Number(SP.Call(GetTime)) or 0
end

function SP.InCombat()
    return SP.Call(InCombatLockdown) == true
end

function SP.SpellName(id, fallback)
    return SP.Text(SP.Call(C_Spell and C_Spell.GetSpellName, id)) or SP.Text(SP.Call(GetSpellInfo, id)) or fallback
end

function SP.SpellIcon(id)
    return SP.Call(C_Spell and C_Spell.GetSpellTexture, id) or SP.Call(GetSpellTexture, id)
end

function SP.SpellRankText(id)
    return SP.Text(SP.Call(C_Spell and C_Spell.GetSpellSubtext, id)) or ""
end

function SP.Duration(seconds)
    seconds = SP.Number(seconds)
    if not seconds or seconds < 0 then return "" end
    if seconds >= 3600 then return string.format("%dh", math.floor(seconds / 3600 + .5)) end
    if seconds >= 60 then return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60)) end
    return string.format("%d", math.ceil(seconds))
end

function SP.Money(value)
    value = SP.Number(value)
    if not value then return "—" end
    local gold, silver, copper = math.floor(value / 10000), math.floor(value % 10000 / 100), value % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t" end
    if silver > 0 then parts[#parts + 1] = silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t" end
    if copper > 0 or #parts == 0 then parts[#parts + 1] = copper .. "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t" end
    return table.concat(parts, " ")
end

function SP.MapName(map)
    local info = SP.Call(C_Map and C_Map.GetMapInfo, map)
    return type(info) == "table" and SP.Text(info.name) or nil
end

-- TomTom when it is there, the game's own map pin otherwise
function SP.Waypoint(spot, title)
    if type(spot) ~= "table" or not spot.map then return false end
    if TomTom and type(TomTom.AddWaypoint) == "function" then
        local uid = SP.Call(TomTom.AddWaypoint, TomTom, spot.map, spot.x, spot.y, { title = title, persistent = false, minimap = true, world = true })
        if uid then return true end
    end
    local point = SP.Call(UiMapPoint and UiMapPoint.CreateFromCoordinates, spot.map, spot.x, spot.y)
    if not (point and C_Map and C_Map.SetUserWaypoint) then return false end
    local ok = pcall(C_Map.SetUserWaypoint, point)
    if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return ok
end

-- Shift + drag on a button moves its bar while the bars are unlocked. A
-- shift click does nothing then, so the drag never drops a totem.
function SP.ShiftDrag(button, frame, key)
    button:SetAttribute("shift-type1", "pilot")
    button:SetAttribute("shift-type2", "pilot")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        if SP.db.lockBar or SP.InCombat() or not IsShiftKeyDown() then return end
        frame:StartMoving()
        frame.moving = true
    end)
    button:SetScript("OnDragStop", function()
        if not frame.moving then return end
        frame.moving = nil
        frame:StopMovingOrSizing()
        local point, _, relative, x, y = frame:GetPoint()
        SP.db[key] = { point, relative, x, y }
    end)
end

-- However small a bar is scaled, its drag strip and its resize corner keep
-- the same size on screen, so they stay easy to grab.
function SP.KeepHandles(frame, content)
    local grow = math.max(1, 1 / (frame:GetScale() or 1))
    local head = frame.head
    if head then
        head:SetHeight(16 * grow)
        for _, text in ipairs({ head.hint, frame.setLabel }) do
            if text then text:SetFont(STANDARD_TEXT_FONT, 10 * grow, "OUTLINE") end
        end
    end
    if frame.grip then frame.grip:SetSize(12 * grow, 12 * grow) end
    if content then frame:SetHeight(content + 16 * grow) end
    return 16 * grow
end

-- Bars run left to right or top to bottom; their fold-outs open up or down
-- on a horizontal bar and left or right on a vertical one.
function SP.Vertical()
    return SP.db.barOrientation == "vertical"
end

function SP.FoldDirection()
    local wanted = SP.db.flyoutDirection
    if SP.Vertical() then
        return wanted == "left" and "left" or "right"
    end
    return wanted == "down" and "down" or "up"
end

-- Place a bar's buttons below its drag strip. Each item is a list of frames
-- that share one spot (the set buttons of an element); item.gap is extra space before it.
function SP.ArrangeBar(frame, items, size, gap)
    local strip = frame.head and frame.head:GetHeight() or 0
    local vertical = SP.Vertical()
    local offset = 0
    for index, item in ipairs(items) do
        if index > 1 then offset = offset + gap + (item.gap or 0) end
        for _, button in ipairs(item) do
            button:ClearAllPoints()
            if vertical then
                button:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(strip + offset))
            else
                button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", offset, 0)
            end
        end
        offset = offset + size
    end
    if vertical then
        frame:SetSize(size, strip + offset)
    else
        frame:SetSize(offset, size + strip)
    end
    if frame.head then
        -- on a narrow vertical bar the strip stays wide enough to read and grab
        frame.head:ClearAllPoints()
        frame.head:SetPoint("TOPLEFT")
        frame.head:SetWidth(math.max(frame:GetWidth() or size, vertical and 90 or 0))
    end
end

-- Open a fold-out next to its button. pad is the gap the fold-out spans to
-- reach its button, so the mouse can cross it.
function SP.ArrangeFold(fold, anchor, list, used, size, step, pad)
    local direction = SP.FoldDirection()
    local length = math.max(1, used * step + pad)
    fold:ClearAllPoints()
    if direction == "up" then
        fold:SetSize(size, length)
        fold:SetPoint("BOTTOM", anchor, "TOP", 0, 0)
    elseif direction == "down" then
        fold:SetSize(size, length)
        fold:SetPoint("TOP", anchor, "BOTTOM", 0, 0)
    elseif direction == "right" then
        fold:SetSize(length, size)
        fold:SetPoint("LEFT", anchor, "RIGHT", 0, 0)
    else
        fold:SetSize(length, size)
        fold:SetPoint("RIGHT", anchor, "LEFT", 0, 0)
    end
    for index = 1, used do
        local button = list[index]
        local distance = pad + (index - 1) * step
        button:ClearAllPoints()
        if direction == "up" then
            button:SetPoint("BOTTOM", fold, "BOTTOM", 0, distance)
        elseif direction == "down" then
            button:SetPoint("TOP", fold, "TOP", 0, -distance)
        elseif direction == "right" then
            button:SetPoint("LEFT", fold, "LEFT", distance, 0)
        else
            button:SetPoint("RIGHT", fold, "RIGHT", -distance, 0)
        end
    end
end

-- Tooltips of the bars: next to the button, or where Blizzard puts its own
-- (bottom right), so they never cover the totems.
function SP.TooltipAt(owner, anchor)
    if SP.db and SP.db.tooltipCorner and GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
    else
        GameTooltip:SetOwner(owner, anchor)
    end
end

function SP.Print(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff2f8cffShamanPilot|r " .. text) end
end
