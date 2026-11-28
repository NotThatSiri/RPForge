-- RP Forge: the chat log window.
--
-- Shows the RP chat log for one person or a few: right-click a message and pick "Messages from ..." or
-- "Conversation with ...". "+ Add person" puts more people in; click a name to take them out. With nobody
-- picked it shows everyone, so the search alone can be used.
-- "Messages to them too" also shows what others said to them (with them targeted). The search keeps
-- only messages with those words. It looks through the whole kept log (the last 1000 messages), and new
-- messages that fit appear as they come.
local _, RPF = ...
local UI = RPF.UI

local Log = {}
RPF.ChatLog = Log

local MAX_PICK = 15 -- people offered by "+ Add person"
local state = { people = {}, order = {}, toThem = false, search = "" }
local frame, view

local function Chat() return RPF.RPChat end
local function Key(name) return (Chat().ShortName(name) or ""):lower() end

local function Matches(msg)
    if #state.order > 0 then
        local ok = state.people[Key(msg.sender)]
            or (state.toThem and msg.target and state.people[Key(msg.target)])
        if not ok then return false end
    end
    if state.search ~= "" then
        local text = Chat().Plain(msg.text or ""):lower()
        if not text:find(state.search, 1, true) then return false end
    end
    return true
end

local function Filtered()
    local list = {}
    for _, msg in ipairs(Chat().Messages()) do if Matches(msg) then list[#list + 1] = msg end end
    return list
end

-- People ---------------------------------------------------------------------------------------------

local function AddPerson(name)
    local key = Key(name)
    if key == "" or state.people[key] then return end
    state.people[key] = true
    state.order[#state.order + 1] = { key = key, name = name }
end

local function RemovePerson(key)
    state.people[key] = nil
    for i, person in ipairs(state.order) do
        if person.key == key then table.remove(state.order, i) break end
    end
end

-- Everyone in the log not picked yet, the most recent speakers first.
local function Others()
    local list, seen = {}, {}
    local messages = Chat().Messages()
    for i = #messages, 1, -1 do
        local msg = messages[i]
        local key = Key(msg.sender)
        if key ~= "" and not seen[key] and not state.people[key] then
            seen[key] = true
            list[#list + 1] = { name = msg.sender, guid = msg.guid }
            if #list >= MAX_PICK then break end
        end
    end
    return list
end

-- The window -----------------------------------------------------------------------------------------

local function SavePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    RPF.db.chatLogWindow = { point = point, relativePoint = relativePoint, x = x, y = y, w = frame:GetWidth(), h = frame:GetHeight() }
end

-- The name buttons along the top, wrapping onto a second line when there are many.
local function LayoutChips()
    for _, chip in ipairs(frame.chips) do chip:Hide() end
    local width = frame:GetWidth() - 20
    local x, y = 0, 0
    local function Place(b)
        if x > 0 and x + b:GetWidth() > width then
            x, y = 0, y + 26
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame.chipArea, "TOPLEFT", x, -y)
        b:Show()
        x = x + b:GetWidth() + 6
    end
    for i, person in ipairs(state.order) do
        local chip = frame.chips[i]
        if not chip then
            chip = UI.Button(frame.chipArea, "", 80, 22)
            chip:HookScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine("Click to take them out of the log.", 0.9, 0.9, 0.9, true)
                GameTooltip:Show()
            end)
            chip:HookScript("OnLeave", function() GameTooltip:Hide() end)
            chip:SetScript("OnClick", function(self)
                RemovePerson(self.key)
                Log.Refresh()
            end)
            frame.chips[i] = chip
        end
        local _, plain = Chat().DisplayName(person.name)
        chip.key = person.key
        chip.label:SetText(plain .. "  x")
        chip:SetWidth(chip.label:GetStringWidth() + 20)
        Place(chip)
    end
    frame.everyone:SetShown(#state.order == 0)
    if #state.order == 0 then
        frame.everyone:ClearAllPoints()
        frame.everyone:SetPoint("LEFT", frame.chipArea, "TOPLEFT", 0, -11)
        x = frame.everyone:GetStringWidth() + 10
    end
    Place(frame.add)
    frame.chipArea:SetHeight(y + 22)
end

local function Build()
    frame = CreateFrame("Frame", "RPForgeChatLog", UIParent, UI.BACKDROP_TEMPLATE)
    local saved = RPF.db.chatLogWindow or {}
    frame:SetSize(saved.w or 480, saved.h or 440)
    if saved.point then
        frame:SetPoint(saved.point, UIParent, saved.relativePoint or saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("CENTER", 160, 40)
    end
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(360, 260, 1000, 900) elseif frame.SetMinResize then frame:SetMinResize(360, 260) end
    frame:EnableMouse(true)
    UI.Backdrop(frame, "window", "border")
    frame.themeKey = UI.themeKey
    tinsert(UISpecialFrames, "RPForgeChatLog")

    local title = CreateFrame("Frame", nil, frame)
    title:SetPoint("TOPLEFT", 1, -1)
    title:SetPoint("TOPRIGHT", -1, -1)
    title:SetHeight(24)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function() frame:StartMoving() end)
    title:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SavePosition() end)
    local name = UI.Text(title, "Chat log", 12, "accent")
    name:SetPoint("LEFT", 10, 0)
    frame.count = UI.Text(title, "", 10, "muted")
    frame.count:SetPoint("LEFT", name, "RIGHT", 10, 0)
    local close = CreateFrame("Button", nil, title)
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", 0, 0)
    close.label = UI.Text(close, "X", 13, "muted", "CENTER")
    close.label:SetPoint("CENTER")
    close:SetScript("OnEnter", function(self) UI.SetTextColor(self.label, "bad") end)
    close:SetScript("OnLeave", function(self) UI.SetTextColor(self.label, "muted") end)
    close:SetScript("OnClick", function() frame:Hide() end)
    UI.Divider(frame, -25, 1)

    -- Who: a button per person, and + Add person.
    frame.chipArea = CreateFrame("Frame", nil, frame)
    frame.chipArea:SetPoint("TOPLEFT", 10, -34)
    frame.chipArea:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    frame.chipArea:SetHeight(22)
    frame.chips = {}
    frame.everyone = UI.Text(frame.chipArea, "Everyone", 11, "muted")
    frame.add = UI.Button(frame.chipArea, "+ Add person", 100, 22)
    frame.add:SetScript("OnClick", function(self)
        local items = {}
        for _, person in ipairs(Others()) do
            local _, plain = Chat().DisplayName(person.name, person.guid)
            local short = Chat().ShortName(person.name)
            local label = plain ~= short and (plain .. "  (" .. short .. ")") or plain
            items[#items + 1] = { label, function()
                AddPerson(person.name)
                Log.Refresh()
            end }
        end
        if #items == 0 then items[1] = { "No one else in the log", nil, disabled = true } end
        UI.ShowMenu(self, items)
    end)

    -- Search and "to them too".
    local options = CreateFrame("Frame", nil, frame)
    options:SetPoint("TOPLEFT", frame.chipArea, "BOTTOMLEFT", 0, -8)
    options:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    options:SetHeight(24)
    frame.search = UI.EditBox(options, 170, 22)
    frame.search:SetPoint("LEFT", 0, 0)
    local searchHint = UI.Text(frame.search, "Search", 11, "muted")
    searchHint:SetPoint("LEFT", 8, 0)
    frame.search:HookScript("OnTextChanged", function(self)
        local text = strtrim(self:GetText() or "")
        searchHint:SetShown(text == "")
        if text:lower() ~= state.search then
            state.search = text:lower()
            Log.Refresh()
        end
    end)
    frame.toThem = UI.Toggle(options, "Messages to them too", nil,
        function() return state.toThem end,
        function(on)
            state.toThem = on
            Log.Refresh()
        end)
    frame.toThem:SetPoint("LEFT", frame.search, "RIGHT", 14, 0)
    frame.toThem:SetWidth(200)
    frame.toThem:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Also show what others said while they had them targeted.", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    frame.toThem:HookScript("OnLeave", function() GameTooltip:Hide() end)
    local line = UI.Divider(frame, 0, 1)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", options, "BOTTOMLEFT", -9, -6)
    line:SetPoint("RIGHT", frame, "RIGHT", -1, 0)

    view = Chat().NewView(frame)
    view.scroll:SetPoint("TOPLEFT", options, "BOTTOMLEFT", 0, -12)
    view.scroll:SetPoint("BOTTOMRIGHT", -28, 20)
    frame.empty = UI.Text(frame, "", 11, "muted", "CENTER")
    frame.empty:SetPoint("CENTER", view.scroll, "CENTER", 0, 0)
    frame.empty:SetWidth(300)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SavePosition()
        LayoutChips()
        Chat().LayoutView(view, true)
    end)
    frame:SetScript("OnSizeChanged", function()
        LayoutChips()
        Chat().LayoutView(view, false)
    end)
