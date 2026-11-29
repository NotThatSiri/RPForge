-- RP Forge: the relationship manager (Journal part 3, 0.4).
--
-- Your character and a counterpart: someone in your Journal, or any name you type (an NPC, someone you
-- only know from a story). For each relationship:
--   type        how your character sees it (the Journal's in-character list: Friend, Rival, Foe...)
--   familial    family or not (changes the role suggestions)
--   mine/theirs what each is to the other, the words between the two names, typed freely:
--               "Kiri [is the mentor of] Bram", "Bram [is sworn to] Kiri"
--   shownMine   the opinion your character shows of them, -5 to +5 (shownTheirs: theirs of you)
-- and, with Advanced:
--   realMine / realTheirs              the opinion each really holds
--   importanceMine / importanceTheirs  how much it matters to each (1 Minor ... 4 Vital)
--   honestyMine / honestyTheirs        how honest each is in it (1 Open ... 4 Deceptive)
--   story       its story so far, in your own words
--
-- Kept per character in RPF.char.journal.relationships[id]. Nothing is shared.
local _, RPF = ...
local UI = RPF.UI
local Sharing = RPF.Sharing
local Journal = RPF.Journal

local Rel = {}
RPF.Relationships = Rel

Rel.OPINIONS = {
    [-5] = "Hatred", [-4] = "Loathing", [-3] = "Hostile", [-2] = "Dislike", [-1] = "Wary", [0] = "Neutral",
    [1] = "Cordial", [2] = "Fond", [3] = "Warm", [4] = "Devoted", [5] = "Adoring",
}
Rel.IMPORTANCE = { { 1, "Minor" }, { 2, "Moderate" }, { 3, "Important" }, { 4, "Vital" } }
Rel.HONESTY = { { 1, "Open" }, { 2, "Mostly honest" }, { 3, "Guarded" }, { 4, "Deceptive" } }

-- Role suggestions: { role, the role it pairs with }.
Rel.ROLES = {
    { "friend", "friend" }, { "ally", "ally" }, { "comrade", "comrade" }, { "partner", "partner" },
    { "lover", "lover" }, { "rival", "rival" }, { "sworn enemy", "sworn enemy" }, { "mentor", "student" },
    { "student", "mentor" }, { "master", "apprentice" }, { "apprentice", "master" }, { "captain", "soldier" },
    { "soldier", "captain" }, { "employer", "employee" }, { "employee", "employer" }, { "liege", "vassal" },
    { "vassal", "liege" }, { "guardian", "ward" }, { "ward", "guardian" }, { "patron", "protege" },
    { "protege", "patron" }, { "creditor", "debtor" }, { "debtor", "creditor" },
}
Rel.FAMILY_ROLES = {
    { "father", "child" }, { "mother", "child" }, { "parent", "child" }, { "son", "parent" },
    { "daughter", "parent" }, { "child", "parent" }, { "brother", "sibling" }, { "sister", "sibling" },
    { "sibling", "sibling" }, { "twin", "twin" }, { "husband", "spouse" }, { "wife", "spouse" },
    { "spouse", "spouse" }, { "betrothed", "betrothed" }, { "uncle", "nephew or niece" },
    { "aunt", "nephew or niece" }, { "nephew", "uncle or aunt" }, { "niece", "uncle or aunt" },
    { "cousin", "cousin" }, { "grandparent", "grandchild" }, { "grandchild", "grandparent" },
}

-- The words between the names for a suggested role: "is the mentor of".
local function Phrase(role) return "is the " .. role .. " of" end
Rel.Phrase = Phrase

local function Store()
    if not RPF.char then return nil end
    RPF.char.journal = RPF.char.journal or {}
    local store = RPF.char.journal.relationships or {}
    RPF.char.journal.relationships = store
    -- 0.4.4 kept only the role ("mentor"); now it's the whole phrase between the names.
    for _, rel in pairs(store) do
        if not rel.phrased then
            for _, key in ipairs({ "mine", "theirs" }) do
                if type(rel[key]) == "string" then rel[key] = Phrase(rel[key]) end
            end
            rel.phrased = true
        end
    end
    return store
end

local function Trim(text)
    return type(text) == "string" and strtrim(text) or ""
end

-- Data -------------------------------------------------------------------------------------------------

function Rel.Get(id)
    local store = Store()
    return store and id and store[id] or nil
end

-- Every relationship, most recently changed first: a list of { id, rel }.
function Rel.All()
    local store, list = Store(), {}
    if not store then return list end
    for id, rel in pairs(store) do list[#list + 1] = { id = id, rel = rel } end
    table.sort(list, function(a, b)
        if (a.rel.updated or 0) ~= (b.rel.updated or 0) then return (a.rel.updated or 0) > (b.rel.updated or 0) end
        return a.id < b.id
    end)
    return list
end

-- The relationship with someone (by their name as typed or as the Journal knows them), or nil.
function Rel.For(name)
    name = Trim(name)
    if name == "" then return nil end
    for _, item in ipairs(Rel.All()) do
        if item.rel.counterpart == name then return item.id, item.rel end
    end
    return nil
end

local function NewId(store)
    local n = 1
    while store["r" .. n] do n = n + 1 end
    return "r" .. n
end

-- A new relationship with counterpart (optional). Someone in your Journal starts with how your character
-- knows them there.
function Rel.New(counterpart)
    local store = Store()
    if not store then return nil end
    counterpart = Trim(counterpart)
    local id = NewId(store)
    local entry = counterpart ~= "" and Journal.Get(counterpart)
    store[id] = {
        counterpart = counterpart ~= "" and counterpart or nil,
        type = entry and entry.ic or nil,
        shownMine = 0, shownTheirs = 0, phrased = true,
        created = time(), updated = time(),
    }
    RPF.Send("RELATIONSHIPS_CHANGED", id)
    return id, store[id]
end

function Rel.Delete(id)
    local store = Store()
    if not store or not store[id] then return end
    store[id] = nil
    RPF.Send("RELATIONSHIPS_CHANGED", id)
end

-- Change one thing. quiet: don't redraw (while typing). The type of a relationship with someone in your
-- Journal is also how your character knows them there, so the two stay the same.
function Rel.Set(id, key, value, quiet)
    local rel = Rel.Get(id)
    if not rel then return end
    if type(value) == "string" then
        value = value:sub(1, 4000)
        if strtrim(value) == "" then value = nil end
    end
    if key == "counterpart" and value then value = strtrim(value) end
    rel[key] = value
    rel.updated = time()
    if key == "type" and rel.counterpart and Journal.Has(rel.counterpart) then
        Journal.Set(rel.counterpart, "ic", value)
    end
    if not quiet then RPF.Send("RELATIONSHIPS_CHANGED", id) end
end

-- Someone in your Journal changed how your character knows them: the relationship follows.
RPF.Listen("JOURNAL_CHANGED", function(name)
    local entry = Journal.Get(name)
    local id, rel = Rel.For(name)
    if entry and rel and rel.type ~= entry.ic then
        rel.type = entry.ic
        RPF.Send("RELATIONSHIPS_CHANGED", id)
    end
end)

-- Names ------------------------------------------------------------------------------------------------

-- How a name is shown: their roleplay name if RP Forge knows it.
function Rel.Shown(name)
    if not name or name == "" then return "Someone" end
    local fields = Sharing.GetProfile(name)
    if fields and type(fields.NA) == "string" and fields.NA ~= "" then return fields.NA end
    return Ambiguate and Ambiguate(name, "none") or name
end

function Rel.MyName()
    return Rel.Shown(Sharing.MergedName("player"))
end

-- The first word, for the short role lines: "Kiri".
local function First(name)
    return (tostring(name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(%S+)")) or tostring(name)
end
Rel.First = First

-- "+3 Warm", "0 Neutral", "-2 Dislike".
function Rel.OpinionText(value)
    value = tonumber(value) or 0
    return (value > 0 and "+" or "") .. value .. " " .. (Rel.OPINIONS[value] or "")
end

local function OpinionColour(value)
    if value >= 2 then return "good" elseif value <= -2 then return "bad" end
    return "muted"
end
Rel.OpinionColour = OpinionColour

-- A line about shown and real opinions that differ: "Shows +3 Warm, really feels -2 Dislike."
function Rel.MaskText(shown, real)
    if real == nil or shown == nil or math.abs(real - shown) < 2 then return nil end
    return "Shows " .. Rel.OpinionText(shown) .. ", really feels " .. Rel.OpinionText(real) .. "."
end

-- Widgets ----------------------------------------------------------------------------------------------

-- Eleven cells from -5 to +5; click one to set it. row:SetValue(v), onPick(v).
local CELL, GAP = 18, 3
local function OpinionRow(parent, onPick)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(11 * (CELL + GAP) - GAP + 100, CELL)
    row.cells = {}
    for i = -5, 5 do
        local cell = CreateFrame("Button", nil, row, UI.BACKDROP_TEMPLATE)
        cell:SetSize(CELL, CELL)
        cell:SetPoint("LEFT", (i + 5) * (CELL + GAP), 0)
        cell.value = i
        cell.fill = cell:CreateTexture(nil, "ARTWORK")
        cell.fill:SetTexture(UI.WHITE)
        cell.fill:SetPoint("TOPLEFT", 3, -3)
        cell.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        cell:SetScript("OnClick", function(self)
            row:SetValue(self.value)
            if onPick then RPF.SafeCall("opinion", onPick, self.value) end
        end)
        cell:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(Rel.OpinionText(self.value), 1, 1, 1)
            GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.cells[#row.cells + 1] = cell
    end
    row.label = UI.Text(row, "", 11, "text")
    row.label:SetPoint("LEFT", 11 * (CELL + GAP) + 6, 0)
    function row:SetValue(value)
        value = tonumber(value) or 0
        self.value = value
        for _, cell in ipairs(self.cells) do
            local v = cell.value
            -- Filled from the middle out to the value; the middle cell always shows.
            local lit = (v == 0) or (value > 0 and v > 0 and v <= value) or (value < 0 and v < 0 and v >= value)
            local c = UI.Color(v > 0 and "good" or v < 0 and "bad" or "muted")
            cell.fill:SetVertexColor(c[1], c[2], c[3], lit and 1 or 0.18)
            UI.Backdrop(cell, "panelAlt", v == value and "accent" or "border")
        end
        self.label:SetText(Rel.OpinionText(value))
        UI.SetTextColor(self.label, OpinionColour(value))
    end
    row:SetValue(0)
    return row
end
Rel.OpinionRow = OpinionRow

-- A button that opens a menu of choices; shows the chosen one's label.
local function Picker(parent, width, choices, onPick, emptyText)
    local b = UI.Button(parent, "", width, 24)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 8, 0)
    b.label:SetPoint("RIGHT", -20, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    local arrow = UI.Text(b, "v", 10, "muted", "CENTER")
    arrow:SetPoint("RIGHT", -8, 0)
    function b:SetValue(value)
        self.value = value
        local label, colour
        for _, c in ipairs(type(choices) == "function" and choices() or choices) do
            if c[1] == value then label, colour = c[2], c[3] end
        end
        self.label:SetText(label and (UI.ColorCode(colour or "text") .. label .. "|r") or (UI.ColorCode("muted") .. (emptyText or "Not set") .. "|r"))
    end
    b:SetScript("OnClick", function(self)
        local items = { { emptyText or "Not set", function() self:SetValue(nil); onPick(nil) end, checked = self.value == nil }, "-" }
        for _, c in ipairs(type(choices) == "function" and choices() or choices) do
            local value = c[1]
            items[#items + 1] = { c[2], function() self:SetValue(value); onPick(value) end, checked = self.value == value }
        end
        UI.ShowMenu(self, items)
    end)
    return b
end

-- A text box with a "v" button listing suggestions.
local function SuggestBox(parent, width, suggestions, onChange, onSuggest)
    local box = UI.EditBox(parent, width, 24)
    box:SetMaxLetters(80)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then RPF.SafeCall("text", onChange, self:GetText()) end
    end)
    box.more = UI.Button(parent, "v", 24, 24)
    box.more:SetPoint("LEFT", box, "RIGHT", 2, 0)
    box.more:SetScript("OnClick", function(self)
        local items = {}
        for _, s in ipairs(suggestions()) do
            local text, extra = s[1], s[2]
            items[#items + 1] = { s.label or text, function()
                box:SetText(text)
                box:SetCursorPosition(0)
                RPF.SafeCall("suggest", onSuggest or onChange, text, extra)
            end }
        end
        if #items == 0 then items[1] = { "No suggestions", nil, disabled = true } end
        UI.ShowMenu(self, items)
    end)
    return box
end

-- The page -----------------------------------------------------------------------------------------------

local ROWS = 11
local ROW_HEIGHT = 40
local page          -- the built page
local selected      -- the id being edited
local listPage = 1

local function Selected() return selected and Rel.Get(selected) end

local function RowSub(rel)
    local parts = {}
    local typeLabel, colour = Journal.RelationLabel(Journal.IC_RELATIONS, rel.type)
    if typeLabel then parts[#parts + 1] = UI.ColorCode(colour) .. typeLabel .. "|r" end
    parts[#parts + 1] = UI.ColorCode(OpinionColour(rel.shownMine or 0)) .. Rel.OpinionText(rel.shownMine or 0) .. "|r"
    return table.concat(parts, "  -  ")
end

local RenderEditor

local function RenderList()
    local all = Rel.All()
    local pages = math.max(1, math.ceil(#all / ROWS))
    listPage = math.max(1, math.min(pages, listPage))
    for i, row in ipairs(page.rows) do
        local item = all[(listPage - 1) * ROWS + i]
        row.id = item and item.id
        row:SetShown(item ~= nil)
        if item then
            row.name:SetText(item.rel.counterpart and Rel.Shown(item.rel.counterpart) or (UI.ColorCode("muted") .. "No one yet|r"))
            row.sub:SetText(RowSub(item.rel))
            UI.Backdrop(row, item.id == selected and "selected" or "panel", item.id == selected and "accent" or "border")
        end
    end
    page.prev:SetShown(pages > 1)
    page.next:SetShown(pages > 1)
    page.prev:SetEnabled(listPage > 1)
    page.next:SetEnabled(listPage < pages)
    page.empty:SetShown(#all == 0)
end

local function Select(id)
    selected = id
    RenderList()
    RenderEditor()
end
Rel.Select = Select

-- Open the page on someone's relationship, making one if there is none yet.
function Rel.OpenFor(name)
    local id = Rel.For(name)
    if not id then id = Rel.New(name) end
    selected = id
    UI.OpenWindow("relationships")
end

local function JournalSuggestions()
    local list = {}
    for _, item in ipairs(Journal.People()) do
        if not Rel.For(item.name) or item.name == (Selected() or {}).counterpart then
            list[#list + 1] = { item.name, label = Rel.Shown(item.name) .. (Rel.Shown(item.name) ~= item.name and (UI.ColorCode("muted") .. "  " .. item.name .. "|r") or "") }
        end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

local function RoleSuggestions()
    local rel = Selected()
    local list = {}
    for _, pair in ipairs(rel and rel.familial and Rel.FAMILY_ROLES or Rel.ROLES) do
        list[#list + 1] = { Phrase(pair[1]), Phrase(pair[2]) }
    end
    return list
end

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 270, -24)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e

    local function Label(text, y)
        local l = UI.Text(e, text, 10, "muted")
        l:SetPoint("TOPLEFT", 0, y)
        return l
    end

    -- Who.
    Label("COUNTERPART: SOMEONE IN YOUR JOURNAL, OR ANY NAME (AN NPC, TOO)", 0)
    e.counterpart = SuggestBox(e, 230, JournalSuggestions, function(text)
        Rel.Set(selected, "counterpart", text, true)
        e.RefreshNames()
        RenderList()
    end, function(text)
        Rel.Set(selected, "counterpart", text)
        local entry = Journal.Get(text)
        if entry and entry.ic then Rel.Set(selected, "type", entry.ic) end
    end)
    e.counterpart:SetPoint("TOPLEFT", 0, -16)
    e.counterpart:SetScript("OnEditFocusLost", function(self)
        UI.Backdrop(self, "panelAlt", "border")
        RPF.Send("RELATIONSHIPS_CHANGED", selected)
    end)
    e.linked = UI.Text(e, "", 10, "muted")
    e.linked:SetPoint("LEFT", e.counterpart.more, "RIGHT", 10, 0)
    e.delete = UI.Button(e, "Delete", 80, 24)
    e.delete:SetPoint("TOPRIGHT", 0, -16)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        UI.ShowMenu(self, {
            { "Delete this relationship", function()
                Rel.Delete(id)
                local first = Rel.All()[1]
                Select(first and first.id)
            end },
            { "Keep it", nil },
        })
    end)

    -- What it is.
    Label("TYPE (HOW YOUR CHARACTER SEES IT)", -52)
    e.type = Picker(e, 180, Journal.IC_RELATIONS, function(value) Rel.Set(selected, "type", value) end)
    e.type:SetPoint("TOPLEFT", 0, -68)
    e.familial = UI.Toggle(e, "Family", nil, function() local rel = Selected() return rel and rel.familial end,
        function(on) Rel.Set(selected, "familial", on or nil) end)
    e.familial:SetPoint("TOPLEFT", 200, -69)
    e.familial:SetWidth(100)

    -- Roles, both ways: "Kiri [is the mentor of] Bram". The words between the names are yours to write.
    Label("WHAT EACH IS TO THE OTHER (WRITE YOUR OWN, OR PICK ONE)", -104)
    local function RoleRow(y, key, otherKey)
        local before = UI.Text(e, "", 12, "text", "RIGHT")
        before:SetPoint("TOPLEFT", 0, y - 5)
        before:SetWidth(130)
        before:SetWordWrap(false)
        local box = SuggestBox(e, 220, RoleSuggestions, function(text) Rel.Set(selected, key, text, true); RenderList() end,
            function(text, pair)
                Rel.Set(selected, key, text, true)
                -- The other way round, if it's still empty: mentor -> student.
                local rel = Selected()
                if rel and pair and not rel[otherKey] then Rel.Set(selected, otherKey, pair, true) end
                RPF.Send("RELATIONSHIPS_CHANGED", selected)
            end)
        box:SetPoint("TOPLEFT", 138, y)
        local after = UI.Text(e, "", 12, "text")
        after:SetPoint("LEFT", box.more, "RIGHT", 8, 0)
        after:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        after:SetWordWrap(false)
        return before, box, after
    end
    e.mineBefore, e.mine, e.mineAfter = RoleRow(-120, "mine", "theirs")
    e.theirsBefore, e.theirs, e.theirsAfter = RoleRow(-150, "theirs", "mine")

    -- Opinions they show.
    Label("THE OPINION EACH SHOWS OF THE OTHER", -186)
    local function OpinionLine(y, key)
        local name = UI.Text(e, "", 12, "text", "RIGHT")
        name:SetPoint("TOPLEFT", 0, y - 2)
        name:SetWidth(130)
        name:SetWordWrap(false)
        local row = OpinionRow(e, function(value) Rel.Set(selected, key, value) end)
        row:SetPoint("TOPLEFT", 138, y)
        return name, row
    end
    e.shownMineName, e.shownMine = OpinionLine(-204, "shownMine")
    e.shownTheirsName, e.shownTheirs = OpinionLine(-230, "shownTheirs")

    -- Advanced.
    e.advanced = UI.Toggle(e, "Advanced: what they really feel, how much it matters, how honest they are", nil,
        function() local rel = Selected() return rel and rel.advanced end,
        function(on) Rel.Set(selected, "advanced", on or nil) end)
    e.advanced:SetPoint("TOPLEFT", 0, -262)
    e.advanced:SetPoint("RIGHT", e, "RIGHT", 0, 0)

    local adv = CreateFrame("Frame", nil, e)
    adv:SetPoint("TOPLEFT", 0, -292)
    adv:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    adv:SetHeight(176)
    e.adv = adv
    local function AdvLabel(text, y)
        local l = UI.Text(adv, text, 10, "muted")
        l:SetPoint("TOPLEFT", 0, y)
    end
    AdvLabel("THE OPINION EACH REALLY HOLDS", 0)
    local function RealLine(y, key)
        local name = UI.Text(adv, "", 12, "text", "RIGHT")
        name:SetPoint("TOPLEFT", 0, y - 2)
        name:SetWidth(130)
        name:SetWordWrap(false)
        local row = OpinionRow(adv, function(value) Rel.Set(selected, key, value) end)
        row:SetPoint("TOPLEFT", 138, y)
        return name, row
    end
    e.realMineName, e.realMine = RealLine(-18, "realMine")
    e.realTheirsName, e.realTheirs = RealLine(-44, "realTheirs")
    e.mask = UI.Text(adv, "", 10, "warn")
    e.mask:SetPoint("TOPLEFT", 138, -68)
    e.mask:SetPoint("RIGHT", adv, "RIGHT", 0, 0)
    e.mask:SetWordWrap(true)

    local function PairOfPickers(y, label, choices, keyMine, keyTheirs)
        AdvLabel(label, y)
        local mineName = UI.Text(adv, "", 11, "text")
        mineName:SetPoint("TOPLEFT", 0, y - 22)
        mineName:SetWidth(70)
        mineName:SetWordWrap(false)
        local mine = Picker(adv, 140, choices, function(v) Rel.Set(selected, keyMine, v) end)
        mine:SetPoint("TOPLEFT", 74, y - 16)
        local theirsName = UI.Text(adv, "", 11, "text")
        theirsName:SetPoint("TOPLEFT", 232, y - 22)
        theirsName:SetWidth(70)
        theirsName:SetWordWrap(false)
        local theirs = Picker(adv, 140, choices, function(v) Rel.Set(selected, keyTheirs, v) end)
        theirs:SetPoint("TOPLEFT", 306, y - 16)
        return mineName, mine, theirsName, theirs
    end
    e.impMineName, e.impMine, e.impTheirsName, e.impTheirs =
        PairOfPickers(-92, "HOW MUCH IT MATTERS TO EACH", Rel.IMPORTANCE, "importanceMine", "importanceTheirs")
    e.honMineName, e.honMine, e.honTheirsName, e.honTheirs =
        PairOfPickers(-136, "HOW HONEST EACH IS IN IT", Rel.HONESTY, "honestyMine", "honestyTheirs")

    e.story = UI.TextArea(e, "ITS STORY SO FAR", 80, 4000, function(text) Rel.Set(selected, "story", text, true) end)
    e.story:SetPoint("BOTTOMRIGHT", 0, 0)

    -- The names in the role and opinion lines.
    function e.RefreshNames()
        local rel = Selected()
        local me, them = First(Rel.MyName()), First(rel and rel.counterpart and Rel.Shown(rel.counterpart) or "Them")
        e.mineBefore:SetText(me)
        e.mineAfter:SetText(them)
        e.theirsBefore:SetText(them)
        e.theirsAfter:SetText(me)
        e.shownMineName:SetText(me .. " of " .. them)
        e.shownTheirsName:SetText(them .. " of " .. me)
        e.realMineName:SetText(me .. " of " .. them)
        e.realTheirsName:SetText(them .. " of " .. me)
        e.impMineName:SetText("To " .. me)
        e.impTheirsName:SetText("To " .. them)
        e.honMineName:SetText(me)
        e.honTheirsName:SetText(them)
        local linked = rel and rel.counterpart and Journal.Has(rel.counterpart)
        e.linked:SetText(rel and rel.counterpart and (linked and "In your Journal" or "Not in your Journal") or "")
    end
end

RenderEditor = function()
    local e, rel = page.editor, Selected()
    e:SetShown(rel ~= nil)
    if not rel then return end
    local function Fill(box, value)
        if not box:HasFocus() then
            box:SetText(value or "")
            box:SetCursorPosition(0)
        end
    end
    Fill(e.counterpart, rel.counterpart)
    e.type:SetValue(rel.type)
    e.familial:Refresh()
    Fill(e.mine, rel.mine)
    Fill(e.theirs, rel.theirs)
    e.shownMine:SetValue(rel.shownMine or 0)
    e.shownTheirs:SetValue(rel.shownTheirs or 0)
    e.advanced:Refresh()
    e.adv:SetShown(rel.advanced == true)
    -- Real opinions start where the shown ones are.
    e.realMine:SetValue(rel.realMine or rel.shownMine or 0)
    e.realTheirs:SetValue(rel.realTheirs or rel.shownTheirs or 0)
    local masks = {}
    local me, them = First(Rel.MyName()), First(rel.counterpart and Rel.Shown(rel.counterpart) or "Them")
    local m1 = Rel.MaskText(rel.shownMine or 0, rel.realMine)
    if m1 then masks[#masks + 1] = me .. ": " .. m1 end
    local m2 = Rel.MaskText(rel.shownTheirs or 0, rel.realTheirs)
    if m2 then masks[#masks + 1] = them .. ": " .. m2 end
    e.mask:SetText(table.concat(masks, "  "))
    e.impMine:SetValue(rel.importanceMine)
    e.impTheirs:SetValue(rel.importanceTheirs)
    e.honMine:SetValue(rel.honestyMine)
    e.honTheirs:SetValue(rel.honestyTheirs)
    -- The story fills what's left below.
    e.story:ClearAllPoints()
    e.story:SetPoint("TOPLEFT", 0, rel.advanced and -476 or -292)
    e.story:SetPoint("BOTTOMRIGHT", 0, 0)
    if not e.story.edit:HasFocus() then e.story:SetValue(rel.story) end
    e.RefreshNames()
end

UI.RegisterPage({
    key = "relationships",
    title = "Relationships",
    section = "Journal",
    sectionOrder = 3,
    order = 20,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Relationships", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New", 70, 24, "primary")
        new:SetPoint("TOPLEFT", 28 + 242 - 70 - 14, -24)
        new:SetScript("OnClick", function()
            local id = Rel.New()
            Select(id)
            page.editor.counterpart:SetFocus()
        end)
        UI.Tooltip(new, "A new relationship", "With someone in your Journal, or anyone: type their name.")

        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(228, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 28, -60 - (i - 1) * (ROW_HEIGHT + 4))
            UI.Backdrop(row, "panel", "border")
            row.name = UI.Text(row, "", 12, "text")
            row.name:SetPoint("TOPLEFT", 8, -6)
            row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row.sub:SetPoint("RIGHT", -8, 0)
            row.sub:SetWordWrap(false)
            row:SetScript("OnClick", function(self) if self.id then Select(self.id) end end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "No relationships yet.\n\nClick + New, or open someone's Journal page and "
            .. "click Relationship.", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -66)
        page.empty:SetWidth(228)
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
            local first = Rel.All()[1]
            selected = first and first.id
        end
        RenderList()
        RenderEditor()
    end,
})

RPF.Listen("RELATIONSHIPS_CHANGED", function()
    if page and page:IsVisible() then
        RenderList()
        RenderEditor()
    end
end)
