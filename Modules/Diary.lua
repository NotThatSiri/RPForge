-- RP Forge: the Diary (Journal part 4, 0.4).
--
-- Your own journal, by day: entries you write, each in character or out of character, with the date and
-- place filled in for you. An entry can be about your own character or name people from your Journal;
-- a person's Journal page links to the entries about them. Your road (quests, places, events; see
-- Road.lua) shows in the same list, a row for each day.
--
-- RPF.char.journal.diary[id] = { when, where, ic, title, text, people = { name, ... }, created, updated }
-- when is the entry's day and time (you can move it to another day); ic is true (in character) or false.
local _, RPF = ...
local UI = RPF.UI
local Journal = RPF.Journal

local Diary = {}
RPF.Diary = Diary

local DAY = 86400

local function Store()
    if not RPF.char then return nil end
    RPF.char.journal = RPF.char.journal or {}
    RPF.char.journal.diary = RPF.char.journal.diary or {}
    return RPF.char.journal.diary
end

local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Shown(name)
    return RPF.Relationships and RPF.Relationships.Shown(name) or name
end

-- Dates: "Sunday 29 November 2026", "29 Nov".
function Diary.LongDate(when) return (date("%A %d %B %Y", when):gsub("^(%a+) 0", "%1 ")) end
function Diary.ShortDate(when) return (date("%d %b", when):gsub("^0", "")) end
function Diary.Month(when) return date("%B %Y", when) end
function Diary.DayKey(when) return date("%Y-%m-%d", when) end

-- Data -------------------------------------------------------------------------------------------------

function Diary.Get(id)
    local store = Store()
    return store and id and store[id] or nil
end

local function Has(list, name)
    for _, n in ipairs(list or {}) do if n == name then return true end end
    return false
end

