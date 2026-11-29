-- RP Forge: Together (Journal part 6, 0.4): what you and someone in your Journal have done together.
--
-- Worked out from what RP Forge already notes, nothing new is saved:
--   your road     time grouped with them (road.together), stays they were part of (visit.with), running into
--                 them, writing them into your Journal, joining groups they were in, and the quests,
--                 dungeons and levels on your road while they were with you
--   the RP chat   how much they spoke there that day (the chat log keeps the last 1000 messages)
--   your Diary    the entries you wrote about them
-- Shown as the Together tab on their page (People.lua): first met, last seen, days and time together, and a
-- timeline by day.
local _, RPF = ...
local UI = RPF.UI
local Journal = RPF.Journal

local Together = {}
RPF.Together = Together

local function Bare(name) return strlower((tostring(name or ""):gsub("%-.*$", ""))) end
local function Same(a, b) return a ~= nil and b ~= nil and Bare(a) == Bare(b) end

local function Has(list, name)
    for _, n in ipairs(list or {}) do if Same(n, name) then return true end end
    return false
end

-- Everything about you and them: { firstMet, firstWhere, lastSeen, lastWhere, days, seconds, timeline }.
-- timeline: newest day first, { day, at, lines = { { text, entry = diary id (optional) } } }.
function Together.For(name)
    local Road, Diary = RPF.Road, RPF.Diary
    local entry = Journal.Get(name) or {}
    local result = {
        firstMet = entry.met or entry.added, firstWhere = entry.metWhere or (not entry.met and entry.where) or nil,
        lastSeen = entry.seen, lastWhere = entry.where, days = 0, seconds = 0, timeline = {},
    }
    local byDay = {}
    local function Day(key, at)
        local day = byDay[key]
        if not day then
            day = { day = key, at = at or 0, lines = {} }
            byDay[key] = day
            result.timeline[#result.timeline + 1] = day
        end
        if at and at > day.at then day.at = at end
        return day
    end
    local function Add(key, at, text, diaryId)
        local day = Day(key, at)
        day.lines[#day.lines + 1] = { text = text, entry = diaryId, at = at or 0 }
    end

    -- Time grouped, by day.
    local road = RPF.char and RPF.char.journal and RPF.char.journal.road
    for key, people in pairs(road and road.together or {}) do
        for who, seconds in pairs(people) do
            if Same(who, name) and seconds >= 60 then
                result.days = result.days + 1
                result.seconds = result.seconds + seconds
                Add(key, nil, "In a group together for " .. Road.Duration(seconds) .. ".")
            end
        end
    end

    -- Stays they were part of, and what happened on your road while they were there.
    local windows = {}
    for key in pairs(road and road.visits or {}) do
        for _, stay in ipairs(Road.Stays(key)) do
            for _, w in ipairs(stay.with) do
                if Same(w.name, name) then
                    Add(key, stay.t, "Stayed at " .. stay.place .. " together, " .. Road.Duration(w.seconds) .. ".")
                    windows[#windows + 1] = { from = stay.t, to = stay.t + stay.seconds + 60 }
                end
            end
        end
    end
    local function DuringStay(at)
        for _, w in ipairs(windows) do
            if at >= w.from and at <= w.to then return true end
        end
        return false
    end

    for _, event in ipairs(Road.Events()) do
        local key, at = Road.DayKey(event.at or 0), event.at or 0
        if event.kind == "person" and Same(event.name, name) then
            if event.how == "added" then
                Add(key, at, "Wrote them into my Journal" .. (event.where and (" at " .. event.where) or "") .. ".")
            else
                Add(key, at, "Ran into them" .. (event.where and (" at " .. event.where) or "") .. ".")
            end
        elseif event.kind == "group" and Has(event.people, name) then
            if event.how == "joined" then Add(key, at, "Joined a group with them.")
            elseif event.how == "others" then Add(key, at, "They joined my group.")
            elseif event.how == "left" then Add(key, at, "Parted ways.") end
        elseif DuringStay(at) then
            if event.kind == "quest" and event.how == "done" then
                Add(key, at, "Saw a task through together: " .. (event.title or "a task") .. ".")
            elseif event.kind == "dungeon" then
                Add(key, at, "Ventured into " .. tostring(event.name) .. " together.")
            elseif event.kind == "level" then
                Add(key, at, "Reached level " .. tostring(event.level) .. " with them at my side.")
            end
        end
    end

    -- How much they spoke in the RP chat, by day.
    local spoke = {}
    local messages = RPF.RPChat and RPF.RPChat.Messages and RPF.RPChat.Messages() or {}
    for _, msg in ipairs(messages) do
        if Same(msg.sender, name) and msg.at then
            local key = Road.DayKey(msg.at)
            spoke[key] = spoke[key] or { count = 0, at = msg.at }
            spoke[key].count = spoke[key].count + 1
            spoke[key].at = math.max(spoke[key].at, msg.at)
        end
    end
    for key, s in pairs(spoke) do
        Add(key, s.at, "They spoke " .. (s.count == 1 and "once" or (s.count .. " times")) .. " in the RP chat.")
    end

    -- Your Diary entries about them.
    for _, item in ipairs(Diary.All({ person = name })) do
        local e = item.entry
        local title = e.title or (e.text and e.text:match("^%s*([^\n]+)")) or "Untitled"
        Add(Diary.DayKey(e.when or 0), e.when, "Diary: " .. title, item.id)
    end

    -- Order: newest day first; within a day, in the order it happened (the summary lines first).
    for _, day in ipairs(result.timeline) do
        table.sort(day.lines, function(a, b) return a.at < b.at end)
        -- A day keyed only by its date (time grouped): place it at the end of that date.
        if day.at == 0 then
            local y, m, d = day.day:match("(%d+)-(%d+)-(%d+)")
            day.at = y and time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 23 }) or 0
        end
    end
    table.sort(result.timeline, function(a, b) return a.day > b.day end)
    return result
end

-- The pane ---------------------------------------------------------------------------------------------------

local LINE_HEIGHT = 20

-- Build the Together pane on a person page (frame); People.lua shows it with Together.Show(pane, name).
function Together.BuildPane(frame)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", 28, -122)
    pane:SetPoint("BOTTOMRIGHT", -28, 16)

    -- At a glance: four cards.
    pane.cards = {}
    local labels = { "FIRST MET", "LAST SEEN", "DAYS TOGETHER", "TIME TOGETHER" }
    for i, label in ipairs(labels) do
        local card = UI.Panel(pane, "panelAlt", "border")
        card:SetHeight(58)
        card.label = UI.Text(card, label, 10, "muted")
        card.label:SetPoint("TOPLEFT", 10, -8)
        card.value = UI.Text(card, "", 14, "accent")
        card.value:SetPoint("TOPLEFT", card.label, "BOTTOMLEFT", 0, -5)
        card.value:SetPoint("RIGHT", -8, 0)
        card.value:SetWordWrap(false)
        card.sub = UI.Text(card, "", 10, "muted")
        card.sub:SetPoint("TOPLEFT", card.value, "BOTTOMLEFT", 0, -3)
        card.sub:SetPoint("RIGHT", -8, 0)
        card.sub:SetWordWrap(false)
        pane.cards[i] = card
    end
    pane:SetScript("OnSizeChanged", function(self, w)
        local cw = math.floor((w - 3 * 10) / 4)
        for i, card in ipairs(self.cards) do
            card:SetWidth(cw)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (i - 1) * (cw + 10), 0)
        end
    end)
    for i, card in ipairs(pane.cards) do
        card:SetWidth(170)
        card:SetPoint("TOPLEFT", (i - 1) * 181, 0)
    end

    local title = UI.Text(pane, "WHAT WE DID TOGETHER", 10, "muted")
    title:SetPoint("TOPLEFT", 0, -74)
    pane.scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    pane.scroll:SetPoint("TOPLEFT", 0, -92)
    pane.scroll:SetPoint("BOTTOMRIGHT", -18, 0)
    UI.SkinScrollBar(pane.scroll)
    pane.body = CreateFrame("Frame", nil, pane.scroll)
    pane.body:SetSize(600, 10)
    pane.scroll:SetScrollChild(pane.body)
    pane.scroll:SetScript("OnSizeChanged", function(_, w) pane.body:SetWidth(math.max(100, w)) end)
    pane.rows = {}
    pane.empty = UI.Text(pane, "Nothing together yet. Group up, share a place, or write about them in your Diary, "
        .. "and it shows here.", 12, "muted")
    pane.empty:SetPoint("TOPLEFT", 0, -96)
    pane.empty:SetPoint("RIGHT", pane, "RIGHT", 0, 0)
    pane.empty:SetJustifyH("LEFT")
    pane:Hide()
    return pane
