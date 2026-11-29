-- RP Forge: the Book (Journal part 5, 0.4): a day of your road as an open journal.
--
-- Left page: who you are, the days to pick from, the day written out in your character's own voice ("I
-- stayed forty minutes at Darkshire..."), and what you wrote yourself that day. Right page: a snapshot of
-- the map for each place you stayed, with when, how long and who was with you. Click a snapshot to open it
-- large.
--
-- It always uses RP Forge's Parchment theme (its paper, ink and wax-red colours), whatever theme the other
-- windows use, with the game's book lettering for headings and tape on the snapshots, drawn in code.
local _, RPF = ...
local UI = RPF.UI

local Book = {}
RPF.Book = Book

local TITLE_FONT = "Fonts\\MORPHEUS.TTF" -- the game's book lettering, for headings
local WIDTH, HEIGHT = 1040, 690
local PAGE_W = (WIDTH - 36) / 2
local DAYS_SHOWN = 7
local STAYS_SHOWN = 3

local book
local shownDay       -- the day key shown
local dayPage = 1    -- which seven days the list shows
local stayPage = 1   -- which three stays the right page shows

-- Words -------------------------------------------------------------------------------------------------------

local NUMBERS = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve" }
local function Number(n) return NUMBERS[n] or tostring(n) end

-- "a moment", "a minute", "twenty minutes", "an hour", "an hour and a half", "three hours".
function Book.Words(seconds)
    local minutes = math.floor((seconds or 0) / 60 + 0.5)
    if minutes < 1 then return "a moment" end
    if minutes == 1 then return "a minute" end
    if minutes < 55 then
        if minutes > 10 then minutes = math.floor(minutes / 5 + 0.5) * 5 end
        return (minutes <= 12 and Number(minutes) or tostring(minutes)) .. " minutes"
    end
    if minutes < 75 then return "an hour" end
    if minutes < 105 then return "an hour and a half" end
    local halves = math.floor(minutes / 30 + 0.5)
    local hours, half = math.floor(halves / 2), halves % 2 == 1
    return Number(hours) .. (half and " and a half" or "") .. " hours"
end

-- "A", "A and B", "A, B and C".
local function List(items)
    if #items == 0 then return "" end
    if #items == 1 then return items[1] end
    return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end
Book.List = List

local function Times(n, one)
    if n == 1 then return one end
    if n == 2 then return "twice" end
    return Number(n) .. " times"
end

-- The part of the day a moment falls in, and their order.
local PARTS = { "Night", "Morning", "Afternoon", "Evening" }
function Book.PartOf(at)
    local hour = tonumber(date("%H", at or 0)) or 12
    if hour < 6 then return 1 elseif hour < 12 then return 2 elseif hour < 18 then return 3 end
    return 4
end
Book.PARTS = PARTS