end

-- Show the log again for the people and search picked.
function Log.Refresh()
    if not frame or not frame:IsShown() then return end
    LayoutChips()
    local list = Filtered()
    Chat().ShowMessages(view, list)
    local n = #list
    frame.count:SetText((n == 1 and "1 message" or (n .. " messages"))
        .. (n > #view.rows and ("  (the last " .. #view.rows .. " shown)") or ""))
    if n == 0 then
        frame.empty:SetText(#state.order > 0 and "Nothing from them in the RP chat log yet."
            or "No messages in the RP chat log yet.")
    end
    frame.empty:SetShown(n == 0)
    frame.toThem:Refresh()
end

-- Names arrived: fill the rows again.
function Log.RefreshRows()
    if frame and frame:IsShown() then Chat().RefreshView(view) end
end

-- A new message in the RP chat: add it here if it fits.
function Log.OnMessage(msg)
    if not frame or not frame:IsShown() or not Matches(msg) then return end
    local last = view.rows[#view.rows]
    Chat().AddMessage(view, msg, last and last.msg)
    local n = 0
    for _, m in ipairs(Chat().Messages()) do if Matches(m) then n = n + 1 end end
    frame.count:SetText(n == 1 and "1 message" or (n .. " messages"))
    frame.empty:Hide()
end

-- Open the log for these people (a list of names; empty or nil for everyone). toThem: also messages to them.
function Log.Open(names, toThem)
    if frame and frame.themeKey ~= UI.themeKey then
        frame:Hide()
        frame = nil
    end
    if not frame then Build() end
    state.people, state.order = {}, {}
    for _, name in ipairs(names or {}) do AddPerson(name) end
    state.toThem = toThem and true or false
    state.search = ""
    frame.search:SetText("")
    frame:Show()
    frame:Raise()
    Log.Refresh()
end

function Log.Hide() if frame then frame:Hide() end end
function Log.Rows() return view and view.rows or {} end

RPF.Listen("THEME_CHANGED", function()
    if not frame then return end
    local wasShown = frame:IsShown()
    frame:Hide()
    frame = nil
    if wasShown then
        if not frame then Build() end
        frame:Show()
        Log.Refresh()
    end
end)

-- Someone in the log by the start of their name or roleplay name ("kiri" finds Kiri Ashford).
function Log.FindPerson(text)
    text = strtrim(text or ""):lower()
    if text == "" then return nil end
    local messages = Chat().Messages()
    for i = #messages, 1, -1 do
        local msg = messages[i]
        local short = Chat().ShortName(msg.sender):lower()
        local _, plain = Chat().DisplayName(msg.sender, msg.guid)
        plain = plain:lower()
        if short == text or short:sub(1, #text + 1) == text .. " " or plain == text or plain:sub(1, #text) == text then
            return msg.sender
        end
    end
    return nil
end

RPF.AddCommand("log", "Open the RP chat log (/rpf log Name for one person)", function(rest)
    rest = rest and strtrim(rest) or ""
    if rest == "" then
        Log.Open(nil)
        return
    end
    local name = Log.FindPerson(rest)
    if not name then
        RPF.Print("no one called '" .. rest .. "' in the RP chat log.")
        return
    end
    Log.Open({ name })
end)
