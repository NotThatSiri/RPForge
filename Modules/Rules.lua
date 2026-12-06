-- RP Forge: rules for your places (Places & Triggers, 0.6).
--
-- "When I stay at any Camp for 2 minutes, if I don't have Resting, then add Resting and write 'Warmed myself
-- by the fire' on my road." Rules are yours, for all your characters (RPF.db.rules), and only ever affect
-- your own character.
--   when  enter | leave | stay (minutes) | emote (token), at a place: a place id, or "kind:camp" (any Camp)
--   ifs   up to two: ic | has (effect) | lacks (effect) | hpBelow (n) | part (morning, afternoon...)
--   thens up to three: add (effect) | remove (effect) | heal (n) | damage (n) | chat (text) | road (text)
-- A rule waits `cooldown` minutes (10 to start) before it can fire again. Effects are named: a ready-made
-- one, one of your saved ones, or a plain name.
local _, RPF = ...
local UI = RPF.UI

local Rules = {}
RPF.Rules = Rules

Rules.WHENS = { { "enter", "I arrive at" }, { "leave", "I leave" }, { "stay", "I stay at" }, { "emote", "I do an emote at" } }
Rules.IFS = { { "ic", "I'm in character" }, { "has", "I have the effect" }, { "lacks", "I don't have the effect" },
    { "hpBelow", "My health is below" }, { "part", "It's" }, { "hasItem", "I have the item" }, { "lacksItem", "I don't have the item" } }
Rules.THENS = { { "add", "Add the effect" }, { "remove", "Remove the effect" }, { "heal", "Heal" }, { "damage", "Take damage" },
    { "chat", "A line in my RP chat" }, { "road", "A line on my road" }, { "giveItem", "Give me the item" },
    { "takeItem", "Take the item" } }

-- An item's name for a rule (items are by id; one that was deleted says so).
local function ItemName(id)
    local item = RPF.Items and RPF.Items.Get(id)
    return item and item.name or "an item that's gone"
end
local function IsItemKind(kind) return kind == "hasItem" or kind == "lacksItem" or kind == "giveItem" or kind == "takeItem" end
Rules.EMOTES = { { "SIT", "/sit" }, { "KNEEL", "/kneel" }, { "PRAY", "/pray" }, { "DRINK", "/drink" }, { "EAT", "/eat" },
    { "SLEEP", "/sleep" }, { "DANCE", "/dance" }, { "BOW", "/bow" }, { "CHEER", "/cheer" }, { "TOAST", "/toast" } }
Rules.PARTS = { { "morning", "morning" }, { "afternoon", "afternoon" }, { "evening", "evening" }, { "night", "night" } }

-- Ready-made rules to start from.
Rules.TEMPLATES = {
    { name = "Campfire rest", when = { kind = "stay", place = "kind:camp", minutes = 2 },
        ifs = { { kind = "lacks", effect = "Resting" } },
        thens = { { kind = "add", effect = "Resting" }, { kind = "road", text = "Warmed myself by the fire." } } },
    { name = "A drink at the tavern", when = { kind = "emote", place = "kind:tavern", emote = "DRINK" },
        ifs = {}, thens = { { kind = "add", effect = "Tipsy" } } },
    { name = "Prayer at a shrine", when = { kind = "emote", place = "kind:shrine", emote = "PRAY" },
        ifs = {}, thens = { { kind = "add", effect = "Blessed" }, { kind = "chat", text = "A calm settles over me." } } },
    { name = "Danger", when = { kind = "stay", place = "kind:danger", minutes = 1 },
        ifs = { { kind = "ic" } },
        thens = { { kind = "damage", n = 2 }, { kind = "chat", text = "Something stirs in the shadows." } } },
}

local MAX_IFS, MAX_THENS = 2, 3

-- Data ---------------------------------------------------------------------------------------------------------

function Rules.All()
    RPF.db.rules = RPF.db.rules or {}
    return RPF.db.rules
end

function Rules.Get(id)
    for _, r in ipairs(Rules.All()) do if r.id == id then return r end end
    return nil
