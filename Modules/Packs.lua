-- RP Forge: packs (0.9 Packs & Quests).
--
-- A pack bundles what you made, to share: items (with their workflows), effects, places (with their shops),
-- rules, blueprints and quests. Share it as a text code (paste it anywhere) or send it to someone nearby with RP Forge;
-- they see what's inside and who made it before anything is added. Installed packs can be switched off (their
-- rules and blueprints stop) or removed (what they added goes; item copies in bags stay). A newer pack from the
-- same maker replaces the older one.
--
-- RPF.db.myPacks    = { { id, uid, name, text, picks = { items = {id}, effects = {name}, places = {id},
--                       rules = {id}, blueprints = {id}, quests = {id} } } }
-- RPF.db.packs      = { { uid, name, text, by, version, on, effects = { name = spec },
--                       added = { places = {id}, rules = {id}, blueprints = {id}, items = {id}, quests = {id} } } }
-- In a pack, a place is referred to by "ref:N" (its place in the pack), an item by its uid.
local _, RPF = ...
local UI = RPF.UI

local Packs = {}
RPF.Packs = Packs

local PREFIX = "RPFPACK1:"
Packs.PREFIX = PREFIX
local KINDS = { "items", "effects", "places", "rules", "blueprints", "quests" }
Packs.KINDS = KINDS

local function Changed() RPF.Send("PACKS_CHANGED") end
local function Me() return (RPF.PlayerName and RPF.PlayerName("player")) or UnitName("player") end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- Your packs ------------------------------------------------------------------------------------------------------

function Packs.Mine()
    RPF.db.myPacks = RPF.db.myPacks or {}
    return RPF.db.myPacks
end

function Packs.Installed()
    RPF.db.packs = RPF.db.packs or {}
    return RPF.db.packs
end

function Packs.NewPack(name)
    local n = 1
    for _, p in ipairs(Packs.Mine()) do n = math.max(n, (p.id or 0) + 1) end
    local pack = { id = n, uid = "PACK-" .. time() .. "-" .. n, name = name or "A new pack", text = "",
        picks = { items = {}, effects = {}, places = {}, rules = {}, blueprints = {}, quests = {} } }
    table.insert(Packs.Mine(), pack)
    Changed()
    return pack
end

function Packs.GetMine(id)
    for _, p in ipairs(Packs.Mine()) do if p.id == id then return p end end
    return nil
end

function Packs.RemoveMine(id)
    local mine = Packs.Mine()
    for i, p in ipairs(mine) do if p.id == id then table.remove(mine, i); Changed(); return end end
end

