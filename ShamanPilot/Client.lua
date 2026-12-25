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

-- The beat of a totem on its icon: a bar along the top edge that fills up to
-- the next one, and a short glow when it comes.
function SP.AddBeat(button, icon, width)
    button.beatWidth = width - 2
    button.beatTrack = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.beatTrack:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    button.beatTrack:SetSize(width, 6)
    button.beatTrack:SetColorTexture(.03, .04, .06, .85)
    button.beat = button:CreateTexture(nil, "OVERLAY", nil, 2)
    button.beat:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
    button.beat:SetSize(1, 4)
    button.beat:SetColorTexture(1, .95, .6, 1)
    button.flash = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.flash:SetAllPoints(icon)
    button.flash:SetColorTexture(1, .95, .6, 1)
    button.flash:SetBlendMode("ADD")
    button.beatTrack:Hide()
    button.beat:Hide()
    button.flash:Hide()
end

function SP.PaintBeat(button, share, flash)
    button.beatTrack:SetShown(share ~= nil)
    button.beat:SetShown(share ~= nil)
    if share then button.beat:SetWidth(math.max(1, share * button.beatWidth)) end
    local glow = share and SP.db.pulseFlash and flash or 0
    button.flash:SetShown(glow > 0)
    button.flash:SetAlpha(.45 * glow)
end

function SP.BeatHint(entry)
    local beat = SP.db.pulse and SP.BeatOf(entry)
    if beat then GameTooltip:AddLine(string.format(SP.L("Works every %d seconds. The bar counts from the drop and can be slightly off."), beat), .8, .83, .86, true) end
end

-- Shift + drag on a button moves its bar while the bars are unlocked. A
-- shift click does nothing then, so the drag never drops a totem.
function SP.ShiftDrag(button, frame, key)
    button:SetAttribute("shift-type1", "pilot")
    button:SetAttribute("shift-type2", "pilot")
    SP.DragBar(button, frame, key, true)
end

-- Bars with secure buttons must not be moved in combat. One that is being dragged when the fight starts is let go in
-- the last moment before the lockdown.
local moving

local function letGo()
    local drag = moving
    if not drag then return end
    moving = nil
    drag.frame.moving = nil
    drag.frame:StopMovingOrSizing()
    local point, _, relative, x, y = drag.frame:GetPoint()
    SP.db[drag.key] = { point, relative, x, y }
    -- the fold-outs may have to open to the other side now
    if SP.UpdateCompactActions then SP.UpdateCompactActions() end
    if SP.UpdateWeaponActions then SP.UpdateWeaponActions() end
end
SP.StopDrag = letGo

function SP.DragBar(handle, frame, key, shift)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if SP.db.lockBar or SP.InCombat() or shift and not IsShiftKeyDown() then return end
        frame:StartMoving()
        frame.moving = true
        moving = { frame = frame, key = key }
    end)
    handle:SetScript("OnDragStop", letGo)
end

-- Offsets count in the size of the frame: at a new size the saved place needs other numbers.
function SP.KeepSpot(key, old, new)
    local spot = SP.db[key]
    if type(spot) ~= "table" or not SP.Number(spot[3]) or not SP.Number(spot[4]) or not new or new <= 0 then return end
    SP.db[key] = { spot[1], spot[2], spot[3] * old / new, spot[4] * old / new }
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

function SP.FoldDirection(frame, length)
    local wanted = SP.db.flyoutDirection
    if SP.Vertical() then
        wanted = wanted == "left" and "left" or "right"
    else
        wanted = wanted == "down" and "down" or "up"
    end
    if not frame then return wanted end
    -- no room on that side of the screen: to the other one
    local scale = SP.Number(SP.Call(frame.GetScale, frame)) or 1
    local left, right = SP.Number(SP.Call(frame.GetLeft, frame)), SP.Number(SP.Call(frame.GetRight, frame))
    local top, bottom = SP.Number(SP.Call(frame.GetTop, frame)), SP.Number(SP.Call(frame.GetBottom, frame))
    local width, height = SP.Number(SP.Call(UIParent.GetWidth, UIParent)), SP.Number(SP.Call(UIParent.GetHeight, UIParent))
    if not (left and right and top and bottom and width and height) then return wanted end
    local room = { up = height / scale - top, down = bottom, left = left, right = width / scale - right }
    local other = { up = "down", down = "up", left = "right", right = "left" }
    if room[wanted] < (length or 0) and room[other[wanted]] > room[wanted] then return other[wanted] end
    return wanted
end

-- The tooltip of a bar button opens away from the fold-out, so it never lies over the buttons to choose from.
function SP.BarTooltip(owner, direction, inside)
    local place = { up = "ANCHOR_BOTTOM", down = "ANCHOR_TOP", right = "ANCHOR_LEFT", left = "ANCHOR_RIGHT" }
    if inside then place = { up = "ANCHOR_RIGHT", down = "ANCHOR_RIGHT", right = "ANCHOR_TOP", left = "ANCHOR_TOP" } end
    SP.TooltipAt(owner, place[direction] or "ANCHOR_TOP")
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
function SP.ArrangeFold(fold, anchor, list, used, size, step, pad, direction)
    direction = direction or SP.FoldDirection()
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
