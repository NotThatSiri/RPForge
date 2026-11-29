-- RP Forge: the dice roller (Character, 0.5).
--
-- Roll dice by expression ("2d20+3"), with a reason ("Martha notices the hidden door"). Normal rolls use the
-- game's own /roll for each die (RandomRoll), so everyone around sees the real results and nobody can fake
-- them; RP Forge collects them from the game's "rolls N (1-20)" lines, adds them up and posts the total to
-- the RP chat, for you and for RP Forge users in your group or nearby. Hidden rolls are rolled by RP Forge
-- itself: others see that you rolled, not the result.
--
-- The window: a button for each die (drawn in code, no image files), + and - for the modifier, the
-- expression, the reason, Roll, and a log of your rolls (RPF.char.diceLog, the last 50).
local _, RPF = ...
local UI = RPF.UI

local Dice = {}
RPF.Dice = Dice

local MAX_DICE = 20
local MAX_SIDES = 1000
local MAX_MOD = 1000
local LOG_SIZE = 50
local WAIT = 4 -- seconds to wait for the game's roll lines
local SIDES = { 4, 6, 8, 10, 12, 20 }

-- Expressions -------------------------------------------------------------------------------------------------

-- "2d20 + 1d6 - 2" -> { dice = { { count, sides, sign } }, mod }, or nil and why.
function Dice.Parse(text)
    text = strlower(tostring(text or "")):gsub("%s+", "")
    if text == "" then return nil, "Write a roll, such as 1d20+3." end
    if text:sub(1, 1) ~= "+" and text:sub(1, 1) ~= "-" then text = "+" .. text end
    local result = { dice = {}, mod = 0 }
    local total, rest = 0, text
    for sign, term in text:gmatch("([%+%-])([^%+%-]+)") do
        local s = sign == "-" and -1 or 1
        local count, sides = term:match("^(%d*)d(%d+)$")
        if sides then
            count, sides = tonumber(count) or 1, tonumber(sides)
            if count < 1 or sides < 2 or sides > MAX_SIDES then return nil, "Dice have 2 to " .. MAX_SIDES .. " sides." end
            total = total + count
            result.dice[#result.dice + 1] = { count = count, sides = sides, sign = s }
        elseif term:match("^%d+$") then
            result.mod = result.mod + s * tonumber(term)
        else
            return nil, "\"" .. term .. "\" isn't a die (like 2d6) or a number."
        end
        rest = rest:gsub("^[%+%-][^%+%-]+", "", 1)
    end
    if rest ~= "" then return nil, "That roll doesn't read right." end
    if total == 0 then return nil, "Roll at least one die, such as 1d20." end
    if total > MAX_DICE then return nil, "At most " .. MAX_DICE .. " dice at once." end
    if math.abs(result.mod) > MAX_MOD then return nil, "The number added is too large." end
    return result
end

-- A roll written out: "2d20+1d6-2".
function Dice.Format(parsed)
    local parts = {}
    for i, d in ipairs(parsed.dice) do
        local text = d.count .. "d" .. d.sides
        parts[#parts + 1] = (d.sign < 0 and "-" or (i > 1 and "+" or "")) .. text
    end
    if parsed.mod > 0 then parts[#parts + 1] = "+" .. parsed.mod
    elseif parsed.mod < 0 then parts[#parts + 1] = tostring(parsed.mod) end
    return table.concat(parts)
end

-- One more of a die in an expression: "1d20" + d20 -> "2d20", + d6 -> "1d20+1d6".
function Dice.AddDie(text, sides)
    local parsed = Dice.Parse(text)
    if not parsed then return "1d" .. sides end
    for _, d in ipairs(parsed.dice) do
        if d.sides == sides and d.sign > 0 then
            d.count = math.min(MAX_DICE, d.count + 1)
            return Dice.Format(parsed)
        end
    end
    table.insert(parsed.dice, { count = 1, sides = sides, sign = 1 })
    return Dice.Format(parsed)
end

-- The number added, changed by delta: "1d20" -> "1d20+1".
function Dice.AddModifier(text, delta)
    local parsed = Dice.Parse(text)
    if not parsed then return text end
    parsed.mod = math.max(-MAX_MOD, math.min(MAX_MOD, parsed.mod + delta))
    return Dice.Format(parsed)
end

-- Rolling --------------------------------------------------------------------------------------------------------

local pending -- the roll waiting for the game's lines: { parsed, reason, wanted = { sides... }, results = {} }

local function Log()
    if not RPF.char then return {} end
    RPF.char.diceLog = RPF.char.diceLog or {}
    return RPF.char.diceLog
end
Dice.Log = Log

-- "14 + 9 + 3 = 26", "17", "4 - 2 = 2".
function Dice.Sum(results, mod)
    local total, parts = 0, {}
    for i, r in ipairs(results) do
        total = total + r.sign * r.value
        parts[#parts + 1] = (i == 1 and (r.sign < 0 and "-" or "") or (r.sign < 0 and " - " or " + ")) .. r.value
    end
    total = total + mod
    if mod ~= 0 then parts[#parts + 1] = (mod < 0 and " - " or " + ") .. math.abs(mod) end
    local text = table.concat(parts)
    if #results > 1 or mod ~= 0 then text = text .. " = " .. total end
    return total, text
end

local function MyName() return RPF.PlayerName and RPF.PlayerName("player") or UnitName("player") end

-- "rolls 2d20+3 for Perception: 14 + 9 + 3 = 26". (No brackets: the RP chat dims those as OOC.)
local function Line(expr, reason, sumText, hidden)
    local what = expr .. (reason and reason ~= "" and (" for " .. reason) or "")
    if hidden == "others" then return "rolls " .. what .. " in secret." end
    if hidden then return "rolls " .. what .. " in secret: " .. sumText end
    return "rolls " .. what .. ": " .. sumText
end

local SEP = "\031"
local seen = {} -- shares already shown: sender..id -> true

local function Share(id, line)
    -- Your character's ID goes along: your own roll coming back (through your party) is skipped, since names
    -- can't be trusted for that on every client, and others can show your portrait.
    local payload = id .. SEP .. (UnitGUID and UnitGUID("player") or "") .. SEP .. line:sub(1, 200)
    local group = RPF.Comm.GroupChannel and RPF.Comm.GroupChannel()
    if group then RPF.Comm.Send("DR", payload, group) end
    local chat = RPF.RPChat
    for _, name in ipairs(chat and chat.NearbyForgeUsers and chat.NearbyForgeUsers() or {}) do
        RPF.Comm.Send("DR", payload, "WHISPER", name)
    end
end

local function Finish(roll)
    pending = nil
    local total, sumText = Dice.Sum(roll.results, roll.parsed.mod)
    local expr = Dice.Format(roll.parsed)
    local entry = { at = time(), expr = expr, reason = roll.reason, total = total, text = sumText, hidden = roll.hidden or nil }
    local log = Log()
    log[#log + 1] = entry
    while #log > LOG_SIZE do table.remove(log, 1) end
    -- In your RP chat, and to RP Forge users with you.
    local mine = Line(expr, roll.reason, sumText, roll.hidden)
    if RPF.RPChat and RPF.RPChat.AddLocal then
        RPF.RPChat.AddLocal({ kind = "ROLL", sender = MyName(), guid = UnitGUID and UnitGUID("player"), text = mine })
    end
    Share(tostring(time()) .. math.random(1000, 9999), roll.hidden and Line(expr, roll.reason, nil, "others") or mine)
    RPF.Send("DICE_ROLLED", entry)
    return entry
end

-- Roll an expression. hidden: only you see the result. Returns true, or nil and why.
function Dice.Roll(text, reason, hidden)
    if pending then return nil, "Wait for your last roll to land." end
    local parsed, problem = Dice.Parse(text)
    if not parsed then return nil, problem end
    reason = reason and strtrim(tostring(reason)) or nil
    if reason == "" then reason = nil end
    local roll = { parsed = parsed, reason = reason, hidden = hidden, results = {}, wanted = {} }
    for _, d in ipairs(parsed.dice) do
        for _ = 1, d.count do roll.wanted[#roll.wanted + 1] = { sides = d.sides, sign = d.sign } end
    end
    if hidden or not RandomRoll then
        for _, w in ipairs(roll.wanted) do
            roll.results[#roll.results + 1] = { value = math.random(1, w.sides), sign = w.sign, sides = w.sides }
        end
        Finish(roll)
        return true
    end
    -- The game rolls each die; its lines come back as system messages.
    pending = roll
    for _, w in ipairs(roll.wanted) do RandomRoll(1, w.sides) end
    local started = roll
    C_Timer.After(WAIT, function()
        if pending == started then
            pending = nil
            RPF.Print("some of your dice didn't come back from the game, so the roll was dropped. Try again.")
        end
    end)
    return true
end

-- The game's "Ashe rolls 14 (1-20)" lines: yours fill in the roll that's waiting.
local rollPattern
local function RollPattern()
    if rollPattern then return rollPattern end
    local format = type(RANDOM_ROLL_RESULT) == "string" and RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    rollPattern = "^" .. format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
    return rollPattern
end

function Dice.OnSystem(message)
    if not pending or type(message) ~= "string" or RPF.IsSecret(message) then return end
    local who, value, low, high = message:match(RollPattern())
    if not who then return end
    local short = (tostring(who):gsub("%-.*$", ""))
    if short ~= UnitName("player") and who ~= MyName() then return end
    value, low, high = tonumber(value), tonumber(low), tonumber(high)
    if low ~= 1 then return end
    -- The next die of that size still waiting.
    for i, w in ipairs(pending.wanted) do
        if not w.value and w.sides == high then
            w.value = value
            break
        end
    end
    for _, w in ipairs(pending.wanted) do
        if not w.value then return end
    end
    for _, w in ipairs(pending.wanted) do
        pending.results[#pending.results + 1] = { value = w.value, sign = w.sign, sides = w.sides }
    end
    Finish(pending)
end
RPF.OnEvent("CHAT_MSG_SYSTEM", function(message) Dice.OnSystem(message) end)

-- A roll from an RP Forge user with you.
RPF.Comm.On("DR", function(payload, sender)
    local id, guid, line = strsplit(SEP, payload or "")
    if not id or not line or line == "" then return end
    if guid ~= "" and UnitGUID and guid == UnitGUID("player") then return end -- your own, come back
    local key = tostring(sender) .. id
    if seen[key] then return end
    seen[key] = true
    if RPF.RPChat and RPF.RPChat.AddLocal then
        RPF.RPChat.AddLocal({ kind = "ROLL", sender = sender, guid = guid ~= "" and guid or nil, text = line:sub(1, 200) })
    end
end)

-- Dice drawn in code -------------------------------------------------------------------------------------------
-- Each die as lines between points (0 to 1 across, 0 to 1 down), after the usual die shapes.

local function Ring(n, radius, start)
    local points = {}
    for i = 0, n - 1 do
        local a = math.rad(start + i * 360 / n)
        points[#points + 1] = { 0.5 + radius * math.cos(a), 0.5 + radius * math.sin(a) }
    end
    return points
end

local function Loop(points)
    local lines = {}
    for i = 1, #points do lines[#lines + 1] = { points[i], points[i % #points + 1] } end
    return lines
end

local SHAPES = {}
do
    -- d4: a kite split down the middle.
    local t, r, b, l = { 0.5, 0.04 }, { 0.94, 0.62 }, { 0.5, 0.96 }, { 0.06, 0.62 }
    SHAPES[4] = Loop({ t, r, b, l })
    table.insert(SHAPES[4], { t, b })
    -- d6: a cube.
    local hex = { { 0.5, 0.04 }, { 0.91, 0.27 }, { 0.91, 0.73 }, { 0.5, 0.96 }, { 0.09, 0.73 }, { 0.09, 0.27 } }
    local c = { 0.5, 0.5 }
    SHAPES[6] = Loop(hex)
    for _, i in ipairs({ 2, 4, 6 }) do table.insert(SHAPES[6], { c, hex[i] }) end
    -- d8: a diamond with its middle lines.
    local d = { { 0.5, 0.03 }, { 0.95, 0.5 }, { 0.5, 0.97 }, { 0.05, 0.5 } }
    SHAPES[8] = Loop(d)
    table.insert(SHAPES[8], { d[1], d[3] })
    table.insert(SHAPES[8], { d[4], d[2] })
    -- d10: a kite with its facets.
    local k = { { 0.5, 0.03 }, { 0.96, 0.56 }, { 0.5, 0.97 }, { 0.04, 0.56 } }
    local il, ir, im = { 0.3, 0.56 }, { 0.7, 0.56 }, { 0.5, 0.68 }
    SHAPES[10] = Loop(k)
    for _, pair in ipairs({ { k[1], il }, { k[1], ir }, { il, im }, { im, ir }, { im, k[3] }, { k[4], il }, { ir, k[2] } }) do
        table.insert(SHAPES[10], pair)
    end
    -- d12: a ten-sided outline round a pentagon face.
    local outer, inner = Ring(10, 0.47, -90), Ring(5, 0.22, -90)
    SHAPES[12] = Loop(outer)
    for _, line in ipairs(Loop(inner)) do table.insert(SHAPES[12], line) end
    for i = 1, 5 do table.insert(SHAPES[12], { inner[i], outer[(i - 1) * 2 + 1] }) end
    -- d20: a hexagon round a triangle.
    local h = Ring(6, 0.47, -90)
    local tt, tl, tr = { 0.5, 0.27 }, { 0.27, 0.66 }, { 0.73, 0.66 }
    SHAPES[20] = Loop(h)
    for _, line in ipairs(Loop({ tt, tr, tl })) do table.insert(SHAPES[20], line) end
    for _, pair in ipairs({ { tt, h[1] }, { tt, h[2] }, { tt, h[6] }, { tl, h[6] }, { tl, h[5] }, { tl, h[4] },
        { tr, h[2] }, { tr, h[3] }, { tr, h[4] } }) do
        table.insert(SHAPES[20], pair)
    end
end
Dice.SHAPES = SHAPES

-- A die drawn in lines, size x size, in a theme colour.
function Dice.DieIcon(parent, sides, size, colourKey)
    local icon = CreateFrame("Frame", nil, parent)
    icon:SetSize(size, size)
    icon.lines = {}
    local c = UI.Color(colourKey or "accent")
    for _, seg in ipairs(SHAPES[sides] or {}) do
        if icon.CreateLine then
            local line = icon:CreateLine(nil, "ARTWORK")
            line:SetThickness(1.6)
            line:SetColorTexture(c[1], c[2], c[3], 1)
            line:SetStartPoint("TOPLEFT", icon, seg[1][1] * size, -seg[1][2] * size)
            line:SetEndPoint("TOPLEFT", icon, seg[2][1] * size, -seg[2][2] * size)
            icon.lines[#icon.lines + 1] = line
        end
    end
    return icon
end

-- The window ---------------------------------------------------------------------------------------------------

local window
local LOG_ROWS = 8

local function RenderLog()
    if not window then return end
    local log = Log()
    for i, row in ipairs(window.logRows) do
        local entry = log[#log - i + 1]
        row:SetShown(entry ~= nil)
        if entry then
            row.left:SetText(date("%H:%M", entry.at or 0) .. "  " .. entry.expr .. (entry.hidden and "  (hidden)" or "")
                .. (entry.reason and ("  " .. UI.ColorCode("muted") .. entry.reason .. "|r") or ""))
            row.total:SetText(tostring(entry.total))
            UI.Tooltip(row, entry.expr, entry.text)
        end
    end
    window.noLog:SetShown(#log == 0)
    window.clearLog:SetShown(#log > 0)
end

local function Build()
    window = CreateFrame("Frame", "RPForgeDice", UIParent, UI.BACKDROP_TEMPLATE)
    window:SetSize(310, 640)
    window:SetPoint("RIGHT", -120, 0)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(window, "window", "border")
    tinsert(UISpecialFrames, "RPForgeDice")
    local w = window

    w.title = UI.Text(w, "DICE ROLLER", 13, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.close = UI.Button(w, "X", 26, 24)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)

    -- A button for each die.
    local SIZE_W, SIZE_H, GAP = 88, 74, 7
    w.dice = {}
    for i, sides in ipairs(SIDES) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local b = UI.Button(w, "", SIZE_W, SIZE_H)
        b:SetPoint("TOPLEFT", 16 + col * (SIZE_W + GAP), -46 - row * (SIZE_H + GAP))
        b.icon = Dice.DieIcon(b, sides, 34)
        b.icon:SetPoint("TOP", 0, -10)
        b.label:ClearAllPoints()
        b.label:SetPoint("BOTTOM", 0, 9)
        b.label:SetText("d" .. sides)
        b:SetScript("OnClick", function()
            w.expr:SetText(Dice.AddDie(w.expr:GetText(), sides))
            w.problem:SetText("")
        end)
        w.dice[sides] = b
    end
    local y = -46 - 2 * (SIZE_H + GAP)
    w.plus = UI.Button(w, "+", 136, 30)
    w.plus:SetPoint("TOPLEFT", 16, y)
    w.plus:SetScript("OnClick", function() w.expr:SetText(Dice.AddModifier(w.expr:GetText(), 1)) end)
    UI.Tooltip(w.plus, "Add 1", "Adds 1 to the roll.")
    w.minus = UI.Button(w, "-", 136, 30)
    w.minus:SetPoint("TOPRIGHT", -16, y)
    w.minus:SetScript("OnClick", function() w.expr:SetText(Dice.AddModifier(w.expr:GetText(), -1)) end)
    UI.Tooltip(w.minus, "Take 1", "Takes 1 from the roll.")

    y = y - 44
    w.hidden = UI.Toggle(w, "Hidden roll", "Others see that you rolled, but not the result.",
        function() return w.hiddenOn end, function(on) w.hiddenOn = on end)
    w.hidden:SetPoint("TOPLEFT", 16, y)
    w.hidden:SetPoint("RIGHT", w, "RIGHT", -16, 0)
    w.hiddenOn = false

    y = y - 56
    local exprLabel = UI.Text(w, "ROLL", 10, "muted")
    exprLabel:SetPoint("TOPLEFT", 16, y)
    w.expr = UI.EditBox(w, 248, 26)
    w.expr:SetPoint("TOPLEFT", 16, y - 14)
    w.expr:SetMaxLetters(60)
    w.expr:SetScript("OnEnterPressed", function(self) self:ClearFocus(); Dice.RollFromWindow() end)
    local hint = UI.Text(w.expr, "Dice, e.g. 2d20+3", 11, "muted")
    hint:SetPoint("LEFT", 8, 0)
    w.expr:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
    w.clear = UI.Button(w, "x", 26, 26)
    w.clear:SetPoint("LEFT", w.expr, "RIGHT", 4, 0)
    w.clear:SetScript("OnClick", function() w.expr:SetText(""); w.problem:SetText("") end)

    y = y - 50
    w.reason = UI.Field(w, "REASON FOR THE ROLL (OPTIONAL)", 278, 80, function() end)
    w.reason:SetPoint("TOPLEFT", 16, y)
    w.reason.box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); Dice.RollFromWindow() end)

    y = y - 52
    w.roll = UI.Button(w, "Roll", 278, 30, "primary")
    w.roll:SetPoint("TOPLEFT", 16, y)
    w.roll:SetScript("OnClick", function() Dice.RollFromWindow() end)
    w.problem = UI.Text(w, "", 11, "bad")
    w.problem:SetPoint("TOPLEFT", w.roll, "BOTTOMLEFT", 0, -6)
    w.problem:SetPoint("RIGHT", w, "RIGHT", -16, 0)

    y = y - 62
    local logTitle = UI.Text(w, "LOG", 10, "muted")
    logTitle:SetPoint("TOPLEFT", 16, y)
    -- Clear asks once more in a small menu, so it can't happen by accident.
    w.clearLog = UI.Button(w, "Clear", 60, 20)
    w.clearLog:SetPoint("TOPRIGHT", -16, y + 4)
    w.clearLog:SetScript("OnClick", function(self)
        UI.ShowMenu(self, { { "Clear the dice log", function() Dice.ClearLog() end }, { "Keep it", nil } })
    end)
    w.logRows = {}
    for i = 1, LOG_ROWS do
        local row = CreateFrame("Frame", nil, w)
        row:SetHeight(20)
        row:SetPoint("TOPLEFT", 16, y - 16 - (i - 1) * 21)
        row:SetPoint("RIGHT", w, "RIGHT", -16, 0)
        row:EnableMouse(true)
        row.left = UI.Text(row, "", 11, "text")
        row.left:SetPoint("LEFT")
        row.left:SetPoint("RIGHT", -40, 0)
        row.left:SetWordWrap(false)
        row.total = UI.Text(row, "", 13, "accent", "RIGHT")
        row.total:SetPoint("RIGHT")
        w.logRows[i] = row
    end
    w.noLog = UI.Text(w, "No rolls yet.", 11, "muted")
    w.noLog:SetPoint("TOPLEFT", 16, y - 20)
    w:Hide()
end

-- Empty the log of your rolls.
function Dice.ClearLog()
    if RPF.char then RPF.char.diceLog = {} end
    RenderLog()
end

-- Roll what's in the window.
function Dice.RollFromWindow()
    if not window then return end
    local ok, problem = Dice.Roll(window.expr:GetText(), window.reason.box:GetText(), window.hiddenOn)
    window.problem:SetText(ok and "" or (problem or ""))
end

function Dice.Open()
    if not window then Build() end
    window:Show()
    window:Raise()
    window.hidden:Refresh()
    RenderLog()
    return window
end

function Dice.Toggle()
    if window and window:IsShown() then window:Hide() else Dice.Open() end
end

RPF.Listen("DICE_ROLLED", RenderLog)

-- /rpf dice opens the roller; /rpf roll 2d20+3 Perception rolls straight away.
RPF.AddCommand("dice", "Open the dice roller (/rpf dice clear empties its log)", function(rest)
    if strtrim(tostring(rest or "")) == "clear" then
        Dice.ClearLog()
        RPF.Print("dice log cleared.")
        return
    end
    Dice.Toggle()
end)
RPF.AddCommand("roll", "Roll dice: /rpf roll 2d20+3 Perception (the reason is optional)", function(rest)
    local expr, reason = tostring(rest or ""):match("^%s*(%S+)%s*(.-)%s*$")
    local ok, problem = Dice.Roll(expr or "", reason)
    if not ok then RPF.Print(problem) end
end)