-- Put something in a pack, or take it out (kind: items, effects, places, rules, blueprints).
function Packs.Toggle(pack, kind, value)
    pack.picks[kind] = pack.picks[kind] or {}
    local list = pack.picks[kind]
    for i, v in ipairs(list) do
        if v == value then table.remove(list, i); Changed(); return false end
    end
    list[#list + 1] = value
    Changed()
    return true
end

function Packs.Has(pack, kind, value)
    for _, v in ipairs(pack.picks[kind] or {}) do if v == value then return true end end
    return false
end

-- Building: what goes in the code ---------------------------------------------------------------------------------

-- A place as the pack refers to it: "ref:N" for a place in the pack, "kind:x" as it is, or nil (a place of
-- yours not in the pack: it can't come along).
local function PlaceRef(value, refs)
    if type(value) == "string" and value:match("^kind:") then return value end
    return refs[value]
end

local function PackBlueprint(bp, refs)
    return RPF.Blueprints.Serialize(bp, { place = function(v) return PlaceRef(v, refs) end })
end

-- Everything a pack holds, ready to encode.
function Packs.Build(pack)
    local data = { uid = pack.uid, name = pack.name, text = pack.text, by = Me(), version = time(),
        items = {}, effects = {}, places = {}, rules = {}, blueprints = {}, quests = {} }
    local refs = {}
    for i, id in ipairs(pack.picks.places) do refs[id] = "ref:" .. i end
    -- Items, with their workflows.
    for _, id in ipairs(pack.picks.items) do
        local item = RPF.Items.Get(id)
        if item then data.items[#data.items + 1] = RPF.Giving.Pack(item, true) end
    end
    -- Effects you saved.
    for _, name in ipairs(pack.picks.effects) do
        for _, s in ipairs(RPF.Effects.Saved()) do
            if s.name == name then data.effects[#data.effects + 1] = Copy(s) end
        end
    end
    -- Places, with their shops (items by uid).
    for _, id in ipairs(pack.picks.places) do
        local p = RPF.Places.Get(id)
        if p then
            local place = { name = p.name, kind = p.kind, map = p.map, x = p.x, y = p.y, size = p.size }
            if p.shop and #p.shop.entries > 0 then
                place.shop = {}
                for _, e in ipairs(p.shop.entries) do
                    local item = RPF.Items.Get(e.id)
                    if item then place.shop[#place.shop + 1] = { itemUid = item.uid, price = e.price or 0 } end
                end
            end
            data.places[#data.places + 1] = place
        end
    end
    -- Rules.
    for _, id in ipairs(pack.picks.rules) do
        local r = RPF.Rules.Get(id)
        if r then
            local copy = { name = r.name, cooldown = r.cooldown, when = Copy(r.when), ifs = Copy(r.ifs), thens = Copy(r.thens) }
            copy.when.place = PlaceRef(copy.when.place, refs)
            for _, list in ipairs({ copy.ifs, copy.thens }) do
                for _, c in ipairs(list) do
                    if c.item then local item = RPF.Items.Get(c.item); c.itemUid = item and item.uid; c.item = nil end
                end
            end
            data.rules[#data.rules + 1] = copy
        end
    end
    -- Blueprints.
    for _, id in ipairs(pack.picks.blueprints) do
        local bp = RPF.Blueprints.Get(id)
        if bp then data.blueprints[#data.blueprints + 1] = PackBlueprint(bp, refs) end
    end
    -- Quests, with their blueprints (and the items and effects those use).
    for _, id in ipairs(pack.picks.quests or {}) do
        local q = RPF.Quests and RPF.Quests.Get(id)
        if q then data.quests[#data.quests + 1] = RPF.Quests.Pack(q, function(v) return PlaceRef(v, refs) end) end
    end
    return data
end

-- The code: one line you can copy and paste anywhere.
function Packs.Code(pack)
    local encoded = RPF.Giving.Encode(Packs.Build(pack))
    -- Nothing that breaks a line or a chat box: line breaks and | become ~xx, as the reader expects.
    encoded = encoded:gsub("[%c|]", function(c) return string.format("~%02x", c:byte()) end)
    return PREFIX .. encoded
end

-- Read a code back (nil and why when it isn't one).
function Packs.Read(code)
    code = strtrim(tostring(code or ""))
    if code:sub(1, #PREFIX) ~= PREFIX then return nil, "That isn't an RP Forge pack code." end
    local data = RPF.Giving.Decode(code:sub(#PREFIX + 1))
    if type(data) ~= "table" or type(data.name) ~= "string" or type(data.uid) ~= "string" then
        return nil, "The code is broken or cut off: copy all of it."
    end
    for _, kind in ipairs(KINDS) do if type(data[kind]) ~= "table" then data[kind] = {} end end
    return data
end

-- What's inside, in words: { "3 items: Ale, Bread, Key", ... }.
function Packs.Contents(data)
    local lines = {}
    local function Line(label, list, nameOf)
        if #list == 0 then return end
        local names = {}
        for i, v in ipairs(list) do if i <= 6 then names[#names + 1] = nameOf(v) end end
        lines[#lines + 1] = #list .. " " .. label .. ": " .. table.concat(names, ", ") .. (#list > 6 and ", ..." or "")
    end
    Line(#data.items == 1 and "item" or "items", data.items, function(d) return tostring(d.name) end)
    Line(#data.effects == 1 and "effect" or "effects", data.effects, function(d) return tostring(d.name) end)
    Line(#data.places == 1 and "place" or "places", data.places, function(d) return tostring(d.name) end)
    Line(#data.rules == 1 and "rule" or "rules", data.rules, function(d) return tostring(d.name) end)
    Line(#data.blueprints == 1 and "blueprint" or "blueprints", data.blueprints, function(d) return tostring(d.name) end)
    Line(#data.quests == 1 and "quest" or "quests", data.quests, function(d) return tostring(d.name) end)
    return lines
end

-- Installing --------------------------------------------------------------------------------------------------------

function Packs.Get(uid)
    for _, p in ipairs(Packs.Installed()) do if p.uid == uid then return p end end
    return nil
end

-- Take away what an installed pack added (item designs stay: copies may be in bags).
local function Unadd(record)
    local a = record.added or {}
    for _, id in ipairs(a.places or {}) do RPF.Places.Remove(id) end
    for _, id in ipairs(a.rules or {}) do RPF.Rules.Remove(id) end
    for _, id in ipairs(a.blueprints or {}) do RPF.Blueprints.Remove(id) end
    for _, id in ipairs(a.quests or {}) do if RPF.Quests then RPF.Quests.Remove(id) end end
    -- NPCs that came with its quests.
    if RPF.NPCs then
        local all = RPF.NPCs.All()
        for i = #all, 1, -1 do if all[i].pack == record.uid then table.remove(all, i) end end
        RPF.Send("NPCS_CHANGED")
    end
    record.added = { items = a.items or {} }
end

-- Add a pack: its things become yours to use, marked with the pack. A newer one from the same maker replaces the
-- older. Returns the installed record.
function Packs.Install(data)
    local record = Packs.Get(data.uid)
    if record then
        Unadd(record)
    else
        record = { uid = data.uid }
        table.insert(Packs.Installed(), record)
    end
    record.name, record.text, record.by = data.name:sub(1, 50), tostring(data.text or ""):sub(1, 300), tostring(data.by or "someone")
    record.version, record.on = tonumber(data.version) or time(), true
    local from = "pack: " .. record.name
    local added = { items = record.added and record.added.items or {}, places = {}, rules = {}, blueprints = {}, quests = {} }
    record.added = added
    -- Effects: kept with the pack (your own saved ones stay yours).
    record.effects = {}
    for _, spec in ipairs(data.effects) do
        if type(spec) == "table" and type(spec.name) == "string" then record.effects[spec.name] = spec end
    end
    -- Quests first (so what refers to them finds them); their blueprints come after the places.
    local quests = {}
    for _, q in ipairs(data.quests) do
        local quest = RPF.Quests and RPF.Quests.Shell(q, from)
        if quest and quest.from then
            quest.pack = record.uid
            quests[#quests + 1] = q
            added.quests[#added.quests + 1] = quest.id
        end
    end
    -- Items (with their workflows), by uid.
    local byUid = {}
    for _, design in ipairs(data.items) do
        local item = RPF.Giving.Receive(design, from)
        if item then
            item.pack = record.uid
            byUid[item.uid] = item.id
            local known = false
            for _, id in ipairs(added.items) do if id == item.id then known = true end end
            if not known then added.items[#added.items + 1] = item.id end
        end
    end
    for _, item in ipairs(RPF.Items.All()) do if item.uid then byUid[item.uid] = byUid[item.uid] or item.id end end
    -- Places, with their shops.
    local refs = {}
    for i, p in ipairs(data.places) do
        if type(p) == "table" and type(p.name) == "string" and tonumber(p.map) and tonumber(p.x) then
            local place = RPF.Places.Add({ name = p.name, kind = p.kind, map = tonumber(p.map), x = tonumber(p.x),
                y = tonumber(p.y) or 0, size = tonumber(p.size) or 25 })
            if place then
                place.pack = record.uid
                if type(p.shop) == "table" then
                    place.shop = { entries = {} }
                    for _, e in ipairs(p.shop) do
                        local id = type(e) == "table" and byUid[e.itemUid]
                        if id then place.shop.entries[#place.shop.entries + 1] = { id = id, price = tonumber(e.price) or 0 } end
                    end
                end
                refs["ref:" .. i] = place.id
                added.places[#added.places + 1] = place.id
            end
        end
    end
    local function Place(value)
        if type(value) == "string" and value:match("^kind:") then return value end
        return refs[value]
    end
    -- Rules.
    for _, r in ipairs(data.rules) do
        if type(r) == "table" and type(r.when) == "table" then
            local rule = RPF.Rules.New({ name = tostring(r.name or "A rule"):sub(1, 60), cooldown = tonumber(r.cooldown) or 10,
                when = Copy(r.when), ifs = type(r.ifs) == "table" and Copy(r.ifs) or {}, thens = type(r.thens) == "table" and Copy(r.thens) or {} })
            rule.when.place = Place(rule.when.place)
            for _, list in ipairs({ rule.ifs, rule.thens }) do
                for _, c in ipairs(list) do
                    if c.itemUid then c.item = byUid[c.itemUid]; c.itemUid = nil end
                end
            end
            rule.pack = record.uid
            added.rules[#added.rules + 1] = rule.id
        end
    end
    -- Blueprints.
    for _, sent in ipairs(data.blueprints) do
        local bp = RPF.Blueprints.Deserialize(sent, { item = function(uid) return byUid[uid] end, place = Place })
        if bp then
            bp.pack, bp.from, bp.effects = record.uid, from, record.effects
            added.blueprints[#added.blueprints + 1] = bp.id
        end
    end
    -- The quests' blueprints.
    for _, q in ipairs(quests) do RPF.Quests.Receive(q, from, { place = Place, pack = record.uid }) end
    Changed()
    RPF.Send("RULES_CHANGED")
    RPF.Send("BLUEPRINTS_CHANGED")
    RPF.Send("PLACES_CHANGED")
    return record
end

-- On or off: its rules and blueprints, and its places' shops.
function Packs.SetOn(uid, on)
    local record = Packs.Get(uid)
    if not record then return end
    record.on = on and true or false
    local a = record.added or {}
    for _, id in ipairs(a.rules or {}) do local r = RPF.Rules.Get(id); if r then r.on = record.on end end
    for _, id in ipairs(a.blueprints or {}) do local bp = RPF.Blueprints.Get(id); if bp then bp.on = record.on end end
    for _, id in ipairs(a.places or {}) do local p = RPF.Places.Get(id); if p then p.shopOff = not record.on or nil end end
    for _, id in ipairs(a.quests or {}) do
        for _, bp in ipairs(RPF.Quests and RPF.Quests.Blueprints(id) or {}) do bp.on = record.on end
    end
    Changed()
    RPF.Send("RULES_CHANGED")
    RPF.Send("BLUEPRINTS_CHANGED")
    RPF.Send("STAND_CHANGED")
end

function Packs.Remove(uid)
    local all = Packs.Installed()
    for i, record in ipairs(all) do
        if record.uid == uid then
            Unadd(record)
            for _, id in ipairs(record.added.items or {}) do
                local item = RPF.Items.Get(id)
                if item then item.pack = nil end
            end
            table.remove(all, i)
            Changed()
            RPF.Send("RULES_CHANGED")
            RPF.Send("BLUEPRINTS_CHANGED")
            RPF.Send("PLACES_CHANGED")
            return
        end
    end
end

-- An effect that came in a pack (switched on): its details, or nil.
function Packs.EffectSpec(name)
    for _, record in ipairs(Packs.Installed()) do
        if record.on and record.effects then
            for effectName, spec in pairs(record.effects) do
                if strlower(effectName) == strlower(name or "") then return spec end
            end
        end
    end
    return nil
end

function Packs.EffectNames()
    local list = {}
    for _, record in ipairs(Packs.Installed()) do
        if record.on then for name in pairs(record.effects or {}) do list[#list + 1] = name end end
    end
    table.sort(list)
    return list
end

-- Sending a pack to someone -------------------------------------------------------------------------------------------
-- "PK" (long): the code. They see what's inside and add it, or not.

local incoming = {} -- { from, data }

function Packs.Send(pack, name)
    if not name then return false, "Target the player you want to send it to." end
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    if not send("PK", Packs.Code(pack), "WHISPER", name) then return false, "It's too big to send: share the code instead." end
    RPF.Print("you sent \"" .. pack.name .. "\" to " .. name .. ".")
    return true
end

RPF.Comm.On("PK", function(payload, sender)
    local data = Packs.Read(payload)
    if not data then return end
    incoming[#incoming + 1] = { from = sender, data = data }
    Packs.ShowNext()
end)

function Packs.Waiting() return incoming end

-- The look-inside window: from a code you pasted, or one sent to you --------------------------------------------------

local look

local function BuildLook()
    look = CreateFrame("Frame", "RPForgePackLook", UIParent, UI.BACKDROP_TEMPLATE)
    local w = look
    w:SetSize(420, 300)
    w:SetPoint("CENTER", 0, 80)
    w:SetFrameStrata("DIALOG")
    w:SetToplevel(true)
    w:EnableMouse(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(w, "window", "accent")
    w.title = UI.Text(w, "", 14, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.title:SetPoint("RIGHT", -16, 0)
    w.title:SetWordWrap(false)
    w.by = UI.Text(w, "", 11, "muted")
    w.by:SetPoint("TOPLEFT", 16, -36)
    w.text = UI.Text(w, "", 11, "text")
    w.text:SetPoint("TOPLEFT", 16, -58)
    w.text:SetPoint("RIGHT", -16, 0)
    w.text:SetJustifyH("LEFT")
    w.contents = UI.Text(w, "", 11, "text")
    w.contents:SetPoint("TOPLEFT", 16, -110)
    w.contents:SetPoint("RIGHT", -16, 0)
    w.contents:SetJustifyH("LEFT")
    w.contents:SetSpacing(4)
    w.safe = UI.Text(w, "Packs only hold RP Forge things: items, effects, places, rules, blueprints and quests, which only do what "
        .. "RP Forge offers, to your own character. Roleplay only: no game items or gold.", 10, "muted")
    w.safe:SetPoint("BOTTOMLEFT", 16, 46)
    w.safe:SetPoint("RIGHT", -16, 0)
    w.safe:SetJustifyH("LEFT")
    w.add = UI.Button(w, "Add it", 100, 26, "primary")
    w.add:SetPoint("BOTTOMRIGHT", -16, 12)
    w.add:SetScript("OnClick", function()
        local data = w.data
        w:Hide()
        if data then
            local record = Packs.Install(data)
            RPF.Print("added the pack \"" .. record.name .. "\" (Forge > Packs).")
        end
        if w.fromIncoming then table.remove(incoming, 1); Packs.ShowNext() end
    end)
    w.cancel = UI.Button(w, "No thanks", 100, 26)
    w.cancel:SetPoint("RIGHT", w.add, "LEFT", -8, 0)
    w.cancel:SetScript("OnClick", function()
        w:Hide()
        if w.fromIncoming then table.remove(incoming, 1); Packs.ShowNext() end
    end)
    w:Hide()
end

-- Look inside a pack before adding it. fromIncoming: it was sent to you (the next one follows).
function Packs.Look(data, sender, fromIncoming)
    if not look then BuildLook() end
    local w = look
    w.data, w.fromIncoming = data, fromIncoming
    w.title:SetText(data.name)
    local installed = Packs.Get(data.uid)
    w.by:SetText("Made by " .. tostring(data.by or "someone") .. (sender and (", sent by " .. sender) or "")
        .. (installed and "  -  a newer version of one you have" or ""))
    w.text:SetText(tostring(data.text or ""))
    local lines = Packs.Contents(data)
    w.contents:SetText(#lines > 0 and table.concat(lines, "\n") or "It's empty.")
    w.add:SetText(installed and "Update it" or "Add it")
    w:Show()
    w:Raise()
    return w
end

function Packs.ShowNext()
    local nextOne = incoming[1]
    if nextOne and not (look and look:IsShown()) then Packs.Look(nextOne.data, nextOne.from, true) end
end

-- The code window: copy your pack's code, or paste one ------------------------------------------------------------

local codeWindow

function Packs.CodeWindow(mode, code)
    if not codeWindow then
        codeWindow = CreateFrame("Frame", "RPForgePackCode", UIParent, UI.BACKDROP_TEMPLATE)
        local w = codeWindow
        w:SetSize(460, 240)
        w:SetPoint("CENTER", 0, 60)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        UI.Backdrop(w, "window", "accent")
        tinsert(UISpecialFrames, "RPForgePackCode")
        w.title = UI.Text(w, "", 13, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.area = UI.TextArea(w, "", 140, 60000, function() end)
        w.area:SetPoint("TOPLEFT", 16, -36)
        w.area:SetPoint("RIGHT", -16, 0)
        w.ok = UI.Button(w, "", 120, 26, "primary")
        w.ok:SetPoint("BOTTOMRIGHT", -16, 12)
        w.ok:SetScript("OnClick", function()
            if w.mode == "paste" then
                local data, why = Packs.Read(w.area.edit:GetText())
                if not data then RPF.Print(why); return end
                w:Hide()
                Packs.Look(data)
            else
                w:Hide()
            end
        end)
        w.close = UI.Button(w, "Close", 80, 26)
        w.close:SetPoint("RIGHT", w.ok, "LEFT", -8, 0)
        w.close:SetScript("OnClick", function() w:Hide() end)
    end
    local w = codeWindow
    w.mode = mode
    if mode == "paste" then
        w.title:SetText("Paste a pack code (Ctrl+V)")
        w.area:SetValue("")
        w.ok:SetText("Look inside")
        w.area.edit:SetFocus()
    else
        w.title:SetText("Your pack's code: Ctrl+C to copy it")
        w.area:SetValue(code)
        w.ok:SetText("Done")
        w.area.edit:SetFocus()
        w.area.edit:HighlightText()
    end
    w:Show()
    w:Raise()
    return w
end

-- Forge > Packs -----------------------------------------------------------------------------------------------------------

local page
local view = "mine"
local selected -- your pack's id, or an installed pack's uid
local ROWS = 11

local function Selected()
    if view == "mine" then return selected and Packs.GetMine(selected) end
    return selected and Packs.Get(selected)
end

-- What can go in a pack: { value, label } for each kind.
local function Choices(kind)
    local list = {}
    if kind == "items" then
        for _, item in ipairs(RPF.Items.All()) do if not item.from then list[#list + 1] = { item.id, RPF.Items.ColouredName(item) } end end
    elseif kind == "effects" then
        for _, s in ipairs(RPF.Effects.Saved()) do list[#list + 1] = { s.name, s.name } end
    elseif kind == "places" then
        for _, p in ipairs(RPF.Places.All()) do if not p.pack then list[#list + 1] = { p.id, p.name } end end
    elseif kind == "rules" then
        for _, r in ipairs(RPF.Rules.All()) do if not r.pack then list[#list + 1] = { r.id, r.name } end end
    elseif kind == "blueprints" then
        for _, bp in ipairs(RPF.Blueprints.All()) do
            if not bp.from and not bp.pack and not bp.quest and not RPF.Blueprints.OwnerItem(bp) then list[#list + 1] = { bp.id, bp.name } end
        end
    elseif kind == "quests" then
        for _, q in ipairs(RPF.Quests and RPF.Quests.Mine() or {}) do list[#list + 1] = { q.id, q.name } end
    end
    return list
end
Packs.Choices = Choices

local LABELS = { items = "Items", effects = "Effects", places = "Places", rules = "Rules", blueprints = "Blueprints", quests = "Quests" }

local Render

local function PickMenu(owner, kind)
    local pack = Selected()
    if not pack or view ~= "mine" then return end
    local items = {}
    for _, choice in ipairs(Choices(kind)) do
        local value = choice[1]
        items[#items + 1] = { choice[2], function()
            Packs.Toggle(pack, kind, value)
            PickMenu(owner, kind) -- stays open to pick more
        end, checked = Packs.Has(pack, kind, value) }
    end
    if #items == 0 then items[1] = { "You have none to put in", nil, disabled = true } end
    UI.ShowMenu(owner, items)
end

Render = function()
    if not page then return end
    page.view:SetValue(view)
    local list = view == "mine" and Packs.Mine() or Packs.Installed()
    for i, row in ipairs(page.rows) do
        local p = list[i]
        row:SetShown(p ~= nil)
        if p then
            row.key = view == "mine" and p.id or p.uid
            row.name:SetText(p.name .. ((view ~= "mine" and not p.on) and ("  " .. UI.ColorCode("muted") .. "(off)|r") or ""))
            if view == "mine" then
                local n = 0
                for _, kind in ipairs(KINDS) do n = n + #(p.picks[kind] or {}) end
                row.sub:SetText(n .. " things")
            else
                row.sub:SetText("Made by " .. p.by)
            end
            UI.Backdrop(row, row.key == selected and "selected" or "panel", row.key == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#list == 0)
    page.empty:SetText(view == "mine"
        and "No packs yet.\n\nClick + New, name it, and pick what goes in: items (with their workflows), effects, places "
            .. "(with their shops), rules, blueprints and quests. Then copy its code to share it, or send it to the player you target."
        or "No packs added yet.\n\nClick Paste a code to add one someone shared, or have them send it to you.")
    page.new:SetShown(view == "mine")
    page.paste:SetShown(view ~= "mine")
    local e = page.editor
    local pack = Selected()
    e:SetShown(pack ~= nil)
    if not pack then return end
    local mine = view == "mine"
    e.name:SetShown(mine)
    e.words:SetShown(mine)
    e.heading:SetShown(not mine)
    for _, kind in ipairs(KINDS) do e.picks[kind]:SetShown(mine) end
    e.copy:SetShown(mine)
    e.send:SetShown(mine)
    e.on:SetShown(not mine)
    if mine then
        if not e.name.box:HasFocus() then e.name:SetValue(pack.name) end
        if not (e.words.edit and e.words.edit:HasFocus()) then e.words:SetValue(pack.text or "") end
        for _, kind in ipairs(KINDS) do e.picks[kind].label:SetText(LABELS[kind] .. ": " .. #(pack.picks[kind] or {})) end
        e.info:SetText("")
    else
        e.heading:SetText(pack.name)
        e.on:Refresh()
        local a = pack.added or {}
        e.info:SetText("Made by " .. pack.by .. ".\n" .. (pack.text ~= "" and (pack.text .. "\n") or "") .. "\nIt added "
            .. #(a.items or {}) .. " items, " .. #(a.places or {}) .. " places, " .. #(a.rules or {}) .. " rules, "
            .. #(a.blueprints or {}) .. " blueprints and " .. #(a.quests or {}) .. " quests.")
    end
end

UI.RegisterPage({
    key = "packs",
    title = "Packs",
    section = "Forge",
    sectionOrder = 5,
    order = 50,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Packs", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        page.new = UI.Button(frame, "+ New", 70, 24, "primary")
        page.new:SetPoint("TOPLEFT", 120, -24)
        page.new:SetScript("OnClick", function()
            local pack = Packs.NewPack()
            selected = pack.id
            Render()
            page.editor.name.box:SetFocus()
        end)
        page.paste = UI.Button(frame, "Paste a code", 110, 24, "primary")
        page.paste:SetPoint("TOPLEFT", 120, -24)
        page.paste:SetScript("OnClick", function() Packs.CodeWindow("paste") end)
        page.view = UI.Segmented(frame, { { "mine", "My packs" }, { "installed", "Added" } }, 130, function(key)
            view = key
            selected = nil
            local list = view == "mine" and Packs.Mine() or Packs.Installed()
            if list[1] then selected = view == "mine" and list[1].id or list[1].uid end
            Render()
        end)
        page.view:SetPoint("TOPLEFT", 28, -54)
        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -84 - (i - 1) * 44)
            UI.Backdrop(row, "panel", "border")
            row.name = UI.Text(row, "", 12, "text")
            row.name:SetPoint("TOPLEFT", 10, -6)
            row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row:SetScript("OnClick", function(self) selected = self.key; Render() end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -90)
        page.empty:SetWidth(272)

        local e = CreateFrame("Frame", nil, frame)
        e:SetPoint("TOPLEFT", 324, -64)
        e:SetPoint("BOTTOMRIGHT", -28, 16)
        page.editor = e
        e.name = UI.Field(e, "NAME", 260, 50, function(text)
            local pack = Selected()
            if pack and view == "mine" then pack.name = strtrim(text) ~= "" and strtrim(text) or "A pack"; Render() end
        end)
        e.name:SetPoint("TOPLEFT", 0, 0)
        e.heading = UI.Text(e, "", 16, "accent")
        e.heading:SetPoint("TOPLEFT", 0, -4)
        e.delete = UI.Button(e, "Delete", 80, 24)
        e.delete:SetPoint("TOPRIGHT", 0, -16)
        e.delete:SetScript("OnClick", function(self)
            local pack = Selected()
            if not pack then return end
            UI.ShowMenu(self, { { view == "mine" and "Delete this pack (your things stay)" or "Remove this pack and what it added", function()
                if view == "mine" then Packs.RemoveMine(pack.id) else Packs.Remove(pack.uid) end
                selected = nil
                Render()
            end }, { "Keep it", nil } })
        end)
        e.words = UI.TextArea(e, "WORDS ABOUT IT", 40, 300, function(text)
            local pack = Selected()
            if pack and view == "mine" then pack.text = text end
        end)
        e.words:SetPoint("TOPLEFT", 0, -54)
        e.words:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.picks = {}
        for i, kind in ipairs(KINDS) do
            local b = UI.MakeDropdown(UI.Button(e, "", 200, 24))
            b:SetPoint("TOPLEFT", ((i - 1) % 2) * 210, -126 - math.floor((i - 1) / 2) * 30)
            b:SetScript("OnClick", function(self) PickMenu(self, kind) end)
            e.picks[kind] = b
        end
        e.on = UI.Toggle(e, "On (its rules, blueprints and shops work)", nil, function() local p = Selected() return p and p.on end,
            function(on) local p = Selected(); if p and view ~= "mine" then Packs.SetOn(p.uid, on); Render() end end)
        e.on:SetPoint("TOPLEFT", 0, -40)
        e.on:SetWidth(300)
        e.info = UI.Text(e, "", 11, "text")
        e.info:SetPoint("TOPLEFT", 0, -76)
        e.info:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.info:SetJustifyH("LEFT")
        e.info:SetSpacing(3)
        e.copy = UI.Button(e, "Copy its code", 130, 28, "primary")
        e.copy:SetPoint("TOPLEFT", 0, -226)
        e.copy:SetScript("OnClick", function() local p = Selected(); if p then Packs.CodeWindow("copy", Packs.Code(p)) end end)
        e.send = UI.Button(e, "Send to my target", 150, 28)
        e.send:SetPoint("LEFT", e.copy, "RIGHT", 8, 0)
        e.send:SetScript("OnClick", function()
            local p = Selected()
            if not p then return end
            local name, why = RPF.Giving.Target()
            if not name then RPF.Print(why); return end
            local ok, problem = Packs.Send(p, name)
            if not ok then RPF.Print(problem) end
        end)
        local safe = UI.Text(e, "A pack holds RP Forge things only, which only do what RP Forge offers. Roleplay only: no "
            .. "game items or gold.", 10, "muted")
        safe:SetPoint("BOTTOMLEFT", 0, 0)
        safe:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        safe:SetJustifyH("LEFT")
        e:Hide()
    end,
    onShow = function()
        if not Selected() then
            local list = view == "mine" and Packs.Mine() or Packs.Installed()
            selected = list[1] and (view == "mine" and list[1].id or list[1].uid)
        end
        Render()
    end,
})

RPF.Listen("PACKS_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.AddCommand("packs", "Share what you made in packs, or add one (Forge > Packs)", function() UI.OpenWindow("packs") end)
