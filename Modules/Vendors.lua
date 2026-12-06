-- RP Forge: vendors (Items & Coins, 0.7).
--
-- Two kinds of shop, one shop window to buy from:
--   your stand   sell from your bag to other RP Forge users while you're online (RPF.char.stand): a name, up
--                to twelve of your items each with a price in RP coins, open or closed. Others browse it from
--                your frame ("Browse their stand").
--                  VQ  "what do you sell?"   VE  title, entries (long)   VN  closed
--                  VB  buy: buy id, entry, uid, count, price each   (the buyer's RP coins are set aside first)
--                  VS  sold: buy id, count (the item leaves the bag, the coins are yours)   VF  failed: buy id, why
--   place shops  a shop at one of your places (place.shop): your items with prices; while you're there a Shop
--                button shows, and you buy with your own RP coins.
-- Roleplay only: RP Forge items and RP coins; no game gold or items change hands.
local _, RPF = ...
local UI = RPF.UI

local Vendors = {}
RPF.Vendors = Vendors

local SEP, ITEM_SEP = "\031", "\030"
local MAX_ENTRIES = 12
Vendors.MAX_ENTRIES = MAX_ENTRIES
Vendors.RP_ONLY = "Roleplay only: RP Forge items for RP coins. No game gold or items change hands."

local function Items() return RPF.Items end
local function Coins() return RPF.Giving end
local function Send(kind, payload, target) return RPF.Comm.Send(kind, payload, "WHISPER", target) end

-- Your stand ---------------------------------------------------------------------------------------------------

function Vendors.Stand()
    if not RPF.char then return { entries = {} } end
    RPF.char.stand = RPF.char.stand or { open = false, entries = {} }
    return RPF.char.stand
end

local function StandChanged() RPF.Send("STAND_CHANGED") end

function Vendors.SetOpen(open)
    Vendors.Stand().open = open and true or false
    StandChanged()
end

function Vendors.SetTitle(title)
    title = strtrim(tostring(title or "")):sub(1, 40)
    Vendors.Stand().title = title ~= "" and title or nil
    StandChanged()
end

-- Put an item on your stand (from bag slot s), at its RP price. True, or false and why.
function Vendors.AddToStand(s)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item then return false, "There's nothing there." end
    if item.container then return false, "Containers can't be sold." end
    local stand = Vendors.Stand()
    for _, e in ipairs(stand.entries) do if e.id == item.id then return false, "It's on your stand already." end end
    if #stand.entries >= MAX_ENTRIES then return false, "Your stand holds twelve things." end
    table.insert(stand.entries, { id = item.id, price = item.price or 0 })
    StandChanged()
    return true
end

function Vendors.RemoveFromStand(i)
    table.remove(Vendors.Stand().entries, i)
    StandChanged()
end

function Vendors.SetPrice(i, copper)
    local e = Vendors.Stand().entries[i]
    if e then e.price = math.max(0, math.floor(copper or 0)); StandChanged() end
end

-- How many of an item you can sell: what's in your bag (not inside containers, not worn).
local function Stock(id)
    local slots, n = Items().Slots() or {}, 0
    for s = 1, Items().Capacity() do
        local stack = slots[s]
        if stack and stack.id == id and not next(stack.contents or {}) then n = n + stack.n end
    end
    return n
end
Vendors.Stock = Stock

-- Someone asks what you sell.
RPF.Comm.On("VQ", function(_, sender)
    local stand = Vendors.Stand()
    if not stand.open or #stand.entries == 0 then
        Send("VN", "1", sender)
        return
    end
    local parts = {}
    for i, e in ipairs(stand.entries) do
        local item = Items().Get(e.id)
        if item then
            parts[#parts + 1] = i .. "=" .. Stock(e.id) .. "=" .. (e.price or 0) .. "=" .. Coins().Encode(Coins().Pack(item, true))
        end
    end
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    send("VE", (stand.title or "") .. SEP .. table.concat(parts, ITEM_SEP), "WHISPER", sender)
end)

-- Someone buys: still on the stand at that price, still in your bag? Then it goes, and the coins are yours.
RPF.Comm.On("VB", function(payload, sender)
    local buyId, index, uid, count, price = strsplit(SEP, tostring(payload))
    index, count, price = tonumber(index), tonumber(count), tonumber(price)
    local stand = Vendors.Stand()
    local e = index and stand.entries[index]
    local item = e and Items().Get(e.id)
    local why
    if not stand.open then why = "the stand is closed"
    elseif not item or item.uid ~= uid then why = "it isn't for sale any more"
    elseif (e.price or 0) ~= price then why = "the price has changed"
    elseif not count or count < 1 or Stock(e.id) < count then why = "there aren't that many left"
    end
    if why then
        Send("VF", buyId .. SEP .. why, sender)
        return
    end
    Items().Take(e.id, count)
    Coins().AddCoins(price * count)
    Send("VS", buyId .. SEP .. count, sender)
    RPF.Print(sender .. " bought " .. Items().ColouredName(item) .. (count > 1 and (" x" .. count) or "") .. " for "
        .. Coins().CoinText(price * count) .. " RP coins.")
end)

-- Buying from someone's stand ---------------------------------------------------------------------------------

local browsing   -- { name, title, entries = { { index, stock, price, design } } }
local buying = {} -- buy id -> { from, design, count, paid }
local asked = {}
local serial = 0

function Vendors.Browse(name)
    if not name then return false, "Target the player whose stand you want to see." end
    asked[name] = GetTime()
    Send("VQ", "1", name)
    return true
end

RPF.Comm.On("VE", function(payload, sender)
    if not asked[sender] then return end
    asked[sender] = nil
    local title, list = tostring(payload):match("^([^\031]*)\031(.*)$")
    local entries = {}
    for part in (list or ""):gmatch("[^\030]+") do
        local index, stock, price, design = part:match("^(%d+)=(%d+)=(%d+)=(.*)$")
        local decoded = design and Coins().Decode(design)
        if index and type(decoded) == "table" and decoded.name then
            entries[#entries + 1] = { index = tonumber(index), stock = tonumber(stock), price = tonumber(price), design = decoded }
        end
    end
    browsing = { name = sender, title = title ~= "" and title or (sender .. "'s stand"), entries = entries }
    -- The shop window shows these same entries (so the stock goes down as you buy).
    for _, e in ipairs(entries) do
        e.item = {}
        Coins().Apply(e.item, e.design, true)
        e.item.from = sender
    end
    Vendors.ShowShop({ title = browsing.title, seller = sender, entries = entries, buy = function(i) Vendors.BuyFromStand(i, 1) end })
end)

RPF.Comm.On("VN", function(_, sender)
    if not asked[sender] then return end
    asked[sender] = nil
    RPF.Print(sender .. " has no stand open.")
end)

-- Buy count of entry i of the stand you're browsing: your RP coins are set aside until the seller answers.
function Vendors.BuyFromStand(i, count)
    local e = browsing and browsing.entries[i]
    if not e then return false end
    count = count or 1
    local total = e.price * count
    if not Coins().TakeCoins(total) then
        RPF.Print("you don't have " .. Coins().CoinText(total) .. " RP coins.")
        return false
    end
    serial = serial + 1
    local buyId = tostring(time() % 100000) .. "-" .. serial
    buying[buyId] = { from = browsing.name, design = e.design, count = count, paid = total, entry = e }
    Send("VB", buyId .. SEP .. e.index .. SEP .. e.design.uid .. SEP .. count .. SEP .. e.price, browsing.name)
    return true
end

RPF.Comm.On("VS", function(payload, sender)
    local buyId, count = strsplit(SEP, tostring(payload))
    local b = buying[buyId]
    if not b or b.from ~= sender then return end
    buying[buyId] = nil
    local item = Coins().Receive(b.design, sender)
    local added = item and Items().Add(item.id, b.count) or 0
    if added < b.count then RPF.Print("your bag is full: some of what you bought didn't fit.") end
    if b.entry then b.entry.stock = math.max(0, (b.entry.stock or 0) - b.count) end
    RPF.Print("you bought " .. (item and Items().ColouredName(item) or "it") .. " from " .. sender .. " for "
        .. Coins().CoinText(b.paid) .. " RP coins.")
    Vendors.RefreshShop()
end)

RPF.Comm.On("VF", function(payload, sender)
    local buyId, why = strsplit(SEP, tostring(payload))
    local b = buying[buyId]
    if not b or b.from ~= sender then return end
    buying[buyId] = nil
    Coins().AddCoins(b.paid) -- back to you
    RPF.Print("you couldn't buy it: " .. tostring(why) .. ". Your RP coins are back.")
end)

-- Shops at your places ----------------------------------------------------------------------------------------

function Vendors.PlaceShop(place)
    if not place then return nil end
    place.shop = place.shop or { entries = {} }
    return place.shop
end

-- The places with a shop that you're at now.
function Vendors.ShopsHere()
    local list = {}
    for _, h in ipairs(RPF.Places and RPF.Places.Here() or {}) do
        if h.place.shop and #h.place.shop.entries > 0 and not h.place.shopOff then list[#list + 1] = h.place end
    end
    return list
end

-- Buy one of entry i of a place's shop with your RP coins.
function Vendors.BuyFromPlace(place, i)
    local e = place and place.shop and place.shop.entries[i]
    local item = e and Items().Get(e.id)
    if not item then return false, "It isn't for sale any more." end
    if not Coins().TakeCoins(e.price or 0) then return false, "You don't have " .. Coins().CoinText(e.price or 0) .. " RP coins." end
    if Items().Add(item.id, 1) == 0 then
        Coins().AddCoins(e.price or 0)
        return false, "Your bag is full."
    end
    return true
end

function Vendors.OpenPlaceShop(place)
    local entries = {}
    for _, e in ipairs(place.shop and place.shop.entries or {}) do
        local item = Items().Get(e.id)
        if item then entries[#entries + 1] = { item = item, price = e.price or 0 } end
    end
    Vendors.ShowShop({ title = place.name, entries = entries, buy = function(i)
        local ok, why = Vendors.BuyFromPlace(place, i)
        if not ok then RPF.Print(why) end
        Vendors.RefreshShop()
    end })
end

-- The shop window (buying) -------------------------------------------------------------------------------------

local shop, shopSource
local ROW = 32

local function BuildShop()
    shop = CreateFrame("Frame", "RPForgeShop", UIParent, UI.BACKDROP_TEMPLATE)
    local w = shop
    w:SetSize(340, 96 + MAX_ENTRIES * ROW + 40)
    w:SetPoint("CENTER", -160, 20)
    w:SetFrameStrata("DIALOG")
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:EnableMouse(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(w, "window", "accent")
    tinsert(UISpecialFrames, "RPForgeShop")
    w.title = UI.Text(w, "", 13, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.title:SetPoint("RIGHT", -44, 0)
    w.title:SetWordWrap(false)
    w.close = UI.Button(w, "X", 24, 22)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)
    w.rpOnly = UI.Text(w, Vendors.RP_ONLY, 10, "warn")
    w.rpOnly:SetPoint("TOPLEFT", 16, -36)
    w.rpOnly:SetPoint("RIGHT", -16, 0)
    w.rpOnly:SetJustifyH("LEFT")
    w.rows = {}
    for i = 1, MAX_ENTRIES do
        local row = CreateFrame("Frame", nil, w, UI.BACKDROP_TEMPLATE)
        row:SetSize(308, ROW - 4)
        row:SetPoint("TOPLEFT", 16, -72 - (i - 1) * ROW)
        UI.Backdrop(row, "panelAlt", "border")
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 3, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.name = UI.Text(row, "", 11, "text")
        row.name:SetPoint("LEFT", 30, 0)
        row.name:SetWidth(140)
        row.name:SetWordWrap(false)
        row.price = UI.Text(row, "", 11, "text", "RIGHT")
        row.price:SetPoint("RIGHT", -58, 0)
        row.buy = UI.Button(row, "Buy", 50, 22, "primary")
        row.buy:SetPoint("RIGHT", -3, 0)
        row.buy.index = i
        row.buy:SetScript("OnClick", function(self) if shopSource then shopSource.buy(self.index) end end)
        row:SetScript("OnEnter", function(self) if self.item then Items().ShowTooltip(self, self.item) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.index = i
        w.rows[i] = row
    end
    w.coins = UI.Text(w, "", 11, "text")
    w.coins:SetPoint("BOTTOMLEFT", 16, 16)
    w.empty = UI.Text(w, "Nothing for sale.", 11, "muted")
    w.empty:SetPoint("TOPLEFT", 16, -76)
    w:Hide()
end

function Vendors.RefreshShop()
    if not shop or not shopSource then return end
    local w = shop
    w.title:SetText(shopSource.title)
    for i, row in ipairs(w.rows) do
        local e = shopSource.entries[i]
        row:SetShown(e ~= nil)
        if e then
            row.item = e.item
            UI.SetIcon(row.icon, e.item.icon or Items().DEFAULT_ICON)
            local stock = e.stock and ("  " .. UI.ColorCode("muted") .. "(" .. e.stock .. " left)|r") or ""
            row.name:SetText(Items().ColouredName(e.item) .. stock)
            row.price:SetText(Coins().CoinText(e.price))
            row.buy:SetEnabled(e.stock == nil or e.stock > 0)
        end
    end
    w.empty:SetShown(#shopSource.entries == 0)
    w:SetHeight(72 + math.max(1, #shopSource.entries) * ROW + 40)
    w.coins:SetText("Your RP coins: " .. Coins().CoinText(Coins().Coins()))
end

-- Open the shop window: { title, entries = { { item, price, stock (nil: no limit) } }, buy = function(i) }.
function Vendors.ShowShop(source)
    shopSource = source
    if not shop then BuildShop() end
    shop:Show()
    shop:Raise()
    Vendors.RefreshShop()
    return shop
end

RPF.Listen("COINS_CHANGED", function() Vendors.RefreshShop() end)

-- The stand window (selling) and the place shop editor -----------------------------------------------------------
-- One window: your stand, or a place's shop (editing). Right-click items in your bag to add them.

local editor
local editing -- nil: your stand; a place: its shop
local Render

local function Entries()
    if editing then return Vendors.PlaceShop(editing).entries end
    return Vendors.Stand().entries
end

local EDITOR_ROWS_TOP = 138 -- under the name, the hint (up to three lines) and a gap

local function BuildEditor()
    editor = CreateFrame("Frame", "RPForgeStand", UIParent, UI.BACKDROP_TEMPLATE)
    local w = editor
    w:SetSize(340, 150 + MAX_ENTRIES * ROW + 30)
    w:SetPoint("CENTER", 160, 20)
    w:SetFrameStrata("DIALOG")
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:EnableMouse(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(w, "window", "border")
    tinsert(UISpecialFrames, "RPForgeStand")
    w.heading = UI.Text(w, "", 13, "accent")
    w.heading:SetPoint("TOPLEFT", 16, -14)
    w.close = UI.Button(w, "X", 24, 22)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)
    w.name = UI.Field(w, "NAME OF YOUR STAND", 170, 40, function(text) Vendors.SetTitle(text) end)
    w.name:SetPoint("TOPLEFT", 16, -40)
    w.open = UI.Toggle(w, "Open my stand", nil, function() return Vendors.Stand().open end, function(on) Vendors.SetOpen(on) end)
    w.open:SetPoint("TOPLEFT", 200, -60)
    w.open:SetWidth(124)
    w.hint = UI.Text(w, "", 10, "muted")
    w.hint:SetPoint("TOPLEFT", 16, -94)
    w.hint:SetPoint("RIGHT", -16, 0)
    w.hint:SetJustifyH("LEFT")
    w.rows = {}
    for i = 1, MAX_ENTRIES do
        local row = CreateFrame("Button", nil, w, UI.BACKDROP_TEMPLATE)
        row:SetSize(308, ROW - 4)
        row:SetPoint("TOPLEFT", 16, -EDITOR_ROWS_TOP - (i - 1) * ROW)
        UI.Backdrop(row, "panelAlt", "border")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 3, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.name = UI.Text(row, "", 11, "text")
        row.name:SetPoint("LEFT", 30, 0)
        row.name:SetWidth(170)
        row.name:SetWordWrap(false)
        row.price = UI.Text(row, "", 11, "text", "RIGHT")
        row.price:SetPoint("RIGHT", -6, 0)
        row.index = i
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button)
            local e = Entries()[self.index]
            if not e then return end
            if button == "RightButton" then
                table.remove(Entries(), self.index)
                StandChanged()
            else
                RPF.Giving.AskCoins("Price in RP coins", e.price or 0, function(copper)
                    e.price = copper
                    StandChanged()
                end)
            end
        end)
        row:SetScript("OnEnter", function(self)
            local e = Entries()[self.index]
            local item = e and Items().Get(e.id)
            if item then
                Items().ShowTooltip(self, item)
                GameTooltip:AddLine("Click to set its price, right-click to take it off.", 0.6, 0.6, 0.6)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        w.rows[i] = row
    end
    w.empty = UI.Text(w, "", 11, "muted")
    w.empty:SetPoint("TOPLEFT", 16, -EDITOR_ROWS_TOP - 4)
    w.empty:SetPoint("RIGHT", -16, 0)
    w.empty:SetJustifyH("LEFT")
    w.rpOnly = UI.Text(w, Vendors.RP_ONLY, 10, "muted")
    w.rpOnly:SetPoint("BOTTOMLEFT", 16, 12)
    w.rpOnly:SetPoint("RIGHT", -16, 0)
    w.rpOnly:SetJustifyH("LEFT")
    w:SetScript("OnHide", function() editing = nil end)
    w:Hide()
end

Render = function()
    if not editor or not editor:IsShown() then return end
    local w = editor
    local stand = Vendors.Stand()
    w.heading:SetText(editing and ("SHOP AT " .. editing.name:upper()) or "MY STAND")
    w.name:SetShown(not editing)
    w.open:SetShown(not editing)
    if not editing then
        if not w.name.box:HasFocus() then w.name:SetValue(stand.title or "") end
        w.open:Refresh()
        w.hint:SetText("Right-click items in your bag to put them up. Click one here to set its price, right-click "
            .. "to take it off. Others buy from your bag while it's open and you're online.")
    else
        w.hint:SetText("Right-click items in your bag to sell them here (you keep yours). While you're at "
            .. editing.name .. ", a Shop button shows.")
    end
    local entries = Entries()
    -- As tall as what's on it.
    w.empty:SetShown(#entries == 0)
    w.empty:SetText(editing and "Nothing in this shop yet." or "Nothing on your stand yet.")
    w:SetHeight(EDITOR_ROWS_TOP + math.max(1, #entries) * ROW + 50)
    for i, row in ipairs(w.rows) do
        local e = entries[i]
        local item = e and Items().Get(e.id)
        row:SetShown(item ~= nil)
        if item then
            UI.SetIcon(row.icon, item.icon or Items().DEFAULT_ICON)
            local stock = not editing and ("  " .. UI.ColorCode("muted") .. "(" .. Stock(item.id) .. " in bag)|r") or ""
            row.name:SetText(Items().ColouredName(item) .. stock)
            row.price:SetText(RPF.Giving.CoinText(e.price or 0))
        end
    end
end

-- Open your stand (or a place's shop) to change it.
function Vendors.EditStand(place)
    if not editor then BuildEditor() end
    editor:Hide()
    editing = place
    editor:Show()
    editor:Raise()
    Items().OpenBag()
    Render()
end

function Vendors.Editing() return editor and editor:IsShown() and (editing or "stand") or nil end

-- Right-click in the bag while the stand (or a shop) is open: put it up for sale.
function Vendors.AddFromBag(s)
    if editing then
        local slots = Items().Slots()
        local item = slots and slots[s] and Items().Get(slots[s].id)
        if not item then return false, "There's nothing there." end
        local shopTable = Vendors.PlaceShop(editing)
        for _, e in ipairs(shopTable.entries) do if e.id == item.id then return false, "It's in the shop already." end end
        if #shopTable.entries >= MAX_ENTRIES then return false, "A shop holds twelve things." end
        table.insert(shopTable.entries, { id = item.id, price = item.price or 0 })
        StandChanged()
        return true
    end
    return Vendors.AddToStand(s)
end

RPF.Listen("STAND_CHANGED", function() Render() end)
RPF.Listen("BAG_CHANGED", function() Render() end)

-- The Shop button at a place -------------------------------------------------------------------------------------

local shopButton

function Vendors.UpdateShopButton()
    local here = Vendors.ShopsHere()
    if #here == 0 then
        if shopButton then shopButton:Hide() end
        return
    end
    if not shopButton then
        shopButton = UI.Button(UIParent, "", 160, 26, "primary")
        shopButton:SetPoint("TOP", 0, -120)
        shopButton:SetFrameStrata("MEDIUM")
        shopButton:SetMovable(true)
        shopButton:RegisterForDrag("LeftButton")
        shopButton:SetScript("OnDragStart", function(self) self:StartMoving() end)
        shopButton:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        shopButton:SetScript("OnClick", function(self) if self.place then Vendors.OpenPlaceShop(self.place) end end)
    end
    shopButton.place = here[1]
    shopButton.label:SetText("Shop: " .. here[1].name)
    shopButton:Show()
end

RPF.Listen("PLACE_ENTERED", function() Vendors.UpdateShopButton() end)
RPF.Listen("PLACE_LEFT", function() Vendors.UpdateShopButton() end)
RPF.Listen("STAND_CHANGED", function() Vendors.UpdateShopButton() end)

RPF.AddCommand("stand", "Your stand: sell RP Forge items to other players for RP coins (roleplay only)", function()
    Vendors.EditStand(nil)
end)
