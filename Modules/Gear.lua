-- RP Forge: RP gear and the equipment window (Items & Coins, 0.7).
--
-- Items can be worn: an item says what it's worn as (item.slot: "head", "finger", "twohand"...) and what it
-- gives while worn (item.worn = { armor, abilities = { STR = 1 }, skill, skillBonus, maxHp, damage = "1d8",
-- damageType = "slashing", ability = "STR" }). What each character wears is RPF.char.gear[position] = item id;
-- a worn item is out of the bag.
--
-- Worn gear adds to your sheet like an effect that lasts while it's worn: abilities, skills and max health
-- (Sheet.AbilityMod, Sheet.SkillBonus, Health.Max ask here), Armor on the sheet (10 + Dexterity + armor), and
-- weapons get an Attack roll in the equipment window.
--
-- RP gear only: it has nothing to do with your real equipment, and RP Forge never touches it.
local _, RPF = ...
local UI = RPF.UI

local Gear = {}
RPF.Gear = Gear

-- Where things are worn, as the character pane lays them out: { position, label, column, row, empty icon }.
local P = "Interface\\PaperDoll\\UI-PaperDoll-Slot-"
Gear.POSITIONS = {
    { "head", "Head", "left", 1, P .. "Head" }, { "neck", "Neck", "left", 2, P .. "Neck" },
    { "shoulders", "Shoulders", "left", 3, P .. "Shoulder" }, { "back", "Back", "left", 4, P .. "Chest" },
    { "chest", "Chest", "left", 5, P .. "Chest" }, { "shirt", "Shirt", "left", 6, P .. "Shirt" },
    { "tabard", "Tabard", "left", 7, P .. "Tabard" }, { "wrists", "Wrists", "left", 8, P .. "Wrists" },
    { "hands", "Hands", "right", 1, P .. "Hands" }, { "waist", "Waist", "right", 2, P .. "Waist" },
    { "legs", "Legs", "right", 3, P .. "Legs" }, { "feet", "Feet", "right", 4, P .. "Feet" },
    { "finger1", "Ring", "right", 5, P .. "Finger" }, { "finger2", "Ring", "right", 6, P .. "Finger" },
    { "trinket1", "Trinket", "right", 7, P .. "Trinket" }, { "trinket2", "Trinket", "right", 8, P .. "Trinket" },
    { "mainhand", "Main hand", "bottom", 1, P .. "MainHand" }, { "offhand", "Off hand", "bottom", 2, P .. "SecondaryHand" },
}

-- What an item can be worn as, and the positions it fits: { key, label, { positions } }.
Gear.TYPES = {
    { "head", "Head", { "head" } }, { "neck", "Neck", { "neck" } }, { "shoulders", "Shoulders", { "shoulders" } },
    { "back", "Back", { "back" } }, { "chest", "Chest", { "chest" } }, { "shirt", "Shirt", { "shirt" } },
    { "tabard", "Tabard", { "tabard" } }, { "wrists", "Wrists", { "wrists" } }, { "hands", "Hands", { "hands" } },
    { "waist", "Waist", { "waist" } }, { "legs", "Legs", { "legs" } }, { "feet", "Feet", { "feet" } },
    { "finger", "Ring", { "finger1", "finger2" } }, { "trinket", "Trinket", { "trinket1", "trinket2" } },
    { "onehand", "One-hand", { "mainhand", "offhand" } }, { "mainhand", "Main hand", { "mainhand" } },
    { "twohand", "Two-hand", { "mainhand" } }, { "offhand", "Held in off hand", { "offhand" } },
    { "shield", "Shield", { "offhand" } },
}

-- Armor and weapon types, and which an item can be for where it's worn (item.gearType).
Gear.ARMOR_TYPES = { { "cloth", "Cloth" }, { "leather", "Leather" }, { "mail", "Mail" }, { "plate", "Plate" } }
local ONE_HAND = { { "sword", "Sword" }, { "axe", "Axe" }, { "mace", "Mace" }, { "dagger", "Dagger" },
    { "fist", "Fist Weapon" }, { "wand", "Wand" }, { "thrown", "Thrown" } }
