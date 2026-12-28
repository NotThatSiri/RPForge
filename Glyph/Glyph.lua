-- RP Forge: languages (0.10). The namespace for the files taken from Glyphic.
--
-- Language.lua, BlizzardWords.lua, Accent.lua and Immersion.lua come from Glyphic by JesseMods (MIT licence,
-- see CREDITS.md), changed where marked "RP Forge:". They share RPF.Glyph as their namespace (Glyphic's
-- `ns`), so their names (Language, Accent, Text...) don't mix with the rest of RP Forge. RP Forge's own
-- code reaches them as RPF.Glyph.Language, RPF.Glyph.Accent and RPF.Glyph.Immersion.
local _, RPF = ...

local Glyph = {}
RPF.Glyph = Glyph

-- Glyphic's translations table: RP Forge is English only, so every text is its own translation.
Glyph.L = setmetatable({}, { __index = function(_, key) return key end })

-- The language accents are written for (Accent.lua has French, German... rules for some accents).
function Glyph.ActiveLocale()
    local code = GetLocale and GetLocale() or "enUS"
    if code == "enGB" then code = "enUS" end
    return code
end
function Glyph.Relocalize() end
