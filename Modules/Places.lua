-- RP Forge: places (Places & Triggers, 0.6).
--
-- Places you save in the world: a spot (where you stand, or a click on the map), a name, a kind (tavern,
-- camp, home...) and a size (10 to 100 yards across). They're yours, for all your characters
-- (RPF.db.places). Every couple of seconds RP Forge checks where you are and notes when you enter a place,
-- how long you've been in it, and when you leave: "PLACE_ENTERED", "PLACE_LEFT" (place) for the rules
-- (part 3). Arriving shows the place's name for a moment, like a zone's.
--
-- RPF.db.places = { { id, name, kind, map, x, y, size } } (size: yards from the middle to the edge)
local _, RPF = ...
local UI = RPF.UI

local Places = {}
RPF.Places = Places

Places.KINDS = {
    { "tavern", "Tavern" }, { "camp", "Camp" }, { "home", "Home" }, { "shrine", "Shrine" },
    { "market", "Market" }, { "danger", "Danger" }, { "other", "Other" },
}
Places.SIZES = { 10, 25, 50, 100 }
local CHECK_EVERY = 2

-- Data ---------------------------------------------------------------------------------------------------------

function Places.All()
    RPF.db.places = RPF.db.places or {}
    return RPF.db.places
end

function Places.Get(id)
    for _, p in ipairs(Places.All()) do if p.id == id then return p end end
    return nil
end

function Places.KindName(kind)
    for _, k in ipairs(Places.KINDS) do if k[1] == kind then return k[2] end end
    return "Other"
end

local function Changed() RPF.Send("PLACES_CHANGED") end

