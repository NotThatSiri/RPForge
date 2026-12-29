-- RP Forge: RP coins, and giving items and coins to other players (Items & Coins, 0.7).
--
-- RP coins: an amount you keep for your character (RPF.char.bag.coins, in copper), shown as gold, silver and
-- copper in their colours and always called "RP coins". You set it yourself; it has nothing to do with gold.
--
-- Giving: you offer an item (a stack) or RP coins to the player you target; they see what it is and accept or
-- decline. Only then does it leave your bag and go into theirs. The item's design travels with it, so it
-- looks and works the same for them ("<Made by ...>" in its tooltip).
--   GO  offer        id, coins, count, the item (encoded)          (long: Comm.SendLong)
--   GR  answer       id, "y" or "n"
--   GT  it's yours   id                                             (after "y", once it left the giver's bag)
--   GX  called off   id, why                                        (the giver no longer has it, or it timed out)
--
-- Roleplay only: no game gold or items ever change hands, and every window that gives or takes says so.
local _, RPF = ...
local UI = RPF.UI

local Giving = {}
RPF.Giving = Giving

local SEP = "\031"
local OFFER_SECONDS = 120
Giving.RP_ONLY = "Roleplay only: no game gold or items change hands."

local function Items() return RPF.Items end

-- RP coins ------------------------------------------------------------------------------------------------------

local MAX_COINS = 999999999

function Giving.Coins()
    if not RPF.char then return 0 end
    RPF.char.bag = RPF.char.bag or {}
    return RPF.char.bag.coins or 0
end

function Giving.SetCoins(copper)
    if not RPF.char then return end
    RPF.char.bag = RPF.char.bag or {}
    RPF.char.bag.coins = math.max(0, math.min(MAX_COINS, math.floor(tonumber(copper) or 0)))
    RPF.Send("COINS_CHANGED")
end

function Giving.AddCoins(copper) Giving.SetCoins(Giving.Coins() + (copper or 0)) end

function Giving.TakeCoins(copper)
    copper = math.floor(copper or 0)
    if copper < 0 or Giving.Coins() < copper then return false end
    Giving.SetCoins(Giving.Coins() - copper)
    return true
end

