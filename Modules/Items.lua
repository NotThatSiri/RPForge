-- RP Forge: items and your bag (Items & Coins, 0.7).
--
-- Items you make for roleplay: a name, an icon (game art), a quality colour, a kind, words, how many fit in a
-- stack, and what using it does (an effect, healing, a line in your RP chat or on your road; used up or not).
-- Your items are for all your characters (RPF.db.items); each character has a bag (RPF.char.bag).
--
-- RP Forge items are roleplay only. They are not the game's items, are never traded for gold, and RP Forge
-- never touches the game's trade window, mail, auction house or money. Every item's tooltip says so.
local _, RPF = ...
local UI = RPF.UI

local Items = {}
RPF.Items = Items

local BAG_SIZE = 32
local COLS = 8
local SLOT, SLOT_GAP = 36, 4
Items.BAG_SIZE = BAG_SIZE -- without bags (Containers.lua adds their slots)

-- How many slots your bag has: 32, and the slots of the bags you've put in (Containers.lua).
function Items.Capacity()
    return BAG_SIZE + (RPF.Containers and RPF.Containers.ExtraSlots() or 0)
end
Items.DEFAULT_ICON = "Interface\\Icons\\INV_Misc_Bag_10"
Items.RP_ONLY = "RP Forge Item" -- under the name in tooltips, where the game says "Soulbound"

