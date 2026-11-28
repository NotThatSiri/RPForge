-- RP Forge: the accent editor ("Make your own" on the Voice tab).
--
-- One of your own accents is a name and a list of changes. Each change has a strength (the lowest one
-- that uses it), a kind (a word or phrase, a word ending or a word beginning), what you write and what it
-- becomes. "Try it" at the bottom shows the result as you edit. Everything is saved as you type.
local _, RPF = ...
local UI = RPF.UI
local Accents = RPF.Accents

local MARGIN = 28
local ROW_HEIGHT = 30
local KINDS = {
    { nil, "Word or phrase" },
    { "end", "Word ending" },
    { "start", "Word beginning" },
}
local LAD_LASS = { friend = true, mate = true, buddy = true, pal = true }
local TRY_SAMPLE = "Hello, friend! I don't think you're going to like this, but my little brother is coming with us."

local page
local editing -- key of the accent being edited

local function Accent() return Accents.Get(editing) end

local function KindName(where)
    for _, kind in ipairs(KINDS) do
        if kind[1] == where then return kind[2] end
    end
    return KINDS[1][2]
end

local function Changed()
    Accents.Changed(editing)
    if page and page.UpdateTry then page.UpdateTry() end
end

-- Rows ---------------------------------------------------------------------------------------------

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row.strength = UI.Segmented(row, { { 1, "L" }, { 2, "M" }, { 3, "S" } }, 30, function(value)
        local rule = Accent().rules[row.index]
        if rule then
            rule[1] = value
            Changed()
        end
    end)
    row.strength:SetPoint("LEFT", 0, 0)
    for i, b in ipairs(row.strength.buttons) do
        UI.Tooltip(b, Accents.STRENGTH_NAMES[i], "Used from " .. Accents.STRENGTH_NAMES[i]:lower() .. " up.")
    end

    row.kind = UI.Button(row, "", 120, 26)
    row.kind:SetPoint("LEFT", 112, 0)
    row.kind:SetScript("OnClick", function(self)
        local items = {}
        local rule = Accent().rules[row.index]
        for _, kind in ipairs(KINDS) do
            local where = kind[1]
            items[#items + 1] = { kind[2], function()
                rule[4] = where
                self.label:SetText(kind[2])
                Changed()
            end, checked = rule and rule[4] == where }
        end
        UI.ShowMenu(self, items)
    end)

    row.from = UI.EditBox(row, 190, 26)
    row.from:SetPoint("LEFT", 240, 0)
    row.from:SetMaxLetters(60)
    row.from:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local rule = Accent().rules[row.index]
        if rule then
            rule[2] = strtrim(self:GetText() or ""):lower()
            Changed()
        end
    end)
    local arrow = UI.Text(row, "->", 12, "muted", "CENTER")
    arrow:SetPoint("LEFT", row.from, "RIGHT", 6, 0)
    row.to = UI.EditBox(row, 210, 26)
    row.to:SetPoint("LEFT", row.from, "RIGHT", 28, 0)
    row.to:SetMaxLetters(80)
    row.to:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local rule = Accent().rules[row.index]
        if rule then
            rule[3] = strtrim(self:GetText() or "")
            Changed()
        end
    end)
    -- Tab moves on: from "you write" to "it becomes", then to the next row.
    row.from:SetScript("OnTabPressed", function() row.to:SetFocus() end)
    row.to:SetScript("OnTabPressed", function()
        local next = page.rows[row.index + 1]
        if next and next:IsShown() then next.from:SetFocus() else row.to:ClearFocus() end
    end)

    row.remove = CreateFrame("Button", nil, row)
    row.remove:SetSize(24, 24)
    row.remove:SetPoint("LEFT", row.to, "RIGHT", 8, 0)
    row.remove.label = UI.Text(row.remove, "X", 13, "muted", "CENTER")
    row.remove.label:SetPoint("CENTER")
    row.remove:SetScript("OnEnter", function(self) UI.SetTextColor(self.label, "bad") end)
    row.remove:SetScript("OnLeave", function(self) UI.SetTextColor(self.label, "muted") end)
    row.remove:SetScript("OnClick", function()
        table.remove(Accent().rules, row.index)
        Changed()
        page.Rebuild()
    end)
    return row