-- Where you went: stays, flights, new zones, dungeons.
local function WhereSentences(events, stays)
    local where = {}
    if #stays > 0 then
        local first = stays[1]
        where[#where + 1] = "I stayed " .. Book.Words(first.seconds) .. " at " .. first.place .. "."
        local later = {}
        for i = 2, math.min(#stays, 5) do
            if stays[i].place ~= first.place then later[#later + 1] = stays[i].place end
        end
        if #stays > 5 then later[#later + 1] = Number(#stays - 5) .. " more places" end
        if #later > 0 then where[#where + 1] = "Later, " .. List(later) .. "." end
    end
    local zones, dungeons, flights = {}, {}, {}
    for _, e in ipairs(events) do
        if e.kind == "zone" then zones[#zones + 1] = e.name end
        if e.kind == "dungeon" then dungeons[#dungeons + 1] = e.name end
        if e.kind == "flight" and e.to and flights[#flights] ~= e.to then flights[#flights + 1] = e.to end
    end
    if #flights > 0 then where[#where + 1] = "I flew to " .. List(flights) .. "." end
    if #zones > 0 then where[#where + 1] = "For the first time, I set foot in " .. List(zones) .. "." end
    if #dungeons > 0 then where[#where + 1] = "I ventured into " .. List(dungeons) .. "." end
    return where
end

-- What you did: tasks, levels, falls, finds, gear.
local function DeedSentences(events)
    local deeds = {}
    local took, done, left, deaths, level, finds, gear, notes = 0, 0, 0, 0, nil, {}, {}, {}
    for _, e in ipairs(events) do
        if e.kind == "quest" then
            if e.how == "done" then done = done + 1 elseif e.how == "left" then left = left + 1 else took = took + 1 end
        elseif e.kind == "death" then deaths = deaths + 1
        elseif e.kind == "level" then level = math.max(level or 0, e.level or 0)
        elseif e.kind == "item" then finds[#finds + 1] = e.link or e.name
        elseif e.kind == "gear" then gear[#gear + 1] = e
        elseif e.kind == "note" and e.text then notes[#notes + 1] = e.text end
    end
    local quests = {}
    if took > 0 then quests[#quests + 1] = "took on " .. (took == 1 and "a task" or (Number(took) .. " tasks")) end
    if done > 0 then quests[#quests + 1] = "saw " .. (done == 1 and "one" or Number(done)) .. " through" end
    if left > 0 then quests[#quests + 1] = "laid " .. (left == 1 and "one" or Number(left)) .. " aside" end
    -- Your own events, in your own words.
    for _, text in ipairs(notes) do
        deeds[#deeds + 1] = text:find("[%.!%?]$") and text or (text .. ".")
    end
    if #quests > 0 then deeds[#deeds + 1] = "I " .. List(quests) .. "." end
    if level then deeds[#deeds + 1] = "I grew stronger, and reached level " .. level .. "." end
    if deaths > 0 then deeds[#deeds + 1] = "I fell " .. Times(deaths, "once") .. ", and rose again." end
    if #finds > 0 then
        local shown = {}
        for i = 1, math.min(#finds, 3) do shown[i] = finds[i] end
        if #finds > 3 then shown[#shown + 1] = Number(#finds - 3) .. " more" end
        deeds[#deeds + 1] = "I came by " .. List(shown) .. "."
    end
    if #gear > 0 then
        local first = gear[1]
        if first.old then
            deeds[#deeds + 1] = "My " .. first.old .. " made way for " .. first.new .. "."
        else
            deeds[#deeds + 1] = "I put on " .. first.new .. "."
        end
        if #gear == 2 then deeds[#deeds + 1] = "One more piece of gear changed too."
        elseif #gear > 2 then deeds[#deeds + 1] = (Number(#gear - 1):gsub("^%l", strupper)) .. " more pieces of gear changed too." end
    end
    return deeds
end

-- Who you were with (the whole day: time together is noted by day).
local function WhoSentences(events, dayKey)
    local Road = RPF.Road
    local who = {}
    local together = Road.Together(dayKey)
    if #together > 0 then
        local parts = {}
        for i = 1, math.min(#together, 3) do
            parts[i] = Road.Names({ together[i].name }) .. " for " .. Book.Words(together[i].seconds)
        end
        if #together > 3 then parts[#parts + 1] = Number(#together - 3) .. (#together - 3 == 1 and " other" or " others") end
        who[#who + 1] = "I travelled with " .. List(parts) .. "."
    end
    local added, met = {}, {}
    for _, e in ipairs(events) do
        if e.kind == "person" and e.how == "added" then added[#added + 1] = Road.Names({ e.name }) end
        if e.kind == "person" and e.how == "met" then met[#met + 1] = Road.Names({ e.name }) end
    end
    if #met > 0 then who[#who + 1] = "I ran into " .. List(met) .. "." end
    if #added > 0 then who[#who + 1] = "I wrote " .. List(added) .. " into my Journal." end
    return who
end

-- The day in your character's voice: a list of paragraphs. A day spread over several parts (morning,
-- afternoon, evening, night) gets a paragraph for each, starting with its name; who you were with comes
-- last, for the whole day.
function Book.Summary(dayKey)
    local Road = RPF.Road
    local day = Road.Day(dayKey)
    local events = day and day.events or {}
    local stays = Road.Stays(dayKey)
    local paragraphs = {}

    -- Which parts of the day had something.
    local byPart = {}
    for i = 1, 4 do byPart[i] = { events = {}, stays = {} } end
    for _, e in ipairs(events) do
        if e.kind ~= "person" and e.kind ~= "group" then table.insert(byPart[Book.PartOf(e.at)].events, e) end
    end
    for _, s in ipairs(stays) do table.insert(byPart[Book.PartOf(s.t)].stays, s) end
    local used = {}
    for i = 1, 4 do
        local sentences = {}
        for _, line in ipairs(WhereSentences(byPart[i].events, byPart[i].stays)) do sentences[#sentences + 1] = line end
        for _, line in ipairs(DeedSentences(byPart[i].events)) do sentences[#sentences + 1] = line end
        if #sentences > 0 then used[#used + 1] = { part = i, text = table.concat(sentences, " ") } end
    end

    if #used == 1 then
        paragraphs[1] = used[1].text
    else
        for _, u in ipairs(used) do
            paragraphs[#paragraphs + 1] = Book.Heading(PARTS[u.part]) .. "\n" .. u.text
        end
    end
    local who = WhoSentences(events, dayKey)
    if #who > 0 then paragraphs[#paragraphs + 1] = table.concat(who, " ") end

    if #paragraphs == 0 then paragraphs[1] = "A quiet day. Nothing on my road." end
    return paragraphs
end

-- A part-of-day heading inside the text: "MORNING", in the faded ink.
function Book.Heading(text)
    local c = Book.Colour and Book.Colour("muted") or { 0.5, 0.4, 0.3 }
    return string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5), strupper(text))
end

-- Days: every day with something on your road or in your Diary, newest first: { { day, at } }.
function Book.Days()
    local byKey, list = {}, {}
    local function Add(key, at)
        local item = byKey[key]
        if not item then
            item = { day = key, at = at }
            byKey[key] = item
            list[#list + 1] = item
        elseif at > item.at then
            item.at = at
        end
    end
    for _, day in ipairs(RPF.Road.Days()) do Add(day.day, day.at) end
    for _, item in ipairs(RPF.Diary.All()) do
        local when = item.entry.when or 0
        Add(RPF.Diary.DayKey(when), when)
    end
    table.sort(list, function(a, b) return a.at > b.at end)
    return list
end

-- Drawing helpers ----------------------------------------------------------------------------------------------
-- Everything here is in the Parchment theme's colours (UI.THEMES.parchment), not the window theme's.

local function Colour(key)
    local parchment = UI.THEMES and UI.THEMES.parchment and UI.THEMES.parchment.colors
    return parchment and (parchment[key] or parchment.text) or UI.Color(key)
end
Book.Colour = Colour

local function Paint(fs, key)
    local c = Colour(key)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

-- Ink on the page: no shadow (like the Parchment theme).
local function Text(parent, text, size, key, justify)
    local fs = UI.Text(parent, text, size, key, justify)
    fs:SetShadowColor(0, 0, 0, 0)
    Paint(fs, key or "text")
    return fs
end

local function Fill(frame, bgKey, borderKey)
    if not frame.SetBackdrop then Mixin(frame, BackdropTemplateMixin) end
    frame:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
    local bg, border = Colour(bgKey), Colour(borderKey)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

local function Panel(parent, bgKey, borderKey)
    local panel = CreateFrame("Frame", nil, parent, UI.BACKDROP_TEMPLATE)
    Fill(panel, bgKey, borderKey)
    return panel
end

-- A heading in the book's lettering, in a theme colour.
local function Title(parent, text, size, colourKey, justify)
    local fs = Text(parent, text, size, colourKey, justify)
    fs:SetFont(TITLE_FONT, size, "")
    return fs
end

-- A strip of tape, in the theme's colours, turned a little.
local function Tape(parent, angle)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetTexture(UI.WHITE)
    local c = Colour("selected")
    t:SetVertexColor(c[1], c[2], c[3], 0.85)
    t:SetSize(50, 15)
    if t.SetRotation then t:SetRotation(math.rad(angle)) end
    return t
end

local function Link(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 90, 18)
    b.label = Text(b, text, 11, "muted")
    b.label:SetPoint("LEFT")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self) Paint(self.label, "accent") end)
    b:SetScript("OnLeave", function(self) Paint(self.label, "muted") end)
    return b
end

-- A snapshot of the map in a plain frame.
local function Photo(parent, w, h)
    local photo = Panel(parent, "panelAlt", "border")
    photo:SetSize(w + 10, h + 10)
    photo.snap = RPF.RoadMap.New(photo, Colour)
    photo.snap:SetPoint("TOPLEFT", 5, -5)
    photo.w, photo.h = w, h
    -- Tape over two corners, on a layer above the map and its dots.
    local over = CreateFrame("Frame", nil, photo)
    over:SetAllPoints()
    over:SetFrameLevel(photo.snap:GetFrameLevel() + 20)
    Tape(over, 35):SetPoint("CENTER", photo, "TOPLEFT", 8, -4)
    Tape(over, -35):SetPoint("CENTER", photo, "TOPRIGHT", -8, -4)
    return photo
end

-- The window ---------------------------------------------------------------------------------------------------

local Render

local function Build()
    book = CreateFrame("Frame", "RPForgeBook", UIParent, UI.BACKDROP_TEMPLATE)
    book:SetSize(WIDTH, HEIGHT)
    book:SetPoint("CENTER")
    book:SetFrameStrata("DIALOG")
    book:SetToplevel(true)
    book:SetClampedToScreen(true)
    book:EnableMouse(true)
    book:SetMovable(true)
    book:RegisterForDrag("LeftButton")
    book:SetScript("OnDragStart", function(self) self:StartMoving() end)
    book:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    tinsert(UISpecialFrames, "RPForgeBook")
    -- The cover: dark brown leather, with a lighter edge.
    book:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
    book:SetBackdropColor(0.24, 0.14, 0.07, 1)
    book:SetBackdropBorderColor(0.45, 0.30, 0.16, 1)

    -- Two pages side by side, in the window's own colours.
    book.left = Panel(book, "panel", "border")
    book.left:SetSize(PAGE_W, HEIGHT - 28)
    book.left:SetPoint("TOPLEFT", 14, -14)
    book.right = Panel(book, "panel", "border")
    book.right:SetSize(PAGE_W, HEIGHT - 28)
    book.right:SetPoint("TOPRIGHT", -14, -14)

    book.close = CreateFrame("Button", nil, book)
    book.close:SetSize(24, 24)
    book.close:SetPoint("TOPRIGHT", book.right, "TOPRIGHT", -10, -10)
    book.close.label = Title(book.close, "x", 18, "muted", "CENTER")
    book.close.label:SetPoint("CENTER")
    book.close:SetScript("OnClick", function() book:Hide() end)
    book.close:SetScript("OnEnter", function(self) Paint(self.label, "accent") end)
    book.close:SetScript("OnLeave", function(self) Paint(self.label, "muted") end)

    -- Left page.
    local L = book.left
    L.name = Title(L, "", 28, "accent")
    L.name:SetPoint("TOPLEFT", 28, -24)
    L.name:SetPoint("RIGHT", -28, 0)
    L.name:SetWordWrap(false)
    L.sub = Text(L, "", 12, "muted")
    L.sub:SetPoint("TOPLEFT", L.name, "BOTTOMLEFT", 0, -6)
    local rule = L:CreateTexture(nil, "ARTWORK")
    rule:SetTexture(UI.WHITE)
    local ruleColour = Colour("border")
    rule:SetVertexColor(ruleColour[1], ruleColour[2], ruleColour[3], 0.6)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 28, -74)
    rule:SetPoint("TOPRIGHT", -28, -74)
    L.daysTitle = Text(L, "DAYS", 10, "muted")
    L.daysTitle:SetPoint("TOPLEFT", 28, -86)

    L.days = {}
    for i = 1, DAYS_SHOWN do
        local row = CreateFrame("Button", nil, L)
        row:SetHeight(20)
        row:SetPoint("TOPLEFT", 28, -102 - (i - 1) * 21)
        row:SetPoint("RIGHT", L, "RIGHT", -28, 0)
        row.mark = row:CreateTexture(nil, "ARTWORK")
        row.mark:SetTexture(UI.WHITE)
        local a = Colour("accent")
        row.mark:SetVertexColor(a[1], a[2], a[3], 1)
        row.mark:SetSize(3, 14)
        row.mark:SetPoint("LEFT", 0, 0)
        row.text = Title(row, "", 15, "text")
        row.text:SetPoint("LEFT", 10, 0)
        row.note = Text(row, "", 10, "muted")
        row.note:SetPoint("LEFT", row.text, "RIGHT", 8, 0)
        row:SetScript("OnClick", function(self)
            shownDay = self.day
            stayPage = 1
            Render()
        end)
        row:SetScript("OnEnter", function(self) if self.day ~= shownDay then Paint(self.text, "accent") end end)
        row:SetScript("OnLeave", function(self) if self.day ~= shownDay then Paint(self.text, "text") end end)
        L.days[i] = row
    end
    L.newer = Link(L, "< newer", 70, function() dayPage = math.max(1, dayPage - 1); Render() end)
    L.older = Link(L, "older >", 70, function() dayPage = dayPage + 1; Render() end)
    L.older.label:ClearAllPoints()
    L.older.label:SetPoint("RIGHT")

    L.dayTitle = Text(L, "THE DAY", 10, "muted")
    L.summary = Text(L, "", 12, "text")
    L.summary:SetWidth(PAGE_W - 56)
    L.summary:SetSpacing(4)
    L.summary:SetWordWrap(true)

    L.ownTitle = Text(L, "IN MY OWN WORDS", 10, "muted")
    L.entries = {}
    for i = 1, 4 do
        local row = CreateFrame("Button", nil, L)
        row:SetHeight(18)
        row.text = Title(row, "", 14, "accent")
        row.text:SetPoint("LEFT")
        row.text:SetPoint("RIGHT")
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if not self.id then return end
            book:Hide()
            UI.OpenWindow("diary")
            RPF.Diary.Select(self.id)
        end)
        L.entries[i] = row
    end
    L.write = Link(L, "+ Write about this day", 170, function()
        local day = shownDay
        book:Hide()
        local id = RPF.Diary.Write()
        local info = RPF.Road.Day(day)
        if id and day ~= RPF.Diary.DayKey(time()) then
            RPF.Diary.Set(id, "when", info and info.at or time())
        end
    end)

    -- What happened that day, line by line with times (as in the Diary), scrolling to the page's foot.
    L.happenedTitle = Text(L, "WHAT HAPPENED", 10, "muted")
    L.happened = CreateFrame("ScrollFrame", nil, L, "UIPanelScrollFrameTemplate")
    L.happened:SetPoint("BOTTOMRIGHT", -40, 16)
    UI.SkinScrollBar(L.happened)
    L.happenedBody = CreateFrame("Frame", nil, L.happened)
    L.happenedBody:SetSize(PAGE_W - 80, 10)
    L.happened:SetScrollChild(L.happenedBody)
    L.happenedRows = {}

    -- Right page.
    local R = book.right
    R.date = Title(R, "", 20, "accent")
    R.date:SetPoint("TOPLEFT", 28, -24)
    R.date:SetPoint("RIGHT", -50, 0)
    R.date:SetWordWrap(false)
    R.staysTitle = Text(R, "WHERE I STAYED", 10, "muted")
    R.staysTitle:SetPoint("TOPLEFT", 28, -52)
    R.photos, R.captions = {}, {}
    for i = 1, STAYS_SHOWN do
        local photo = Photo(R, 240, 160)
        RPF.RoadMap.ClickToEnlarge(photo.snap, function() return photo.title end, function() return shownDay end)
        photo:SetPoint("TOPLEFT", 34, -92 - (i - 1) * 186)
        local cap = CreateFrame("Frame", nil, R)
        cap:SetPoint("TOPLEFT", photo, "TOPRIGHT", 14, -2)
        cap:SetPoint("RIGHT", R, "RIGHT", -24, 0)
        cap:SetHeight(160)
        cap.place = Title(cap, "", 17, "accent")
        cap.place:SetPoint("TOPLEFT")
        cap.place:SetPoint("RIGHT")
        cap.place:SetWordWrap(true)
        cap.when = Text(cap, "", 11, "muted")
        cap.when:SetPoint("TOPLEFT", cap.place, "BOTTOMLEFT", 0, -4)
        cap.when:SetPoint("RIGHT")
        cap.with = Text(cap, "", 12, "accent")
        cap.with:SetPoint("TOPLEFT", cap.when, "BOTTOMLEFT", 0, -8)
        cap.with:SetPoint("RIGHT")
        cap.with:SetSpacing(3)
        R.photos[i], R.captions[i] = photo, cap
    end
    R.none = Text(R, "", 12, "muted")
    R.none:SetPoint("TOPLEFT", 28, -72)
    R.none:SetWidth(PAGE_W - 56)
    R.more = Link(R, "more places >", 110, function() stayPage = stayPage + 1; Render() end)
    R.more:SetPoint("BOTTOMRIGHT", -24, 14)
    R.more.label:ClearAllPoints()
    R.more.label:SetPoint("RIGHT")
    R.back = Link(R, "< back", 70, function() stayPage = math.max(1, stayPage - 1); Render() end)
    R.back:SetPoint("BOTTOMLEFT", 28, 14)
    book:Hide()
end

-- Rendering -------------------------------------------------------------------------------------------------------

local function Who()
    local Sharing = RPF.Sharing
    local me = Sharing.MergedName("player")
    local fields = Sharing.GetProfile(me) or {}
    local name = type(fields.NA) == "string" and fields.NA ~= "" and fields.NA or (RPF.PlayerName and RPF.PlayerName("player")) or me or ""
    local race = UnitRace and UnitRace("player") or ""
    local class = UnitClass and UnitClass("player") or ""
    local level = UnitLevel and UnitLevel("player") or ""
    return (tostring(name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")),
        strtrim("Level " .. tostring(level) .. " " .. tostring(race) .. " " .. tostring(class))
end

local function RenderLeft()
    local L = book.left
    local name, sub = Who()
    L.name:SetText(name)
    L.sub:SetText(sub)

    -- The days, then the day written out right under them.
    local days = Book.Days()
    local pages = math.max(1, math.ceil(#days / DAYS_SHOWN))
    dayPage = math.max(1, math.min(pages, dayPage))
    local y = 102
    for i, row in ipairs(L.days) do
        local item = days[(dayPage - 1) * DAYS_SHOWN + i]
        row:SetShown(item ~= nil)
        if item then
            row.day = item.day
            row.text:SetText(RPF.Diary.LongDate(item.at))
            row.note:SetText(item.day == RPF.Diary.DayKey(time()) and "so far" or "")
            local shown = item.day == shownDay
            row.mark:SetShown(shown)
            Paint(row.text, shown and "accent" or "text")
            y = 102 + i * 21
        end
    end
    local paged = pages > 1
    L.newer:SetShown(paged and dayPage > 1)
    L.older:SetShown(paged and dayPage < pages)
    L.newer:ClearAllPoints()
    L.newer:SetPoint("TOPLEFT", 28, -(y + 2))
    L.older:ClearAllPoints()
    L.older:SetPoint("TOPRIGHT", -28, -(y + 2))
    if paged then y = y + 22 end

    y = y + 16
    L.dayTitle:ClearAllPoints()
    L.dayTitle:SetPoint("TOPLEFT", 28, -y)
    y = y + 18
    L.summary:ClearAllPoints()
    L.summary:SetPoint("TOPLEFT", 28, -y)
    L.summary:SetText(shownDay and table.concat(Book.Summary(shownDay), "\n\n")
        or "Nothing written yet: your road fills these pages as you travel.")
    y = y + L.summary:GetStringHeight() + 22

    -- What you wrote that day.
    local entries = {}
    for _, item in ipairs(RPF.Diary.All()) do
        if RPF.Diary.DayKey(item.entry.when or 0) == shownDay then entries[#entries + 1] = item end
    end
    table.sort(entries, function(a, b) return (a.entry.when or 0) < (b.entry.when or 0) end)
    L.ownTitle:ClearAllPoints()
    L.ownTitle:SetPoint("TOPLEFT", 28, -y)
    L.ownTitle:SetShown(#entries > 0)
    if #entries > 0 then y = y + 18 end
    for i, row in ipairs(L.entries) do
        local item = entries[i]
        row:SetShown(item ~= nil)
        row.id = item and item.id
        if item then
            local e = item.entry
            row.text:SetText(e.title or (e.text and e.text:match("^%s*([^\n]+)")) or "Untitled")
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 28, -y)
            row:SetPoint("RIGHT", L, "RIGHT", -28, 0)
            y = y + 20
        end
    end
    L.write:ClearAllPoints()
    L.write:SetPoint("TOPLEFT", 28, -(y + 6))
    L.write:SetShown(shownDay ~= nil)
    y = y + 6 + (shownDay and 30 or 0)

    -- What happened, under everything else.
    local info = shownDay and RPF.Road.Day(shownDay)
    local events = info and info.events or {}
    L.happenedTitle:ClearAllPoints()
    L.happenedTitle:SetPoint("TOPLEFT", 28, -y)
    L.happenedTitle:SetShown(#events > 0)
    L.happened:ClearAllPoints()
    L.happened:SetPoint("TOPLEFT", 28, -(y + 18))
    L.happened:SetPoint("BOTTOMRIGHT", -40, 16)
    L.happened:SetShown(#events > 0)
    local width = PAGE_W - 80
    local textWidth = width - 46
    local h, lastWhere = 0, nil
    local m = Colour("muted")
    local faded = string.format("|cff%02x%02x%02x", math.floor(m[1] * 255 + 0.5), math.floor(m[2] * 255 + 0.5), math.floor(m[3] * 255 + 0.5))
    for i, event in ipairs(events) do
        local row = L.happenedRows[i]
        if not row then
            row = { time = Text(L.happenedBody, "", 10, "muted"), text = Text(L.happenedBody, "", 12, "text") }
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(true)
            -- Click a line to change or remove it.
            row.button = CreateFrame("Button", nil, L.happenedBody)
            row.button:SetPoint("TOPLEFT", row.time, "TOPLEFT", 0, 2)
            row.button:SetPoint("BOTTOMRIGHT", row.text, "BOTTOMRIGHT", 0, -2)
            row.button:SetScript("OnEnter", function() Paint(row.text, "accent") end)
            row.button:SetScript("OnLeave", function() Paint(row.text, "text") end)
            row.button:SetScript("OnClick", function(self)
                if self.event and RPF.RoadEditor then RPF.RoadEditor.Open(self.event, shownDay) end
            end)
            L.happenedRows[i] = row
        end
        row.button.event = event
        row.button:Show()
        local where = event.where ~= lastWhere and event.where or nil
        lastWhere = event.where
        row.time:SetText(date("%H:%M", event.at or 0))
        row.time:ClearAllPoints()
        row.time:SetPoint("TOPLEFT", 0, -h - 1)
        row.text:SetWidth(textWidth)
        row.text:SetText(RPF.Road.Line(event) .. (where and ("  " .. faded .. "- " .. where .. "|r") or ""))
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", 46, -h)
        row.time:Show()
        row.text:Show()
        h = h + math.max(15, row.text:GetStringHeight()) + 6
    end
    for i = #events + 1, #L.happenedRows do
        L.happenedRows[i].time:Hide()
        L.happenedRows[i].text:Hide()
        L.happenedRows[i].button:Hide()
    end
    L.happenedBody:SetWidth(width)
    L.happenedBody:SetHeight(h + 6)
    L.happened:SetVerticalScroll(0)
end

local function RenderRight()
    local R = book.right
    local Road = RPF.Road
    local info = shownDay and Road.Day(shownDay)
    local when = info and info.at
    if shownDay and not when then
        -- A day with only Diary entries: its date from them.
        for _, item in ipairs(RPF.Diary.All()) do
            if RPF.Diary.DayKey(item.entry.when or 0) == shownDay then when = item.entry.when break end
        end
    end
    R.date:SetText(when and RPF.Diary.LongDate(when) or "")
    local stays = shownDay and Road.Stays(shownDay) or {}
    local trail = shownDay and Road.Trail(shownDay) or {}
    local events = info and info.events or {}
    local pages = math.max(1, math.ceil(#stays / STAYS_SHOWN))
    stayPage = math.max(1, math.min(pages, stayPage))
    for i = 1, STAYS_SHOWN do
        local index = (stayPage - 1) * STAYS_SHOWN + i
        local stay = stays[index]
        local photo, cap = R.photos[i], R.captions[i]
        photo:SetShown(stay ~= nil)
        cap:SetShown(stay ~= nil)
        if stay then
            -- The map close up on that stay: the way you came (from the end of the stay before, or the start
            -- of the day) and the path while you were there, with dots for what happened there. (While you stay somewhere
            -- you hardly move, so the stay alone has almost no path to draw.)
            local finish = stay.t + stay.seconds + 60
            -- The day's last stay also takes everything after it, so nothing on the road is left out.
            if not stays[index + 1] then finish = math.huge end
            local previous = stays[index - 1]
            local start = previous and (previous.t + previous.seconds) or 0 -- (the first stay: from the start of the day)
            local points, pins = {}, {}
            for _, p in ipairs(trail) do
                if p[1] >= start and p[1] <= finish then points[#points + 1] = p end
            end
            -- Dots for what happened while you were there (the day's full list is on the left page).
            local stayEnd = stay.t + stay.seconds + 60
            for _, e in ipairs(events) do
                if (e.at or 0) >= stay.t - 60 and (e.at or 0) <= stayEnd then pins[#pins + 1] = e end
            end
            if not stay.x then
                -- No position noted when the stay began: where the path was during it.
                for _, p in ipairs(trail) do
                    if p[1] >= stay.t and p[1] <= stay.t + stay.seconds then
                        stay.map, stay.x, stay.y = p[2], p[3], p[4]
                        break
                    end
                end
            end
            if stay.map and stay.x then
                points[#points + 1] = { stay.t, stay.map, stay.x, stay.y }
                -- The place itself gets a dot, whether or not anything happened there.
                table.insert(pins, 1, { kind = "stay", name = stay.place, seconds = stay.seconds, at = stay.t,
                    map = stay.map, x = stay.x, y = stay.y, where = stay.place .. (stay.zone ~= stay.place and (", " .. stay.zone) or "") })
            end
            photo.title = stay.place .. (stay.zone ~= stay.place and (", " .. stay.zone) or "")
            photo.snap:Draw(stay.map, points, pins, photo.w, photo.h, true)
            cap.place:SetText(stay.place)
            cap.when:SetText((stay.zone ~= stay.place and (stay.zone .. "\n") or "") .. "From " .. date("%H:%M", stay.t)
                .. ", " .. Road.Duration(stay.seconds))
            local lines = {}
            for k = 1, math.min(#stay.with, 4) do
                lines[k] = "with " .. Road.Names({ stay.with[k].name }) .. ", " .. Road.Duration(stay.with[k].seconds)
            end
            if #stay.with > 4 then lines[#lines + 1] = "and " .. (#stay.with - 4) .. " more" end
            cap.with:SetText(table.concat(lines, "\n"))
        end
    end
    R.staysTitle:SetShown(#stays > 0)
    R.none:SetShown(#stays == 0)
    R.none:SetText(shownDay and "No stays noted this day.\n\nPlaces you spend a few minutes in show here, with a "
        .. "snapshot of the map." or "")
    R.more:SetShown(stayPage < pages)
    R.back:SetShown(stayPage > 1)
end

Render = function()
    if not book then return end
    RenderLeft()
    RenderRight()
end

-- Open the book on a day (the newest when none is given).
function Book.Open(dayKey)
    if not book then Build() end
    if not dayKey then
        local first = Book.Days()[1]
        dayKey = first and first.day
    end
    shownDay, stayPage, dayPage = dayKey, 1, 1
    -- The list shows the page the day is on.
    for i, item in ipairs(Book.Days()) do
        if item.day == dayKey then dayPage = math.floor((i - 1) / DAYS_SHOWN) + 1 break end
    end
    book:Show()
    book:Raise()
    Render()
    return book
end

function Book.Toggle()
    if book and book:IsShown() then book:Hide() else Book.Open() end
end

RPF.Listen("ROAD_CHANGED", function() if book and book:IsShown() then Render() end end)
RPF.Listen("DIARY_CHANGED", function() if book and book:IsShown() then Render() end end)

RPF.AddCommand("book", "Open your road as a book", function() Book.Toggle() end)
