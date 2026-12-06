-- RP Forge: viewing profiles, and the Journal's People page (the people you added to your Journal).
-- Profiles arrive in the shared MSP format (see Modules\Sharing.lua), so they can come from RP Forge,
-- Total RP 3, MyRolePlay, XRP or other roleplay addons.
local _, RPF = ...
local UI = RPF.UI
local Sharing = RPF.Sharing

-- Reading MSP fields ------------------------------------------------------------------------

local STATUS = {
    ["1"] = { "Out of character", "muted" },
    ["2"] = { "In character", "good" },
    ["3"] = { "Looking for RP", "accent" },
    ["4"] = { "Storyteller", "accent" },
}

-- Total RP 3's built-in traits arrive as a number; these are their pairs, in Total RP 3's order.
local BUILTIN_TRAITS = {
    { "Chaotic", "Lawful" }, { "Chaste", "Lustful" }, { "Forgiving", "Vindictive" }, { "Altruistic", "Selfish" },
    { "Truthful", "Deceitful" }, { "Gentle", "Brutal" }, { "Superstitious", "Rational" }, { "Renegade", "Paragon" },
    { "Cautious", "Impulsive" }, { "Ascetic", "Bon vivant" }, { "Valorous", "Spineless" },
}

local function Has(value) return type(value) == "string" and strtrim(value) ~= "" end

