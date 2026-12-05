-- RP Forge: names in chat.
--
-- In the RP chat, names of people in the chat (their roleplay names, nicknames and first names) show in
-- their colour, and your own names stand out in the accent colour. A message that mentions you is marked,
-- and can play a sound.
-- Your names (this character): your first name, the words of your roleplay name and your nicknames, unless
-- you write your own list in Settings > Chat.
--
-- Links, icons and colour codes in a message are left alone: only the words you can read are looked at.
-- The result has no colour codes inside other colour codes, so it reads the same on every client.
local _, RPF = ...
local UI = RPF.UI

local Mentions = {}
RPF.Mentions = Mentions

-- Words that are part of names but don't name anyone on their own.
local SKIP = {
    the = true, of = true, ["and"] = true, von = true, van = true, der = true, den = true, del = true, ["la"] = true,
    sir = true, lady = true, lord = true, dame = true, master = true, mistress = true, miss = true, mister = true,
    captain = true, commander = true, sergeant = true, lieutenant = true, general = true, knight = true,
    brother = true, sister = true, father = true, mother = true, elder = true, high = true, priest = true,
    priestess = true, doctor = true, king = true, queen = true, prince = true, princess = true, baron = true,
    baroness = true, duke = true, duchess = true, count = true, countess = true, archmage = true, magister = true,
    young = true, old = true, little = true, big = true,
}
local MIN_LENGTH = 3
local WORD = "[%w\128-\255]+"

Mentions.SOUNDS = {
    { key = "bell", label = "Bell", kit = "TELL_MESSAGE", id = 3081 },
    { key = "warning", label = "Warning", kit = "RAID_WARNING", id = 8959 },
    { key = "ready", label = "Ready check", kit = "READY_CHECK", id = 8960 },
    { key = "ping", label = "Map ping", kit = "MAP_PING", id = 3175 },
}
local SOUND_SECONDS = 3 -- at most one sound this often
local lastSound = -100

local function StripCodes(text)
    return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

-- Add each usable word of text to set, as set[word] = value.
local function AddWords(set, text, value)
    for word in StripCodes(text):gmatch(WORD) do
        local lower = word:lower()
        if #lower >= MIN_LENGTH and not SKIP[lower] and not lower:match("^%d+$") then set[lower] = value end
    end
end
Mentions.AddWords = AddWords

-- Settings ----------------------------------------------------------------------------------------------

function Mentions.HighlightOn() return RPF.db.settings.chatHighlight ~= false end
function Mentions.SoundKey() return RPF.db.settings.mentionSound or "bell" end
function Mentions.SoundOn() return RPF.db.settings.mentionSoundOn ~= false end

