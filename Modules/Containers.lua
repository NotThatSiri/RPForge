-- RP Forge: bags and containers (Items & Coins, 0.7).
--
-- An item can be a container: item.container = { kind = "bag" | "box", size, holds, key }.
--   bag  goes in one of the four bag slots at the top of your bag window and makes your bag bigger by its size.
--        Its slots come after the 32 of the bag and the slots of the bags before it.
--   box  a container you open (a lockbox, a letter case, a quiver): it stays one item in your bag, holds its
--        own things (slots[s].contents), maybe only one group of kinds (holds = "Writing"), maybe locked
--        with a key item (key = item id) you have to carry to open it.
-- No containers inside containers. Containers don't stack.
local _, RPF = ...
local UI = RPF.UI

local Containers = {}
RPF.Containers = Containers

local MAX_BAGS = 4
Containers.MAX_BAGS = MAX_BAGS
Containers.MAX_SIZE = { bag = 20, box = 16 }
Containers.KINDS = { { "bag", "A bag: makes your bag bigger" }, { "box", "A container you open" } }

local function Items() return RPF.Items end
local function BagChanged() RPF.Send("BAG_CHANGED") end

-- Data ---------------------------------------------------------------------------------------------------------

-- The four bag slots: [1..4] = item id or nil.
function Containers.Bags()
    if not RPF.char then return {} end
    RPF.char.bag = RPF.char.bag or {}
    RPF.char.bag.bags = RPF.char.bag.bags or {}
    return RPF.char.bag.bags
end

function Containers.SizeOf(item)
    local c = item and item.container
    if not c then return 0 end
    return math.max(1, math.min(Containers.MAX_SIZE[c.kind] or 16, math.floor(c.size or 8)))
end

local function BagSize(index)
    local id = Containers.Bags()[index]
    local item = id and Items().Get(id)
    return item and Containers.SizeOf(item) or 0
end

-- The slots your bags add.
function Containers.ExtraSlots()
    local n = 0
    for i = 1, MAX_BAGS do n = n + BagSize(i) end
    return n
end

-- The first slot of bag i (its slots follow the 32 and the bags before it).
local function RangeStart(index)
    local start = Items().BAG_SIZE + 1
    for i = 1, index - 1 do start = start + BagSize(i) end
    return start
end

-- Put the bag in bag slot s into a bag slot (the first empty one): the bag gets its slots.
function Containers.EquipBag(s, index)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item or not item.container or item.container.kind ~= "bag" then return false, "That isn't a bag." end
    local bags = Containers.Bags()
    if not index then
        for i = 1, MAX_BAGS do if not bags[i] then index = i break end end
    end
    if not index then return false, "All four bag slots have a bag." end
    if bags[index] then return false, "There's a bag in that slot already." end
    local capacity = Items().Capacity()
    -- Out of the bag first, then make room for its slots where they go.
    stack.n = stack.n - 1
    if stack.n <= 0 then slots[s] = nil end
    local start, size = RangeStart(index), Containers.SizeOf(item)
    for i = capacity, start, -1 do slots[i + size], slots[i] = slots[i], nil end
    bags[index] = item.id
    BagChanged()
    return true
end

-- Take the bag out of bag slot index, back into your bag. It has to be empty, and there has to be room.
function Containers.UnequipBag(index)
    local bags = Containers.Bags()
    local id = bags[index]
    if not id then return false, "There's no bag there." end
    local slots = Items().Slots()
    local capacity = Items().Capacity()
    local start, size = RangeStart(index), BagSize(index)
    for i = start, start + size - 1 do
        if slots[i] then return false, "Empty the bag first." end
    end
    local free = 0
    for i = 1, capacity do
        if not slots[i] and (i < start or i >= start + size) then free = free + 1 end
    end
    if free == 0 then return false, "There's no room in your bag for it." end
    for i = start, capacity - size do slots[i] = slots[i + size] end
    for i = capacity - size + 1, capacity do slots[i] = nil end
    bags[index] = nil
    Items().Add(id, 1)
    BagChanged()
    return true
end

