local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- The swing timer: one bar until the next blow of your weapon. Shamans fight
-- with a two-hander or one hand and shield, so the main hand is all there is.
-- The client reports every swing itself (PLAYER_SWING). The mark shows how long
-- a Lightning Bolt still fits in before the next blow.
local WIDTH, HEIGHT = 200, 18
local MELEE = 6603 -- Attack
local mainHand = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand or 0
local BAR, FAR, FITS = { .62, .47, .24 }, { .75, .18, .14 }, { .25, .55, .85, .45 }
local STORMSTRIKE = 17364
local SHOCKS = { "Earth Shock", "Flame Shock", "Frost Shock" }
local frame, swing, previewUntil, lastShock, speed, hidden
local heard = 0

-- The client may hide the numbers of a swing in a fight. Then the speed of the
-- weapon does, the last one that could be read.
function SP.RecordSwing(duration, kind)
    heard = heard + 1
    local hand, length = Number(kind), Number(duration)
    hidden = hand == nil or length == nil
    if hand and hand ~= mainHand then return end
    speed = Number((Call(UnitAttackSpeed, "player"))) or speed
    length = length or speed
    if not length or length <= 0 then swing = nil return end
    speed = speed or length
    local now = SP.Now()
    swing = { start = now, length = length, ends = now + length }
end

-- /shamanpilot debug
function SP.SwingDebug()
    speed = Number((Call(UnitAttackSpeed, "player"))) or speed
    SP.Print(string.format("swing: on %s, blows %d, values hidden %s, speed %s, shown %s, strata %s, at %s/%s", tostring(SP.db.swing), heard,
        tostring(hidden), tostring(speed), tostring(frame and frame:IsShown()), tostring(frame and frame:GetFrameStrata()),
        tostring(frame and math.floor(frame:GetLeft() or 0)), tostring(frame and math.floor(frame:GetBottom() or 0))))
end

function SP.ResetSwing()
    swing = nil
end

-- seconds left and the length of the swing; nothing left when the blow is due
function SP.SwingTiming()
    if not swing then return end
    local now = SP.Now()
    -- no blow for a while: you stopped fighting with your weapon
    if now > swing.ends + swing.length + 2 then swing = nil return end
    return math.max(0, swing.ends - now), swing.length
end

local function inReach()
    local reach = C_SwingTimer and Call(C_SwingTimer.IsTargetWithinSwingRange, mainHand)
    if type(reach) == "boolean" then return reach end
    reach = Call(C_Spell and C_Spell.IsSpellInRange, MELEE, "target")
    if type(reach) == "boolean" then return reach end
end

local function hasTarget()
    return Call(UnitExists, "target") == true and Call(UnitCanAttack, "player", "target") == true
        and Call(UnitIsDeadOrGhost, "target") ~= true
end

-- cast time of your best Lightning Bolt in seconds, talents and haste included
function SP.BoltCast()
    local id = SP.BestSpell("Lightning Bolt")
    local info = id and Call(C_Spell and C_Spell.GetSpellInfo, id)
    local cast = type(info) == "table" and Number(info.castTime)
    return cast and cast > 0 and cast / 1000 or nil
end

-- The shocks share one cooldown: the icon is the one you cast last.
local isShock
function SP.ShockCast(id)
    id = Number(id)
    if not isShock then
        isShock = {}
        for _, name in ipairs(SHOCKS) do
            for _, rank in ipairs(SP.Entry(name).ranks) do isShock[rank[1]] = name end
        end
    end
    if id and isShock[id] then lastShock = isShock[id] end
end

local function shock()
    if lastShock then return (SP.BestSpell(lastShock)) end
    for _, name in ipairs(SHOCKS) do
        local id = SP.BestSpell(name)
        if id then return id end
    end
end

-- On cooldown or not; the client says that much in a fight too, only the time
-- left is hidden there. The global cooldown does not count.
function SP.SpellCooling(id)
    local info = Call(C_Spell and C_Spell.GetSpellCooldown, id)
    if type(info) ~= "table" or SP.Read(info.isOnGCD) == true then return false end
    local active = SP.Read(info.isActive)
    if type(active) == "boolean" then return active end
    local start, length = Number(info.startTime), Number(info.duration)
    return start ~= nil and length ~= nil and start > 0 and length > 1.5 and start + length > SP.Now()
