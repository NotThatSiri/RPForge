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
    return road
end

function Road.On() return RPF.db.settings.journalRoad ~= false end

-- Add an event now.
function Road.Record(kind, data)
    local road = Store()
    if not road or not Road.On() then return nil end
    local event = data or {}
    event.kind = kind
    event.at = event.at or time()
    event.where = event.where or Journal.Here()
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
    end
    return tostring(kind)
end

-- A short summary of a day's events: "3 quests, 2 places, level 12".
function Road.Summary(events)
    local quests, places, items, deaths, dungeons, level = 0, 0, 0, 0, 0, nil
    for _, e in ipairs(events) do
        if e.kind == "quest" then quests = quests + 1
        elseif e.kind == "zone" or e.kind == "place" then places = places + 1
        elseif e.kind == "item" then items = items + 1
        elseif e.kind == "death" then deaths = deaths + 1
        elseif e.kind == "dungeon" then dungeons = dungeons + 1
        elseif e.kind == "level" then level = math.max(level or 0, e.level or 0) end
    end
    local parts = {}
    local function Count(n, one, many) if n > 0 then parts[#parts + 1] = n .. " " .. (n == 1 and one or many) end end
    Count(quests, "quest", "quests")
    Count(places, "new place", "new places")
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
    if not road then return end
    local dungeon = InDungeon()
    if dungeon then
        if road.lastDungeon ~= dungeon or time() - (road.lastDungeonAt or 0) > SAME_DUNGEON then
            Road.Record("dungeon", { name = dungeon, where = dungeon })
        end
        road.lastDungeon, road.lastDungeonAt = dungeon, time()
        return
    end
    local zone = GetRealZoneText and Plain(GetRealZoneText())
    local sub = GetSubZoneText and Plain(GetSubZoneText())
    if type(zone) ~= "string" or zone == "" then return end
    local seeding = not road.seeded
    if not road.visited[zone] then
        road.visited[zone] = true
        if not seeding then Road.Record("zone", { name = zone, where = zone }) end
    end
    if type(sub) == "string" and sub ~= "" and sub ~= zone then
        local key = sub .. ", " .. zone
        if not road.visited[key] then
            road.visited[key] = true
            if not seeding then Road.Record("place", { name = sub, where = key }) end
        end
    end
    road.seeded = true
end
Road.CheckPlace = CheckPlace

RPF.OnEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, CheckPlace) end)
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

local QUALITY_COLOURS = { ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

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
    if not link or Quality(link) < NOTABLE_QUALITY then return end
    local count = tonumber(text:match("|h|r?x(%d+)") or text:match("x(%d+)%.?%s*$"))
    Road.Record("item", { link = link, name = link:match("|h%[(.-)%]|h"), count = count })
end
RPF.OnEvent("CHAT_MSG_LOOT", function(text) Road.Loot(text) end)