end

-- Rebuild ---------------------------------------------------------------------------------------------

local function Rebuild()
    local accent = Accent()
    if not accent then return end
    local rules = accent.rules
    for i, rule in ipairs(rules) do
        local row = page.rows[i]
        if not row then
            row = NewRow(page.content)
            page.rows[i] = row
        end
        row.index = i
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:SetPoint("RIGHT", page.content, "RIGHT", 0, 0)
        row.strength:SetValue(tonumber(rule[1]) or 1)
        row.kind.label:SetText(KindName(rule[4]))
        row.from:SetText(rule[2] or "")
        row.to:SetText(rule[3] or "")
        row:Show()
    end
    for i = #rules + 1, #page.rows do page.rows[i]:Hide() end
    page.content:SetHeight(math.max(1, #rules * ROW_HEIGHT))
    page.empty:SetShown(#rules == 0)
    page.add:SetEnabled(#rules < Accents.MAX_RULES)
    page.count:SetText(#rules .. (#rules == 1 and " change" or " changes"))
end

local function Load()
    local accent = Accent()
    if not accent then
        UI.OpenProfile("voice")
        return
    end
    page.title:SetText(accent.name or "My accent")
    page.name:SetText(accent.name or "")
    page.ladLass:Refresh()
    page.Rebuild()
    page.UpdateTry()
end

-- The page -------------------------------------------------------------------------------------------

UI.RegisterPage({
    key = "accenteditor",
    title = "Your accent",
    hidden = true, -- opened from the Voice tab or the accent menu
    build = function(frame)
        page = frame
        page.rows = {}
        page.Rebuild = Rebuild

        page.title = UI.Text(frame, "", 20, "accent")
        page.title:SetPoint("TOPLEFT", MARGIN, -24)
        page.title:SetPoint("RIGHT", frame, "RIGHT", -300, 0)
        page.title:SetWordWrap(false)
        local sub = UI.Text(frame, "Your own accent, for any of your characters. Like the others, it only changes your words while you are In Character.", 11, "muted")
        sub:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -6)

        local done = UI.Button(frame, "Done", 90, 26, "primary")
        done:SetPoint("TOPRIGHT", -MARGIN, -24)
        done:SetScript("OnClick", function() UI.OpenProfile("voice") end)
        UI.Tooltip(done, "Done", "Back to the Voice tab. Your changes are already saved.")
        local delete = UI.Button(frame, "Delete accent", 120, 26)
        delete:SetPoint("RIGHT", done, "LEFT", -8, 0)
        delete:SetScript("OnClick", function(self)
            local accent = Accent()
            if not accent then return end
            UI.ShowMenu(self, { { "Yes, delete " .. (accent.name or "this accent"), function()
                Accents.DeleteCustom(editing)
                UI.OpenProfile("voice")
            end } })
        end)
        UI.Divider(frame, -78, MARGIN)

        local nameLabel = UI.Text(frame, "NAME", 10, "muted")
        nameLabel:SetPoint("TOPLEFT", MARGIN, -92)
        page.name = UI.EditBox(frame, 260, 26)
        page.name:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 0, -6)
        page.name:SetMaxLetters(40)
        page.name:HookScript("OnTextChanged", function(self, userInput)
            if not userInput then return end
            local accent = Accent()
            if not accent then return end
            local name = strtrim(self:GetText() or "")
            accent.name = name ~= "" and name or "My accent"
            page.title:SetText(accent.name)
            Changed()
        end)
        page.ladLass = UI.Toggle(frame, "\"Friend\" becomes lad or lass",
            "Friend, mate, buddy and pal become lad or lass from your target (laddie or lassie at Strong).",
            function()
                local accent = Accent()
                return accent ~= nil and accent.ladLass ~= nil
            end,
            function(on)
                local accent = Accent()
                if not accent then return end
                if on then
                    accent.ladLass = {}
                    for word in pairs(LAD_LASS) do accent.ladLass[word] = true end
                else
                    accent.ladLass = nil
                end
                Changed()
            end)
        page.ladLass:SetPoint("TOPLEFT", MARGIN + 300, -104)
        page.ladLass:SetPoint("RIGHT", frame, "RIGHT", -MARGIN, 0)

        -- Column names over the list.
        local columns = {
            { "STRENGTH", 0 }, { "KIND", 112 }, { "YOU WRITE", 240 }, { "IT BECOMES", 458 },
        }
        for _, column in ipairs(columns) do
            local text = UI.Text(frame, column[1], 10, "muted")
            text:SetPoint("TOPLEFT", MARGIN + column[2], -150)
        end
        page.count = UI.Text(frame, "", 10, "muted", "RIGHT")
        page.count:SetPoint("TOPRIGHT", -MARGIN, -150)

        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", MARGIN, -166)
        scroll:SetPoint("BOTTOMRIGHT", -MARGIN - 16, 166)
        page.content = CreateFrame("Frame", nil, scroll)
        page.content:SetSize((frame:GetWidth() > 0 and frame:GetWidth() or 788) - MARGIN * 2 - 16, 1)
        scroll:SetScrollChild(page.content)
        UI.SkinScrollBar(scroll)
        page.empty = UI.Text(frame, "No changes yet. Add one below.", 12, "muted")
        page.empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -6)

        page.add = UI.Button(frame, "+ Add a change", 140, 26)
        page.add:SetPoint("BOTTOMLEFT", MARGIN, 128)
        page.add:SetScript("OnClick", function()
            local accent = Accent()
            if not accent then return end
            accent.rules[#accent.rules + 1] = { 1, "", "" }
            Rebuild()
            local row = page.rows[#accent.rules]
            if row then row.from:SetFocus() end
            -- (The new height counts on the next frame.)
            C_Timer.After(0, function() scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()) end)
        end)
        local help = UI.Text(frame, "A word or phrase changes whole words (\"you\" -> \"ye\"). An ending changes the end of "
            .. "longer words (\"ing\" -> \"in'\"), a beginning their start. Capitals follow what you wrote.", 10, "muted")
        help:SetPoint("LEFT", page.add, "RIGHT", 14, 0)
        help:SetPoint("RIGHT", frame, "RIGHT", -MARGIN, 0)
        help:SetJustifyH("LEFT")

        -- Try it: type anything; the line under it shows it with this accent.
        local tryLabel = UI.Text(frame, "TRY IT", 10, "muted")
        tryLabel:SetPoint("BOTTOMLEFT", MARGIN, 98)
        page.tryStrength = 3
        local tryAt = UI.Segmented(frame, Accents.STRENGTHS, 70, function(value)
            page.tryStrength = value
            page.UpdateTry()
        end)
        tryAt:SetPoint("BOTTOMRIGHT", -MARGIN, 92)
        tryAt:SetValue(3)
        page.try = UI.EditBox(frame, 200, 26)
        page.try:SetPoint("BOTTOMLEFT", MARGIN, 60)
        page.try:SetPoint("RIGHT", frame, "RIGHT", -MARGIN, 0)
        page.try:SetMaxLetters(255)
        page.try:SetText(TRY_SAMPLE)
        page.try:SetCursorPosition(0)
        page.try:HookScript("OnTextChanged", function() page.UpdateTry() end)
        page.tryOut = UI.Text(frame, "", 12, "text")
        page.tryOut:SetPoint("TOPLEFT", page.try, "BOTTOMLEFT", 2, -10)
        page.tryOut:SetPoint("RIGHT", frame, "RIGHT", -MARGIN, 0)
        page.tryOut:SetJustifyH("LEFT")
        function page.UpdateTry()
            local accent = Accent()
            local text = page.try:GetText() or ""
            local said = accent and Accents.Apply(text, "SAY", accent, page.tryStrength, "lad") or text
            page.tryOut:SetText(UI.ColorCode("muted") .. Accents.STRENGTH_NAMES[page.tryStrength] .. ":|r  " .. said)
        end
    end,
    onShow = function() Load() end,
})

-- Open the editor on one of your accents.
function UI.OpenAccentEditor(key)
    if not Accents.Get(key) or not Accents.Get(key).custom then return end
    editing = key
    if UI.IsWindowShown() and UI.CurrentPage() == "accenteditor" and page then
        Load()
        return
    end
    UI.OpenWindow("accenteditor")
end