end

local function paintSpell(icon, id, cooling)
    icon:SetShown(id ~= nil)
    if not id then icon.cooling = nil return end
    if icon.spell ~= id then icon.spell = id icon.art:SetTexture(SP.SpellIcon(id)) end
    if cooling ~= icon.cooling then
        local duration = cooling and Call(C_Spell and C_Spell.GetSpellCooldownDuration, id, true)
        if duration and icon.cooldown.SetCooldownFromDurationObject then
            pcall(icon.cooldown.SetCooldownFromDurationObject, icon.cooldown, duration)
        end
        icon.cooldown:SetShown(duration ~= nil and duration ~= false)
        icon.art:SetDesaturated(cooling)
        icon.art:SetAlpha(cooling and .55 or 1)
        icon.edge:SetColorTexture(cooling and .3 or 1, cooling and .3 or .82, cooling and .3 or .3, 1)
        -- light up at the moment it comes back
        if icon.cooling and not cooling then icon.flash:Stop() icon.flash:Play() end
        icon.cooling = cooling
    end
end

local checked = 0
local function paintSpells(example)
    local now = SP.Now()
    if now - checked < .1 and now >= checked then return end
    checked = now
    local on = SP.db.swingSpells
    local bolt, storm = on and shock() or nil, on and (example or SP.Knows(STORMSTRIKE)) and STORMSTRIKE or nil
    if on and example and not bolt then bolt = SP.Entry("Earth Shock").ranks[1][1] end
    paintSpell(frame.shock, bolt, bolt ~= nil and SP.SpellCooling(bolt))
    paintSpell(frame.storm, storm, storm ~= nil and SP.SpellCooling(storm))
end

local function spellIcon(x)
    local icon = CreateFrame("Frame", nil, frame)
    icon:SetSize(HEIGHT + 8, HEIGHT + 8)
    icon:SetPoint("LEFT", frame, "RIGHT", x, 0)
    icon.edge = icon:CreateTexture(nil, "BACKGROUND")
    icon.edge:SetAllPoints()
    icon.art = icon:CreateTexture(nil, "ARTWORK")
    icon.art:SetPoint("TOPLEFT", 1, -1)
    icon.art:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.art:SetTexCoord(.08, .92, .08, .92)
    icon.cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    icon.cooldown:SetAllPoints(icon.art)
    icon.cooldown:SetDrawEdge(false)
    local glow = icon:CreateTexture(nil, "OVERLAY", nil, 7)
    glow:SetAllPoints()
    glow:SetColorTexture(1, .85, .4, .8)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    icon.flash = glow:CreateAnimationGroup()
    local fade = icon.flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(.6)
    return icon
end

local function decimal(value)
    local text = string.format("%.1f", value)
    return SP.DecimalComma and SP.DecimalComma() and (text:gsub("%.", ",")) or text
end

local function paint(left, length, far, bolt)
    frame.bar:SetValue(1 - left / length)
    local color = far and FAR or BAR
    frame.bar:SetStatusBarColor(color[1], color[2], color[3], 1)
    frame.label:SetText(far and L("Too far away") or left > 0 and L("Next blow") or L("Ready to strike"))
    frame.time:SetText(left > 0 and decimal(left) .. " s" or "")
    -- the part of the swing in which a cast started now ends before the blow
    local fits = bolt and SP.db.swingBolt and bolt < length
    frame.zone:SetShown(fits == true)
    frame.mark:SetShown(fits == true)
    if fits then
        frame.zone:SetWidth(math.max(1, WIDTH * (length - bolt) / length))
        frame.mark:SetAlpha(left >= bolt and 1 or .35)
        frame.zone:SetAlpha(left >= bolt and 1 or .3)
    end
end