-- Maps to choose from when placing: where you are, the zones of your places, then every zone by continent.
function Places.MapChoices()
    local RoadMap, list, seen = RPF.RoadMap, {}, {}
    local function Add(map, label)
        if not map or seen[map] then return end
        seen[map] = true
        list[#list + 1] = { map = map, label = label or RoadMap.Name(map) or ("Map " .. map) }
    end
    local here = RPF.Road and RPF.Road.Position()
    if here then Add(here, (RoadMap.Name(here) or "Here") .. " (where you are)") end
    for _, p in ipairs(Places.All()) do Add(RPF.Road.ZoneOf(p.map)) end
    local zones = RoadMap.ZoneChoices()
    if #zones > 0 then
        list[#list + 1] = { heading = true, label = "Every zone" }
        for _, z in ipairs(zones) do list[#list + 1] = z end
    end
    return list
end

-- A new place at map, x, y (where you are when left out). Returns it, or nil when there's no position.
function Places.Add(fields)
    fields = fields or {}
    local map, x, y = fields.map, fields.x, fields.y
    if not x and RPF.Road then map, x, y = RPF.Road.Position() end
    if not map or not x then return nil end
    local n = 1
    for _, p in ipairs(Places.All()) do n = math.max(n, (p.id or 0) + 1) end
    local place = { id = n, name = strtrim(tostring(fields.name or "A new place")):sub(1, 50), kind = fields.kind or "other",
        map = map, x = x, y = y, size = fields.size or 25 }
    table.insert(Places.All(), place)
    Changed()
    return place
end

function Places.Set(id, key, value)
    local place = Places.Get(id)
    if not place then return end
    if key == "name" then value = strtrim(tostring(value or "")):sub(1, 50); if value == "" then value = "A place" end end
    place[key] = value
    Changed()
end

function Places.Remove(id)
    local all = Places.All()
    for i, p in ipairs(all) do
        if p.id == id then
            table.remove(all, i)
            Changed()
            return
        end
    end
end

-- Where you are ------------------------------------------------------------------------------------------------

-- Yards between two points on a map (nil when the game doesn't give the map's size).
function Places.Distance(map, x1, y1, x2, y2)
    if not (C_Map and C_Map.GetMapWorldSize) then return nil end
    local ok, width, height = pcall(C_Map.GetMapWorldSize, map)
    if not ok or not width or width <= 0 or not height or height <= 0 then return nil end
    local dx, dy = (x1 - x2) * width, (y1 - y2) * height
    return math.sqrt(dx * dx + dy * dy)
end

local inside = {}   -- place id -> time() you entered it
Places.inside = inside

-- The places you're in now: { place, since }.
function Places.Here()
    local list = {}
    for _, p in ipairs(Places.All()) do
        if inside[p.id] then list[#list + 1] = { place = p, since = inside[p.id] } end
    end
    return list
end

-- How long you've been in a place (seconds), or nil when you're not in it.
function Places.StayedFor(id)
    return inside[id] and (time() - inside[id]) or nil
end

local Announce

-- Look where you are: entering and leaving places.
function Places.Check()
    local map, x, y
    if RPF.Road then map, x, y = RPF.Road.Position() end
    local flying = RPF.Road and RPF.Road.Flying and RPF.Road.Flying()
    local now = time()
    for _, p in ipairs(Places.All()) do
        local isIn = false
        if map and x and not flying and RPF.Road.ZoneOf(p.map) == map then
            local d = Places.Distance(map, x, y, p.x, p.y)
            isIn = d ~= nil and d <= (p.size or 25)
        end
        if isIn and not inside[p.id] then
            inside[p.id] = now
            RPF.Send("PLACE_ENTERED", p)
            Announce(p)
        elseif not isIn and inside[p.id] then
            inside[p.id] = nil
            RPF.Send("PLACE_LEFT", p)
        end
    end
    -- Places that were removed: you've left them.
    for id in pairs(inside) do
        if not Places.Get(id) then inside[id] = nil end
    end
end

RPF.Listen("DATA_READY", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(CHECK_EVERY, function() RPF.SafeCall("places", Places.Check) end)
    end
end)

-- Arriving: the place's name for a moment at the top of the screen.
local banner
Announce = function(place)
    if RPF.db.settings.placeBanner == false then return end
    if not banner then
        banner = CreateFrame("Frame", "RPForgePlaceBanner", UIParent)
        banner:SetSize(500, 50)
        banner:SetPoint("TOP", 0, -170)
        banner:SetFrameStrata("HIGH")
        banner.name = UI.Text(banner, "", 22, "accent", "CENTER")
        banner.name:SetPoint("TOP")
        banner.kind = UI.Text(banner, "", 12, "text", "CENTER")
        banner.kind:SetPoint("TOP", banner.name, "BOTTOM", 0, -4)
        banner.shownAt = 0
        banner:SetScript("OnUpdate", function(self)
            local age = GetTime() - self.shownAt
            if age > 4 then self:Hide() return end
            self:SetAlpha(age < 3 and 1 or (4 - age))
        end)
        banner:Hide()
    end
    banner.name:SetText(place.name)
    banner.kind:SetText(Places.KindName(place.kind))
    banner.shownAt = GetTime()
    banner:SetAlpha(1)
    banner:Show()
end
Places.Announce = function(place) Announce(place) end

-- The Places page ----------------------------------------------------------------------------------------------

local ROWS = 11
local page
local selected

local function Selected() return selected and Places.Get(selected) end

local function ZoneName(map)
    return RPF.RoadMap and RPF.RoadMap.Name(map) or ("Map " .. tostring(map))
end

local Render

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 324, -64)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e

    e.name = UI.Field(e, "NAME", 260, 50, function(text) if selected then Places.Set(selected, "name", text) end end)
    e.name:SetPoint("TOPLEFT", 0, 0)
    e.delete = UI.Button(e, "Delete", 80, 24)
    e.delete:SetPoint("TOPRIGHT", 0, -16)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        UI.ShowMenu(self, { { "Delete this place", function()
            Places.Remove(id)
            local first = Places.All()[1]
            selected = first and first.id
            Render()
        end }, { "Keep it", nil } })
    end)

    local kindLabel = UI.Text(e, "KIND", 10, "muted")
    kindLabel:SetPoint("TOPLEFT", 0, -54)
    e.kind = UI.MakeDropdown(UI.Button(e, "", 160, 24))
    e.kind:SetPoint("TOPLEFT", 0, -70)
    e.kind:SetScript("OnClick", function(self)
        local place = Selected()
        if not place then return end
        local items = {}
        for _, k in ipairs(Places.KINDS) do
            local kind = k[1]
            items[#items + 1] = { k[2], function() Places.Set(place.id, "kind", kind) end, checked = place.kind == kind }
        end
        UI.ShowMenu(self, items)
    end)

    local sizeLabel = UI.Text(e, "SIZE (YARDS FROM THE MIDDLE)", 10, "muted")
    sizeLabel:SetPoint("TOPLEFT", 180, -54)
    local choices = {}
    for _, size in ipairs(Places.SIZES) do choices[#choices + 1] = { size, tostring(size) } end
    e.size = UI.Segmented(e, choices, 52, function(size) if selected then Places.Set(selected, "size", size) end end)
    e.size:SetPoint("TOPLEFT", 180, -70)

    e.where = UI.Text(e, "", 11, "muted")
    e.where:SetPoint("TOPLEFT", 0, -108)
    e.where:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.moveHere = UI.Button(e, "Move it here", 110, 24)
    e.moveHere:SetPoint("TOPLEFT", 0, -128)
    e.moveHere:SetScript("OnClick", function()
        local place = Selected()
        local map, x, y = RPF.Road.Position()
        if not place or not x then
            e.problem:SetText("There's no map position here (inside a dungeon, or on a flight).")
            return
        end
        place.map, place.x, place.y = map, x, y
        Changed()
    end)
    UI.Tooltip(e.moveHere, "Move it here", "Put this place where you're standing.")
    e.movePick = UI.Button(e, "Move it on the map", 140, 24)
    e.movePick:SetPoint("LEFT", e.moveHere, "RIGHT", 8, 0)
    e.movePick:SetScript("OnClick", function()
        local place = Selected()
        if not place then return end
        local id = place.id
        RPF.RoadMap.OpenLarge(place.map, {}, { { kind = "stay", name = place.name, map = place.map, x = place.x, y = place.y } },
            nil, "Where is " .. place.name .. "?", { maps = Places.MapChoices(), onPick = function(m, x, y)
                local p = Places.Get(id)
                if p then p.map, p.x, p.y = m, x, y; Changed() end
            end })
    end)
    e.problem = UI.Text(e, "", 11, "bad")
    e.problem:SetPoint("TOPLEFT", 0, -158)
    -- A shop here (Vendors.lua): your items for sale while you're at this place.
    e.shop = UI.Button(e, "Shop", 70, 24)
    e.shop:SetPoint("LEFT", e.movePick, "RIGHT", 8, 0)
    e.shop:SetScript("OnClick", function() local place = Selected(); if place and RPF.Vendors then RPF.Vendors.EditStand(place) end end)
    UI.Tooltip(e.shop, "A shop here", "Sell your RP Forge items here for RP coins: while you're at this place, a Shop button shows.")

    -- The place on the map.
    e.snap = RPF.RoadMap.New(e)
    e.snap.showPlaces = false -- the place is already the dot
    e.snap:SetPoint("TOPLEFT", 0, -178)

    -- The rules that happen here (Forge > Rules).
    e.rulesLabel = UI.Text(e, "RULES HERE", 10, "muted")
    e.rulesLabel:SetPoint("BOTTOMLEFT", 0, 62)
    e.rules = {}
    for i = 1, 3 do
        local b = UI.Button(e, "", 140, 24)
        b:SetPoint("BOTTOMLEFT", (i - 1) * 146, 32)
        b:SetScript("OnClick", function(self) if self.rule then RPF.Rules.Open(self.rule.id) else RPF.Rules.Open() end end)
        b:SetScript("OnEnter", function(self)
            if not self.rule then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.rule.name, 1, 1, 1)
            GameTooltip:AddLine(RPF.Rules.Sentence(self.rule), 0.8, 0.8, 0.8, true)
            if not self.rule.on then GameTooltip:AddLine("Switched off.", 0.7, 0.7, 0.7) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        e.rules[i] = b
    end
    e.noRules = UI.Text(e, "None yet: things can happen when you arrive, stay, leave or do an emote here.", 11, "muted")
    e.noRules:SetPoint("BOTTOMLEFT", 0, 38)
    e.noRules:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.noRules:SetJustifyH("LEFT")
    e.noRules:SetWordWrap(false)
    e.newRule = UI.Button(e, "+ A rule here", 120, 24)
    e.newRule:SetPoint("BOTTOMLEFT", 0, 0)
    e.newRule:SetScript("OnClick", function(self)
        local place = Selected()
        if not place then return end
        local items = { { "An empty rule", function()
            local rule = RPF.Rules.New()
            rule.when.place = place.id
            RPF.Rules.Open(rule.id)
        end } }
        items[#items + 1] = "-"
        for _, t in ipairs(RPF.Rules.TEMPLATES) do
            items[#items + 1] = { t.name, function()
                local rule = RPF.Rules.New(t)
                rule.when.place = place.id
                RPF.Rules.Open(rule.id)
            end }
        end
        UI.ShowMenu(self, items)
    end)
    UI.Tooltip(e.newRule, "A rule here", "A new rule for this place: start empty or from a ready-made one.")
    RPF.RoadMap.ClickToEnlarge(e.snap, function() local p = Selected() return p and p.name end)
    e:Hide()
end

Render = function()
    if not page then return end
    local all = Places.All()
    for i, row in ipairs(page.rows) do
        local p = all[i]
        row:SetShown(p ~= nil)
        if p then
            row.id = p.id
            row.name:SetText(p.name .. (inside[p.id] and ("  " .. UI.ColorCode("good") .. "(you're here)|r") or ""))
            row.sub:SetText(Places.KindName(p.kind) .. "  -  " .. ZoneName(p.map) .. "  -  " .. p.size .. " yd")
            UI.Backdrop(row, p.id == selected and "selected" or "panel", p.id == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#all == 0)
    local place = Selected()
    local e = page.editor
    e:SetShown(place ~= nil)
    if not place then return end
    if not e.name.box:HasFocus() then e.name:SetValue(place.name) end
    e.kind.label:SetText(Places.KindName(place.kind))
    e.size:SetValue(place.size)
    local stayed = Places.StayedFor(place.id)
    e.where:SetText("In " .. ZoneName(place.map) .. (stayed and ("   " .. UI.ColorCode("good") .. "You're here, " .. (RPF.Road and RPF.Road.Duration(stayed) or "") .. "|r") or ""))
    e.problem:SetText("")
    local width = math.max(200, e:GetWidth())
    e.snap:Draw(place.map, {}, { { kind = "stay", name = place.name, where = ZoneName(place.map), at = 0, map = place.map, x = place.x, y = place.y } },
        width, math.max(120, e:GetHeight() - 178 - 90), true)
    -- Its rules: the first two (or three), then "N more".
    local rules = RPF.Rules and RPF.Rules.ForPlace(place) or {}
    e.noRules:SetShown(#rules == 0)
    for i, b in ipairs(e.rules) do
        local rule = rules[i]
        if i == 3 and #rules > 3 then
            b.rule = nil
            b.label:SetText((#rules - 2) .. " more...")
            b:Show()
        else
            b.rule = rule
            b:SetShown(rule ~= nil)
            if rule then
                local name = #rule.name > 18 and (rule.name:sub(1, 17) .. "...") or rule.name
                b.label:SetText(rule.on and name or (UI.ColorCode("muted") .. name .. "|r"))
            end
        end
    end
end

UI.RegisterPage({
    key = "places",
    title = "Places",
    section = "World",
    sectionOrder = 4,
    order = 10,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Places", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local here = UI.Button(frame, "+ Here", 70, 24, "primary")
        here:SetPoint("TOPLEFT", 150, -24)
        here:SetScript("OnClick", function()
            local place = Places.Add({ name = "A new place" })
            if not place then
                RPF.Print("there's no map position here (inside a dungeon, or on a flight).")
                return
            end
            selected = place.id
            Render()
            page.editor.name.box:SetFocus()
        end)
        UI.Tooltip(here, "A place here", "Save the spot where you're standing as a place.")
        local onMap = UI.Button(frame, "+ On the map", 110, 24)
        onMap:SetPoint("LEFT", here, "RIGHT", 6, 0)
        onMap:SetScript("OnClick", function()
            local map = RPF.Road.Position()
            if not map then
                RPF.Print("there's no map here to pick a spot on.")
                return
            end
            RPF.RoadMap.OpenLarge(map, {}, {}, nil, "Where is your new place?", { maps = Places.MapChoices(), onPick = function(m, x, y)
                local place = Places.Add({ name = "A new place", map = m, x = x, y = y })
                if place then
                    selected = place.id
                    UI.OpenWindow("places")
                    Render()
                end
            end })
        end)
        UI.Tooltip(onMap, "A place on the map", "Click where it is on the map.")
        page.banner = UI.Toggle(frame, "Show a place's name when I arrive", nil,
            function() return RPF.db.settings.placeBanner ~= false end,
            function(on) RPF.db.settings.placeBanner = on end)
        page.banner:SetPoint("TOPLEFT", 28, -60)
        page.banner:SetWidth(280)

        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -94 - (i - 1) * 44)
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
        page.empty = UI.Text(frame, "No places yet.\n\nStand somewhere and click + Here, or click + On the map. Give "
            .. "it a name, a kind and a size: RP Forge then knows when you arrive, stay and leave, and the rules "
            .. "(coming next) can make things happen there.", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -100)
        page.empty:SetWidth(272)
        BuildEditor(frame)
    end,
    onShow = function()
        page.banner:Refresh()
        if not Selected() then
            local first = Places.All()[1]
            selected = first and first.id
        end
        Render()
    end,
})

RPF.Listen("RULES_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("PLACES_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("PLACE_ENTERED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("PLACE_LEFT", function() if page and page:IsVisible() then Render() end end)

-- /rpf place Name: a place here.
RPF.AddCommand("place", "Save a place where you stand: /rpf place The Rusty Anvil", function(rest)
    local name = strtrim(tostring(rest or ""))
    local place = Places.Add({ name = name ~= "" and name or "A new place" })
    if not place then
        RPF.Print("there's no map position here (inside a dungeon, or on a flight).")
        return
    end
    RPF.Print("saved " .. place.name .. " here (" .. place.size .. " yards). Open Places to change it.")
end)
