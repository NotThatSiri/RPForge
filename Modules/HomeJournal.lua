-- RP Forge: the Journal's cards on Home (Journal part 7, 0.4).
--
-- Three cards under the RP Forge card: people from your Journal you saw lately, today's Diary, and the last
-- day of your road. Home.lua calls HomeJournal.Build(page, above) when it builds, and HomeJournal.Refresh()
-- when it shows.
local _, RPF = ...
local UI = RPF.UI

local HomeJournal = {}
RPF.HomeJournal = HomeJournal

local LATELY = 7 * 86400
local PEOPLE_SHOWN = 4
local ENTRIES_SHOWN = 3

local cards

local function Card(parent, title)
    local card = UI.Panel(parent, "panel", "border")
    card.title = UI.Text(card, title, 10, "muted")
    card.title:SetPoint("TOPLEFT", 14, -12)
    card.rows = {}
    return card
end

local function Line(card, i, size)
    local row = card.rows[i]
    if not row then
        row = CreateFrame("Button", nil, card)
        row:SetHeight(20)
        row:SetPoint("TOPLEFT", 14, -30 - (i - 1) * 21)
        row:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        row.text = UI.Text(row, "", size or 12, "text")
        row.text:SetPoint("LEFT")
        row.text:SetPoint("RIGHT", -70, 0)
        row.text:SetWordWrap(false)
        row.note = UI.Text(row, "", 10, "muted", "RIGHT")
        row.note:SetPoint("RIGHT")
        row:SetScript("OnEnter", function(self) if self.onClick then UI.SetTextColor(self.text, "accent") end end)
        row:SetScript("OnLeave", function(self) if self.onClick then UI.SetTextColor(self.text, "text") end end)
        row:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        card.rows[i] = row
    end
    row:Show()
    return row
end

-- People from your Journal seen in the last week, most recent first.
function HomeJournal.PeopleLately()
    local list = {}
    for _, item in ipairs(RPF.Journal.People()) do
        local seen = item.entry.seen or item.entry.added or 0
        if time() - seen < LATELY then list[#list + 1] = { name = item.name, seen = seen } end
    end
    table.sort(list, function(a, b) return a.seen > b.seen end)
    return list
end

function HomeJournal.Build(page, above)
    cards = {}
    local holder = CreateFrame("Frame", nil, page)
    holder:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -16)
    holder:SetPoint("RIGHT", page, "RIGHT", -20, 0)
    holder:SetHeight(140)
    cards.holder = holder

    cards.people = Card(holder, "PEOPLE MET LATELY")
    cards.diary = Card(holder, "TODAY'S DIARY")
    cards.road = Card(holder, "YOUR ROAD")
    local order = { cards.people, cards.diary, cards.road }
    holder:SetScript("OnSizeChanged", function(_, w)
        local cw = math.floor((w - 2 * 12) / 3)
        for i, card in ipairs(order) do
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (i - 1) * (cw + 12), 0)
            card:SetSize(cw, 140)
        end
    end)
    for i, card in ipairs(order) do
        card:SetSize(220, 140)
        card:SetPoint("TOPLEFT", (i - 1) * 232, 0)
    end

    cards.people.empty = UI.Text(cards.people, "Nobody from your Journal this week.", 11, "muted")
    cards.people.empty:SetPoint("TOPLEFT", 14, -32)
    cards.people.empty:SetPoint("RIGHT", -12, 0)
    cards.people.empty:SetJustifyH("LEFT")

    cards.diary.empty = UI.Text(cards.diary, "Nothing written today yet.", 11, "muted")
    cards.diary.empty:SetPoint("TOPLEFT", 14, -32)
    cards.diary.write = UI.Button(cards.diary, "+ Write", 80, 24, "primary")
    cards.diary.write:SetPoint("BOTTOMLEFT", 14, 12)
    cards.diary.write:SetScript("OnClick", function() RPF.Diary.Write() end)
    cards.diary.open = UI.Button(cards.diary, "Diary", 70, 24)
    cards.diary.open:SetPoint("LEFT", cards.diary.write, "RIGHT", 8, 0)
    cards.diary.open:SetScript("OnClick", function() UI.OpenWindow("diary") end)

    local road = cards.road
    road.date = UI.Text(road, "", 13, "accent")
    road.date:SetPoint("TOPLEFT", 14, -30)
    road.date:SetPoint("RIGHT", -12, 0)
    road.date:SetWordWrap(false)
    road.summary = UI.Text(road, "", 10, "muted")
    road.summary:SetPoint("TOPLEFT", road.date, "BOTTOMLEFT", 0, -4)
    road.summary:SetPoint("RIGHT", -12, 0)
    road.summary:SetWordWrap(false)
    road.text = UI.Text(road, "", 11, "text")
    road.text:SetPoint("TOPLEFT", road.summary, "BOTTOMLEFT", 0, -6)
    road.text:SetPoint("RIGHT", -12, 0)
    road.text:SetHeight(30)
    road.text:SetJustifyV("TOP")
    road.text:SetWordWrap(true)
    road.book = UI.Button(road, "Open the book", 120, 24)
    road.book:SetPoint("BOTTOMLEFT", 14, 12)
    road.book:SetScript("OnClick", function() if RPF.Book then RPF.Book.Open(road.day) end end)
    road.empty = UI.Text(road, "Your road fills in as you travel: quests, places, people and more.", 11, "muted")
    road.empty:SetPoint("TOPLEFT", 14, -32)
    road.empty:SetPoint("RIGHT", -12, 0)
    road.empty:SetJustifyH("LEFT")
