-- RP Forge: the Diary (Journal part 4, 0.4).
--
-- Your own journal, by day: entries you write, each in character or out of character, with the date and
-- place filled in for you. An entry can be about your own character or name people from your Journal;
-- a person's Journal page links to the entries about them. Later, your road (quests, places, events) is
-- written into the same days automatically.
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
    local all = Diary.All(filter)
    local pages = math.max(1, math.ceil(#all / ROWS))
    listPage = math.max(1, math.min(pages, listPage))
    for i, row in ipairs(page.rows) do
        local item = all[(listPage - 1) * ROWS + i]
        row.id = item and item.id
        row:SetShown(item ~= nil)
        if item then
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
    local total = #Diary.All()
    page.empty:SetShown(#all == 0)
    page.empty:SetText(total == 0 and ("Nothing written yet.\n\nClick + New entry to write about your day: what "
        .. "your character did, who they met, what they thought of it.") or "No entries match.")
    page.kind:SetValue(filter.kind or "all")
    page.person.label:SetText(filter.person and ("About " .. Plain(Shown(filter.person))) or "About anyone")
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
                local first = Diary.All(filter)[1]
                Select(first and first.id)
            end },
            { "Keep it", nil },
        })
    end)
    e.stamp = UI.Text(e, "", 10, "muted")
    e.stamp:SetPoint("BOTTOMLEFT", 0, 6)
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

RenderEditor = function()
    local e, entry = page.editor, Selected()
    e:SetShown(entry ~= nil)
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
        page.kind = UI.Segmented(frame, { { "all", "All" }, { "ic", "IC" }, { "ooc", "OOC" } }, 44, function(value)
            filter.kind = value ~= "all" and value or nil
            listPage = 1
            RenderList()
        end)
        page.kind:SetPoint("TOPLEFT", 28, -94)
        page.person = UI.Button(frame, "About anyone", 132, 26)
        page.person:SetPoint("TOPLEFT", 28 + 3 * 44 + 12 + 8, -94)
        page.person.label:SetWordWrap(false)
        page.person.label:SetWidth(120)
        page.person:SetScript("OnClick", function(self) FilterMenu(self) end)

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
    end,
    onShow = function()
        if not Selected() then
            local first = Diary.All(filter)[1]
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
end

-- Open the Diary showing only the entries about someone.
function Diary.OpenFor(name)
    filter.person = name
    listPage = 1
    local first = Diary.All(filter)[1]
    selected = first and first.id
    UI.OpenWindow("diary")
end

RPF.Listen("DIARY_CHANGED", function()
    if page and page:IsVisible() then
        RenderList()
        RenderEditor()
    end
end)

RPF.AddCommand("diary", "Write a new Diary entry", function() Diary.Write() end)