-- An item was deleted: a bag of that kind leaves its slot (what was in it goes back in the bag where it fits),
-- and it's taken out of containers.
function Containers.Forget(id)
    local bags = Containers.Bags()
    local slots = Items().Slots()
    if not slots then return end
    for index = 1, MAX_BAGS do
        if bags[index] == id then
            -- Its slots, as they were before the item went.
            local item = Items().Get(id)
            local size = item and Containers.SizeOf(item) or 0
            local start = RangeStart(index)
            local capacity = Items().Capacity()
            local kept = {}
            for i = start, start + size - 1 do if slots[i] then kept[#kept + 1] = slots[i] end end
            for i = start, capacity - size do slots[i] = slots[i + size] end
            for i = capacity - size + 1, capacity do slots[i] = nil end
            bags[index] = nil
            for _, stack in ipairs(kept) do Items().Add(stack.id, stack.n) end
        end
    end
    for s = 1, Items().Capacity() do
        local contents = slots[s] and slots[s].contents
        if contents then
            for c, inside in pairs(contents) do if inside.id == id then contents[c] = nil end end
        end
    end
end

-- Containers you open --------------------------------------------------------------------------------------------

-- Can this item go in that container? (No containers inside containers; maybe only one group of kinds.)
function Containers.Allowed(box, item)
    if not box or not item then return false end
    if item.container then return false, "Containers can't go inside containers." end
    local holds = box.container and box.container.holds
    if holds then
        for _, group in ipairs(Items().KIND_GROUPS) do
            if group[1] == holds then
                for _, k in ipairs(group[2]) do if k[1] == item.kind then return true end end
                return false, box.name .. " only holds " .. holds:lower() .. "."
            end
        end
    end
    return true
end

-- The key a container locks with: the item set in the maker (by id, or by uid for one you were given), or nil.
function Containers.KeyItem(item)
    local c = item and item.container
    if not c then return nil end
    if c.key then return Items().Get(c.key) end
    if c.keyUid then
        for _, other in ipairs(Items().All()) do if other.uid == c.keyUid then return other end end
    end
    return nil
end

-- Does it lock at all? (It has a key set; the key may not be one you have.)
local function HasLock(item)
    local c = item and item.container
    return c and c.kind == "box" and (c.key or c.keyUid) and true or false
end

-- The key's name, even for a key you don't have.
function Containers.KeyName(item)
    local key = Containers.KeyItem(item)
    return key and key.name or (item.container and item.container.keyName) or "its key"
end

-- Do you carry its key (outside the container itself)?
function Containers.HasKey(stack, item)
    local key = Containers.KeyItem(item)
    if not key then return false end
    local inside = 0
    for _, c in pairs(stack and stack.contents or {}) do if c.id == key.id then inside = inside + c.n end end
    return Items().Count(key.id) - inside > 0
end

-- Locked: it has a lock, and it hasn't been unlocked (each container starts locked).
function Containers.Locked(stack, item)
    if not HasLock(item) then return false end
    return not (stack and stack.unlocked), Containers.KeyName(item)
end

-- Unlock or lock the container in bag slot s with its key. True, or false and why.
function Containers.SetLocked(s, locked)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not HasLock(item) then return false, "It has no lock." end
    if not Containers.HasKey(stack, item) then return false, "You need " .. Containers.KeyName(item) .. "." end
    stack.unlocked = not locked or nil
    if locked then Containers.CloseIf(stack) end
    BagChanged()
    return true
end

local window
local openStack -- the bag slot's table of the open container (it moves with the container)
local Render

-- Close the container window when it shows this container.
function Containers.CloseIf(stack)
    if window and openStack == stack then window:Hide() end
end

local function OpenIndex()
    local slots = Items().Slots() or {}
    for s = 1, Items().Capacity() do if slots[s] == openStack then return s end end
    return nil
end

-- Open the container in bag slot s (unless it's locked; force: a blueprint opens it anyway).
function Containers.Open(s, force)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item or not item.container or item.container.kind ~= "box" then return false end
    local locked, keyName = Containers.Locked(stack, item)
    if locked and not force then
        RPF.Print(item.name .. " is locked. Unlock it with " .. keyName .. " (right-click it).")
        return false
    end
    stack.contents = stack.contents or {}
    openStack = stack
    Containers.Build()
    window:Show()
    window:Raise()
    Render()
    return true
end

-- Right-click in the bag: a bag goes in a bag slot, a container opens; a locked one shows its menu (unlock it
-- with the key, or throw it away). showMenu(owner) shows the bag's menu for that slot.
function Containers.RightClick(s, showMenu)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item or not item.container then return end
    if item.container.kind == "bag" then
        local ok, problem = Containers.EquipBag(s)
        if not ok then RPF.Print(problem) end
    elseif RPF.Blueprints and RPF.Blueprints.StartsWithItem(item.id) then
        -- Its blueprint decides: a key, a lock pick and a skill check, a riddle...
        RPF.Blueprints.Fire("itemUsed", { item = item.id, stack = stack })
    elseif Containers.Locked(stack, item) and showMenu then
        showMenu()
    else
        Containers.Open(s)
    end
end

-- Entries for the bag's menu: open it, unlock or lock it with its key.
function Containers.MenuItems(s)
    local slots = Items().Slots()
    local stack = slots and slots[s]
    local item = stack and Items().Get(stack.id)
    if not item or not item.container then return {} end
    if item.container.kind == "bag" then
        return { { "Put it in a bag slot", function() Containers.RightClick(s) end } }
    end
    local list = {}
    local keyName = Containers.KeyName(item)
    local hasKey = Containers.HasKey(stack, item)
    local function Do(locked)
        return function() local ok, why = Containers.SetLocked(s, locked); if not ok then RPF.Print(why) end end
    end
    if Containers.Locked(stack, item) then
        if hasKey then
            list[#list + 1] = { "Unlock it with " .. keyName, Do(false) }
        else
            list[#list + 1] = { "Locked: you need " .. keyName, nil, disabled = true }
        end
    else
        list[#list + 1] = { "Open it", function() Containers.Open(s) end }
        if HasLock(item) then
            if hasKey then
                list[#list + 1] = { "Lock it with " .. keyName, Do(true) }
            else
                list[#list + 1] = { "Lock it (you need " .. keyName .. ")", nil, disabled = true }
            end
        end
    end
    return list
end

-- Lines for the tooltip, like the game's "16 Slot Bag".
function Containers.TooltipLines(item, stack)
    local c = item and item.container
    if not c then return {} end
    local lines = {}
    local size = Containers.SizeOf(item)
    if c.kind == "bag" then
        lines[#lines + 1] = { size .. " Slot Bag" }
    else
        lines[#lines + 1] = { size .. " Slot Container" }
        if c.holds then lines[#lines + 1] = { "Holds only " .. c.holds:lower() } end
        if HasLock(item) then
            if stack and stack.unlocked then
                lines[#lines + 1] = { "Unlocked (locks with " .. Containers.KeyName(item) .. ")" }
            else
                lines[#lines + 1] = { "Locked: opens with " .. Containers.KeyName(item), "bad" }
            end
        end
        local n = 0
        for _ in pairs(stack and stack.contents or {}) do n = n + 1 end
        if n > 0 then lines[#lines + 1] = { n .. (n == 1 and " thing" or " things") .. " inside" } end
    end
    return lines
end

-- The container window ------------------------------------------------------------------------------------------

local CELL, GAP, COLS = 36, 4, 4

local function Cell(i)
    local b = window.cells[i]
    if b then return b end
    b = CreateFrame("Button", nil, window, UI.BACKDROP_TEMPLATE)
    b:SetSize(CELL, CELL)
    local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
    b:SetPoint("TOPLEFT", 16 + col * (CELL + GAP), -40 - row * (CELL + GAP))
    b.index = i
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.count = UI.Text(b, "", 11, "text", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", -3, 3)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self) Containers.ClickCell(self.index) end)
    b:SetScript("OnEnter", function(self)
        local inside = openStack and openStack.contents and openStack.contents[self.index]
        if inside then Items().ShowTooltip(self, Items().Get(inside.id), inside.n) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    window.cells[i] = b
    return b
end

-- Click a cell: with something picked up in the bag, put it in here; otherwise take what's here into the bag.
function Containers.ClickCell(i)
    local s = OpenIndex()
    if not s then if window then window:Hide() end return end
    local box = Items().Get(openStack.id)
    local contents = openStack.contents
    local held = Items().Held()
    local slots = Items().Slots()
    if held then
        Items().ClearHeld()
        if held == s then RPF.Print("It can't go inside itself."); return end
        local stack = slots[held]
        local item = stack and Items().Get(stack.id)
        local ok, problem = Containers.Allowed(box, item)
        if not ok then RPF.Print(problem); return end
        local here = contents[i]
        if not here then
            contents[i], slots[held] = stack, nil
        elseif here.id == stack.id then
            local put = math.min(stack.n, item.stack - here.n)
            here.n, stack.n = here.n + put, stack.n - put
            if stack.n <= 0 then slots[held] = nil end
        else
            -- Swap: what was here goes where the other came from.
            contents[i], slots[held] = stack, here
        end
        BagChanged()
        return
    end
    local inside = contents[i]
    if not inside then return end
    local added = Items().Add(inside.id, inside.n)
    inside.n = inside.n - added
    if inside.n <= 0 then contents[i] = nil end
    if added == 0 then RPF.Print("Your bag is full.") end
    BagChanged()
end

function Containers.Build()
    if window then return end
    window = CreateFrame("Frame", "RPForgeContainer", UIParent, UI.BACKDROP_TEMPLATE)
    window:SetSize(16 * 2 + COLS * (CELL + GAP) - GAP, 120)
    window:SetPoint("CENTER", 120, 120)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    window:SetScript("OnHide", function() openStack = nil end)
    UI.Backdrop(window, "window", "border")
    tinsert(UISpecialFrames, "RPForgeContainer")
    window.title = UI.Text(window, "", 12, "accent")
    window.title:SetPoint("TOPLEFT", 16, -14)
    window.title:SetPoint("RIGHT", -40, 0)
    window.title:SetWordWrap(false)
    window.close = UI.Button(window, "X", 24, 22)
    window.close:SetPoint("TOPRIGHT", -8, -8)
    window.close:SetScript("OnClick", function() window:Hide() end)
    window.hint = UI.Text(window, "Click to take out. Pick up in your bag and click here to put in.", 10, "muted")
    window.hint:SetPoint("BOTTOMLEFT", 12, 10)
    window.hint:SetPoint("RIGHT", -12, 0)
    window.hint:SetJustifyH("LEFT")
    window.cells = {}
    window:Hide()
end

Render = function()
    if not window or not window:IsShown() then return end
    local s = openStack and OpenIndex()
    local box = s and Items().Get(openStack.id)
    if not box then window:Hide(); return end
    window.title:SetText(Items().ColouredName(box))
    local size = Containers.SizeOf(box)
    for i = 1, size do
        local b = Cell(i)
        b:Show()
        local inside = openStack.contents[i]
        local item = inside and Items().Get(inside.id)
        if item then
            UI.SetIcon(b.icon, item.icon or Items().DEFAULT_ICON)
            b.icon:Show()
            b.count:SetText(inside.n > 1 and tostring(inside.n) or "")
            UI.Backdrop(b, "panelAlt", "border")
            if (item.quality or 1) ~= 1 then
                local c = Items().QualityColour(item.quality)
                b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
            end
        else
            b.icon:Hide()
            b.count:SetText("")
            UI.Backdrop(b, "panelAlt", "border")
        end
    end
    for i = size + 1, #window.cells do window.cells[i]:Hide() end
    window:SetHeight(40 + math.ceil(size / COLS) * (CELL + GAP) + 40)
end
Containers.Render = function() Render() end

RPF.Listen("BAG_CHANGED", function() Render() end)
RPF.Listen("ITEMS_CHANGED", function() Render() end)

-- The row of bag slots in the bag window ------------------------------------------------------------------------

local BAG_SLOT = 28

function Containers.BuildBagRow(bagWindow, y)
    bagWindow.bagSlots = {}
    local label = UI.Text(bagWindow, "BAGS", 10, "muted")
    label:SetPoint("TOPLEFT", 16, y - 9)
    for i = 1, MAX_BAGS do
        local b = CreateFrame("Button", nil, bagWindow, UI.BACKDROP_TEMPLATE)
        b:SetSize(BAG_SLOT, BAG_SLOT)
        b:SetPoint("TOPLEFT", 56 + (i - 1) * (BAG_SLOT + 6), y)
        b.index = i
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            local held = Items().Held()
            if held and button == "LeftButton" then
                Items().ClearHeld()
                local ok, problem = Containers.EquipBag(held, self.index)
                if not ok then RPF.Print(problem) end
            elseif Containers.Bags()[self.index] then
                local ok, problem = Containers.UnequipBag(self.index)
                if not ok then RPF.Print(problem) end
            end
        end)
        b:SetScript("OnEnter", function(self)
            local id = Containers.Bags()[self.index]
            local item = id and Items().Get(id)
            if item then
                Items().ShowTooltip(self, item)
                GameTooltip:AddLine("Click to take it out (when it's empty).", 0.6, 0.6, 0.6)
                GameTooltip:Show()
            else
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine("Bag slot", 1, 1, 1)
                GameTooltip:AddLine("Right-click a bag in your bag to put it here: its slots are added to your bag.", 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bagWindow.bagSlots[i] = b
    end
end

function Containers.RenderBagRow(bagWindow)
    for i, b in ipairs(bagWindow.bagSlots or {}) do
        local id = Containers.Bags()[i]
        local item = id and Items().Get(id)
        if item then
            UI.SetIcon(b.icon, item.icon or Items().DEFAULT_ICON)
            b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.icon:SetAlpha(1)
        else
            b.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetAlpha(0.5)
        end
        UI.Backdrop(b, "panelAlt", "border")
    end
end

-- A bag deleted on another character: its bag slot empties, and what's past the end of your bag now goes back
-- in where it fits.
RPF.Listen("DATA_READY", function()
    local slots = Items().Slots()
    if not slots then return end
    local bags = Containers.Bags()
    for i = 1, MAX_BAGS do
        if bags[i] and not Items().Get(bags[i]) then bags[i] = nil end
    end
    local capacity, spill = Items().Capacity(), {}
    for s, stack in pairs(slots) do
        if type(s) == "number" and s > capacity then spill[#spill + 1] = stack; slots[s] = nil end
    end
    for _, stack in ipairs(spill) do
        if Items().Get(stack.id) then Items().Add(stack.id, stack.n) end
    end
end)