-- Entries, newest first, as a list of { id, entry }. filter (optional): { kind = "ic" | "ooc",
-- person = name, search = text }.
function Diary.All(filter)
    local store, list = Store(), {}
    if not store then return list end
    filter = filter or {}
    local words = {}
    for word in strlower(filter.search or ""):gmatch("%S+") do words[#words + 1] = word end
    for id, entry in pairs(store) do
        local ok = true
        if filter.kind == "ic" and not entry.ic then ok = false end
        if filter.kind == "ooc" and entry.ic then ok = false end
        if filter.person and not Has(entry.people, filter.person) then ok = false end
        if ok and #words > 0 then
            local names = {}
            for _, n in ipairs(entry.people or {}) do names[#names + 1] = n .. " " .. Plain(Shown(n)) end
            local haystack = strlower((entry.title or "") .. " " .. (entry.text or "") .. " " .. (entry.where or "")
                .. " " .. table.concat(names, " ") .. " " .. Diary.LongDate(entry.when or 0))
            for _, word in ipairs(words) do
                if not haystack:find(word, 1, true) then ok = false break end
            end
        end
        if ok then list[#list + 1] = { id = id, entry = entry } end
    end
    table.sort(list, function(a, b)
        if (a.entry.when or 0) ~= (b.entry.when or 0) then return (a.entry.when or 0) > (b.entry.when or 0) end
        -- Same moment: the one made last first (d10 after d9).
        return (tonumber(a.id:match("%d+")) or 0) > (tonumber(b.id:match("%d+")) or 0)
    end)
    return list
end

-- What the Diary page lists: entries, and a row for each day of your road, newest first. Items are
-- { id, at, entry } or { id = "road:<day>", at, road = day }. The road is left out when filtering by IC,
-- OOC or a person; filter.kind = "road" shows only the road.
function Diary.List(filter)
    filter = filter or {}
    local items = {}
    if filter.kind ~= "road" then
        for _, item in ipairs(Diary.All(filter)) do
            items[#items + 1] = { id = item.id, entry = item.entry, at = item.entry.when or 0 }
        end
    end
    if (filter.kind == nil or filter.kind == "road") and not filter.person and RPF.Road then
        local words = {}
        for word in strlower(filter.search or ""):gmatch("%S+") do words[#words + 1] = word end
        for _, day in ipairs(RPF.Road.Days()) do
            local ok = true
            if #words > 0 then
                local lines = { "your road", Diary.LongDate(day.at) }
                for _, event in ipairs(day.events) do lines[#lines + 1] = Plain(RPF.Road.Line(event)) end
                local haystack = strlower(table.concat(lines, " "))
                for _, word in ipairs(words) do
                    if not haystack:find(word, 1, true) then ok = false break end
                end
            end
            if ok then items[#items + 1] = { id = "road:" .. day.day, at = day.at, road = day } end
        end
    end
    table.sort(items, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        if (a.road ~= nil) ~= (b.road ~= nil) then return b.road ~= nil end
        return (tonumber(a.id:match("%d+")) or 0) > (tonumber(b.id:match("%d+")) or 0)
    end)
    return items
end

-- How many entries name someone.
function Diary.CountAbout(name)
    return #Diary.All({ person = name })
end

-- Everyone named in any entry, for the person filter.
function Diary.PeopleNamed()
    local seen, list = {}, {}
    for _, item in ipairs(Diary.All()) do
        for _, name in ipairs(item.entry.people or {}) do
            if not seen[name] then seen[name] = true; list[#list + 1] = name end
        end
    end
    table.sort(list, function(a, b) return Plain(Shown(a)) < Plain(Shown(b)) end)
    return list
end

local function NewId(store)
    local n = 1
    while store["d" .. n] do n = n + 1 end
    return "d" .. n
end

-- A new entry for now, here. about (optional): someone it's about. In or out of character as your last one.
function Diary.New(about)
    local store = Store()
    if not store then return nil end
    local id = NewId(store)
    store[id] = {
        when = time(), where = Journal.Here(), ic = RPF.char.journal.diaryOOC ~= true,
        people = about and { about } or {}, created = time(), updated = time(),
    }
    RPF.Send("DIARY_CHANGED", id)
    return id, store[id]
end

function Diary.Delete(id)
    local store = Store()
    if not store or not store[id] then return end
    store[id] = nil
    RPF.Send("DIARY_CHANGED", id)
end

-- An entry with nothing written in it.
function Diary.IsBlank(id)
    local entry = Diary.Get(id)
    return entry ~= nil and not entry.title and not entry.text and #(entry.people or {}) == 0
end

function Diary.Set(id, key, value, quiet)
    local entry = Diary.Get(id)
    if not entry then return end
    if type(value) == "string" then
        value = value:sub(1, key == "text" and 20000 or 200)
        if strtrim(value) == "" then value = nil end
    end
    entry[key] = value
    entry.updated = time()
    if key == "ic" then RPF.char.journal.diaryOOC = not value or nil end
    if not quiet then RPF.Send("DIARY_CHANGED", id) end
end

function Diary.AddPerson(id, name)
    local entry = Diary.Get(id)
    if not entry or not name or Has(entry.people, name) then return end
    entry.people = entry.people or {}
    entry.people[#entry.people + 1] = name
    entry.updated = time()
    RPF.Send("DIARY_CHANGED", id)
end

function Diary.RemovePerson(id, name)
    local entry = Diary.Get(id)
    if not entry then return end
    for i, n in ipairs(entry.people or {}) do
        if n == name then table.remove(entry.people, i) break end
    end
    entry.updated = time()
    RPF.Send("DIARY_CHANGED", id)
end

-- Move an entry a number of days (keeps its time of day). Never into the future.
function Diary.MoveDays(id, days)
    local entry = Diary.Get(id)
    if not entry then return end
    local when = (entry.when or time()) + days * DAY
    if when > time() then return end
    Diary.Set(id, "when", when)
end

-- The page ---------------------------------------------------------------------------------------------

local ROWS = 11
local ROW_HEIGHT = 40
local CHIPS = 6
local page
local selected
local listPage = 1
local filter = { kind = nil, person = nil, search = "" }
local roadMode = "list" -- the road view: "list" or "map"
local roadMap           -- the map picked for it (when a day has several)
local roadCloseUp = true -- the map: close up around where you went, or the whole zone

local function Selected() return selected and Diary.Get(selected) end

local RenderEditor, RenderList

-- Leaving an entry with nothing in it throws it away.
local function Select(id)
    if selected and selected ~= id and Diary.IsBlank(selected) then
        local blank = selected
        selected = id
        Diary.Delete(blank)
    end
    selected = id
    RenderList()
    RenderEditor()
end
Diary.Select = Select

local function Title(entry)
    if entry.title then return entry.title end
    local first = entry.text and entry.text:match("^%s*([^\n]+)")
    if first then return first end
    return UI.ColorCode("muted") .. "Untitled|r"
end

RenderList = function()
    local all = Diary.List(filter)
    local pages = math.max(1, math.ceil(#all / ROWS))
    listPage = math.max(1, math.min(pages, listPage))
    for i, row in ipairs(page.rows) do
        local item = all[(listPage - 1) * ROWS + i]
        row.id = item and item.id
        row:SetShown(item ~= nil)
        if item and item.road then
            row.date:SetText(Diary.ShortDate(item.at))
            row.title:SetText(UI.ColorCode("muted") .. "Your road|r")
            row.sub:SetText(RPF.Road.Summary(item.road.events))
            UI.Backdrop(row, item.id == selected and "selected" or "panel", item.id == selected and "accent" or "border")
        elseif item then
            local e = item.entry
            row.date:SetText(Diary.ShortDate(e.when or 0))
            row.title:SetText(Title(e))
            local parts = { e.ic and (UI.ColorCode("good") .. "IC|r") or (UI.ColorCode("muted") .. "OOC|r") }
            if e.where then parts[#parts + 1] = e.where end
            for _, name in ipairs(e.people or {}) do parts[#parts + 1] = Plain(Shown(name)) end
            row.sub:SetText(table.concat(parts, "  -  "))
            UI.Backdrop(row, item.id == selected and "selected" or "panel", item.id == selected and "accent" or "border")
        end
    end
    page.prev:SetShown(pages > 1)
    page.next:SetShown(pages > 1)
    page.prev:SetEnabled(listPage > 1)
    page.next:SetEnabled(listPage < pages)
    local total = #Diary.List()
    page.empty:SetShown(#all == 0)
    page.empty:SetText(total == 0 and ("Nothing written yet.\n\nClick + New entry to write about your day: what "
        .. "your character did, who they met, what they thought of it. Your road (quests, places, levels) "
        .. "fills in here by itself as you play.") or "Nothing matches.")
    page.kind:SetValue(filter.kind or "all")
    page.person.label:SetText(filter.person and Plain(Shown(filter.person)):match("^(%S+)") or "Anyone")
end

local function PersonMenu(owner)
    local entry = Selected()
    if not entry then return end
    local items = {}
    local people = Journal.People()
    table.sort(people, function(a, b) return Plain(Shown(a.name)) < Plain(Shown(b.name)) end)
    for _, item in ipairs(people) do
        if not Has(entry.people, item.name) then
            local name = item.name
            items[#items + 1] = { Plain(Shown(name)), function() Diary.AddPerson(selected, name) end }
        end
    end
    if #items == 0 then items[1] = { "Everyone in your Journal is named here", nil, disabled = true } end
    UI.ShowMenu(owner, items)
end

local function FilterMenu(owner)
    local items = { { "About anyone", function() filter.person = nil; listPage = 1; RenderList() end, checked = filter.person == nil } }
    -- (Entries about a person never include the road.)
    local named = Diary.PeopleNamed()
    if #named > 0 then items[#items + 1] = "-" end
    for _, name in ipairs(named) do
        items[#items + 1] = { Plain(Shown(name)), function() filter.person = name; listPage = 1; RenderList() end,
            checked = filter.person == name }
    end
    UI.ShowMenu(owner, items)
end

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 324, -64)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e

    -- The day, with buttons to move the entry a day back or forward.
    e.back = UI.Button(e, "<", 26, 24)
    e.back:SetPoint("TOPLEFT", 0, 0)
    e.back:SetScript("OnClick", function() Diary.MoveDays(selected, -1) end)
    UI.Tooltip(e.back, "A day earlier", "Move this entry to the day before.")
    e.forward = UI.Button(e, ">", 26, 24)
    e.forward:SetPoint("LEFT", e.back, "RIGHT", 4, 0)
    e.forward:SetScript("OnClick", function() Diary.MoveDays(selected, 1) end)
    UI.Tooltip(e.forward, "A day later", "Move this entry to the day after (not past today).")
    e.date = UI.Text(e, "", 15, "accent")
    e.date:SetPoint("LEFT", e.forward, "RIGHT", 10, 0)
    e.kind = UI.Segmented(e, { { true, "IC" }, { false, "OOC" } }, 50, function(value) Diary.Set(selected, "ic", value) end)
    e.kind:SetPoint("TOPRIGHT", 0, 0)
    UI.Tooltip(e.kind, "In or out of character", "IC: written as your character. OOC: notes as yourself.")

    e.title = UI.Field(e, "TITLE", 260, 200, function(text) Diary.Set(selected, "title", text, true); RenderList() end)
    e.title:SetPoint("TOPLEFT", 0, -36)
    e.where = UI.Field(e, "PLACE", 160, 200, function(text) Diary.Set(selected, "where", text, true); RenderList() end)
    e.where:SetPoint("TOPLEFT", 270, -36)
    e.where:SetPoint("RIGHT", e, "RIGHT", 0, 0)

    -- People it's about: a chip for each (click to take them off), and + Person.
    local label = UI.Text(e, "ABOUT", 10, "muted")
    label:SetPoint("TOPLEFT", 0, -88)
    e.chips = {}
    for i = 1, CHIPS do
        local chip = UI.Button(e, "", 80, 22)
        chip:SetScript("OnClick", function(self) if self.person then Diary.RemovePerson(selected, self.person) end end)
        chip:SetScript("OnEnter", function(self)
            self:Refresh()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Click to take " .. (self.label:GetText() or "them") .. " off this entry.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        chip:SetScript("OnLeave", function(self) self:Refresh(); GameTooltip:Hide() end)
        e.chips[i] = chip
    end
    e.addPerson = UI.Button(e, "+ Person", 76, 22)
    e.addPerson:SetScript("OnClick", function(self) PersonMenu(self) end)
    UI.Tooltip(e.addPerson, "Who it's about", "Name someone from your Journal. Their Journal page links to the entries about them.")
    e.yourself = UI.Text(e, "Your own character", 11, "muted")

    e.text = UI.TextArea(e, "ENTRY", 200, 20000, function(text) Diary.Set(selected, "text", text, true); RenderList() end)
    e.text:SetPoint("TOPLEFT", 0, -136)
    e.text:SetPoint("BOTTOMRIGHT", 0, 34)

    e.delete = UI.Button(e, "Delete", 80, 24)
    e.delete:SetPoint("BOTTOMRIGHT", 0, 0)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        UI.ShowMenu(self, {
            { "Delete this entry", function()
                selected = nil
                Diary.Delete(id)
                local first = Diary.List(filter)[1]
                Select(first and first.id)
            end },
            { "Keep it", nil },
        })
    end)
    e.stamp = UI.Text(e, "", 10, "muted")
    e.stamp:SetPoint("BOTTOMLEFT", 0, 6)
end

local function BuildRoadView(frame)
    local v = CreateFrame("Frame", nil, frame)
    v:SetPoint("TOPLEFT", 324, -64)
    v:SetPoint("BOTTOMRIGHT", -28, 16)
    page.roadView = v
    v.date = UI.Text(v, "", 15, "accent")
    v.date:SetPoint("TOPLEFT", 0, -4)
    local sub = UI.Text(v, "Your road: what happened, written down for you as it happened.", 10, "muted")
    sub:SetPoint("TOPLEFT", v.date, "BOTTOMLEFT", 0, -6)
    v.scroll = CreateFrame("ScrollFrame", nil, v, "UIPanelScrollFrameTemplate")
    v.scroll:SetPoint("TOPLEFT", 0, -48)
    v.scroll:SetPoint("BOTTOMRIGHT", -18, 34)
    UI.SkinScrollBar(v.scroll)
    v.body = CreateFrame("Frame", nil, v.scroll)
    v.body:SetSize(400, 10)
    v.scroll:SetScrollChild(v.body)
    v.scroll:SetScript("OnSizeChanged", function(_, w) v.body:SetWidth(math.max(100, w)) end)
    v.lines = {}

    -- List | Map. The map: the day's zone with your path and a pin for each thing that happened.
    v.mode = UI.Segmented(v, { { "list", "List" }, { "map", "Map" } }, 60, function(value)
        roadMode = value
        RenderEditor()
    end)
    v.mode:SetPoint("TOPRIGHT", 0, 0)
    v.mapPick = UI.MakeDropdown(UI.Button(v, "", 200, 24))
    v.mapPick:SetPoint("TOPLEFT", 0, -48)
    v.mapPick.label:SetWordWrap(false)
    -- Close up (around where you went) or the whole zone.
    v.zoom = UI.Segmented(v, { { true, "Close up" }, { false, "Whole zone" } }, 84, function(value)
        roadCloseUp = value
        RenderEditor()
    end)
    v.zoom:SetPoint("TOPRIGHT", 0, -48)
    v.mapPick:SetScript("OnClick", function(self)
        local items = {}
        for _, m in ipairs(v.maps or {}) do
            local map = m.map
            items[#items + 1] = { RPF.RoadMap.Name(map) or ("Map " .. map), function()
                roadMap = map
                RenderEditor()
            end, checked = map == v.shownMap }
        end
        UI.ShowMenu(self, items)
    end)
    v.snap = RPF.RoadMap.New(v)
    v.snap:SetPoint("TOPLEFT", 0, -80)
    RPF.RoadMap.ClickToEnlarge(v.snap, function()
        return (v.day and (Diary.LongDate(v.day.at) .. "  -  ") or "") .. (RPF.RoadMap.Name(v.shownMap) or "")
    end, function() return v.day and v.day.day end)
    v.noMap = UI.Text(v, "No map for this day yet: your path is noted as you travel outside dungeons, and "
        .. "the things on your road from now on get a pin.", 11, "muted")
    v.noMap:SetPoint("TOPLEFT", 0, -52)
    v.noMap:SetPoint("RIGHT", v, "RIGHT", 0, 0)
    v.noMap:SetJustifyH("LEFT")

    -- Write about the day: a new entry on that day.
    v.write = UI.Button(v, "Write about this day", 160, 24, "primary")
    v.write:SetPoint("BOTTOMRIGHT", 0, 0)
    v.addEvent = UI.Button(v, "+ Add an event", 120, 24)
    v.addEvent:SetPoint("BOTTOMLEFT", 0, 0)
    v.addEvent:SetScript("OnClick", function() if v.day and RPF.RoadEditor then RPF.RoadEditor.Open(nil, v.day.day) end end)
    UI.Tooltip(v.addEvent, "An event of your own", "Write something that happened that day, and put it on the map if you like.")
    v.book = UI.Button(v, "Open as a book", 130, 24)
    v.book:SetPoint("RIGHT", v.write, "LEFT", -8, 0)
    v.book:SetScript("OnClick", function() if v.day and RPF.Book then RPF.Book.Open(v.day.day) end end)
    v.write:SetScript("OnClick", function()
        local day = v.day
        if not day then return end
        local id = Diary.Write()
        if id and Diary.DayKey(time()) ~= day.day then Diary.Set(id, "when", day.at) end
    end)
    v:Hide()
end

local function LayoutChips(entry)
    local e = page.editor
    local x = 0
    local people = entry.people or {}
    for i, chip in ipairs(e.chips) do
        local name = people[i]
        chip.person = name
        chip:SetShown(name ~= nil)
        if name then
            chip.label:SetText(Plain(Shown(name)))
            local width = math.min(150, math.ceil(chip.label:GetStringWidth()) + 20)
            chip:SetWidth(width)
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", e, "TOPLEFT", x, -104)
            x = x + width + 4
        end
    end
    e.addPerson:ClearAllPoints()
    e.addPerson:SetPoint("TOPLEFT", e, "TOPLEFT", x, -104)
    e.addPerson:SetShown(#people < CHIPS)
    e.yourself:ClearAllPoints()
    e.yourself:SetPoint("LEFT", e.addPerson, "RIGHT", 10, 0)
    e.yourself:SetShown(#people == 0)
end

local function RenderMap(v, day)
    local trail = RPF.Road.Trail(day.day)
    v.maps = RPF.RoadMap.MapsOf(trail, day.events)
    local map = nil
    for _, m in ipairs(v.maps) do if m.map == roadMap then map = roadMap end end
    map = map or (v.maps[1] and v.maps[1].map)
    v.shownMap = map
    v.noMap:SetShown(map == nil)
    v.mapPick:SetShown(map ~= nil)
    v.snap:SetShown(map ~= nil)
    v.zoom:SetShown(map ~= nil)
    if not map then return end
    v.zoom:SetValue(roadCloseUp)
    v.mapPick.label:SetText((RPF.RoadMap.Name(map) or ("Map " .. map)) .. (#v.maps > 1 and ("  (" .. #v.maps .. " maps)") or ""))
    v.mapPick:SetEnabled(#v.maps > 1)
    v.mapPick.chevron:SetShown(#v.maps > 1)
    local width = math.max(200, v:GetWidth())
    local height = math.max(150, v:GetHeight() - 80 - 34)
    v.snap:Draw(map, trail, day.events, width, height, roadCloseUp)
end

local function RenderRoad(key)
    local v = page.roadView
    local day = RPF.Road and RPF.Road.Day(key)
    v:SetShown(day ~= nil)
    if not day then return end
    v.day = day
    v.date:SetText(Diary.LongDate(day.at))
    v.mode:SetValue(roadMode)
    v.scroll:SetShown(roadMode == "list")
    if roadMode == "map" then
        RenderMap(v, day)
    else
        v.mapPick:Hide()
        v.zoom:Hide()
        v.snap:Hide()
        v.noMap:Hide()
    end
    -- The list: where you stayed, who you were with, then everything that happened.
    local y, n = 0, 0
    local width = math.max(100, (v.scroll:GetWidth() or 400) - 50)
    local function Add(left, text, heading, event)
        n = n + 1
        local line = v.lines[n]
        if not line then
            line = { time = UI.Text(v.body, "", 10, "muted"), text = UI.Text(v.body, "", 12, "text") }
            line.text:SetJustifyH("LEFT")
            -- Click an event to change or remove it.
            line.button = CreateFrame("Button", nil, v.body)
            line.button:SetPoint("TOPLEFT", line.time, "TOPLEFT", 0, 2)
            line.button:SetPoint("BOTTOMRIGHT", line.text, "BOTTOMRIGHT", 0, -2)
            line.button:SetScript("OnEnter", function(self)
                if not self.event then return end
                UI.SetTextColor(line.text, "accent")
                GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
                GameTooltip:AddLine("Click to change or remove it.", 1, 1, 1)
                GameTooltip:Show()
            end)
            line.button:SetScript("OnLeave", function(self)
                if self.event then UI.SetTextColor(line.text, "text") end
                GameTooltip:Hide()
            end)
            line.button:SetScript("OnClick", function(self)
                if self.event and RPF.RoadEditor then RPF.RoadEditor.Open(self.event, self.day) end
            end)
            v.lines[n] = line
        end
        line.button.event, line.button.day = event, event and v.day and v.day.day or nil
        line.button:SetShown(event ~= nil)
        line.time:SetText(left or "")
        line.time:ClearAllPoints()
        line.time:SetPoint("TOPLEFT", 0, -y - 1)
        line.text:SetText(text)
        line.text:ClearAllPoints()
        if heading then
            line.text:SetPoint("TOPLEFT", 0, -y)
            line.text:SetWidth(width + 44)
            UI.SetTextColor(line.text, "muted")
            line.text:SetFont(UI.FONT, 10, "")
        else
            line.text:SetPoint("TOPLEFT", 44, -y)
            line.text:SetWidth(width)
            UI.SetTextColor(line.text, "text")
            line.text:SetFont(UI.FONT, 12, "")
        end
        line.time:Show()
        line.text:Show()
        y = y + math.max(16, line.text:GetStringHeight()) + (heading and 6 or 8)
    end
    local Road = RPF.Road
    local function Who(list, most)
        local names = {}
        for i = 1, math.min(#list, most) do names[i] = Road.Names({ list[i].name }) end
        return table.concat(names, ", ") .. (#list > most and (" and " .. (#list - most) .. " more") or "")
    end
    local stays = Road.Stays(day.day)
    if #stays > 0 then
        Add(nil, "WHERE YOU STAYED", true)
        for _, stay in ipairs(stays) do
            local place = stay.place .. (stay.zone ~= stay.place and (", " .. stay.zone) or "")
            Add(date("%H:%M", stay.t), place .. "  " .. UI.ColorCode("muted") .. Road.Duration(stay.seconds) .. "|r"
                .. (#stay.with > 0 and ("\n" .. UI.ColorCode("muted") .. "with " .. Who(stay.with, 4) .. "|r") or ""))
        end
        y = y + 6
    end
    local together = Road.Together(day.day)
    if #together > 0 then
        Add(nil, "TOGETHER", true)
        for _, item in ipairs(together) do
            Add(nil, Road.Names({ item.name }) .. "  " .. UI.ColorCode("muted") .. Road.Duration(item.seconds) .. "|r")
        end
        y = y + 6
    end
    if #stays > 0 or #together > 0 then Add(nil, "WHAT HAPPENED", true) end
    local lastWhere
    for _, event in ipairs(day.events) do
        -- Where it happened, when that changes.
        local where = event.where ~= lastWhere and event.where or nil
        lastWhere = event.where
        Add(date("%H:%M", event.at or 0),
            Road.Line(event) .. (where and ("  " .. UI.ColorCode("muted") .. "- " .. where .. "|r") or ""), nil, event)
    end
    for i = n + 1, #v.lines do
        v.lines[i].time:Hide()
        v.lines[i].text:Hide()
        v.lines[i].button:Hide()
    end
    v.body:SetHeight(y + 10)
end

RenderEditor = function()
    local e, entry = page.editor, Selected()
    local roadKey = type(selected) == "string" and selected:match("^road:(.+)$")
    e:SetShown(entry ~= nil)
    if roadKey then RenderRoad(roadKey) else page.roadView:Hide() end
    if not entry then return end
    e.date:SetText(Diary.LongDate(entry.when or time()))
    e.forward:SetEnabled((entry.when or 0) + DAY <= time())
    e.kind:SetValue(entry.ic and true or false)
    if not e.title.box:HasFocus() then e.title:SetValue(entry.title) end
    if not e.where.box:HasFocus() then e.where:SetValue(entry.where) end
    if not e.text.edit:HasFocus() then e.text:SetValue(entry.text) end
    LayoutChips(entry)
    e.stamp:SetText("Written " .. date("%d %b %Y, %H:%M", entry.created or 0)
        .. ((entry.updated or 0) - (entry.created or 0) > 60 and ("   Changed " .. Journal.Ago(entry.updated)) or ""))
end

UI.RegisterPage({
    key = "diary",
    title = "Diary",
    section = "Journal",
    sectionOrder = 3,
    order = 5,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Diary", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New entry", 100, 24, "primary")
        new:SetPoint("TOPLEFT", 200, -24)
        new:SetScript("OnClick", function() Diary.Write() end)
        local bookButton = UI.Button(frame, "Book", 64, 24)
        bookButton:SetPoint("LEFT", new, "RIGHT", 8, 0)
        bookButton:SetScript("OnClick", function() if RPF.Book then RPF.Book.Open() end end)
        UI.Tooltip(bookButton, "Your road as a book", "Each day written out in your character's voice, with a "
            .. "snapshot of the map for every place you stayed. /rpf book")

        -- Filters over the list: search, IC / OOC, and who it's about.
        page.search = UI.EditBox(frame, 272, 24)
        page.search:SetPoint("TOPLEFT", 28, -64)
        local hint = UI.Text(page.search, "Search your Diary...", 11, "muted")
        hint:SetPoint("LEFT", 8, 0)
        page.search:SetScript("OnTextChanged", function(self)
            hint:SetShown(self:GetText() == "")
            filter.search = self:GetText()
            listPage = 1
            RenderList()
        end)
        page.kind = UI.Segmented(frame, { { "all", "All" }, { "ic", "IC" }, { "ooc", "OOC" }, { "road", "Road" } }, 44, function(value)
            filter.kind = value ~= "all" and value or nil
            listPage = 1
            RenderList()
        end)
        page.kind:SetPoint("TOPLEFT", 28, -94)
        page.person = UI.Button(frame, "Anyone", 72, 26)
        page.person:SetPoint("TOPLEFT", 28 + 4 * 44 + 18 + 6, -94)
        page.person.label:SetWordWrap(false)
        page.person.label:SetWidth(64)
        page.person:SetScript("OnClick", function(self) FilterMenu(self) end)
        UI.Tooltip(page.person, "Who it's about", "Show only the entries about one person.")

        -- Keep your road (on by default).
        page.road = UI.Toggle(frame, "Keep my road", nil, function() return RPF.Road and RPF.Road.On() end,
            function(on) RPF.db.settings.journalRoad = on end)
        page.road:SetPoint("TOPRIGHT", -28, -26)
        page.road:SetWidth(130)
        page.road:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("Your road: RP Forge writes down quests you take on, finish or lay aside, new "
                .. "places, dungeons, levels, falls and rare finds, a row for each day in your Diary.", 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        page.road:HookScript("OnLeave", function() GameTooltip:Hide() end)

        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 28, -128 - (i - 1) * (ROW_HEIGHT + 2))
            UI.Backdrop(row, "panel", "border")
            row.date = UI.Text(row, "", 11, "accent")
            row.date:SetPoint("TOPLEFT", 8, -6)
            row.date:SetWidth(46)
            row.title = UI.Text(row, "", 12, "text")
            row.title:SetPoint("TOPLEFT", 58, -6)
            row.title:SetPoint("RIGHT", -8, 0)
            row.title:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", 58, -23)
            row.sub:SetPoint("RIGHT", -8, 0)
            row.sub:SetWordWrap(false)
            row:SetScript("OnClick", function(self) if self.id then Select(self.id) end end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -134)
        page.empty:SetWidth(272)
        page.prev = UI.Button(frame, "<", 36, 24)
        page.prev:SetPoint("BOTTOMLEFT", 28, 16)
        page.prev:SetScript("OnClick", function() listPage = listPage - 1; RenderList() end)
        page.next = UI.Button(frame, ">", 36, 24)
        page.next:SetPoint("LEFT", page.prev, "RIGHT", 6, 0)
        page.next:SetScript("OnClick", function() listPage = listPage + 1; RenderList() end)

        BuildEditor(frame)
        BuildRoadView(frame)
    end,
    onShow = function()
        page.road:Refresh()
        if not Selected() and not (type(selected) == "string" and selected:match("^road:")) then
            local first = Diary.List(filter)[1]
            selected = first and first.id
        end
        RenderList()
        RenderEditor()
    end,
})

-- Open the Diary on a new entry (about someone, optionally), ready to type.
function Diary.Write(about)
    if selected and Diary.IsBlank(selected) then
        local blank = selected
        selected = nil
        Diary.Delete(blank)
    end
    local id = Diary.New(about)
    selected = id
    -- Show everything, so the new entry is in the list.
    filter.kind, filter.person, filter.search = nil, nil, ""
    listPage = 1
    if page then page.search:SetText("") end
    if page and page:IsVisible() then
        RenderList()
        RenderEditor()
    else
        UI.OpenWindow("diary")
    end
    if page then page.editor.title.box:SetFocus() end
    return id
end

-- Open the Diary showing only the entries about someone.
function Diary.OpenFor(name)
    filter.person = name
    listPage = 1
    local first = Diary.All(filter)[1]
    selected = first and first.id
    UI.OpenWindow("diary")
end

RPF.Listen("ROAD_CHANGED", function()
    if page and page:IsVisible() then
        RenderList()
        RenderEditor()
    end
end)

RPF.Listen("DIARY_CHANGED", function()
    if page and page:IsVisible() then
        RenderList()
        RenderEditor()
    end
end)

RPF.AddCommand("diary", "Write a new Diary entry", function() Diary.Write() end)
