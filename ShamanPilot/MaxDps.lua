local addon, SP = ...

-- MaxDps lights up the button of the spell to cast next, but it only looks on
-- the usual action bars. Totems that live on our bars would count as "not
-- found on action bars", so we show it our buttons as well: it then glows
-- them like any other.
local shared = {}
local hooked = false

function SP.ShareButton(button)
    shared[#shared + 1] = button
end

local function spellOf(button)
    local spell = SP.Number(button:GetAttribute("spell"))
    if spell and button:GetAttribute("type") == "spell" then return spell end
end

local function show()
    local dps = MaxDps
    if type(dps) ~= "table" or type(dps.AddButton) ~= "function" then return end
    for _, button in ipairs(shared) do
        local spell = spellOf(button)
        if spell then dps:AddButton(spell, button) end
    end
end

-- A spell on our buttons changed: MaxDps looks again (it waits a moment and
-- only does so while its rotation runs). Our bars refresh often, so only when
-- something really is different.
local told
function SP.TellMaxDps()
    local dps = MaxDps
    if type(dps) ~= "table" or type(dps.ButtonFetch) ~= "function" then return end
    local now = {}
    for index, button in ipairs(shared) do now[index] = spellOf(button) or 0 end
    now = table.concat(now, ",")
    if now == told then return end
    told = now
    pcall(dps.ButtonFetch, dps, "SHAMANPILOT")
end

-- MaxDps forgets every button before it looks at the bars. Going along with
-- its Blizzard bars puts ours in before it picks the next spell.
function SP.HookMaxDps()
    local dps = MaxDps
    if hooked or type(dps) ~= "table" then return end
    local step = type(dps.FetchBlizzard) == "function" and "FetchBlizzard" or type(dps.Fetch) == "function" and "Fetch"
    if not step then return end
    hooked = true
    hooksecurefunc(dps, step, show)
    hooksecurefunc(SP, "UpdateBarActions", SP.TellMaxDps)
    hooksecurefunc(SP, "UpdateCompactActions", SP.TellMaxDps)
    hooksecurefunc(SP, "UpdateWeaponActions", SP.TellMaxDps)
    hooksecurefunc(SP, "ShowPickedTotem", SP.TellMaxDps)
    SP.TellMaxDps()
end
