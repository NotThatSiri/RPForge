-- RP Forge: the Book (Journal part 5, 0.4): a day of your road as an open journal.
--
-- Left page: who you are, the days to pick from, the day written out in your character's own voice ("I
-- stayed forty minutes at Darkshire..."), and what you wrote yourself that day. Right page: a snapshot of
-- the map for each place you stayed, with when, how long and who was with you. Click a snapshot to open it
-- large.
--
-- Our own design: the pages are the game's parchment art, the headings the game's book font, and the
-- cover, page shading, photo frames and tape are drawn in code. No image files of our own.
local _, RPF = ...
local UI = RPF.UI

local Book = {}
RPF.Book = Book

-- Ink on parchment: fixed colours, whatever the window theme.
local INK = { 0.22, 0.14, 0.07 }
local FADED = { 0.46, 0.36, 0.24 }
local RED = { 0.56, 0.13, 0.08 }
local PAPER = { 0.92, 0.86, 0.72 }
local COVER = { 0.20, 0.12, 0.07 }
local TITLE_FONT = "Fonts\\MORPHEUS.TTF"

local WIDTH, HEIGHT = 1040, 690
local PAGE_W = (WIDTH - 36) / 2
local DAYS_SHOWN = 7
local STAYS_SHOWN = 3
local PAPER_TEXTURES = {
    "Interface\\AdventureMap\\AdventureMapParchmentTile",
    "Interface\\QuestFrame\\QuestBG",
}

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

