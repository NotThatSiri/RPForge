-- RP Forge: languages (0.10).
--
-- Speaking a language: what you say in the RP chat box (and the game's chat box) is turned into the
-- language you speak, by Glyphic's engine (Glyph/Language.lua). How much of it depends on your fluency;
-- words you don't know yet fall back to your mother tongue. *actions*, (OOC) and links stay English.
--
-- Each profile keeps its own languages, so a character played as a High Elf speaks Thalassian whatever its
-- game race: persona.tongues = { [languageId] = fluency 0..100 }, persona.speaking = languageId,
-- persona.mother = languageId. Without them yet, they come from the race written on the profile (or the
-- game race when that's empty): see Defaults.
--
-- So others can read it: before the line goes out, RP Forge sends RP Forge users who can hear it the real
-- words ("LG": a key for the line and the real words per language, in parts when long). Their RP Forge
-- shows the line in the words of the languages they know. Glyphic users get Glyphic's own message too when
-- it fits (they can't read longer lines; that's Glyphic's limit).
local _, RPF = ...

local Languages = {}
RPF.Languages = Languages

local G = RPF.Glyph
local Lang = G and G.Language
local Comm = RPF.Comm

-- Your languages ---------------------------------------------------------------------------------------

-- Races and the languages they speak: words found in the race on your profile (or the game race), the
-- mother tongue, and other languages known from the start. First match wins, so "high elf" comes before
-- "elf". "common" for the Horde means Orcish: a Horde character's everyday tongue.
local RACES = {
    { words = { "high elf", "high-elf", "quel'dorei", "queldorei", "quel'thalas" }, mother = "thalassian" },
    { words = { "blood elf", "sin'dorei", "sindorei" }, mother = "thalassian", also = { "orcish" } },
    { words = { "void elf", "ren'dorei" }, mother = "thalassian", also = { "common" } },
    { words = { "nightborne", "shal'dorei" }, mother = "shalassian", also = { "orcish" } },
    { words = { "night elf", "kaldorei", "kal'dorei" }, mother = "darnassian", also = { "common" } },
    { words = { "skyborne" }, mother = "skyborne", also = { "common" } },
    { words = { "dark iron" }, mother = "darkiron", also = { "dwarven", "common" } },
    { words = { "dwarf", "dwarven", "wildhammer", "bronzebeard" }, mother = "dwarven", also = { "common" } },
    { words = { "gnome", "gnomish" }, mother = "gnomish", also = { "common" } },
    { words = { "draenei", "lightforged" }, mother = "draenei", also = { "common" } },
    { words = { "worgen", "gilnean" }, mother = "gilnean", also = { "common" } },
    { words = { "kul tiran", "kultiran" }, mother = "common" },
    { words = { "human" }, mother = "common" },
    { words = { "pandaren" }, mother = "pandaren" },
    { words = { "orc", "mag'har" }, mother = "orcish" },
    { words = { "zandalari" }, mother = "zandali", also = { "orcish" } },
    { words = { "troll", "darkspear" }, mother = "zandali", also = { "orcish" } },
    { words = { "tauren", "highmountain" }, mother = "taurahe", also = { "orcish" } },
    { words = { "forsaken", "undead" }, mother = "gutterspeak", also = { "orcish" } },
    { words = { "goblin" }, mother = "goblin", also = { "orcish" } },
    { words = { "vulpera" }, mother = "orcish" },
}
-- Game race file names, for a profile with no race written.
local RACE_FILES = {
    BloodElf = "blood elf", NightElf = "night elf", VoidElf = "void elf", Nightborne = "nightborne",
    DarkIronDwarf = "dark iron", Dwarf = "dwarf", Gnome = "gnome", Draenei = "draenei",
    LightforgedDraenei = "draenei", Worgen = "worgen", KulTiran = "kul tiran", Human = "human",
    Pandaren = "pandaren", Orc = "orc", MagharOrc = "orc", Troll = "troll", ZandalariTroll = "zandalari",
    Tauren = "tauren", HighmountainTauren = "tauren", Scourge = "forsaken", Goblin = "goblin",
    Vulpera = "vulpera",
}

-- The languages of Azeroth's peoples (the rest are creatures, old powers and the like).
local BLIZZARD_PEOPLES = {
    common = true, orcish = true, darnassian = true, thalassian = true, dwarven = true, gnomish = true,
    taurahe = true, zandali = true, draenei = true, gutterspeak = true, goblin = true, pandaren = true,
    gilnean = true, skyborne = true, darkiron = true, shalassian = true, vrykul = true, amani = true,
    gurubashi = true, drakkari = true, lowcommon = true, sindassi = true, tuskarr = true, ogre = true,
    furbolg = true, draconic = true, demonic = true, titan = true, kalimag = true, nerglish = true,
    nazja = true, nerubian = true, ethereal = true, sylvan = true, undead = true,
}

local function Valid(id) return Lang ~= nil and type(id) == "string" and Lang.IsValid(id) end

local function Persona()
    local Profiles = RPF.Profiles
    return Profiles and Profiles.Voice() or nil
end

local function RaceText()
    local profile = RPF.Profiles and RPF.Profiles.GetActive()
    local race = profile and profile.fields and profile.fields.race
    -- No RP Forge profile: the race in your Total RP 3 profile.
    if not profile and RPF.TRP3Link and RPF.TRP3Link.CurrentTRP3Fields then
        local fields = RPF.TRP3Link.CurrentTRP3Fields()
        race = fields and fields.race
    end
    if type(race) == "string" and strtrim(race) ~= "" then return race:lower() end
    if type(UnitRace) == "function" then
        local name, file = UnitRace("player")
        if type(file) == "string" and RACE_FILES[file] then return RACE_FILES[file] end
        if type(name) == "string" then return name:lower() end
    end
    return ""
end

-- The languages a character of this race speaks from the start: mother tongue, { [id] = 100 }.
function Languages.Defaults(race)
    race = (race or RaceText()):lower()
    for _, entry in ipairs(RACES) do
        for _, word in ipairs(entry.words) do
            if race:find(word, 1, true) then
                local tongues = { [entry.mother] = 100 }
                for _, id in ipairs(entry.also or {}) do tongues[id] = 100 end
                return entry.mother, tongues
            end
        end
    end
    local faction = type(UnitFactionGroup) == "function" and UnitFactionGroup("player") or nil
    local common = faction == "Horde" and "orcish" or "common"
    return common, { [common] = 100 }
end

-- The active profile's languages, set up from its race the first time.
local function Mine()
    local persona = Persona()
    if not persona then return nil end
    if type(persona.tongues) ~= "table" then
        persona.mother, persona.tongues = Languages.Defaults()
        persona.speaking = persona.speaking or persona.mother
    end
    return persona
end

function Languages.Name(id)
    if not Valid(id) then return tostring(id or "?") end
    return Lang.GetLanguageName(id) or id
end

-- Fluency in a language, 0..100 (whole numbers; learning keeps the parts in between).
function Languages.Fluency(id)
    local persona = Mine()
    if not persona or not id then return 0 end
    return math.floor(math.max(0, math.min(100, tonumber(persona.tongues[id]) or 0)))
end

-- What each level of fluency means. One number decides both how much you understand and how much of a line
-- you speak in the language (the rest falls back to your mother tongue).
Languages.RANKS = {
    { 100, "Native", "Understands and speaks it perfectly." },
    { 75, "Fluent", "Understands nearly every word, and speaks it with a slip now and then." },
    { 50, "Conversational", "Understands about half of what is said, and gets by speaking it." },
    { 25, "Basics", "Catches a word here and there, and speaks it brokenly." },
    { 1, "A few words", "Picks out the odd word; anything said in it is mostly lost." },
    { 0, "Unknown", "Doesn't understand it at all." },
}
function Languages.Rank(fluency)
    fluency = tonumber(fluency) or 0
    for _, rank in ipairs(Languages.RANKS) do
        if fluency >= rank[1] then return rank[2], rank[3] end
    end
end

function Languages.SetFluency(id, value)
    local persona = Mine()
    if not persona or not Valid(id) then return end
    value = math.max(0, math.min(100, math.floor((tonumber(value) or 0) + 0.5)))
    persona.tongues[id] = value > 0 and value or nil
    if value > 0 and persona.off then persona.off[id] = nil end -- adding it again learns it again
    if persona.speaking == id and value == 0 then persona.speaking = persona.mother end
    RPF.Profiles.PersonaChanged()
    RPF.Send("LANGUAGES_CHANGED")
end

-- Unlearned languages: kept with their fluency, but not in the list you speak from.
function Languages.IsOff(id)
    local persona = Mine()
    return persona ~= nil and type(persona.off) == "table" and persona.off[id] == true
end

function Languages.SetLearned(id, learned)
    local persona = Mine()
    if not persona or not Valid(id) or id == persona.mother then return end
    persona.off = persona.off or {}
    persona.off[id] = (not learned) and true or nil
    if not learned and persona.speaking == id then persona.speaking = persona.mother end
    RPF.Profiles.PersonaChanged()
    RPF.Send("LANGUAGES_CHANGED")
end

-- The languages you know: a list of { id, name, fluency, off }, mother tongue first, then by name. Unlearned
-- ones only with all.
function Languages.Known(all)
    local persona, list = Mine(), {}
    if not persona then return list end
    for id, value in pairs(persona.tongues) do
        local off = Languages.IsOff(id)
        -- (Under 1%, a language you're only starting to pick up by hearing, it isn't on the list yet.)
        if Valid(id) and (tonumber(value) or 0) >= 1 and (all or not off) then
            list[#list + 1] = { id = id, name = Languages.Name(id), fluency = Languages.Fluency(id), off = off }
        end
    end
    table.sort(list, function(a, b)
        if (a.id == persona.mother) ~= (b.id == persona.mother) then return a.id == persona.mother end
        return a.name < b.name
    end)
    return list
end

-- Make a language your mother tongue: you speak it fully, and the words you don't know in another fall back
-- to it.
function Languages.SetMother(id)
    local persona = Mine()
    if not persona or not Valid(id) then return end
    persona.mother = id
    persona.tongues[id] = 100
    if persona.off then persona.off[id] = nil end
    RPF.Profiles.PersonaChanged()
    RPF.Send("LANGUAGES_CHANGED")
end

-- Back to the languages of the race on your profile.
function Languages.Reset()
    local persona = Mine()
    if not persona then return end
    persona.mother, persona.tongues = Languages.Defaults()
    persona.speaking, persona.off = persona.mother, nil
    RPF.Profiles.PersonaChanged()
    RPF.Send("LANGUAGES_CHANGED")
end

-- Languages you don't know yet, to add: the peoples' first, then creatures and the rest.
function Languages.NotKnown()
    local persona, peoples, others = Mine(), {}, {}
    if not persona or not Lang then return peoples, others end
    for _, l in ipairs(Lang.GetPrimaryLanguages()) do
        if l.id ~= "none" and (tonumber(persona.tongues[l.id]) or 0) < 1 then
            local list = BLIZZARD_PEOPLES[l.id] and peoples or others
            list[#list + 1] = { id = l.id, name = l.name }
        end
    end
    table.sort(peoples, function(a, b) return a.name < b.name end)
    table.sort(others, function(a, b) return a.name < b.name end)
    return peoples, others
end

function Languages.Mother()
    local persona = Mine()
    return persona and persona.mother or nil
end

-- The language you speak now, or nil for plain speech.
function Languages.Speaking()
    local persona = Mine()
    local id = persona and persona.speaking
    if id == "none" or not Valid(id) then return nil end
    return id
end

function Languages.SetSpeaking(id)
    local persona = Mine()
    if not persona then return end
    persona.speaking = (id and Valid(id)) and id or "none"
    RPF.Profiles.PersonaChanged()
    RPF.Send("LANGUAGES_CHANGED")
end

-- A language by id or name ("thalassian", "Thalassian", "darn" ...), or nil.
function Languages.Find(text)
    if not Lang or type(text) ~= "string" then return nil end
    text = strtrim(text):lower()
    if text == "" then return nil end
    if Lang.IsValid(text) then return text end
    local best
    for _, l in ipairs(Lang.GetAllLanguages and Lang.GetAllLanguages() or Lang.GetLanguages()) do
        local name = (l.name or ""):lower()
        if name == text then return l.id end
        if not best and name:sub(1, #text) == text then best = l.id end
    end
    return best
end

-- Colours -----------------------------------------------------------------------------------------------
--
-- The [Language] tag is coloured where RP Forge shows a line (the game strips colours from what you say, so
-- each reader's RP Forge paints it). Glyphic's palette (MIT, see CREDITS.md): hand-picked colours for the
-- tongues with a known feel, a steady colour worked out from the name for the rest, a dialect in its parent's.
-- Yours to change on Profile > Languages: RPF.db.languageColours[id] = "rrggbb".

local DEFAULT_HEX = {
    oldgod = "8e4ec6", demonic = "ff9e5e", orcish = "cc5540", darnassian = "7fd4c1", thalassian = "e8c46a",
    dwarven = "c79a5b", gnomish = "6fd0e8", taurahe = "b58a5a", zandali = "6fbf6f", draenei = "9db9e8",
    gutterspeak = "8a9a6b", skyborne = "a8d8e8", common = "d4d4d4", kalimag = "e0844a", titan = "ffd98a",
    draconic = "d9553f", nerubian = "9d86b8", nazja = "5fc4b0", ethereal = "c3b4e8", undead = "8fa38a",
    goblin = "bcd94a", darkiron = "a06050", gilnean = "b0a08c", ogre = "b08040", furbolg = "a8783f",
    vrykul = "9fb6cc", pandaren = "6fc8a8", tuskarr = "88b4c8", nerglish = "5fb0d4",
}

local function HsvToHex(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local m = i % 6
    local r, g, b
    if m == 0 then r, g, b = v, t, p elseif m == 1 then r, g, b = q, v, p elseif m == 2 then r, g, b = p, v, t
    elseif m == 3 then r, g, b = p, q, v elseif m == 4 then r, g, b = t, p, v else r, g, b = v, p, q end
    return string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

local function WorkedOut(id)
    local h = 5381
    for i = 1, #id do h = (h * 33 + id:byte(i)) % 2147483648 end
    local hue = (h % 360) / 360
    local sat = 0.42 + ((math.floor(h / 360) % 26) / 100)
    local val = 0.80 + ((math.floor(h / 9360) % 16) / 100)
    return HsvToHex(hue, sat, val)
end

function Languages.DefaultHex(id)
    if type(id) ~= "string" or id == "" then return "ffffff" end
    if Lang and Lang.CanonicalId then id = Lang.CanonicalId(id) or id end
    if DEFAULT_HEX[id] then return DEFAULT_HEX[id] end
    local parent = Lang and Lang.ParentOf and Lang.ParentOf(id)
    if parent then return DEFAULT_HEX[parent] or WorkedOut(parent) end
    return WorkedOut(id)
end

function Languages.Hex(id)
    local mine = RPF.db.languageColours and RPF.db.languageColours[id]
    if type(mine) == "string" and mine:match("^%x%x%x%x%x%x$") then return mine end
    return Languages.DefaultHex(id)
end

-- hex nil: back to the default.
function Languages.SetHex(id, hex)
    RPF.db.languageColours = RPF.db.languageColours or {}
    RPF.db.languageColours[id] = hex
    RPF.Send("LANGUAGES_CHANGED")
end

-- The language a tag names: "Thalassian", or Glyphic's "Perfect Thalassian" / "Broken Thalassian".
function Languages.TagLanguage(tag)
    if type(tag) ~= "string" then return nil end
    local id = Languages.Find(tag)
    if id and Languages.Name(id):lower() == tag:lower() then return id end
    -- Drop leading words ("Perfect ", "Broken ") until a whole language name is left.
    local rest = tag
    while true do
        rest = rest:match("^%S+%s+(.+)$")
        if not rest then return nil end
        id = Languages.Find(rest)
        if id and Languages.Name(id):lower() == rest:lower() then return id end
    end
end

-- "[Thalassian]" in its colour (colours off: as it is).
function Languages.ColourTag(tag)
    local id = Languages.TagLanguage(tag)
    if not id or RPF.db.settings.languageColours == false then return "[" .. tag .. "]" end
    return "|cff" .. Languages.Hex(id) .. "[" .. tag .. "]|r"
end

-- Speaking ----------------------------------------------------------------------------------------------

-- The switch for the whole system (the RP chat box's language menu, /rpf lang on|off). Off: nothing you say is
-- translated and lines arrive as they were sent.
function Languages.Enabled()
    return Lang ~= nil and RPF.db.settings.languages ~= false
end

function Languages.SetEnabled(on)
    RPF.db.settings.languages = on and true or false
    RPF.Send("LANGUAGES_CHANGED")
end

-- Where you speak your language (Profile > Languages, "Speak your language in"). Guild is off at first: it's
-- mostly out of character.
Languages.CHANNELS = {
    { "SAY", "Say" }, { "YELL", "Yell" }, { "EMOTE", "Emote" }, { "PARTY", "Party" }, { "RAID", "Raid" },
    { "WHISPER", "Whispers" }, { "GUILD", "Guild" },
}
local CHANNEL_DEFAULT = { SAY = true, YELL = true, EMOTE = true, PARTY = true, RAID = true, WHISPER = true, GUILD = false }
local CHANNEL_OF = { PARTY_LEADER = "PARTY", RAID_LEADER = "RAID", RAID_WARNING = "RAID", OFFICER = "GUILD" }

function Languages.SpeaksIn(mode)
    mode = CHANNEL_OF[mode] or mode
    local chosen = RPF.db.settings.languageChannels
    local value
    if type(chosen) == "table" then value = chosen[mode] end
    if value == nil then value = CHANNEL_DEFAULT[mode] end
    return value == true
end

function Languages.SetSpeaksIn(mode, on)
    RPF.db.settings.languageChannels = RPF.db.settings.languageChannels or {}
    RPF.db.settings.languageChannels[mode] = on and true or false
    RPF.Send("LANGUAGES_CHANGED")
end

-- Is speaking languages on now? Only In Character, like accents.
function Languages.Active()
    if not Languages.Enabled() then return false end
    return RPF.Accents == nil or RPF.Accents.IsIC()
end

-- A short number for a line, the same on both sides (the line as it arrives, without its [Language] tag).
local function Key(body)
    local h = 5381
    for i = 1, #body do h = (h * 33 + body:byte(i)) % 4294967296 end
    return string.format("%08x%02x", h, #body % 256)
end
Languages.Key = Key

-- Strip a leading "[Thalassian] " tag; returns the body and the tag (or nil).
local function Untag(text)
    local tag, body = text:match("^%[([^%]]+)%]%s+(.*)$")
    if tag then return body, tag end
    return text, nil
end
Languages.Untag = Untag

-- Turn one post into the language you speak. Returns the line to send and what each language in it says
-- ({ [id] = text }), or nil when nothing changed. Emotes: only the "quoted" words. accentFn(text) puts the
-- accent on what stays English.
function Languages.TranslatePost(text, mode, accentFn)
    -- Speaking plainly: no language at all (not even your mother tongue).
    local speaking = Languages.Speaking()
    if not speaking then return nil end
    local mother = Languages.Mother()
    local strength = Languages.Fluency(speaking)
    local motherId = (mother and mother ~= speaking) and mother or nil
    local langId = speaking

    local function One(piece)
        local marked, marks, meta = Lang.TranslateMarked(piece, strength, langId, motherId, 100, "common")
        if not marks then return nil end
        if accentFn then marked = accentFn(marked) end
        local out = Lang.RestoreMarked(marked, marks)
        local reveals = {}
        for _, id in ipairs(meta.order) do reveals[id] = Lang.RevealMarked(marked, marks, meta, id) end
        return out, reveals, meta
    end

    if mode == "EMOTE" then
        -- Every other piece between straight quotes is speech; the narration stays as written.
        local pieces, inside = {}, false
        for piece in (text .. '"'):gmatch('([^"]*)"') do
            pieces[#pieces + 1] = { text = piece, speech = inside }
            inside = not inside
        end
        local wire, perId, ids, any = {}, {}, {}, false
        for i, p in ipairs(pieces) do
            local out, r
            if p.speech and p.text ~= "" then out, r = One(p.text) end
            if out then
                any = true
                wire[i] = out
                for id, reveal in pairs(r) do
                    if not perId[id] then perId[id] = {}; ids[#ids + 1] = id end
                    perId[id][i] = reveal
                end
            else
                wire[i] = (p.speech and accentFn) and accentFn(p.text) or p.text
            end
        end
        if not any then return nil end
        local function Join(parts)
            local t = {}
            for i = 1, #pieces do t[i] = parts[i] or wire[i] end
            return table.concat(t, '"')
        end
        local reveals = {}
        for _, id in ipairs(ids) do reveals[id] = Join(perId[id]) end
        return Join(wire), reveals
    end

    local out, reveals, meta = One(text)
    if not out then return nil end
    -- The tag says which tongue (the first one in the line); Glyphic users read it too.
    local tag = "[" .. Languages.Name(meta.order[1]) .. "] "
    return tag .. out, reveals
end

-- Who can hear a line in this mode: a list of { channel, target }.
local function Audience(mode, target)
    local list = {}
    if mode == "WHISPER" then
        if target then list[#list + 1] = { "WHISPER", target } end
        return list
    end
    if mode == "GUILD" or mode == "OFFICER" then
        list[#list + 1] = { "GUILD" }
        return list
    end
    local group = Comm.GroupChannel()
    if mode == "PARTY" or mode == "RAID" or mode == "PARTY_LEADER" or mode == "RAID_LEADER" then
        if group then list[#list + 1] = { group } end
        return list
    end
    -- Say, yell, emote: your group, and RP Forge users near you who aren't in it.
    if group then list[#list + 1] = { group } end
    local Chat = RPF.GetModule and RPF.GetModule("RPChat")
    local nearby = Chat and Chat.NearbyForgeUsers and Chat.NearbyForgeUsers() or {}
    for _, name in ipairs(nearby) do
        local short = Ambiguate and Ambiguate(name, "none") or name
        local grouped = UnitInRaid and (UnitInRaid(short) or UnitInParty(short))
        if not (group and grouped) then list[#list + 1] = { "WHISPER", name } end
    end
    return list
end

-- What you said, by key: kept for your own lines, and what others' RP Forge told you.
local heard = {}   -- heard[key] = { at = GetTime(), sender = short name or nil for you, reveals = {}, mine }
local HEARD_FOR = 120

local function Forget()
    local now = GetTime()
    for key, entry in pairs(heard) do
        if now - entry.at > HEARD_FOR then heard[key] = nil end
    end
end

local SEP, EQ = "\031", "\029"

-- Tell those who can hear it what the line says, before it goes out. wire: the line exactly as sent.
function Languages.Share(wire, reveals, mode, target)
    local body = Untag(wire)
    local key = Key(body)
    Forget()
    heard[key] = { at = GetTime(), reveals = reveals, mine = true }
    local parts = { key }
    for id, text in pairs(reveals) do parts[#parts + 1] = id .. EQ .. text end
    local payload = table.concat(parts, SEP)
    for _, to in ipairs(Audience(mode, target)) do
        Comm.SendLong("LG", payload, to[1], to[2])
    end
    -- Glyphic's own message, for Glyphic users (only when it fits in one).
    local glyphic = mode == "SAY" or mode == "YELL" or mode == "EMOTE" or mode == "PARTY" or mode == "RAID"
        or mode == "GUILD" or mode == "WHISPER"
    if glyphic and C_ChatInfo and C_ChatInfo.SendAddonMessage and RPF.db.settings.network then
        for id, text in pairs(reveals) do
            local msg = id .. "\001" .. tostring(Languages.Fluency(id)) .. "\001" .. text .. "\001" .. body
            if #msg <= 240 then
                local dist = (mode == "WHISPER" and "WHISPER") or ((mode == "GUILD") and "GUILD") or Comm.GroupChannel()
                if dist then
                    RPF.SafeCall("glyphic payload", C_ChatInfo.SendAddonMessage, "ToA2", msg, dist,
                        dist == "WHISPER" and target or nil)
                end
            end
        end
    end
end

-- Understanding -----------------------------------------------------------------------------------------

-- Which words of a language you understand: at fluency f, about f in 100 of them, always the same ones (so
-- a word you know stays known, and more come as you learn).
local LISTEN_SALT = "\1rpf-listen"
function Languages.KnowsWord(id, word)
    local f = Languages.Fluency(id)
    if f >= 100 then return true end
    if f <= 0 or not Lang then return false end
    return Lang.WordTranslates(word, f, LISTEN_SALT .. id)
end

-- Do you understand the whole of this language?
function Languages.Understands(id)
    return Languages.Fluency(id) >= 100
end

local WORD = G and G.Text and G.Text.WORD or "[%a']+"

-- Several tongues in one line: each reveal gives back only its own words; put together the ones you know.
local function Merge(wire, list)
    if #list == 0 then return nil end
    if #list == 1 then return list[1] end
    local function Words(s)
        local out, last = {}, 1
        for first, word, after in s:gmatch("()(" .. WORD .. ")()") do
            out[#out + 1] = { gap = s:sub(last, first - 1), word = word }
            last = after
        end
        return out, s:sub(last)
    end
    local base, tail = Words(wire)
    local result = {}
    for i = 1, #base do result[i] = base[i].word end
    for _, text in ipairs(list) do
        local words = Words(text)
        if #words == #base then
            for i = 1, #base do
                if words[i].word ~= base[i].word then result[i] = words[i].word end
            end
        else
            return list[1]
        end
    end
    local out = {}
    for i = 1, #base do out[#out + 1] = base[i].gap .. result[i] end
    return table.concat(out) .. tail
end

-- The line in the words you understand, and the tag, or nil when RP Forge knows nothing of it.
-- mine: your own line (you always know what you said).
-- A reveal cut down to the words you know: each word the language changed comes back in English only if you
-- know it (Languages.KnowsWord). Lines that can't be lined up word for word: all of it from Fluent, none below.
local function Partial(body, reveal, id)
    local f = Languages.Fluency(id)
    if f >= 100 then return reveal end
    if f <= 0 then return nil end
    local function Words(s)
        local out, last = {}, 1
        for first, word, after in s:gmatch("()(" .. WORD .. ")()") do
            out[#out + 1] = { gap = s:sub(last, first - 1), word = word }
            last = after
        end
        return out, s:sub(last)
    end
    local said, tail = Words(body)
    local meant = Words(reveal)
    if #said ~= #meant then return f >= 75 and reveal or nil end
    local out, any = {}, false
    for i = 1, #said do
        local word = said[i].word
        if meant[i].word ~= word and Languages.KnowsWord(id, meant[i].word) then
            word, any = meant[i].word, true
        end
        out[#out + 1] = said[i].gap .. word
    end
    if not any then return nil end
    return table.concat(out) .. tail
end

function Languages.Decode(text, mine)
    if not Languages.Enabled() or type(text) ~= "string" or RPF.IsSecret(text) then return nil end
    local body, tag = Untag(text)
    local entry = heard[Key(body)]
    if not entry then return nil end
    local known = {}
    for id, reveal in pairs(entry.reveals) do
        local part = (mine or entry.mine) and reveal or Partial(body, reveal, id)
        if part then known[#known + 1] = part end
    end
    -- Hearing it teaches you a little (once a line).
    if not (mine or entry.mine) and not entry.taught then
        entry.taught = true
        for id, reveal in pairs(entry.reveals) do Languages.Heard(id, reveal, entry.sender) end
    end
    local decoded = Merge(body, known)
    if not decoded or decoded == body then return nil, tag end
    return decoded, tag
end

-- Writing in a language (Writing.lua): what a reader sees of text written in language id. The words they know
-- (at their fluency, the same ones as in speech) in English, the rest in the language. Returns the text and
-- whether any of it is in the language. Reading teaches a little, like hearing (once a text, see Writing).
function Languages.ReadWritten(text, id)
    if type(text) ~= "string" or text == "" or not Valid(id) or not Languages.Enabled() then return text, false end
    if Lang.IsNoTongue(id) or Languages.Fluency(id) >= 100 then return text, false end
    local marked, marks, meta = Lang.TranslateMarked(text, 100, id, nil, 100, "common")
    if not marks then return text, false end
    local foreign = Lang.RestoreMarked(marked, marks)
    local reveal = Lang.RevealMarked(marked, marks, meta, id)
    if not foreign or foreign == text then return text, false end
    return Partial(foreign, reveal or text, id) or foreign, true
end

-- Full immersion ---------------------------------------------------------------------------------------
--
-- The game shows you your own faction's speech in plain words, Common or Orcish, whatever your character
-- knows. With full immersion on, RP Forge scrambles the words of it you don't understand, with the game's own
-- word lists (Glyphic's Immersion.lua): at 1% Common almost all of it, at 60% a word here and there. *Actions*,
-- (OOC) and links stay readable; in an emote only the "quoted" words are speech. Its own list of chats, so
-- party can stay readable. Lines in RP languages are left to Decode; languages the game already scrambles for
-- you (the other faction's) are left as they are.

-- The game's numbers for its languages, and RP Forge's names for them (Glyphic's list).
local GAME_LANGUAGES = {
    [1] = "orcish", [2] = "darnassian", [3] = "taurahe", [6] = "dwarven", [7] = "common", [8] = "demonic",
    [9] = "titan", [10] = "thalassian", [11] = "draconic", [12] = "kalimag", [13] = "gnomish", [14] = "zandali",
    [33] = "gutterspeak", [35] = "draenei", [39] = "gilnean", [40] = "goblin", [42] = "pandaren",
    [43] = "pandaren", [44] = "pandaren", [168] = "sprite", [179] = "nerglish", [180] = "moonkin",
    [181] = "thalassian", [182] = "thalassian", [303] = "furbolg",
}

Languages.IMMERSION_CHANNELS = {
    { "SAY", "Say" }, { "YELL", "Yell" }, { "EMOTE", "Emote" }, { "PARTY", "Party" }, { "RAID", "Raid" },
    { "WHISPER", "Whispers" }, { "GUILD", "Guild" },
}
local IMMERSION_DEFAULT = { SAY = true, YELL = true, EMOTE = true }

function Languages.ImmersionOn() return Languages.Enabled() and RPF.db.settings.immersion == true end
-- The choice itself (shown on its switch), whether or not Languages are on.
function Languages.ImmersionChosen() return RPF.db.settings.immersion == true end
function Languages.SetImmersion(on)
    RPF.db.settings.immersion = on and true or false
    -- Full immersion needs Languages: turning it on turns them on too.
    if on and RPF.db.settings.languages == false then
        RPF.db.settings.languages = true
        RPF.Print("Languages are on again, for full immersion.")
    end
    RPF.Send("LANGUAGES_CHANGED")
end

function Languages.ImmersesIn(mode)
    mode = CHANNEL_OF[mode] or mode
    local chosen = RPF.db.settings.immersionChannels
    local value
    if type(chosen) == "table" then value = chosen[mode] end
    if value == nil then value = IMMERSION_DEFAULT[mode] end
    return value == true
end

function Languages.SetImmersesIn(mode, on)
    RPF.db.settings.immersionChannels = RPF.db.settings.immersionChannels or {}
    RPF.db.settings.immersionChannels[mode] = on and true or false
    RPF.Send("LANGUAGES_CHANGED")
end

-- The game's number for the language you speak by default (Common or Orcish).
local function DefaultGameLanguage()
    if type(GetDefaultLanguage) == "function" then
        local ok, _, id = pcall(GetDefaultLanguage, "player")
        if ok and type(id) == "number" and id ~= 0 then return id end
    end
    local faction = type(UnitFactionGroup) == "function" and UnitFactionGroup("player") or nil
    return faction == "Horde" and 1 or 7
end

-- Does the game let your character read this language (it's one of the game's languages you know)?
local function GameKnows(number)
    if number == DefaultGameLanguage() then return true end
    if type(GetNumLanguages) ~= "function" or type(GetLanguageByIndex) ~= "function" then return false end
    for i = 1, GetNumLanguages() or 0 do
        local _, id = GetLanguageByIndex(i)
        if id == number then return true end
    end
    return false
end

-- A plain line from another player, scrambled where you don't understand its language; nil when nothing
-- changes. mode: "SAY", "EMOTE", "PARTY"... gameLanguage: the game's number for the line's language (0 or
-- nil: the everyday one).
function Languages.Immerse(text, mode, gameLanguage)
    if not Languages.ImmersionOn() or not Languages.ImmersesIn(mode) then return nil end
    if type(text) ~= "string" or text == "" or RPF.IsSecret(text) or (RPF.Accents and RPF.Accents.IsOOC(text)) then return nil end
    local Immersion = G and G.Immersion
    if not Immersion then return nil end
    local number = (type(gameLanguage) == "number" and gameLanguage ~= 0) and gameLanguage or DefaultGameLanguage()
    if not GameKnows(number) then return nil end -- already scrambled by the game
    local id = GAME_LANGUAGES[number]
    if not id or not Immersion.HasWords(number) then return nil end
    local f = Languages.Fluency(id)
    if f >= 100 then return nil end
    local skill = Immersion.SkillFromFluency(f)
    local function Scramble(piece)
        -- *Actions* stay readable.
        local out, pos = {}, 1
        for a, b in function() return piece:find("%*[^%*]*%*", pos) end do
            out[#out + 1] = Immersion.Garble(piece:sub(pos, a - 1), number, skill, nil, true) or piece:sub(pos, a - 1)
            out[#out + 1] = piece:sub(a, b)
            pos = b + 1
        end
        out[#out + 1] = Immersion.Garble(piece:sub(pos), number, skill, nil, true) or piece:sub(pos)
        return table.concat(out)
    end
    local result
    if mode == "EMOTE" then
        result = text:gsub('(")([^"]*)(")', function(a, inner, b) return a .. Scramble(inner) .. b end)
    else
        result = Scramble(text)
    end
    if result == text then return nil end
    return result
end

-- Learning by hearing -----------------------------------------------------------------------------------
--
-- Each word you hear in a language you don't speak perfectly teaches you a little: HEAR_PER_WORD of a
-- percent, at most HEAR_PER_DAY percent a day for each language, so it grows over weeks of roleplay and not in
-- one evening. Lines in RP Forge or Glyphic languages count, and so do the game's own: plain speech from other
-- players is in their everyday tongue (Common for the Alliance, Orcish for the Horde) or the language the game
-- says it's in. Lessons (0.10.4) teach faster. Off with "Learn by hearing" on Profile > Languages.
local HEAR_PER_WORD = 0.04
local HEAR_PER_DAY = 3

function Languages.LearnsByHearing() return RPF.db.settings.languageHearing ~= false end
function Languages.SetLearnsByHearing(on)
    RPF.db.settings.languageHearing = on and true or false
    RPF.Send("LANGUAGES_CHANGED")
end

-- Add learning to a language (can go past the daily limit when capped is false: lessons, and the like).
function Languages.AddFluency(id, amount, capped)
    local persona = Mine()
    if not persona or not Valid(id) or (tonumber(amount) or 0) <= 0 then return 0 end
    local now = tonumber(persona.tongues[id]) or 0
    if now >= 100 then return 0 end
    if capped ~= false then
        local today = date("%Y-%m-%d")
        persona.heardToday = (type(persona.heardToday) == "table" and persona.heardToday.day == today)
            and persona.heardToday or { day = today }
        local room = HEAR_PER_DAY - (persona.heardToday[id] or 0)
        if room <= 0 then return 0 end
        amount = math.min(amount, room)
        persona.heardToday[id] = (persona.heardToday[id] or 0) + amount
    end
    local before = math.floor(now)
    persona.tongues[id] = math.min(100, now + amount)
    -- Only a new whole percent is news (the list, the menu).
    if math.floor(persona.tongues[id]) ~= before then
        if before == 0 then
            RPF.Print("you've picked up a few words of " .. Languages.Name(id) .. " (Profile > Languages).")
        end
        RPF.Profiles.PersonaChanged()
        RPF.Send("LANGUAGES_CHANGED")
    end
    return amount
end

-- Words of speech in a text: not *actions*, (OOC) or links.
local function SpokenWords(text)
    text = text:gsub("|H.-|h.-|h", " "):gsub("%b()", " "):gsub("%*[^%*]*%*", " ")
    local n = 0
    for _ in text:gmatch(WORD) do n = n + 1 end
    return n
end

-- Heard some words in a language.
function Languages.Heard(id, text, sender)
    if not Languages.Enabled() or not Valid(id) or type(text) ~= "string" then return end
    if Languages.Fluency(id) >= 100 then return end
    local words = SpokenWords(text)
    if words <= 0 then return end
    -- Your teacher, in a lesson: their words count extra (lessons have their own daily limit).
    if sender and RPF.Lessons and RPF.Lessons.HeardFrom(sender, id, words) then return end
    if Languages.LearnsByHearing() then Languages.AddFluency(id, words * HEAR_PER_WORD) end
end

-- The game's own speech from players: plain lines (no RP language tag) are in their everyday tongue.
local HEARD_EVENTS = {
    CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_EMOTE = true, CHAT_MSG_PARTY = true,
    CHAT_MSG_PARTY_LEADER = true, CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true,
}
local function GameLanguage(languageName)
    if type(languageName) == "string" and languageName ~= "" then
        local id = Languages.Find(languageName)
        if id then return id end
    end
    local faction = type(UnitFactionGroup) == "function" and UnitFactionGroup("player") or nil
    return faction == "Horde" and "orcish" or "common"
end
for event in pairs(HEARD_EVENTS) do
    RPF.OnEvent(event, function(text, sender, languageName)
        if RPF.IsSecret(text) or RPF.IsSecret(sender) or Comm.IsSelf(sender) then return end
        if type(text) ~= "string" or text == "" or (RPF.Accents and RPF.Accents.IsOOC(text)) then return end
        local body, tag = Untag(text)
        if (tag and Languages.TagLanguage(tag)) or heard[Key(body)] then return end -- an RP language: Decode counts it
        if event == "CHAT_MSG_EMOTE" then
            -- Only the "quoted" words of an emote are speech.
            local spoken = {}
            for quote in text:gmatch('"([^"]*)"') do spoken[#spoken + 1] = quote end
            text = table.concat(spoken, " ")
        end
        Languages.Heard(GameLanguage(RPF.IsSecret(languageName) and nil or languageName), text)
    end)
end

-- What RP Forge users tell us their lines say.
Comm.On("LG", function(payload, sender)
    local fields = { strsplit(SEP, payload or "") }
    local key = fields[1]
    if not key or key == "" then return end
    local reveals = {}
    for i = 2, #fields do
        local id, text = fields[i]:match("^([^" .. EQ .. "]+)" .. EQ .. "(.*)$")
        if id and Valid(id) then reveals[id] = text end
    end
    Forget()
    heard[key] = { at = GetTime(), sender = sender, reveals = reveals }
    RPF.Send("LANGUAGE_HEARD", key, sender)
end)

-- Glyphic users' messages ("ToA2": language, strength, real words, the line), so their lines can be read too.
local GLYPHIC_PREFIX = "ToA2"
RPF.OnEvent("PLAYER_LOGIN", function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, GLYPHIC_PREFIX)
    end
end)
RPF.OnEvent("CHAT_MSG_ADDON", function(prefix, text, _, sender)
    if prefix ~= GLYPHIC_PREFIX or RPF.IsSecret(text) or RPF.IsSecret(sender) or Comm.IsSelf(sender) then return end
    local id, _, words, line = tostring(text):match("^(.-)\001(%d+)\001(.-)\001(.*)$")
    if not id or not Valid(id) or line == "" then return end
    local key = Key(line)
    Forget()
    local entry = heard[key]
    if not entry or entry.mine then
        entry = { at = GetTime(), sender = sender, reveals = {} }
        heard[key] = entry
    end
    entry.reveals[id] = words
    RPF.Send("LANGUAGE_HEARD", key, sender)
end)

-- At most max bytes, never cutting a letter in half.
function Languages.Fit(text, max)
    if #text <= max then return text end
    text = text:sub(1, max)
    -- A letter of several bytes cut short: drop its first bytes too.
    local lead = text:match("()[\192-\255][\128-\191]*$")
    if lead then
        local b = text:byte(lead)
        local need = b >= 240 and 4 or b >= 224 and 3 or 2
        if #text - lead + 1 < need then text = text:sub(1, lead - 1) end
    end
    return text
end

-- The game's chat box and chat window ----------------------------------------------------------------


-- Glyphic is still on: let it do the game's chat box, so lines aren't translated twice.
local function GlyphicSpeaks()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Glyphic")
    return loaded and type(GlyphicDB) == "table" and GlyphicDB.inCharacter == true
end

local toldGlyphic = false
local function BeforeSend(_, editBox)
    if not (editBox and editBox.GetText and editBox.SetText) then return end
    if RPF.db.settings.languagesGameChat == false or not Languages.Active() then return end
    if InCombatLockdown and InCombatLockdown() then return end -- the game blocks changing it then
    local text = editBox:GetText()
    if type(text) ~= "string" or text == "" or RPF.IsSecret(text) or RPF.Accents.IsOOC(text) then return end
    local mode = (editBox.GetAttribute and editBox:GetAttribute("chatType")) or "SAY"
    if not Languages.SpeaksIn(mode) then return end
    if GlyphicSpeaks() then
        if not toldGlyphic then
            toldGlyphic = true
            RPF.Print("Glyphic is speaking for you in the game's chat box, so RP Forge leaves it alone. "
                .. "Turn Glyphic off (or its In Character) to use RP Forge's languages there.")
        end
        return
    end
    local target = mode == "WHISPER" and editBox.GetAttribute and editBox:GetAttribute("tellTarget") or nil
    local accent = (mode == "SAY" or mode == "YELL" or mode == "EMOTE") and function(piece) return RPF.Accents.Apply(piece, "SAY") end or nil
    local wire, reveals = Languages.TranslatePost(text, mode, accent)
    if not wire then return end
    wire = Languages.Fit(wire, 255)
    Languages.Share(wire, reveals, mode, target)
    editBox:SetText(wire)
end

RPF.OnEvent("PLAYER_LOGIN", function()
    if EventRegistry and EventRegistry.RegisterCallback then
        RPF.SafeCall("languages pre-send", EventRegistry.RegisterCallback, EventRegistry,
            "ChatFrame.OnEditBoxPreSendText", BeforeSend, Languages)
    end
end)

-- The game's chat window: lines in an RP language in the words you understand.
local FILTER_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
}
local FILTER_MODE = {
    CHAT_MSG_SAY = "SAY", CHAT_MSG_YELL = "YELL", CHAT_MSG_EMOTE = "EMOTE", CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY", CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "GUILD",
}
local function Filter(_, event, msg, sender, ...)
    if RPF.IsSecret(msg) or RPF.IsSecret(sender) then return false end
    local mine = event == "CHAT_MSG_WHISPER_INFORM" or Comm.IsSelf(sender)
    local decoded, tag = Languages.Decode(msg, mine)
    if not decoded then
        -- Not understood (or not told): the tag still shows in its colour.
        if not Languages.Enabled() then return false end
        local body, rawTag = Untag(msg)
        if not rawTag or not Languages.TagLanguage(rawTag) then
            -- A plain line: scrambled where you don't know its language (full immersion).
            if mine or rawTag or heard[Key(body)] then return false end
            local gameLanguage = select(8, ...) -- the line's language number (the 10th of the event)
            local scrambled = FILTER_MODE[event] and Languages.Immerse(msg, FILTER_MODE[event], gameLanguage)
            if not scrambled then return false end
            return false, scrambled, sender, ...
        end
        return false, Languages.ColourTag(rawTag) .. " " .. body, sender, ...
    end
    return false, (tag and (Languages.ColourTag(tag) .. " ") or "") .. decoded, sender, ...
end
if ChatFrame_AddMessageEventFilter then
    for _, event in ipairs(FILTER_EVENTS) do ChatFrame_AddMessageEventFilter(event, Filter) end
end

-- The menu of the language button in the RP chat box: the languages you know, or plain speech.
function Languages.ShowMenu(owner)
    local UI = RPF.UI
    local speaking = Languages.Speaking()
    local items = {}
    local on = Languages.Enabled()
    items[#items + 1] = { "Languages on", function() Languages.SetEnabled(not on) end, checked = on }
    items[#items + 1] = "-"
    for _, l in ipairs(on and Languages.Known() or {}) do
        local id = l.id
        items[#items + 1] = { l.name .. "  |cff999999" .. l.fluency .. "%" .. (id == Languages.Mother() and ", mother tongue" or "") .. "|r",
            function() Languages.SetSpeaking(id) end, checked = speaking == id }
    end
    if on then
        items[#items + 1] = "-"
        items[#items + 1] = { "Plainly: no language, just what you write", function() Languages.SetSpeaking(nil) end, checked = speaking == nil }
    else
        items[#items + 1] = { "Off: you speak plainly, and others' lines show as they were sent", nil, disabled = true }
    end
    items[#items + 1] = "-"
    items[#items + 1] = { "Your languages...", function() RPF.UI.OpenProfile("languages") end }
    UI.ShowMenu(owner, items)
end

-- Slash command ---------------------------------------------------------------------------------------

RPF.AddCommand("lang", "Languages: /rpf lang (list), /rpf lang <name> (speak it), /rpf lang add|remove <name> [fluency], /rpf lang on|off", function(rest)
    rest = strtrim(rest or "")
    local verb, more = rest:match("^(%S+)%s*(.*)$")
    verb = verb and verb:lower()
    if verb == "add" or verb == "remove" then
        local name, value = more:match("^(.-)%s*(%d*)$")
        local id = Languages.Find(name)
        if not id then RPF.Print("no language called \"" .. (name or "") .. "\".") return end
        Languages.SetFluency(id, verb == "remove" and 0 or (tonumber(value) or 1))
        RPF.Print(Languages.Name(id) .. (verb == "remove" and " removed." or (": fluency " .. Languages.Fluency(id) .. "%.")))
        return
    end
    if verb == "on" or verb == "off" then
        Languages.SetEnabled(verb == "on")
        RPF.Print("languages " .. verb .. ".")
        return
    end
    if rest ~= "" then
        if rest:lower() == "none" or rest:lower() == "plain" then
            Languages.SetSpeaking(nil)
            RPF.Print("speaking plainly.")
            return
        end
        local id = Languages.Find(rest)
        if not id then RPF.Print("no language called \"" .. rest .. "\".") return end
        if Languages.Fluency(id) <= 0 then RPF.Print("you don't know " .. Languages.Name(id) .. " yet (/rpf lang add " .. id .. ").") return end
        if Languages.IsOff(id) then Languages.SetLearned(id, true) end
        Languages.SetSpeaking(id)
        RPF.Print("speaking " .. Languages.Name(id) .. ".")
        return
    end
    local parts = {}
    for _, l in ipairs(Languages.Known()) do
        parts[#parts + 1] = l.name .. " " .. l.fluency .. "%" .. (l.id == Languages.Mother() and " (mother tongue)" or "")
    end
    local speaking = Languages.Speaking()
    RPF.Print("you know " .. (#parts > 0 and table.concat(parts, ", ") or "no languages") .. ". Speaking: "
        .. (speaking and Languages.Name(speaking) or "plainly") .. (Languages.Active() and "" or " (only while In Character)") .. ".")
end)
