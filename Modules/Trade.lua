-- RP Forge: trading RP Forge items and RP coins with another player (Items & Coins, 0.7).
--
-- Like the game's trade window, for RP Forge items only: each side puts up to six items (stacks) and some RP
-- coins in, both accept, and they swap. Any change on either side clears both accepts.
--   TQ  "let's trade"            id                          TA / TN  yes / no
--   TS  my side now (long)       id, version, coins, count=design \030 ...
--   TK  I accept                 id, my version, your version (what I saw)
--   TR  ready (not the starter)  id: I accepted, I saw you accept, I still have my side and room for yours
--   TC  done (the starter)       id: I swapped; now you swap
--   TX  called off               id, why
-- Roleplay only: no game gold or items change hands; the window says so.
local _, RPF = ...
local UI = RPF.UI

local Trade = {}
RPF.Trade = Trade

local SEP, ITEM_SEP = "\031", "\030"
local MAX_ENTRIES = 6
Trade.MAX_ENTRIES = MAX_ENTRIES
Trade.RP_ONLY = "Roleplay only: RP Forge items and RP coins. No game gold or items change hands."

local function Items() return RPF.Items end
local function Send(kind, payload, target) return RPF.Comm.Send(kind, payload, "WHISPER", target) end

local session -- the trade going on: { id, with, starter, mine = { entries, coins, version }, theirs = {...}, ... }
local asks = {} -- trade requests waiting for your answer: { id, from }
local serial = 0
local Render

function Trade.Active() return session end

-- Starting --------------------------------------------------------------------------------------------------------

local function NewSession(id, with, starter)
    session = { id = id, with = with, starter = starter,
        mine = { entries = {}, coins = 0, version = 0 }, theirs = { entries = {}, coins = 0, version = 0 },
        iAccepted = false, theyAccepted = false }
    Trade.Open()
end

-- Ask someone to trade.
function Trade.Ask(name)
    if not name then return false, "Target the player you want to trade with." end
    if session then return false, "You're trading already." end
    serial = serial + 1
    local id = tostring(time() % 100000) .. "-" .. serial
    asks.outgoing = { id = id, to = name, at = time() }
    Send("TQ", id, name)
    RPF.Print("asking " .. name .. " to trade (RP Forge items and RP coins, roleplay only)...")
    return true
end

