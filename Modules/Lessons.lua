-- RP Forge: language lessons.
--
-- Someone Fluent (75%+) in a language offers to teach it to their target (right-click a player, the
-- Languages tab, or /rpf teach <language>). If the student says yes, a lesson runs for 30 minutes:
--   * what the teacher says in that language counts extra toward the student's fluency;
--   * the teacher can send a word to guess: the student sees it in the language and picks its meaning from
--     four. A right answer gives 1%.
-- A student learns at most 10% a day from each teacher in each language, and never past the teacher's own
-- fluency. Roleplay only: it changes nothing in the game.
--
-- Messages (whispers): "LO" offer (language, the teacher's fluency), "LA" answer (1/0, language), "LQ" a word
-- to guess (language), "LR" the student's answer (1/0, the word, % learned today from you), "LE" lesson over.

local ADDON, RPF = ...
local Lessons = {}
RPF.Lessons = Lessons

local Comm = RPF.Comm
local SEP = "\031"

Lessons.TEACH_FROM = 75        -- fluency needed to teach (the Fluent rank)
Lessons.LENGTH = 30 * 60       -- seconds a lesson lasts
Lessons.PER_DAY = 10           -- % a student learns from one teacher in one language each day
Lessons.QUIZ_GAIN = 1          -- % for a right answer
Lessons.WORD_GAIN = 0.15       -- % for each word the teacher speaks in the language (hearing alone: 0.04)
Lessons.QUIZ_GAP = 6           -- seconds between words to guess

-- Everyday words for the quiz: short, common, easy to roleplay with.
local QUIZ_WORDS = {
    "friend", "water", "bread", "sun", "moon", "home", "fire", "sword", "horse", "tree", "river", "night",
    "day", "food", "gold", "king", "queen", "child", "mother", "father", "sister", "brother", "road", "city",
    "forest", "mountain", "stone", "book", "song", "star", "wind", "rain", "snow", "heart", "hand", "eye",
    "door", "ship", "sea", "light", "dark", "magic", "blood", "bird", "wolf", "bear", "apple", "wine",
    "honey", "salt", "shield", "bow", "arrow", "village", "market", "temple", "dream", "story", "peace", "war",
}

local lesson     -- the lesson you're in: { with, id, teacher = true/false, ends, right, asked }
local offer      -- an offer waiting for your answer: { from, id, fluency }
local quiz       -- the word you're guessing: { id, word, choices = {} }
local lastQuiz = -math.huge

-- Names from chat and from messages can come with or without the realm.
local function Short(name) return type(name) == "string" and (name:match("^([^%-]+)") or name):lower() or "" end
local function Same(a, b) return Short(a) ~= "" and Short(a) == Short(b) end

local function L() return RPF.Languages end

-- Languages you may teach: known, Fluent or better (plainly speaking isn't a language).
function Lessons.Teachable()
    local out = {}
    if not L() then return out end
    for _, l in ipairs(L().Known()) do
        if l.fluency >= Lessons.TEACH_FROM then out[#out + 1] = l end
    end
    return out
end

function Lessons.Current() return lesson end

local function Left()
    return lesson and math.max(0, lesson.ends - GetTime()) or 0
end

local function Over(quietly)
    if not lesson then return end
    if not quietly then
        RPF.Print("your " .. L().Name(lesson.id) .. " lesson with " .. lesson.with .. " is over.")
    end
    lesson, quiz = nil, nil
    if Lessons.Refresh then Lessons.Refresh() end
end

-- Offering ----------------------------------------------------------------------------------------------

function Lessons.Offer(id, name)
    if not name then return false, "Target the player you want to teach." end
    if not L() or L().Fluency(id) < Lessons.TEACH_FROM then
        return false, "You need to be Fluent (" .. Lessons.TEACH_FROM .. "%) in a language to teach it."
    end
    if not Comm.Send("LO", id .. SEP .. L().Fluency(id), "WHISPER", name) then
        return false, "Couldn't reach them: turn on Player messages in Settings."
    end
    RPF.Print("you offered to teach " .. name .. " " .. L().Name(id) .. ".")
    return true
end

-- The target's name, for offering.
local function TargetName()
    local J = RPF.Journal
    local name = J and J.NameOfUnit and J.NameOfUnit("target")
    if name and UnitIsUnit and UnitIsUnit("target", "player") then return nil end
    return name
end

function Lessons.TeachTarget(id)
    local ok, why = Lessons.Offer(id, TargetName())
    if not ok then RPF.Print(why) end
end

-- Items for the right-click menu on a player: "Teach Thalassian", one for each language you may teach.
function Lessons.MenuItems(name)
    local items = {}
    if not name or not L() or not L().Enabled() then return items end
    for i, l in ipairs(Lessons.Teachable()) do
        if i > 3 then break end
        local id = l.id
        items[#items + 1] = { "Teach " .. l.name, function()
            local ok, why = Lessons.Offer(id, name)
            if not ok then RPF.Print(why) end
        end }
    end
    return items
end

Comm.On("LO", function(payload, sender)
    local id, fluency = tostring(payload or ""):match("^(.-)" .. SEP .. "(%d+)")
    if not id or not L() or not L().Enabled() or not RPF.Glyph or not RPF.Glyph.Language
        or not RPF.Glyph.Language.IsValid(id) then return end
    offer = { from = sender, id = id, fluency = tonumber(fluency) or 0 }
    if Lessons.ShowOffer then Lessons.ShowOffer() end
end)

function Lessons.Answer(take)
    local o = offer
    offer = nil
    if Lessons.HideOffer then Lessons.HideOffer() end
    if not o then return end
    Comm.Send("LA", (take and "1" or "0") .. o.id, "WHISPER", o.from)
    if take then
        if lesson then Over(true) end
        lesson = { with = o.from, id = o.id, teacher = false, ends = GetTime() + Lessons.LENGTH,
            fluency = o.fluency, right = 0, asked = 0 }
        RPF.Print("your " .. L().Name(o.id) .. " lesson with " .. o.from .. " has started (30 minutes).")
        if Lessons.Refresh then Lessons.Refresh() end
    end
end

function Lessons.Offered() return offer end

Comm.On("LA", function(payload, sender)
    local yes, id = tostring(payload or ""):match("^([01])(.+)$")
    if not yes or not L() then return end
    if yes ~= "1" then
        RPF.Print(sender .. " doesn't want a " .. L().Name(id) .. " lesson now.")
        return
    end
    if lesson then Over(true) end
    lesson = { with = sender, id = id, teacher = true, ends = GetTime() + Lessons.LENGTH, right = 0, asked = 0 }
    RPF.Print(sender .. " is taking your " .. L().Name(id) .. " lesson (30 minutes). Speak " .. L().Name(id)
        .. " to them, or send them a word to guess.")
    if Lessons.Refresh then Lessons.Refresh() end
end)

function Lessons.End()
    if not lesson then return end
    Comm.Send("LE", lesson.id, "WHISPER", lesson.with)
    Over()
end

Comm.On("LE", function(_, sender)
    if lesson and Same(lesson.with, sender) then Over() end
end)

-- Learning ----------------------------------------------------------------------------------------------

-- What you've learned today from this teacher in this language.
local function Today(teacher, id)
    local persona = RPF.Profiles and RPF.Profiles.Voice()
    if not persona then return nil end
    local day = date("%Y-%m-%d")
    if type(persona.lessonsToday) ~= "table" or persona.lessonsToday.day ~= day then
        persona.lessonsToday = { day = day }
    end
    return persona.lessonsToday, Short(teacher) .. ":" .. id
end

function Lessons.LearnedToday(teacher, id)
    local t, key = Today(teacher, id)
    return t and (t[key] or 0) or 0
end

-- Learn from your teacher: at most PER_DAY a day from them, never past their own fluency. Returns the gain.
function Lessons.Learn(amount)
    if not lesson or lesson.teacher or Left() <= 0 then return 0 end
    local id = lesson.id
    local t, key = Today(lesson.with, id)
    if not t then return 0 end
    local room = math.min(Lessons.PER_DAY - (t[key] or 0), (lesson.fluency or 100) - L().Fluency(id))
    if room <= 0 then return 0 end
    local gained = L().AddFluency(id, math.min(amount, room), false)
    t[key] = (t[key] or 0) + gained
    return gained
end

-- Words the teacher speaks in the language count extra while the lesson runs (called on hearing a line).
function Lessons.HeardFrom(sender, id, words)
    if not lesson or lesson.teacher or lesson.id ~= id or not Same(lesson.with, sender) or Left() <= 0 then
        return false
    end
    Lessons.Learn((tonumber(words) or 0) * Lessons.WORD_GAIN)
    if Lessons.Refresh then Lessons.Refresh() end
    return true
end

-- The quiz ----------------------------------------------------------------------------------------------

-- A word in a language: what the language makes of it.
function Lessons.Foreign(word, id)
    local Lang = RPF.Glyph and RPF.Glyph.Language
    if not Lang then return word end
    local marked, marks = Lang.TranslateMarked(word, 100, id, nil, 100, "common")
    if not marks then return word end
    return Lang.RestoreMarked(marked, marks)
end

-- Teacher: words to choose from for the next guess (a few at random, with what they are in the language).
function Lessons.WordChoices(n)
    local out, used = {}, {}
    while #out < (n or 6) do
        local w = QUIZ_WORDS[math.random(#QUIZ_WORDS)]
        if not used[w] then used[w] = true; out[#out + 1] = w end
    end
    return out
end

-- The last few words of the lesson, newest first: { word, foreign, picked, right }.
local function Remember(entry)
    lesson.history = lesson.history or {}
    table.insert(lesson.history, 1, entry)
    while #lesson.history > 4 do table.remove(lesson.history) end
end

-- Teacher: send a word to guess (nil: one at random).
function Lessons.SendQuiz(word)
    if not lesson or not lesson.teacher then return false end
    if GetTime() - lastQuiz < Lessons.QUIZ_GAP then
        RPF.Print("give them a moment with the last word first.")
        return false
    end
    word = word or QUIZ_WORDS[math.random(#QUIZ_WORDS)]
    lastQuiz = GetTime()
    lesson.asked = lesson.asked + 1
    -- What they're guessing, as you see it; their four choices come back with "LW".
    lesson.asking = { word = word, foreign = Lessons.Foreign(word, lesson.id) }
    Comm.Send("LQ", lesson.id .. SEP .. word, "WHISPER", lesson.with)
    if Lessons.Refresh then Lessons.Refresh() end
    return true
end

-- Student: a word to guess arrived; the other three meanings are picked here.
function Lessons.NewQuiz(id, word)
    if type(word) ~= "string" or word == "" then word = QUIZ_WORDS[math.random(#QUIZ_WORDS)] end
    local choices, used = { word }, { [word] = true }
    while #choices < 4 do
        local other = QUIZ_WORDS[math.random(#QUIZ_WORDS)]
        if not used[other] then used[other] = true; choices[#choices + 1] = other end
    end
    for i = #choices, 2, -1 do
        local j = math.random(i)
        choices[i], choices[j] = choices[j], choices[i]
    end
    quiz = { id = id, word = word, foreign = Lessons.Foreign(word, id), choices = choices }
    return quiz
end

function Lessons.Quiz() return quiz end

Comm.On("LQ", function(payload, sender)
    if not lesson or lesson.teacher or not Same(lesson.with, sender) then return end
    local id, word = tostring(payload or ""):match("^(.-)" .. SEP .. "(.*)$")
    id = id or payload
    if id ~= lesson.id then return end
    Lessons.NewQuiz(lesson.id, word and word:sub(1, 40) or nil)
    -- Show the teacher the four meanings to choose from.
    Comm.Send("LW", quiz.word .. SEP .. table.concat(quiz.choices, "\029"), "WHISPER", lesson.with)
    if Lessons.Refresh then Lessons.Refresh() end
end)

Comm.On("LW", function(payload, sender)
    if not lesson or not lesson.teacher or not Same(lesson.with, sender) or not lesson.asking then return end
    local word, list = tostring(payload or ""):match("^(.-)" .. SEP .. "(.*)$")
    if not word or word ~= lesson.asking.word then return end
    lesson.asking.choices = { strsplit("\029", list) }
    if Lessons.Refresh then Lessons.Refresh() end
end)

-- Student: pick a meaning. Returns right, gained.
function Lessons.Guess(choice)
    if not quiz or not lesson then return nil end
    local right = choice == quiz.word
    local gained = right and Lessons.Learn(Lessons.QUIZ_GAIN) or 0
    lesson.asked = lesson.asked + 1
    if right then lesson.right = lesson.right + 1 end
    lesson.last = { word = quiz.word, foreign = quiz.foreign, picked = choice, right = right, gained = gained }
    Remember(lesson.last)
    Comm.Send("LR", (right and "1" or "0") .. SEP .. quiz.word .. SEP
        .. string.format("%.1f", Lessons.LearnedToday(lesson.with, lesson.id)) .. SEP .. tostring(choice or ""),
        "WHISPER", lesson.with)
    quiz = nil
    if Lessons.Refresh then Lessons.Refresh() end
    return right, gained
end

Comm.On("LR", function(payload, sender)
    if not lesson or not lesson.teacher or not Same(lesson.with, sender) then return end
    local fields = { strsplit(SEP, tostring(payload or "")) }
    local right, word, today, picked = fields[1], fields[2], fields[3], fields[4]
    if right ~= "0" and right ~= "1" or not word then return end
    if right == "1" then lesson.right = lesson.right + 1 end
    local foreign = (lesson.asking and lesson.asking.word == word) and lesson.asking.foreign or Lessons.Foreign(word, lesson.id)
    lesson.last = { word = word, foreign = foreign, picked = picked, right = right == "1", today = tonumber(today) }
    Remember(lesson.last)
    lesson.asking = nil
    if Lessons.Refresh then Lessons.Refresh() end
end)

-- Ending on time.
local ticker
RPF.OnEvent("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(5, function()
            if lesson and Left() <= 0 then Over() end
            if lesson and Lessons.Refresh then Lessons.Refresh() end
        end)
    end
end)

-- /rpf teach <language>
RPF.AddCommand("teach", "Teach your target a language you're Fluent in: /rpf teach <language>", function(arg)
    if not L() then return end
    local list = Lessons.Teachable()
    if #list == 0 then
        RPF.Print("you need to be Fluent (" .. Lessons.TEACH_FROM .. "%) in a language to teach it.")
        return
    end
    local id = (arg and arg ~= "") and L().Find(arg) or (#list == 1 and list[1].id) or nil
    if not id then
        local names = {}
        for _, l in ipairs(list) do names[#names + 1] = l.name end
        RPF.Print("which language? /rpf teach " .. table.concat(names, " | "))
        return
    end
    Lessons.TeachTarget(id)
end)

-- Windows -----------------------------------------------------------------------------------------------

local offerWindow, window

function Lessons.HideOffer() if offerWindow then offerWindow:Hide() end end

local function Window(name, w, h)
    local UI = RPF.UI
    local f = CreateFrame("Frame", name, UIParent, UI.BACKDROP_TEMPLATE)
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(f, "window", "accent")
    return f
end

function Lessons.ShowOffer()
    local UI = RPF.UI
    if not offer or not UI then return end
    if not offerWindow then
        local w = Window("RPForgeLessonOffer", 360, 150)
        offerWindow = w
        w:SetPoint("CENTER", 0, 120)
        w.title = UI.Text(w, "", 14, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.title:SetPoint("RIGHT", -16, 0)
        w.text = UI.Text(w, "", 11, "text")
        w.text:SetPoint("TOPLEFT", 16, -40)
        w.text:SetPoint("RIGHT", -16, 0)
        w.text:SetJustifyH("LEFT")
        w.yes = UI.Button(w, "Start the lesson", 130, 26, "primary")
        w.yes:SetPoint("BOTTOMRIGHT", -16, 12)
        w.yes:SetScript("OnClick", function() Lessons.Answer(true) end)
        w.no = UI.Button(w, "Not now", 90, 26)
        w.no:SetPoint("RIGHT", w.yes, "LEFT", -8, 0)
        w.no:SetScript("OnClick", function() Lessons.Answer(false) end)
    end
    local name = L().Name(offer.id)
    offerWindow.title:SetText(offer.from .. " offers to teach you " .. name)
    offerWindow.text:SetText("A 30-minute lesson. What they say in " .. name .. " teaches you more than usual, and "
        .. "they can give you words to guess. You know " .. L().Fluency(offer.id) .. "% now; up to "
        .. Lessons.PER_DAY .. "% a day from each teacher.")
    offerWindow:Show()
    offerWindow:Raise()
end

local GREEN, RED = "|cff7fd17f", "|cffe07a7a"

local function Build()
    local UI = RPF.UI
    local w = Window("RPForgeLesson", 330, 290)
    window = w
    w:SetPoint("TOP", 0, -140)
    w.title = UI.Text(w, "", 14, "accent")
    w.title:SetPoint("TOPLEFT", 14, -12)
    w.title:SetPoint("RIGHT", -14, 0)
    w.who = UI.Text(w, "", 11, "muted")
    w.who:SetPoint("TOPLEFT", 14, -32)
    w.who:SetPoint("RIGHT", -14, 0)
    w.text = UI.Text(w, "", 11, "text")
    w.text:SetPoint("TOPLEFT", 14, -54)
    w.text:SetPoint("RIGHT", -14, 0)
    w.text:SetJustifyH("LEFT")
    w.word = UI.Text(w, "", 18, "accent")
    w.word:SetPoint("TOP", 0, -88)
    w.choices = {}
    for i = 1, 4 do
        local b = UI.Button(w, "", 146, 24)
        b:SetPoint("TOPLEFT", 14 + ((i - 1) % 2) * 156, -114 - math.floor((i - 1) / 2) * 30)
        b:SetScript("OnClick", function(self) if not lesson.teacher then Lessons.Guess(self.choice) end end)
        w.choices[i] = b
    end
    -- The last few words: what was asked, what they picked.
    w.history = UI.Text(w, "", 11, "muted")
    w.history:SetPoint("TOPLEFT", 14, -182)
    w.history:SetPoint("RIGHT", -14, 0)
    w.history:SetJustifyH("LEFT")
    w.history:SetSpacing(2)
    w.quiz = UI.Button(w, "Give a word to guess...", 170, 26, "primary")
    w.quiz:SetPoint("BOTTOMLEFT", 14, 12)
    w.quiz:SetScript("OnClick", function(self)
        -- Pick the word yourself (it shows what it is in the language), or let RP Forge surprise them.
        local items = {}
        for _, word in ipairs(Lessons.WordChoices(6)) do
            items[#items + 1] = { word .. "  " .. UI.ColorCode("muted") .. Lessons.Foreign(word, lesson.id) .. "|r",
                function() Lessons.SendQuiz(word) end }
        end
        items[#items + 1] = "-"
        items[#items + 1] = { "Any word (surprise them)", function() Lessons.SendQuiz() end }
        UI.ShowMenu(self, items)
    end)
    w.stop = UI.Button(w, "End lesson", 100, 26)
    w.stop:SetPoint("BOTTOMRIGHT", -14, 12)
    w.stop:SetScript("OnClick", function() Lessons.End() end)
    return w
end

local function History()
    local lines = {}
    for _, h in ipairs(lesson.history or {}) do
        local picked = h.picked and h.picked ~= "" and h.picked or "?"
        lines[#lines + 1] = (h.right and (GREEN .. "Right|r  ") or (RED .. "Wrong|r  ")) .. h.foreign .. " = " .. h.word
            .. (h.right and "" or ("  (picked " .. picked .. ")"))
    end
    if #lines == 0 then return "" end
    return "So far: " .. lesson.right .. " right of " .. #(lesson.history) .. (#lesson.history >= 4 and "+" or "") .. "\n" .. table.concat(lines, "\n")
end

local function ShowChoices(w, choices, answer, clickable)
    for i, b in ipairs(w.choices) do
        local c = choices and choices[i]
        b:SetShown(c ~= nil)
        if c then
            b.choice = c
            b.label:SetText((answer and c == answer) and (GREEN .. c .. "|r") or c)
            b:SetEnabled(clickable)
        end
    end
end

function Lessons.Refresh()
    if not RPF.UI then return end
    if not lesson then
        if window then window:Hide() end
        return
    end
    local w = window or Build()
    local name = L().Name(lesson.id)
    local minutes = math.ceil(Left() / 60)
    w.title:SetText(name .. " lesson")
    w.who:SetText((lesson.teacher and "Teaching " or "Learning from ") .. lesson.with .. " · " .. minutes .. " min left")
    ShowChoices(w, nil)
    w.word:SetText("")
    w.history:SetText(History())
    local last = lesson.last
    if lesson.teacher then
        w.quiz:Show()
        local asking = lesson.asking
        if asking then
            -- What they see now, and the right answer (in green).
            w.text:SetText(lesson.with .. " is guessing what this means. The answer is " .. GREEN .. asking.word .. "|r.")
            w.word:SetText(asking.foreign)
            ShowChoices(w, asking.choices, asking.word, false)
        else
            local text = "Speak " .. name .. " to them: your words count extra. Or give them a word to guess."
            if last then
                text = (last.right and (GREEN .. "Right!|r ") or (RED .. "Not quite.|r ")) .. lesson.with .. " picked \""
                    .. tostring(last.picked or "?") .. "\" for " .. last.foreign
                    .. (last.right and "." or (": it means \"" .. last.word .. "\"."))
                    .. (last.today and ("  " .. last.today .. "% learned from you today.") or "")
            end
            w.text:SetText(text)
        end
    else
        w.quiz:Hide()
        local today = Lessons.LearnedToday(lesson.with, lesson.id)
        if quiz then
            w.text:SetText(lesson.with .. " asks: what does this mean?")
            w.word:SetText(quiz.foreign)
            ShowChoices(w, quiz.choices, nil, true)
        else
            local text = "Listen to " .. lesson.with .. " speak " .. name .. ". You know " .. L().Fluency(lesson.id)
                .. "%; " .. string.format("%.1f", today) .. "% of " .. Lessons.PER_DAY .. "% learned from them today."
            if last then
                text = (last.right and (GREEN .. "Right!|r " .. last.foreign .. " means \"" .. last.word .. "\""
                    .. (last.gained > 0 and string.format(" (+%.1f%%)", last.gained) or "") .. ".")
                    or (RED .. "Not quite.|r " .. last.foreign .. " means \"" .. last.word .. "\", not \"" .. tostring(last.picked) .. "\"."))
                    .. "\n" .. text
            end
            w.text:SetText(text)
        end
    end
    w:Show()
end

RPF.Listen("LANGUAGES_CHANGED", function() if lesson then Lessons.Refresh() end end)
