-- RP Forge: the RP chat window.
--
-- A window of its own that shows only Say, Emote and Yell from people nearby (your normal chat is left
-- alone). Each message shows the speaker's portrait in a round frame, their roleplay name in its colour
-- and the time. Speech inside emotes is coloured like Say, and OOC text is dimmed: (OOC), ((OOC)) and lines
-- that start with OOC.
-- Two layouts (Settings > Chat): game style ("Kiri says: ...") or story style (Kiri: "...").
-- Whispers have their own window (Whispers.lua), which uses the same message rows.
-- The last messages are kept per character, so the window survives a reload.
local _, RPF = ...
local UI = RPF.UI
local Sharing = RPF.Sharing

local Chat = RPF.NewModule("RPChat")
RPF.RPChat = Chat

local MAX_MESSAGES = 200  -- rows a view shows
local MAX_STORED = 1000   -- messages kept in the log (the chat log window looks further back)
-- Messages in a row from the same person share one header (until someone else speaks, they switch
-- between Say/Emote/Yell, change target, or pause longer than this).
local GROUP_SECONDS = 15 * 60
local PORTRAIT = 46        -- the round portrait area at the left of a message
local EVENTS = {
    CHAT_MSG_SAY = "SAY", CHAT_MSG_YELL = "YELL", CHAT_MSG_EMOTE = "EMOTE", CHAT_MSG_TEXT_EMOTE = "TEXT_EMOTE",
    -- Only with "Party and raid in RP chat" on (Settings > General).
    CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY", CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_RAID_WARNING = "RAID_WARNING",
    -- Only with "Whispers in RP chat" on. WHISPER_INFORM is one you sent.
    CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_WHISPER_INFORM = "WHISPER_INFORM",
}
-- Kinds shown only when their setting is on, and the note after the name.
local GROUP_KINDS = {
    PARTY = " (party)", RAID = " (raid)", RAID_WARNING = " (raid warning)",
    WHISPER = " (whisper)", WHISPER_INFORM = " (whisper)",
}
local KIND_SETTING = {
    PARTY = "chatGroup", RAID = "chatGroup", RAID_WARNING = "chatGroup",
    WHISPER = "chatWhispers", WHISPER_INFORM = "chatWhispers",
}
local CIRCLE_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"

local Mentions = RPF.Mentions
local messages = {} -- { at, kind, sender, guid, text, language }
local window
-- A view is a scroll area of message rows: { scroll, content, rows, plain }. The RP chat window has one,
-- the Whispers window another (plain: headers show only the name).
local mainView = { rows = {} }

-- Colours and text ---------------------------------------------------------------------------------

local function TypeColor(kind)
    -- Light themes bring their own chat colours so text stays readable.
    local theme = UI.THEMES[UI.themeKey]
    -- (Game emotes and dice rolls read like emotes.)
    if kind == "TEXT_EMOTE" or kind == "ROLL" then kind = "EMOTE" end
    local own = theme and theme.chat and theme.chat[kind]
    if own then return own[1], own[2], own[3] end
    local info = ChatTypeInfo and ChatTypeInfo[kind]
    if info and info.r then return info.r, info.g, info.b end
    if kind == "YELL" then return 1, 0.25, 0.25 end
    if kind == "SAY" then return 1, 1, 1 end
    return 1, 0.5, 0.25
end

local function Hex(r, g, b)
    local function Byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x", Byte(r), Byte(g), Byte(b))
end

local function OOCColor() return UI.ColorCode("muted") end

-- On a light theme, very light colours (a white name) are darkened so they can be read.
local function Readable(r, g, b)
    local theme = UI.THEMES[UI.themeKey]
    if theme and theme.light and (0.3 * r + 0.59 * g + 0.11 * b) > 0.7 then
        return r * 0.55, g * 0.55, b * 0.55
    end
    return r, g, b
end