RPF.Comm.On("TQ", function(payload, sender)
    if session then Send("TN", payload .. SEP .. "busy", sender); return end
    asks[#asks + 1] = { id = payload, from = sender }
    Trade.ShowAsk()
end)

RPF.Comm.On("TA", function(payload, sender)
    local out = asks.outgoing
    if not out or out.id ~= payload or out.to ~= sender then return end
    asks.outgoing = nil
    NewSession(payload, sender, true)
end)

RPF.Comm.On("TN", function(payload, sender)
    local id, why = strsplit(SEP, tostring(payload))
    local out = asks.outgoing
    if not out or out.id ~= id or out.to ~= sender then return end
    asks.outgoing = nil
    RPF.Print(sender .. (why == "busy" and " is trading with someone else." or " doesn't want to trade."))
end)

-- Your answer to the first request.
function Trade.AnswerAsk(yes)
    local ask = table.remove(asks, 1)
    if not ask then return end
    if yes and not session then
        Send("TA", ask.id, ask.from)
        NewSession(ask.id, ask.from, false)
    else
        Send("TN", ask.id, ask.from)
    end
    Trade.ShowAsk()
end

-- Your side ------------------------------------------------------------------------------------------------------

local function ClearAccepts()
    if not session then return end
    session.iAccepted, session.theyAccepted = false, false
end

-- Tell them your side.
local function SendMine()
    local m = session.mine
    local parts = {}
    for _, e in ipairs(m.entries) do
        local item = Items().Get(e.id)
        if item then parts[#parts + 1] = e.count .. "=" .. RPF.Giving.Encode(RPF.Giving.Pack(item, true)) end
    end
    local payload = session.id .. SEP .. m.version .. SEP .. m.coins .. SEP .. table.concat(parts, ITEM_SEP)
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    send("TS", payload, "WHISPER", session.with)
end

local function Changed()
    session.mine.version = session.mine.version + 1
    ClearAccepts()
    SendMine()
    Render()
end

-- Put the stack in bag slot s into the trade. True, or false and why.
function Trade.AddFromBag(s)
    if not session then return false, "You aren't trading." end
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item then return false, "There's nothing there." end
    if stack.contents and next(stack.contents) then return false, "Empty it first: containers are traded empty." end
    for _, e in ipairs(session.mine.entries) do
        if e.stack == stack then return false, "It's in the trade already." end
    end
    if #session.mine.entries >= MAX_ENTRIES then return false, "The trade holds six things." end
    table.insert(session.mine.entries, { stack = stack, id = item.id, uid = item.uid, count = stack.n })
    Changed()
    return true
end

function Trade.Remove(i)
    if not session or not session.mine.entries[i] then return end
    table.remove(session.mine.entries, i)
    Changed()
end

function Trade.SetCoins(copper)
    if not session then return false end
    copper = math.max(0, math.floor(copper or 0))
    if copper > RPF.Giving.Coins() then return false, "You don't have that many RP coins." end
    session.mine.coins = copper
    Changed()
    return true
end

-- Their side arrives.
RPF.Comm.On("TS", function(payload, sender)
    if not session or session.with ~= sender then return end
    local id, version, coins, list = tostring(payload):match("^([^\031]+)\031(%d+)\031(%d+)\031(.*)$")
    if id ~= session.id then return end
    local entries = {}
    for part in (list or ""):gmatch("[^\030]+") do
        local count, design = part:match("^(%d+)=(.*)$")
        local decoded = design and RPF.Giving.Decode(design)
        if count and type(decoded) == "table" and decoded.name and #entries < MAX_ENTRIES then
            entries[#entries + 1] = { count = tonumber(count), design = decoded }
        end
    end
    session.theirs = { entries = entries, coins = tonumber(coins) or 0, version = tonumber(version) or 0 }
    ClearAccepts()
    Render()
end)

-- Accepting --------------------------------------------------------------------------------------------------------

-- Do you still have your side? Is there room for theirs (in the slots that are free once yours leave)?
local function Check()
    local slots = Items().Slots() or {}
    for _, e in ipairs(session.mine.entries) do
        local found = false
        for s = 1, Items().Capacity() do
            if slots[s] == e.stack and e.stack.id == e.id and e.stack.n >= e.count then found = true end
        end
        if not found then return false, "Something you put in the trade isn't in your bag any more." end
    end
    if session.mine.coins > RPF.Giving.Coins() then return false, "You don't have the RP coins you put in." end
    local free = 0
    for s = 1, Items().Capacity() do if not slots[s] then free = free + 1 end end
    for _, e in ipairs(session.mine.entries) do if e.stack.n == e.count then free = free + 1 end end
    if #session.theirs.entries > free then return false, "There isn't room in your bag for what you'd get." end
    return true
end

local function Close(message)
    session = nil
    if message then RPF.Print(message) end
    Render()
end

-- Swap: your side leaves your bag, theirs comes in.
local function Swap()
    local slots = Items().Slots()
    for _, e in ipairs(session.mine.entries) do
        for s = 1, Items().Capacity() do
            if slots[s] == e.stack then
                e.stack.n = e.stack.n - e.count
                if e.stack.n <= 0 then slots[s] = nil end
            end
        end
    end
    if session.mine.coins > 0 then RPF.Giving.TakeCoins(session.mine.coins) end
    for _, e in ipairs(session.theirs.entries) do
        local item = RPF.Giving.Receive(e.design, session.with)
        if item then Items().Add(item.id, e.count) end
    end
    if session.theirs.coins > 0 then RPF.Giving.AddCoins(session.theirs.coins) end
    RPF.Send("BAG_CHANGED")
    Close("the trade with " .. session.with .. " is done.")
end

-- Both have accepted the same thing: the one who didn't start says "ready"; the starter swaps and says "done".
local function BothAccepted()
    if not (session.iAccepted and session.theyAccepted) then return end
    if session.starter then return end -- the starter waits for "ready"
    local ok, why = Check()
    if not ok then
        Send("TX", session.id .. SEP .. why, session.with)
        Close("the trade was called off: " .. why)
        return
    end
    Send("TR", session.id, session.with)
end

function Trade.Accept()
    if not session then return false end
    if #session.mine.entries == 0 and session.mine.coins == 0 and #session.theirs.entries == 0 and session.theirs.coins == 0 then
        return false, "There's nothing in the trade."
    end
    local ok, why = Check()
    if not ok then RPF.Print(why); return false, why end
    session.iAccepted = true
    Send("TK", session.id .. SEP .. session.mine.version .. SEP .. session.theirs.version, session.with)
    Render()
    BothAccepted()
    return true
end

RPF.Comm.On("TK", function(payload, sender)
    if not session or session.with ~= sender then return end
    local id, theirVersion, myVersion = strsplit(SEP, tostring(payload))
    if id ~= session.id then return end
    -- They accepted what we both have now.
    if tonumber(theirVersion) == session.theirs.version and tonumber(myVersion) == session.mine.version then
        session.theyAccepted = true
        Render()
        BothAccepted()
    end
end)

RPF.Comm.On("TR", function(payload, sender)
    if not session or session.with ~= sender or payload ~= session.id or not session.starter then return end
    if not (session.iAccepted and session.theyAccepted) then return end
    local ok, why = Check()
    if not ok then
        Send("TX", session.id .. SEP .. why, sender)
        Close("the trade was called off: " .. why)
        return
    end
    Send("TC", session.id, sender)
    Swap()
end)

RPF.Comm.On("TC", function(payload, sender)
    if not session or session.with ~= sender or payload ~= session.id or session.starter then return end
    Swap()
end)

function Trade.Cancel(why)
    if not session then return end
    Send("TX", session.id .. SEP .. (why or "cancelled"), session.with)
    Close("you called off the trade.")
end

RPF.Comm.On("TX", function(payload, sender)
    local id, why = strsplit(SEP, tostring(payload))
    if not session or session.with ~= sender or id ~= session.id then return end
    Close(sender .. " called off the trade" .. (why and why ~= "cancelled" and (": " .. why) or "."))
end)

-- The request window ------------------------------------------------------------------------------------------------

local askWindow

function Trade.ShowAsk()
    local ask = asks[1]
    if not ask then
        if askWindow then askWindow:Hide() end
        return
    end
    if not askWindow then
        askWindow = CreateFrame("Frame", "RPForgeTradeAsk", UIParent, UI.BACKDROP_TEMPLATE)
        local w = askWindow
        w:SetSize(320, 120)
        w:SetPoint("TOP", 0, -160)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        UI.Backdrop(w, "window", "accent")
        w.title = UI.Text(w, "", 13, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.title:SetPoint("RIGHT", -16, 0)
        w.title:SetWordWrap(false)
        w.rpOnly = UI.Text(w, Trade.RP_ONLY, 10, "muted")
        w.rpOnly:SetPoint("TOPLEFT", 16, -40)
        w.rpOnly:SetPoint("RIGHT", -16, 0)
        w.rpOnly:SetJustifyH("LEFT")
        w.open = UI.Button(w, "Open trade", 110, 26, "primary")
        w.open:SetPoint("BOTTOMRIGHT", -16, 14)
        w.open:SetScript("OnClick", function() Trade.AnswerAsk(true) end)
        w.decline = UI.Button(w, "Decline", 100, 26)
        w.decline:SetPoint("RIGHT", w.open, "LEFT", -8, 0)
        w.decline:SetScript("OnClick", function() Trade.AnswerAsk(false) end)
    end
    askWindow.title:SetText(ask.from .. " wants to trade with you.")
    askWindow:Show()
    askWindow:Raise()
end

-- The trade window ------------------------------------------------------------------------------------------------------

local window
local ROW = 34

local function Row(parent, x, i, mine)
    local row = CreateFrame("Button", nil, parent, UI.BACKDROP_TEMPLATE)
    row:SetSize(188, ROW - 4)
    row:SetPoint("TOPLEFT", x, -92 - (i - 1) * ROW)
    UI.Backdrop(row, "panelAlt", "border")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", 3, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = UI.Text(row, "", 11, "text")
    row.name:SetPoint("LEFT", 32, 0)
    row.name:SetPoint("RIGHT", -4, 0)
    row.name:SetWordWrap(false)
    row.index, row.mine = i, mine
    row:SetScript("OnClick", function(self) if self.mine then Trade.Remove(self.index) end end)
    row:SetScript("OnEnter", function(self)
        if self.item then
            Items().ShowTooltip(self, self.item, self.count)
            if self.mine then GameTooltip:AddLine("Click to take it out of the trade.", 0.6, 0.6, 0.6); GameTooltip:Show() end
        end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function Build()
    window = CreateFrame("Frame", "RPForgeTrade", UIParent, UI.BACKDROP_TEMPLATE)
    local w = window
    w:SetSize(420, 92 + MAX_ENTRIES * ROW + 110)
    w:SetPoint("CENTER", -120, 40)
    w:SetFrameStrata("DIALOG")
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:EnableMouse(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(w, "window", "accent")
    w.title = UI.Text(w, "", 13, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.title:SetPoint("RIGHT", -16, 0)
    w.title:SetWordWrap(false)
    w.rpOnly = UI.Text(w, Trade.RP_ONLY, 11, "warn")
    w.rpOnly:SetPoint("TOPLEFT", 16, -36)
    w.rpOnly:SetPoint("RIGHT", -16, 0)
    w.rpOnly:SetJustifyH("LEFT")
    w.youLabel = UI.Text(w, "YOU", 10, "muted")
    w.youLabel:SetPoint("TOPLEFT", 16, -74)
    w.themLabel = UI.Text(w, "", 10, "muted")
    w.themLabel:SetPoint("TOPLEFT", 216, -74)
    w.mine, w.theirs = {}, {}
    for i = 1, MAX_ENTRIES do
        w.mine[i] = Row(w, 16, i, true)
        w.theirs[i] = Row(w, 216, i, false)
    end
    local coinsY = -92 - MAX_ENTRIES * ROW - 4
    w.myCoins = CreateFrame("Button", nil, w)
    w.myCoins:SetSize(188, 20)
    w.myCoins:SetPoint("TOPLEFT", 16, coinsY)
    w.myCoins.text = UI.Text(w.myCoins, "", 11, "text")
    w.myCoins.text:SetPoint("LEFT")
    w.myCoins:SetScript("OnClick", function()
        RPF.Giving.AskCoins("RP coins in the trade", session and session.mine.coins or 0, function(copper)
            local ok, why = Trade.SetCoins(copper)
            if not ok and why then RPF.Print(why) end
        end)
    end)
    UI.Tooltip(w.myCoins, "RP coins", "Click to put RP coins in the trade (roleplay only, not your gold).")
    w.theirCoins = UI.Text(w, "", 11, "text")
    w.theirCoins:SetPoint("TOPLEFT", 216, coinsY - 3)
    w.hint = UI.Text(w, "Right-click items in your bag to put them in. Both accept, then you swap.", 10, "muted")
    w.hint:SetPoint("TOPLEFT", 16, coinsY - 28)
    w.hint:SetPoint("RIGHT", -16, 0)
    w.hint:SetJustifyH("LEFT")
    w.accept = UI.Button(w, "Accept", 110, 26, "primary")
    w.accept:SetPoint("BOTTOMRIGHT", -16, 14)
    w.accept:SetScript("OnClick", function() Trade.Accept() end)
    w.cancel = UI.Button(w, "Cancel", 100, 26)
    w.cancel:SetPoint("RIGHT", w.accept, "LEFT", -8, 0)
    w.cancel:SetScript("OnClick", function() Trade.Cancel() end)
    w.status = UI.Text(w, "", 11, "good")
    w.status:SetPoint("BOTTOMLEFT", 16, 20)
    w:SetScript("OnHide", function() if session then Trade.Cancel() end end)
    w:Hide()
end

local function FillRow(row, item, count, accepted)
    row.item, row.count = item, count
    if item then
        row.icon:Show()
        UI.SetIcon(row.icon, item.icon or Items().DEFAULT_ICON)
        row.name:SetText(Items().ColouredName(item) .. (count > 1 and (" x" .. count) or ""))
    else
        row.icon:Hide()
        row.name:SetText("")
    end
    UI.Backdrop(row, "panelAlt", accepted and "good" or "border")
end

Render = function()
    if not window then return end
    if not session then
        window:Hide()
        return
    end
    local w = window
    w.title:SetText("Trade with " .. session.with)
    w.themLabel:SetText(session.with:upper())
    for i = 1, MAX_ENTRIES do
        local e = session.mine.entries[i]
        FillRow(w.mine[i], e and Items().Get(e.id), e and e.count, session.iAccepted)
        local t = session.theirs.entries[i]
        local preview
        if t then
            preview = {}
            RPF.Giving.Apply(preview, t.design, true)
            preview.from = session.with
        end
        FillRow(w.theirs[i], preview, t and t.count, session.theyAccepted)
    end
    w.myCoins.text:SetText("RP coins: " .. RPF.Giving.CoinText(session.mine.coins) .. "  (click to change)")
    w.theirCoins:SetText("RP coins: " .. RPF.Giving.CoinText(session.theirs.coins))
    local status = {}
    if session.iAccepted then status[#status + 1] = "You accepted." end
    if session.theyAccepted then status[#status + 1] = session.with .. " accepted." end
    w.status:SetText(table.concat(status, " "))
    w.accept:SetEnabled(not session.iAccepted)
end
Trade.Render = function() Render() end

function Trade.Open()
    if not window then Build() end
    window:Show()
    window:Raise()
    Items().OpenBag()
    Render()
end

-- Trade with your target.
function Trade.WithTarget()
    local name, why = RPF.Giving.Target()
    if not name then RPF.Print(why); return false end
    local ok, problem = Trade.Ask(name)
    if not ok then RPF.Print(problem) end
    return ok
end

RPF.AddCommand("trade", "Trade RP Forge items and RP coins with the player you target (roleplay only)", function()
    Trade.WithTarget()
end)
