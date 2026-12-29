-- RP Forge: item links in chat (Items & Coins, 0.7).
--
-- Shift-click an item in your bag while typing (in the RP chat or the game's chat box) and "[RP item: Mug of
-- Ale]" goes into what you write. It's plain words, so the game's chat carries it and anyone can read it.
-- In the RP chat, RP Forge users see it as a link in the item's quality colour; hovering it asks the person
-- who wrote it for the item ("IQ") the first time, and they answer with its design ("IT"), as when it's given.
local _, RPF = ...
local UI = RPF.UI

local Links = {}
RPF.Links = Links

local SEP = "\031"
local PATTERN = "%[RP item: ([^%]|]+)%]"
local ASK_EVERY = 30

local known = {}  -- sender \031 name -> the design they told us
local asked = {}  -- sender \031 name -> GetTime()
local hovering    -- { owner, sender, name } while a link's tooltip is up

local function Items() return RPF.Items end
local function Key(sender, name) return tostring(sender) .. SEP .. tostring(name) end
local function Me() return RPF.Sharing and RPF.Sharing.MergedName("player") end

-- "[RP item: Mug of Ale]".
function Links.Text(item)
    return "[RP item: " .. (item.name:gsub("[%[%]|]", "")) .. "]"
end

-- The chat box you're typing in: the RP chat's, or the game's. Nil when you aren't typing.
local function ActiveBox()
    local rp = RPF.RPChat and RPF.RPChat.InputBox and RPF.RPChat.InputBox()
    if rp and rp:HasFocus() then return rp end
    local game = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if game and game:IsShown() then return game end
    return nil
end

-- Put a link to the item where you're typing. False when you aren't typing anywhere.
function Links.Insert(item)
    local box = ActiveBox()
    if not box or not item then return false end
    box:Insert(Links.Text(item))
    return true
end

-- One of your items by name: one you carry or wear first.
local function MineNamed(name)
    local slots = Items().Slots() or {}
    for s = 1, Items().Capacity() do
        local item = slots[s] and Items().Get(slots[s].id)
        if item and item.name == name then return item end
    end
    if RPF.Gear then
        for _, id in pairs(RPF.Gear.Worn()) do
            local item = Items().Get(id)
            if item and item.name == name then return item end
        end
    end
    for _, item in ipairs(Items().All()) do if item.name == name then return item end end
    return nil
end

-- Turn "[RP item: X]" in a message into links (sender wrote it).
function Links.Render(text, sender)
    if type(text) ~= "string" or not text:find("[RP item: ", 1, true) or type(sender) ~= "string" then return text end
    return (text:gsub(PATTERN, function(name)
        local design = (sender == Me()) and MineNamed(name) or known[Key(sender, name)]
        local c = design and Items().QualityColour(design.quality) or { 1, 1, 1 }
        local coloured = Items().Coloured(c, "[" .. name .. "]")
        return "|Hrpfitem:" .. sender:gsub(":", "") .. ":" .. name .. "|h" .. coloured .. "|h"
    end))
end

-- The tooltip for a link: the item, or "asking ..." while its design is on the way.
function Links.ShowTooltip(owner, link)
    local sender, name = tostring(link):match("^rpfitem:([^:]+):(.+)$")
    if not sender then return end
    hovering = { owner = owner, sender = sender, name = name }
    local item = (sender == Me()) and MineNamed(name) or nil
    if not item and known[Key(sender, name)] then
        item = {}
        RPF.Giving.Apply(item, known[Key(sender, name)], true)
        item.from = sender
    end
    if item then
        Items().ShowTooltip(owner, item)
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:AddLine(name, 1, 1, 1)
    GameTooltip:AddLine("RP Forge Item", 1, 1, 1)
    local key = Key(sender, name)
    if not asked[key] or GetTime() - asked[key] > ASK_EVERY then
        asked[key] = GetTime()
        RPF.Comm.Send("IQ", name, "WHISPER", sender)
    end
    GameTooltip:AddLine("Asking " .. sender .. " what it is...", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function Links.HideTooltip()
    hovering = nil
    GameTooltip:Hide()
end

-- Someone asks what one of your items is.
RPF.Comm.On("IQ", function(payload, sender)
    local item = MineNamed(tostring(payload))
    if not item then return end
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    send("IT", item.name .. SEP .. RPF.Giving.Encode(RPF.Giving.Pack(item, false, true)), "WHISPER", sender)
end)

-- The answer: kept, the chat recoloured, and the tooltip shown if you're still pointing at it.
RPF.Comm.On("IT", function(payload, sender)
    local name, design = tostring(payload):match("^([^\031]+)\031(.*)$")
    local decoded = design and RPF.Giving.Decode(design)
    if type(decoded) ~= "table" or not decoded.name then return end
    known[Key(sender, name)] = decoded
    if RPF.RPChat and RPF.RPChat.Refresh then RPF.RPChat.Refresh() end
    if hovering and hovering.sender == sender and hovering.name == name and hovering.owner:IsMouseOver() then
        Links.ShowTooltip(hovering.owner, "rpfitem:" .. sender .. ":" .. name)
    end
end)

function Links.Known(sender, name) return known[Key(sender, name)] end