end

local function Row(pane, i)
    local row = pane.rows[i]
    if not row then
        row = CreateFrame("Button", nil, pane.body)
        row:SetHeight(LINE_HEIGHT)
        row.text = UI.Text(row, "", 12, "text")
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetPoint("RIGHT", 0, 0)
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if self.entry then
                UI.OpenWindow("diary")
                RPF.Diary.Select(self.entry)
            end
        end)
        row:SetScript("OnEnter", function(self) if self.entry then UI.SetTextColor(self.text, "accent") end end)
        row:SetScript("OnLeave", function(self) if self.entry then UI.SetTextColor(self.text, "text") end end)
        pane.rows[i] = row
    end
    row:Show()
    return row
end

function Together.Show(pane, name)
    local t = Together.For(name)
    local Road, Diary = RPF.Road, RPF.Diary
    local c = pane.cards
    c[1].value:SetText(t.firstMet and Diary.LongDate(t.firstMet) or "-")
    c[1].sub:SetText(t.firstWhere or "")
    c[2].value:SetText(t.lastSeen and Journal.Ago(t.lastSeen) or "-")
    c[2].sub:SetText(t.lastWhere or "")
    c[3].value:SetText(tostring(t.days))
    c[3].sub:SetText(t.days == 1 and "day in a group" or "days in a group")
    c[4].value:SetText(t.seconds > 0 and Road.Duration(t.seconds) or "-")
    c[4].sub:SetText("grouped")

    local n, y = 0, 0
    for _, day in ipairs(t.timeline) do
        n = n + 1
        local head = Row(pane, n)
        head.entry = nil
        head.text:SetFont(UI.FONT, 10, "")
        UI.SetTextColor(head.text, "muted")
        head.text:SetText(strupper(Diary.LongDate(day.at)))
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", 0, -y)
        head:SetPoint("RIGHT", pane.body, "RIGHT", 0, 0)
        y = y + LINE_HEIGHT
        for _, line in ipairs(day.lines) do
            n = n + 1
            local row = Row(pane, n)
            row.entry = line.entry
            row.text:SetFont(UI.FONT, 12, "")
            UI.SetTextColor(row.text, line.entry and "accent" or "text")
            row.text:SetText(line.text)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 12, -y)
            row:SetPoint("RIGHT", pane.body, "RIGHT", 0, 0)
            y = y + LINE_HEIGHT
        end
        y = y + 8
    end
    for i = n + 1, #pane.rows do pane.rows[i]:Hide() end
    pane.body:SetHeight(y + 10)
    pane.empty:SetShown(#t.timeline == 0)
end
