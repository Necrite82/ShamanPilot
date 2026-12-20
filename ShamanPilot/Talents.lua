local _, SP = ...
local Call, Number, L = SP.Call, SP.Number, SP.L

-- Talent recommendations. ShamanPilot only reads the talents and points the
-- way; learning them stays in Blizzard's talent window.

local function configID()
    local api = C_ClassTalents
    return api and Number(Call(api.GetActiveConfigID))
end

-- ranks you have in every talent, and the points still free
function SP.TalentState()
    local config = configID()
    local ranks, spent = {}, 0
    if config and C_Traits and C_Traits.GetNodeInfo then
        for node in pairs(SP.Talents) do
            local info = Call(C_Traits.GetNodeInfo, config, node)
            local rank = type(info) == "table" and (Number(info.ranksPurchased) or Number(info.activeRank)) or 0
            ranks[node] = rank
            spent = spent + rank
        end
    end
    local free
    local currency = config and C_Traits and C_Traits.GetTreeCurrencyInfo and Call(C_Traits.GetTreeCurrencyInfo, config, SP.TalentTree, false)
    if type(currency) == "table" and type(currency[1]) == "table" then free = Number(currency[1].quantity) end
    if not free then
        local level = Number(Call(UnitLevel, "player")) or 1
        free = math.max(0, math.min(51, level - 9) - spent)
    end
    return { ranks = ranks, spent = spent, free = free, config = config }
end

function SP.BuildByKey(key)
    for _, build in ipairs(SP.TalentBuilds) do
        if build.key == key then return build end
    end
end

-- the chosen build, else the first leveling build
function SP.ActiveBuild()
    local build = SP.db.talentBuild and SP.BuildByKey(SP.db.talentBuild)
    if build then return build end
    for _, entry in ipairs(SP.TalentBuilds) do
        if entry.use == "leveling" then return entry end
    end
    return SP.TalentBuilds[1]
end

-- Walk the build: each step is one point. Returns the steps with "done"
-- set for points you already have, and the index of the next open step.
function SP.BuildSteps(build, state)
    state = state or SP.TalentState()
    local steps, counted, nextIndex = {}, {}, nil
    for index, node in ipairs(build and build.order or {}) do
        counted[node] = (counted[node] or 0) + 1
        local done = (state.ranks[node] or 0) >= counted[node]
        steps[index] = { node = node, rank = counted[node], done = done, talent = SP.Talents[node] }
        if not done and not nextIndex then nextIndex = index end
    end
    return steps, nextIndex
end

-- points you put somewhere the build does not
function SP.OffBuild(build, state)
    state = state or SP.TalentState()
    local wanted = {}
    for _, node in ipairs(build and build.order or {}) do wanted[node] = (wanted[node] or 0) + 1 end
    local extra = 0
    for node, rank in pairs(state.ranks) do
        if rank > (wanted[node] or 0) then extra = extra + rank - (wanted[node] or 0) end
    end
    return extra
end

-- the next talent to take, as one line: talent, the rank to reach, how many in a row
function SP.NextTalent(build, state)
    state = state or SP.TalentState()
    local steps, index = SP.BuildSteps(build, state)
    if not index then return end
    local step = steps[index]
    local run = 1
    while steps[index + run] and steps[index + run].node == step.node do run = run + 1 end
    return step, math.min(run, math.max(1, state.free))
end

function SP.TalentName(talent)
    return talent and SP.SpellName(talent.spell, talent.name) or "?"
end

function SP.OpenTalentFrame()
    if SP.InCombat() then return end
    if PlayerSpellsUtil and PlayerSpellsUtil.ToggleClassTalentOrSpecFrame then
        pcall(PlayerSpellsUtil.ToggleClassTalentOrSpecFrame)
    elseif ToggleTalentFrame then
        pcall(ToggleTalentFrame)
    end
end

