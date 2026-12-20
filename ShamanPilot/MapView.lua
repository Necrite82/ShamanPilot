local _, SP = ...
local L, fmt = SP.L, string.format

-- The map window of the Pilot addons (taken over from CraftPilot and GearPilot):
-- a zoomable, draggable section of the zone map with the quest givers and your
-- own position. A click on a pin or on "Set waypoint" sets the waypoint.
--
-- SP.ShowMap(title, points): points = { { map, x, y (0..1), title, sub } }

local W, H, HEAD = 600, 500, 78
local MAX_ZOOM = 6
local PIN = "Interface\\GossipFrame\\AvailableQuestIcon"

local state = { points = {}, maps = {}, map = nil, zoom = 1, offsetX = 0, offsetY = 0 }
local frame, view, canvas, message, title, zoneLabel, prevZone, nextZone, waypoint
local tiles, overlayTiles, pins = {}, {}, {}
local playerPin

local function safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function art(uiMap)
    if not (C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
    local layers = safe(C_Map.GetMapArtLayers, uiMap)
    local layer = type(layers) == "table" and layers[1]
    if not (layer and layer.layerWidth and layer.layerWidth > 0 and layer.tileWidth and layer.tileWidth > 0) then return nil end
    local textures = safe(C_Map.GetMapArtLayerTextures, uiMap, 1)
    if not (type(textures) == "table" and #textures > 0) then return nil end
    return { width = layer.layerWidth, height = layer.layerHeight, tileWidth = layer.tileWidth, tileHeight = layer.tileHeight, textures = textures }
end

-- the detail pieces you have explored (towns, roads, forests)
local function overlays(uiMap)
    local list = {}
    local api = C_MapExplorationInfo
    local explored = api and safe(api.GetExploredMapTextures, uiMap)
    for _, info in ipairs(type(explored) == "table" and explored or {}) do
        if not info.isShownByMouseOver and info.fileDataIDs then
            list[#list + 1] = { info.offsetX or 0, info.offsetY or 0, info.textureWidth or 0, info.textureHeight or 0, info.fileDataIDs }
        end
    end
    return list
end

local function pow2(value)
    local size = 16
    while size < value do size = size * 2 end
    return size
end

local function fit(info)
    local vw, vh = view:GetWidth() or 400, view:GetHeight() or 300
    return math.min(vw / info.width, vh / info.height)
end

local function clampOffset(info, scale)
    local vw, vh = view:GetWidth() or 400, view:GetHeight() or 300
    local mw, mh = info.width * scale, info.height * scale
    if mw <= vw then state.offsetX = (vw - mw) / 2 else state.offsetX = math.min(0, math.max(vw - mw, state.offsetX)) end
    if mh <= vh then state.offsetY = (vh - mh) / 2 else state.offsetY = math.min(0, math.max(vh - mh, state.offsetY)) end
end

local function setWaypoint(point)
    if not point then return end
    if SP.Waypoint(point, point.title) then
        SP.Print(fmt(L("Waypoint set: %s"), point.title or SP.MapName(point.map) or ""))
    else
        SP.Print(L("No location known"))
    end
end

local function pin(index)
    local p = pins[index]
    if p then return p end
    p = CreateFrame("Button", nil, canvas)
    p:SetSize(22, 22)
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints()
    p.icon:SetTexture(PIN)
    p:SetScript("OnEnter", function(self)
        local point = self.point
        if not point or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(point.title or "")
        if point.sub then GameTooltip:AddLine(point.sub, .85, .85, .85, true) end
        GameTooltip:AddLine(fmt("%.1f / %.1f", point.x * 100, point.y * 100), .6, .64, .68)
        GameTooltip:AddLine(L("Click: set waypoint"), .94, .82, .54)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    p:SetScript("OnClick", function(self) setWaypoint(self.point) end)
    pins[index] = p
    return p
end

local Map = {}

function Map.UpdatePlayer()
    if not (frame and frame:IsShown() and state.map and C_Map and C_Map.GetPlayerMapPosition) then return end
    local info = art(state.map)
    if not info then return end
    local pos = safe(C_Map.GetPlayerMapPosition, state.map, "player")
    if not playerPin then
        playerPin = canvas:CreateTexture(nil, "OVERLAY")
        playerPin:SetSize(18, 18)
        playerPin:SetTexture("Interface\\Minimap\\MinimapArrow")
    end
    local x, y
    if type(pos) == "table" and type(pos.GetXY) == "function" then x, y = pos:GetXY() end
    x, y = SP.Number(x), SP.Number(y)
    if not (x and y and x > 0 and y > 0) then playerPin:Hide() return end
    local scale = fit(info) * state.zoom
    playerPin:ClearAllPoints()
    playerPin:SetPoint("CENTER", canvas, "TOPLEFT", x * info.width * scale, -y * info.height * scale)
    local facing = SP.Number(SP.Call(GetPlayerFacing))
    if facing and playerPin.SetRotation then playerPin:SetRotation(facing) end
    playerPin:Show()
end

function Map.Layout()
    if not (frame and frame:IsShown()) then return end
    for _, t in ipairs(tiles) do t:Hide() end
    for _, t in ipairs(overlayTiles) do t:Hide() end
    for _, p in ipairs(pins) do p:Hide() end
    if playerPin then playerPin:Hide() end
    local uiMap = state.map
    local info = uiMap and art(uiMap)
    if not info then
        message:SetWidth((view:GetWidth() or 300) - 40)
        message:SetText(L("ShamanPilot cannot draw this map. The waypoint still works."))
        message:Show()
        return
    end
    message:Hide()
    local scale = fit(info) * state.zoom
    clampOffset(info, scale)
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", view, "TOPLEFT", state.offsetX, -state.offsetY)
    canvas:SetSize(info.width * scale, info.height * scale)
    local cols = math.ceil(info.width / info.tileWidth)
    for index, fileID in ipairs(info.textures) do
        local t = tiles[index]
        if not t then t = canvas:CreateTexture(nil, "BACKGROUND") tiles[index] = t end
        local col, row = (index - 1) % cols, math.floor((index - 1) / cols)
        t:SetTexture(fileID)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", canvas, "TOPLEFT", col * info.tileWidth * scale, -row * info.tileHeight * scale)
        t:SetSize(info.tileWidth * scale, info.tileHeight * scale)
        t:Show()
    end
    -- detail pieces, cut like the world map does: 256 px tiles, the last row and column smaller
    local used = 0
    for _, piece in ipairs(overlays(uiMap)) do
        local ox, oy, pw, ph, files = piece[1], piece[2], piece[3], piece[4], piece[5]
        local columns, rowCount = math.ceil(pw / 256), math.ceil(ph / 256)
        for row = 1, rowCount do
            local pixelH = (row == rowCount and ph % 256 ~= 0) and ph % 256 or 256
            for col = 1, columns do
                local fileID = files[(row - 1) * columns + col]
                if fileID and fileID ~= 0 then
                    local pixelW = (col == columns and pw % 256 ~= 0) and pw % 256 or 256
                    used = used + 1
                    local t = overlayTiles[used]
                    if not t then t = canvas:CreateTexture(nil, "BORDER") overlayTiles[used] = t end
                    t:SetTexture(fileID)
                    t:SetTexCoord(0, pixelW / pow2(pixelW), 0, pixelH / pow2(pixelH))
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", canvas, "TOPLEFT", (ox + (col - 1) * 256) * scale, -(oy + (row - 1) * 256) * scale)
                    t:SetSize(pixelW * scale, pixelH * scale)
                    t:Show()
                end
            end
        end
    end
    local n = 0
    for _, point in ipairs(state.points) do
        if point.map == uiMap then
            n = n + 1
            local p = pin(n)
            p.point = point
            p:ClearAllPoints()
            p:SetPoint("CENTER", canvas, "TOPLEFT", point.x * info.width * scale, -point.y * info.height * scale)
            p:SetFrameLevel(canvas:GetFrameLevel() + 2)
            p:Show()
        end
    end
    Map.UpdatePlayer()
end

-- zoom around a point of the view (cursor or centre): the map spot under it stays in place
function Map.Zoom(factor, vx, vy)
    local info = state.map and art(state.map)
    if not info then return end
    local old = state.zoom
    local new = math.max(1, math.min(MAX_ZOOM, old * factor))
    if new == old then return end
    vx = vx or (view:GetWidth() or 400) / 2
    vy = vy or (view:GetHeight() or 300) / 2
    local base = fit(info)
    local mx, my = (vx - state.offsetX) / (base * old), (vy - state.offsetY) / (base * old)
    state.zoom = new
    state.offsetX, state.offsetY = vx - mx * base * new, vy - my * base * new
    Map.Layout()
end

-- zones with points: your zone first
local function zones()
    local counts, order = {}, {}
    for _, point in ipairs(state.points) do
        if not counts[point.map] then order[#order + 1] = point.map end
        counts[point.map] = (counts[point.map] or 0) + 1
    end
    local here = C_Map and safe(C_Map.GetBestMapForUnit, "player")
    local list = {}
    for _, map in ipairs(order) do list[#list + 1] = { map = map, count = counts[map], name = SP.MapName(map) or ("#" .. map) } end
    table.sort(list, function(a, b)
        if (a.map == here) ~= (b.map == here) then return a.map == here end
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    return list
end

local function zoneIndex()
    for i, zone in ipairs(state.maps) do if zone.map == state.map then return i end end
end

local function refresh(keepMap)
    state.maps = zones()
    if not (keepMap and zoneIndex()) then
        state.map = state.maps[1] and state.maps[1].map or nil
        state.zoom, state.offsetX, state.offsetY = 1, 0, 0
    end
    local i = zoneIndex()
    local zone = i and state.maps[i]
    zoneLabel:SetText(zone and (#state.maps > 1 and fmt("%s · %d/%d", zone.name, i, #state.maps) or zone.name) or "")
    prevZone:SetShown(#state.maps > 1)
    nextZone:SetShown(#state.maps > 1)
    Map.Layout()
end

local function stepZone(step)
    if #state.maps < 2 then return end
    local i = zoneIndex() or 1
    i = (i - 1 + step) % #state.maps + 1
    state.map = state.maps[i].map
    state.zoom, state.offsetX, state.offsetY = 1, 0, 0
    refresh(true)
end

local function redButton(parent, width, text, action)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, 22)
    btn:SetText(text)
    btn:SetScript("OnClick", action)
    return btn
end

local function save()
    local point, _, relative, x, y = frame:GetPoint()
    SP.db.mapWindow = { point = point, relative = relative, x = x, y = y, w = frame:GetWidth(), h = frame:GetHeight() }
end

local function build()
    frame = CreateFrame("Frame", "ShamanPilotMap", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    -- a little off the main window, so both stay readable
    frame:SetPoint("CENTER", UIParent, "CENTER", 60, -40)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:EnableMouse(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(420, 340, 1400, 1000) end
    frame:Hide()
    tinsert(UISpecialFrames, "ShamanPilotMap")

    -- the same frame as the main window: rock ground and Blizzard's metal border
    local rock = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    if rock.SetHorizTile then rock:SetHorizTile(true) rock:SetVertTile(true) end
    rock:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, 20)
    rock:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    local metal = CreateFrame("Frame", nil, frame)
    metal:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 22)
    metal:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    metal:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
        pcall(NineSliceUtil.ApplyLayoutByName, metal, "ButtonFrameTemplateNoPortrait")
    end
    local heading = metal:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOP", metal, "TOP", 0, -5)
    heading:SetText("ShamanPilot")
    local bar = CreateFrame("Frame", nil, metal)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 22)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, 22)
    bar:SetHeight(22)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function() frame:StopMovingOrSizing() save() end)
    local ok, close = pcall(CreateFrame, "Button", nil, metal, "UIPanelCloseButton")
    if ok and close then
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 3, 24)
        close:SetScript("OnClick", function() frame:Hide() end)
    end

    title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -12)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local world = redButton(frame, 96, L("World map"), function()
        if not state.map then return end
        if WorldMapFrame and WorldMapFrame.SetMapID then
            if not WorldMapFrame:IsShown() and ToggleWorldMap then ToggleWorldMap() end
            WorldMapFrame:SetMapID(state.map)
        end
    end)
    world:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -10)
    local zoomIn = redButton(frame, 26, "+", function() Map.Zoom(1.25) end)
    zoomIn:SetPoint("RIGHT", world, "LEFT", -6, 0)
    local zoomOut = redButton(frame, 26, "-", function() Map.Zoom(.8) end)
    zoomOut:SetPoint("RIGHT", zoomIn, "LEFT", -4, 0)
    title:SetPoint("RIGHT", zoomOut, "LEFT", -10, 0)

    waypoint = redButton(frame, 150, L("Set waypoint"), function()
        local first
        for _, point in ipairs(state.points) do
            if point.map == state.map then first = point break end
        end
        setWaypoint(first or state.points[1])
    end)
    waypoint:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -44)
    nextZone = redButton(frame, 26, ">", function() stepZone(1) end)
    nextZone:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -44)
    zoneLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    zoneLabel:SetJustifyH("RIGHT")
    zoneLabel:SetWordWrap(false)
    zoneLabel:SetPoint("RIGHT", nextZone, "LEFT", -6, 0)
    zoneLabel:SetWidth(260)
    prevZone = redButton(frame, 26, "<", function() stepZone(-1) end)
    prevZone:SetPoint("RIGHT", zoneLabel, "LEFT", -6, 0)

    view = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    view:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    view:SetBackdropColor(.06, .05, .04, 1)
    view:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -HEAD)
    view:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    if view.SetClipsChildren then view:SetClipsChildren(true) end
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    canvas = CreateFrame("Frame", nil, view)
    canvas:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    message = view:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    message:SetPoint("TOPLEFT", view, "TOPLEFT", 20, -20)
    message:SetJustifyH("LEFT")
    message:Hide()
    view:SetScript("OnMouseWheel", function(self, delta)
        local cx, cy = GetCursorPosition()
        local s = self:GetEffectiveScale()
        Map.Zoom(delta > 0 and 1.25 or .8, cx / s - self:GetLeft(), self:GetTop() - cy / s)
    end)
    view:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local cx, cy = GetCursorPosition()
        self.drag = { x = cx, y = cy, ox = state.offsetX, oy = state.offsetY, scale = self:GetEffectiveScale() }
    end)
    view:SetScript("OnMouseUp", function(self) self.drag = nil end)
    local elapsed = 0
    view:SetScript("OnUpdate", function(self, delta)
        if self.drag then
            local cx, cy = GetCursorPosition()
            state.offsetX = self.drag.ox + (cx - self.drag.x) / self.drag.scale
            state.offsetY = self.drag.oy - (cy - self.drag.y) / self.drag.scale
            Map.Layout()
            return
        end
        elapsed = elapsed + (delta or 0)
        if elapsed > .5 then elapsed = 0 Map.UpdatePlayer() end
    end)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing() save() Map.Layout() end)
    grip:SetFrameLevel((frame:GetFrameLevel() or 1) + 50)
    frame:SetScript("OnSizeChanged", function() Map.Layout() end)
end

-- Opens the map with these points; points without a position are left out.
function SP.ShowMap(heading, points)
    local list = {}
    for _, p in ipairs(points or {}) do
        if type(p.map) == "number" and type(p.x) == "number" and type(p.y) == "number" and p.x > 0 and p.y > 0 then
            list[#list + 1] = p
        end
    end
    if #list == 0 then SP.Print(L("No location known")) return false end
    if not frame then build() end
    state.points = list
    title:SetText(heading or "")
    local saved = SP.db.mapWindow
    if type(saved) == "table" and saved.point and not frame.placed then
        frame:ClearAllPoints()
        frame:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
        if saved.w and saved.h then frame:SetSize(saved.w, saved.h) end
        frame.placed = true
    end
    frame:Show()
    frame:Raise()
    refresh()
    return true
end

function SP.MapShown()
    return frame ~= nil and frame:IsShown(), state.points
end