-- Speech in "quotes" gets the Say colour, and *actions* the Emote colour. OOC is dimmed: the whole line
-- when it starts with OOC ("OOC: brb"), otherwise anything in (brackets) or ((double brackets)). A * or (
-- left open runs to the end. Links are kept as they are (item names can have brackets).
local function PaintPlain(text)
    local out, pos = {}, 1
    local emoteHex = Hex(TypeColor("EMOTE"))
    local function Plain(s)
        -- An odd * out: from the last one to the end is an action still going.
        local open = ""
        local _, stars = s:gsub("%*", "")
        if stars % 2 == 1 then
            local at = s:match(".*()%*")
            open = emoteHex .. s:sub(at) .. "|r"
            s = s:sub(1, at - 1)
        end
        s = s:gsub("(%*[^%*]+%*)", emoteHex .. "%1|r") .. open
        s = s:gsub("(%b())", OOCColor() .. "%1|r")
        return (s:gsub("(%([^)]*)$", OOCColor() .. "%1|r"))
    end
    while true do
        local a, b = text:find("|H.-|h.-|h", pos)
        if not a then break end
        out[#out + 1] = Plain(text:sub(pos, a - 1))
        out[#out + 1] = text:sub(a, b)
        pos = b + 1
    end
    out[#out + 1] = Plain(text:sub(pos))
    return table.concat(out)
end

-- ooc: the whole line is out of character.
local function Decorate(text, kind, ooc)
    if ooc then return OOCColor() .. text .. "|r" end
    local sayHex = Hex(TypeColor("SAY"))
    if kind == "EMOTE" or kind == "TEXT_EMOTE" then
        text = text:gsub('(".-")', sayHex .. "%1|r")
        text = text:gsub("(\226\128\156.-\226\128\157)", sayHex .. "%1|r") -- “curly quotes”
    end
    return PaintPlain(text)
end

local function Style()
    return RPF.db.settings.chatStyle == "story" and "story" or "game"
end

-- The player's class token ("WARRIOR"...) from their GUID, or nil.
local function ClassOf(guid)
    if not guid or not GetPlayerInfoByGUID then return nil end
    local _, class = GetPlayerInfoByGUID(guid)
    return class
end

local function ShortName(name)
    return Ambiguate and Ambiguate(name or "", "none") or (name or "")
end

-- A roleplay name without a colour of its own is shown in the class colour (when the game knows it).
local function ClassColoured(name, guid)
    if name:find("|c%x%x%x%x%x%x%x%x") then return name end
    local class = ClassOf(guid)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and (Hex(Readable(c.r, c.g, c.b)) .. name .. "|r") or name
end

-- The speaker's roleplay name (with title and colour) or their character name in class colour.
local function SpeakerName(msg)
    local fields
    if msg.guid == UnitGUID("player") then
        fields = Sharing.BuildFields()
    else
        fields = Sharing.GetProfile(msg.sender) or Sharing.GetProfile(ShortName(msg.sender))
    end
    if fields and fields.NA and fields.NA ~= "" then
        local name = fields.NA
        if fields.PX and fields.PX ~= "" then
            -- Put the title inside the name's colour if the name is coloured.
            local colour, rest = name:match("^(|c%x%x%x%x%x%x%x%x)(.*)$")
            name = colour and (colour .. fields.PX .. " " .. rest) or (fields.PX .. " " .. name)
        end
        return ClassColoured(name, msg.guid), fields
    end
    local class = ClassOf(msg.guid)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local plain = ShortName(msg.sender)
    return c and (Hex(Readable(c.r, c.g, c.b)) .. plain .. "|r") or plain, fields
end

-- Who the speaker had targeted: their roleplay name if known, otherwise their name in class colour.
local function TargetName(msg)
    if not msg.target then return nil end
    local fields = Sharing.GetProfile(msg.target) or Sharing.GetProfile(ShortName(msg.target))
    if fields and fields.NA and fields.NA ~= "" then return ClassColoured(fields.NA, msg.targetGuid) end
    local class = ClassOf(msg.targetGuid)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local plain = ShortName(msg.target)
    return c and (Hex(Readable(c.r, c.g, c.b)) .. plain .. "|r") or plain
end

local function Header(msg, plain)
    local name = SpeakerName(msg)
    if plain then return name end
    local target = TargetName(msg)
    if target then name = name .. UI.ColorCode("muted") .. "  ->  |r" .. target end
    local r, g, b = TypeColor(msg.kind)
    local tail = ""
    if GROUP_KINDS[msg.kind] then
        tail = GROUP_KINDS[msg.kind] .. (Style() == "game" and ":" or "")
    elseif Style() == "game" then
        if msg.kind == "SAY" then tail = " says:" elseif msg.kind == "YELL" then tail = " yells:" end
    elseif msg.kind == "YELL" then
        tail = " (yelling)"
    end
    return name .. Hex(r, g, b) .. tail .. "|r"
end

local function Plain(text)
    return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- People in the chat ------------------------------------------------------------------------------

-- The units of your party or raid (not you).
local function GroupUnits()
    local list = {}
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do list[#list + 1] = "raid" .. i end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do list[#list + 1] = "party" .. i end
    end
    return list
end

-- { guid = true } for you and everyone in your group.
local groupGuids
local function GroupGuids()
    if groupGuids then return groupGuids end
    groupGuids = {}
    local me = UnitGUID("player")
    if me then groupGuids[me] = true end
    for _, unit in ipairs(GroupUnits()) do
        local guid = RPF.UnitGUID(unit)
        if guid then groupGuids[guid] = true end
    end
    return groupGuids
end

-- The colour someone's name is shown in: their roleplay name's colour, their class colour, or gold.
local function PersonColour(name, guid)
    local fields = Sharing.GetProfile(name) or Sharing.GetProfile(ShortName(name))
    local hex = fields and fields.NA and fields.NA:match("^|c%x%x(%x%x%x%x%x%x)")
    if hex then
        local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
        return Hex(Readable(r, g, b)), fields
    end
    local class = ClassOf(guid)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return Hex(Readable(c.r, c.g, c.b)), fields end
    return Hex(Readable(1, 0.82, 0)), fields
end

-- { word = colour } for the names of people in the chat and your group: first names, roleplay names and
-- nicknames. Worked out again when someone new speaks or a name arrives.
local nameColours
local seenSpeakers = {}
local function NamesChanged() nameColours = nil end
function Chat.NameColours()
    if nameColours then return nameColours end
    local set, seen = {}, {}
    local me = UnitGUID("player")
    local function Add(name, guid)
        if type(name) ~= "string" or name == "" or RPF.IsSecret(name) or guid == me then return end
        local key = ShortName(name):lower()
        if seen[key] then return end
        seen[key] = true
        local colour, fields = PersonColour(name, guid)
        Mentions.AddWords(set, ShortName(name):match("^(%S+)") or "", colour)
        if fields then
            Mentions.AddWords(set, fields.NA, colour)
            Mentions.AddWords(set, fields.NI, colour)
        end
    end
    for i = #messages, math.max(1, #messages - 300), -1 do
        local m = messages[i]
        Add(m.sender, m.guid)
        if m.target then Add(m.target, m.targetGuid) end
    end
    for _, unit in ipairs(GroupUnits()) do
        local guid = RPF.UnitGUID(unit)
        Add(guid and RPF.PlayerName(unit), guid)
    end
    nameColours = set
    return set
end

local function Body(msg, view)
    local text = msg.text or ""
    -- A line in an RP language: its [Language] tag apart (put back in its colour at the end), and the words you
    -- understand when RP Forge was told them.
    local L, tongueTag = RPF.Languages, nil
    if L and L.Enabled() then
        if msg.decoded then
            text, tongueTag = msg.decoded, msg.tongue
        else
            local body, tag = L.Untag(text)
            if tag and L.TagLanguage(tag) then
                text, tongueTag = body, tag
            elseif not tag and msg.guid ~= UnitGUID("player") and type(msg.text) == "string" and not RPF.IsSecret(msg.text) then
                -- A plain line in a language you don't fully know: scrambled with full immersion.
                text = L.Immerse(text, msg.kind, msg.languageId) or text
            end
        end
    end
    if msg.kind == "TEXT_EMOTE" then
        -- "Kiri waves at you." -> "waves at you." under Kiri's name.
        local short = ShortName(msg.sender)
        if short ~= "" and text:sub(1, #short) == short then text = strtrim(text:sub(#short + 1)) end
    end
    if msg.language and msg.language ~= "" and msg.language ~= GetDefaultLanguage("player") then
        text = "[" .. msg.language .. "] " .. text
    end
    -- A line that starts with OOC is dimmed whole, and isn't put in story quotes.
    local ooc = RPF.Accents and RPF.Accents.IsOOC and RPF.Accents.IsOOC(msg.text) or false
    if Style() == "story" and (msg.kind == "SAY" or msg.kind == "YELL") and not ooc then
        text = '"' .. text .. '"'
    end
    text = Decorate(text, msg.kind, ooc)
    -- "[RP item: ...]" as a link (Links.lua).
    if RPF.Links then text = RPF.Links.Render(text, msg.sender) end
    if tongueTag then text = L.ColourTag(tongueTag) .. " " .. text end
    -- Names in their colour; yours (not in your own messages or whispers) in the accent colour.
    local mentioned = false
    if Mentions.HighlightOn() then
        local mine = (msg.guid ~= UnitGUID("player") and not (view and view.plain)) and Mentions.MyNames() or nil
        text, mentioned = Mentions.Highlight(text, Chat.NameColours(), mine)
        if mine and not mentioned then mentioned = Mentions.HasPhrase(msg.text, mine) end
    end
    return text, mentioned
end

-- Portraits -------------------------------------------------------------------------------------

-- A unit the game can show right now for this player (target, mouseover, group, nameplates...).
local function FindUnit(guid)
    if not guid then return nil end
    for _, unit in ipairs({ "player", "target", "mouseover", "focus" }) do
        if RPF.UnitGUID(unit) == guid then return unit end
    end
    for i = 1, 4 do if RPF.UnitGUID("party" .. i) == guid then return "party" .. i end end
    for i = 1, 40 do if RPF.UnitGUID("raid" .. i) == guid then return "raid" .. i end end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
            local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            if unit and not RPF.IsSecret(unit) and RPF.UnitGUID(unit) == guid then return unit end
        end
    end
    return nil
end

-- The game's portrait if we can see them; otherwise their profile icon; otherwise a round class icon.
local function SetPortrait(row, msg, fields)
    local unit = FindUnit(msg.guid)
    -- Only one of the three pictures is shown. The masked (rounded) icon can't take tex coords, so the
    -- class icon, which needs them and is already round, has its own unmasked texture.
    row.portrait:Hide()
    row.icon:Hide()
    row.classIcon:Hide()
    if unit then
        SetPortraitTexture(row.portrait, unit)
        row.portrait:Show()
        return
    end
    if fields and fields.IC and fields.IC ~= "" then
        UI.SetIcon(row.icon, tonumber(fields.IC) or fields.IC)
        row.icon:Show()
        return
    end
    local class = ClassOf(msg.guid)
    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        row.classIcon:SetTexCoord(unpack(coords))
        row.classIcon:Show()
    else
        UI.SetIcon(row.icon, nil)
        row.icon:Show()
    end
end

-- Rows -------------------------------------------------------------------------------------------------

local function NewRow(view, msg, grouped)
    local row = CreateFrame("Frame", nil, view.content)
    row.msg, row.grouped, row.view = msg, grouped, view
    if not grouped then
        local holder = CreateFrame("Frame", nil, row)
        holder:SetSize(PORTRAIT, PORTRAIT)
        holder:SetPoint("TOPLEFT", 0, 0)
        -- A thin ring in the theme's accent colour, like the Home portrait: the game's round shape
        -- as a smooth accent disc, a dark disc just inside it, and the round picture on top.
        local DISC = 38
        local a, w = UI.Color("accent"), UI.Color("window")
        local ring = holder:CreateTexture(nil, "BACKGROUND")
        ring:SetTexture(CIRCLE_MASK)
        ring:SetSize(DISC, DISC)
        ring:SetPoint("TOPLEFT", 2, -2)
        ring:SetVertexColor(a[1], a[2], a[3], 1)
        local inner = holder:CreateTexture(nil, "BORDER")
        inner:SetTexture(CIRCLE_MASK)
        inner:SetSize(DISC - 4, DISC - 4)
        inner:SetPoint("CENTER", ring, "CENTER", 0, 0)
        inner:SetVertexColor(w[1], w[2], w[3], 1)
        row.portrait = holder:CreateTexture(nil, "ARTWORK")
        row.portrait:SetSize(DISC - 6, DISC - 6)
        row.portrait:SetPoint("CENTER", ring, "CENTER", 0, 0)
        row.icon = holder:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(DISC - 6, DISC - 6)
        row.icon:SetPoint("CENTER", ring, "CENTER", 0, 0)
        if row.icon.SetMask then row.icon:SetMask(CIRCLE_MASK) end
        row.classIcon = holder:CreateTexture(nil, "ARTWORK")
        row.classIcon:SetSize(DISC - 6, DISC - 6)
        row.classIcon:SetPoint("CENTER", ring, "CENTER", 0, 0)
        row.classIcon:SetTexture(CLASS_CIRCLES)
        row.header = UI.Text(row, "", 12, "text")
        row.header:SetPoint("TOPLEFT", PORTRAIT + 6, -4)
        row.header:SetWordWrap(false)
        row.time = UI.Text(row, "", 10, "muted", "RIGHT")
        row.time:SetPoint("TOPRIGHT", -4, -5)
        row.header:SetPoint("RIGHT", row.time, "LEFT", -8, 0)
    end
    -- Hover shows a faint band (and the time on grouped lines); a right-click opens a menu (copy, this
    -- person's messages, whisper, profile), so a left-click stays free for links in the message.
    row:EnableMouse(true)
    -- A message that mentions you: an accent band and a bar at its left.
    local ac = UI.Color("accent")
    row.mention = row:CreateTexture(nil, "BACKGROUND")
    row.mention:SetTexture(UI.WHITE)
    row.mention:SetPoint("TOPLEFT", PORTRAIT + 2, grouped and 1 or 0)
    row.mention:SetPoint("BOTTOMRIGHT", 0, -1)
    row.mention:SetVertexColor(ac[1], ac[2], ac[3], 0.10)
    row.mention:Hide()
    row.mentionBar = row:CreateTexture(nil, "BORDER")
    row.mentionBar:SetTexture(UI.WHITE)
    row.mentionBar:SetWidth(2)
    row.mentionBar:SetPoint("TOPLEFT", PORTRAIT + 2, grouped and 1 or 0)
    row.mentionBar:SetPoint("BOTTOMLEFT", PORTRAIT + 2, -1)
    row.mentionBar:SetVertexColor(ac[1], ac[2], ac[3], 0.9)
    row.mentionBar:Hide()
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetTexture(UI.WHITE)
    row.hover:SetPoint("TOPLEFT", PORTRAIT + 2, grouped and 1 or 0)
    row.hover:SetPoint("BOTTOMRIGHT", 0, -1)
    local tc = UI.Color("text")
    row.hover:SetVertexColor(tc[1], tc[2], tc[3], 0.06)
    row.hover:Hide()
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        if self.grouped then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:AddLine(date("%H:%M", self.msg.at), 0.9, 0.9, 0.9)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    row:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then Chat.MessageMenu(self) end
    end)
    -- Links work as in the game's chat: click to open (Shift-click to put it in your chat box), and
    -- pointing at an item shows its tooltip.
    if row.SetHyperlinksEnabled then row:SetHyperlinksEnabled(true) end
    row:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if type(link) == "string" and link:match("^rpfitem:") then return end -- RP Forge items: hover to see
        if SetItemRef then SetItemRef(link, text, button, self) end
    end)
    row:SetScript("OnHyperlinkEnter", function(self, link)
        local kind = type(link) == "string" and link:match("^(%a+):")
        if kind == "rpfitem" and RPF.Links then
            RPF.Links.ShowTooltip(self, link)
        elseif kind == "item" or kind == "spell" or kind == "enchant" or kind == "quest" or kind == "achievement" then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Show() else GameTooltip:Hide() end
        end
    end)
    row:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    row.body = UI.Text(row, "", 12, "text")
    row.body:SetSpacing(2)
    row.body:SetPoint("TOPLEFT", PORTRAIT + 6, grouped and 0 or -22)
    return row
end

-- Fill a row's texts (and the portrait the first time).
local function FillRow(row, firstTime)
    local msg = row.msg
    local r, g, b = TypeColor(msg.kind)
    row.body:SetTextColor(r, g, b, 1)
    local text, mentioned = Body(msg, row.view)
    row.body:SetText(text)
    row.mention:SetShown(mentioned)
    row.mentionBar:SetShown(mentioned)
    if not row.grouped then
        local _, fields = SpeakerName(msg)
        row.header:SetText(Header(msg, row.view.plain))
        row.time:SetText(date("%H:%M", msg.at))
        if firstTime then SetPortrait(row, msg, fields) end
    end
end

local function AtBottom(view)
    local scroll = view.scroll
    return scroll ~= nil and scroll:GetVerticalScroll() >= (scroll:GetVerticalScrollRange() - 4)
end

local function Layout(view, keepBottom)
    local scroll, content = view.scroll, view.content
    if not scroll then return end
    local width = math.max(200, scroll:GetWidth() - 4)
    content:SetWidth(width)
    local y = 6
    for i, row in ipairs(view.rows) do
        if not row.grouped and i > 1 then y = y + 8 end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetWidth(width)
        row.body:SetWidth(width - PORTRAIT - 12)
        local height = row.body:GetStringHeight() + (row.grouped and 2 or 24)
        if not row.grouped then height = math.max(height, PORTRAIT - 4) end
        row:SetHeight(height)
        y = y + height
    end
    content:SetHeight(y + 6)
    if keepBottom then
        C_Timer.After(0, function() scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()) end)
    end
end

local function GroupsWith(previous, msg)
    return previous and previous.guid == msg.guid and previous.kind == msg.kind and msg.kind ~= "TEXT_EMOTE"
        and previous.target == msg.target and (msg.at - previous.at) <= GROUP_SECONDS
end

local function AddRow(view, msg, previous)
    local row = NewRow(view, msg, GroupsWith(previous, msg))
    view.rows[#view.rows + 1] = row
    FillRow(row, true)
    -- Keep only as many rows as messages.
    while #view.rows > MAX_MESSAGES do
        local old = table.remove(view.rows, 1)
        old:Hide()
        old:SetParent(nil)
    end
end

-- A new, empty view inside parent. The caller places view.scroll.
function Chat.NewView(parent, plain)
    local view = { rows = {}, plain = plain }
    view.scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    view.content = CreateFrame("Frame", nil, view.scroll)
    view.content:SetSize(300, 10)
    view.scroll:SetScrollChild(view.content)
    UI.SkinScrollBar(view.scroll)
    view.scroll:EnableMouseWheel(true)
    return view
end

-- Show these messages in the view, in place of what it showed.
function Chat.ShowMessages(view, list)
    for _, row in ipairs(view.rows) do
        row:Hide()
        row:SetParent(nil)
    end
    view.rows = {}
    -- Only the last rows a view holds.
    local first = math.max(1, #list - MAX_MESSAGES + 1)
    local previous = list[first - 1]
    for i = first, #list do
        AddRow(view, list[i], previous)
        previous = list[i]
    end
    Layout(view, true)
end

-- One new message at the bottom (staying at the bottom if you were there).
function Chat.AddMessage(view, msg, previous)
    local wasBottom = AtBottom(view)
    AddRow(view, msg, previous)
    Layout(view, wasBottom)
end

-- Fill every row's texts again (the style changed, or names arrived).
function Chat.RefreshView(view)
    for _, row in ipairs(view.rows) do FillRow(row, false) end
    Layout(view, AtBottom(view))
end
Chat.LayoutView = Layout
Chat.TypeColor = TypeColor

-- Show every stored message again in the open windows.
function Chat.Refresh()
    NamesChanged()
    if window and window:IsShown() then Chat.RefreshView(mainView) end
    if RPF.Whispers then RPF.Whispers.Refresh() end
    if RPF.ChatLog then RPF.ChatLog.RefreshRows() end
end

-- The stored messages, oldest first (read only).
function Chat.Messages() return messages end
function Chat.MainRows() return mainView.rows end
Chat.ShortName = ShortName
Chat.Plain = Plain

-- A person's name as the chat shows it (roleplay name or class-coloured name), and without colours.
function Chat.DisplayName(sender, guid)
    local name = SpeakerName({ sender = sender, guid = guid })
    return name, Plain(name)
end

-- "Group only": the RP chat shows only you and the people in your party or raid.
local function GroupOnly() return RPF.db.settings.chatGroupOnly == true end
local function Shows(msg)
    return not GroupOnly() or (msg.guid ~= nil and GroupGuids()[msg.guid] == true)
end
local function Visible()
    if not GroupOnly() then return messages end
    local list = {}
    for _, msg in ipairs(messages) do if Shows(msg) then list[#list + 1] = msg end end
    return list
end
Chat.InGroup = function(guid) return guid ~= nil and GroupGuids()[guid] == true end

local function ShowMain()
    if window then Chat.ShowMessages(mainView, Visible()) end
end

function Chat.SetGroupOnly(on)
    RPF.db.settings.chatGroupOnly = on and true or false
    ShowMain()
    if window and window.UpdateFilter then window.UpdateFilter() end
end

-- Empty the RP chat log (whispers are kept: they have their own Clear).
function Chat.ClearLog()
    wipe(messages)
    NamesChanged()
    ShowMain()
    if RPF.ChatLog then RPF.ChatLog.Refresh() end
end

-- Sending -------------------------------------------------------------------------------------------

local MAX_LENGTH = 255
local MODE_LABELS = { SAY = "Say:", EMOTE = "Emote:", YELL = "Yell:", PARTY = "Party:", RAID = "Raid:" }
local MODE_HINTS = {
    SAY = "Say something.", EMOTE = "Emote.", YELL = "Yell.", PARTY = "Write to your party.",
    RAID = "Write to your raid.",
}
local PREFIXES = { ["/s "] = "SAY", ["/say "] = "SAY", ["/e "] = "EMOTE", ["/me "] = "EMOTE", ["/emote "] = "EMOTE",
    ["/y "] = "YELL", ["/yell "] = "YELL",
    -- Only with "Party and raid in RP chat" on.
    ["/p "] = "PARTY", ["/party "] = "PARTY", ["/ra "] = "RAID", ["/raid "] = "RAID" }
-- Only with "Whispers in RP chat" on: "/w Name text" whispers Name, "/r text" answers your last whisper.
local WHISPER_COMMANDS = { "/w ", "/whisper ", "/t ", "/tell " }
local REPLY_COMMANDS = { "/r ", "/reply " }
local GROUP_MODES = { PARTY = true, RAID = true }

local lastWhisperFrom  -- the last person who whispered you, for /r
local recentWhispers = {} -- people you whispered with lately, newest first (for /w suggestions)

local function RememberWhisper(name)
    if type(name) ~= "string" or RPF.IsSecret(name) or name == "" then return end
    for i = #recentWhispers, 1, -1 do
        if recentWhispers[i]:lower() == name:lower() then table.remove(recentWhispers, i) end
    end
    table.insert(recentWhispers, 1, name)
    while #recentWhispers > 10 do table.remove(recentWhispers) end
end

-- The mode the box sends in right now. Party and raid fall back to Say when you aren't in a group (and
-- come back when you are).
local function CurrentMode()
    local settings = RPF.db.settings
    local mode = settings.chatMode or "SAY"
    if not MODE_LABELS[mode] then return "SAY" end
    if GROUP_MODES[mode] and (not settings.chatGroup or not IsInGroup()) then return "SAY" end
    if mode == "RAID" and not IsInRaid() then return IsInGroup() and "PARTY" or "SAY" end
    return mode
end

-- The switch letters you can use now, for the hint in the empty box.
local function SwitchHint()
    local list = "/s /e /y"
    if RPF.db.settings.chatGroup then list = list .. " /p /ra" end
    if RPF.db.settings.chatWhispers then list = list .. " /w /r" end
    return list .. " to switch. Shift+Enter: new line."
end

-- Names have a space in them (first and last name), so a whisper's name ends where a name you know ends:
-- "/w Kiri Stormcrest hello" whispers Kiri Stormcrest "hello" once that name has been seen (whispers,
-- group, friends, guild, RP chat). While you type, it waits as long as a longer known name could still
-- follow. A name it doesn't know: type all of it and press Enter.
local function MatchWhisperName(rest, sending)
    local lower = rest:lower()
    local best, longer = nil, false
    for _, item in ipairs(Chat.WhisperSuggestions("", 200)) do
        local key = item.name:lower()
        if lower:sub(1, #key + 1) == key .. " " or (sending and lower == key) then
            if not best or #key > #best then best = item.name end
        elseif #key > #lower and key:sub(1, #lower) == lower then
            longer = true
        end
    end
    if sending then
        if best then return best, rest:sub(#best + 2) end
        local name = strtrim(rest)
        if name ~= "" then return name, "" end
        return
    end
    if best and not longer then return best, rest:sub(#best + 2) end
end

-- A command at the start of the text: returns the mode ("REPLY" for /r), whom to whisper, and the text
-- after it. Nothing when there's no command (or the name after /w isn't finished yet, see above).
local function ParseCommand(text, sending)
    if text:sub(1, 1) ~= "/" then return end
    local lower = text:lower()
    for prefix, mode in pairs(PREFIXES) do
        if lower:sub(1, #prefix) == prefix and (not GROUP_MODES[mode] or RPF.db.settings.chatGroup) then
            return mode, nil, text:sub(#prefix + 1)
        end
    end
    if not RPF.db.settings.chatWhispers then return end
    for _, prefix in ipairs(REPLY_COMMANDS) do
        if lower:sub(1, #prefix) == prefix then return "REPLY", nil, text:sub(#prefix + 1) end
    end
    for _, prefix in ipairs(WHISPER_COMMANDS) do
        if lower:sub(1, #prefix) == prefix then
            local name, rest = MatchWhisperName(text:sub(#prefix + 1), sending)
            if name then return "WHISPER", name, rest end
            return
        end
    end
end

-- Who /r answers: the last person who whispered you.
function Chat.ReplyTarget()
    if lastWhisperFrom then return lastWhisperFrom end
    if ChatEdit_GetLastTellTarget then
        local last = ChatEdit_GetLastTellTarget()
        if type(last) == "string" and not RPF.IsSecret(last) and last ~= "" then return last end
    end
end

-- Switch the box to a mode. Returns false (and says why) when it can't, and "moved" for a whisper: those
-- are written in the Whispers window, which opens on that person with the text so far.
local function SwitchMode(mode, target, rest)
    if mode == "REPLY" then
        target = Chat.ReplyTarget()
        if not target then
            RPF.Print("no one has whispered you yet.")
            return false
        end
        mode = "WHISPER"
    end
    if mode == "WHISPER" then
        RPF.Whispers.Open(target, rest)
        return "moved"
    end
    if mode == "PARTY" and not IsInGroup() then
        RPF.Print("you aren't in a party.")
        return false
    end
    if mode == "RAID" and not IsInRaid() then
        RPF.Print("you aren't in a raid.")
        return false
    end
    RPF.db.settings.chatMode = mode
    return true
end
Chat.ParseCommand = ParseCommand

-- "/w Kiri St" (a whisper command with the name being typed): returns the command and the name so far.
local function WhisperPartial(text)
    if not RPF.db.settings.chatWhispers then return end
    local lower = text:lower()
    for _, prefix in ipairs(WHISPER_COMMANDS) do
        if lower:sub(1, #prefix) == prefix then return prefix, text:sub(#prefix + 1) end
    end
end

-- Names for /w that start with what you typed, like the game's chat suggests: people you whispered with,
-- your group, online friends and guild, and people in the RP chat. Each with where it came from.
local MAX_SUGGESTIONS = 8
function Chat.WhisperSuggestions(partial, max)
    partial = (partial or ""):lower()
    max = max or MAX_SUGGESTIONS
    local list, seen = {}, {}
    local me, myName = (UnitName("player") or ""):lower(), (RPF.PlayerName("player") or ""):lower()
    local function Add(name, from)
        if #list >= max or type(name) ~= "string" or RPF.IsSecret(name) or name == "" then return end
        local short = Ambiguate and Ambiguate(name, "none") or name
        local key = short:lower()
        if seen[key] or key == me or key == myName or key:sub(1, #partial) ~= partial then return end
        seen[key] = true
        list[#list + 1] = { name = short, from = from }
    end
    for _, name in ipairs(recentWhispers) do Add(name, "whispered") end
    for _, unit in ipairs({ "target", "mouseover" }) do Add(RPF.PlayerName(unit), unit) end
    local raid = IsInRaid()
    for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do
        Add(RPF.PlayerName((raid and "raid" or "party") .. i), raid and "raid" or "party")
    end
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, C_FriendList.GetNumFriends() or 0 do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.connected then Add(info.name, "friend") end
        end
    end
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, GetNumGuildMembers() or 0 do
            local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
            if online then Add(name, "guild") end
        end
    end
    for i = #messages, 1, -1 do
        local msg = messages[i]
        if msg.guid ~= UnitGUID("player") then Add(msg.sender, "RP chat") end
        if msg.target and msg.kind == "WHISPER_INFORM" then Add(msg.target, "whispered") end
    end
    return list
end

-- Name suggestions for /w above a typing box: Up and Down pick, Tab or Enter (or a click) takes one, and
-- onTake(name) gets it. The owner calls list.Update() when the text changes, list.FocusLost() when the box
-- loses focus, and checks list:IsShown() before its own Enter and Escape.
function Chat.AttachSuggestions(box, anchor, onTake)
    local list = UI.Panel(anchor, "panel", "accent")
    list:SetFrameStrata("DIALOG")
    list:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 22)
    list:SetWidth(240)
    list:Hide()
    list.rows, list.items, list.selected = {}, {}, 1
    local function Paint()
        local accent = UI.Color("accent")
        for i, row in ipairs(list.rows) do
            row.band:SetVertexColor(accent[1], accent[2], accent[3], i == list.selected and 0.25 or 0)
        end
    end
    local function Row(i)
        local row = list.rows[i]
        if row then return row end
        row = CreateFrame("Button", nil, list)
        row:SetHeight(18)
        row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
        row:SetPoint("RIGHT", list, "RIGHT", -4, 0)
        row.band = row:CreateTexture(nil, "BACKGROUND")
        row.band:SetTexture(UI.WHITE)
        row.band:SetAllPoints()
        row.name = UI.Text(row, "", 12, "text")
        row.name:SetPoint("LEFT", 6, 0)
        row.from = UI.Text(row, "", 10, "muted", "RIGHT")
        row.from:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self)
            list.selected = self.index
            Paint()
        end)
        row:SetScript("OnClick", function(self) list.Take(self.index) end)
        list.rows[i] = row
        return row
    end
    -- Show the names that match what's typed after /w, or hide the list.
    function list.Update()
        local _, partial = WhisperPartial(box:GetText() or "")
        local items = partial and Chat.WhisperSuggestions(partial) or {}
        list.items = items
        if #items == 0 or not box:HasFocus() then
            list:Hide()
            return
        end
        if list.selected > #items then list.selected = 1 end
        for i, row in ipairs(list.rows) do row:SetShown(i <= #items) end
        for i, item in ipairs(items) do
            local row = Row(i)
            row.index = i
            row.name:SetText(item.name)
            row.from:SetText(item.from)
            row:Show()
        end
        list:SetHeight(8 + #items * 18)
        Paint()
        list:Show()
    end
    function list.Take(index)
        local item = list.items[index or list.selected]
        list:Hide()
        if item then onTake(item.name) end
    end
    -- Later, so a click on a name still lands.
    function list.FocusLost()
        C_Timer.After(0.2, function() if not box:HasFocus() then list:Hide() end end)
    end
    box:SetScript("OnTabPressed", function()
        if list:IsShown() then list.Take() end
    end)
    box:SetScript("OnArrowPressed", function(self, key)
        if not list:IsShown() or (key ~= "UP" and key ~= "DOWN") then return end
        -- The list is above the box, so Up goes up the list.
        list.selected = (list.selected - 1 + (key == "UP" and -1 or 1)) % #list.items + 1
        Paint()
        -- The arrow also moved the cursor: put it back at the end of the name.
        local length = #(self:GetText() or "")
        C_Timer.After(0, function() self:SetCursorPosition(length) end)
    end)
    return list
end

-- Where the typing indicator goes for the box: group modes tell the group.
local function TypingWhere(mode)
    if GROUP_MODES[mode] then return mode end
end

-- Split text into posts of at most 255 letters (or maxLength), at spaces, each ending in " (1/3)" when
-- there are several.
function Chat.SplitPost(text, maxLength)
    local MAX_LENGTH = maxLength or MAX_LENGTH
    -- (In brackets: gsub also gives the count, and strtrim would take that as the letters to trim, so "15 sec"
    -- lost its 1.)
    text = strtrim(((text or ""):gsub("[\r\n]+", " "):gsub("%s+", " ")))
    if text == "" then return {} end
    if #text <= MAX_LENGTH then return { text } end
    local parts
    for guess = 2, 50 do
        local room = MAX_LENGTH - #(" (" .. guess .. "/" .. guess .. ")")
        parts = {}
        local rest = text
        while #rest > room do
            local cut = rest:sub(1, room):match("^.*()%s") or (room + 1) -- last space that fits
            parts[#parts + 1] = strtrim(rest:sub(1, cut - 1))
            rest = strtrim(rest:sub(cut))
        end
        if rest ~= "" then parts[#parts + 1] = rest end
        if #parts <= guess then break end
    end
    for i, part in ipairs(parts) do parts[i] = part .. " (" .. i .. "/" .. #parts .. ")" end
    return parts
end

-- What a post becomes, ready to send: the accent, and the language you speak (Languages.lua), split into
-- posts. Each translated part is shared with RP Forge users who can hear it, so they can read it.
local TAG_ROOM = 30 -- "[Thalassian] " in front of each part
function Chat.SpeakParts(text, mode, target)
    local L = RPF.Languages
    local translating = L and L.Active() and L.SpeaksIn(mode) and L.Speaking() and not RPF.Accents.IsOOC(text)
    if not translating then return Chat.SplitPost(RPF.Accents.Apply(text, mode)) end
    local out = {}
    local function Accent(piece) return RPF.Accents.Apply(piece, "SAY") end
    for _, part in ipairs(Chat.SplitPost(text, MAX_LENGTH - TAG_ROOM)) do
        local wire, reveals = L.TranslatePost(part, mode, Accent)
        if wire then
            wire = L.Fit(wire, MAX_LENGTH)
            L.Share(wire, reveals, mode, target)
            out[#out + 1] = wire
        else
            out[#out + 1] = L.Fit(RPF.Accents.Apply(part, mode), MAX_LENGTH)
        end
    end
    return out
end

-- Send what's in the typing box. Called straight from the Enter key: outside instances the game only
-- lets addons post Say and Yell from a key press, so every part is sent right now, in order.
local MyTypingChanged -- defined with the typing indicator below
-- Game commands typed in the RP chat box ---------------------------------------------------------------

-- "/kneel" -> "KNEEL": the game's emote commands, in every language the client has.
local emoteTokens
local function EmoteToken(command)
    if hash_EmoteTokenList and hash_EmoteTokenList[command:upper()] then return hash_EmoteTokenList[command:upper()] end
    if not emoteTokens then
        emoteTokens = {}
        for i = 1, math.max(MAXEMOTEINDEX or 0, 1000) do
            local token = _G["EMOTE" .. i .. "_TOKEN"]
            if token then
                for j = 1, 10 do
                    local cmd = _G["EMOTE" .. i .. "_CMD" .. j]
                    if type(cmd) == "string" then emoteTokens[cmd:lower()] = token end
                end
            end
        end
    end
    return emoteTokens[command:lower()]
end

-- Run a slash command that isn't one of the RP chat's own: emotes (/kneel, /wave Kiri), and other game and
-- addon commands (/roll, /who, /rpf). Commands only the game itself may run (/cast, /target) are refused
-- with a hint. Returns true when the text was a command.
function Chat.RunSlash(text)
    local command, rest = (text or ""):match("^(/%S+)%s*(.-)%s*$")
    if not command or command:sub(1, 2) == "//" then return false end
    local upper = command:upper()
    local token = EmoteToken(command)
    if token then
        local perform = DoEmote or (C_ChatInfo and C_ChatInfo.PerformEmote)
        if perform then RPF.SafeCall("emote", perform, token, rest ~= "" and rest or nil) end
        return true
    end
    -- One of ours with nothing after it ("/e" and Enter): switch to it. Or one that is turned off.
    local lower = command:lower() .. " "
    local mode = PREFIXES[lower]
    if mode then
        if GROUP_MODES[mode] and not RPF.db.settings.chatGroup then
            RPF.Print("turn on \"Party and raid in RP chat\" in Settings > Chat to use " .. command .. " here.")
        else
            SwitchMode(mode)
            if window and window.ShowMode then window.ShowMode() end
        end
        return true
    end
    for _, list in ipairs({ WHISPER_COMMANDS, REPLY_COMMANDS }) do
        for _, prefix in ipairs(list) do
            if prefix == lower then
                RPF.Print("turn on \"Whispers window\" in Settings > Chat to use " .. command .. " here.")
                return true
            end
        end
    end
    if ChatFrame_ImportAllListsToHash then pcall(ChatFrame_ImportAllListsToHash) end
    if hash_SecureCmdList and hash_SecureCmdList[upper] then
        RPF.Print(command .. " only works in the game's chat box.")
        return true
    end
    local handler = hash_SlashCmdList and hash_SlashCmdList[upper]
    if not handler and SlashCmdList then
        -- Look through the commands addons and the game registered (SLASH_NAME1 = "/roll" ...).
        for name, fn in pairs(SlashCmdList) do
            for i = 1, 20 do
                local cmd = _G["SLASH_" .. name .. i]
                if not cmd then break end
                if cmd:upper() == upper then handler = fn break end
            end
            if handler then break end
        end
    end
    if handler then
        RPF.SafeCall(command, handler, rest, nil)
        return true
    end
    RPF.Print("unknown command " .. command .. ". (In the RP chat box: /s, /e, /y, game emotes like /kneel, and "
        .. "other game commands.)")
    return true
end

local function SendFromBox(box)
    local text = box:GetText() or ""
    local command, target, rest = ParseCommand(text, true)
    -- Any other /command (an emote, /roll ...) runs instead of being said.
    if not command and Chat.RunSlash(text) then
        box:SetText("")
        MyTypingChanged("")
        return
    end
    if command == "WHISPER" or command == "REPLY" then
        -- Whispers belong in the Whispers window: it opens on that person, and any text goes to them.
        local to = command == "REPLY" and Chat.ReplyTarget() or target
        if not to then
            RPF.Print("no one has whispered you yet.")
            return
        end
        box:SetText("")
        MyTypingChanged("")
        RPF.Whispers.Open(to, "")
        if strtrim(rest or "") ~= "" then RPF.Whispers.Send(to, rest) end
        return
    end
    if command then
        if not SwitchMode(command, target) then return end
        text = rest
        if window and window.ShowMode then window.ShowMode() end
    end
    local mode = CurrentMode()
    for _, part in ipairs(Chat.SpeakParts(text, mode)) do
        SendChatMessage(part, mode)
    end
    box:SetText("")
    MyTypingChanged("")
end

-- Typing indicator ------------------------------------------------------------------------------------
--
-- While you write in the RP chat box, RP Forge users near you get an invisible addon whisper ("T" with
-- "1"), repeated every few seconds while you keep typing, and "0" when the box is emptied. Their RP chat
-- shows "Kiri Stormcrest is typing..." above the box. It fades by itself if no update comes.
-- Near you = people you can see (target, mouseover, group, nameplates) or heard in the last 10 minutes,
-- and known to use RP Forge. Settings > General turns it off both ways.
-- The game's own chat box does the same for say and emote, and for party and raid it goes to the group
-- ("1P@<guid>": a letter after the 1 or 0 says where, then the sender's ID). With the RP chat closed, a bar under
-- the chat shows who is typing.

local TYPING_REPEAT = 6    -- seconds between "still typing" messages
local TYPING_TIMEOUT = 12  -- seconds before someone's "is typing" disappears without news
local TYPING_RECENT = 10 * 60
local TYPING_MAX_PEOPLE = 6
local typists = {}         -- typists[shortName] = { name = full sender, at = GetTime() }
local typingTicker
local myTyping = { on = false, sent = 0, where = nil }

local function TypingEnabled() return RPF.db.settings.typingIndicator ~= false end

-- Does this player use RP Forge? Heard on our addon channel, or their profile says so.
local function UsesRPForge(name)
    local vc = RPF.GetModule and RPF.GetModule("VersionCheck")
    if vc and vc.peers and vc.peers[ShortName(name)] then return true end
    if typists[ShortName(name)] then return true end
    local fields = Sharing.GetProfile(name)
    return fields and type(fields.VA) == "string" and fields.VA:find("RPForge/", 1, true) ~= nil
end

local function NearbyForgeUsers()
    -- (Also used by the dice roller: Chat.NearbyForgeUsers.)
    local out, seen = {}, { [ShortName(UnitName("player") or "")] = true }
    local function Add(name)
        if not name or name == "" or #out >= TYPING_MAX_PEOPLE then return end
        local short = ShortName(name)
        if seen[short] then return end
        seen[short] = true
        if UsesRPForge(name) then out[#out + 1] = name end
    end
    local function AddUnit(unit)
        Add(RPF.PlayerName(unit))
    end
    AddUnit("target")
    AddUnit("mouseover")
    AddUnit("focus")
    for i = 1, 40 do AddUnit("raid" .. i) end
    for i = 1, 4 do AddUnit("party" .. i) end
    local now = time()
    for i = #messages, 1, -1 do
        local m = messages[i]
        if now - (m.at or 0) > TYPING_RECENT then break end
        Add(m.sender)
    end
    for i = 1, 40 do AddUnit("nameplate" .. i) end
    return out
end

-- where: nil for the RP chat window, or "SAY", "EMOTE", "PARTY" or "RAID" from the game's chat box.
local WHERE_CODE = { SAY = "S", EMOTE = "E", PARTY = "P", RAID = "R" }
local WHERE_TEXT = { E = " an emote", P = " in party", R = " in raid" }

local function SendTyping(state, where)
    -- Your character's ID goes along, so your own message coming back (party, raid) is never shown: names
    -- can't be trusted for that on every client.
    local payload = state .. (where and WHERE_CODE[where] or "") .. "@" .. (UnitGUID("player") or "")
    if where == "PARTY" or where == "RAID" then
        RPF.Comm.Send("T", payload, where)
        return
    end
    for _, name in ipairs(NearbyForgeUsers()) do
        RPF.Comm.Send("T", payload, "WHISPER", name)
    end
end

-- Called whenever the text in your box changes because you typed.
-- where: nil for say, emote and yell, "PARTY" or "RAID" to tell the group; nothing is sent for whispers.
MyTypingChanged = function(text, where)
    if not TypingEnabled() then return end
    local typing = strtrim(text or "") ~= "" and where ~= "WHISPER"
    if myTyping.on and (not typing or myTyping.where ~= where) then
        myTyping.on = false
        SendTyping("0", myTyping.where)
    end
    if typing and (not myTyping.on or GetTime() - myTyping.sent >= TYPING_REPEAT) then
        myTyping.on, myTyping.sent, myTyping.where = true, GetTime(), where
        SendTyping("1", where)
    end
end

-- The game's chat box: say, emote, party and raid (slash commands being typed don't count).
local GAME_KINDS = {
    SAY = "SAY", EMOTE = "EMOTE", PARTY = "PARTY", PARTY_LEADER = "PARTY",
    RAID = "RAID", RAID_LEADER = "RAID", RAID_WARNING = "RAID",
}
local gameTyping = { where = nil, sent = 0 }

local function GameTypingStopped()
    if gameTyping.where then
        SendTyping("0", gameTyping.where)
        gameTyping.where = nil
    end
end

local function GameTypingChanged(editBox)
    if not TypingEnabled() then return end
    local text = strtrim(editBox:GetText() or "")
    local chatType = editBox:GetAttribute("chatType") or editBox.chatType
    local where = (text ~= "" and text:sub(1, 1) ~= "/") and GAME_KINDS[chatType] or nil
    if gameTyping.where and gameTyping.where ~= where then GameTypingStopped() end
    if where and (gameTyping.where ~= where or GetTime() - gameTyping.sent >= TYPING_REPEAT) then
        gameTyping.where, gameTyping.sent = where, GetTime()
        SendTyping("1", where)
    end
end

local function HookGameChat()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local box = _G["ChatFrame" .. i .. "EditBox"]
        if box and not box.rpfTyping then
            box.rpfTyping = true
            box:HookScript("OnTextChanged", function(self, userInput)
                if userInput then GameTypingChanged(self) end
            end)
            box:HookScript("OnEditFocusLost", GameTypingStopped)
            box:HookScript("OnHide", GameTypingStopped)
        end
    end
end
HookGameChat()

-- The bar under the game's chat that shows who is typing while the RP chat window is closed. Drag it to
-- move it; the place is remembered.
local bar
local function TypingBar(text)
    if text == "" then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        bar = UI.Panel(UIParent, "panel", "border")
        bar:SetHeight(22)
        bar:SetFrameStrata("MEDIUM")
        bar:SetClampedToScreen(true)
        bar:SetMovable(true)
        bar:EnableMouse(true)
        bar:RegisterForDrag("LeftButton")
        bar.text = UI.Text(bar, "", 11, "text")
        bar.text:SetPoint("LEFT", 8, 0)
        local pos = RPF.db.settings.typingBarPos
        if pos then
            bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        elseif ChatFrame1 then
            bar:SetPoint("TOPLEFT", ChatFrame1, "BOTTOMLEFT", -4, -34)
        else
            bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 90)
        end
        bar:SetScript("OnDragStart", function(self) self:StartMoving() end)
        bar:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relativePoint, x, y = self:GetPoint()
            RPF.db.settings.typingBarPos = { point, relativePoint, x, y }
        end)
        bar:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Typing")
            GameTooltip:AddLine("RP Forge users near you or in your group who are writing. Drag to move.", 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    bar.text:SetText(text)
    bar:SetWidth(bar.text:GetStringWidth() + 16)
    bar:Show()
end

local function TypingName(info)
    local fields = Sharing.GetProfile(info.name) or Sharing.GetProfile(ShortName(info.name))
    if fields and fields.NA and fields.NA ~= "" then return fields.NA end
    return ShortName(info.name)
end

local function ShowTyping()
    local now, names, only = GetTime(), {}, nil
    for short, info in pairs(typists) do
        if now - info.at > TYPING_TIMEOUT then
            typists[short] = nil
        else
            names[#names + 1] = TypingName(info)
            only = info
        end
    end
    table.sort(names)
    local text = ""
    if #names == 1 then
        text = names[1] .. UI.ColorCode("muted") .. " is typing" .. (WHERE_TEXT[only.where or ""] or "") .. "...|r"
    elseif #names == 2 then
        text = names[1] .. UI.ColorCode("muted") .. " and |r" .. names[2] .. UI.ColorCode("muted") .. " are typing...|r"
    elseif #names > 2 then
        text = UI.ColorCode("muted") .. "Several people are typing...|r"
    end
    -- In the RP chat window when it's open, otherwise in the bar under the game's chat.
    local inWindow = window ~= nil and window:IsShown()
    if window and window.typing then window.typing:SetText(inWindow and text or "") end
    TypingBar(inWindow and "" or text)
    if #names == 0 and typingTicker then
        typingTicker:Cancel()
        typingTicker = nil
    end
end

local function SomeoneTyping(sender, on, where)
    local short = ShortName(sender)
    if on then
        typists[short] = { name = sender, at = GetTime(), where = where ~= "" and where or nil }
        if not typingTicker then typingTicker = C_Timer.NewTicker(1, ShowTyping) end
    else
        typists[short] = nil
    end
    ShowTyping()
end

RPF.Comm.On("T", function(payload, sender)
    if not TypingEnabled() then return end
    if type(payload) ~= "string" then return end
    local state, where, guid = payload:match("^([01])(%u?)@?(.*)$")
    if not state then return end
    if guid ~= "" and guid == UnitGUID("player") then return end
    if ShortName(sender) == ShortName(UnitName("player") or "") then return end
    SomeoneTyping(sender, state == "1", where)
end)

-- The window -----------------------------------------------------------------------------------------

local function SavePosition()
    local point, _, relativePoint, x, y = window:GetPoint(1)
    RPF.db.chatWindow = { point = point, relativePoint = relativePoint, x = x, y = y, w = window:GetWidth(), h = window:GetHeight() }
end

local function Build()
    window = CreateFrame("Frame", "RPForgeChatWindow", UIParent, UI.BACKDROP_TEMPLATE)
    local saved = RPF.db.chatWindow or {}
    window:SetSize(saved.w or 460, saved.h or 380)
    if saved.point then
        window:SetPoint(saved.point, UIParent, saved.relativePoint or saved.point, saved.x or 0, saved.y or 0)
    else
        window:SetPoint("BOTTOMLEFT", 40, 260)
    end
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:SetResizable(true)
    if window.SetResizeBounds then window:SetResizeBounds(320, 220, 1000, 900) elseif window.SetMinResize then window:SetMinResize(320, 220) end
    window:EnableMouse(true)
    UI.Backdrop(window, "window", "border")
    window.themeKey = UI.themeKey

    local title = CreateFrame("Frame", nil, window)
    title:SetPoint("TOPLEFT", 1, -1)
    title:SetPoint("TOPRIGHT", -1, -1)
    title:SetHeight(24)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function() window:StartMoving() end)
    title:SetScript("OnDragStop", function() window:StopMovingOrSizing(); SavePosition() end)
    local name = UI.Text(title, "RP chat", 12, "accent")
    name:SetPoint("LEFT", 10, 0)
    local hint = UI.Text(title, "Say, Emote and Yell nearby", 10, "muted")
    hint:SetPoint("LEFT", name, "RIGHT", 10, 0)
    local close = CreateFrame("Button", nil, title)
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", 0, 0)
    close.label = UI.Text(close, "X", 13, "muted", "CENTER")
    close.label:SetPoint("CENTER")
    close:SetScript("OnEnter", function(self) UI.SetTextColor(self.label, "bad") end)
    close:SetScript("OnLeave", function(self) UI.SetTextColor(self.label, "muted") end)
    close:SetScript("OnClick", function() Chat.Hide() end)

    -- Cogwheel: opens Settings > Chat.
    local cog = CreateFrame("Button", nil, title)
    cog:SetSize(22, 24)
    cog:SetPoint("RIGHT", close, "LEFT", -2, 0)
    cog.icon = cog:CreateTexture(nil, "ARTWORK")
    cog.icon:SetTexture("Interface\\AddOns\\" .. RPF.ADDON .. "\\Media\\Settings")
    cog.icon:SetSize(14, 14)
    cog.icon:SetPoint("CENTER")
    local function TintCog(key)
        local c = UI.Color(key)
        cog.icon:SetVertexColor(c[1], c[2], c[3], 1)
    end
    TintCog("muted")
    cog:SetScript("OnEnter", function(self)
        TintCog("accent")
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Chat settings", 1, 0.82, 0.45)
        GameTooltip:AddLine("Opens Settings > Chat.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", function() TintCog("muted"); GameTooltip:Hide() end)
    cog:SetScript("OnClick", function() UI.OpenSettings("chat") end)

    -- Small text buttons in the title, right to left: Dice, Clear, and Whispers (with how many are unread).
    local function TitleButton(text, anchor, onClick, tip)
        local b = CreateFrame("Button", nil, title)
        b:SetHeight(24)
        b:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
        b.label = UI.Text(b, text, 11, "muted", "RIGHT")
        b.label:SetPoint("RIGHT", 0, 0)
        b:SetWidth(b.label:GetStringWidth() + 4)
        b:SetScript("OnEnter", function(self)
            UI.SetTextColor(self.label, "accent")
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(tip, 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            UI.SetTextColor(self.label, self.unread and "accent" or "muted")
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", onClick)
        return b
    end
    -- The dice roller.
    local dice = TitleButton("Dice", cog, function()
        if RPF.Dice then RPF.Dice.Toggle() end
    end, "Open the dice roller: roll with the game's /roll, and the total shows here for you and RP Forge users with you.")
    -- Clear asks once more in a small menu, so it can't happen by accident.
    local clear = TitleButton("Clear", dice, function(self)
        UI.ShowMenu(self, { { "Clear the RP chat log", function() Chat.ClearLog() end } })
    end, "Clear the messages in this window.")
    -- Everyone nearby, or only your group.
    local filter = TitleButton("Everyone", clear, function()
        Chat.SetGroupOnly(not GroupOnly())
    end, "Show everyone nearby, or only you and the people in your party or raid. Click to switch.")
    function window.UpdateFilter()
        local on = GroupOnly()
        filter.unread = on -- shown in the accent colour while on
        filter.label:SetText(on and "Group only" or "Everyone")
        UI.SetTextColor(filter.label, on and "accent" or "muted")
        filter:SetWidth(filter.label:GetStringWidth() + 4)
        local inGroup = IsInGroup and IsInGroup()
        hint:SetText(on and (inGroup and "Only your party or raid" or "Only your group (you're not in one)")
            or "Say, Emote and Yell nearby")
    end
    local whispers = TitleButton("Whispers", filter, function()
        if RPF.Whispers then RPF.Whispers.Toggle() end
    end, "Open or close the Whispers window.")
    -- The hint gives way to the buttons when the window is narrow.
    hint:SetWordWrap(false)
    hint:SetJustifyH("LEFT")
    function window.UpdateWhispers()
        whispers:SetShown(RPF.db.settings.chatWhispers == true)
        hint:SetPoint("RIGHT", whispers:IsShown() and whispers or filter, "LEFT", -8, 0)
        local unread = RPF.Whispers and RPF.Whispers.Unread() or 0
        whispers.unread = unread > 0
        whispers.label:SetText(unread > 0 and ("Whispers (" .. unread .. ")") or "Whispers")
        UI.SetTextColor(whispers.label, whispers.unread and "accent" or "muted")
        whispers:SetWidth(whispers.label:GetStringWidth() + 4)
    end
    window.UpdateWhispers()
    window.UpdateFilter()
    UI.Divider(window, -25, 1)

    mainView = Chat.NewView(window)
    local scroll = mainView.scroll
    scroll:SetPoint("TOPLEFT", 10, -32)
    -- The typing area at the bottom: a box that grows with the text. Start with /s, /e or /y to switch
    -- between Say, Emote and Yell, like the game's chat (and /p, /ra, /w Name and /r when party and raid or
    -- whispers are on in Settings); the box takes that chat colour.
    local input = CreateFrame("Frame", nil, window)
    input:SetPoint("BOTTOMLEFT", 8, 18)
    input:SetPoint("BOTTOMRIGHT", -8, 18)
    input:SetHeight(52)
    window.input = input

    local boxFrame = UI.Panel(input, "panelAlt", "border")
    boxFrame:SetAllPoints()
    local modeLabel = UI.Text(boxFrame, "", 12, "text")
    modeLabel:SetPoint("TOPLEFT", 8, -7)
    -- Above the box on the right: your accent (click to change it), and how many posts a long text makes.
    local accentButton = CreateFrame("Button", nil, input)
    accentButton:SetHeight(16)
    accentButton:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, 3)
    accentButton.label = UI.Text(accentButton, "", 11, "muted", "RIGHT")
    accentButton.label:SetPoint("RIGHT", 0, 0)
    accentButton:SetScript("OnClick", function(self) RPF.Accents.ShowMenu(self, true) end)
    accentButton:SetScript("OnEnter", function(self)
        UI.SetTextColor(self.label, "accent")
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Accent")
        GameTooltip:AddLine("Changes what you say and yell, and \"quoted\" words in emotes. Click to choose.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    accentButton:SetScript("OnLeave", function(self)
        UI.SetTextColor(self.label, "muted")
        GameTooltip:Hide()
    end)
    window.accentButton = accentButton
    -- Left of it: the language you speak (click to change it).
    local languageButton = CreateFrame("Button", nil, input)
    languageButton:SetHeight(16)
    languageButton:SetPoint("RIGHT", accentButton, "LEFT", -12, 0)
    languageButton.label = UI.Text(languageButton, "", 11, "muted", "RIGHT")
    languageButton.label:SetPoint("RIGHT", 0, 0)
    languageButton:SetScript("OnClick", function(self) RPF.Languages.ShowMenu(self) end)
    languageButton:SetScript("OnEnter", function(self)
        UI.SetTextColor(self.label, "accent")
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Language")
        GameTooltip:AddLine("What you say is spoken in this language while In Character. RP Forge users who know it read "
            .. "your words; others see the language. *Actions* and (OOC) stay as written. Click to choose.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    languageButton:SetScript("OnLeave", function(self)
        UI.SetTextColor(self.label, "muted")
        GameTooltip:Hide()
    end)
    window.languageButton = languageButton
    window.parts = UI.Text(input, "", 10, "muted", "RIGHT")
    window.parts:SetPoint("RIGHT", languageButton, "LEFT", -10, 0)
    local box = CreateFrame("EditBox", nil, boxFrame)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFont(UI.FONT, 12, "")
    box:SetPoint("TOPLEFT", modeLabel, "TOPRIGHT", 5, 1)
    box:SetPoint("BOTTOMRIGHT", -8, 6)
    box:SetMaxLetters(4000)
    window.box = box
    Chat.InputBox = function() return window and window.box end
    local placeholder = UI.Text(boxFrame, "", 11, "muted")
    placeholder:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
    placeholder:SetPoint("RIGHT", boxFrame, "RIGHT", -8, 0)
    placeholder:SetJustifyH("LEFT")
    placeholder:SetWordWrap(false)
    boxFrame:EnableMouse(true)
    boxFrame:SetScript("OnMouseDown", function() box:SetFocus() end)

    -- Colour the label, text and border for the current mode (full border while typing).
    local function ShowMode()
        local mode = CurrentMode()
        local r, g, b = TypeColor(mode)
        modeLabel:SetText(MODE_LABELS[mode])
        modeLabel:SetTextColor(r, g, b, 1)
        box:SetTextColor(r, g, b, 1)
        placeholder:SetText(MODE_HINTS[mode] .. " " .. SwitchHint())
        boxFrame:SetBackdropBorderColor(r, g, b, box:HasFocus() and 1 or 0.45)
        if window.UpdateCorner then window.UpdateCorner() end
    end
    window.ShowMode = ShowMode
    -- Bottom-right corner: your accent, and how many posts a long text becomes.
    function window.UpdateCorner()
        local text = box:GetText() or ""
        local count = #Chat.SplitPost(RPF.Accents.Apply(text, (CurrentMode())))
        local accent, active = RPF.Accents.Describe()
        window.accentButton.label:SetText("Accent: " .. (accent or "none") .. ((accent and not active) and " (off while not IC)" or ""))
        window.accentButton:SetWidth(window.accentButton.label:GetStringWidth() + 4)
        local L = RPF.Languages
        if L then
            local speaking = L.Speaking()
            if not L.Enabled() then
                window.languageButton.label:SetText("Languages: off")
            else
                window.languageButton.label:SetText("Speaking: " .. (speaking and L.Name(speaking) or "plainly")
                    .. ((speaking and not L.Active()) and " (off while not IC)" or ""))
            end
            window.languageButton:SetWidth(window.languageButton.label:GetStringWidth() + 4)
        end
        window.parts:SetText(count > 1 and (count .. " posts") or "")
    end
    ShowMode()

    -- Name suggestions for /w, above the box: taking one opens the Whispers window on that person.
    local suggest = Chat.AttachSuggestions(box, input, function(name)
        box:SetText("")
        SwitchMode("WHISPER", name, "")
    end)
    box:SetScript("OnEditFocusGained", ShowMode)
    box:SetScript("OnEditFocusLost", function()
        ShowMode()
        suggest.FocusLost()
    end)
    box:SetScript("OnEscapePressed", function(self)
        if suggest:IsShown() then
            suggest:Hide()
            return
        end
        self:ClearFocus()
    end)
    box:SetScript("OnEnterPressed", function(self)
        if IsShiftKeyDown() then
            self:Insert("\n")
            return
        end
        if suggest:IsShown() then
            suggest.Take()
            return
        end
        SendFromBox(self)
    end)
    box:SetScript("OnTextChanged", function(self, userInput)
        local text = self:GetText() or ""
        -- "/e " at the start switches to Emote (and so on); the command itself is removed.
        if userInput then
            local command, target, rest = ParseCommand(text, false)
            if command then
                local result = SwitchMode(command, target, rest)
                if result == "moved" then
                    self:SetText("")
                elseif result then
                    ShowMode()
                    self:SetText(rest)
                end
                return
            end
        end
        -- Your accent shows as you type: each word changes once it's finished.
        if userInput then
            local changed, cursor = RPF.Accents.ApplyTyping(text, self:GetCursorPosition(), (CurrentMode()))
            if changed then
                self:SetText(changed)
                self:SetCursorPosition(cursor)
                return
            end
        end
        placeholder:SetShown(text == "")
        window.UpdateCorner()
        suggest.Update()
        -- Grow from 2 to 6 lines as you type.
        local lines = math.max(2, math.min(6, math.ceil((self:GetHeight() > 0 and select(2, text:gsub("\n", "")) + 1) or 1)))
        local _, fontHeight = self:GetFont()
        local wanted = 14 + math.max(lines, math.ceil(((self.measure and self.measure:GetStringHeight()) or 0) / (fontHeight + 2))) * (fontHeight + 2)
        input:SetHeight(math.max(52, math.min(14 + 6 * (fontHeight + 2), wanted)))
    end)
    -- A hidden copy of the text to measure how many lines it wraps to.
    box.measure = input:CreateFontString(nil, "ARTWORK")
    box.measure:SetFont(UI.FONT, 12, "")
    box.measure:SetAlpha(0)
    box.measure:SetPoint("TOPLEFT", boxFrame, "TOPLEFT", 8, -6)
    box:HookScript("OnTextChanged", function(self)
        box.measure:SetWidth(math.max(50, boxFrame:GetWidth() - 16))
        box.measure:SetText(self:GetText() or "")
    end)

    window.typing = UI.Text(window, "", 11, "text")
    window.typing:SetPoint("BOTTOMLEFT", input, "TOPLEFT", 2, 5)
    window.typing:SetPoint("RIGHT", window.parts, "LEFT", -10, 0)
    window.typing:SetJustifyH("LEFT")
    window.typing:SetWordWrap(false)
    box:HookScript("OnTextChanged", function(self, userInput)
        if userInput then MyTypingChanged(self:GetText(), TypingWhere((CurrentMode()))) end
    end)

    scroll:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", -18, 22)

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() window:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() window:StopMovingOrSizing(); SavePosition(); Layout(mainView, true) end)
    window:SetScript("OnSizeChanged", function() Layout(mainView, false) end)
    if window.SetResizeBounds then window:SetResizeBounds(320, 300, 1000, 900) elseif window.SetMinResize then window:SetMinResize(320, 300) end

    Chat.ShowMessages(mainView, Visible())
end

function Chat.Show()
    if window and window.themeKey ~= UI.themeKey then
        window:Hide()
        window = nil
    end
    if not window then Build() end
    window:Show()
    ShowTyping()
    RPF.db.settings.chatOpen = true
    Chat.mentionsUnread = 0
    if Chat.UpdateUnread then Chat.UpdateUnread() end
    if window.UpdateWhispers then window.UpdateWhispers() end
    Chat.RefreshView(mainView)
    Layout(mainView, true)
end

function Chat.Hide()
    if window then window:Hide() end
    RPF.db.settings.chatOpen = false
end

function Chat.Toggle()
    if window and window:IsShown() then Chat.Hide() else Chat.Show() end
end
RPForge_ToggleChat = Chat.Toggle -- for the key binding

-- Copying ------------------------------------------------------------------------------------------------

-- The game can't put text on the clipboard itself, so the text opens selected in a box: Ctrl+C copies it
-- and closes the box.
local copyFrame
function Chat.CopyMessage(msg)
    if not copyFrame then
        copyFrame = UI.Panel(UIParent, "window", "accent")
        copyFrame:SetSize(420, 86)
        copyFrame:SetFrameStrata("DIALOG")
        copyFrame:SetClampedToScreen(true)
        copyFrame:EnableMouse(true)
        local title = UI.Text(copyFrame, "COPY MESSAGE", 10, "muted")
        title:SetPoint("TOPLEFT", 12, -10)
        copyFrame.box = UI.EditBox(copyFrame, 396, 26)
        copyFrame.box:SetPoint("TOPLEFT", 12, -28)
        copyFrame.box:SetMaxLetters(0)
        local hint = UI.Text(copyFrame, "Ctrl+C to copy, Esc to close.", 10, "muted")
        hint:SetPoint("TOPLEFT", copyFrame.box, "BOTTOMLEFT", 0, -7)
        local box = copyFrame.box
        box:SetScript("OnEscapePressed", function() copyFrame:Hide() end)
        box:SetScript("OnEnterPressed", function() copyFrame:Hide() end)
        box:HookScript("OnEditFocusLost", function() copyFrame:Hide() end)
        -- Read only: typing puts the message back.
        box:HookScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(copyFrame.text or "")
                self:HighlightText()
            end
        end)
        box:SetScript("OnKeyDown", function(self, key)
            if key == "C" and IsControlKeyDown() then C_Timer.After(0, function() copyFrame:Hide() end) end
        end)
    end
    copyFrame.text = msg.text or ""
    copyFrame:ClearAllPoints()
    if window and window:IsShown() then
        copyFrame:SetPoint("CENTER", window, "CENTER", 0, 0)
    else
        copyFrame:SetPoint("CENTER")
    end
    copyFrame:Show()
    copyFrame.box:SetText(copyFrame.text)
    copyFrame.box:SetFocus()
    copyFrame.box:HighlightText()
    copyFrame.box:SetCursorPosition(0)
    copyFrame.box:HighlightText()
end

-- The message menu -----------------------------------------------------------------------------------------

-- The menu opens at the mouse: a small frame there to hang it on.
local cursorAnchor
local function AtCursor()
    if not cursorAnchor then
        cursorAnchor = CreateFrame("Frame", nil, UIParent)
        cursorAnchor:SetSize(1, 1) -- the menu takes the width its items need
    end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    cursorAnchor:ClearAllPoints()
    cursorAnchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    return cursorAnchor
end

function Chat.WhisperTo(name)
    if RPF.db.settings.chatWhispers and RPF.Whispers then
        RPF.Whispers.Open(name)
    elseif ChatFrame_SendTell then
        ChatFrame_SendTell(ShortName(name))
    end
end

-- Right-click on a message: copy it, show only this person's messages (or this conversation), whisper
-- them, or open their profile.
function Chat.MessageMenu(row)
    local msg = row.msg
    local mine = msg.guid == UnitGUID("player")
    local _, who = Chat.DisplayName(msg.sender, msg.guid)
    local items = { { "Copy message", function() Chat.CopyMessage(msg) end } }
    if not row.view.plain and RPF.ChatLog then
        items[#items + 1] = { mine and "My messages" or ("Messages from " .. who), function()
            RPF.ChatLog.Open({ msg.sender })
        end }
        if msg.target then
            local _, to = Chat.DisplayName(msg.target, msg.targetGuid)
            items[#items + 1] = { "Conversation with " .. (mine and to or (who .. " and " .. to)), function()
                RPF.ChatLog.Open({ msg.sender, msg.target }, true)
            end }
        end
    end
    if not mine then
        items[#items + 1] = "-"
        if not row.view.plain then
            items[#items + 1] = { "Whisper " .. who, function() Chat.WhisperTo(msg.sender) end }
        end
        -- Inspect, and Add to (or Remove from) the Journal.
        if RPF.Journal then
            for _, item in ipairs(RPF.Journal.MenuItems(msg.sender)) do items[#items + 1] = item end
        elseif UI.ViewProfile then
            items[#items + 1] = { "View profile", function() UI.ViewProfile(msg.sender) end }
        end
    end
    UI.ShowMenu(AtCursor(), items)
end

-- Button on the game's chat ------------------------------------------------------------------------------

-- A small "RP" button above the General chat tab: opens and closes the RP chat.
local chatButton
local function UnreadWhispers()
    return (RPF.db.settings.chatWhispers and RPF.Whispers and RPF.Whispers.Unread()) or 0
end

function Chat.UpdateChatButton()
    local wanted = RPF.db.settings.chatButton ~= false and ChatFrame1 ~= nil
    if not wanted then
        if chatButton then chatButton:Hide() end
        return
    end
    if not chatButton then
        chatButton = UI.Button(UIParent, "RP", 30, 20)
        -- Just above the General tab, clear of the tab row.
        if ChatFrame1Tab then
            chatButton:SetPoint("BOTTOMLEFT", ChatFrame1Tab, "TOPLEFT", 4, 2)
        else
            chatButton:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, 30)
        end
        chatButton:SetFrameStrata("MEDIUM")
        -- A small dot in the corner while whispers are unread; a click then opens the Whispers window.
        chatButton.dot = chatButton:CreateTexture(nil, "OVERLAY")
        chatButton.dot:SetTexture(CIRCLE_MASK)
        chatButton.dot:SetSize(9, 9)
        chatButton.dot:SetPoint("TOPRIGHT", 3, 3)
        function chatButton.UpdateDot()
            local a = UI.Color("accent")
            chatButton.dot:SetVertexColor(a[1], a[2], a[3], 1)
            chatButton.dot:SetShown(UnreadWhispers() > 0 or (Chat.mentionsUnread or 0) > 0)
        end
        chatButton:SetScript("OnClick", function()
            if UnreadWhispers() > 0 then RPF.Whispers.Show() else Chat.Toggle() end
        end)
        chatButton:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("RP chat")
            local unread = UnreadWhispers()
            if unread > 0 then
                GameTooltip:AddLine(unread .. (unread == 1 and " unread whisper" or " unread whispers")
                    .. ". Click to read.", 1, 0.82, 0.45, true)
            elseif (Chat.mentionsUnread or 0) > 0 then
                local n = Chat.mentionsUnread
                GameTooltip:AddLine("You were mentioned " .. (n == 1 and "once" or (n .. " times"))
                    .. ". Click to open the RP chat.", 1, 0.82, 0.45, true)
            else
                GameTooltip:AddLine("Click to open or close the RP chat window.", 0.9, 0.9, 0.9, true)
            end
            GameTooltip:Show()
        end)
        chatButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    chatButton:Refresh()
    chatButton.UpdateDot()
    chatButton:Show()
end

-- Whispers were read or arrived: the count in the title and the dot on the RP button.
function Chat.UpdateUnread()
    if window and window.UpdateWhispers then window.UpdateWhispers() end
    if chatButton then chatButton.UpdateDot() end
end

-- Receiving ----------------------------------------------------------------------------------------------

local lastAsked = {}
local function OnChat(event, text, sender, language, _, _, _, _, _, _, languageId, _, guid)
    if not RPF.char then return end
    local kind = EVENTS[event]
    -- In some places (dungeons, raids) the game hides who is speaking: their character id, sometimes their name,
    -- are secret values, which can't be compared or used as keys. A hidden id: the line shows without it.
    if RPF.IsSecret(guid) or type(guid) ~= "string" then guid = nil end
    local known = type(sender) == "string" and not RPF.IsSecret(sender)
    local secretText = RPF.IsSecret(text)
    local me = RPF.UnitGUID("player")
    local mine = guid ~= nil and guid == me
    -- A hidden name or text: the game's chat window still shows the line; the RP chat can't (it needs the name
    -- for colours, highlights and menus).
    if not known or secretText then return end
    if kind == "WHISPER" and type(sender) == "string" and not RPF.IsSecret(sender) then lastWhisperFrom = sender end
    if kind == "WHISPER" or kind == "WHISPER_INFORM" then RememberWhisper(sender) end
    if KIND_SETTING[kind] and not RPF.db.settings[KIND_SETTING[kind]] then return end
    local msg = { at = time(), kind = kind, sender = sender, guid = guid, text = text, language = language,
        languageId = (type(languageId) == "number" and not RPF.IsSecret(languageId)) and languageId or nil }
    -- A line in an RP language: the words you understand (Languages.lua), when RP Forge was told them.
    if RPF.Languages and not secretText then msg.decoded, msg.tongue = RPF.Languages.Decode(text, mine) end
    if kind == "WHISPER_INFORM" then
        -- A whisper you sent: you are the speaker, the other person is who it went to.
        msg.sender, msg.guid = RPF.PlayerName("player") or UnitName("player"), me
        msg.target, msg.targetGuid = sender, guid
    elseif kind ~= "WHISPER" then
        -- Whom were they speaking to? Only known when the game can see the speaker (you, your target,
        -- mouseover, group or nameplates): then their target is "<unit>target".
        local unit = FindUnit(guid)
        local targetUnit = unit and (unit == "player" and "target" or (unit .. "target"))
        local targetGuid = targetUnit and RPF.UnitGUID(targetUnit)
        if targetGuid and targetGuid ~= guid then
            msg.target = Sharing.MergedName(targetUnit) or RPF.PlayerName(targetUnit)
            msg.targetGuid = targetGuid
        end
    end
    if kind ~= "WHISPER_INFORM" and known and typists[ShortName(sender)] then SomeoneTyping(sender, false) end
    -- Ask new speakers for their name card, at most once a minute each.
    if known and not mine and (GetTime() - (lastAsked[sender] or -100)) > 60 then
        lastAsked[sender] = GetTime()
        Sharing.RequestTooltip(sender)
    end
    -- Whispers have their own window, one tab per person (sender is the other person either way).
    if kind == "WHISPER" or kind == "WHISPER_INFORM" then
        if RPF.Whispers and known then RPF.Whispers.Add(msg, sender) end
        return
    end
    -- Someone new: their name can be highlighted from now on.
    local speakerKey = known and ShortName(sender):lower()
    if speakerKey and not seenSpeakers[speakerKey] then
        seenSpeakers[speakerKey] = true
        NamesChanged()
    end
    -- Mentioned you: a sound, and a dot on the RP button while the RP chat is closed.
    if not mine and not secretText and Mentions.MentionsMe(text) then
        -- Kept for /rpf mentions: why the last ping happened.
        Chat.lastPing = { at = time(), sender = sender, text = text, why = Mentions.Why(text) }
        Mentions.PlaySound()
        if not (window and window:IsShown()) then
            Chat.mentionsUnread = (Chat.mentionsUnread or 0) + 1
            Chat.UpdateUnread()
        end
    end
    messages[#messages + 1] = msg
    while #messages > MAX_STORED do table.remove(messages, 1) end
    if window and Shows(msg) then
        local last = mainView.rows[#mainView.rows]
        Chat.AddMessage(mainView, msg, last and last.msg)
    end
    if RPF.ChatLog then RPF.ChatLog.OnMessage(msg) end
end

for event in pairs(EVENTS) do
    RPF.OnEvent(event, function(...) OnChat(event, ...) end)
end

-- A line RP Forge adds itself (a dice roll, from you or from an RP Forge user nearby): kept and shown like
-- the others. msg = { kind = "ROLL", sender, guid, text }.
function Chat.AddLocal(msg)
    if not RPF.char then return end
    msg.at = msg.at or time()
    messages[#messages + 1] = msg
    while #messages > MAX_STORED do table.remove(messages, 1) end
    if window and Shows(msg) then
        local last = mainView.rows[#mainView.rows]
        Chat.AddMessage(mainView, msg, last and last.msg)
    end
    if RPF.ChatLog then RPF.ChatLog.OnMessage(msg) end
end

RPF.Listen("LANGUAGES_CHANGED", function()
    if window and window.UpdateCorner then window.UpdateCorner() end
    -- On or off, a tag colour, a language learned: the lines show it.
    if window and window:IsShown() then Chat.Refresh() end
end)

-- The words of a line in an RP language came after the line: show them now.
RPF.Listen("LANGUAGE_HEARD", function(key)
    local L = RPF.Languages
    local changed = false
    for i = #messages, math.max(1, #messages - 30), -1 do
        local m = messages[i]
        if not m.decoded and type(m.text) == "string" and not RPF.IsSecret(m.text) and L.Key((L.Untag(m.text))) == key then
            m.decoded, m.tongue = L.Decode(m.text, m.guid == UnitGUID("player"))
            if m.decoded then changed = true end
        end
    end
    if changed then Chat.Refresh() end
end)

-- Names arrive after the first message: show them as soon as they do.
local refreshPending = false
RPF.Listen("PERSON_UPDATED", function()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0.5, function()
        refreshPending = false
        Chat.Refresh()
    end)
end)
RPF.Listen("PROFILE_CHANGED", function()
    if window and window:IsShown() then
        Chat.Refresh()
        if window.UpdateCorner then window.UpdateCorner() end
    end
end)

-- Joining or leaving a group changes where Party and Raid go.
-- It also changes who "Group only" shows, and whose names are highlighted.
RPF.OnEvent("GROUP_ROSTER_UPDATE", function()
    groupGuids = nil
    NamesChanged()
    if window and window.ShowMode then window.ShowMode() end
    if window and window.UpdateFilter then window.UpdateFilter() end
    if GroupOnly() then ShowMain() end
end)

-- Your names or the highlight setting changed.
RPF.Listen("MENTIONS_CHANGED", function() Chat.Refresh() end)

-- Settings can turn party and raid or whispers on and off: show the right mode and hint.
function Chat.UpdateMode()
    if window and window.ShowMode then window.ShowMode() end
    if not RPF.db.settings.chatWhispers and RPF.Whispers then RPF.Whispers.Hide() end
    Chat.UpdateUnread()
end

RPF.Listen("DATA_READY", function()
    RPF.char.chatLog = RPF.char.chatLog or {}
    messages = RPF.char.chatLog
end)

function Chat:OnLogin()
    if RPF.db.settings.chatOpen then C_Timer.After(1, Chat.Show) end
    Chat.UpdateChatButton()
end

RPF.Listen("THEME_CHANGED", function()
    if chatButton then chatButton:Refresh() end
    if not window then return end
    local wasShown = window:IsShown()
    window:Hide()
    window = nil
    if wasShown then Chat.Show() end
end)

RPF.AddCommand("chat", "Open or close the RP chat window", function() Chat.Toggle() end)
RPF.AddCommand("mentions", "The names the RP chat pings you for, and why it last did", function()
    local names = {}
    for word in pairs(Mentions.MyNames()) do names[#names + 1] = word end
    table.sort(names)
    RPF.Print("you're pinged for: " .. (#names > 0 and table.concat(names, ", ") or "nothing")
        .. (Mentions.IsAutomatic() and " (worked out from your profile)" or " (your own list)") .. ".")
    local p = Chat.lastPing
    if p then
        RPF.Print("last ping " .. date("%H:%M", p.at) .. ", from " .. ShortName(p.sender) .. ": \"" .. tostring(p.text):sub(1, 80)
            .. "\" matched " .. tostring(p.why or "nothing (that's a bug: please tell us)") .. ".")
    else
        RPF.Print("no pings yet this session.")
    end
end)
RPF.AddCommand("clearchat", "Clear the RP chat log", function()
    Chat.ClearLog()
    RPF.Print("RP chat log cleared.")
end)

BINDING_HEADER_RPFORGE = "RP Forge"
BINDING_NAME_RPFORGE_TOGGLE_CHAT = "Open or close RP chat"
BINDING_NAME_RPFORGE_TOGGLE_WINDOW = "Open or close RP Forge"
RPForge_ToggleWindow = function() UI.ToggleWindow() end

Chat.NearbyForgeUsers = NearbyForgeUsers