-- "12g 5s 3c" in the coins' colours (gold, silver, copper); "0c" for nothing. plain: without colours.
function Giving.CoinText(copper, plain)
    copper = math.max(0, math.floor(copper or 0))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    local function Part(n, letter, colour)
        parts[#parts + 1] = plain and (n .. letter) or ("|cff" .. colour .. n .. letter .. "|r")
    end
    if g > 0 then Part(g, "g", "ffd700") end
    if s > 0 then Part(s, "s", "c7c7cf") end
    if c > 0 or #parts == 0 then Part(c, "c", "eda55f") end
    return table.concat(parts, " ")
end

-- Gold, silver and copper as copper.
function Giving.ToCopper(g, s, c)
    return (math.max(0, math.floor(tonumber(g) or 0)) * 10000) + (math.max(0, math.min(99, math.floor(tonumber(s) or 0))) * 100)
        + math.max(0, math.min(99, math.floor(tonumber(c) or 0)))
end

-- Encoding an item to send it ------------------------------------------------------------------------------------
-- Tables of strings, numbers and true, as text: { key = value; ... }. Read back without running anything.

local function Escape(text)
    return (tostring(text):gsub("[~{}=;\n\r|]", function(ch) return "~" .. string.format("%02x", ch:byte()) end))
end
local function Unescape(text)
    return (text:gsub("~(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

local function Encode(value, depth)
    depth = depth or 0
    local kind = type(value)
    if kind == "number" then return "n" .. tostring(value) end
    if kind == "boolean" then return value and "t" or "f" end
    if kind == "string" then return "s" .. Escape(value) end
    if kind == "table" and depth < 9 then
        local parts = {}
        for k, v in pairs(value) do
            if type(k) == "string" or type(k) == "number" then
                local encoded = Encode(v, depth + 1)
                if encoded then parts[#parts + 1] = Escape(tostring(k)) .. "=" .. (type(k) == "number" and "#" or "") .. encoded end
            end
        end
        return "{" .. table.concat(parts, ";") .. "}"
    end
    return nil
end

local function Decode(text, pos, depth)
    pos, depth = pos or 1, depth or 0
    local kind = text:sub(pos, pos)
    if kind == "n" then
        local num, stop = text:match("^(%-?[%d%.]+)()", pos + 1)
        return tonumber(num), stop
    elseif kind == "t" then return true, pos + 1
    elseif kind == "f" then return false, pos + 1
    elseif kind == "s" then
        local raw, stop = text:match("^([^;}]*)()", pos + 1)
        return Unescape(raw), stop
    elseif kind == "{" and depth < 9 then
        local t = {}
        pos = pos + 1
        while text:sub(pos, pos) ~= "}" do
            if pos > #text then return nil, pos end
            local key, stop = text:match("^([^=]*)=()", pos)
            if not key then return nil, pos end
            key = Unescape(key)
            if text:sub(stop, stop) == "#" then key = tonumber(key); stop = stop + 1 end
            local value
            value, pos = Decode(text, stop, depth + 1)
            if key ~= nil and value ~= nil then t[key] = value end
            if text:sub(pos, pos) == ";" then pos = pos + 1 end
        end
        return t, pos + 1
    end
    return nil, pos + 1
end

Giving.Encode = Encode
function Giving.Decode(text)
    local ok, value = pcall(Decode, tostring(text or ""))
    return ok and value or nil
end

-- The parts of an item that travel (its design; never what's inside a container).
local FIELDS = { "uid", "name", "icon", "quality", "kind", "kindText", "text", "stack", "slot", "gearType", "worn",
    "use", "consume", "price", "madeBy", "pages", "writtenIn", "sealFor", "sealBroken", "map" }

-- withBlueprints: the blueprints that start with it go along (giving, trading, selling); without, only that it
-- has one (for links and gear, to keep the messages small).
function Giving.Pack(item, withBlueprints, light)
    local out = {}
    for _, key in ipairs(FIELDS) do out[key] = item[key] end
    out.madeBy = item.madeBy or item.from or (RPF.PlayerName and RPF.PlayerName("player")) or UnitName("player")
    -- An effect it gives: the effect's details too, so it does the same for them.
    -- (Links and worn gear only show the tooltip: no pages, to keep those messages small.)
    if light then out.pages = nil end
    if item.use and item.use.effect and RPF.Rules then
        out.useSpec = RPF.Rules.EffectSpec(item.use.effect)
    end
    if item.container then
        local c = item.container
        local key = c.key and Items().Get(c.key)
        out.container = { kind = c.kind, size = c.size, holds = c.holds, keyUid = key and key.uid or c.keyUid,
            keyName = key and key.name or c.keyName }
    end
    if RPF.Blueprints then
        if withBlueprints then out.blueprints = RPF.Blueprints.PackForItem(item) end
        out.hasBlueprint = (out.blueprints ~= nil) or #RPF.Blueprints.ForItem(item.id) > 0 or item.hasBlueprint or nil
    end
    return out
end

-- The item an incoming design means here: one you have with the same uid (yours stays as you made it; one you
-- were given before is brought up to date), or a new one. Returns the local item.
function Giving.Receive(design, from)
    if type(design) ~= "table" or type(design.uid) ~= "string" or type(design.name) ~= "string" then return nil end
    for _, item in ipairs(Items().All()) do
        if item.uid == design.uid then
            if not item.from then return item end -- yours: you have its blueprints already
            Giving.Apply(item, design)
            if design.blueprints and RPF.Blueprints then RPF.Blueprints.Install(item, design.blueprints, from) end
            return item
        end
    end
    local item = Items().New({ name = design.name })
    item.uid = design.uid
    item.from = from
    Giving.Apply(item, design)
    if design.blueprints and RPF.Blueprints then RPF.Blueprints.Install(item, design.blueprints, from) end
    return item
end

local function Clean(value, kind, low, high)
    if type(value) ~= kind then return nil end
    if kind == "number" then return math.max(low, math.min(high, value)) end
    if kind == "string" then return value:sub(1, high) end
    return value
end

-- Fill item from a design d. quiet: a preview (an offer's), not one of your items.
function Giving.Apply(item, d, quiet)
    item.name = Clean(d.name, "string", 0, 50) or item.name
    item.icon = (type(d.icon) == "string" or type(d.icon) == "number") and d.icon or item.icon
    item.quality = Clean(d.quality, "number", 0, 5) or 1
    item.kind = Clean(d.kind, "string", 0, 20) or "other"
    item.kindText = Clean(d.kindText, "string", 0, 30)
    item.text = Clean(d.text, "string", 0, 300) or ""
    item.stack = Clean(d.stack, "number", 1, 200) or 1
    item.slot = Clean(d.slot, "string", 0, 20)
    item.gearType = Clean(d.gearType, "string", 0, 20)
    item.worn = type(d.worn) == "table" and d.worn or {}
    item.use = type(d.use) == "table" and d.use or {}
    item.useSpec = type(d.useSpec) == "table" and d.useSpec or nil
    item.consume = d.consume == true
    item.price = Clean(d.price, "number", 0, MAX_COINS)
    item.madeBy = Clean(d.madeBy, "string", 0, 60)
    item.hasBlueprint = d.hasBlueprint == true or nil
    -- What's written on it (Writing.lua).
    local pages
    if type(d.pages) == "table" then
        pages = {}
        local max = RPF.Writing and RPF.Writing.MaxPages(item) or 8
        local size = RPF.Writing and RPF.Writing.PAGE_MAX or 1000
        for i = 1, math.min(#d.pages, max) do pages[i] = type(d.pages[i]) == "string" and d.pages[i]:sub(1, size) or "" end
    end
    item.pages = pages
    item.writtenIn = Clean(d.writtenIn, "string", 0, 30)
    item.sealFor = Clean(d.sealFor, "string", 0, 60)
    item.sealBroken = d.sealBroken == true or nil
    if type(d.map) == "table" and type(d.map.map) == "number" then
        item.map = { map = d.map.map, x = Clean(d.map.x, "number", 0, 1), y = Clean(d.map.y, "number", 0, 1) }
    else
        item.map = nil
    end
    if type(d.container) == "table" and (d.container.kind == "bag" or d.container.kind == "box") then
        item.container = { kind = d.container.kind, size = Clean(d.container.size, "number", 1, 20) or 8,
            holds = Clean(d.container.holds, "string", 0, 30), keyUid = Clean(d.container.keyUid, "string", 0, 60),
            keyName = Clean(d.container.keyName, "string", 0, 50) }
        item.stack = 1
    else
        item.container = nil
    end
    if not quiet then RPF.Send("ITEMS_CHANGED") end
end

-- Giving ------------------------------------------------------------------------------------------------------

local outgoing = {} -- id -> { to, bagSlot, uid, count, coins, at }
local incoming = {} -- the offers waiting for an answer, first first: { id, from, item, count, coins, at }
local serial = 0

local function Send(kind, payload, target)
    return RPF.Comm.Send(kind, payload, "WHISPER", target)
end

-- Who you'd give to: your target, if it's another player. Nil and why otherwise.
function Giving.Target()
    if not UnitExists("target") or not UnitIsPlayer("target") then return nil, "Target the player you want to give it to." end
    local name = RPF.Sharing.MergedName("target")
    if not name or name == RPF.Sharing.MergedName("player") then return nil, "Target someone else to give it to." end
    return name
end

-- Offer the stack in bag slot s (count of it, or all) and/or coins to name. True, or false and why.
function Giving.Offer(name, s, count, coins)
    coins = math.max(0, math.floor(coins or 0))
    local slots = Items().Slots()
    local stack = s and slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if s and not item then return false, "There's nothing there." end
    if stack and stack.contents and next(stack.contents) then return false, "Empty it first: containers are given empty." end
    if not item and coins == 0 then return false, "There's nothing to give." end
    if coins > Giving.Coins() then return false, "You don't have that many RP coins." end
    count = item and math.max(1, math.min(stack.n, math.floor(count or stack.n))) or 0
    serial = serial + 1
    local id = tostring(time() % 100000) .. "-" .. serial
    local design = item and Encode(Giving.Pack(item, true)) or ""
    outgoing[id] = { to = name, stack = stack, uid = item and item.uid, count = count, coins = coins, at = time() }
    local payload = id .. SEP .. coins .. SEP .. count .. SEP .. design
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    if not send("GO", payload, "WHISPER", name) then
        outgoing[id] = nil
        return false, "It couldn't be sent (are player messages on?)."
    end
    local what = item and (Items().ColouredName(item) .. (count > 1 and (" x" .. count) or "")) or ""
    if coins > 0 then what = what .. (what ~= "" and " and " or "") .. Giving.CoinText(coins) .. " RP coins" end
    RPF.Print("you offered " .. name .. " " .. what .. ". Waiting for them to accept.")
    return true, id
end

-- They answered.
RPF.Comm.On("GR", function(payload, sender)
    local id, answer = strsplit(SEP, payload)
    local offer = outgoing[id]
    if not offer then return end
    outgoing[id] = nil
    if answer ~= "y" then
        RPF.Print(sender .. " declined.")
        return
    end
    -- Still here? The stack table may have moved in the bag; find it.
    local slots = Items().Slots() or {}
    local at
    -- (Only coins: no stack to find; an empty slot isn't it.)
    if offer.stack then
        for s = 1, Items().Capacity() do if slots[s] == offer.stack then at = s end end
    end
    local item = at and slots[at] and Items().Get(slots[at].id)
    local ok = true
    if offer.count > 0 and (not item or item.uid ~= offer.uid or slots[at].n < offer.count) then ok = false end
    if offer.coins > Giving.Coins() then ok = false end
    if not ok then
        Send("GX", id .. SEP .. "gone", sender)
        RPF.Print("you no longer have what you offered " .. sender .. ", so nothing was given.")
        return
    end
    if offer.count > 0 then
        local stack = slots[at]
        stack.n = stack.n - offer.count
        if stack.n <= 0 then slots[at] = nil end
        RPF.Send("BAG_CHANGED")
    end
    if offer.coins > 0 then Giving.TakeCoins(offer.coins) end
    Send("GT", id, sender)
    RPF.Print("you gave it to " .. sender .. ".")
end)

-- An offer arrives.
RPF.Comm.On("GO", function(payload, sender)
    local id, coins, count, design = tostring(payload):match("^([^\031]+)\031(%d+)\031(%d+)\031(.*)$")
    if not id then return end
    local offer = { id = id, from = sender, coins = tonumber(coins) or 0, count = tonumber(count) or 0, at = time() }
    if offer.count > 0 then
        offer.design = Giving.Decode(design)
        if type(offer.design) ~= "table" or not offer.design.name then return end
    end
    -- A newer offer from the same person replaces an older one.
    for i = #incoming, 1, -1 do if incoming[i].from == sender then table.remove(incoming, i) end end
    incoming[#incoming + 1] = offer
    Giving.ShowOffer()
end)

-- It's yours: into the bag.
RPF.Comm.On("GT", function(payload, sender)
    local offer
    for i, o in ipairs(incoming) do
        if o.id == payload and o.from == sender and o.accepted then offer = table.remove(incoming, i) break end
    end
    if not offer then return end
    if offer.count > 0 then
        local item = Giving.Receive(offer.design, sender)
        if item then
            local added = Items().Add(item.id, offer.count)
            if added < offer.count then
                RPF.Print("your bag is full: " .. (offer.count - added) .. " of " .. item.name .. " didn't fit and are lost.")
            end
        end
    end
    if offer.coins > 0 then Giving.AddCoins(offer.coins) end
    RPF.Print(sender .. " gave it to you.")
    Giving.ShowOffer()
end)

RPF.Comm.On("GX", function(payload, sender)
    local id = strsplit(SEP, payload)
    for i, o in ipairs(incoming) do
        if o.id == id and o.from == sender then table.remove(incoming, i) break end
    end
    RPF.Print(sender .. " no longer has it, so nothing was given.")
    Giving.ShowOffer()
end)

-- Your answer to the first offer.
function Giving.Answer(yes)
    local offer = incoming[1]
    if not offer or offer.accepted then return end
    if yes then
        offer.accepted = true
        Send("GR", offer.id .. SEP .. "y", offer.from)
    else
        table.remove(incoming, 1)
        Send("GR", offer.id .. SEP .. "n", offer.from)
    end
    Giving.ShowOffer()
end

function Giving.Waiting() return incoming end

-- Old offers go away.
function Giving.Expire()
    local now = time()
    for id, o in pairs(outgoing) do if now - o.at > OFFER_SECONDS then outgoing[id] = nil end end
    for i = #incoming, 1, -1 do
        if now - incoming[i].at > OFFER_SECONDS then table.remove(incoming, i) end
    end
    Giving.ShowOffer()
end
RPF.Listen("DATA_READY", function()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(10, function() RPF.SafeCall("giving", Giving.Expire) end) end
end)

-- The offer window --------------------------------------------------------------------------------------------

local offerWindow

local function BuildOffer()
    offerWindow = CreateFrame("Frame", "RPForgeOffer", UIParent, UI.BACKDROP_TEMPLATE)
    local w = offerWindow
    w:SetSize(320, 196)
    w:SetPoint("TOP", 0, -160)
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
    w.icon = UI.IconButton(w, 40)
    w.icon:SetPoint("TOPLEFT", 16, -42)
    w.icon:SetScript("OnEnter", function(self)
        local offer = incoming[1]
        if offer and offer.design then
            local preview = {}
            Giving.Apply(preview, offer.design, true)
            preview.from = offer.from
            Items().ShowTooltip(self, preview, offer.count)
        end
    end)
    w.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.what = UI.Text(w, "", 13, "text")
    w.what:SetPoint("TOPLEFT", 66, -46)
    w.what:SetPoint("RIGHT", -16, 0)
    w.what:SetJustifyH("LEFT")
    w.coins = UI.Text(w, "", 12, "text")
    w.coins:SetPoint("TOPLEFT", 66, -68)
    w.rpOnly = UI.Text(w, Giving.RP_ONLY .. " These are RP Forge items and RP coins, made up for roleplay.", 10, "muted")
    w.rpOnly:SetPoint("TOPLEFT", 16, -100)
    w.rpOnly:SetPoint("RIGHT", -16, 0)
    w.rpOnly:SetJustifyH("LEFT")
    w.accept = UI.Button(w, "Accept", 110, 26, "primary")
    w.accept:SetPoint("BOTTOMRIGHT", -16, 14)
    w.accept:SetScript("OnClick", function() Giving.Answer(true) end)
    w.decline = UI.Button(w, "Decline", 100, 26)
    w.decline:SetPoint("RIGHT", w.accept, "LEFT", -8, 0)
    w.decline:SetScript("OnClick", function() Giving.Answer(false) end)
    w.more = UI.Text(w, "", 10, "muted")
    w.more:SetPoint("BOTTOMLEFT", 16, 20)
    w:Hide()
end

-- Show the first offer waiting (or hide when there's none).
function Giving.ShowOffer()
    local offer = incoming[1]
    if not offer then
        if offerWindow then offerWindow:Hide() end
        return
    end
    if not offerWindow then BuildOffer() end
    local w = offerWindow
    w.title:SetText(offer.from .. " wants to give you:")
    if offer.design then
        local preview = {}
        Giving.Apply(preview, offer.design, true)
        w.icon:SetIcon(preview.icon or Items().DEFAULT_ICON)
        w.icon:Show()
        w.what:SetText(Items().ColouredName(preview) .. (offer.count > 1 and (" x" .. offer.count) or ""))
    else
        w.icon:Hide()
        w.what:SetText("")
    end
    w.coins:SetText(offer.coins > 0 and (Giving.CoinText(offer.coins) .. " RP coins") or "")
    w.accept:SetShown(not offer.accepted)
    w.decline:SetShown(not offer.accepted)
    w.more:SetText(offer.accepted and "Accepted: waiting for it to arrive..." or (#incoming > 1 and ((#incoming - 1) .. " more waiting") or ""))
    w:Show()
    w:Raise()
end

-- Setting your coins, and giving coins ------------------------------------------------------------------------

local coinWindow

-- A small window with gold, silver and copper boxes. onDone(copper) runs on OK.
function Giving.AskCoins(title, start, onDone)
    if not coinWindow then
        coinWindow = CreateFrame("Frame", "RPForgeCoins", UIParent, UI.BACKDROP_TEMPLATE)
        local w = coinWindow
        w:SetSize(300, 150)
        w:SetPoint("CENTER", 0, 120)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        UI.Backdrop(w, "window", "accent")
        tinsert(UISpecialFrames, "RPForgeCoins")
        w.title = UI.Text(w, "", 13, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.boxes = {}
        for i, part in ipairs({ { "g", "GOLD", "ffd700" }, { "s", "SILVER", "c7c7cf" }, { "c", "COPPER", "eda55f" } }) do
            local label = UI.Text(w, "|cff" .. part[3] .. part[2] .. "|r", 10, "text")
            label:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -42)
            local box = UI.EditBox(w, 80, 24)
            box:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -58)
            box:SetMaxLetters(i == 1 and 5 or 2)
            box:SetNumeric(true)
            w.boxes[i] = box
        end
        w.note = UI.Text(w, "RP coins: roleplay only, not your gold.", 10, "muted")
        w.note:SetPoint("TOPLEFT", 16, -90)
        w.ok = UI.Button(w, "OK", 80, 24, "primary")
        w.ok:SetPoint("BOTTOMRIGHT", -16, 12)
        w.ok:SetScript("OnClick", function()
            local copper = Giving.ToCopper(w.boxes[1]:GetText(), w.boxes[2]:GetText(), w.boxes[3]:GetText())
            w:Hide()
            if w.onDone then w.onDone(copper) end
        end)
        w.cancel = UI.Button(w, "Cancel", 80, 24)
        w.cancel:SetPoint("RIGHT", w.ok, "LEFT", -8, 0)
        w.cancel:SetScript("OnClick", function() w:Hide() end)
    end
    local w = coinWindow
    w.title:SetText(title)
    start = math.max(0, math.floor(start or 0))
    w.boxes[1]:SetText(tostring(math.floor(start / 10000)))
    w.boxes[2]:SetText(tostring(math.floor(start / 100) % 100))
    w.boxes[3]:SetText(tostring(start % 100))
    w.onDone = onDone
    w:Show()
    w:Raise()
    return w
end

-- The coins menu (click the coins in your bag).
function Giving.CoinMenu(owner)
    local items = {
        { "Set my RP coins...", function()
            Giving.AskCoins("My RP coins", Giving.Coins(), function(copper) Giving.SetCoins(copper) end)
        end },
    }
    local name = Giving.Target()
    if name then
        items[#items + 1] = { "Give RP coins to " .. name .. "...", function()
            Giving.AskCoins("Give " .. name .. " RP coins", 0, function(copper)
                local ok, why = Giving.Offer(name, nil, 0, copper)
                if not ok then RPF.Print(why) end
            end)
        end }
    else
        items[#items + 1] = { "Target someone to give them RP coins", nil, disabled = true }
    end
    UI.ShowMenu(owner, items)
end

-- Entries for the bag's shift-click menu: give this to your target.
function Giving.MenuItems(s)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    if not stack then return {} end
    local name = Giving.Target()
    if not name then return { { "Target someone to give it to them", nil, disabled = true } } end
    local items = { { "Give to " .. name, function()
        local ok, why = Giving.Offer(name, s, stack.n)
        if not ok then RPF.Print(why) end
    end } }
    if stack.n > 1 then
        items[#items + 1] = { "Give one to " .. name, function()
            local ok, why = Giving.Offer(name, s, 1)
            if not ok then RPF.Print(why) end
        end }
    end
    return items
end
