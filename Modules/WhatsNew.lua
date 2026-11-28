-- RP Forge: What's new.
--
-- After an update, a panel shows what was added since the version you last played, even across several
-- updates, newest first. Each item says what it is in a few lines and has a button that takes you to it
-- (the button fits your setup: "Turn on" when the feature is off, "Open" when it's on). Items you've read
-- lose their "new" mark.
-- It never opens on a fresh install, waits a few seconds after login and until you're out of combat, and
-- can be turned off (the toggle in the panel). /rpf new or Settings > General opens it any time.
--
-- Adding an item: put it at the top of NOTES with the version it comes in. Keep it for players: what it
-- does and where to find it, not how it's made.
local _, RPF = ...
local UI = RPF.UI

local WhatsNew = {}
RPF.WhatsNew = WhatsNew

local function Chat() return RPF.GetModule("RPChat") end

-- Newest first. id: stays the same forever (it remembers that you read it). action(): returns the button's
-- label and what it does, or nil for no button.
WhatsNew.NOTES = {
    { id = "ooc-brackets", version = "0.3.38", title = "OOC, *actions* and emotes",
        body = "Text in single brackets, (like this), now counts as out of character, as well as ((double)). "
            .. "So does a whole line that starts with OOC, such as \"OOC: brb\" or \"[OOC] lag\". The RP chat "
            .. "dims it, and your accent leaves it alone.\n\n"
            .. "*Actions* between stars in what people say or yell now show in the emote colour.\n\n"
            .. "Game emotes work in the RP chat box: /kneel, /wave, /bow Name and the rest, and other game "
            .. "commands like /roll too.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "chat-mentions", version = "0.3.35", title = "Names and mentions",
        body = "Names of people in the RP chat now show in their colour: their roleplay name's colour, or their "
            .. "class colour.\n\n"
            .. "When someone says one of your names, it stands out, the message is marked, and a sound plays. "
            .. "While the RP chat is closed, the RP button gets a dot.\n\n"
            .. "Your names are your first name, your roleplay name and your nicknames. You can write your own "
            .. "list and pick the sound in Settings > Chat.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "chat-log", version = "0.3.35", title = "Message menu, chat log and Group only",
        body = "Right-click a message for a menu: copy it, see only that person's messages, see their "
            .. "conversation with whoever they had targeted, whisper them, or open their profile.\n\n"
            .. "The chat log shows one person's messages, or a few people's: \"+ Add person\" puts more in. It "
            .. "can search, and show what others said to them too. /rpf log Name opens it.\n\n"
            .. "\"Everyone\" in the RP chat's title switches to \"Group only\": just you and your party or raid.",
        action = function()
            return "Open the chat log", function() if RPF.ChatLog then RPF.ChatLog.Open() end end
        end },
    { id = "whats-new", version = "0.3.34", title = "What's new",
        body = "This panel. After an update it shows what was added since you last played, even if you skipped a "
            .. "few updates. Each item has a button that takes you to it.\n\n"
            .. "It waits until you're out of combat, and you can turn it off below. Open it any time with /rpf new "
            .. "or in Settings.",
        action = function() return "Open Settings", function() UI.OpenSettings("general") end end },
    { id = "accent-editor", version = "0.3.33", title = "Make your own accent",
        body = "Make an accent of your own: start empty, or copy one like Dwarven and change it.\n\n"
            .. "Each change says what you write and what it becomes, as a whole word or phrase (\"you\" becomes \"ye\"), "
            .. "a word ending (\"ing\" becomes \"in'\") or a word beginning, and from which strength it's used. "
            .. "Try it at the bottom shows the result while you edit.\n\n"
            .. "Your accents can be used by all your characters, whatever their race. Like the others, they only "
            .. "change your words while you're In Character.",
        action = function() return "Open the Voice tab", function() UI.OpenProfile("voice") end end },
    { id = "backgrounds-places", version = "0.3.32", title = "More banner backgrounds",
        body = "The banner on Home can show far more of the game's own pictures: places such as the Scarlet Crusade, "
            .. "the dungeons, raids and battlegrounds, and every class's talent art, as well as the race pictures.\n\n"
            .. "Only pictures your game has are listed.",
        action = function() return "Choose a background", function() UI.OpenWindow("backgrounds") end end },
    { id = "no-profile", version = "0.3.31", title = "New characters start without a profile",
        body = "A new character, or one without a profile, no longer takes over another character's profile. It "
            .. "has none until you make one or pick one, and others see only its name.\n\n"
            .. "If a character picked up the wrong profile before, choose \"No profile\" in the profile menu.",
        action = function() return "Open your profile", function() UI.OpenProfile() end end },
    { id = "whispers-window", version = "0.3.28", title = "A window for whispers",
        body = "Whispers can have their own window, with a tab for each person. New whispers put a small dot on the "
            .. "RP button by your chat, and a count in the RP chat's title.\n\n"
            .. "Type /w and a name, or /r to answer, in the RP chat or the Whispers window. Names you know are "
            .. "suggested as you type, first and last name.",
        action = function()
            if RPF.db.settings.chatWhispers then
                return "Open Whispers", function() if RPF.Whispers then RPF.Whispers.Show() end end
            end
            return "Turn on the Whispers window", function()
                RPF.db.settings.chatWhispers = true
                local chat = Chat()
                if chat and chat.UpdateMode then chat.UpdateMode() end
                if RPF.Whispers then RPF.Whispers.Show() end
            end
        end },
    { id = "chat-commands", version = "0.3.26", title = "Party, raid and a Chat tab",
        body = "With \"Party and raid in RP chat\" on, the RP chat shows your group's messages and you can write to "
            .. "them with /p and /ra, like the game's chat. The box stays on what you picked until you switch.\n\n"
            .. "Every chat setting is now together on the Chat tab in Settings, with a list of the commands.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "chat-copy-clear", version = "0.3.29", title = "Copy, links and clearing",
        body = "Right-click a message in the RP chat to copy it. Links in messages (items, spells, quests, players) "
            .. "can be clicked like in the game's chat.\n\n"
            .. "\"Clear\" in the RP chat's title empties the log, after one more click to be sure.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "typing-everywhere", version = "0.3.21", title = "Typing indicator everywhere",
        body = "\"Kiri is typing...\" now also works when you write in the game's own chat box (say, emote, party "
            .. "and raid). While the RP chat is closed, a small bar under your chat shows who's typing. Drag it "
            .. "to move it.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "accents-forever", version = "0.3.21", title = "Accents made for Forever",
        body = "Accents are for the races in the game, and only your faction's: Dwarven, Gnomish and Kaldorei, or "
            .. "Orcish, Trollish, Forsaken and Tauren. Your own race's are listed first; a toggle on the Voice tab "
            .. "shows the others.\n\n"
            .. "Accents change your words only while you're In Character, and you see them as you type.",
        action = function() return "Open the Voice tab", function() UI.OpenProfile("voice") end end },
    { id = "rp-button", version = "0.3.24", title = "RP button on your chat",
        body = "A small \"RP\" button above your General chat tab opens and closes the RP chat. It can be turned off "
            .. "on the Chat tab in Settings.",
        action = nil },
}

-- Versions ---------------------------------------------------------------------------------------------

-- "0.3.10" > "0.3.9": compare number by number.
local function Newer(a, b)
    local function Parts(v)
        local t = {}
        for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local pa, pb = Parts(a), Parts(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x > y end
    end
    return false
end
WhatsNew.Newer = Newer

local function Read()
    RPF.db.whatsNewRead = RPF.db.whatsNewRead or {}
    return RPF.db.whatsNewRead
end

-- Items not opened yet (only ones that came in after you installed RP Forge count).
function WhatsNew.UnreadCount()
    local read, count = Read(), 0
    local since = RPF.db.whatsNewSince
    for _, note in ipairs(WhatsNew.NOTES) do
        if not read[note.id] and (not since or Newer(note.version, since)) then count = count + 1 end
    end
    return count
end

-- The panel ----------------------------------------------------------------------------------------------

local panel
local shown = {}   -- the notes in the list now
local selected = 1

local function Paint()
    local read = Read()
    for i, row in ipairs(panel.rows) do
        local note = shown[row.index]
        if note then
            local isSelected = row.index == selected
            if isSelected then
                UI.Backdrop(row, "selected", "accent")
            elseif row:IsMouseOver() then
                UI.Backdrop(row, "panelAlt", "panelAlt")
            else
                row:SetBackdrop(nil)
            end
            UI.SetTextColor(row.label, isSelected and "accent" or "text")
            row.dot:SetShown(not read[note.id] and note.isNew)
        end
    end
end

local function Select(index)
    local note = shown[index]
    if not note then return end
    selected = index
    Read()[note.id] = true
    panel.title:SetText(note.title)
    panel.version:SetText("Added in " .. note.version)
    panel.body:SetText(note.body)
    local label, run
    if note.action then label, run = note.action() end
    panel.action:SetShown(label ~= nil)
    if label then
        panel.action.label:SetText(label)
        panel.action:SetWidth(math.max(150, panel.action.label:GetStringWidth() + 30))
        panel.action.run = run
    end
    panel.prev:SetEnabled(index > 1)
    panel.next:SetEnabled(index < #shown)
    panel.position:SetText(index .. " of " .. #shown)
    Paint()
    if WhatsNew.OnUnreadChanged then WhatsNew.OnUnreadChanged() end
end

local ROW_HEIGHT = 26

local function Build()
    panel = CreateFrame("Frame", "RPForgeWhatsNew", UIParent)
    panel:SetAllPoints(UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel.themeKey = UI.themeKey
    tinsert(UISpecialFrames, "RPForgeWhatsNew") -- Esc closes it
    local shade = panel:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.6)

    local box = UI.Panel(panel, "window", "accent")
    box:SetSize(820, 500)
    box:SetPoint("CENTER")
    box:EnableMouse(true)
    local scale = math.min(1, (UIParent:GetWidth() - 40) / 820, (UIParent:GetHeight() - 40) / 500)
    if scale > 0 then box:SetScale(scale) end

    local eyebrow = UI.Text(box, "WHAT'S NEW", 10, "accent")
    eyebrow:SetPoint("TOPLEFT", 28, -22)
    panel.heading = UI.Text(box, "", 20, "text")
    panel.heading:SetPoint("TOPLEFT", eyebrow, "BOTTOMLEFT", 0, -6)
    panel.sub = UI.Text(box, "", 11, "muted")
    panel.sub:SetPoint("TOPLEFT", panel.heading, "BOTTOMLEFT", 0, -6)
    local close = CreateFrame("Button", nil, box)
    close:SetSize(28, 28)
    close:SetPoint("TOPRIGHT", -8, -8)
    close.label = UI.Text(close, "X", 14, "muted", "CENTER")
    close.label:SetPoint("CENTER")
    close:SetScript("OnEnter", function(self) UI.SetTextColor(self.label, "bad") end)
    close:SetScript("OnLeave", function(self) UI.SetTextColor(self.label, "muted") end)
    close:SetScript("OnClick", function() panel:Hide() end)
    UI.Divider(box, -96, 28)

    -- Left: the list, grouped by version.
    local list = UI.Panel(box, "panel", "border")
    list:SetPoint("TOPLEFT", 28, -112)
    list:SetPoint("BOTTOMLEFT", 28, 64)
    list:SetWidth(250)
    local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -14, 6)
    panel.listContent = CreateFrame("Frame", nil, scroll)
    panel.listContent:SetSize(226, 10)
    scroll:SetScrollChild(panel.listContent)
    UI.SkinScrollBar(scroll)
    panel.rows, panel.headers = {}, {}

    -- Right: the selected item.
    local right = CreateFrame("Frame", nil, box)
    right:SetPoint("TOPLEFT", list, "TOPRIGHT", 24, -4)
    right:SetPoint("BOTTOMRIGHT", -28, 64)
    panel.title = UI.Text(right, "", 18, "accent")
    panel.title:SetPoint("TOPLEFT", 0, 0)
    panel.title:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    panel.title:SetJustifyH("LEFT")
    panel.version = UI.Text(right, "", 10, "muted")
    panel.version:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
    panel.body = UI.Text(right, "", 13, "text")
    panel.body:SetPoint("TOPLEFT", panel.version, "BOTTOMLEFT", 0, -16)
    panel.body:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    panel.body:SetJustifyH("LEFT")
    panel.body:SetSpacing(4)
    panel.action = UI.Button(right, "", 180, 30, "primary")
    panel.action:SetPoint("BOTTOMLEFT", 0, 0)
    panel.action:SetScript("OnClick", function(self)
        panel:Hide()
        if self.run then RPF.SafeCall("what's new", self.run) end
    end)

    -- Bottom: the toggle, stepping, closing.
    panel.auto = UI.Toggle(box, "Show this after updates", nil,
        function() return RPF.db.settings.whatsNewAuto ~= false end,
        function(on) RPF.db.settings.whatsNewAuto = on end)
    panel.auto:SetPoint("BOTTOMLEFT", 28, 22)
    panel.auto:SetWidth(220)
    local done = UI.Button(box, "Close", 90, 26, "primary")
    done:SetPoint("BOTTOMRIGHT", -28, 18)
    done:SetScript("OnClick", function() panel:Hide() end)
    panel.next = UI.Button(box, "Next", 80, 26)
    panel.next:SetPoint("RIGHT", done, "LEFT", -12, 0)
    panel.next:SetScript("OnClick", function() Select(selected + 1) end)
    panel.prev = UI.Button(box, "Previous", 80, 26)
    panel.prev:SetPoint("RIGHT", panel.next, "LEFT", -6, 0)
    panel.prev:SetScript("OnClick", function() Select(selected - 1) end)
    panel.position = UI.Text(box, "", 10, "muted", "RIGHT")
    panel.position:SetPoint("RIGHT", panel.prev, "LEFT", -12, 0)
end

-- Fill the list: notes newer than `since` are marked new and come first; with onlyNew, only those.
local function Fill(since, onlyNew)
    shown = {}
    local read = Read()
    local installedAt = RPF.db.whatsNewSince
    for _, note in ipairs(WhatsNew.NOTES) do
        local isNew = since == nil and true or Newer(note.version, since)
        if installedAt and not Newer(note.version, installedAt) then isNew = false end
        if isNew or not onlyNew then
            note.isNew = isNew and not read[note.id]
            shown[#shown + 1] = note
        end
    end
    -- Newest version first (the list order breaks ties).
    local order = {}
    for i, note in ipairs(shown) do order[note] = i end
    table.sort(shown, function(a, b)
        if a.version ~= b.version then return Newer(a.version, b.version) end
        return order[a] < order[b]
    end)

    for _, row in ipairs(panel.rows) do row:Hide() end
    for _, header in ipairs(panel.headers) do header:Hide() end
    local y, lastVersion, headers = 0, nil, 0
    for i, note in ipairs(shown) do
        if note.version ~= lastVersion then
            lastVersion = note.version
            headers = headers + 1
            local header = panel.headers[headers]
            if not header then
                header = UI.Text(panel.listContent, "", 10, "muted")
                panel.headers[headers] = header
            end
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", 8, -y - 6)
            header:SetText("VERSION " .. note.version)
            header:Show()
            y = y + 24
        end
        local row = panel.rows[i]
        if not row then
            row = CreateFrame("Button", nil, panel.listContent, UI.BACKDROP_TEMPLATE)
            row:SetHeight(ROW_HEIGHT)
            row.dot = row:CreateTexture(nil, "OVERLAY")
            row.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
            row.dot:SetSize(7, 7)
            row.dot:SetPoint("LEFT", 8, 0)
            local a = UI.Color("accent")
            row.dot:SetVertexColor(a[1], a[2], a[3], 1)
            row.label = UI.Text(row, "", 12, "text")
            row.label:SetPoint("LEFT", 22, 0)
            row.label:SetPoint("RIGHT", -6, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            row:SetScript("OnEnter", Paint)
            row:SetScript("OnLeave", Paint)
            row:SetScript("OnClick", function(self) Select(self.index) end)
            panel.rows[i] = row
        end
        row.index = i
        row.label:SetText(note.title)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", panel.listContent, "RIGHT", 0, 0)
        row:Show()
        y = y + ROW_HEIGHT + 2
    end
    panel.listContent:SetHeight(math.max(10, y))
end

-- Open the panel. since: the version you came from (after an update), or nil for everything.
function WhatsNew.Show(since)
    if panel and panel.themeKey ~= UI.themeKey then
        panel:Hide()
        panel = nil
    end
    if not panel then Build() end
    Fill(since, since ~= nil)
    if #shown == 0 then Fill(nil, false) end
    panel.heading:SetText("RP Forge " .. RPF.VERSION)
    if since then
        local count = #shown
        panel.sub:SetText("Since you last played (" .. since .. "): " .. count .. (count == 1 and " new thing" or " new things") .. ".")
    else
        panel.sub:SetText("What's been added lately. Items with a dot are new to you.")
    end
    -- Start on the first one you haven't read.
    local first = 1
    for i, note in ipairs(shown) do
        if note.isNew then
            first = i
            break
        end
    end
    panel.auto:Refresh()
    panel:Show()
    Select(first)
end

function WhatsNew.Hide()
    if panel then panel:Hide() end
end

-- After an update ----------------------------------------------------------------------------------------

local pendingSince

RPF.Listen("UPDATED", function(previous)
    pendingSince = previous
end)

-- The version you started from: items up to it are never "new". A fresh install starts at its own
-- version (nothing pops up); someone updating starts at the version they came from. (UPDATED comes just
-- before DATA_READY.)
RPF.Listen("DATA_READY", function()
    if not RPF.db.whatsNewSince then RPF.db.whatsNewSince = pendingSince or RPF.VERSION end
end)

local waitingForCombat = false
local function ShowPending()
    if not pendingSince or RPF.db.settings.whatsNewAuto == false then return end
    local hasNew = false
    for _, note in ipairs(WhatsNew.NOTES) do
        if Newer(note.version, pendingSince) then hasNew = true end
    end
    if not hasNew then
        pendingSince = nil
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        waitingForCombat = true
        return
    end
    local since = pendingSince
    pendingSince = nil
    WhatsNew.Show(since)
end

RPF.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then C_Timer.After(4, ShowPending) end
end)
RPF.OnEvent("PLAYER_REGEN_ENABLED", function()
    if waitingForCombat then
        waitingForCombat = false
        C_Timer.After(2, ShowPending)
    end
end)

RPF.AddCommand("new", "Show what's new in RP Forge", function() WhatsNew.Show() end)
