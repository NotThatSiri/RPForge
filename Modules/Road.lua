-- RP Forge: your road (Journal part 5, 0.4), the activity tracker.
--
-- What happens on your travels, written down for you as it happens and shown in the Diary, a day at a
-- time, next to your own entries:
--   quest     took on a quest, saw it through, or laid it aside (how = "took" | "done" | "left")
--   level     reached a new level
--   death     fell (and where)
--   zone      set foot in a zone for the first time
--   place     came upon a named place in a zone for the first time
--   dungeon   went into a dungeon or raid
--   item      came by a notable item (rare or better)
--   group     joined a group, others joined, parted ways
--   person    wrote someone into your Journal (how = "added"), or ran into someone in it ("met")
--   flight    took a flight (from, to)
--   arrive    arrived at one of your own places (Places.lua)
--   gear      put on a piece of gear you hadn't worn before (new, old: item links)
--   note      an event you wrote yourself (text)
-- Any event can be edited (RoadEditor.lua): text replaces how it reads; at, where and map/x/y move it;
-- edited = true marks it. Events can be removed.
--
-- Each event also notes where on the map it happened (map = uiMapID, x and y from 0 to 1), and while you
-- travel RP Forge notes your path, a point every few steps: road.trails["2026-11-29"] = { { t, map, x, y } }.
-- Trails are kept for TRAIL_DAYS days.
--
-- Stays: each place you're in (a named spot, or the zone) is a visit, road.visits[day] = { { t, last,
-- place, zone, map, x, y, with = { [name] = seconds } } }; last moves on every few seconds while you're
-- there, so logging out ends it. Time together: road.together[day][name] = seconds grouped with them.
--
-- RPF.char.journal.road = { events = { { at, kind, ... }, ... }, visited = { [place] = true }, titles = {} }
-- Kept per character, on your computer, at most MAX_EVENTS (the oldest go first).
local _, RPF = ...
local Journal = RPF.Journal

local Road = {}
RPF.Road = Road

local MAX_EVENTS = 3000
local NOTABLE_QUALITY = 3 -- rare
local SAME_DUNGEON = 3 * 3600 -- going back into the same dungeon within this is the same visit
local MET_AGAIN = 2 * 3600     -- running into the same person again within this isn't news
local TRAIL_EVERY = 5          -- seconds between looks at where you are
local TRAIL_STEP = 0.004       -- how far (in map widths) you move before a new point
local TRAIL_POINTS = 3000      -- points kept for a day
local TRAIL_DAYS = 60

local function Plain(value)
    if value == nil or RPF.IsSecret(value) then return nil end
    return value
end

local function Store()
    if not RPF.char then return nil end
    RPF.char.journal = RPF.char.journal or {}
    local road = RPF.char.journal.road or {}
    RPF.char.journal.road = road
    road.events = road.events or {}
    road.visited = road.visited or {}
    road.titles = road.titles or {}
    road.trails = road.trails or {}
    road.lastMet = road.lastMet or {}
    road.gearSeen = road.gearSeen or {}
    road.visits = road.visits or {}
    road.together = road.together or {}
    return road
end

function Road.On() return RPF.db.settings.journalRoad ~= false end