-- The day in your character's voice: a list of paragraphs.
function Book.Summary(dayKey)
    local Road = RPF.Road
    local day = Road.Day(dayKey)
    local events = day and day.events or {}
    local stays = Road.Stays(dayKey)
    local paragraphs = {}

    -- Where.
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
    local zones, dungeons = {}, {}
    for _, e in ipairs(events) do
        if e.kind == "zone" then zones[#zones + 1] = e.name end
        if e.kind == "dungeon" then dungeons[#dungeons + 1] = e.name end
    end
    if #zones > 0 then where[#where + 1] = "For the first time, I set foot in " .. List(zones) .. "." end
    if #dungeons > 0 then where[#where + 1] = "I ventured into " .. List(dungeons) .. "." end
    if #where > 0 then paragraphs[#paragraphs + 1] = table.concat(where, " ") end

    -- Who.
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
    if #who > 0 then paragraphs[#paragraphs + 1] = table.concat(who, " ") end

    -- What.
    local deeds = {}
    local took, done, left, deaths, level, finds = 0, 0, 0, 0, nil, {}
    for _, e in ipairs(events) do
        if e.kind == "quest" then
            if e.how == "done" then done = done + 1 elseif e.how == "left" then left = left + 1 else took = took + 1 end
        elseif e.kind == "death" then deaths = deaths + 1
        elseif e.kind == "level" then level = math.max(level or 0, e.level or 0)
        elseif e.kind == "item" then finds[#finds + 1] = e.link or e.name end
    end
    local quests = {}
    if took > 0 then quests[#quests + 1] = "took on " .. (took == 1 and "a task" or (Number(took) .. " tasks")) end
    if done > 0 then quests[#quests + 1] = "saw " .. (done == 1 and "one" or Number(done)) .. " through" end
    if left > 0 then quests[#quests + 1] = "laid " .. (left == 1 and "one" or Number(left)) .. " aside" end
    if #quests > 0 then deeds[#deeds + 1] = "I " .. List(quests) .. "." end
    if level then deeds[#deeds + 1] = "I grew stronger, and reached level " .. level .. "." end
    if deaths > 0 then deeds[#deeds + 1] = "I fell " .. Times(deaths, "once") .. ", and rose again." end
    if #finds > 0 then
        local shown = {}
        for i = 1, math.min(#finds, 3) do shown[i] = finds[i] end
        if #finds > 3 then shown[#shown + 1] = Number(#finds - 3) .. " more" end
        deeds[#deeds + 1] = "I came by " .. List(shown) .. "."
    end
    if #deeds > 0 then paragraphs[#paragraphs + 1] = table.concat(deeds, " ") end

    if #paragraphs == 0 then paragraphs[1] = "A quiet day. Nothing on my road." end
    return paragraphs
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

local function Ink(parent, text, size, colour, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or UI.FONT, size or 12, "")
    local c = colour or INK
    fs:SetTextColor(c[1], c[2], c[3], 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetText(text or "")
    return fs
end

local function Solid(parent, layer, colour, alpha)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(UI.WHITE)
    t:SetVertexColor(colour[1], colour[2], colour[3], alpha or 1)
    return t
end

-- A shadow fading from one edge: side "LEFT", "RIGHT", "TOP" or "BOTTOM".
local function Shade(parent, side, size, alpha)
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetTexture(UI.WHITE)
    if side == "LEFT" or side == "RIGHT" then
        t:SetPoint("TOP" .. side)
        t:SetPoint("BOTTOM" .. side)
        t:SetWidth(size)
    else
        t:SetPoint(side .. "LEFT")
        t:SetPoint(side .. "RIGHT")
        t:SetHeight(size)
    end
    local dark = { r = 0.25, g = 0.15, b = 0.05, a = alpha }
    local clear = { r = 0.25, g = 0.15, b = 0.05, a = 0 }
    if t.SetGradient and CreateColor then
        -- Gradients run left to right, or bottom to top: dark at the edge the shadow comes from.
        local from, to
        if side == "LEFT" or side == "BOTTOM" then from, to = dark, clear else from, to = clear, dark end
        local orientation = (side == "LEFT" or side == "RIGHT") and "HORIZONTAL" or "VERTICAL"
        pcall(t.SetGradient, t, orientation, CreateColor(from.r, from.g, from.b, from.a), CreateColor(to.r, to.g, to.b, to.a))
    else
        t:SetVertexColor(0.25, 0.15, 0.05, alpha / 2)
    end
    return t
end

local function Page(parent, left)
    local page = CreateFrame("Frame", nil, parent)
    page:SetSize(PAGE_W, HEIGHT - 28)
    local bg = page:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local file
    for _, path in ipairs(PAPER_TEXTURES) do
        if UI.Backgrounds and UI.Backgrounds.Exists and UI.Backgrounds.Exists(path) then file = path break end
    end
    if file then
        bg:SetTexture(file, "REPEAT", "REPEAT")
        bg:SetHorizTile(true)
        bg:SetVertTile(true)
        bg:SetVertexColor(1, 0.97, 0.9, 1)
    else
        bg:SetTexture(UI.WHITE)
        bg:SetVertexColor(PAPER[1], PAPER[2], PAPER[3], 1)
    end
    -- The fold in the middle is darker, the outer edges a little.
    Shade(page, left and "RIGHT" or "LEFT", 46, 0.38)
    Shade(page, left and "LEFT" or "RIGHT", 14, 0.18)
    Shade(page, "TOP", 10, 0.15)
    Shade(page, "BOTTOM", 10, 0.18)
    return page
end

-- A strip of tape: a pale, slightly see-through band, turned a little.
local function Tape(parent, angle)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetTexture(UI.WHITE)
    t:SetVertexColor(0.95, 0.91, 0.78, 0.75)
    t:SetSize(52, 16)
    if t.SetRotation then t:SetRotation(math.rad(angle)) end
    return t
end

-- A photo of the map: a pale frame with a soft shadow, tape on two corners.
local function Photo(parent, w, h)
    local photo = CreateFrame("Frame", nil, parent, UI.BACKDROP_TEMPLATE)
    photo:SetSize(w + 12, h + 12)
    local shadow = Solid(photo, "BACKGROUND", { 0, 0, 0 }, 0.25)
    shadow:SetPoint("TOPLEFT", 3, -3)
    shadow:SetPoint("BOTTOMRIGHT", 3, -3)
    local frame = Solid(photo, "BORDER", { 0.97, 0.94, 0.86 }, 1)
    frame:SetAllPoints()
    photo.snap = RPF.RoadMap.New(photo)
    photo.snap:SetPoint("TOPLEFT", 6, -6)
    photo.w, photo.h = w, h
    -- The tape lies over the map (and its pins), so it gets a layer of its own above them.
    local over = CreateFrame("Frame", nil, photo)
    over:SetAllPoints()
    over:SetFrameLevel(photo.snap:GetFrameLevel() + 20)
    local tapeLeft = Tape(over, 35)
    tapeLeft:SetPoint("CENTER", photo, "TOPLEFT", 6, -4)
    local tapeRight = Tape(over, -35)
    tapeRight:SetPoint("CENTER", photo, "TOPRIGHT", -6, -4)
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
    -- The cover: dark leather with a lighter stitched edge.
    local cover = Solid(book, "BACKGROUND", COVER, 1)
    cover:SetAllPoints()
    local edge = CreateFrame("Frame", nil, book, UI.BACKDROP_TEMPLATE)
    edge:SetPoint("TOPLEFT", 5, -5)
    edge:SetPoint("BOTTOMRIGHT", -5, 5)
    edge:SetBackdrop({ edgeFile = UI.WHITE, edgeSize = 1 })
    edge:SetBackdropBorderColor(0.55, 0.40, 0.22, 0.8)

    book.left = Page(book, true)
    book.left:SetPoint("TOPLEFT", 14, -14)
    book.right = Page(book, false)
    book.right:SetPoint("TOPRIGHT", -14, -14)

    book.close = CreateFrame("Button", nil, book)
    book.close:SetSize(22, 22)
    book.close:SetPoint("TOPRIGHT", book.right, "TOPRIGHT", -10, -8)
    book.close.label = Ink(book.close, "x", 16, FADED, TITLE_FONT, "CENTER")
    book.close.label:SetPoint("CENTER")
    book.close:SetScript("OnClick", function() book:Hide() end)
    book.close:SetScript("OnEnter", function(self) self.label:SetTextColor(RED[1], RED[2], RED[3]) end)
    book.close:SetScript("OnLeave", function(self) self.label:SetTextColor(FADED[1], FADED[2], FADED[3]) end)

    -- Left page.
    local L = book.left
    L.name = Ink(L, "", 28, INK, TITLE_FONT)
    L.name:SetPoint("TOPLEFT", 34, -28)
    L.name:SetPoint("RIGHT", -30, 0)
    L.name:SetWordWrap(false)
    L.sub = Ink(L, "", 12, FADED)
    L.sub:SetPoint("TOPLEFT", L.name, "BOTTOMLEFT", 2, -4)
    local rule = Solid(L, "ARTWORK", INK, 0.25)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 34, -84)
    rule:SetPoint("TOPRIGHT", -40, -84)

    L.days = {}
    for i = 1, DAYS_SHOWN do
        local row = CreateFrame("Button", nil, L)
        row:SetHeight(20)
        row:SetPoint("TOPLEFT", 34, -94 - (i - 1) * 21)
        row:SetPoint("RIGHT", L, "RIGHT", -40, 0)
        row.mark = Solid(row, "ARTWORK", RED, 1)
        row.mark:SetSize(6, 6)
        row.mark:SetPoint("LEFT", 0, 0)
        if row.mark.SetRotation then row.mark:SetRotation(math.rad(45)) end
        row.text = Ink(row, "", 14, INK, TITLE_FONT)
        row.text:SetPoint("LEFT", 14, 0)
        row.note = Ink(row, "", 10, FADED)
        row.note:SetPoint("LEFT", row.text, "RIGHT", 8, -1)
        row:SetScript("OnClick", function(self)
            shownDay = self.day
            stayPage = 1
            Render()
        end)
        row:SetScript("OnEnter", function(self) if self.day ~= shownDay then self.text:SetTextColor(RED[1], RED[2], RED[3]) end end)
        row:SetScript("OnLeave", function(self) if self.day ~= shownDay then self.text:SetTextColor(INK[1], INK[2], INK[3]) end end)
        L.days[i] = row
    end
    local function Arrow(text, onClick)
        local b = CreateFrame("Button", nil, L)
        b:SetSize(70, 18)
        b.label = Ink(b, text, 11, FADED)
        b.label:SetPoint("CENTER")
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", function(self) self.label:SetTextColor(RED[1], RED[2], RED[3]) end)
        b:SetScript("OnLeave", function(self) self.label:SetTextColor(FADED[1], FADED[2], FADED[3]) end)
        return b
    end
    L.newer = Arrow("< newer", function() dayPage = math.max(1, dayPage - 1); Render() end)
    L.newer:SetPoint("TOPLEFT", 30, -94 - DAYS_SHOWN * 21)
    L.older = Arrow("older >", function() dayPage = dayPage + 1; Render() end)
    L.older:SetPoint("TOPRIGHT", -40, -94 - DAYS_SHOWN * 21)

    L.summary = Ink(L, "", 13, INK)
    L.summary:SetPoint("TOPLEFT", 34, -260)
    L.summary:SetWidth(PAGE_W - 80)
    L.summary:SetSpacing(4)
    L.summary:SetWordWrap(true)

    L.ownTitle = Ink(L, "IN MY OWN WORDS", 10, FADED)
    L.entries = {}
    for i = 1, 4 do
        local row = CreateFrame("Button", nil, L)
        row:SetHeight(18)
        row.text = Ink(row, "", 13, RED, TITLE_FONT)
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
    L.write = Arrow("+ write about this day", function()
        local day = shownDay
        book:Hide()
        local id = RPF.Diary.Write()
        local info = RPF.Road.Day(day)
        if id and day ~= RPF.Diary.DayKey(time()) then
            RPF.Diary.Set(id, "when", info and info.at or time())
        end
    end)
    L.write:SetWidth(170)

    -- Right page.
    local R = book.right
    R.date = Ink(R, "", 20, INK, TITLE_FONT, "RIGHT")
    R.date:SetPoint("TOPRIGHT", -44, -28)
    R.photos, R.captions = {}, {}
    for i = 1, STAYS_SHOWN do
        local photo = Photo(R, 250, 167)
        RPF.RoadMap.ClickToEnlarge(photo.snap, function() return photo.title end)
        local cap = CreateFrame("Frame", nil, R)
        cap:SetSize(PAGE_W - 330, 150)
        cap.place = Ink(cap, "", 17, INK, TITLE_FONT)
        cap.place:SetPoint("TOPLEFT")
        cap.place:SetPoint("RIGHT")
        cap.when = Ink(cap, "", 11, FADED)
        cap.when:SetPoint("TOPLEFT", cap.place, "BOTTOMLEFT", 0, -4)
        cap.when:SetPoint("RIGHT")
        cap.with = Ink(cap, "", 12, RED)
        cap.with:SetPoint("TOPLEFT", cap.when, "BOTTOMLEFT", 0, -8)
        cap.with:SetPoint("RIGHT")
        cap.with:SetSpacing(3)
        R.photos[i], R.captions[i] = photo, cap
    end
    R.none = Ink(R, "", 13, FADED, nil, "CENTER")
    R.none:SetPoint("CENTER", 0, 20)
    R.none:SetWidth(PAGE_W - 120)
    R.more = Arrow("more places >", function() stayPage = stayPage + 1; Render() end)
    R.more:SetParent(R)
    R.more:ClearAllPoints()
    R.more:SetPoint("BOTTOMRIGHT", -40, 16)
    R.more:SetWidth(110)
    R.back = Arrow("< back", function() stayPage = math.max(1, stayPage - 1); Render() end)
    R.back:SetParent(R)
    R.back:ClearAllPoints()
    R.back:SetPoint("BOTTOMLEFT", 40, 16)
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
    return tostring(name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), strtrim("Level " .. tostring(level) .. " " .. tostring(race) .. " " .. tostring(class))
end

local function RenderLeft()
    local L = book.left
    local name, sub = Who()
    L.name:SetText(name)
    L.sub:SetText(sub)

    local days = Book.Days()
    local pages = math.max(1, math.ceil(#days / DAYS_SHOWN))
    dayPage = math.max(1, math.min(pages, dayPage))
    for i, row in ipairs(L.days) do
        local item = days[(dayPage - 1) * DAYS_SHOWN + i]
        row:SetShown(item ~= nil)
        if item then
            row.day = item.day
            row.text:SetText(RPF.Diary.LongDate(item.at))
            local today = item.day == RPF.Diary.DayKey(time())
            row.note:SetText(today and "so far" or "")
            local shown = item.day == shownDay
            row.mark:SetShown(shown)
            local c = shown and RED or INK
            row.text:SetTextColor(c[1], c[2], c[3], 1)
        end
    end
    L.newer:SetShown(dayPage > 1)
    L.older:SetShown(dayPage < pages)

    -- The day, written out.
    L.summary:SetText(shownDay and table.concat(Book.Summary(shownDay), "\n\n") or "Nothing written yet: your road fills these pages as you travel.")
    local y = 260 + L.summary:GetStringHeight() + 18
    -- What you wrote that day.
    local entries = {}
    for _, item in ipairs(RPF.Diary.All()) do
        if RPF.Diary.DayKey(item.entry.when or 0) == shownDay then entries[#entries + 1] = item end
    end
    table.sort(entries, function(a, b) return (a.entry.when or 0) < (b.entry.when or 0) end)
    L.ownTitle:ClearAllPoints()
    L.ownTitle:SetPoint("TOPLEFT", 34, -y)
    L.ownTitle:SetShown(#entries > 0)
    if #entries > 0 then y = y + 18 end
    for i, row in ipairs(L.entries) do
        local item = entries[i]
        row:SetShown(item ~= nil)
        row.id = item and item.id
        if item then
            local e = item.entry
            local title = e.title or (e.text and e.text:match("^%s*([^\n]+)")) or "Untitled"
            row.text:SetText(title)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 34, -y)
            row:SetPoint("RIGHT", L, "RIGHT", -40, 0)
            y = y + 20
        end
    end
    L.write:ClearAllPoints()
    L.write:SetPoint("TOPLEFT", 28, -(y + 6))
    L.write:SetShown(shownDay ~= nil)
end

local function RenderRight()
    local R = book.right
    local Road = RPF.Road
    R.date:SetText(shownDay and RPF.Diary.LongDate((Road.Day(shownDay) or {}).at or time()) or "")
    local info = shownDay and Road.Day(shownDay)
    if shownDay and not info then
        -- A day with only Diary entries: its date from them.
        for _, item in ipairs(RPF.Diary.All()) do
            if RPF.Diary.DayKey(item.entry.when or 0) == shownDay then R.date:SetText(RPF.Diary.LongDate(item.entry.when)) break end
        end
    end
    local stays = shownDay and Road.Stays(shownDay) or {}
    local trail = shownDay and Road.Trail(shownDay) or {}
    local events = info and info.events or {}
    local pages = math.max(1, math.ceil(#stays / STAYS_SHOWN))
    stayPage = math.max(1, math.min(pages, stayPage))
    for i = 1, STAYS_SHOWN do
        local stay = stays[(stayPage - 1) * STAYS_SHOWN + i]
        local photo, cap = R.photos[i], R.captions[i]
        photo:SetShown(stay ~= nil)
        cap:SetShown(stay ~= nil)
        if stay then
            -- Alternate sides, like photos pasted in by hand.
            local top = -72 - (i - 1) * 200
            photo:ClearAllPoints()
            cap:ClearAllPoints()
            if i % 2 == 1 then
                photo:SetPoint("TOPLEFT", 40, top)
                cap:SetPoint("TOPLEFT", photo, "TOPRIGHT", 20, -10)
            else
                photo:SetPoint("TOPRIGHT", -48, top)
                cap:SetPoint("TOPRIGHT", photo, "TOPLEFT", -20, -10)
            end
            local finish = stay.t + stay.seconds + 60
            local points, pins = {}, {}
            for _, p in ipairs(trail) do
                if p[1] >= stay.t - 60 and p[1] <= finish then points[#points + 1] = p end
            end
            for _, e in ipairs(events) do
                if (e.at or 0) >= stay.t - 60 and (e.at or 0) <= finish then pins[#pins + 1] = e end
            end
            if stay.map and stay.x then
                -- The stay itself, as a pin-less point, so the close-up centres on it.
                points[#points + 1] = { stay.t, stay.map, stay.x, stay.y }
            end
            photo.title = stay.place .. (stay.zone ~= stay.place and (", " .. stay.zone) or "")
            if stay.map then
                photo.snap:Draw(stay.map, points, pins, photo.w, photo.h, true)
            else
                photo.snap:Draw(nil, {}, {}, photo.w, photo.h, true)
            end
            cap.place:SetText(stay.place)
            cap.when:SetText((stay.zone ~= stay.place and (stay.zone .. "\n") or "") .. "From " .. date("%H:%M", stay.t)
                .. ", " .. Road.Duration(stay.seconds))
            local lines = {}
            for k = 1, math.min(#stay.with, 4) do
                lines[k] = "with " .. Road.Names({ stay.with[k].name }) .. ", " .. Road.Duration(stay.with[k].seconds)
            end
            if #stay.with > 4 then lines[#lines + 1] = "and " .. (#stay.with - 4) .. " more" end
            cap.with:SetText(table.concat(lines, "\n"))
            local align = i % 2 == 1 and "LEFT" or "RIGHT"
            cap.place:SetJustifyH(align); cap.when:SetJustifyH(align); cap.with:SetJustifyH(align)
        end
    end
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