local TWO_HAND = { { "sword", "Sword" }, { "axe", "Axe" }, { "mace", "Mace" }, { "staff", "Staff" },
    { "polearm", "Polearm" }, { "bow", "Bow" }, { "crossbow", "Crossbow" }, { "gun", "Gun" } }
local HELD = { { "book", "Book" }, { "orb", "Orb" }, { "lantern", "Lantern" }, { "torch", "Torch" }, { "instrument", "Instrument" } }
local ARMOR_SLOTS = { head = true, shoulders = true, chest = true, wrists = true, hands = true, waist = true, legs = true, feet = true }
Gear.WEAPON_TYPES = { { "sword", "Sword" }, { "axe", "Axe" }, { "mace", "Mace" }, { "dagger", "Dagger" }, { "fist", "Fist Weapon" },
    { "wand", "Wand" }, { "thrown", "Thrown" }, { "staff", "Staff" }, { "polearm", "Polearm" }, { "bow", "Bow" },
    { "crossbow", "Crossbow" }, { "gun", "Gun" } }

-- The types an item worn as `slot` can be: armor types for armor, weapon types for the hands, {} for the rest.
function Gear.TypesFor(slot)
    if ARMOR_SLOTS[slot] then return Gear.ARMOR_TYPES end
    if slot == "back" then return { { "cloth", "Cloth" } } end
    if slot == "onehand" or slot == "mainhand" then return ONE_HAND end
    if slot == "twohand" then return TWO_HAND end
    if slot == "offhand" then return HELD end
    return {}
end

-- An item's type in words ("Plate", "Sword"), or nil.
function Gear.GearTypeLabel(item)
    if not item or not item.gearType then return nil end
    for _, t in ipairs(Gear.TypesFor(item.slot)) do if t[1] == item.gearType then return t[2] end end
    return nil
end

Gear.RP_ONLY = "RP gear only: it has nothing to do with your real equipment."

local function TypeOf(key)
    for _, t in ipairs(Gear.TYPES) do if t[1] == key then return t end end
    return nil
end

function Gear.TypeLabel(key)
    local t = TypeOf(key)
    return t and t[2] or nil
end

function Gear.PositionLabel(position)
    for _, p in ipairs(Gear.POSITIONS) do if p[1] == position then return p[2] end end
    return position
end

-- Data ------------------------------------------------------------------------------------------------------

function Gear.Worn()
    if not RPF.char then return {} end
    RPF.char.gear = RPF.char.gear or {}
    return RPF.char.gear
end

-- The item worn at a position, or nil.
function Gear.At(position)
    local id = Gear.Worn()[position]
    return id and RPF.Items.Get(id) or nil
end

-- Gear changes what your sheet, health and status show, as effects do: they all listen for this.
local function Changed()
    RPF.Send("GEAR_CHANGED")
    RPF.Send("EFFECTS_CHANGED")
end

-- The positions an item fits, or {} when it isn't worn.
function Gear.Fits(item)
    local t = item and item.slot and TypeOf(item.slot)
    return t and t[3] or {}
end

local function FitsAt(item, position)
    for _, p in ipairs(Gear.Fits(item)) do if p == position then return true end end
    return false
end