-- On a flight path now. Nothing about places is noted in the air: not the path, stays or discoveries
-- (flying over a farm isn't coming upon it), only the flight itself.
function Road.Flying() return UnitOnTaxi ~= nil and UnitOnTaxi("player") == true end

-- Where you are on the map: uiMapID, x, y (x and y rounded, 0 to 1). nil inside places without a map
-- position, or when the game hides it.
local function Round(v) return math.floor(v * 1000 + 0.5) / 1000 end
-- The whole zone a map belongs to. Towns, caves and mines can have their own close-up maps (map types
-- beyond 3, "zone"); this climbs to the zone around them.
local ZONE = 3
function Road.ZoneOf(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return map end
    local seen = 0
    while seen < 6 do
        local ok, info = pcall(C_Map.GetMapInfo, map)
        if not ok or not info or not info.mapType or info.mapType <= ZONE then return map end
        local parent = info.parentMapID
        if not parent or parent == 0 then return map end
        map = parent
        seen = seen + 1
    end
    return map
end

-- A position on a close-up map moved onto its zone's map: zone, x, y. Unchanged when it can't be.
function Road.ToZone(map, x, y)
    local zone = Road.ZoneOf(map)
    if zone == map or not x or not (C_Map and C_Map.GetMapRectOnMap) then return map, x, y end
    local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, map, zone)
    if not ok or type(minX) ~= "number" or type(maxX) ~= "number" or maxX <= minX or maxY <= minY then
        return map, x, y
    end
    return zone, Round(minX + x * (maxX - minX)), Round(minY + y * (maxY - minY))
end

local function XY(map)
    local okPos, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not okPos or not pos or RPF.IsSecret(pos) or not pos.GetXY then return nil end
    local okXY, x, y = pcall(pos.GetXY, pos)
    x, y = Plain(x), Plain(y)
    if not okXY or type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
    return Round(x), Round(y)
end

-- Is this a zone's map (or a dungeon's), and not a continent's or the world's? Those are too far out to
-- show a road on (the game gives them on flights and loading screens).
function Road.IsZoneMap(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return map ~= nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if not ok or not info or not info.mapType then return true end
    return info.mapType >= ZONE
end

-- Where you are, on the whole zone's map. nil on a continent's or the world's map.
function Road.Position()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and Plain(map) or nil
    if type(map) ~= "number" then return nil end
    local zone = Road.ZoneOf(map)
    if not Road.IsZoneMap(zone) then return nil end
    local x, y = XY(zone)
    if x then return zone, x, y end
    x, y = XY(map)
    if not x then return zone end
    return Road.ToZone(map, x, y)
end

-- Add an event now.
function Road.Record(kind, data)
    local road = Store()
    if not road or not Road.On() then return nil end
    local event = data or {}
    event.kind = kind
    event.at = event.at or time()
    event.where = event.where or Journal.Here()
    if event.map == nil then event.map, event.x, event.y = Road.Position() end
    road.events[#road.events + 1] = event
    while #road.events > MAX_EVENTS do table.remove(road.events, 1) end
    RPF.Send("ROAD_CHANGED", event)
    return event
end

function Road.Events()
    local road = Store()
    return road and road.events or {}
end

-- Words ------------------------------------------------------------------------------------------------
-- In your character's voice, first person.

function Road.Line(event)
    if type(event.text) == "string" and event.text ~= "" then return event.text end
    local kind = event.kind
    if kind == "quest" then
        local title = event.title or "a task"
        if event.how == "done" then return "Saw it through: " .. title .. "." end
        if event.how == "left" then return "Laid it aside: " .. title .. "." end
        return "Took on a task: " .. title .. "."
    elseif kind == "level" then
        return "Grew stronger, and reached level " .. tostring(event.level) .. "."
    elseif kind == "death" then
        return "Fell" .. (event.where and (" at " .. event.where) or "") .. ", and rose again."
    elseif kind == "zone" then
        return "Set foot in " .. tostring(event.name) .. " for the first time."
    elseif kind == "place" then
        return "Came upon " .. tostring(event.name) .. "."
    elseif kind == "dungeon" then
        return "Ventured into " .. tostring(event.name) .. "."
    elseif kind == "item" then
        return "Came by " .. tostring(event.link or event.name) .. (event.count and event.count > 1 and (" x" .. event.count) or "") .. "."
    elseif kind == "stay" then
        return "Stayed at " .. tostring(event.name) .. (event.seconds and (", " .. Road.Duration(event.seconds)) or "") .. "."
    elseif kind == "arrive" then
        return "Arrived at " .. tostring(event.name) .. "."
    elseif kind == "flight" then
        return "Flew to " .. tostring(event.to) .. (event.from and (" from " .. event.from) or "") .. "."
    elseif kind == "gear" then
        if event.old then return "My " .. tostring(event.old) .. " made way for " .. tostring(event.new) .. "." end
        return "Put on " .. tostring(event.new) .. "."
    elseif kind == "person" then
        local who = RPF.Relationships and RPF.Relationships.Shown(event.name) or tostring(event.name)
        if event.how == "added" then return "Wrote " .. who .. " into my Journal." end
        return "Ran into " .. who .. "."
    elseif kind == "group" then
        local who = Road.Names(event.people)
        if event.how == "others" then
            return (who or "Someone") .. " joined us."
        elseif event.how == "left" then
            if event.raid then return "Left the raid." end
            return who and ("Parted ways with " .. who .. ".") or "Went my own way again."
        end
        if event.raid then
            return "Joined a raid" .. (event.people and #event.people > 0 and (" of " .. (#event.people + 1)) or "") .. "."
        end
        return who and ("Joined a group with " .. who .. ".") or "Joined a group."
    end
    return tostring(kind)
end

-- "Kiri", "Kiri and Bram", "Kiri, Bram and Tova", "Kiri, Bram, Tova, Sela, Ash and 3 others"; their
-- roleplay names when RP Forge knows them. nil for nobody.
function Road.Names(names)
    if type(names) ~= "table" or #names == 0 then return nil end
    local shown = {}
    for i = 1, math.min(#names, 5) do
        shown[i] = RPF.Relationships and RPF.Relationships.Shown(names[i]) or names[i]
    end
    if #names > 5 then return table.concat(shown, ", ") .. " and " .. (#names - 5) .. " others" end
    if #shown == 1 then return shown[1] end
    return table.concat(shown, ", ", 1, #shown - 1) .. " and " .. shown[#shown]
end

-- A short summary of a day's events: "3 quests, 2 places, level 12".
function Road.Summary(events)
    local quests, places, items, deaths, dungeons, level, groups, people = 0, 0, 0, 0, 0, nil, 0, 0
    local flights, gear = 0, 0
    for _, e in ipairs(events) do
        if e.kind == "group" then
            if e.how == "joined" then groups = groups + 1 end
        elseif e.kind == "person" then
            people = people + 1
        elseif e.kind == "quest" then quests = quests + 1
        elseif e.kind == "zone" or e.kind == "place" then places = places + 1
        elseif e.kind == "item" then items = items + 1
        elseif e.kind == "flight" then flights = flights + 1
        elseif e.kind == "gear" then gear = gear + 1
        elseif e.kind == "death" then deaths = deaths + 1
        elseif e.kind == "dungeon" then dungeons = dungeons + 1
        elseif e.kind == "level" then level = math.max(level or 0, e.level or 0) end
    end
    local parts = {}
    local function Count(n, one, many) if n > 0 then parts[#parts + 1] = n .. " " .. (n == 1 and one or many) end end
    Count(quests, "quest", "quests")
    Count(places, "new place", "new places")
    Count(people, "meeting", "meetings")
    Count(flights, "flight", "flights")
    Count(gear, "new piece of gear", "new pieces of gear")
    Count(groups, "group", "groups")
    Count(dungeons, "dungeon", "dungeons")
    Count(items, "find", "finds")
    Count(deaths, "fall", "falls")
    if level then parts[#parts + 1] = "level " .. level end
    return table.concat(parts, ", ")
end

-- Days ---------------------------------------------------------------------------------------------------

function Road.DayKey(when) return date("%Y-%m-%d", when) end

-- The road by day, newest first: { { day = "2026-11-29", at = latest time, events = { oldest first } } }.
function Road.Days()
    local byDay, days = {}, {}
    for _, event in ipairs(Road.Events()) do
        local key = Road.DayKey(event.at or 0)
        local day = byDay[key]
        if not day then
            day = { day = key, at = 0, events = {} }
            byDay[key] = day
            days[#days + 1] = day
        end
        day.events[#day.events + 1] = event
        day.at = math.max(day.at, event.at or 0)
    end
    -- In time order; things from the same moment keep the order they happened in.
    for _, day in ipairs(days) do
        local order = {}
        for i, e in ipairs(day.events) do order[e] = i end
        table.sort(day.events, function(a, b)
            if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) < (b.at or 0) end
            return order[a] < order[b]
        end)
    end
    table.sort(days, function(a, b) return a.at > b.at end)
    return days
end

function Road.Day(key)
    for _, day in ipairs(Road.Days()) do
        if day.day == key then return day end
    end
    return nil
end

-- Quests ---------------------------------------------------------------------------------------------------

local function QuestTitle(id)
    if not id then return nil end
    local road = Store()
    local title
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
        if ok then title = Plain(t) end
    end
    if not title and C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetInfo then
        local ok, index = pcall(C_QuestLog.GetLogIndexForQuestID, id)
        local info = ok and index and C_QuestLog.GetInfo(index)
        title = info and Plain(info.title)
    end
    if not title and GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, (GetNumQuestLogEntries() or 0) do
            local t, _, _, header, _, _, _, questID = GetQuestLogTitle(i)
            if not header and questID == id then title = Plain(t) break end
        end
    end
    if type(title) == "string" and title ~= "" then
        if road then road.titles[id] = title end
        return title
    end
    return road and road.titles[id] or nil
end
Road.QuestTitle = QuestTitle

local turnedIn = {} -- questID -> GetTime(), to tell turning in from laying aside

local function QuestId(a, b)
    return tonumber(Plain(b)) or tonumber(Plain(a))
end

RPF.OnEvent("QUEST_ACCEPTED", function(a, b)
    local id = QuestId(a, b)
    if not id then return end
    Road.Record("quest", { how = "took", id = id, title = QuestTitle(id) })
end)

RPF.OnEvent("QUEST_TURNED_IN", function(id)
    id = tonumber(Plain(id))
    if not id then return end
    turnedIn[id] = GetTime()
    Road.Record("quest", { how = "done", id = id, title = QuestTitle(id) })
end)

-- Removed from the log without being turned in (that comes just before or after): laid aside.
RPF.OnEvent("QUEST_REMOVED", function(id)
    id = tonumber(Plain(id))
    if not id then return end
    local title = QuestTitle(id)
    C_Timer.After(1, function()
        if turnedIn[id] and GetTime() - turnedIn[id] < 5 then return end
        Road.Record("quest", { how = "left", id = id, title = title })
    end)
end)

-- Levels and falls -------------------------------------------------------------------------------------------

RPF.OnEvent("PLAYER_LEVEL_UP", function(level)
    level = tonumber(Plain(level))
    if level then Road.Record("level", { level = level }) end
end)

RPF.OnEvent("PLAYER_DEAD", function() Road.Record("death") end)

-- Places and dungeons ------------------------------------------------------------------------------------------

local function InDungeon()
    if not IsInInstance then return nil end
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
    local name = GetInstanceInfo and Plain((GetInstanceInfo()))
    return name or Plain(GetRealZoneText and GetRealZoneText())
end

-- First visits. The first time RP Forge runs for a character, where you stand doesn't count as new.
local function CheckPlace()
    local road = Store()
    if not road or Road.Flying() then return end
    local dungeon = InDungeon()
    if dungeon then
        if road.lastDungeon ~= dungeon or time() - (road.lastDungeonAt or 0) > SAME_DUNGEON then
            Road.Record("dungeon", { name = dungeon, where = dungeon })
        end
        road.lastDungeon, road.lastDungeonAt = dungeon, time()
        Road.Visit(dungeon, dungeon)
        return
    end
    local zone = GetRealZoneText and Plain(GetRealZoneText())
    local sub = GetSubZoneText and Plain(GetSubZoneText())
    if type(zone) ~= "string" or zone == "" then return end
    -- (New places come from the game's "Discovered ..." message, below; this only follows where you are.)
    road.visited[zone] = true
    road.seeded = true
    -- In one of your places (Places.lua): the stay is there, by your name for it.
    local mine = Road.MyPlaceHere and Road.MyPlaceHere()
    if mine then
        Road.Visit(mine.name, zone)
    elseif type(sub) == "string" and sub ~= "" and sub ~= zone then
        Road.Visit(sub, zone)
    else
        Road.Visit(zone, zone)
    end
end
Road.CheckPlace = CheckPlace

RPF.OnEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, CheckPlace) end)

-- Discoveries --------------------------------------------------------------------------------------------------
-- The game says "Discovered Goldshire" (with experience, below the top level) the first time a character
-- ever reaches a place, also before RP Forge was installed. That's the only "first time" RP Forge
-- trusts: a level 37 walking back into Elwynn Forest discovers nothing, so nothing is written.

local discoverPatterns
local function DiscoverPatterns()
    if discoverPatterns then return discoverPatterns end
    discoverPatterns = {}
    for _, key in ipairs({ "ERR_ZONE_EXPLORED_XP", "ERR_ZONE_EXPLORED" }) do
        local format = _G[key]
        if type(format) == "string" and format ~= "" then
            local pattern = format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "%%d+")
            discoverPatterns[#discoverPatterns + 1] = "^" .. pattern .. "$"
        end
    end
    if #discoverPatterns == 0 then discoverPatterns = { "^Discovered (.+): %d+ experience gained$", "^Discovered (.+)$" } end
    return discoverPatterns
end

-- The zone you're in, from its map (never a building's name): its name, and how many of its areas you've
-- explored (the game's count). nil when the map isn't a zone's (a continent's, as on flights).
local function ZoneNow()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and C_MapExplorationInfo
        and C_MapExplorationInfo.GetExploredMapTextures) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and Plain(map) or nil
    if not map then return nil end
    local zone = Road.ZoneOf(map)
    local okInfo, info = pcall(C_Map.GetMapInfo, zone)
    if not okInfo or not info or info.mapType ~= ZONE or type(info.name) ~= "string" then return nil end
    local okAreas, areas = pcall(C_MapExplorationInfo.GetExploredMapTextures, zone)
    if not okAreas or type(areas) ~= "table" then return nil end
    local n = 0
    for _, area in ipairs(areas) do if not area.isShownByMouseOver then n = n + 1 end end
    return info.name, n
end

-- A "Discovered ..." message: the place, and the zone too when it's the first place you found there.
function Road.Discovered(message)
    message = Plain(message)
    if type(message) ~= "string" then return end
    local name
    for _, pattern in ipairs(DiscoverPatterns()) do
        name = message:match(pattern)
        if name then break end
    end
    if not name or Road.Flying() then return end
    local mapZone, explored = ZoneNow()
    local zone = mapZone or (GetRealZoneText and Plain(GetRealZoneText()))
    if type(zone) ~= "string" or zone == "" then zone = name end
    -- The first place you find in a zone: the zone is new too.
    if mapZone and explored <= 1 then
        Road.Record("zone", { name = mapZone, where = mapZone })
    end
    if name ~= zone then Road.Record("place", { name = name, where = name .. ", " .. zone }) end
end

RPF.OnEvent("UI_INFO_MESSAGE", function(_, message) Road.Discovered(message) end)
RPF.OnEvent("ZONE_CHANGED_NEW_AREA", CheckPlace)
RPF.OnEvent("ZONE_CHANGED", CheckPlace)
RPF.OnEvent("ZONE_CHANGED_INDOORS", CheckPlace)

-- Notable items ----------------------------------------------------------------------------------------------
-- From your own loot messages ("You receive loot: [Item]."), when the item is rare or better.

local SELF_FORMATS = { "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE" }

local function IsMine(text)
    for _, key in ipairs(SELF_FORMATS) do
        local format = _G[key]
        local prefix = type(format) == "string" and format:match("^(.-)%%s")
        if prefix and prefix ~= "" and text:sub(1, #prefix) == prefix then return true end
    end
    return false
end

local QUALITY_COLOURS = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

local function Quality(link)
    if C_Item and C_Item.GetItemQualityByID then
        local ok, q = pcall(C_Item.GetItemQualityByID, link)
        if ok and type(q) == "number" then return q end
    end
    if GetItemInfo then
        local ok, _, _, q = pcall(GetItemInfo, link)
        if ok and type(q) == "number" then return q end
    end
    local colour = link:match("|c%x%x(%x%x%x%x%x%x)")
    return colour and QUALITY_COLOURS[strlower(colour)] or 1
end

function Road.Loot(text)
    text = Plain(text)
    if type(text) ~= "string" or not IsMine(text) then return end
    local link = text:match("|c%x+|Hitem:.-|h.-|h|r") or text:match("|Hitem:.-|h.-|h")
    if not link then return end
    -- Remember that you got it (for new gear: only what you got is new).
    local road = Store()
    local id = tonumber(link:match("item:(%d+)"))
    if road and id then
        road.acquired = road.acquired or {}
        road.acquired[id] = time()
    end
    if Quality(link) < NOTABLE_QUALITY then return end
    local count = tonumber(text:match("|h|r?x(%d+)") or text:match("x(%d+)%.?%s*$"))
    Road.Record("item", { link = link, name = link:match("|h%[(.-)%]|h"), count = count })
end
RPF.OnEvent("CHAT_MSG_LOOT", function(text) Road.Loot(text) end)

-- Groups ------------------------------------------------------------------------------------------------------
-- Joining a group (with whom), others joining it (a few seconds' worth on one line), and parting ways.
-- Logging in or a /reload while grouped isn't joining: the group is noted quietly first.

local party          -- names in your group now (not you), or nil when you're not in one
local partyRaid = false
local ready = false   -- set a few seconds after logging in
local joining = false
local newcomers, flushing = {}, false

local function GroupNow()
    if not (IsInGroup and IsInGroup()) then return nil end
    local raid = IsInRaid and IsInRaid() or false
    local units = {}
    if raid then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
    else
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    local names, me = {}, RPF.Sharing.MergedName("player")
    for _, unit in ipairs(units) do
        local name = Journal.NameOfUnit(unit)
        if name and name ~= me then names[#names + 1] = name end
    end
    return names, raid
end

function Road.GroupNames() return (GroupNow()) end

local function AsSet(list)
    local set = {}
    for _, name in ipairs(list or {}) do set[name] = true end
    return set
end

local function FlushNewcomers()
    flushing = false
    if #newcomers == 0 or not party then newcomers = {} return end
    Road.Record("group", { how = "others", people = newcomers })
    newcomers = {}
end

local function GroupChanged()
    if not ready then return end
    local names, raid = GroupNow()
    if not names then
        if party then
            local list = {}
            for name in pairs(party) do list[#list + 1] = name end
            table.sort(list)
            Road.Record("group", { how = "left", people = list, raid = partyRaid or nil })
        end
        party, joining, newcomers = nil, false, {}
        return
    end
    if not party then
        -- Just joined: wait a moment for the names to arrive.
        if joining then return end
        joining = true
        C_Timer.After(2, function()
            joining = false
            local now, nowRaid = GroupNow()
            if not now then return end
            party, partyRaid = AsSet(now), nowRaid
            Road.Record("group", { how = "joined", people = now, raid = nowRaid or nil })
        end)
        return
    end
    -- Already grouped: who's new? (Not counted in raids: too many.)
    partyRaid = raid
    for _, name in ipairs(names) do
        if not party[name] and not raid then newcomers[#newcomers + 1] = name end
    end
    party = AsSet(names)
    if #newcomers > 0 and not flushing then
        flushing = true
        C_Timer.After(5, FlushNewcomers)
    end
end
Road.GroupChanged = GroupChanged

RPF.OnEvent("GROUP_ROSTER_UPDATE", GroupChanged)
RPF.OnEvent("PLAYER_ENTERING_WORLD", function()
    ready = false
    C_Timer.After(3, function()
        local names, raid = GroupNow()
        party, partyRaid = names and AsSet(names) or nil, raid or false
        ready = true
    end)
end)

-- /rpf road: what your road has, to check it's working.
RPF.AddCommand("road", "Show the last things on your road", function()
    local events = Road.Events()
    if not Road.On() then RPF.Print("your road is turned off (Keep my road, at the top of the Diary).") end
    RPF.Print("your road has " .. #events .. (#events == 1 and " thing" or " things") .. " on it.")
    for i = math.max(1, #events - 4), #events do
        local e = events[i]
        RPF.Print(date("%d %b %H:%M", e.at or 0) .. "  " .. Road.Line(e))
    end
end)

-- People ---------------------------------------------------------------------------------------------------------
-- Writing someone into your Journal, and running into people in it (their nameplate, pointing at them,
-- targeting them). Joining a group with them is already on the road as the group.

RPF.Listen("JOURNAL_ADDED", function(name)
    local road = Store()
    if road then road.lastMet[name] = time() end
    Road.Record("person", { how = "added", name = name })
end)

RPF.Listen("JOURNAL_SEEN", function(name, how)
    local road = Store()
    if not road or how == "group" then
        if road then road.lastMet[name] = time() end
        return
    end
    if road.lastMet[name] and time() - road.lastMet[name] < MET_AGAIN then return end
    road.lastMet[name] = time()
    Road.Record("person", { how = "met", name = name })
end)

-- The trail ------------------------------------------------------------------------------------------------------

function Road.Trail(dayKey)
    local road = Store()
    return road and road.trails[dayKey] or {}
end

function Road.SampleTrail()
    local road = Store()
    if not road or not Road.On() or Road.Flying() then return end
    if IsInInstance then
        local inside = IsInInstance()
        if inside then return end
    end
    local map, x, y = Road.Position()
    if not x then return end
    local key = Road.DayKey(time())
    local trail = road.trails[key]
    if not trail then
        trail = {}
        road.trails[key] = trail
    end
    local last = trail[#trail]
    if last and last[2] == map and math.abs(last[3] - x) + math.abs(last[4] - y) < TRAIL_STEP then return end
    trail[#trail + 1] = { time(), map, x, y }
    while #trail > TRAIL_POINTS do table.remove(trail, 1) end
end

-- Old trails go (the events stay).
function Road.PruneTrails()
    local road = Store()
    if not road then return end
    local oldest = Road.DayKey(time() - TRAIL_DAYS * 86400)
    for key in pairs(road.trails) do
        if key < oldest then road.trails[key] = nil end
    end
end

RPF.Listen("DATA_READY", function()
    Road.PruneTrails()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(TRAIL_EVERY, function()
            RPF.SafeCall("road trail", Road.SampleTrail)
            RPF.SafeCall("road tick", Road.Tick)
        end)
    end
end)

-- Stays and time together ----------------------------------------------------------------------------------------

local MIN_STAY = 2 * 60   -- shorter visits are passing through
local MAX_TICK = 15       -- a longer gap between ticks (a loading screen, a freeze) counts as this
local current             -- the visit you're in now
local lastTick

-- You're in a place now (called when the place changes). A new visit, unless it's the one you're in.
function Road.Visit(place, zone)
    local road = Store()
    if not road or not Road.On() or not place then return end
    local now = time()
    local key = Road.DayKey(now)
    if current and current.place == place and current.zone == zone and Road.DayKey(current.t) == key then
        current.last = now
        return
    end
    road.visits[key] = road.visits[key] or {}
    local map, x, y = Road.Position()
    current = { t = now, last = now, place = place, zone = zone, map = map, x = x, y = y, with = {} }
    table.insert(road.visits[key], current)
end

-- Every few seconds: the visit goes on, and the time with the people in your group adds up.
function Road.Tick()
    local road = Store()
    local now = time()
    local gap = lastTick and (now - lastTick) or 0
    local elapsed = math.min(gap, MAX_TICK)
    lastTick = now
    if not road or not Road.On() or elapsed <= 0 then return end
    -- A long gap (the computer slept): the stay before it ends there, and a new one starts now.
    if current and gap > 120 then
        local place, zone = current.place, current.zone
        current = nil
        Road.Visit(place, zone)
    end
    -- Past midnight: the stay goes on in the new day.
    if current and Road.DayKey(current.t) ~= Road.DayKey(now) then
        local place, zone = current.place, current.zone
        current = nil
        Road.Visit(place, zone)
    end
    -- In the air: the stay before ends at take-off (a new one starts after landing).
    if Road.Flying() then current = nil end
    if current then
        current.last = now
        if not current.x then current.map, current.x, current.y = Road.Position() end
    end
    if Road.CheckFlight then Road.CheckFlight() end
    local names = Road.GroupNames and Road.GroupNames() or nil
    if names and #names > 0 then
        local key = Road.DayKey(now)
        road.together[key] = road.together[key] or {}
        local day = road.together[key]
        for _, name in ipairs(names) do
            day[name] = (day[name] or 0) + elapsed
            if current then current.with[name] = (current.with[name] or 0) + elapsed end
        end
    end
end

-- A day's stays, in order: { { place, zone, t, seconds, map, x, y, with = { { name, seconds } } } }.
-- Short visits (passing through) are left out, unless a zone has nothing but short ones (walking round a
-- city): then they're one stay in the zone. The same place either side of a short pass is one stay.
function Road.Stays(dayKey)
    local road = Store()
    local visits = road and road.visits[dayKey] or {}
    local function Seconds(v) return math.max(0, (v.last or v.t) - v.t) end

    -- First, by zone: within a run of visits in the same zone, the ones of two minutes or more are stays of
    -- their own. When none is (walking round a city's districts), the short ones together are one stay in
    -- the zone, if they add up to two minutes.
    local items = {}
    local i = 1
    while i <= #visits do
        local zone = visits[i].zone
        local j = i
        while visits[j + 1] and visits[j + 1].zone == zone do j = j + 1 end
        local long, total, first, with = false, 0, nil, {}
        for k = i, j do
            local v = visits[k]
            local seconds = Seconds(v)
            if seconds >= MIN_STAY then
                long = true
                items[#items + 1] = { v = v, place = v.place, seconds = seconds }
            else
                total = total + seconds
                first = first or v
                for name, sec in pairs(v.with or {}) do with[name] = (with[name] or 0) + sec end
            end
        end
        if not long and total >= MIN_STAY and first then
            items[#items + 1] = { v = first, place = zone, seconds = total, with = with }
        end
        i = j + 1
    end

    -- Then the same place twice in a row (with a short pass elsewhere between) is one stay.
    local stays = {}
    for _, item in ipairs(items) do
        local v = item.v
        local prev = stays[#stays]
        if prev and prev.place == item.place and prev.zone == v.zone then
            prev.seconds = prev.seconds + item.seconds
            for name, sec in pairs(item.with or v.with or {}) do prev.withSet[name] = (prev.withSet[name] or 0) + sec end
        else
            local withSet = {}
            for name, sec in pairs(item.with or v.with or {}) do withSet[name] = sec end
            stays[#stays + 1] = { place = item.place, zone = v.zone, t = v.t, seconds = item.seconds, map = v.map, x = v.x,
                y = v.y, withSet = withSet }
        end
    end
    for _, stay in ipairs(stays) do
        stay.with = {}
        for name, sec in pairs(stay.withSet) do stay.with[#stay.with + 1] = { name = name, seconds = sec } end
        table.sort(stay.with, function(a, b) return a.seconds > b.seconds end)
        stay.withSet = nil
    end
    return stays
end

-- Who you were with that day, longest first: { { name, seconds } }.
function Road.Together(dayKey)
    local road = Store()
    local list = {}
    for name, sec in pairs(road and road.together[dayKey] or {}) do list[#list + 1] = { name = name, seconds = sec } end
    table.sort(list, function(a, b) return a.seconds > b.seconds end)
    return list
end

-- "a moment", "12 min", "1 h", "5 h 38 min".
function Road.Duration(seconds)
    local minutes = math.floor((seconds or 0) / 60 + 0.5)
    if minutes < 1 then return "a moment" end
    if minutes < 60 then return minutes .. " min" end
    local hours, rest = math.floor(minutes / 60), minutes % 60
    return hours .. " h" .. (rest > 0 and (" " .. rest .. " min") or "")
end

-- Old visits go with the trails (the together totals are small and stay).
local prune = Road.PruneTrails
function Road.PruneTrails()
    prune()
    local road = Store()
    if not road then return end
    local oldest = Road.DayKey(time() - 60 * 86400)
    for key in pairs(road.visits) do
        if key < oldest then road.visits[key] = nil end
    end
end

-- Flights ---------------------------------------------------------------------------------------------------------
-- On a flight path the game says you're on a taxi (UnitOnTaxi). RP Forge looks every few seconds (from the
-- road's tick) and when the game takes or gives back control of your character, so a flight is caught
-- either way. The destination you pick at the flight master is remembered for when you land.

local flying, flightFrom, flightTo = false, nil, nil

local function OnTaxi() return UnitOnTaxi and UnitOnTaxi("player") == true end

-- Called on the tick and the control events: notices a flight starting and landing.
function Road.CheckFlight()
    if not flying and OnTaxi() then
        flying = true
        flightFrom = Journal.Here()
    elseif flying and not OnTaxi() then
        flying = false
        local from, to = flightFrom, flightTo
        flightFrom, flightTo = nil, nil
        -- A moment after landing, so the zone is the new one.
        C_Timer.After(1, function()
            local zone = GetRealZoneText and Plain(GetRealZoneText())
            if type(zone) ~= "string" or zone == "" then return end
            -- "Stormwind, Elwynn" (the flight master's name for it) when known, else the zone.
            Road.Record("flight", { from = from, to = to or zone, zone = zone })
        end)
    end
end

RPF.OnEvent("PLAYER_CONTROL_LOST", function() C_Timer.After(1, Road.CheckFlight) end)
RPF.OnEvent("PLAYER_CONTROL_GAINED", function() C_Timer.After(1, Road.CheckFlight) end)

-- The destination picked at the flight master.
RPF.Listen("DATA_READY", function()
    if hooksecurefunc and TakeTaxiNode then
        hooksecurefunc("TakeTaxiNode", function(index)
            local name = TaxiNodeName and Plain(TaxiNodeName(index))
            if type(name) == "string" and name ~= "" then flightTo = name end
        end)
    end
end)

-- Gear --------------------------------------------------------------------------------------------------------------
-- Putting on a piece you've never worn before (uncommon or better). Swapping between pieces you already have
-- isn't news, and neither is what you wear when you log in.

local GEAR_QUALITY = 2
local worn = {}       -- slot -> item link now
local gearReady = false

local function ItemId(link) return tonumber(tostring(link or ""):match("item:(%d+)")) end

local function NoteGear(silently)
    local road = Store()
    for slot = 1, 19 do
        local link = GetInventoryItemLink and Plain(GetInventoryItemLink("player", slot)) or nil
        worn[slot] = link
        local id = ItemId(link)
        if road and id and silently then road.gearSeen[id] = true end
    end
end

RPF.OnEvent("PLAYER_ENTERING_WORLD", function()
    gearReady = false
    C_Timer.After(3, function()
        NoteGear(true)
        gearReady = true
    end)
end)

-- What you got long ago is forgotten (a month), so the list stays small.
RPF.Listen("DATA_READY", function()
    local road = Store()
    if not road or not road.acquired then return end
    local oldest = time() - 30 * 86400
    for id, at in pairs(road.acquired) do
        if at < oldest then road.acquired[id] = nil end
    end
end)

RPF.OnEvent("PLAYER_EQUIPMENT_CHANGED", function(slot)
    local road = Store()
    slot = tonumber(Plain(slot))
    if not gearReady or not road or not slot or slot < 1 or slot > 19 or slot == 4 then return end -- (4: the shirt)
    local old = worn[slot]
    local link = GetInventoryItemLink and Plain(GetInventoryItemLink("player", slot)) or nil
    worn[slot] = link
    local id = ItemId(link)
    if not id or link == old then return end
    local seen = road.gearSeen[id]
    road.gearSeen[id] = true
    local oldId = ItemId(old)
    if oldId then road.gearSeen[oldId] = true end
    if seen or Quality(link) < GEAR_QUALITY then return end
    -- Only gear you got since RP Forge has been there: an old helm from your bags isn't new.
    if not (road.acquired and road.acquired[id]) then return end
    Road.Record("gear", { new = link, old = old })
end)

-- Editing your road -----------------------------------------------------------------------------------------------

local function Changed(event) RPF.Send("ROAD_CHANGED", event) end

-- Where an event is in the list, or nil.
function Road.IndexOf(event)
    for i, e in ipairs(Road.Events()) do
        if e == event then return i end
    end
    return nil
end

-- Put an event in the list by its time (the list is in the order things happened).
local function Insert(event)
    local events = Road.Events()
    local at = event.at or 0
    local i = #events
    while i > 0 and (events[i].at or 0) > at do i = i - 1 end
    table.insert(events, i + 1, event)
end

-- An event of your own: { at, text, where, map, x, y }.
function Road.AddNote(fields)
    local road = Store()
    if not road then return nil end
    local event = { kind = "note", custom = true, at = fields.at or time(), text = fields.text, where = fields.where,
        map = fields.map, x = fields.x, y = fields.y }
    Insert(event)
    Changed(event)
    return event
end

-- Change an event: any of at, text, where, map, x, y. (A changed time moves it in the list.)
function Road.Update(event, fields)
    local index = Road.IndexOf(event)
    if not index then return end
    for key, value in pairs(fields) do
        if value == false then event[key] = nil else event[key] = value end
    end
    event.edited = true
    if fields.at then
        table.remove(Road.Events(), index)
        Insert(event)
    end
    Changed(event)
end

function Road.Remove(event)
    local index = Road.IndexOf(event)
    if not index then return end
    table.remove(Road.Events(), index)
    Changed(event)
end

-- Your places --------------------------------------------------------------------------------------------------
-- Arriving at one of your places goes on your road, and while you're there your stay is named after it.

local ARRIVE_AGAIN = 15 * 60 -- stepping out and back in within this isn't arriving again
local arrived = {}           -- place id -> time() you last arrived

-- The place of yours you're in now (the smallest, when you're in more than one), or nil.
function Road.MyPlaceHere()
    if not RPF.Places then return nil end
    local best
    for _, h in ipairs(RPF.Places.Here()) do
        if not best or (h.place.size or 25) < (best.size or 25) then best = h.place end
    end
    return best
end

RPF.Listen("PLACE_ENTERED", function(place)
    local zone = RPF.RoadMap and RPF.RoadMap.Name(place.map) or (GetRealZoneText and GetRealZoneText()) or ""
    if not arrived[place.id] or time() - arrived[place.id] > ARRIVE_AGAIN then
        Road.Record("arrive", { name = place.name, where = place.name .. (zone ~= "" and (", " .. zone) or ""),
            map = place.map, x = place.x, y = place.y })
    end
    arrived[place.id] = time()
    CheckPlace()
end)

RPF.Listen("PLACE_LEFT", function(place)
    arrived[place.id] = time()
    CheckPlace()
end)