end

function HomeJournal.Refresh()
    if not cards then return end
    local Journal, Diary, Road = RPF.Journal, RPF.Diary, RPF.Road

    -- People met lately.
    local people = HomeJournal.PeopleLately()
    for i = 1, PEOPLE_SHOWN do
        local item = people[i]
        if item then
            local row = Line(cards.people, i)
            row.text:SetText(Road.Names({ item.name }))
            row.note:SetText(Journal.Ago(item.seen))
            local name = item.name
            row.onClick = function() UI.ViewProfile(name, "together") end
        elseif cards.people.rows[i] then
            cards.people.rows[i]:Hide()
        end
    end
    cards.people.empty:SetShown(#people == 0)

    -- Today's Diary.
    local today = Diary.DayKey(time())
    local entries = {}
    for _, item in ipairs(Diary.All()) do
        if Diary.DayKey(item.entry.when or 0) == today then entries[#entries + 1] = item end
    end
    for i = 1, ENTRIES_SHOWN do
        local item = entries[i]
        if item then
            local row = Line(cards.diary, i)
            local e = item.entry
            row.text:SetText(e.title or (e.text and e.text:match("^%s*([^\n]+)")) or "Untitled")
            row.note:SetText(e.ic and "IC" or "OOC")
            local id = item.id
            row.onClick = function()
                UI.OpenWindow("diary")
                Diary.Select(id)
            end
        elseif cards.diary.rows[i] then
            cards.diary.rows[i]:Hide()
        end
    end
    cards.diary.empty:SetShown(#entries == 0)

    -- The last day of your road.
    local road = cards.road
    local last = Road.Days()[1]
    road.day = last and last.day
    road.date:SetShown(last ~= nil)
    road.summary:SetShown(last ~= nil)
    road.text:SetShown(last ~= nil)
    road.book:SetShown(last ~= nil)
    road.empty:SetShown(last == nil)
    if last then
        road.date:SetText(last.day == today and "Today" or Diary.LongDate(last.at))
        road.summary:SetText(Road.Summary(last.events))
        local first = RPF.Book and RPF.Book.Summary(last.day)[1] or ""
        -- (Without the part-of-day heading.)
        road.text:SetText((first:gsub("^|c%x%x%x%x%x%x%x%x[^|]*|r\n", "")))
    end
end

local function RefreshIfShown()
    if cards and cards.holder:IsVisible() then HomeJournal.Refresh() end
end
RPF.Listen("JOURNAL_CHANGED", RefreshIfShown)
RPF.Listen("DIARY_CHANGED", RefreshIfShown)
RPF.Listen("ROAD_CHANGED", RefreshIfShown)