end

local function Changed() RPF.Send("RULES_CHANGED") end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- A new rule: from a template, or empty.
function Rules.New(template)
    local n = 1
    for _, r in ipairs(Rules.All()) do n = math.max(n, (r.id or 0) + 1) end
    local rule = template and Copy(template) or { name = "A new rule", when = { kind = "enter", place = "kind:camp" }, ifs = {}, thens = {} }
    rule.id, rule.on, rule.cooldown = n, true, rule.cooldown or 10
    table.insert(Rules.All(), rule)
    Changed()
    return rule
end

-- The rules that happen at a place: for it by name, or for any place of its kind.
function Rules.ForPlace(place)
    local list = {}
    for _, r in ipairs(Rules.All()) do
        local want = r.when and r.when.place
        if want == place.id or want == "kind:" .. tostring(place.kind) then list[#list + 1] = r end
    end
    return list
end

function Rules.Remove(id)
    local all = Rules.All()
    for i, r in ipairs(all) do
        if r.id == id then table.remove(all, i); Changed(); return end
    end
end

Rules.Changed = Changed

-- Words ---------------------------------------------------------------------------------------------------------

local function Label(list, key)
    for _, item in ipairs(list) do if item[1] == key then return item[2] end end
    return tostring(key)
end
Rules.Label = Label

function Rules.PlaceText(place)
    if type(place) == "string" and place:match("^kind:") then
        return "any " .. RPF.Places.KindName(place:sub(6))
    end
    local p = RPF.Places.Get(place)
    return p and p.name or "a place that's gone"
end

-- The rule as a sentence: "When I stay at any Camp for 2 minutes, if I don't have Resting, then: add Resting."
function Rules.Sentence(rule)
    local w = rule.when or {}
    local text = "When " .. Label(Rules.WHENS, w.kind) .. " " .. Rules.PlaceText(w.place)
    if w.kind == "stay" then text = text .. " for " .. (w.minutes or 1) .. " min" end
    if w.kind == "emote" then text = text:gsub("^When I do an emote at", "When I " .. Label(Rules.EMOTES, w.emote) .. " at") end
    local ifs = {}
    for _, c in ipairs(rule.ifs or {}) do
        if c.kind == "ic" then ifs[#ifs + 1] = "I'm in character"
        elseif c.kind == "has" then ifs[#ifs + 1] = "I have " .. (c.effect or "?")
        elseif c.kind == "lacks" then ifs[#ifs + 1] = "I don't have " .. (c.effect or "?")
        elseif c.kind == "hpBelow" then ifs[#ifs + 1] = "my health is below " .. (c.n or 0)
        elseif c.kind == "part" then ifs[#ifs + 1] = "it's " .. (c.part or "?")
        elseif c.kind == "hasItem" then ifs[#ifs + 1] = "I have " .. ItemName(c.item)
        elseif c.kind == "lacksItem" then ifs[#ifs + 1] = "I don't have " .. ItemName(c.item) end
    end
    if #ifs > 0 then text = text .. ", if " .. table.concat(ifs, " and ") end
    local thens = {}
    for _, t in ipairs(rule.thens or {}) do
        if t.kind == "add" then thens[#thens + 1] = "add " .. (t.effect or "?")
        elseif t.kind == "remove" then thens[#thens + 1] = "remove " .. (t.effect or "?")
        elseif t.kind == "heal" then thens[#thens + 1] = "heal " .. (t.n or 0)
        elseif t.kind == "damage" then thens[#thens + 1] = "take " .. (t.n or 0) .. " damage"
        elseif t.kind == "chat" then thens[#thens + 1] = "\"" .. (t.text or "") .. "\" in my RP chat"
        elseif t.kind == "road" then thens[#thens + 1] = "\"" .. (t.text or "") .. "\" on my road"
        elseif t.kind == "giveItem" then thens[#thens + 1] = "give me " .. ItemName(t.item)
        elseif t.kind == "takeItem" then thens[#thens + 1] = "take " .. ItemName(t.item) end
    end
    return text .. ", then " .. (#thens > 0 and table.concat(thens, ", ") or "nothing yet") .. "."
end

-- Effects by name ----------------------------------------------------------------------------------------------

-- What an effect name means: a ready-made one, one of your saved ones, or just the name.
function Rules.EffectSpec(name)
    local E = RPF.Effects
    for _, p in ipairs(E.PRESETS) do if strlower(p.name) == strlower(name or "") then return p end end
    for _, s in ipairs(E.Saved()) do if strlower(s.name) == strlower(name or "") then return s end end
    local fromPack = RPF.Packs and RPF.Packs.EffectSpec(name)
    if fromPack then return fromPack end
    return { name = name }
end

-- Every effect name to pick from.
function Rules.EffectNames()
    local list, seen = {}, {}
    for _, p in ipairs(RPF.Effects.PRESETS) do list[#list + 1] = p.name; seen[strlower(p.name)] = true end
    for _, s in ipairs(RPF.Effects.Saved()) do
        if not seen[strlower(s.name)] then list[#list + 1] = s.name; seen[strlower(s.name)] = true end
    end
    for _, name in ipairs(RPF.Packs and RPF.Packs.EffectNames() or {}) do
        if not seen[strlower(name)] then list[#list + 1] = name; seen[strlower(name)] = true end
    end
    return list
end

local function HasEffect(name)
    for _, e in ipairs(RPF.Effects.List()) do if strlower(e.name) == strlower(name or "") then return e end end
    return nil
end

-- Checking and doing ---------------------------------------------------------------------------------------------

local function PlaceMatches(want, place)
    if not place then return false end
    if type(want) == "string" and want:match("^kind:") then return place.kind == want:sub(6) end
    return place.id == want
end

local function PartNow()
    local hour = tonumber(date("%H", time())) or 12
    if hour < 6 then return "night" elseif hour < 12 then return "morning" elseif hour < 18 then return "afternoon" end
    return "evening"
end

function Rules.IfsHold(rule)
    for _, c in ipairs(rule.ifs or {}) do
        if c.kind == "ic" then
            if not (RPF.StatusFrames and RPF.StatusFrames.MyStatus() == "ic") then return false end
        elseif c.kind == "has" then
            if not HasEffect(c.effect) then return false end
        elseif c.kind == "lacks" then
            if HasEffect(c.effect) then return false end
        elseif c.kind == "hpBelow" then
            local hp = RPF.Health and RPF.Health.Data()
            if not hp or hp.cur >= (c.n or 0) then return false end
        elseif c.kind == "part" then
            if PartNow() ~= c.part then return false end
        elseif c.kind == "hasItem" then
            if not (RPF.Items and RPF.Items.Count(c.item) > 0) then return false end
        elseif c.kind == "lacksItem" then
            if RPF.Items and RPF.Items.Count(c.item) > 0 then return false end
        end
    end
    return true
end

-- Do the Then part of a rule.
function Rules.Run(rule)
    for _, t in ipairs(rule.thens or {}) do
        if t.kind == "add" and t.effect then
            local existing = HasEffect(t.effect)
            if existing then RPF.Effects.Remove(existing.id) end -- added again: starts over
            RPF.Effects.Add(t.spec or Rules.EffectSpec(t.effect))
        elseif t.kind == "remove" and t.effect then
            local existing = HasEffect(t.effect)
            if existing then RPF.Effects.Remove(existing.id) end
        elseif t.kind == "heal" then
            RPF.Health.Heal(t.n or 0)
        elseif t.kind == "damage" then
            RPF.Health.Damage(t.n or 0)
        elseif t.kind == "chat" and t.text and t.text ~= "" then
            if RPF.RPChat and RPF.RPChat.AddLocal then
                RPF.RPChat.AddLocal({ kind = "ROLL", sender = RPF.PlayerName and RPF.PlayerName("player") or UnitName("player"),
                    guid = UnitGUID and UnitGUID("player"), text = t.text })
            end
        elseif t.kind == "road" and t.text and t.text ~= "" then
            if RPF.Road then RPF.Road.Record("note", { text = t.text, custom = true }) end
        elseif t.kind == "giveItem" and RPF.Items and RPF.Items.Get(t.item) then
            if RPF.Items.Add(t.item, 1) == 0 then RPF.Print("your bag is full: no room for " .. ItemName(t.item) .. ".") end
        elseif t.kind == "takeItem" and RPF.Items then
            RPF.Items.Take(t.item, 1)
        end
    end
end

-- Run one rule if it's on, not waiting, and its If holds. True when it ran.
function Rules.Try(rule)
    local now = time()
    if not rule.on then return false end
    if rule.lastFired and now - rule.lastFired < (rule.cooldown or 10) * 60 then return false end
    if not Rules.IfsHold(rule) then return false end
    rule.lastFired = now
    Rules.Run(rule)
    return true
end

-- Something happened at a place: run the rules it matches. kind: "enter", "leave", "emote" (extra: the token).
function Rules.Fire(kind, place, extra)
    for _, rule in ipairs(Rules.All()) do
        local w = rule.when or {}
        if w.kind == kind and PlaceMatches(w.place, place) and (kind ~= "emote" or w.emote == extra) then
            Rules.Try(rule)
        end
    end
end

RPF.Listen("PLACE_ENTERED", function(place) Rules.Fire("enter", place) end)
RPF.Listen("PLACE_LEFT", function(place)
    Rules.Fire("leave", place)
    Rules.stayed[place.id] = nil
end)

-- Staying: once a visit, when you've been there long enough (and its If holds, which can come later).
Rules.stayed = {} -- place id -> rule ids already fired this visit
function Rules.CheckStays()
    for _, h in ipairs(RPF.Places and RPF.Places.Here() or {}) do
        local minutes = (time() - h.since) / 60
        local done = Rules.stayed[h.place.id] or {}
        Rules.stayed[h.place.id] = done
        for _, rule in ipairs(Rules.All()) do
            local w = rule.when or {}
            if w.kind == "stay" and not done[rule.id] and PlaceMatches(w.place, h.place) and minutes >= (w.minutes or 1) then
                if Rules.Try(rule) then done[rule.id] = true end
            end
        end
    end
end

-- Emotes: yours, from the game's chat box or the RP chat.
function Rules.OnEmote(token)
    token = strupper(tostring(token or ""))
    RPF.Send("EMOTE_DONE", token) -- blueprints start from emotes too
    for _, h in ipairs(RPF.Places and RPF.Places.Here() or {}) do Rules.Fire("emote", h.place, token) end
end

RPF.Listen("DATA_READY", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(5, function() RPF.SafeCall("rules", Rules.CheckStays) end)
    end
    if hooksecurefunc then
        if DoEmote then hooksecurefunc("DoEmote", function(token) RPF.SafeCall("rules emote", Rules.OnEmote, token) end) end
        if C_ChatInfo and C_ChatInfo.PerformEmote then
            hooksecurefunc(C_ChatInfo, "PerformEmote", function(token) RPF.SafeCall("rules emote", Rules.OnEmote, token) end)
        end
    end
end)

-- The Rules page ------------------------------------------------------------------------------------------------

local ROWS = 11
local page
local selected

local function Selected() return selected and Rules.Get(selected) end

local Render

local function Dropdown(parent, width)
    return UI.MakeDropdown(UI.Button(parent, "", width, 24))
end

-- A number with - and +.
local function Stepper(parent, get, set, low, high)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(90, 24)
    f.minus = UI.Button(f, "-", 22, 22)
    f.minus:SetPoint("LEFT")
    f.value = UI.Text(f, "0", 12, "text", "CENTER")
    f.value:SetPoint("LEFT", f.minus, "RIGHT", 0, 0)
    f.value:SetWidth(36)
    f.plus = UI.Button(f, "+", 22, 22)
    f.plus:SetPoint("LEFT", f.value, "RIGHT", 0, 0)
    f.minus:SetScript("OnClick", function() set(math.max(low, get() - 1)); Changed() end)
    f.plus:SetScript("OnClick", function() set(math.min(high, get() + 1)); Changed() end)
    function f:Show_() f.value:SetText(tostring(get())) end
    return f
end

local function ShowList(owner, list, current, onPick)
    local items = {}
    for _, item in ipairs(list) do
        local key = item[1]
        items[#items + 1] = { item[2], function() onPick(key) end, checked = current == key }
    end
    UI.ShowMenu(owner, items)
end

-- Save the spot where you stand as a place for this rule: named after the area you're in, of the kind
-- the rule had ("any Camp" makes a camp). Nil when there's no map position (a dungeon, a flight).
function Rules.NewPlaceHere(rule)
    local kind = type(rule.when.place) == "string" and rule.when.place:match("^kind:(.+)") or nil
    if not kind then
        local old = RPF.Places.Get(rule.when.place)
        kind = old and old.kind or "other"
    end
    local area = GetSubZoneText and GetSubZoneText() or ""
    if area == "" and GetZoneText then area = GetZoneText() or "" end
    local place = RPF.Places.Add({ name = area ~= "" and area or "A new place", kind = kind })
    if not place then
        RPF.Print("there's no map position here (inside a dungeon, or on a flight).")
        return nil
    end
    rule.when.place = place.id
    Changed()
    return place
end

-- The place menu: your places, any place of a kind, and a new place where you stand.
local function ShowPlaces(owner, rule)
    local current = rule.when.place
    local function Pick(place) return function() rule.when.place = place; Changed() end end
    local items = { { "Your places", nil, disabled = true } }
    local places = RPF.Places.All()
    for _, p in ipairs(places) do
        items[#items + 1] = { p.name .. "  " .. UI.ColorCode("muted") .. "(" .. RPF.Places.KindName(p.kind) .. ")|r",
            Pick(p.id), checked = current == p.id }
    end
    if #places == 0 then items[#items + 1] = { "None saved yet", nil, disabled = true } end
    items[#items + 1] = { "+ A new place where I stand", function() Rules.NewPlaceHere(rule) end }
    items[#items + 1] = "-"
    items[#items + 1] = { "Any place of a kind", nil, disabled = true }
    for _, k in ipairs(RPF.Places.KINDS) do
        items[#items + 1] = { "any " .. k[2], Pick("kind:" .. k[1]), checked = current == "kind:" .. k[1] }
    end
    UI.ShowMenu(owner, items)
end

local function EffectChoices()
    local list = {}
    for _, name in ipairs(Rules.EffectNames()) do list[#list + 1] = { name, name } end
    return list
end

-- One If or Then line: a kind dropdown, and the control its value needs (an effect, a number, words, a part).
local function Line(parent, kinds, getList, index, y)
    local line = CreateFrame("Frame", nil, parent)
    line:SetPoint("TOPLEFT", 0, y)
    line:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    line:SetHeight(26)
    line.kind = Dropdown(line, 190)
    line.kind:SetPoint("LEFT")
    line.kind:SetScript("OnClick", function(self)
        local list = getList()
        local item = list[index]
        local items = { { "None", function()
            table.remove(list, index)
            Changed()
        end, checked = item == nil } }
        for _, k in ipairs(kinds) do
            local kind = k[1]
            items[#items + 1] = { k[2], function()
                list[index] = { kind = kind }
                if kind == "add" or kind == "remove" or kind == "has" or kind == "lacks" then list[index].effect = Rules.EffectNames()[1] end
                if kind == "heal" or kind == "damage" or kind == "hpBelow" then list[index].n = 2 end
                if kind == "part" then list[index].part = "evening" end
                if IsItemKind(kind) then
                    local first = RPF.Items and RPF.Items.All()[1]
                    list[index].item = first and first.id
                end
                Changed()
            end, checked = item and item.kind == kind }
        end
        UI.ShowMenu(self, items)
    end)
    line.effect = Dropdown(line, 200)
    line.effect:SetPoint("LEFT", line.kind, "RIGHT", 8, 0)
    line.effect:SetScript("OnClick", function(self)
        local item = getList()[index]
        if item then ShowList(self, EffectChoices(), item.effect, function(name) item.effect = name; Changed() end) end
    end)
    line.item = Dropdown(line, 200)
    line.item:SetPoint("LEFT", line.kind, "RIGHT", 8, 0)
    line.item:SetScript("OnClick", function(self)
        local item = getList()[index]
        if not item then return end
        local list = {}
        for _, it in ipairs(RPF.Items and RPF.Items.All() or {}) do list[#list + 1] = { it.id, RPF.Items.ColouredName(it) } end
        if #list == 0 then
            UI.ShowMenu(self, { { "No items yet: make some on the Items page", function() RPF.Items.OpenMaker() end } })
            return
        end
        ShowList(self, list, item.item, function(id) item.item = id; Changed() end)
    end)
    line.part = Dropdown(line, 140)
    line.part:SetPoint("LEFT", line.kind, "RIGHT", 8, 0)
    line.part:SetScript("OnClick", function(self)
        local item = getList()[index]
        if item then ShowList(self, Rules.PARTS, item.part, function(part) item.part = part; Changed() end) end
    end)
    line.number = Stepper(line, function() local item = getList()[index]; return item and item.n or 0 end,
        function(v) local item = getList()[index]; if item then item.n = v end end, 0, 999)
    line.number:SetPoint("LEFT", line.kind, "RIGHT", 8, 0)
    line.text = UI.EditBox(line, 230, 24)
    line.text:SetPoint("LEFT", line.kind, "RIGHT", 8, 0)
    line.text:SetMaxLetters(120)
    -- Saves as you type.
    line.text:SetScript("OnTextChanged", function(self, userInput)
        local item = getList()[index]
        if userInput and item then item.text = strtrim(self:GetText() or ""):sub(1, 120); Changed() end
    end)
    function line:Show_()
        local item = getList()[index]
        local kind = item and item.kind
        self.kind.label:SetText(kind and Label(kinds, kind) or UI.ColorCode("muted") .. "None|r")
        local effect = kind == "add" or kind == "remove" or kind == "has" or kind == "lacks"
        self.effect:SetShown(effect)
        if effect then self.effect.label:SetText(item.effect or "?") end
        self.item:SetShown(IsItemKind(kind))
        if IsItemKind(kind) then self.item.label:SetText(item.item and ItemName(item.item) or "Pick an item") end
        self.part:SetShown(kind == "part")
        if kind == "part" then self.part.label:SetText(item.part or "?") end
        local number = kind == "heal" or kind == "damage" or kind == "hpBelow"
        self.number:SetShown(number)
        if number then self.number:Show_() end
        local words = kind == "chat" or kind == "road"
        self.text:SetShown(words)
        if words and not self.text:HasFocus() then self.text:SetText(item.text or "") end
    end
    return line
end

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 324, -64)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e
    e.name = UI.Field(e, "NAME", 260, 60, function(text)
        local rule = Selected()
        if rule then rule.name = strtrim(text) ~= "" and strtrim(text):sub(1, 60) or "A rule"; Changed() end
    end)
    e.name:SetPoint("TOPLEFT", 0, 0)
    e.on = UI.Toggle(e, "On", nil, function() local r = Selected() return r and r.on end,
        function(on) local r = Selected(); if r then r.on = on; Changed() end end)
    e.on:SetPoint("TOPLEFT", 280, -20)
    e.on:SetWidth(60)
    e.delete = UI.Button(e, "Delete", 70, 24)
    e.delete:SetPoint("TOPRIGHT", 0, -16)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        UI.ShowMenu(self, { { "Delete this rule", function()
            Rules.Remove(id)
            local first = Rules.All()[1]
            selected = first and first.id
            Render()
        end }, { "Keep it", nil } })
    end)

    -- When.
    local whenLabel = UI.Text(e, "WHEN", 10, "muted")
    whenLabel:SetPoint("TOPLEFT", 0, -56)
    e.whenKind = Dropdown(e, 150)
    e.whenKind:SetPoint("TOPLEFT", 0, -72)
    e.whenKind:SetScript("OnClick", function(self)
        local r = Selected()
        if r then ShowList(self, Rules.WHENS, r.when.kind, function(kind)
            r.when.kind = kind
            if kind == "stay" then r.when.minutes = r.when.minutes or 2 end
            if kind == "emote" then r.when.emote = r.when.emote or "SIT" end
            Changed()
        end) end
    end)
    e.whenPlace = Dropdown(e, 160)
    e.whenPlace:SetPoint("LEFT", e.whenKind, "RIGHT", 6, 0)
    e.whenPlace:SetScript("OnClick", function(self)
        local r = Selected()
        if r then ShowPlaces(self, r) end
    end)
    e.whenMinutes = Stepper(e, function() local r = Selected(); return r and r.when.minutes or 1 end,
        function(v) local r = Selected(); if r then r.when.minutes = v end end, 1, 120)
    e.whenMinutes:SetPoint("LEFT", e.whenPlace, "RIGHT", 6, 0)
    e.whenEmote = Dropdown(e, 100)
    e.whenEmote:SetPoint("LEFT", e.whenPlace, "RIGHT", 6, 0)
    e.whenEmote:SetScript("OnClick", function(self)
        local r = Selected()
        if r then ShowList(self, Rules.EMOTES, r.when.emote, function(token) r.when.emote = token; Changed() end) end
    end)

    -- If.
    local ifLabel = UI.Text(e, "IF (LEAVE EMPTY FOR ALWAYS)", 10, "muted")
    ifLabel:SetPoint("TOPLEFT", 0, -110)
    e.ifs = {}
    for i = 1, MAX_IFS do
        e.ifs[i] = Line(e, Rules.IFS, function() local r = Selected(); return r and r.ifs or {} end, i, -126 - (i - 1) * 30)
    end

    -- Then.
    local thenLabel = UI.Text(e, "THEN", 10, "muted")
    thenLabel:SetPoint("TOPLEFT", 0, -196)
    e.thens = {}
    for i = 1, MAX_THENS do
        e.thens[i] = Line(e, Rules.THENS, function() local r = Selected(); return r and r.thens or {} end, i, -212 - (i - 1) * 30)
    end

    -- Waiting, the sentence, and Try it now.
    local cooldownLabel = UI.Text(e, "WAIT BEFORE IT CAN HAPPEN AGAIN (MINUTES)", 10, "muted")
    cooldownLabel:SetPoint("TOPLEFT", 0, -312)
    e.cooldown = Stepper(e, function() local r = Selected(); return r and r.cooldown or 10 end,
        function(v) local r = Selected(); if r then r.cooldown = v end end, 0, 600)
    e.cooldown:SetPoint("TOPLEFT", 0, -328)
    e.sentence = UI.Text(e, "", 12, "text")
    e.sentence:SetPoint("TOPLEFT", 0, -366)
    e.sentence:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.sentence:SetJustifyH("LEFT")
    e.sentence:SetSpacing(3)
    e.try = UI.Button(e, "Try it now", 110, 26, "primary")
    e.try:SetPoint("BOTTOMRIGHT", 0, 0)
    -- More than When / If / Then: the same rule as a blueprint (Blueprints.lua); the rule switches off.
    e.toBlueprint = UI.Button(e, "Open as blueprint", 140, 26)
    e.toBlueprint:SetPoint("RIGHT", e.try, "LEFT", -8, 0)
    e.toBlueprint:SetScript("OnClick", function()
        local r = Selected()
        if not r or not RPF.Blueprints then return end
        local bp = RPF.Blueprints.FromRule(r)
        RPF.Print("\"" .. r.name .. "\" is a blueprint now, and the rule is switched off.")
        if RPF.BlueprintEditor then RPF.BlueprintEditor.Open(bp.id) end
    end)
    UI.Tooltip(e.toBlueprint, "Open as blueprint", "The same rule as nodes and wires, to add chances, dice, waits and more. "
        .. "The rule is switched off, so it doesn't happen twice.")
    e.try:SetScript("OnClick", function() local r = Selected(); if r then Rules.Run(r) end end)
    UI.Tooltip(e.try, "Try it now", "Does the Then part straight away, to see it work.")
    e:Hide()
end

-- Open the Rules page, on a rule (id) or the one you had.
function Rules.Open(id)
    if id then selected = id end
    UI.OpenWindow("rules")
    Render()
end

Render = function()
    if not page then return end
    local all = Rules.All()
    for i, row in ipairs(page.rows) do
        local r = all[i]
        row:SetShown(r ~= nil)
        if r then
            row.id = r.id
            row.name:SetText(r.name .. (r.on and "" or ("  " .. UI.ColorCode("muted") .. "(off)|r")))
            row.sub:SetText(Rules.PlaceText(r.when and r.when.place))
            UI.Backdrop(row, r.id == selected and "selected" or "panel", r.id == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#all == 0)
    local rule = Selected()
    local e = page.editor
    e:SetShown(rule ~= nil)
    if not rule then return end
    if not e.name.box:HasFocus() then e.name:SetValue(rule.name) end
    e.on:Refresh()
    e.whenKind.label:SetText(Label(Rules.WHENS, rule.when.kind))
    e.whenPlace.label:SetText(Rules.PlaceText(rule.when.place))
    e.whenMinutes:SetShown(rule.when.kind == "stay")
    e.whenMinutes:Show_()
    e.whenEmote:SetShown(rule.when.kind == "emote")
    e.whenEmote.label:SetText(Label(Rules.EMOTES, rule.when.emote))
    for _, line in ipairs(e.ifs) do line:Show_() end
    for _, line in ipairs(e.thens) do line:Show_() end
    e.cooldown:Show_()
    e.sentence:SetText(Rules.Sentence(rule))
end

UI.RegisterPage({
    key = "rules",
    title = "Rules",
    section = "Forge",
    sectionOrder = 5,
    order = 30,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Rules", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New", 70, 24, "primary")
        new:SetPoint("TOPLEFT", 150, -24)
        new:SetScript("OnClick", function(self)
            local items = { { "An empty rule", function() selected = Rules.New().id; Render() end } }
            items[#items + 1] = "-"
            for _, t in ipairs(Rules.TEMPLATES) do
                items[#items + 1] = { t.name, function() selected = Rules.New(t).id; Render() end }
            end
            UI.ShowMenu(self, items)
        end)
        UI.Tooltip(new, "A new rule", "Start empty, or from a ready-made one: campfire rest, a drink at the tavern, prayer at a shrine, danger.")
        local hint = UI.Text(frame, "When something happens at one of your places, if..., then....", 11, "muted")
        hint:SetPoint("TOPLEFT", 28, -56)
        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -80 - (i - 1) * 44)
            UI.Backdrop(row, "panel", "border")
            row.name = UI.Text(row, "", 12, "text")
            row.name:SetPoint("TOPLEFT", 10, -6)
            row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row.sub:SetPoint("RIGHT", -8, 0)
            row.sub:SetWordWrap(false)
            row:SetScript("OnClick", function(self) selected = self.id; Render() end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "No rules yet.\n\nClick + New and pick a ready-made one (campfire rest, a drink at "
            .. "the tavern, prayer at a shrine, danger), or start empty. Rules work at your places (World > Places), "
            .. "and only ever on your own character.", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -86)
        page.empty:SetWidth(272)
        BuildEditor(frame)
    end,
    onShow = function()
        if not Selected() then
            local first = Rules.All()[1]
            selected = first and first.id
        end
        Render()
    end,
})

RPF.Listen("RULES_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("PLACES_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("EFFECTS_CHANGED", function() if page and page:IsVisible() then Render() end end)