-- Wear the item in a bag slot: at position, or the first empty place it fits, or the first place it fits
-- (what was there goes back in the bag). A two-hand weapon takes both hands. False and why when it can't.
function Gear.Equip(bagSlot, position)
    local Items = RPF.Items
    local slots = Items.Slots()
    local stack = slots and slots[bagSlot]
    local item = stack and Items.Get(stack.id)
    if not item then return false, "There's nothing there." end
    local fits = Gear.Fits(item)
    if #fits == 0 then return false, item.name .. " isn't something you wear." end
    if position and not FitsAt(item, position) then
        return false, item.name .. " doesn't go in the " .. Gear.PositionLabel(position):lower() .. " slot."
    end
    local worn = Gear.Worn()
    if not position then
        for _, p in ipairs(fits) do if not worn[p] then position = p break end end
        position = position or fits[1]
    end
    -- What comes off: what's there, and the other hand for a two-hand weapon (or a two-hand weapon when
    -- something goes in the off hand).
    local off = {}
    if worn[position] then off[#off + 1] = position end
    if item.slot == "twohand" and worn.offhand and position ~= "offhand" then off[#off + 1] = "offhand" end
    if position == "offhand" then
        local main = Gear.At("mainhand")
        if main and main.slot == "twohand" then off[#off + 1] = "mainhand" end
    end
    -- Room in the bag for what comes off (the slot this item leaves counts when it was the last one).
    local free = (stack.n == 1) and 1 or 0
    for s = 1, Items.Capacity() do if not slots[s] then free = free + 1 end end
    if #off > free then return false, "There's no room in your bag for what you'd take off." end
    -- Take it out of the bag, then put on, then put what came off in the bag.
    stack.n = stack.n - 1
    if stack.n <= 0 then slots[bagSlot] = nil end
    local removed = {}
    for _, p in ipairs(off) do removed[#removed + 1] = worn[p]; worn[p] = nil end
    worn[position] = item.id
    for _, id in ipairs(removed) do Items.Add(id, 1) end
    RPF.Send("BAG_CHANGED")
    Changed()
    return true, position
end

-- Take off what's worn at a position, into the bag. False and why when the bag is full.
function Gear.Unequip(position)
    local worn = Gear.Worn()
    local id = worn[position]
    if not id then return false, "Nothing is worn there." end
    if RPF.Items.Add(id, 1) == 0 then return false, "Your bag is full." end
    worn[position] = nil
    Changed()
    return true
end

-- An item's worn stats, cleaned: { armor, abilities, skill, skillBonus, maxHp, damage, damageType, ability }.
function Gear.Stats(item)
    local w = item and item.worn or {}
    return w
end

-- What all your worn gear adds.
local function Sum(fn)
    local total = 0
    for _, p in ipairs(Gear.POSITIONS) do
        local item = Gear.At(p[1])
        if item and item.worn then total = total + (fn(item.worn) or 0) end
    end
    return total
end

function Gear.AbilityBonus(key) return Sum(function(w) return w.abilities and w.abilities[key] end) end
function Gear.SkillBonus(key) return Sum(function(w) return w.skill == key and w.skillBonus or 0 end) end
function Gear.MaxHpBonus() return Sum(function(w) return w.maxHp end) end
function Gear.ArmorBonus() return Sum(function(w) return w.armor end) end

-- Armor, as on a 5e sheet: 10 + your Dexterity modifier + what your gear gives.
function Gear.Armor()
    local dex = RPF.Sheet and RPF.Sheet.AbilityMod("DEX") or 0
    return 10 + dex + Gear.ArmorBonus()
end

-- What an item gives while worn, as the game's tooltips say it: { { text, green } } in the game's order:
-- damage, armor, abilities, health (white), then "Equip: +2 Perception." (green).
function Gear.TooltipLines(item)
    local w, lines = item and item.worn or {}, {}
    local function Add(text, green) lines[#lines + 1] = { text, green } end
    if w.damage and w.damage ~= "" then
        local kind = w.damageType and w.damageType ~= "" and (w.damageType:sub(1, 1):upper() .. w.damageType:sub(2) .. " ") or ""
        Add(w.damage .. " " .. kind .. "Damage")
        Add("Hits with " .. RPF.Sheet.AbilityName(w.ability or "STR"))
    end
    if (w.armor or 0) ~= 0 then Add(w.armor .. " Armor") end
    for _, a in ipairs(RPF.Sheet and RPF.Sheet.ABILITIES or {}) do
        local v = w.abilities and w.abilities[a[1]]
        if v and v ~= 0 then Add(RPF.Sheet.Signed(v) .. " " .. a[2]) end
    end
    if (w.maxHp or 0) ~= 0 then Add(RPF.Sheet.Signed(w.maxHp) .. " Health") end
    if w.skill and (w.skillBonus or 0) ~= 0 then
        local skill = RPF.Sheet.Skill(w.skill)
        Add("Equip: " .. RPF.Sheet.Signed(w.skillBonus) .. " " .. (skill and skill[2] or w.skill) .. ".", true)
    end
    return lines
end

-- The same as plain text lines.
function Gear.Lines(item)
    local out = {}
    for _, line in ipairs(Gear.TooltipLines(item)) do out[#out + 1] = line[1] end
    return out
end

-- Attacks ------------------------------------------------------------------------------------------------

-- A weapon's attack: to hit (1d20 + ability + proficiency) and damage (its dice + ability).
function Gear.AttackOf(item)
    local w = item and item.worn
    if not w or not w.damage or w.damage == "" or not RPF.Sheet then return nil end
    local ability = w.ability or "STR"
    local mod = RPF.Sheet.AbilityMod(ability)
    local sheet = RPF.Sheet.Data()
    local toHit = mod + (sheet and sheet.proficiency or 0)
    local damage = w.damage .. (mod ~= 0 and ((mod > 0 and "+" or "") .. mod) or "")
    return { toHit = toHit, hit = RPF.Sheet.D20(toHit), damage = damage, name = item.name }
end

-- Roll an attack with the weapon at a position: to hit first, then its damage.
local pendingDamage
function Gear.Attack(position)
    local item = Gear.At(position)
    local attack = Gear.AttackOf(item)
    if not attack or not RPF.Dice then return false end
    local ok, problem = RPF.Dice.Roll(attack.hit, "Attack with " .. attack.name)
    if not ok then RPF.Print(problem); return false end
    pendingDamage = { expr = attack.damage, reason = "Damage with " .. attack.name }
    return true
end

RPF.Listen("DICE_ROLLED", function(entry)
    local d = pendingDamage
    if not d or (entry and entry.reason == d.reason) then return end
    pendingDamage = nil
    C_Timer.After(0.3, function() RPF.Dice.Roll(d.expr, d.reason) end)
end)

-- Worn items that were deleted (on another character) are taken off.
RPF.Listen("DATA_READY", function()
    local worn = Gear.Worn()
    for position, id in pairs(worn) do
        if not RPF.Items.Get(id) then worn[position] = nil end
    end
end)

-- The equipment window ----------------------------------------------------------------------------------------

local SLOT, GAP = 38, 6
local window
local Render
local viewing -- someone else's gear shown in the window: { name, armor, worn = { position = item } }, or nil

-- What's worn at a position in the window: yours, or theirs.
local function Shown(position)
    if viewing then return viewing.worn[position] end
    return Gear.At(position)
end

local function Slot(parent, position)
    local b = CreateFrame("Button", nil, parent, UI.BACKDROP_TEMPLATE)
    b:SetSize(SLOT, SLOT)
    b.position = position[1]
    b.emptyIcon = position[5]
    UI.Backdrop(b, "panelAlt", "border")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if viewing then return end -- someone else's: look only
        local held = RPF.Items.Held()
        if button == "RightButton" then
            if Gear.At(self.position) then
                local ok, problem = Gear.Unequip(self.position)
                if not ok then RPF.Print(problem) end
            end
        elseif held then
            -- An item picked up in the bag: put it on here.
            RPF.Items.ClearHeld()
            local ok, problem = Gear.Equip(held, self.position)
            if not ok then RPF.Print(problem) end
        elseif IsShiftKeyDown() and Gear.At(self.position) then
            local item = Gear.At(self.position)
            local pos = self.position
            UI.ShowMenu(self, {
                { "Take it off", function() local ok, p = Gear.Unequip(pos); if not ok then RPF.Print(p) end end },
                { "Change this item", function() RPF.Items.OpenMaker(item.id) end },
            })
        end
        Render()
    end)
    b:SetScript("OnEnter", function(self)
        local item = Shown(self.position)
        if item then
            RPF.Items.ShowTooltip(self, item)
            if not viewing then GameTooltip:AddLine("Right-click to take it off.", 0.6, 0.6, 0.6) end
            GameTooltip:Show()
        elseif viewing then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(Gear.PositionLabel(self.position) .. ": nothing", 1, 1, 1)
            GameTooltip:Show()
        else
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(Gear.PositionLabel(self.position), 1, 1, 1)
            GameTooltip:AddLine("Pick up an item in your bag and click here, or right-click it in your bag.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function Build()
    window = CreateFrame("Frame", "RPForgeGear", UIParent, UI.BACKDROP_TEMPLATE)
    local width = 380
    window:SetSize(width, 46 + 8 * (SLOT + GAP) + SLOT + 92)
    window:SetPoint("CENTER", -200, 0)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(window, "window", "border")
    tinsert(UISpecialFrames, "RPForgeGear")
    local w = window
    w.title = UI.Text(w, "MY GEAR", 13, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.bag = UI.Button(w, "My bag", 70, 24)
    w.bag:SetPoint("TOPRIGHT", -42, -10)
    w.bag:SetScript("OnClick", function()
        if Gear.InventorySplit() then RPF.Items.ToggleBag() else w:Hide(); Gear.OpenInventory() end
    end)
    w.close = UI.Button(w, "X", 26, 24)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)
    w.slots = {}
    for _, p in ipairs(Gear.POSITIONS) do
        local b = Slot(w, p)
        if p[3] == "left" then
            b:SetPoint("TOPLEFT", 16, -46 - (p[4] - 1) * (SLOT + GAP))
        elseif p[3] == "right" then
            b:SetPoint("TOPRIGHT", -16, -46 - (p[4] - 1) * (SLOT + GAP))
        else
            b:SetPoint("TOP", w, "TOP", (p[4] == 1 and -1 or 1) * (SLOT + GAP) / 2, -46 - 8 * (SLOT + GAP) - 4)
        end
        w.slots[p[1]] = b
    end
    -- In the middle: Armor, what the gear adds, and attacks.
    w.armor = UI.Text(w, "", 22, "accent", "CENTER")
    w.armor:SetPoint("TOP", 0, -52)
    w.armorLabel = UI.Text(w, "ARMOR", 10, "muted", "CENTER")
    w.armorLabel:SetPoint("TOP", w.armor, "BOTTOM", 0, -2)
    w.stats = UI.Text(w, "", 11, "text", "CENTER")
    w.stats:SetPoint("TOP", w.armorLabel, "BOTTOM", 0, -12)
    w.stats:SetWidth(width - 2 * (16 + SLOT + 10))
    w.stats:SetSpacing(3)
    w.attacks = {}
    for i = 1, 2 do
        local a = UI.Button(w, "", width - 2 * (16 + SLOT + 10), 26, "primary")
        a:SetPoint("TOP", 0, -46 - 8 * (SLOT + GAP) + 70 - i * 32)
        a:SetScript("OnClick", function(self) Gear.Attack(self.position) end)
        w.attacks[i] = a
    end
    -- Others can see your gear (they ask when they look; on to start).
    w.share = UI.Toggle(w, "Others can see my gear", nil, function() return Gear.SharingOn() end,
        function(on) RPF.db.settings.shareGear = on and true or false end)
    w.share:SetPoint("BOTTOMLEFT", 16, 30)
    w.share:SetWidth(200)
    w.rpOnly = UI.Text(w, "Roleplay only: RP gear has nothing to do with your real equipment.", 10, "muted", "CENTER")
    w.rpOnly:SetPoint("BOTTOM", 0, 12)
    w.rpOnly:SetWidth(width - 32)
    w:Hide()
end

Render = function()
    if not window or not window:IsShown() then return end
    local w = window
    w.title:SetText(viewing and (viewing.name:upper() .. "'S GEAR") or "MY GEAR")
    w.bag:SetShown(not viewing)
    w.share:SetShown(not viewing)
    if not viewing then w.share:Refresh() end
    for _, p in ipairs(Gear.POSITIONS) do
        local b = w.slots[p[1]]
        local item = Shown(p[1])
        if item then
            UI.SetIcon(b.icon, item.icon or RPF.Items.DEFAULT_ICON)
            b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.icon:SetDesaturated(false)
            b.icon:SetAlpha(1)
            UI.Backdrop(b, "panelAlt", "border")
            if (item.quality or 1) ~= 1 then
                local c = RPF.Items.QualityColour(item.quality)
                b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
            end
        else
            b.icon:SetTexture(b.emptyIcon)
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetAlpha(0.5)
            UI.Backdrop(b, "panelAlt", "border")
        end
    end
    w.armor:SetText(tostring(viewing and (viewing.armor or "?") or Gear.Armor()))
    -- What the gear adds, all together.
    local function Sum(fn)
        local total = 0
        for _, p in ipairs(Gear.POSITIONS) do
            local item = Shown(p[1])
            if item and item.worn then total = total + (fn(item.worn) or 0) end
        end
        return total
    end
    local parts = {}
    for _, a in ipairs(RPF.Sheet.ABILITIES) do
        local v = Sum(function(wn) return wn.abilities and wn.abilities[a[1]] end)
        if v ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(v) .. " " .. a[2] end
    end
    for _, s in ipairs(RPF.Sheet.SKILLS) do
        local v = Sum(function(wn) return wn.skill == s[1] and wn.skillBonus or 0 end)
        if v ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(v) .. " " .. s[2] end
    end
    local hp = Sum(function(wn) return wn.maxHp end)
    if hp ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(hp) .. " max health" end
    w.stats:SetText(#parts > 0 and table.concat(parts, "\n")
        or (UI.ColorCode("muted") .. (viewing and "Their gear adds nothing." or "Your gear adds nothing yet.") .. "|r"))
    -- Attacks with what's in your hands (yours only).
    local n = 0
    for _, position in ipairs(viewing and {} or { "mainhand", "offhand" }) do
        local attack = Gear.AttackOf(Gear.At(position))
        if attack then
            n = n + 1
            local b = w.attacks[n]
            b.position = position
            b.label:SetText("Attack: " .. attack.name .. "  (" .. RPF.Sheet.Signed(attack.toHit) .. ", " .. attack.damage .. ")")
            b:Show()
        end
    end
    for i = n + 1, #w.attacks do w.attacks[i]:Hide() end
end
Gear.Render = function() Render() end

function Gear.Open()
    viewing = nil
    if not window then Build() end
    window:Show()
    window:Raise()
    Render()
    return window
end

function Gear.Toggle()
    if window and window:IsShown() and not viewing then window:Hide() else Gear.Open() end
end

-- Others seeing your gear ----------------------------------------------------------------------------------------
-- "WQ" asks for someone's gear; "WE" answers (long): armor, then position=item for each worn item; "WN" says no.

local ITEM_SEP = "\030"

function Gear.SharingOn() return RPF.db.settings.shareGear ~= false end

-- Show someone's gear (what they told us) in the window.
function Gear.ShowFor(name, armor, worn)
    -- Someone else's gear shows on its own, not in your inventory.
    if window and window.docked and Gear.inventory then Gear.inventory:Hide() end
    viewing = { name = name, armor = armor, worn = worn or {} }
    if not window then Build() end
    window:Show()
    window:Raise()
    Render()
    return window
end

-- Ask someone what they wear; the window opens when they answer.
local asking = {}
function Gear.Ask(name)
    if not name then return end
    asking[name] = GetTime()
    RPF.Comm.Send("WQ", "1", "WHISPER", name)
    RPF.Print("asking " .. name .. " what they wear...")
end

RPF.Comm.On("WQ", function(_, sender)
    if not Gear.SharingOn() then
        RPF.Comm.Send("WN", "1", "WHISPER", sender)
        return
    end
    local parts = { tostring(Gear.Armor()) }
    for _, p in ipairs(Gear.POSITIONS) do
        local item = Gear.At(p[1])
        if item then parts[#parts + 1] = p[1] .. "=" .. RPF.Giving.Encode(RPF.Giving.Pack(item, false, true)) end
    end
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    send("WE", table.concat(parts, ITEM_SEP), "WHISPER", sender)
end)

RPF.Comm.On("WE", function(payload, sender)
    if not asking[sender] then return end
    asking[sender] = nil
    local armor, worn = nil, {}
    for i, part in ipairs({ strsplit(ITEM_SEP, tostring(payload)) }) do
        if i == 1 then
            armor = tonumber(part)
        else
            local position, design = part:match("^(%w+)=(.*)$")
            local decoded = design and RPF.Giving.Decode(design)
            if position and type(decoded) == "table" and decoded.name then
                local item = {}
                RPF.Giving.Apply(item, decoded, true)
                item.from = sender
                worn[position] = item
            end
        end
    end
    Gear.ShowFor(sender, armor, worn)
end)

RPF.Comm.On("WN", function(_, sender)
    if not asking[sender] then return end
    asking[sender] = nil
    RPF.Print(sender .. " doesn't share their gear.")
end)

RPF.Listen("GEAR_CHANGED", function() Render() end)
RPF.Listen("ITEMS_CHANGED", function() Render() end)
RPF.Listen("SHEET_CHANGED", function() Render() end)

RPF.AddCommand("gear", "Your RP gear: what your character wears (roleplay only)", function() Gear.Toggle() end)

-- Inventory: your gear and your bag in one window (gear on the left, bag on the right), with one border, one
-- close button, and dragged as one. Closing it lets the two go back to being their own windows (/rpf bag, /rpf gear).
local inventory
local DOCKED = {} -- the frames in it now

local function Fit()
    if not inventory then return end
    local g, b = DOCKED[1], DOCKED[2]
    if not g or not b then return end
    inventory:SetSize(g:GetWidth() + b:GetWidth(), math.max(g:GetHeight(), b:GetHeight()))
end

local function Dock(f, hideButton, keepClose)
    f.docked = true
    f:SetParent(inventory)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(false)
    f:ClearAllPoints()
    f:SetBackdrop(nil)
    f.close:SetShown(keepClose or false)
    if hideButton then hideButton:Hide() end
    f:SetScript("OnDragStart", function() inventory:StartMoving() end)
    f:SetScript("OnDragStop", function() inventory:StopMovingOrSizing() end)
    DOCKED[#DOCKED + 1] = f
end

local function Undock(f, x, button)
    f.docked = nil
    f:SetParent(UIParent)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x, 0)
    UI.Backdrop(f, "window", "border")
    f.close:Show()
    if button then button:Show() end
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
end

local function BuildInventory()
    inventory = CreateFrame("Frame", "RPForgeInventory", UIParent, UI.BACKDROP_TEMPLATE)
    Gear.inventory = inventory
    inventory:SetPoint("CENTER")
    inventory:SetSize(800, 500)
    inventory:SetFrameStrata("DIALOG")
    inventory:SetToplevel(true)
    inventory:SetClampedToScreen(true)
    inventory:EnableMouse(true)
    inventory:SetMovable(true)
    inventory:RegisterForDrag("LeftButton")
    inventory:SetScript("OnDragStart", function(self) self:StartMoving() end)
    inventory:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(inventory, "window", "border")
    tinsert(UISpecialFrames, "RPForgeInventory")
    -- A line between the gear and the bag.
    inventory.line = inventory:CreateTexture(nil, "ARTWORK")
    inventory.line:SetTexture(UI.WHITE)
    local c = UI.Color("border")
    inventory.line:SetVertexColor(c[1], c[2], c[3], 1)
    inventory.line:SetWidth(1)
    inventory:SetScript("OnHide", function()
        local list = DOCKED
        DOCKED = {}
        -- Let go of every anchor between them first (the bag hangs on the gear's edge, the line on the bag), or
        -- moving one back would join anchors in a loop.
        inventory.line:ClearAllPoints()
        for _, f in ipairs(list) do f:ClearAllPoints() end
        for _, f in ipairs(list) do
            f:Hide()
            if f == window then Undock(f, -200, f.bag) else Undock(f, 260, f.gear) end
        end
    end)
end

function Gear.OpenInventory()
    if not inventory then BuildInventory() end
    if inventory:IsShown() and #DOCKED == 2 then inventory:Raise(); return inventory end
    viewing = nil
    local g = Gear.Open()
    local b = RPF.Items.OpenBag()
    DOCKED = {}
    Dock(g, g.bag)
    Dock(b, b.gear, true) -- the bag's X, top right, closes it all
    g:SetPoint("TOPLEFT", inventory, "TOPLEFT", 0, 0)
    b:SetPoint("TOPLEFT", g, "TOPRIGHT", 0, 0)
    inventory.line:ClearAllPoints()
    inventory.line:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -10)
    inventory.line:SetPoint("BOTTOMLEFT", inventory, "BOTTOMLEFT", g:GetWidth(), 10)
    -- One of them closing (Escape, or a button) closes it all; a bag that grows makes it taller.
    for _, f in ipairs(DOCKED) do
        if not rawget(f, "inventoryHooks") then
            f.inventoryHooks = true
            f:HookScript("OnHide", function(self) if self.docked and inventory:IsShown() then inventory:Hide() end end)
            f:HookScript("OnSizeChanged", function(self) if self.docked then Fit() end end)
        end
    end
    Fit()
    inventory:Show()
    inventory:Raise()
    return inventory
end

function Gear.InventoryShown() return inventory ~= nil and inventory:IsShown() and #DOCKED == 2 end

-- One window (the default), or the bag and gear as two windows (settings.inventorySplit).
function Gear.InventorySplit() return RPF.db.settings.inventorySplit == true end

function Gear.SetInventorySplit(split)
    RPF.db.settings.inventorySplit = split and true or nil
    -- Whatever is open closes; the next Inventory opens the new way.
    if Gear.InventoryShown() then inventory:Hide() end
end

function Gear.ToggleInventory()
    if not Gear.InventorySplit() then
        if Gear.InventoryShown() then inventory:Hide() else Gear.OpenInventory() end
        return
    end
    -- Two windows: both open, or both close.
    local bagShown = RPF.Items.BagShown()
    local gearShown = window and window:IsShown() and not viewing
    if bagShown and gearShown then
        RPF.Items.ToggleBag()
        window:Hide()
    else
        if not bagShown then RPF.Items.OpenBag() end
        if not gearShown then Gear.Open() end
    end
end

-- In the side menu, under Character: Inventory opens your gear and bag in one window.
UI.RegisterAction({ key = "inventory", title = "Inventory", section = "Character", sectionOrder = 2, order = 30,
    action = function() Gear.ToggleInventory() end })
RPF.AddCommand("inventory", "Your RP bag and gear together (roleplay only)", function() Gear.ToggleInventory() end)