Items.QUALITIES = { { 0, "Poor" }, { 1, "Common" }, { 2, "Uncommon" }, { 3, "Rare" }, { 4, "Epic" }, { 5, "Legendary" } }
-- The game's quality colours: 9d9d9d, ffffff, 1eff00, 0070dd, a335ee, ff8000.
local QUALITY_COLOURS = {
    [0] = { 157 / 255, 157 / 255, 157 / 255 }, [1] = { 1, 1, 1 }, [2] = { 30 / 255, 1, 0 }, [3] = { 0, 112 / 255, 221 / 255 },
    [4] = { 163 / 255, 53 / 255, 238 / 255 }, [5] = { 1, 128 / 255, 0 },
}
-- Kinds, in groups for the menu. "custom" is your own word for it (item.kindText).
Items.KIND_GROUPS = {
    { "Food and drink", { { "food", "Food" }, { "drink", "Drink" }, { "potion", "Potion" }, { "herb", "Herb" },
        { "ingredient", "Ingredient" } } },
    { "Gear", { { "weapon", "Weapon" }, { "armor", "Armor" }, { "clothing", "Clothing" }, { "jewelry", "Jewelry" },
        { "trinket", "Trinket" } } },
    { "Writing", { { "letter", "Letter" }, { "book", "Book" }, { "map", "Map" }, { "document", "Document" },
        { "poster", "Poster" } } },
    { "Goods", { { "reagent", "Reagent" }, { "gem", "Gem" }, { "tradegood", "Trade good" }, { "tool", "Tool" },
        { "key", "Key" }, { "container", "Container" } } },
    { "Keepsakes", { { "keepsake", "Keepsake" }, { "gift", "Gift" }, { "relic", "Relic" }, { "toy", "Toy" },
        { "instrument", "Instrument" }, { "junk", "Junk" } } },
}
Items.KINDS = {}
for _, group in ipairs(Items.KIND_GROUPS) do
    for _, k in ipairs(group[2]) do Items.KINDS[#Items.KINDS + 1] = k end
end
Items.KINDS[#Items.KINDS + 1] = { "other", "Other" }

local function Label(list, key)
    for _, item in ipairs(list) do if item[1] == key then return item[2] end end
    return tostring(key)
end

-- An item's kind in words: one of the list, or your own.
function Items.KindText(item)
    if item.kind == "custom" then
        return (item.kindText and item.kindText ~= "") and item.kindText or "Other"
    end
    return Label(Items.KINDS, item.kind)
end

-- The colour of a quality: { r, g, b }.
function Items.QualityColour(quality)
    return QUALITY_COLOURS[quality or 1] or QUALITY_COLOURS[1]
end

-- Text in a colour { r, g, b }.
function Items.Coloured(c, text)
    local function Byte(v) return math.floor(v * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x%s|r", Byte(c[1]), Byte(c[2]), Byte(c[3]), text)
end

function Items.ColouredName(item)
    local c = Items.QualityColour(item.quality)
    return Items.Coloured(c, item.name)
end

-- Your items ------------------------------------------------------------------------------------------------

local function Changed() RPF.Send("ITEMS_CHANGED") end
local function BagChanged() RPF.Send("BAG_CHANGED") end

function Items.All()
    RPF.db.items = RPF.db.items or {}
    return RPF.db.items
end

function Items.Get(id)
    for _, item in ipairs(Items.All()) do if item.id == id then return item end end
    return nil
end

local function Clamp(v, low, high) return math.max(low, math.min(high, math.floor(tonumber(v) or low))) end

-- A new item: { name, icon, quality, kind, text, stack, use = { effect, heal, chat, road }, consume }.
function Items.New(fields)
    fields = fields or {}
    local n = 1
    for _, item in ipairs(Items.All()) do n = math.max(n, (item.id or 0) + 1) end
    local item = {
        id = n,
        uid = "RPF-" .. time() .. "-" .. n, -- the same item, wherever it goes (giving, packs)
        name = strtrim(tostring(fields.name or "A new item")):sub(1, 50),
        icon = fields.icon or Items.DEFAULT_ICON,
        quality = Clamp(fields.quality or 1, 0, 5),
        kind = fields.kind or "other",
        text = fields.text and tostring(fields.text):sub(1, 300) or "",
        stack = Clamp(fields.stack or 20, 1, 200),
        use = fields.use or {},
        consume = fields.consume and true or false,
        slot = fields.slot,       -- worn as (Gear.TYPES), or nil
        gearType = fields.gearType, -- armor or weapon type (Gear.TypesFor), or nil
        price = fields.price,       -- in RP coins (copper), or nil
        worn = fields.worn or {}, -- what it gives while worn (Gear.lua)
    }
    table.insert(Items.All(), item)
    Changed()
    return item
end

function Items.Set(id, key, value)
    local item = Items.Get(id)
    if not item then return end
    if key == "name" then value = strtrim(tostring(value or "")):sub(1, 50); if value == "" then value = "An item" end end
    if key == "stack" then value = Clamp(value, 1, 200) end
    if key == "quality" then value = Clamp(value, 0, 5) end
    if key == "text" then value = tostring(value or ""):sub(1, 300) end
    item[key] = value
    Changed()
    BagChanged()
end

-- Delete an item: gone from your list and from this character's bag.
function Items.Remove(id)
    local all = Items.All()
    for i, item in ipairs(all) do
        if item.id == id then
            -- A bag of it leaves its bag slot first (its size is still known), then it's gone everywhere.
            if RPF.Containers then RPF.Containers.Forget(id) end
            table.remove(all, i)
            local slots = Items.Slots()
            if slots then
                for s = 1, Items.Capacity() do if slots[s] and slots[s].id == id then slots[s] = nil end end
            end
            if RPF.Gear then
                local worn = RPF.Gear.Worn()
                for position, wornId in pairs(worn) do
                    if wornId == id then worn[position] = nil; RPF.Send("GEAR_CHANGED"); RPF.Send("EFFECTS_CHANGED") end
                end
            end
            Changed()
            BagChanged()
            return
        end
    end
end

-- What using it does, in words: "Gives Tipsy, heals 5. Used up."; nil when it does nothing.
function Items.UseText(item)
    local use, parts = item.use or {}, {}
    if use.effect and use.effect ~= "" then parts[#parts + 1] = "gives " .. use.effect end
    if (use.heal or 0) > 0 then parts[#parts + 1] = "heals " .. use.heal end
    if use.chat and use.chat ~= "" then parts[#parts + 1] = "a line in your RP chat" end
    if use.road and use.road ~= "" then parts[#parts + 1] = "a line on your road" end
    if #parts == 0 then return nil end
    local text = table.concat(parts, ", ")
    text = text:sub(1, 1):upper() .. text:sub(2) .. "."
    if item.consume then text = text .. " Used up." end
    return text
end

-- The tooltip, like the game's: name in its quality colour, "RP Forge Item" where the game says "Soulbound",
-- where it's worn and its type, damage, armor and stats, green Equip and Use lines, then its words.
function Items.ShowTooltip(owner, item, count, stack)
    if not item then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local c = Items.QualityColour(item.quality)
    GameTooltip:AddLine(item.name, c[1], c[2], c[3])
    GameTooltip:AddLine(Items.RP_ONLY, 1, 1, 1)
    local wornAs = RPF.Gear and item.slot and RPF.Gear.TypeLabel(item.slot)
    if wornAs then
        -- Like the game's: "Head        Plate", then damage, armor and stats, then the green Equip lines.
        GameTooltip:AddDoubleLine(wornAs, RPF.Gear.GearTypeLabel(item) or Items.KindText(item), 1, 1, 1, 1, 1, 1)
        for _, line in ipairs(RPF.Gear.TooltipLines(item)) do
            if line[2] then GameTooltip:AddLine(line[1], 0.12, 1, 0, true) else GameTooltip:AddLine(line[1], 1, 1, 1) end
        end
    else
        GameTooltip:AddLine(Items.KindText(item), 1, 1, 1)
    end
    for _, line in ipairs(RPF.Containers and RPF.Containers.TooltipLines(item, stack) or {}) do
        if line[2] == "bad" then GameTooltip:AddLine(line[1], 1, 0.3, 0.3) else GameTooltip:AddLine(line[1], 1, 1, 1) end
    end
    local use = Items.UseText(item)
    if use then GameTooltip:AddLine("Use: " .. use, 0.12, 1, 0, true) end
    -- A blueprint starts when it's used (yours, one that came with it, or one an offer says it has).
    if item.hasBlueprint or (item.id and RPF.Blueprints and RPF.Blueprints.StartsWithItem(item.id)) then
        GameTooltip:AddLine("Use: does something special (a blueprint)", 0.12, 1, 0, true)
    end
    if item.text and item.text ~= "" then GameTooltip:AddLine("\"" .. item.text .. "\"", 1, 0.82, 0, true) end
    -- Letters, books, maps: its language, seal, pages (Writing.lua).
    for _, line in ipairs(RPF.Writing and RPF.Writing.TooltipLines(item) or {}) do
        GameTooltip:AddLine(line[1], line[2], line[3], line[4], true)
    end
    -- Like a crafted item's: who made it (items you were given).
    local maker = item.madeBy or item.from
    if maker then GameTooltip:AddLine("<Made by " .. maker .. ">", 0.12, 1, 0) end
    if (item.price or 0) > 0 and RPF.Giving then
        GameTooltip:AddLine("RP price: " .. RPF.Giving.CoinText(item.price), 1, 1, 1)
    end
    if count and count > 1 then GameTooltip:AddLine(count .. " in this stack (at most " .. item.stack .. ")", 0.7, 0.7, 0.7) end
    GameTooltip:Show()
end

-- Your bag ------------------------------------------------------------------------------------------------
-- slots[1..32] = { id, n } or nil.

function Items.Slots()
    if not RPF.char then return nil end
    RPF.char.bag = RPF.char.bag or {}
    RPF.char.bag.slots = RPF.char.bag.slots or {}
    return RPF.char.bag.slots
end

-- How many you carry: in your bag, and inside the containers in it.
function Items.Count(id)
    local slots, n = Items.Slots() or {}, 0
    for s = 1, Items.Capacity() do
        local slot = slots[s]
        if slot then
            if slot.id == id then n = n + slot.n end
            for _, inside in pairs(slot.contents or {}) do if inside.id == id then n = n + inside.n end end
        end
    end
    return n
end

-- Put n of an item in your bag: onto its stacks first, then empty slots. Returns how many fit.
function Items.Add(id, n)
    local item, slots = Items.Get(id), Items.Slots()
    if not item or not slots then return 0 end
    local left = math.max(0, math.floor(n or 1))
    local capacity = Items.Capacity()
    for s = 1, capacity do
        if left == 0 then break end
        local slot = slots[s]
        if slot and slot.id == id and slot.n < item.stack then
            local put = math.min(left, item.stack - slot.n)
            slot.n, left = slot.n + put, left - put
        end
    end
    for s = 1, capacity do
        if left == 0 then break end
        if not slots[s] then
            local put = math.min(left, item.stack)
            slots[s], left = { id = id, n = put }, left - put
        end
    end
    local added = math.floor(n or 1) - left
    if added > 0 then BagChanged() end
    return added
end

-- Take n of an item out of your bag (from the last stacks first; not from inside containers, and not a
-- container with things in it). False, and nothing taken, without enough.
function Items.Take(id, n)
    n = math.max(1, math.floor(n or 1))
    local slots = Items.Slots()
    if not slots then return false end
    local capacity, have = Items.Capacity(), 0
    for s = 1, capacity do
        local slot = slots[s]
        if slot and slot.id == id and not next(slot.contents or {}) then have = have + slot.n end
    end
    if have < n then return false end
    for s = capacity, 1, -1 do
        local slot = slots[s]
        if n == 0 then break end
        if slot and slot.id == id and not next(slot.contents or {}) then
            local take = math.min(n, slot.n)
            slot.n, n = slot.n - take, n - take
            if slot.n == 0 then slots[s] = nil end
        end
    end
    BagChanged()
    return true
end

-- Move a slot onto another: into an empty one, onto the same item's stack (as much as fits), or swap.
function Items.Move(from, to)
    local slots = Items.Slots()
    if not slots or from == to or not slots[from] then return end
    local a, b = slots[from], slots[to]
    if not b then
        slots[to], slots[from] = a, nil
    elseif b.id == a.id then
        local item = Items.Get(a.id)
        local room = (item and item.stack or b.n) - b.n
        local put = math.min(room, a.n)
        b.n, a.n = b.n + put, a.n - put
        if a.n == 0 then slots[from] = nil end
        if put == 0 then slots[to], slots[from] = a, b end
    else
        slots[to], slots[from] = a, b
    end
    BagChanged()
end

-- Split n off a stack into the first empty slot. False without an empty slot.
function Items.Split(s, n)
    local slots = Items.Slots()
    local slot = slots and slots[s]
    if not slot or slot.n < 2 then return false end
    n = math.max(1, math.min(slot.n - 1, math.floor(n or 1)))
    for t = 1, Items.Capacity() do
        if not slots[t] then
            slots[t] = { id = slot.id, n = n }
            slot.n = slot.n - n
            BagChanged()
            return true
        end
    end
    return false
end

function Items.Destroy(s)
    local slots = Items.Slots()
    if slots and slots[s] then slots[s] = nil; BagChanged() end
end

-- Can it be used? It does something itself, or a blueprint starts when it's used.
function Items.Usable(item)
    return item and (Items.UseText(item) ~= nil or (RPF.Blueprints and RPF.Blueprints.StartsWithItem(item.id))) or false
end

-- Use the item in a slot: what it does, as a rule's Then would (an effect starts over if you have it), and
-- the blueprints that start with it. Used up: one fewer. False when it does nothing.
function Items.Use(s)
    local slots = Items.Slots()
    local slot = slots and slots[s]
    local item = slot and Items.Get(slot.id)
    if not item or not Items.Usable(item) then return false end
    local use, thens = item.use or {}, {}
    if use.effect and use.effect ~= "" then thens[#thens + 1] = { kind = "add", effect = use.effect, spec = item.useSpec } end
    if (use.heal or 0) > 0 then thens[#thens + 1] = { kind = "heal", n = use.heal } end
    if use.chat and use.chat ~= "" then thens[#thens + 1] = { kind = "chat", text = use.chat } end
    if use.road and use.road ~= "" then thens[#thens + 1] = { kind = "road", text = use.road } end
    if RPF.Rules and #thens > 0 then RPF.Rules.Run({ thens = thens }) end
    if RPF.Blueprints then RPF.Blueprints.Fire("itemUsed", { item = item.id, stack = slot }) end
    if item.consume then
        slot.n = slot.n - 1
        if slot.n <= 0 then slots[s] = nil end
        BagChanged()
    end
    return true
end

-- Slots of items that were deleted (on another character) are emptied.
RPF.Listen("DATA_READY", function()
    local slots = Items.Slots()
    if not slots then return end
    for s = 1, Items.Capacity() do
        if slots[s] and not Items.Get(slots[s].id) then slots[s] = nil end
    end
end)

-- The bag window ----------------------------------------------------------------------------------------------

local bag
local held -- the slot picked up to move

-- The bag slot picked up (to put on in the equipment window), or nil.
function Items.Held() return held end
function Items.ClearHeld()
    held = nil
    BagChanged()
end

local RenderBag

local function SlotMenu(button)
    local s = button.index
    local slot = Items.Slots()[s]
    local item = slot and Items.Get(slot.id)
    if not item then return end
    local items = {}
    if RPF.Gear and item.slot then
        items[#items + 1] = { "Wear it", function() local ok, p = RPF.Gear.Equip(s); if not ok then RPF.Print(p) end end }
    end
    if RPF.Writing and RPF.Writing.Readable(item) then
        items[#items + 1] = { "Read", function() RPF.Writing.Open(item.id) end }
        if RPF.Writing.Mine(item) then items[#items + 1] = { "Write on it", function() RPF.Writing.Open(item.id, true) end } end
    end
    if Items.Usable(item) then items[#items + 1] = { "Use", function() Items.Use(s) end } end
    if RPF.Containers and item.container then
        for _, entry in ipairs(RPF.Containers.MenuItems(s)) do items[#items + 1] = entry end
    end
    if slot.n > 1 then
        items[#items + 1] = { "Split the stack in half", function() Items.Split(s, math.floor(slot.n / 2)) end }
        items[#items + 1] = { "Take one off the stack", function() Items.Split(s, 1) end }
    end
    if RPF.Giving then
        for _, entry in ipairs(RPF.Giving.MenuItems(s)) do items[#items + 1] = entry end
    end
    items[#items + 1] = { "Change this item", function() Items.OpenMaker(item.id) end }
    items[#items + 1] = "-"
    items[#items + 1] = { slot.n > 1 and ("Throw away all " .. slot.n) or "Throw it away", function()
        local inside = slot.contents and next(slot.contents) and " and everything in it" or ""
        UI.ShowMenu(button, { { "Throw away " .. item.name .. (slot.n > 1 and (" x" .. slot.n) or "") .. inside, function() Items.Destroy(s) end },
            { "Keep it", nil } })
    end }
    UI.ShowMenu(button, items)
end

-- Slot button s of the bag window (made when the bag first has that many slots).
local GRID_TOP = -120 -- under the title, the row of buttons and the row of bag slots
local FOOTER = 104    -- RP coins, the hint and the roleplay-only line under the slots
local function SlotButton(s)
    if bag.slots[s] then return bag.slots[s] end
    local b = CreateFrame("Button", nil, bag, UI.BACKDROP_TEMPLATE)
    b:SetSize(SLOT, SLOT)
    local col, row = (s - 1) % COLS, math.floor((s - 1) / COLS)
    b:SetPoint("TOPLEFT", 16 + col * (SLOT + SLOT_GAP), GRID_TOP - row * (SLOT + SLOT_GAP))
    b.index = s
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.count = UI.Text(b, "", 11, "text", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", -3, 3)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        local slot = Items.Slots()[self.index]
        if button == "RightButton" then
            held = nil
            local item = slot and Items.Get(slot.id)
            if item and RPF.Trade and RPF.Trade.Active() and not IsShiftKeyDown() then
                -- Trading: it goes in the trade.
                local ok, problem = RPF.Trade.AddFromBag(self.index)
                if not ok then RPF.Print(problem) end
            elseif item and RPF.Vendors and RPF.Vendors.Editing() and not IsShiftKeyDown() then
                -- Your stand (or a place's shop) is open: it goes up for sale.
                local ok, problem = RPF.Vendors.AddFromBag(self.index)
                if not ok then RPF.Print(problem) end
            elseif item and item.container and RPF.Containers and not IsShiftKeyDown() then
                local button = self
                RPF.Containers.RightClick(self.index, function() SlotMenu(button) end)
            elseif item and item.slot and RPF.Gear and not IsShiftKeyDown() then
                local ok, problem = RPF.Gear.Equip(self.index)
                if not ok then RPF.Print(problem) end
            elseif item and RPF.Writing and RPF.Writing.Readable(item) and not IsShiftKeyDown() then
                RPF.Writing.Open(item.id)
            elseif item and Items.Usable(item) and not IsShiftKeyDown() then
                Items.Use(self.index)
            else
                SlotMenu(self)
            end
        elseif IsShiftKeyDown() and slot then
            held = nil
            -- Typing in a chat box: a link to it goes in (Links.lua); otherwise the menu.
            if not (RPF.Links and RPF.Links.Insert(Items.Get(slot.id))) then SlotMenu(self) end
        elseif held then
            Items.Move(held, self.index)
            held = nil
        elseif slot then
            held = self.index
        end
        RenderBag()
    end)
    b:SetScript("OnEnter", function(self)
        local slot = Items.Slots()[self.index]
        if slot then Items.ShowTooltip(self, Items.Get(slot.id), slot.n, slot) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bag.slots[s] = b
    return b
end

local function BuildBag()
    bag = CreateFrame("Frame", "RPForgeBag", UIParent, UI.BACKDROP_TEMPLATE)
    local width = 16 * 2 + COLS * (SLOT + SLOT_GAP) - SLOT_GAP
    bag:SetSize(width, -GRID_TOP + 4 * (SLOT + SLOT_GAP) + FOOTER)
    bag:SetPoint("CENTER", 260, 0)
    bag:SetFrameStrata("DIALOG")
    bag:SetToplevel(true)
    bag:SetClampedToScreen(true)
    bag:EnableMouse(true)
    bag:SetMovable(true)
    bag:RegisterForDrag("LeftButton")
    bag:SetScript("OnDragStart", function(self) self:StartMoving() end)
    bag:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    bag:SetScript("OnHide", function() held = nil end)
    UI.Backdrop(bag, "window", "border")
    tinsert(UISpecialFrames, "RPForgeBag")
    bag.title = UI.Text(bag, "MY BAG", 13, "accent")
    bag.title:SetPoint("TOPLEFT", 16, -14)
    -- A row of buttons under the title.
    bag.trade = UI.Button(bag, "Trade", 62, 24)
    bag.trade:SetPoint("TOPLEFT", 16, -42)
    bag.gear = UI.Button(bag, "My gear", 72, 24)
    bag.gear:SetPoint("LEFT", bag.trade, "RIGHT", 6, 0)
    bag.gear:SetScript("OnClick", function()
        if not RPF.Gear then return end
        if RPF.Gear.InventorySplit() then RPF.Gear.Toggle() else bag:Hide(); RPF.Gear.OpenInventory() end
    end)
    bag.stand = UI.Button(bag, "My stand", 76, 24)
    bag.stand:SetPoint("LEFT", bag.gear, "RIGHT", 6, 0)
    bag.stand:SetScript("OnClick", function() if RPF.Vendors then RPF.Vendors.EditStand(nil) end end)
    UI.Tooltip(bag.stand, "My stand", "Sell RP Forge items to other players for RP coins while you're online. Roleplay only.")
    bag.make = UI.Button(bag, "Make items", 86, 24)
    bag.make:SetPoint("LEFT", bag.stand, "RIGHT", 6, 0)
    bag.trade:SetScript("OnClick", function() if RPF.Trade then RPF.Trade.WithTarget() end end)
    UI.Tooltip(bag.trade, "Trade", "Trade RP Forge items and RP coins with the player you target. Roleplay only: no game gold or items change hands.")
    bag.make:SetScript("OnClick", function() Items.OpenMaker() end)
    bag.close = UI.Button(bag, "X", 26, 24)
    bag.close:SetPoint("TOPRIGHT", -10, -10)
    bag.close:SetScript("OnClick", function() bag:Hide() end)
    bag.slots = {}
    -- The row of bag slots (Containers.lua): bags put here make the bag bigger.
    if RPF.Containers then RPF.Containers.BuildBagRow(bag, -76) end
    -- RP coins: click to set them or give some.
    bag.coins = CreateFrame("Button", nil, bag)
    bag.coins:SetPoint("BOTTOMLEFT", 16, 80)
    bag.coins:SetPoint("RIGHT", -16, 0)
    bag.coins:SetHeight(16)
    bag.coins.text = UI.Text(bag.coins, "", 12, "text")
    bag.coins.text:SetPoint("LEFT")
    bag.coins:SetScript("OnClick", function(self) if RPF.Giving then RPF.Giving.CoinMenu(self) end end)
    bag.coins:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("RP coins", 1, 1, 1)
        GameTooltip:AddLine("Roleplay only: they have nothing to do with your gold. Click to set yours, or to give some to the player you target.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    bag.coins:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bag.hint = UI.Text(bag, "Right-click to use or wear. Click to pick up and put down. Shift-click for more, or to link it while typing.", 10, "muted")
    bag.hint:SetPoint("BOTTOMLEFT", 16, 42)
    bag.hint:SetPoint("RIGHT", -16, 0)
    bag.hint:SetJustifyH("LEFT")
    bag.rpOnly = UI.Text(bag, "Roleplay only: RP Forge items are not game items and have no gold value.", 10, "muted")
    bag.rpOnly:SetPoint("BOTTOMLEFT", 16, 12)
    bag.rpOnly:SetPoint("RIGHT", -16, 0)
    bag.rpOnly:SetJustifyH("LEFT")
    bag:Hide()
end

RenderBag = function()
    if not bag then return end
    local slots = Items.Slots() or {}
    local capacity = Items.Capacity()
    for s = 1, capacity do SlotButton(s):Show() end
    for s = capacity + 1, #bag.slots do bag.slots[s]:Hide() end
    bag:SetHeight(-GRID_TOP + math.ceil(capacity / COLS) * (SLOT + SLOT_GAP) + FOOTER)
    if RPF.Giving then bag.coins.text:SetText("RP coins:  " .. RPF.Giving.CoinText(RPF.Giving.Coins())) end
    if RPF.Containers then RPF.Containers.RenderBagRow(bag) end
    for s = 1, capacity do
        local b = bag.slots[s]
        local slot = slots[s]
        local item = slot and Items.Get(slot.id)
        if item then
            UI.SetIcon(b.icon, item.icon or Items.DEFAULT_ICON)
            b.icon:Show()
            b.count:SetText(slot.n > 1 and tostring(slot.n) or "")
            UI.Backdrop(b, "panelAlt", held == s and "accent" or "border")
            local c = Items.QualityColour(item.quality)
            if held ~= s and (item.quality or 1) ~= 1 then b:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
        else
            b.icon:Hide()
            b.count:SetText("")
            UI.Backdrop(b, "panelAlt", "border")
        end
    end
end

function Items.OpenBag()
    if not bag then BuildBag() end
    bag:Show()
    bag:Raise()
    RenderBag()
    return bag
end

function Items.BagShown() return bag ~= nil and bag:IsShown() end

function Items.ToggleBag()
    if bag and bag:IsShown() then bag:Hide() else Items.OpenBag() end
end

RPF.Listen("BAG_CHANGED", function() if bag and bag:IsShown() then RenderBag() end end)
RPF.Listen("COINS_CHANGED", function() if bag and bag:IsShown() then RenderBag() end end)
RPF.Listen("ITEMS_CHANGED", function() if bag and bag:IsShown() then RenderBag() end end)

-- The Items page: make and change your items ---------------------------------------------------------------

local ROWS = 11
local page
local selected
local putCount = 1
local offset = 0 -- the list scrolls with the mouse wheel
local editorTab = "use"

local function Selected() return selected and Items.Get(selected) end

local Render

-- small: a narrower one (for a row of six).
local function Stepper(parent, get, set, low, high, small)
    local f = CreateFrame("Frame", nil, parent)
    local button, value = small and 18 or 22, small and 26 or 36
    f:SetSize(button * 2 + value, 24)
    f.minus = UI.Button(f, "-", button, button)
    f.minus:SetPoint("LEFT")
    f.value = UI.Text(f, "0", 12, "text", "CENTER")
    f.value:SetPoint("LEFT", f.minus, "RIGHT", 0, 0)
    f.value:SetWidth(value)
    f.plus = UI.Button(f, "+", button, button)
    f.plus:SetPoint("LEFT", f.value, "RIGHT", 0, 0)
    local function Step(by)
        -- Shift: steps of 10.
        if IsShiftKeyDown and IsShiftKeyDown() then by = by * 10 end
        set(math.max(low, math.min(high, get() + by)))
        f:Show_()
    end
    f.minus:SetScript("OnClick", function() Step(-1) end)
    f.plus:SetScript("OnClick", function() Step(1) end)
    function f:Show_() f.value:SetText(tostring(get())) end
    return f
end

local function UseOf()
    local item = Selected()
    if item then item.use = item.use or {} end
    return item and item.use
end

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 324, -64)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e

    e.icon = UI.IconButton(e, 40, function()
        local item = Selected()
        if item then UI.PickIcon(item.icon, function(icon) Items.Set(item.id, "icon", icon) end) end
    end)
    e.icon:SetPoint("TOPLEFT", 0, -4)
    e.icon:HookScript("OnEnter", function(self) Items.ShowTooltip(self, Selected()) end)
    e.icon:HookScript("OnLeave", function() GameTooltip:Hide() end)
    e.name = UI.Field(e, "NAME (CLICK THE ICON TO CHANGE IT)", 250, 50, function(text)
        if selected then Items.Set(selected, "name", text) end
    end)
    e.name:SetPoint("TOPLEFT", 52, 0)
    e.delete = UI.Button(e, "Delete", 70, 24)
    e.delete:SetPoint("TOPRIGHT", 0, -16)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        local item = Selected()
        if not item then return end
        UI.ShowMenu(self, { { "Delete " .. item.name .. " (and take it out of this bag)", function()
            Items.Remove(id)
            local first = Items.All()[1]
            selected = first and first.id
            Render()
        end }, { "Keep it", nil } })
    end)

    local qualityLabel = UI.Text(e, "QUALITY", 10, "muted")
    qualityLabel:SetPoint("TOPLEFT", 0, -54)
    e.quality = UI.MakeDropdown(UI.Button(e, "", 130, 24))
    e.quality:SetPoint("TOPLEFT", 0, -70)
    e.quality:SetScript("OnClick", function(self)
        local item = Selected()
        if not item then return end
        local list = {}
        for _, q in ipairs(Items.QUALITIES) do
            local quality = q[1]
            local c = Items.QualityColour(quality)
            list[#list + 1] = { Items.Coloured(c, q[2]),
                function() Items.Set(item.id, "quality", quality) end, checked = item.quality == quality }
        end
        UI.ShowMenu(self, list)
    end)
    local kindLabel = UI.Text(e, "KIND", 10, "muted")
    kindLabel:SetPoint("TOPLEFT", 140, -54)
    -- The kinds: a group opens its kinds; "Your own kind" lets you type one.
    local function KindMenu(owner)
        local item = Selected()
        if not item then return end
        local list = {}
        for _, group in ipairs(Items.KIND_GROUPS) do
            local has = false
            for _, k in ipairs(group[2]) do if k[1] == item.kind then has = true end end
            list[#list + 1] = { group[1] .. "  >", function()
                local sub = {}
                for _, k in ipairs(group[2]) do
                    local kind = k[1]
                    sub[#sub + 1] = { k[2], function() Items.Set(item.id, "kind", kind) end, checked = item.kind == kind }
                end
                UI.ShowMenu(owner, sub)
            end, checked = has }
        end
        list[#list + 1] = { "Other", function() Items.Set(item.id, "kind", "other") end, checked = item.kind == "other" }
        list[#list + 1] = "-"
        list[#list + 1] = { "Your own kind...", function()
            Items.Set(item.id, "kind", "custom")
            e.kindCustom:SetFocus()
        end, checked = item.kind == "custom" }
        UI.ShowMenu(owner, list)
    end
    e.kind = UI.MakeDropdown(UI.Button(e, "", 120, 24))
    e.kind:SetPoint("TOPLEFT", 140, -70)
    e.kind:SetScript("OnClick", function(self) KindMenu(self) end)
    -- Your own kind: type it; the chevron goes back to the list.
    e.kindCustom = UI.EditBox(e, 92, 24)
    e.kindCustom:SetPoint("TOPLEFT", 140, -70)
    e.kindCustom:SetMaxLetters(30)
    e.kindCustom:SetScript("OnTextChanged", function(self, userInput)
        if userInput and selected then
            local item = Selected()
            if item then item.kindText = strtrim(self:GetText() or ""):sub(1, 30); Changed() end
        end
    end)
    UI.Tooltip(e.kindCustom, "Your own kind", "Type what kind of thing it is: Wanted poster, Holy relic, Family heirloom...")
    e.kindPick = UI.MakeDropdown(UI.Button(e, "", 26, 24))
    e.kindPick:SetPoint("LEFT", e.kindCustom, "RIGHT", 2, 0)
    e.kindPick:SetScript("OnClick", function(self) KindMenu(self) end)
    e.kindCustom:Hide()
    e.kindPick:Hide()
    local stackLabel = UI.Text(e, "MOST IN A STACK", 10, "muted")
    stackLabel:SetPoint("TOPLEFT", 270, -54)
    e.stack = Stepper(e, function() local item = Selected(); return item and item.stack or 1 end,
        function(v) if selected then Items.Set(selected, "stack", v) end end, 1, 200)
    e.stack:SetPoint("TOPLEFT", 270, -70)

    -- Two tabs: words and what using it does, or what it gives when worn.
    e.tab = UI.Segmented(e, { { "use", "Words and use" }, { "worn", "When worn" }, { "box", "Container" }, { "flow", "Workflow" } }, 104, function(key)
        editorTab = key
        Render()
    end)
    e.tab:SetPoint("TOPLEFT", 0, -104)
    local u = CreateFrame("Frame", nil, e)
    u:SetPoint("TOPLEFT", 0, -136)
    u:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    u:SetHeight(200)
    e.useTab = u
    local wt = CreateFrame("Frame", nil, e)
    wt:SetPoint("TOPLEFT", 0, -136)
    wt:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    wt:SetHeight(220)
    e.wornTab = wt

    e.text = UI.TextArea(u, "WORDS ON IT (SHOWN IN ITS TOOLTIP)", 40, 300, function(text)
        if selected then Items.Set(selected, "text", text) end
    end)
    e.text:SetPoint("TOPLEFT", 0, 0)
    e.text:SetPoint("RIGHT", u, "RIGHT", 0, 0)
    -- Letters, books, maps: what's written on it, in the reading window (Writing.lua).
    e.write = UI.Button(u, "Write on it...", 110, 18)
    e.write:SetPoint("TOPRIGHT", u, "TOPRIGHT", 0, 2)
    e.write:SetScript("OnClick", function() if selected and RPF.Writing then RPF.Writing.Open(selected, true) end end)
    UI.Tooltip(e.write, "Write on it", "Letters, books, documents, posters and maps: write their pages, the language they're in, a seal or a spot on the map. People you give it to can read it.")

    -- When used.
    local useLabel = UI.Text(u, "WHEN USED: AN EFFECT", 10, "muted")
    useLabel:SetPoint("TOPLEFT", 0, -68)
    e.effect = UI.MakeDropdown(UI.Button(u, "", 180, 24))
    e.effect:SetPoint("TOPLEFT", 0, -84)
    e.effect:SetScript("OnClick", function(self)
        local use = UseOf()
        if not use then return end
        local list = { { "No effect", function() use.effect = nil; Changed() end, checked = not use.effect } }
        for _, name in ipairs(RPF.Rules and RPF.Rules.EffectNames() or {}) do
            list[#list + 1] = { name, function() use.effect = name; Changed() end, checked = use.effect == name }
        end
        UI.ShowMenu(self, list)
    end)
    UI.Tooltip(e.effect, "An effect", "Using it puts this effect on you: a ready-made one or one you saved (Effects).")
    e.heal = Stepper(u, function() local use = UseOf(); return use and use.heal or 0 end,
        function(v) local use = UseOf(); if use then use.heal = v; Changed() end end, 0, 999)
    e.heal:SetPoint("LEFT", e.effect, "RIGHT", 12, 0)
    local healLabel = UI.Text(u, "HEALS", 10, "muted")
    healLabel:SetPoint("BOTTOMLEFT", e.heal, "TOPLEFT", 0, 4)
    e.consume = UI.Toggle(u, "Used up", nil, function() local item = Selected() return item and item.consume end,
        function(on) if selected then Items.Set(selected, "consume", on and true or false) end end)
    e.consume:SetPoint("LEFT", e.heal, "RIGHT", 14, 0)
    e.consume:SetWidth(90)
    e.chat = UI.Field(u, "A LINE IN MY RP CHAT", 200, 120, function(text)
        local use = UseOf(); if use then use.chat = strtrim(text) ~= "" and strtrim(text) or nil; Changed() end
    end)
    e.chat:SetPoint("TOPLEFT", 0, -118)
    e.chat:SetPoint("RIGHT", u, "CENTER", -6, 0)
    e.road = UI.Field(u, "A LINE ON MY ROAD", 200, 120, function(text)
        local use = UseOf(); if use then use.road = strtrim(text) ~= "" and strtrim(text) or nil; Changed() end
    end)
    e.road:SetPoint("TOPLEFT", u, "TOP", 6, -118)
    e.road:SetPoint("RIGHT", u, "RIGHT", 0, 0)
    -- Its price in RP coins (for shops).
    local priceLabel = UI.Text(u, "RP PRICE (GOLD, SILVER, COPPER)", 10, "muted")
    priceLabel:SetPoint("TOPLEFT", 0, -192)
    e.price = {}
    for i = 1, 3 do
        local box = UI.EditBox(u, 56, 24)
        box:SetPoint("TOPLEFT", (i - 1) * 62, -208)
        box:SetNumeric(true)
        box:SetMaxLetters(i == 1 and 5 or 2)
        box:SetScript("OnTextChanged", function(self, userInput)
            local item = Selected()
            if not (userInput and item and RPF.Giving) then return end
            local copper = RPF.Giving.ToCopper(e.price[1]:GetText(), e.price[2]:GetText(), e.price[3]:GetText())
            item.price = copper > 0 and copper or nil
            Changed()
        end)
        e.price[i] = box
    end
    -- More than this: a blueprint (Blueprints.lua) that starts when it's used.
    e.toBlueprint = UI.Button(u, "Open as blueprint", 140, 22)
    e.toBlueprint:SetPoint("TOPRIGHT", u, "TOPRIGHT", 0, -58)
    e.toBlueprint:SetScript("OnClick", function()
        local item = Selected()
        if not item or not RPF.Blueprints then return end
        local bp = RPF.Blueprints.FromItem(item)
        if RPF.BlueprintEditor then RPF.BlueprintEditor.Open(bp.id) end
    end)
    UI.Tooltip(e.toBlueprint, "Open as blueprint", "Turn what using it does into a blueprint, to add checks, chances, "
        .. "dice and more. It travels with the item when you give, trade or sell it.")
    e.useText = UI.Text(u, "", 11, "good")
    e.useText:SetPoint("TOPLEFT", 0, -170)
    e.useText:SetPoint("RIGHT", u, "RIGHT", 0, 0)
    e.useText:SetJustifyH("LEFT")

    -- When worn (Gear.lua).
    local function Worn()
        local item = Selected()
        if item then item.worn = item.worn or {} end
        return item and item.worn
    end
    local function WornChanged()
        Changed()
        if RPF.Gear then RPF.Send("GEAR_CHANGED"); RPF.Send("EFFECTS_CHANGED") end
    end
    local slotLabel = UI.Text(wt, "WORN ON", 10, "muted")
    slotLabel:SetPoint("TOPLEFT", 0, 0)
    e.slot = UI.MakeDropdown(UI.Button(wt, "", 150, 24))
    e.slot:SetPoint("TOPLEFT", 0, -16)
    e.slot:SetScript("OnClick", function(self)
        local item = Selected()
        if not item or not RPF.Gear then return end
        local function SetSlot(key)
            item.slot = key
            -- A type that doesn't go with the new place is dropped.
            local ok = false
            for _, t in ipairs(key and RPF.Gear.TypesFor(key) or {}) do if t[1] == item.gearType then ok = true end end
            if not ok then item.gearType = nil end
            Items.Set(item.id, "slot", key)
            WornChanged()
        end
        local list = { { "Not worn", function() SetSlot(nil) end, checked = not item.slot } }
        for _, t in ipairs(RPF.Gear.TYPES) do
            local key = t[1]
            list[#list + 1] = { t[2], function() SetSlot(key) end, checked = item.slot == key }
        end
        UI.ShowMenu(self, list)
    end)
    -- Its type: Cloth to Plate for armor, Sword to Gun for weapons (only those that go where it's worn).
    local gearTypeLabel = UI.Text(wt, "TYPE", 10, "muted")
    gearTypeLabel:SetPoint("TOPLEFT", 158, 0)
    e.gearType = UI.MakeDropdown(UI.Button(wt, "", 120, 24))
    e.gearType:SetPoint("TOPLEFT", 158, -16)
    e.gearType:SetScript("OnClick", function(self)
        local item = Selected()
        if not item or not RPF.Gear then return end
        local types = RPF.Gear.TypesFor(item.slot)
        if #types == 0 then
            UI.ShowMenu(self, { { item.slot and "No types for this place" or "Pick what it's worn on first", nil, disabled = true } })
            return
        end
        local list = { { "No type", function() Items.Set(item.id, "gearType", nil); WornChanged() end, checked = not item.gearType } }
        for _, t in ipairs(types) do
            local key = t[1]
            list[#list + 1] = { t[2], function()
                Items.Set(item.id, "gearType", key)
                -- Armor and weapons are those kinds too.
                local armorType = false
                for _, a in ipairs(RPF.Gear.ARMOR_TYPES) do if a[1] == key then armorType = true end end
                if armorType and item.kind ~= "armor" then Items.Set(item.id, "kind", "armor") end
                for _, wtype in ipairs(RPF.Gear.WEAPON_TYPES) do
                    if wtype[1] == key and item.kind ~= "weapon" then Items.Set(item.id, "kind", "weapon") end
                end
                WornChanged()
            end, checked = item.gearType == key }
        end
        UI.ShowMenu(self, list)
    end)
    local armorLabel = UI.Text(wt, "ARMOR", 10, "muted")
    armorLabel:SetPoint("TOPLEFT", 290, 0)
    e.armor = Stepper(wt, function() local w = Worn(); return w and w.armor or 0 end,
        function(v) local w = Worn(); if w then w.armor = v ~= 0 and v or nil; WornChanged() end end, -5, 20)
    e.armor:SetPoint("TOPLEFT", 290, -16)
    local hpLabel = UI.Text(wt, "MAX HEALTH", 10, "muted")
    hpLabel:SetPoint("TOPLEFT", 290, -112)
    e.wornHp = Stepper(wt, function() local w = Worn(); return w and w.maxHp or 0 end,
        function(v) local w = Worn(); if w then w.maxHp = v ~= 0 and v or nil; WornChanged() end end, -50, 100)
    e.wornHp:SetPoint("TOPLEFT", 290, -128)
    -- Abilities: six small steppers.
    local abilitiesLabel = UI.Text(wt, "ABILITIES WHILE WORN", 10, "muted")
    abilitiesLabel:SetPoint("TOPLEFT", 0, -50)
    e.wornAbilities = {}
    for i, a in ipairs(RPF.Sheet and RPF.Sheet.ABILITIES or {}) do
        local key = a[1]
        local x = (i - 1) * 72
        local name = UI.Text(wt, key, 10, "text")
        name:SetPoint("TOPLEFT", x, -66)
        local s = Stepper(wt, function() local w = Worn(); return w and w.abilities and w.abilities[key] or 0 end,
            function(v)
                local w = Worn()
                if not w then return end
                w.abilities = w.abilities or {}
                w.abilities[key] = v ~= 0 and v or nil
                WornChanged()
            end, -5, 5, true)
        s:SetPoint("TOPLEFT", x, -80)
        e.wornAbilities[key] = s
    end
    -- One skill.
    local skillLabel = UI.Text(wt, "A SKILL WHILE WORN", 10, "muted")
    skillLabel:SetPoint("TOPLEFT", 0, -112)
    e.wornSkill = UI.MakeDropdown(UI.Button(wt, "", 150, 24))
    e.wornSkill:SetPoint("TOPLEFT", 0, -128)
    e.wornSkill:SetScript("OnClick", function(self)
        local w = Worn()
        if not w then return end
        local list = { { "No skill", function() w.skill, w.skillBonus = nil, nil; WornChanged() end, checked = not w.skill } }
        for _, s in ipairs(RPF.Sheet.SKILLS) do
            local key = s[1]
            list[#list + 1] = { s[2], function() w.skill = key; w.skillBonus = w.skillBonus or 1; WornChanged() end, checked = w.skill == key }
        end
        UI.ShowMenu(self, list)
    end)
    e.wornSkillBonus = Stepper(wt, function() local w = Worn(); return w and w.skillBonus or 0 end,
        function(v) local w = Worn(); if w and w.skill then w.skillBonus = v; WornChanged() end end, -5, 5)
    e.wornSkillBonus:SetPoint("LEFT", e.wornSkill, "RIGHT", 8, 0)
    -- A weapon: damage dice and which ability it uses.
    local damageLabel = UI.Text(wt, "WEAPON DAMAGE (LIKE 1d8; EMPTY: NOT A WEAPON)", 10, "muted")
    damageLabel:SetPoint("TOPLEFT", 0, -162)
    e.damage = UI.EditBox(wt, 70, 24)
    e.damage:SetPoint("TOPLEFT", 0, -178)
    e.damage:SetMaxLetters(12)
    e.damage:SetScript("OnTextChanged", function(self, userInput)
        local w = Worn()
        if not (userInput and w) then return end
        local text = strtrim(self:GetText() or ""):lower()
        local ok = text == "" or (RPF.Dice and RPF.Dice.Parse(text))
        w.damage = (text ~= "" and ok) and text or nil
        WornChanged()
    end)
    e.damageType = UI.EditBox(wt, 110, 24)
    e.damageType:SetPoint("LEFT", e.damage, "RIGHT", 6, 0)
    e.damageType:SetMaxLetters(20)
    e.damageType:SetScript("OnTextChanged", function(self, userInput)
        local w = Worn()
        if userInput and w then w.damageType = strtrim(self:GetText() or "") ~= "" and strtrim(self:GetText()) or nil; WornChanged() end
    end)
    UI.Tooltip(e.damageType, "Kind of damage", "slashing, piercing, fire... (only words, for the tooltip).")
    e.damageAbility = UI.MakeDropdown(UI.Button(wt, "", 120, 24))
    e.damageAbility:SetPoint("LEFT", e.damageType, "RIGHT", 6, 0)
    e.damageAbility:SetScript("OnClick", function(self)
        local w = Worn()
        if not w then return end
        local list = {}
        for _, a in ipairs({ { "STR", "Strength" }, { "DEX", "Dexterity" } }) do
            local key = a[1]
            list[#list + 1] = { "With " .. a[2], function() w.ability = key; WornChanged() end, checked = (w.ability or "STR") == key }
        end
        UI.ShowMenu(self, list)
    end)
    e.wornText = UI.Text(wt, "", 11, "text")
    e.wornText:SetPoint("TOPLEFT", 0, -210)
    e.wornText:SetPoint("RIGHT", wt, "RIGHT", 0, 0)
    e.wornText:SetJustifyH("LEFT")

    -- As a container (Containers.lua): a bag that makes your bag bigger, or a container you open.
    -- Its workflow: the blueprints that start when it's used (Blueprints.lua). They're part of the item: they
    -- travel with it when you give, trade or sell it.
    local ft = CreateFrame("Frame", nil, e)
    ft:SetPoint("TOPLEFT", 0, -136)
    ft:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    ft:SetHeight(220)
    e.flowTab = ft
    e.flowText = UI.Text(ft, "", 11, "text")
    e.flowText:SetPoint("TOPLEFT", 0, 0)
    e.flowText:SetPoint("RIGHT", ft, "RIGHT", 0, 0)
    e.flowText:SetJustifyH("LEFT")
    e.flowText:SetSpacing(3)
    e.flowRows = {}
    for i = 1, 4 do
        local row = UI.Button(ft, "", 300, 24)
        row:SetPoint("TOPLEFT", 0, -64 - (i - 1) * 30)
        row.label:SetWidth(280)
        row:SetScript("OnClick", function(self) if self.id and RPF.BlueprintEditor then RPF.BlueprintEditor.Open(self.id) end end)
        e.flowRows[i] = row
    end
    e.newFlow = UI.Button(ft, "+ New workflow", 140, 24, "primary")
    e.newFlow:SetPoint("TOPLEFT", 0, -64 - 4 * 30 - 6)
    e.newFlow:SetScript("OnClick", function()
        local item = Selected()
        if not item or not RPF.Blueprints then return end
        -- The first one takes what using it does now (so nothing happens twice); more start empty.
        local bp
        if #RPF.Blueprints.ForItem(item.id) == 0 then
            bp = RPF.Blueprints.FromItem(item)
        else
            bp = RPF.Blueprints.New(item.name)
            local start = RPF.Blueprints.AddNode(bp, "itemUsed", 20, 40)
            start.p.item = item.id
        end
        if RPF.BlueprintEditor then RPF.BlueprintEditor.Open(bp.id) end
    end)

    local ct = CreateFrame("Frame", nil, e)
    ct:SetPoint("TOPLEFT", 0, -136)
    ct:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    ct:SetHeight(200)
    e.boxTab = ct
    local function Box()
        local item = Selected()
        return item and item.container
    end
    local function BoxChanged()
        Changed()
        RPF.Send("BAG_CHANGED")
    end
    local boxKindLabel = UI.Text(ct, "IS IT A CONTAINER?", 10, "muted")
    boxKindLabel:SetPoint("TOPLEFT", 0, 0)
    e.boxKind = UI.MakeDropdown(UI.Button(ct, "", 250, 24))
    e.boxKind:SetPoint("TOPLEFT", 0, -16)
    e.boxKind:SetScript("OnClick", function(self)
        local item = Selected()
        if not item or not RPF.Containers then return end
        local list = { { "Not a container", function()
            -- A bag in a bag slot, or a container with things in it, keeps being one.
            item.container = nil
            BoxChanged()
        end, checked = not item.container } }
        for _, k in ipairs(RPF.Containers.KINDS) do
            local kind = k[1]
            list[#list + 1] = { k[2], function()
                item.container = item.container or { size = 8 }
                item.container.kind = kind
                item.container.size = math.min(item.container.size or 8, RPF.Containers.MAX_SIZE[kind])
                if kind == "bag" then item.container.holds, item.container.key = nil, nil end
                -- Containers don't stack, and aren't worn.
                item.stack, item.slot = 1, nil
                BoxChanged()
            end, checked = item.container and item.container.kind == kind }
        end
        UI.ShowMenu(self, list)
    end)
    local sizeLabel = UI.Text(ct, "SLOTS", 10, "muted")
    sizeLabel:SetPoint("TOPLEFT", 266, 0)
    e.boxSize = Stepper(ct, function() local c = Box(); return c and c.size or 8 end, function(v)
        local c = Box()
        if not c then return end
        -- A bag in a bag slot keeps its size (its slots are in use).
        for _, id in pairs(RPF.Containers.Bags()) do
            if id == selected then RPF.Print("Take the bag out of its bag slot first."); return end
        end
        c.size = math.max(1, math.min(RPF.Containers.MAX_SIZE[c.kind] or 16, v))
        BoxChanged()
    end, 1, 20)
    e.boxSize:SetPoint("TOPLEFT", 266, -16)
    local holdsLabel = UI.Text(ct, "HOLDS", 10, "muted")
    holdsLabel:SetPoint("TOPLEFT", 0, -52)
    e.boxHolds = UI.MakeDropdown(UI.Button(ct, "", 200, 24))
    e.boxHolds:SetPoint("TOPLEFT", 0, -68)
    e.boxHolds:SetScript("OnClick", function(self)
        local c = Box()
        if not c or c.kind ~= "box" then return end
        local list = { { "Anything", function() c.holds = nil; BoxChanged() end, checked = not c.holds } }
        for _, group in ipairs(Items.KIND_GROUPS) do
            local name = group[1]
            list[#list + 1] = { "Only " .. name:lower(), function() c.holds = name; BoxChanged() end, checked = c.holds == name }
        end
        UI.ShowMenu(self, list)
    end)
    local keyLabel = UI.Text(ct, "LOCKED WITH", 10, "muted")
    keyLabel:SetPoint("TOPLEFT", 216, -52)
    e.boxKey = UI.MakeDropdown(UI.Button(ct, "", 200, 24))
    e.boxKey:SetPoint("TOPLEFT", 216, -68)
    e.boxKey:SetScript("OnClick", function(self)
        local c = Box()
        if not c or c.kind ~= "box" then return end
        local list = { { "No lock", function() c.key = nil; BoxChanged() end, checked = not c.key } }
        for _, other in ipairs(Items.All()) do
            if other.id ~= selected and not other.container then
                local id = other.id
                list[#list + 1] = { Items.ColouredName(other), function() c.key = id; BoxChanged() end, checked = c.key == id }
            end
        end
        UI.ShowMenu(self, list)
    end)
    UI.Tooltip(e.boxKey, "A lock", "It only opens if you carry this item: a key, a password written down, a signet ring...")
    e.boxText = UI.Text(ct, "", 11, "text")
    e.boxText:SetPoint("TOPLEFT", 0, -106)
    e.boxText:SetPoint("RIGHT", ct, "RIGHT", 0, 0)
    e.boxText:SetJustifyH("LEFT")
    e.boxText:SetSpacing(3)

    -- Into your bag.
    e.count = Stepper(e, function() return putCount end, function(v) putCount = v end, 1, 200)
    e.count:SetPoint("BOTTOMLEFT", 0, 40)
    e.put = UI.Button(e, "Put in my bag", 120, 24, "primary")
    e.put:SetPoint("LEFT", e.count, "RIGHT", 8, 0)
    e.put:SetScript("OnClick", function()
        local item = Selected()
        if not item then return end
        local added = Items.Add(item.id, putCount)
        if added < putCount then RPF.Print("your bag is full: " .. added .. " of " .. putCount .. " fit.") end
        Items.OpenBag()
        Render()
    end)
    e.have = UI.Text(e, "", 11, "muted")
    e.have:SetPoint("LEFT", e.put, "RIGHT", 10, 0)

    e.rpOnly = UI.Text(e, "Roleplay only. RP Forge items are made up for your stories: they are not game items, "
        .. "can't be sold, and are never traded for gold. RP Forge never touches your real items or money.", 10, "muted")
    e.rpOnly:SetPoint("BOTTOMLEFT", 0, 0)
    e.rpOnly:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.rpOnly:SetJustifyH("LEFT")
    e:Hide()
end

Render = function()
    if not page then return end
    local all = Items.All()
    offset = math.max(0, math.min(offset, #all - ROWS))
    for i, row in ipairs(page.rows) do
        local item = all[offset + i]
        row:SetShown(item ~= nil)
        if item then
            row.id = item.id
            UI.SetIcon(row.icon, item.icon or Items.DEFAULT_ICON)
            row.name:SetText(Items.ColouredName(item))
            local count = Items.Count(item.id)
            row.sub:SetText(Items.KindText(item) .. (count > 0 and ("  -  " .. count .. " in my bag") or ""))
            UI.Backdrop(row, item.id == selected and "selected" or "panel", item.id == selected and "accent" or "border")
        end
    end
    page.more:SetShown(#all > ROWS)
    page.more:SetText((offset + 1) .. "-" .. math.min(#all, offset + ROWS) .. " of " .. #all .. ": scroll for more")
    page.empty:SetShown(#all == 0)
    local item = Selected()
    local e = page.editor
    e:SetShown(item ~= nil)
    if not item then return end
    e.icon:SetIcon(item.icon or Items.DEFAULT_ICON)
    if not e.name.box:HasFocus() then e.name:SetValue(item.name) end
    local c = Items.QualityColour(item.quality)
    e.quality.label:SetText(Items.Coloured(c, Label(Items.QUALITIES, item.quality)))
    local custom = item.kind == "custom"
    e.kind:SetShown(not custom)
    e.kindCustom:SetShown(custom)
    e.kindPick:SetShown(custom)
    if custom then
        if not e.kindCustom:HasFocus() then e.kindCustom:SetText(item.kindText or "") end
    else
        e.kind.label:SetText(Items.KindText(item))
    end
    e.stack:Show_()
    e.tab:SetValue(editorTab)
    e.useTab:SetShown(editorTab == "use")
    e.wornTab:SetShown(editorTab == "worn")
    e.boxTab:SetShown(editorTab == "box")
    e.flowTab:SetShown(editorTab == "flow")
    -- Its workflow.
    local flows = RPF.Blueprints and RPF.Blueprints.ForItem(item.id) or {}
    e.flowText:SetText(#flows == 0
        and "Nothing yet. A workflow is a blueprint that starts when this item is used: checks, chances, dice, "
            .. "effects, items, words. It's part of the item: it goes with it when you give, trade or sell it."
        or "What happens when it's used. These go with the item when you give, trade or sell it.")
    for i, row in ipairs(e.flowRows) do
        local bp = flows[i]
        row:SetShown(bp ~= nil)
        if bp then
            row.id = bp.id
            local n = 0
            for _ in pairs(bp.nodes) do n = n + 1 end
            row.label:SetText("Open: " .. bp.name .. "  (" .. n .. " nodes" .. (bp.on and "" or ", off") .. ")")
        end
    end
    -- As a container.
    local box = item.container
    e.boxKind.label:SetText(box and (box.kind == "bag" and "A bag: makes your bag bigger" or "A container you open")
        or (UI.ColorCode("muted") .. "Not a container|r"))
    e.boxSize:SetShown(box ~= nil)
    e.boxSize:Show_()
    local isBox = box and box.kind == "box"
    e.boxHolds:SetShown(isBox)
    e.boxKey:SetShown(isBox)
    if isBox then
        e.boxHolds.label:SetText(box.holds and ("Only " .. box.holds:lower()) or "Anything")
        local hasLock = box.key or box.keyUid
        e.boxKey.label:SetText(hasLock and RPF.Containers.KeyName(item) or (UI.ColorCode("muted") .. "No lock|r"))
    end
    local boxLines = {}
    for _, line in ipairs(RPF.Containers and RPF.Containers.TooltipLines(item) or {}) do boxLines[#boxLines + 1] = line[1] end
    e.boxText:SetText(not box and (UI.ColorCode("muted") .. "A bag goes in one of the four bag slots of your bag and adds its slots. A container you open (a lockbox, a letter case, a quiver) holds its own things.|r")
        or table.concat(boxLines, "\n"))
    if not (e.text.edit and e.text.edit:HasFocus()) then e.text:SetValue(item.text or "") end
    e.write:SetShown(RPF.Writing ~= nil and RPF.Writing.IsWriting(item) and RPF.Writing.Mine(item))
    -- When worn.
    local w = item.worn or {}
    e.slot.label:SetText(RPF.Gear and item.slot and RPF.Gear.TypeLabel(item.slot) or (UI.ColorCode("muted") .. "Not worn|r"))
    local typeLabel = RPF.Gear and RPF.Gear.GearTypeLabel(item)
    e.gearType.label:SetText(typeLabel or (UI.ColorCode("muted") .. "No type|r"))
    e.armor:Show_()
    e.wornHp:Show_()
    for _, s in pairs(e.wornAbilities) do s:Show_() end
    local skill = w.skill and RPF.Sheet.Skill(w.skill)
    e.wornSkill.label:SetText(skill and skill[2] or (UI.ColorCode("muted") .. "No skill|r"))
    e.wornSkillBonus:SetShown(w.skill ~= nil)
    e.wornSkillBonus:Show_()
    if not e.damage:HasFocus() then e.damage:SetText(w.damage or "") end
    if not e.damageType:HasFocus() then e.damageType:SetText(w.damageType or "") end
    e.damageAbility.label:SetText("With " .. RPF.Sheet.AbilityName(w.ability or "STR"))
    local lines = RPF.Gear and RPF.Gear.Lines(item) or {}
    e.wornText:SetText(not item.slot and (UI.ColorCode("muted") .. "Pick what it's worn on first: then it goes in your gear (/rpf gear).|r")
        or (#lines > 0 and table.concat(lines, ", ") or (UI.ColorCode("muted") .. "Worn for show: it gives nothing.|r")))
    local use = item.use or {}
    e.effect.label:SetText(use.effect or (UI.ColorCode("muted") .. "No effect|r"))
    e.heal:Show_()
    e.consume:Refresh()
    if not e.chat.box:HasFocus() then e.chat:SetValue(use.chat or "") end
    local price, typing = item.price or 0, false
    for _, box in ipairs(e.price) do if box:HasFocus() then typing = true end end
    if not typing then
        e.price[1]:SetText(tostring(math.floor(price / 10000)))
        e.price[2]:SetText(tostring(math.floor(price / 100) % 100))
        e.price[3]:SetText(tostring(price % 100))
    end
    if not e.road.box:HasFocus() then e.road:SetValue(use.road or "") end
    local useText = Items.UseText(item)
    local hasBlueprint = RPF.Blueprints and #RPF.Blueprints.ForItem(item.id) > 0
    e.toBlueprint.label:SetText(hasBlueprint and "Open its blueprint" or "Open as blueprint")
    if not useText and hasBlueprint then useText = "does something special (its blueprint)." end
    e.useText:SetText(useText and ("Use: " .. useText .. "  " .. UI.ColorCode("muted") .. "(right-click it in your bag)|r") or (UI.ColorCode("muted") .. "Using it does nothing yet: it's for show and for rules.|r"))
    e.count:Show_()
    local count = Items.Count(item.id)
    e.have:SetText(count > 0 and ("You have " .. count .. ".") or "")
end

UI.RegisterPage({
    key = "items",
    title = "Items",
    section = "Forge", -- making things: items now, more to come
    sectionOrder = 5,
    order = 10,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Items", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New", 70, 24, "primary")
        new:SetPoint("TOPLEFT", 120, -24)
        new:SetScript("OnClick", function()
            selected = Items.New().id
            Render()
            page.editor.name.box:SetFocus()
        end)
        UI.Tooltip(new, "A new item", "Make an item for your roleplay: a name, an icon, what it does when used.")
        local open = UI.Button(frame, "My bag", 80, 24)
        open:SetPoint("LEFT", new, "RIGHT", 6, 0)
        open:SetScript("OnClick", function() Items.ToggleBag() end)
        local hint = UI.Text(frame, "Make your own items for roleplay, for all your characters.", 11, "muted")
        hint:SetPoint("TOPLEFT", 28, -56)
        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -80 - (i - 1) * 44)
            UI.Backdrop(row, "panel", "border")
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(28, 28)
            row.icon:SetPoint("LEFT", 6, 0)
            row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            row.name = UI.Text(row, "", 12, "text")
            row.name:SetPoint("TOPLEFT", 42, -6)
            row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row.sub:SetPoint("RIGHT", -8, 0)
            row.sub:SetWordWrap(false)
            row:SetScript("OnClick", function(self) selected = self.id; putCount = 1; Render() end)
            row:SetScript("OnEnter", function(self) Items.ShowTooltip(self, Items.Get(self.id), nil) end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            page.rows[i] = row
        end
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function(_, delta)
            offset = offset - delta
            Render()
        end)
        page.more = UI.Text(frame, "", 10, "muted")
        page.more:SetPoint("TOPLEFT", 28, -80 - ROWS * 44)
        page.empty = UI.Text(frame, "No items yet.\n\nClick + New to make one: a mug of ale that makes you Tipsy, "
            .. "a healing salve, a letter, a lucky coin. Then put some in your bag.\n\nRP Forge items are for "
            .. "roleplay only: they are not game items and have no gold value.", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -86)
        page.empty:SetWidth(272)
        BuildEditor(frame)
    end,
    onShow = function()
        if not Selected() then
            local first = Items.All()[1]
            selected = first and first.id
        end
        Render()
    end,
})

-- Open the Items page, on an item (id) or the one you had.
function Items.OpenMaker(id)
    if id then selected = id end
    UI.OpenWindow("items")
    Render()
end

RPF.Listen("ITEMS_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("BAG_CHANGED", function() if page and page:IsVisible() then Render() end end)

RPF.AddCommand("bag", "Your bag of RP Forge items (roleplay only)", function() Items.ToggleBag() end)
RPF.AddCommand("items", "Make your own items for roleplay", function() Items.OpenMaker() end)
