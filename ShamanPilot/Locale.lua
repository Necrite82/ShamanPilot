local _, SP = ...

-- English is the key and the fallback. Each file in Locales adds the table
-- for its own client language.
SP.Translations = {}

local active

function SP.L(text)
    if active == nil then
        active = SP.Translations[GetLocale and GetLocale() or "enUS"] or false
    end
    return active and active[text] or text
end