-- Remove colour codes, for searching and sorting.
local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- First impressions (glances): "|T<icon>:32:32|t\n#Title\n\nText" blocks separated by "\n\n---\n\n".
local function ParseGlances(value)
    local glances = {}
    if not Has(value) then return glances end
    local rest = value .. "\n\n---\n\n"
    for block in rest:gmatch("(.-)\n\n%-%-%-\n\n") do
        local icon = block:match("|T([^:|]+)")
        local title = block:match("#+%s*([^\n]*)")
        local text = block:gsub("|T[^|]*|t", ""):gsub("#+[^\n]*", "")
        text = strtrim(text)
        if Has(title) or Has(text) then
            glances[#glances + 1] = { icon = tonumber(icon) or icon, title = title or "", text = text }
        end
    end
    return glances
end

UI.ParseGlances = ParseGlances

-- Traits: [trait value="0.65" left-name="Brave" right-name="Cautious"] or [trait value="0.5" id="3"].
local function ParseTraits(value)
    local traits = {}
    if not Has(value) then return traits end
    for block in value:gmatch("%[trait [^%]]-%]") do
        local attributes = {}
        for key, v in block:gmatch('([%w_-]+)="([^"]*)"') do attributes[key] = v end
        local left, right = attributes["left-name"], attributes["right-name"]
        local builtin = BUILTIN_TRAITS[tonumber(attributes.id or "") or 0]
        if builtin then left, right = builtin[1], builtin[2] end
        if Has(left) and Has(right) then
            traits[#traits + 1] = { left = left, right = right, value = tonumber(attributes.value) or 0.5 }
        end
    end
    return traits
end

local function Ago(seconds)
    seconds = time() - (seconds or time())
    if seconds < 60 then return "just now" end
    if seconds < 3600 then return math.floor(seconds / 60) .. " min ago" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. " h ago" end
    return math.floor(seconds / 86400) .. " days ago"
end

-- The profile viewer -------------------------------------------------------------------------------
-- One layout shows every profile: other people's (the "person" page) and your own (the Profile page).

-- Draw a profile (MSP fields) into the layout v; seenText is the small line under the header.
local function RenderInto(v, field, seenText, fallbackName)
    field = field or {}

    v.icon:SetIcon(Has(field.IC) and (tonumber(field.IC) or field.IC) or nil)
    v.name:SetText(Has(field.NA) and ((Has(field.PX) and (field.PX .. " ") or "") .. field.NA) or fallbackName or "")
    v.title:SetText(Has(field.NT) and ("< " .. field.NT .. " >") or "")
    local status = STATUS[field.FC or ""]
    local race = Has(field.RA) and field.RA or ""
    local class = Has(field.RC) and field.RC or ""
    v.sub:SetText(strtrim(race .. " " .. class) .. (status and ("   " .. UI.ColorCode(status[2]) .. status[1] .. "|r") or ""))
    v.seen:SetText(seenText or "")
    v.playTune:SetShown(tonumber(field.MU) ~= nil)
    v.playTune.file = tonumber(field.MU)
    v.playTune.label:SetText(UI.IsTunePlaying(v.playTune.file) and "Stop theme" or "Play theme")

    -- Rebuild the scrolling body.
    if v.body then v.body:Hide(); v.body:SetParent(nil) end
    local body = CreateFrame("Frame", nil, v.scroll)
    local width = v.scroll:GetWidth()
    body:SetWidth(width > 0 and width or 680)
    v.scroll:SetScrollChild(body)
    v.body = body
    local y = 0

    local function Heading(text)
        local h = UI.Text(body, text, 10, "muted")
        h:SetPoint("TOPLEFT", 0, -y)
        y = y + 18
    end
    local function Paragraph(text, colorKey)
        local p = UI.Text(body, Plain(text), 12, colorKey or "text")
        p:SetPoint("TOPLEFT", 0, -y)
        p:SetWidth(body:GetWidth() - 10)
        p:SetSpacing(3)
        y = y + p:GetStringHeight() + 18
    end

    if Has(field.CU) then Heading("CURRENTLY"); Paragraph(field.CU) end
    if Has(field.CO) then Heading("OUT OF CHARACTER"); Paragraph(field.CO, "muted") end

    local details = {}
    for _, spec in ipairs({ { "NI", "Nickname" }, { "PN", "Pronouns" }, { "AG", "Age" }, { "AH", "Height" },
        { "AW", "Build" }, { "AE", "Eyes" }, { "HB", "Birthplace" }, { "HH", "Home" }, { "NH", "House" }, { "MO", "Motto" } }) do
        if Has(field[spec[1]]) then details[#details + 1] = { spec[2], field[spec[1]] } end
    end
    if #details > 0 then
        Heading("DETAILS")
        local half = math.floor(body:GetWidth() / 2)
        for i, detail in ipairs(details) do
            local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
            local label = UI.Text(body, detail[1], 11, "muted")
            label:SetPoint("TOPLEFT", column * half, -(y + row * 22))
            local value = UI.Text(body, Plain(detail[2]), 12, "text")
            value:SetPoint("TOPLEFT", column * half + 90, -(y + row * 22))
            value:SetWidth(half - 100)
            value:SetWordWrap(false)
        end
        y = y + math.ceil(#details / 2) * 22 + 12
    end

    local glances = ParseGlances(field.PE)
    if #glances > 0 then
        Heading("FIRST IMPRESSIONS")
        for _, glance in ipairs(glances) do
            local icon = UI.IconButton(body, 32)
            icon:SetIcon(glance.icon)
            icon:EnableMouse(false)
            icon:SetPoint("TOPLEFT", 0, -y)
            local title = UI.Text(body, Plain(glance.title), 12, "text")
            title:SetPoint("TOPLEFT", 42, -y - 1)
            local text = UI.Text(body, Plain(glance.text), 11, "muted")
            text:SetPoint("TOPLEFT", 42, -y - 18)
            text:SetWidth(body:GetWidth() - 52)
            y = y + math.max(40, 22 + text:GetStringHeight()) + 6
        end
        y = y + 6
    end

    local traits = ParseTraits(field.PS)
    if #traits > 0 then
        Heading("TRAITS")
        -- Dots, like a tabletop sheet: five per side, filled from the middle towards the side the
        -- character leans to. value is how far towards the right-hand trait (0 = fully left, 0.5 = balanced).
        local labelWidth = 150
        for _, trait in ipairs(traits) do
            local value = math.max(0, math.min(1, trait.value)) * 20 -- 0 = fully left, 10 = balanced
            local strength = math.floor(math.abs(value - 10) / 2 + 0.5)
            local left = UI.Text(body, Plain(trait.left), 12, value < 10 and strength > 0 and "accent" or "text", "RIGHT")
            left:SetPoint("TOPLEFT", 0, -y)
            left:SetWidth(labelWidth)
            local dots = UI.TraitDots(body)
            dots:SetPoint("TOPLEFT", labelWidth + 12, -y + 1)
            dots:SetValue(value)
            local right = UI.Text(body, Plain(trait.right), 12, value > 10 and strength > 0 and "accent" or "text")
            right:SetPoint("LEFT", dots, "RIGHT", 12, 0)
            y = y + 24
        end
        y = y + 8
    end

    if Has(field.DE) then Heading("APPEARANCE"); Paragraph(field.DE) end
    if Has(field.HI) then Heading("HISTORY"); Paragraph(field.HI) end
    if y == 0 then
        Paragraph("Waiting for this profile... It appears here as soon as it arrives.", "muted")
    end
    body:SetHeight(y + 20)
end

-- Health after race, class and status, when it's shared (Health.lua): "Health 12 / 20, Hurt".
-- Their effects with icons, when they've told what each does (Effects.lua); hover them to read it.
local function AddHealth(v, name)
    if v.effectsHover then v.effectsHover.list = nil; v.effectsHover:Hide() end
    local hp = RPF.Health and name and RPF.Health.Of(name)
    if not hp then return end
    local state, colour = RPF.Health.State(hp.cur, hp.max)
    local effects = ""
    local details = hp.effects and RPF.Effects and RPF.Effects.DetailsOf(name)
    if details and #details > 0 then
        local parts = {}
        for _, e in ipairs(details) do
            parts[#parts + 1] = UI.IconMarkup(e.icon or RPF.Effects.DEFAULT_ICON, 14) .. " " .. e.name
        end
        effects = "   " .. table.concat(parts, "  ")
        -- Hovering the line reads what each effect does.
        if not v.effectsHover then
            v.effectsHover = CreateFrame("Frame", nil, v.frame)
            v.effectsHover:SetAllPoints(v.sub)
            v.effectsHover:EnableMouse(true)
            v.effectsHover:SetScript("OnEnter", function(self)
                if not self.list then return end
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine("Effects", 1, 0.82, 0.45)
                for _, e in ipairs(self.list) do
                    GameTooltip:AddLine(UI.IconMarkup(e.icon or RPF.Effects.DEFAULT_ICON, 14) .. " " .. e.name, 1, 1, 1)
                    if e.what and e.what ~= "" then GameTooltip:AddLine("   " .. e.what, 0.8, 0.8, 0.8, true) end
                end
                GameTooltip:Show()
            end)
            v.effectsHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        v.effectsHover.list = details
        v.effectsHover:Show()
    elseif hp.effects then
        effects = "   " .. UI.ColorCode("muted") .. hp.effects .. "|r"
        -- Ask them what their effects do (shown as soon as they answer).
        if RPF.Effects and name ~= Sharing.MergedName("player") then RPF.Effects.Ask(name) end
    end
    v.sub:SetText(v.sub:GetText() .. "   " .. UI.ColorCode(colour) .. "Health " .. hp.cur .. " / " .. hp.max .. ", " .. state .. "|r"
        .. effects)
end

-- Build the viewer layout on a page. addButtons(v) adds buttons at the top right and returns the
-- leftmost one, so the name and Play theme sit to its left.
local function CreateViewer(frame, addButtons)
    local v = { frame = frame }
    v.icon = UI.IconButton(frame, 52)
    v.icon:SetPoint("TOPLEFT", 28, -24)
    v.icon:EnableMouse(false)
    local leftmost = addButtons(v)
    v.playTune = UI.Button(frame, "Play theme", 110, 26)
    v.playTune:SetPoint("RIGHT", leftmost, "LEFT", -8, 0)
    v.playTune:SetScript("OnClick", function(self)
        if UI.IsTunePlaying(self.file) then UI.StopTune() else UI.PlayTune(self.file) end
        self.label:SetText(UI.IsTunePlaying(self.file) and "Stop theme" or "Play theme")
    end)
    v.name = UI.Text(frame, "", 20, "accent")
    v.name:SetPoint("TOPLEFT", v.icon, "TOPRIGHT", 14, -2)
    v.name:SetPoint("RIGHT", v.playTune, "LEFT", -12, 0)
    v.name:SetWordWrap(false)
    v.title = UI.Text(frame, "", 12, "muted")
    v.title:SetPoint("TOPLEFT", v.name, "BOTTOMLEFT", 0, -4)
    v.sub = UI.Text(frame, "", 12, "text")
    v.sub:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -6)
    v.seen = UI.Text(frame, "", 10, "muted")
    v.seen:SetPoint("TOPLEFT", 28, -92)
    UI.Divider(frame, -110, 28)
    v.scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    v.scroll:SetPoint("TOPLEFT", 28, -122)
    v.scroll:SetPoint("BOTTOMRIGHT", -44, 16)
    UI.SkinScrollBar(v.scroll)
    return v
end

-- Someone else's profile ------------------------------------------------------------------------------

local viewer -- the "person" page's viewer
local viewing -- whose profile is shown (an MSP name such as "Kiri Stormcrest")
local tab = "profile" -- "profile" (their roleplay profile), "journal" (what you know) or "together"
local Journal = RPF.Journal

-- The Journal side of someone's page: how you know them, connections, notes, tags, alts. Only for
-- people in your Journal; all of it stays on your computer.
local function RelationMenu(owner, list, key)
    local entry = Journal.Get(viewing)
    if not entry then return end
    local name = viewing
    local items = { { "Not set", function() Journal.Set(name, key, nil) end, checked = entry[key] == nil }, "-" }
    for _, item in ipairs(list) do
        local value = item[1]
        items[#items + 1] = { item[2], function() Journal.Set(name, key, value) end, checked = entry[key] == value }
    end
    UI.ShowMenu(owner, items)
end

local function PickerButton(parent, list, key)
    local b = UI.Button(parent, "", 200, 26)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 10, 0)
    b.label:SetPoint("RIGHT", -24, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    local arrow = UI.Chevron(b, 9, "muted")
    arrow:SetPoint("RIGHT", -10, 0)
    b:SetScript("OnClick", function(self) RelationMenu(self, list, key) end)
    function b:Show_(entry)
        local label, colour = Journal.RelationLabel(list, entry and entry[key])
        self.label:SetText(label and (UI.ColorCode(colour) .. label .. "|r") or (UI.ColorCode("muted") .. "Not set|r"))
    end
    return b
end

local CONNECTION_LINES = 8

local function BuildJournalPane(frame)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", 28, -122)
    pane:SetPoint("BOTTOMRIGHT", -28, 16)
    viewer.pane = pane
    local LEFT = 330

    local function Heading(text, x, y)
        local h = UI.Text(pane, text, 10, "muted")
        h:SetPoint("TOPLEFT", x, y)
        return h
    end

    Heading("HOW YOU KNOW THEM", 0, 0)
    local icLabel = UI.Text(pane, "In character", 12, "text")
    icLabel:SetPoint("TOPLEFT", 0, -26)
    pane.ic = PickerButton(pane, Journal.IC_RELATIONS, "ic")
    pane.ic:SetPoint("TOPLEFT", 120, -20)
    UI.Tooltip(pane.ic, "In character", "What your character thinks the two of them are to each other.")
    local oocLabel = UI.Text(pane, "Out of character", 12, "text")
    oocLabel:SetPoint("TOPLEFT", 0, -58)
    pane.ooc = PickerButton(pane, Journal.OOC_RELATIONS, "ooc")
    pane.ooc:SetPoint("TOPLEFT", 120, -52)
    UI.Tooltip(pane.ooc, "Out of character", "You and the player: someone you RP with, a friend, or someone to avoid.")

    Heading("CONNECTIONS", 0, -96)
    pane.lines = {}
    for i = 1, CONNECTION_LINES do
        local line = UI.Text(pane, "", 11, "text")
        line:SetPoint("TOPLEFT", 0, -114 - (i - 1) * 18)
        line:SetWidth(LEFT - 10)
        line:SetWordWrap(false)
        pane.lines[i] = line
    end

    pane.tags = UI.Field(pane, "TAGS (SEPARATE THEM WITH COMMAS)", LEFT - 10, 200, function(text)
        Journal.Set(viewing, "tags", text, true)
    end)
    pane.tags:SetPoint("TOPLEFT", 0, -268)
    pane.alts = UI.Field(pane, "THEIR OTHER CHARACTERS (OOC)", LEFT - 10, 300, function(text)
        Journal.Set(viewing, "alts", text, true)
    end)
    pane.alts:SetPoint("TOPLEFT", 0, -320)
    -- Diary entries about them.
    pane.write = UI.Button(pane, "Write about them", 150, 24)
    pane.write:SetPoint("TOPLEFT", 0, -374)
    pane.write:SetScript("OnClick", function() if viewing then RPF.Diary.Write(viewing) end end)
    UI.Tooltip(pane.write, "Write about them", "A new Diary entry about them, for today.")
    pane.entries = UI.Button(pane, "Diary entries", 150, 24)
    pane.entries:SetPoint("LEFT", pane.write, "RIGHT", 8, 0)
    pane.entries:SetScript("OnClick", function() if viewing then RPF.Diary.OpenFor(viewing) end end)
    local private = UI.Text(pane, "Only you see this. Nothing in your Journal is shared.", 10, "muted")
    private:SetPoint("TOPLEFT", 0, -408)

    pane.icNote = UI.TextArea(pane, "IN CHARACTER: WHAT YOUR CHARACTER KNOWS ABOUT THEM", 170, 4000, function(text)
        Journal.Set(viewing, "icNote", text, true)
    end)
    pane.icNote:SetPoint("TOPLEFT", LEFT + 20, 0)
    pane.icNote:SetPoint("RIGHT", pane, "RIGHT", 0, 0)
    pane.oocNote = UI.TextArea(pane, "OUT OF CHARACTER: NOTES FOR YOU", 150, 4000, function(text)
        Journal.Set(viewing, "oocNote", text, true)
    end)
    pane.oocNote:SetPoint("TOPLEFT", LEFT + 20, -204)
    pane.oocNote:SetPoint("RIGHT", pane, "RIGHT", 0, 0)
    pane:Hide()
end

local function RenderJournalPane()
    local pane, entry = viewer.pane, Journal.Get(viewing)
    if not pane or not entry then return end
    pane.ic:Show_(entry)
    pane.ooc:Show_(entry)
    local count = RPF.Diary.CountAbout(viewing)
    pane.entries.label:SetText(count == 0 and "No Diary entries" or (count == 1 and "1 Diary entry" or (count .. " Diary entries")))
    pane.entries:SetEnabled(count > 0)
    local lines = Journal.Connections(viewing)
    for i, line in ipairs(pane.lines) do
        local item = lines[i]
        line:SetText(item and item[1] or "")
        if item then UI.SetTextColor(line, item[2]) end
    end
    -- Don't replace what you're typing.
    local function Fill(widget, box, value)
        if not box:HasFocus() then widget:SetValue(value) end
    end
    Fill(pane.tags, pane.tags.box, entry.tags)
    Fill(pane.alts, pane.alts.box, entry.alts)
    Fill(pane.icNote, pane.icNote.edit, entry.icNote)
    Fill(pane.oocNote, pane.oocNote.edit, entry.oocNote)
end

local function ShowTab()
    local inJournal = viewing ~= nil and Journal.Has(viewing)
    if not inJournal then tab = "profile" end
    viewer.tabs:SetShown(inJournal)
    viewer.relation:SetShown(viewing ~= nil and viewing ~= Sharing.MergedName("player"))
    viewer.tabs:SetValue(tab)
    viewer.scroll:SetShown(tab == "profile")
    viewer.pane:SetShown(tab == "journal")
    viewer.together:SetShown(tab == "together")
    if tab == "journal" then RenderJournalPane() end
    if tab == "together" then RPF.Together.Show(viewer.together, viewing) end
end

local function RenderProfile()
    if not viewer or not viewing then return end
    if viewing == Sharing.MergedName("player") then
        RenderInto(viewer, Sharing.GetProfile(viewing), "Your own profile, as others see it", viewing)
        AddHealth(viewer, viewing)
        viewer.journal:Hide()
        ShowTab()
        return
    end
    local person = RPF.db.people and RPF.db.people[viewing]
    local entry = Journal.Get(viewing)
    local seen = math.max(entry and entry.seen or 0, person and person.seen or 0)
    RenderInto(viewer, Sharing.GetProfile(viewing),
        "Character: " .. viewing .. (seen > 0 and ("   Last seen " .. Ago(seen)) or "")
            .. (entry and entry.where and (" in " .. entry.where) or ""), viewing)
    viewer.journal.label:SetText(entry and "Remove from Journal" or "Add to Journal")
    viewer.journal:SetShown(viewing ~= Sharing.MergedName("player"))
    AddHealth(viewer, viewing)
    ShowTab()
end
RPF.Listen("JOURNAL_CHANGED", function(name)
    if name == viewing and viewer and viewer.frame:IsVisible() then RenderProfile() end
end)
RPF.Listen("JOURNAL_CONNECTIONS", function()
    if viewer and viewer.pane and viewer.pane:IsVisible() then RenderJournalPane() end
end)

UI.RegisterPage({
    key = "person",
    title = "Profile",
    hidden = true, -- opened from People, /rpf view, or a player's name
    build = function(frame)
        viewer = CreateViewer(frame, function(v)
            v.back = UI.Button(frame, "Back", 80, 26)
            v.back:SetPoint("TOPRIGHT", -28, -24)
            v.back:SetScript("OnClick", function() UI.ShowPage(UI.previousPage ~= "person" and UI.previousPage or "people") end)
            v.journal = UI.Button(frame, "Add to Journal", 150, 26)
            v.journal:SetPoint("RIGHT", v.back, "LEFT", -8, 0)
            v.journal:SetScript("OnClick", function()
                if not viewing then return end
                if Journal.Has(viewing) then
                    Journal.Remove(viewing)
                else
                    tab = "journal" -- set first: adding redraws the page
                    Journal.Add(viewing)
                end
            end)
            return v.journal
        end)
        -- Profile | Journal, for people in your Journal.
        viewer.tabs = UI.Segmented(frame, { { "profile", "Profile" }, { "journal", "Journal" }, { "together", "Together" } }, 80, function(key)
            tab = key
            ShowTab()
        end)
        viewer.tabs:SetPoint("TOPRIGHT", -28, -80)
        -- Their relationship with your character, on the Relationships page.
        viewer.relation = UI.Button(frame, "Relationship", 110, 26)
        viewer.relation:SetPoint("RIGHT", viewer.tabs, "LEFT", -12, 0)
        viewer.relation:SetScript("OnClick", function() if viewing then RPF.Relationships.OpenFor(viewing) end end)
        UI.Tooltip(viewer.relation, "Relationship", "What your characters are to each other, the opinions they show and "
            .. "really hold, and its story. Opens on the Relationships page.")
        -- What they wear (Gear.lua): asks them, and opens the gear window when they answer.
        viewer.gear = UI.Button(frame, "Gear", 60, 26)
        viewer.gear:SetPoint("RIGHT", viewer.relation, "LEFT", -6, 0)
        viewer.gear:SetScript("OnClick", function() if viewing and RPF.Gear then RPF.Gear.Ask(viewing) end end)
        UI.Tooltip(viewer.gear, "Their gear", "What their character wears, if they use RP Forge and share it. Roleplay only.")
        -- The "last seen" line stops before the buttons.
        viewer.seen:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -480, -92)
        viewer.seen:SetWordWrap(false)
        BuildJournalPane(frame)
        viewer.together = RPF.Together.BuildPane(frame)
    end,
    onShow = function()
        Journal.RequestGuild()
        RenderProfile()
    end,
})

-- Open someone's profile by their character name. Asks them for it if it isn't here yet.
-- Your own name opens your Profile page instead. tabKey: "profile" (the default) or "journal".
function UI.ViewProfile(name, tabKey)
    if not name or name == "" then return end
    if name == Sharing.MergedName("player") then
        UI.OpenWindow("myprofile")
        return
    end
    viewing = name
    tab = tabKey or "profile"
    Sharing.RequestProfile(name)
    UI.OpenWindow("person")
end

RPF.Listen("PERSON_UPDATED", function(name)
    if name == viewing and viewer and viewer.frame:IsVisible() then RenderProfile() end
end)

RPF.AddCommand("view", "View your target's roleplay profile (or your own)", function(rest)
    local name = strtrim(rest or "")
    if name == "" then
        if UnitIsPlayer("target") then
            name = Sharing.MergedName("target")
        else
            name = Sharing.MergedName("player")
        end
    end
    UI.ViewProfile(name)
end)

-- Your own profile ------------------------------------------------------------------------------------

local mine -- the Profile page's viewer

-- Your profile as others see it: the Total RP 3 one with "Keep Total RP 3", otherwise RP Forge's.
local function MyFields()
    local link = RPF.TRP3Link
    if link and link.UsingTRP3() then
        local fields, persona = link.CurrentTRP3Fields(), link.CurrentTRP3Persona()
        if fields then return Sharing.BuildFields({ fields = fields, persona = persona }) end
    end
    return Sharing.BuildFields()
end

local function RenderMine()
    if not mine then return end
    local usingTRP3 = RPF.TRP3Link and RPF.TRP3Link.UsingTRP3()
    local active = RPF.Profiles.GetActive()
    RenderInto(mine, MyFields(), usingTRP3 and "Your Total RP 3 profile, as others see it" or "Your profile, as others see it",
        Sharing.MergedName("player"))
    AddHealth(mine, Sharing.MergedName("player"))
    mine.edit.label:SetText(usingTRP3 and "Edit in Total RP 3" or "Edit profile")
    mine.switcher.label:SetText("Profile: " .. (active and active.name or "none"))
    mine.switcher:SetShown(not usingTRP3)
end

UI.RegisterPage({
    key = "myprofile",
    title = "Profile",
    section = "Character",
    sectionOrder = 2,
    order = 10,
    build = function(frame)
        mine = CreateViewer(frame, function(v)
            v.switcher = UI.Button(frame, "", 190, 26)
            v.switcher:SetPoint("TOPRIGHT", -28, -24)
            v.switcher.label:ClearAllPoints()
            v.switcher.label:SetPoint("LEFT", 10, 0)
            v.switcher.label:SetPoint("RIGHT", -24, 0)
            v.switcher.label:SetJustifyH("LEFT")
            v.switcher.label:SetWordWrap(false)
            local arrow = UI.Chevron(v.switcher, 9, "muted")
            arrow:SetPoint("RIGHT", -10, 0)
            v.switcher:SetScript("OnClick", function(self) UI.ShowProfileMenu(self) end)
            UI.Tooltip(v.switcher, "Your profiles", "Switch to another profile, or make, copy, rename or delete one.")
            v.edit = UI.Button(frame, "Edit profile", 130, 26, "primary")
            v.edit:SetPoint("RIGHT", v.switcher, "LEFT", -8, 0)
            v.edit:SetScript("OnClick", function()
                if RPF.TRP3Link and RPF.TRP3Link.UsingTRP3() then RPF.TRP3Link.OpenTRP3() else UI.OpenProfile() end
            end)
            return v.edit
        end)
    end,
    onShow = RenderMine,
})

RPF.Listen("PROFILE_CHANGED", function()
    if mine and mine.frame:IsVisible() then RenderMine() end
end)

-- The People page ------------------------------------------------------------------------------------

local ROWS = 11
local ROW_HEIGHT = 40
local people -- the built page
local list = {}
local page = 1

local function Gather(search)
    wipe(list)
    local words = {}
    for word in strlower(search or ""):gmatch("%S+") do words[#words + 1] = word end
    for _, item in ipairs(RPF.Journal.People()) do
        local name, entry = item.name, item.entry
        local heard = RPF.db.people and RPF.db.people[name]
        local field = Sharing.GetProfile(name) or (heard and heard.fields) or {}
        local className = entry.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[entry.class] or ""
        local haystack = strlower(name .. " " .. Plain(field.NA) .. " " .. Plain(field.NT) .. " " .. Plain(field.RA) .. " "
            .. Plain(field.RC) .. " " .. (entry.race or "") .. " " .. className .. " " .. (entry.guild or "") .. " "
            .. Plain(Journal.RelationText(entry)) .. " " .. (entry.tags or "") .. " " .. (entry.alts or ""))
        local ok = true
        for _, word in ipairs(words) do
            if not haystack:find(word, 1, true) then ok = false break end
        end
        local seen = math.max(entry.seen or 0, entry.added or 0, heard and heard.seen or 0)
        if ok then list[#list + 1] = { name = name, entry = entry, field = field, seen = seen } end
    end
    table.sort(list, function(a, b) return a.seen > b.seen end)
end

local function ShowPeoplePage(n)
    local pages = math.max(1, math.ceil(#list / ROWS))
    page = math.max(1, math.min(pages, n))
    for i, row in ipairs(people.rows) do
        local entry = list[(page - 1) * ROWS + i]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            local field, info = entry.field, entry.entry
            row.icon:SetIcon(Has(field.IC) and (tonumber(field.IC) or field.IC) or nil)
            row.name:SetText(Has(field.NA) and field.NA or (Ambiguate and Ambiguate(entry.name, "none") or entry.name))
            local status = STATUS[field.FC or ""]
            -- Race and class from their profile, or what the game told us.
            local className = info.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[info.class]
            local race = Has(field.RA) and Plain(field.RA) or (info.race or "")
            local class = Has(field.RC) and Plain(field.RC) or (className or "")
            local detail = strtrim(race .. " " .. class)
            if Has(field.NT) then detail = (detail ~= "" and (detail .. "  |  ") or "") .. Plain(field.NT) end
            if info.guild then detail = (detail ~= "" and (detail .. "  |  ") or "") .. "<" .. info.guild .. ">" end
            row.detail:SetText(detail)
            -- How you know them, or else their roleplay status.
            local relation = Journal.RelationText(info)
            row.status:SetText(relation ~= "" and relation or (status and (UI.ColorCode(status[2]) .. status[1] .. "|r") or ""))
            row.seen:SetText(entry.seen > 0 and Ago(entry.seen) or "")
        end
    end
    local total = RPF.Journal.Count()
    people.count:SetText(#list == 0 and (total == 0 and "" or "Nobody matches.") or
        (#list .. (#list == 1 and " person" or " people") .. (pages > 1 and ("   Page " .. page .. " of " .. pages) or "")))
    people.empty:SetShown(total == 0)
    people.prev:SetShown(pages > 1)
    people.next:SetShown(pages > 1)
    people.prev:SetEnabled(page > 1)
    people.next:SetEnabled(page < pages)
end

UI.RegisterPage({
    key = "people",
    title = "People",
    section = "Journal",
    sectionOrder = 3,
    order = 10,
    build = function(frame)
        people = frame
        local heading = UI.Text(frame, "People", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local hint = UI.Text(frame, "The people you added to your Journal, most recently seen first. Click someone to open their page.", 11, "muted")
        hint:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -6)
        -- Pop-up cards when they come near.
        people.toasts = UI.Toggle(frame, "Tell me when they're nearby", nil,
            function() return RPF.Journal.ToastsOn() end,
            function(on) RPF.db.settings.journalToasts = on end)
        people.toasts:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -6)
        people.toasts:SetWidth(240)
        people.toasts:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("A small card pops up when someone in your Journal comes near or joins your group, "
                .. "with when and where you last saw them. At most once every half hour for each person.", 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        people.toasts:HookScript("OnLeave", function() GameTooltip:Hide() end)

        people.search = UI.EditBox(frame, 260, 26)
        -- On the toggle's row, so the line above has the whole width.
        people.search:SetPoint("TOP", people.toasts, "TOP", 0, 2)
        people.search:SetPoint("RIGHT", frame, "RIGHT", -28, 0)
        local searchHint = UI.Text(people.search, "Search names, titles, races...", 11, "muted")
        searchHint:SetPoint("LEFT", 8, 0)
        people.search:SetScript("OnTextChanged", function(self)
            searchHint:SetShown(self:GetText() == "")
            Gather(self:GetText())
            ShowPeoplePage(1)
        end)
        UI.Divider(frame, -104, 28)

        people.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetHeight(ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 28, -116 - (i - 1) * (ROW_HEIGHT + 4))
            row:SetPoint("RIGHT", frame, "RIGHT", -28, 0)
            UI.Backdrop(row, "panel", "border")
            row.icon = UI.IconButton(row, 32)
            row.icon:SetPoint("LEFT", 4, 0)
            row.icon:EnableMouse(false)
            row.name = UI.Text(row, "", 13, "text")
            row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
            row.name:SetPoint("RIGHT", row, "RIGHT", -300, 0)
            row.name:SetWordWrap(false)
            row.detail = UI.Text(row, "", 10, "muted")
            row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
            row.detail:SetPoint("RIGHT", row, "RIGHT", -300, 0)
            row.detail:SetWordWrap(false)
            row.status = UI.Text(row, "", 11, "text", "RIGHT")
            row.status:SetPoint("RIGHT", -110, 0)
            row.seen = UI.Text(row, "", 10, "muted", "RIGHT")
            row.seen:SetPoint("RIGHT", -12, 0)
            row:SetScript("OnEnter", function(self) UI.Backdrop(self, "panelAlt", "accent") end)
            row:SetScript("OnLeave", function(self) UI.Backdrop(self, "panel", "border") end)
            row:SetScript("OnClick", function(self) if self.entry then UI.ViewProfile(self.entry.name, "journal") end end)
            people.rows[i] = row
        end

        people.empty = UI.Text(frame, "Nobody in your Journal yet.\n\nTo add someone, right-click them (in the world, their "
            .. "portrait, their name in chat, or a message in the RP chat) and choose Add to Journal. Or target them "
            .. "and type /rpf add.\n\nInspect, in the same menus, opens anyone's profile without adding them.", 12, "muted")
        people.empty:SetPoint("TOPLEFT", 28, -122)
        people.empty:SetJustifyH("LEFT")
        people.empty:SetPoint("RIGHT", frame, "RIGHT", -28, 0)

        people.prev = UI.Button(frame, "<", 36, 26)
        people.prev:SetPoint("BOTTOMLEFT", 28, 16)
        people.prev:SetScript("OnClick", function() ShowPeoplePage(page - 1) end)
        people.next = UI.Button(frame, ">", 36, 26)
        people.next:SetPoint("LEFT", people.prev, "RIGHT", 6, 0)
        people.next:SetScript("OnClick", function() ShowPeoplePage(page + 1) end)
        people.count = UI.Text(frame, "", 11, "muted")
        people.count:SetPoint("BOTTOMRIGHT", -28, 22)
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function(_, delta) ShowPeoplePage(page - delta) end)
    end,
    onShow = function()
        people.toasts:Refresh()
        Gather(people.search:GetText())
        ShowPeoplePage(page)
    end,
})

local function RefreshPeople()
    if people and people:IsVisible() then
        Gather(people.search:GetText())
        ShowPeoplePage(page)
    end
end
RPF.Listen("PERSON_UPDATED", RefreshPeople)
RPF.Listen("JOURNAL_CHANGED", RefreshPeople)
RPF.Listen("DIARY_CHANGED", function()
    if viewer and viewer.pane and viewer.pane:IsVisible() then RenderJournalPane() end
end)
local function RefreshTogether()
    if viewer and viewer.together and viewer.together:IsVisible() and viewing then RPF.Together.Show(viewer.together, viewing) end
end
RPF.Listen("ROAD_CHANGED", RefreshTogether)
RPF.Listen("DIARY_CHANGED", RefreshTogether)
RPF.Listen("HEALTH_HEARD", function(sender)
    if viewer and viewer.frame:IsVisible() and viewing and strlower((tostring(viewing):gsub("%-.*$", "")))
        == strlower((tostring(sender):gsub("%-.*$", ""))) then RenderProfile() end
end)
RPF.Listen("HEALTH_CHANGED", function() if mine and mine.frame:IsVisible() then RenderMine() end end)
RPF.Listen("EFFECTS_HEARD", function(sender)
    if viewer and viewer.frame:IsVisible() and viewing and strlower((tostring(viewing):gsub("%-.*$", "")))
        == strlower((tostring(sender):gsub("%-.*$", ""))) then RenderProfile() end
end)
RPF.Listen("EFFECTS_CHANGED", function() if mine and mine.frame:IsVisible() then RenderMine() end end)