SP.TalentUses = { { "leveling", "Leveling" }, { "dungeon", "Dungeons" }, { "raid", "Raid" } }
SP.SectionNames = { elemental = "Elemental", enhancement = "Enhancement", restoration = "Restoration" }

----------------------------------------------------------------------
-- the skill bar: shows the next talent while points are free
----------------------------------------------------------------------

local strip

function SP.RefreshTalentBar()
    if not strip then return end
    local build = SP.ActiveBuild()
    local state = SP.TalentState()
    local step, run = SP.NextTalent(build, state)
    local show = SP.db.talentBar and build ~= nil and step ~= nil and (state.free > 0 or SP.db.talentBarAlways)
    strip:SetShown(show == true)
    if not show then return end
    strip.icon:SetTexture(SP.SpellIcon(step.talent.spell) or 134400)
    strip.name:SetText(SP.TalentName(step.talent))
    local rank = step.rank + run - 1
    strip.detail:SetText(string.format(L("Rank %d/%d · %s"), rank, step.talent.max, L(build.name)))
    strip.count:SetText(state.free > 0 and tostring(state.free) or "")
    strip.spell = step.talent.spell
    strip.build = build
end

function SP.PlaceTalentBar()
    if not strip then return end
    strip:ClearAllPoints()
    local spot = SP.db.talentBarPosition
    if type(spot) == "table" and type(spot[1]) == "string" then
        strip:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
    else
        strip:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
end

function SP.CreateTalentBar()
    strip = CreateFrame("Button", "ShamanPilotTalentBar", UIParent, "BackdropTemplate")
    strip:SetSize(230, 46)
    strip:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    strip:SetBackdropColor(.08, .1, .13, .92)
    strip:SetBackdropBorderColor(.94, .82, .54, .8)
    strip:SetClampedToScreen(true)
    strip:SetMovable(true)
    strip:RegisterForDrag("LeftButton")
    strip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    SP.PlaceTalentBar()
    strip:SetScript("OnDragStart", function(self) if not SP.db.lockBar then self:StartMoving() end end)
    strip:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        SP.db.talentBarPosition = { point, relative, x, y }
    end)
    strip:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then SP.OpenTalentFrame() else SP.OpenWindow("talents") end
    end)
    strip:SetScript("OnEnter", function(self)
        SP.TooltipAt(self, "ANCHOR_BOTTOM")
        if self.spell then GameTooltip:SetSpellByID(self.spell) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L("Recommendation from the chosen build, not a must."), .6, .65, .7, true)
        GameTooltip:AddLine(L("Left click: talent plan. Right click: talent window."), .94, .82, .54, true)
        GameTooltip:Show()
    end)
    strip:SetScript("OnLeave", GameTooltip_Hide)
    strip.icon = strip:CreateTexture(nil, "ARTWORK")
    strip.icon:SetSize(32, 32)
    strip.icon:SetPoint("LEFT", 4, 0)
    strip.icon:SetTexCoord(.08, .92, .08, .92)
    strip.count = strip:CreateFontString(nil, "OVERLAY")
    strip.count:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    strip.count:SetPoint("BOTTOMRIGHT", strip.icon, "BOTTOMRIGHT", 1, -1)
    strip.title = strip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    strip.title:SetPoint("TOPLEFT", strip.icon, "TOPRIGHT", 6, 4)
    strip.title:SetText(L("Next talent"))
    strip.name = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    strip.name:SetPoint("LEFT", strip.icon, "RIGHT", 6, -1)
    strip.name:SetPoint("RIGHT", -6, 0)
    strip.name:SetJustifyH("LEFT")
    strip.name:SetWordWrap(false)
    strip.detail = strip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    strip.detail:SetPoint("BOTTOMLEFT", strip.icon, "BOTTOMRIGHT", 6, -4)
    strip.detail:SetPoint("RIGHT", -6, 0)
    strip.detail:SetJustifyH("LEFT")
    strip.detail:SetWordWrap(false)
    strip.detail:SetTextColor(.94, .82, .54)
    SP.RefreshTalentBar()
end