-- Your names worked out from your character and profile: first name, roleplay name, nicknames.
function Mentions.AutomaticNames()
    local list, seen = {}, {}
    local function Add(text)
        local set = {}
        AddWords(set, text, true)
        -- Keep the order the words came in.
        for word in StripCodes(text):gmatch(WORD) do
            local lower = word:lower()
            if set[lower] and not seen[lower] then
                seen[lower] = true
                list[#list + 1] = word
            end
        end
    end
    local full = RPF.PlayerName and RPF.PlayerName("player") or UnitName("player")
    if type(full) == "string" then Add((full:match("^(%S+)") or full):gsub("%-.*$", "")) end
    local fields = RPF.Sharing and RPF.Sharing.BuildFields and RPF.Sharing.BuildFields()
    if fields then
        Add(fields.NA)
        Add(fields.NI)
    end
    return list
end

-- The list in use, as text for the box: your own list, or the automatic one.
function Mentions.NamesText()
    local own = RPF.char and RPF.char.mentionNames
    if own then return own end
    return table.concat(Mentions.AutomaticNames(), ", ")
end

function Mentions.IsAutomatic() return not (RPF.char and RPF.char.mentionNames) end

-- Save your own list (nil goes back to the automatic one).
function Mentions.SetNames(text)
    if not RPF.char then return end
    if text and strtrim(text) == strtrim(table.concat(Mentions.AutomaticNames(), ", ")) then text = nil end
    RPF.char.mentionNames = text
    Mentions.Forget()
    RPF.Send("MENTIONS_CHANGED")
end

-- { word = true } for the words that mean you. Kept until your profile or list changes.
local myNames
RPF.Listen("PROFILE_CHANGED", function() myNames = nil end)
RPF.Listen("MENTIONS_CHANGED", function() myNames = nil end)
RPF.Listen("DATA_READY", function() myNames = nil end)
function Mentions.Forget() myNames = nil end
function Mentions.MyNames()
    if myNames then return myNames end
    local set = {}
    myNames = set
    local own = RPF.char and RPF.char.mentionNames
    if own then
        for part in own:gmatch("[^,]+") do
            local word = strtrim(part):lower()
            if word ~= "" then set[word] = true end
        end
    else
        for _, word in ipairs(Mentions.AutomaticNames()) do set[word:lower()] = true end
    end
    return set
end

function Mentions.PlaySound(key, always)
    if not always and (not Mentions.SoundOn() or (GetTime() - lastSound) < SOUND_SECONDS) then return end
    key = key or Mentions.SoundKey()
    for _, sound in ipairs(Mentions.SOUNDS) do
        if sound.key == key then
            lastSound = GetTime()
            local id = (SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id
            pcall(PlaySound, id, "Master")
            return
        end
    end
end

-- Highlighting ------------------------------------------------------------------------------------------

-- Split text into runs of { colour = code or nil, text, fixed = true for links and icons }, reading colour
-- codes as the game does (|c starts one, |r goes back to the one before).
local function Runs(text)
    local runs, stack, i, n = {}, {}, 1, #text
    local function Emit(s, fixed)
        if s ~= "" then runs[#runs + 1] = { colour = stack[#stack], text = s, fixed = fixed } end
    end
    while i <= n do
        local p = text:find("|", i, true)
        if not p then
            Emit(text:sub(i))
            break
        end
        Emit(text:sub(i, p - 1))
        local code = text:sub(p + 1, p + 1)
        local hex = text:sub(p + 2, p + 9)
        if code == "c" and #hex == 8 and hex:match("^%x+$") then
            stack[#stack + 1] = text:sub(p, p + 9)
            i = p + 10
        elseif code == "r" then
            stack[#stack] = nil
            i = p + 2
        elseif code == "H" then
            -- |Hdata|h[shown]|h: kept whole.
            local a = text:find("|h", p + 2, true)
            local b = a and text:find("|h", a + 2, true)
            local stop = b and b + 1 or n
            Emit(text:sub(p, stop), true)
            i = stop + 1
        elseif code == "T" or code == "A" then
            local close = text:find(code == "T" and "|t" or "|a", p + 2, true)
            local stop = close and close + 1 or n
            Emit(text:sub(p, stop), true)
            i = stop + 1
        else
            Emit(text:sub(p, p + 1), true) -- "||" and anything else
            i = p + 2
        end
    end
    return runs
end

-- others: { word = colour code } for other people (only capitalised words count, so "will" isn't Will).
-- mine: { word = true } for you, or nil. Returns the new text and whether it mentions you.
function Mentions.Highlight(text, others, mine)
    if not text or text == "" then return text, false end
    local mineCode = UI.ColorCode("accent")
    local out, mentioned = {}, false
    local function Put(colour, s)
        local last = out[#out]
        if last and last.colour == colour then last.text = last.text .. s else out[#out + 1] = { colour = colour, text = s } end
    end
    for _, run in ipairs(Runs(text)) do
        if run.fixed then
            Put(run.colour, run.text)
        else
            local s, pos = run.text, 1
            while true do
                local a, b = s:find(WORD, pos)
                if not a then break end
                local word = s:sub(a, b)
                local lower = word:lower()
                local colour
                if mine and mine[lower] then
                    colour = mineCode
                    mentioned = true
                elseif others and others[lower] and (word:match("^%u") or word:byte(1) >= 128) then
                    colour = others[lower]
                end
                if colour then
                    if a > pos then Put(run.colour, s:sub(pos, a - 1)) end
                    Put(colour, word)
                    pos = b + 1
                else
                    -- Keep scanning after this word; the plain text is put in one piece below.
                    Put(run.colour, s:sub(pos, b))
                    pos = b + 1
                end
            end
            if pos <= #s then Put(run.colour, s:sub(pos)) end
        end
    end
    local parts = {}
    for _, run in ipairs(out) do
        parts[#parts + 1] = run.colour and (run.colour .. run.text .. "|r") or run.text
    end
    return table.concat(parts), mentioned
end

-- Does this text mention you? (Ignores links.)
function Mentions.MentionsMe(text)
    if not text or text == "" then return false end
    local mine = Mentions.MyNames()
    if not next(mine) then return false end
    local _, mentioned = Mentions.Highlight(text, nil, mine)
    return mentioned or Mentions.HasPhrase(text, mine)
end

-- Which of your names a text matched: "the word Ashe", "the phrase old tom", or nil.
function Mentions.Why(text)
    if not text or text == "" then return nil end
    local mine = Mentions.MyNames()
    for word in StripCodes(text):gmatch(WORD) do
        if mine[word:lower()] then return "the word " .. word end
    end
    local plain = " " .. StripCodes(text):lower():gsub("[^%w\128-\255]+", " ") .. " "
    for word in pairs(mine) do
        if word:find(" ", 1, true) and plain:find(" " .. word:gsub("[^%w\128-\255]+", " ") .. " ", 1, true) then
            return "the phrase " .. word
        end
    end
    return nil
end

-- Names that are phrases ("Old Tom") can be in your own list too.
local function MineHasPhrase(mine)
    for word in pairs(mine) do if word:find(" ", 1, true) then return true end end
    return false
end

-- A phrase in your list counts when the text has it, in any case.
function Mentions.HasPhrase(text, mine)
    if not MineHasPhrase(mine) then return false end
    local plain = " " .. StripCodes(text):lower():gsub("[^%w\128-\255]+", " ") .. " "
    for word in pairs(mine) do
        if word:find(" ", 1, true) and plain:find(" " .. word:gsub("[^%w\128-\255]+", " ") .. " ", 1, true) then
            return true
        end
    end
    return false
end