function SP.RefreshSwing()
    if not frame then return end
    local now = SP.Now()
    if previewUntil and now >= previewUntil then previewUntil = nil SP.SwingMouse() end
    if not SP.db.swing then frame:Hide() return end
    local left, length = SP.SwingTiming()
    if left and (SP.InCombat() or hasTarget()) then
        frame:Show()
        paint(left, length, hasTarget() and inReach() == false, SP.BoltCast())
        paintSpells()
    elseif previewUntil then
        frame:Show()
        length = 3.4
        left = length - now % length
        paint(left, length, false, SP.BoltCast() or 2)
        paintSpells(true)
    else
        frame:Hide()
    end
end

function SP.PreviewSwing()
    if not frame then return end
    if not SP.db.swing then SP.Print(L("Switch it on first.")) return end
    previewUntil = SP.Now() + 12
    SP.SwingMouse()
    SP.RefreshSwing()
end

-- Locked, clicks go through to the world. While you look at it, it lies on top
-- of everything and can be dragged.
function SP.SwingMouse()
    frame:EnableMouse(previewUntil ~= nil or not SP.db.lockBar)
    frame:SetFrameStrata(previewUntil and "DIALOG" or "MEDIUM")
end

function SP.PlaceSwing()
    if not frame then return end
    frame:SetScale(SP.db.swingScale or 1)
    SP.SwingMouse()
    frame:ClearAllPoints()
    local spot = SP.db.swingPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        frame:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        -- Right above the totem bar, wherever that is: a fixed place at the
        -- bottom lies behind the action bars of many interfaces.
        frame:SetPoint("BOTTOM", ShamanPilotTotemBar or UIParent, ShamanPilotTotemBar and "TOP" or "BOTTOM", 0, ShamanPilotTotemBar and 6 or 260)
    end
end

function SP.CreateSwing()
    frame = CreateFrame("Frame", "ShamanPilotSwing", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH + 4, HEIGHT + 4)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(.06, .06, .07, .9)
    frame:SetBackdropBorderColor(.94, .82, .54, .7)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if previewUntil or not SP.db.lockBar then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.swingPosition = { point, relative, x, y }
    end)
    frame:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Swing timer"))
        GameTooltip:AddLine(L("Fills up until your next blow. Red: your target is too far away."), .8, .83, .86, true)
        if SP.db.swingBolt then
            GameTooltip:AddLine(L("Blue part: a Lightning Bolt started now is done before the next blow."), .55, .78, 1, true)
        end
        if SP.db.swingSpells then
            GameTooltip:AddLine(L("Icons: your shock and Stormstrike. They light up when they are ready."), .94, .82, .54, true)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
    frame.bar = CreateFrame("StatusBar", nil, frame)
    frame.bar:SetPoint("TOPLEFT", 2, -2)
    frame.bar:SetSize(WIDTH, HEIGHT)
    frame.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    frame.bar:SetMinMaxValues(0, 1)
    frame.zone = frame.bar:CreateTexture(nil, "OVERLAY", nil, 1)
    frame.zone:SetPoint("BOTTOMLEFT")
    frame.zone:SetHeight(3)
    frame.zone:SetColorTexture(FITS[1], FITS[2], FITS[3], 1)
    frame.mark = frame.bar:CreateTexture(nil, "OVERLAY", nil, 2)
    frame.mark:SetSize(2, HEIGHT)
    frame.mark:SetPoint("BOTTOM", frame.zone, "BOTTOMRIGHT")
    frame.mark:SetColorTexture(.55, .78, 1, 1)
    frame.label = frame.bar:CreateFontString(nil, "OVERLAY")
    frame.label:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    frame.label:SetPoint("LEFT", 6, 0)
    frame.time = frame.bar:CreateFontString(nil, "OVERLAY")
    frame.time:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    frame.time:SetPoint("RIGHT", -6, 0)
    frame.shock, frame.storm = spellIcon(4), spellIcon(4 + HEIGHT + 12)
    frame:Hide()
    SP.PlaceSwing()
    -- A frame of its own: a hidden bar gets no updates. Cheap while nothing swings.
    CreateFrame("Frame", "ShamanPilotSwingWatch"):SetScript("OnUpdate", function()
        if swing or previewUntil or frame:IsShown() then SP.RefreshSwing() end
    end)
end
