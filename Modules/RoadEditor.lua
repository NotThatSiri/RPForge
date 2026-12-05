-- RP Forge: the event editor for your road (Journal, 0.4).
--
-- Change an event on your road (what it says, when, where, its dot on the map), remove it, or add one of
-- your own. Opened by clicking an event in the Diary's road list or the Book, "+ Add an event", or
-- right-clicking a spot on the large map.
local _, RPF = ...
local UI = RPF.UI

local RoadEditor = {}
RPF.RoadEditor = RoadEditor

local editor
local draft          -- what's being written: { at, text, where, map, x, y }
local editing        -- the event being changed, or nil for a new one
local editingDay     -- the day it's on ("2026-11-29")

local function DayStart(dayKey)
    local y, m, d = tostring(dayKey):match("(%d+)-(%d+)-(%d+)")
    if not y then return nil end
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0, min = 0, sec = 0 })
end

-- "HH:MM" on the day, as a time; nil when it isn't a time.
function RoadEditor.ParseTime(dayKey, text)
    local h, m = tostring(text or ""):match("^%s*(%d%d?)[:%.](%d%d)%s*$")
    h, m = tonumber(h), tonumber(m)
    if not h or h > 23 or m > 59 then return nil end
    local start = DayStart(dayKey)
    return start and (start + h * 3600 + m * 60) or nil
end

local function PositionText()
    if not draft.map or not draft.x then return "Not on the map." end
    return "On the map of " .. (RPF.RoadMap.Name(draft.map) or ("map " .. draft.map)) .. "."
end

local function Refresh()
    local e = editor
    e.title:SetText(editing and "Change an event" or "An event of your own")
    e.time:SetValue(date("%H:%M", draft.at or time()))
    e.text:SetValue(draft.text or (editing and RPF.Road.Line(editing)) or "")
    e.where:SetValue(draft.where or "")
    e.position:SetText(PositionText())
    e.place:SetText(draft.map and draft.x and "Move the dot" or "Place on the map")
    e.remove:SetShown(editing ~= nil)
    e.unplace:SetShown(draft.map ~= nil and draft.x ~= nil)
    e.problem:SetText("")
end

-- The maps to choose from when placing a dot: the day's, where you are now, then the other zones on your
-- road (by name), as { map, label } with headings.
function RoadEditor.MapChoices(dayKey)
    local Road, RoadMap = RPF.Road, RPF.RoadMap
    local list, seen = {}, {}
    local function Add(map, label)
        if not map or seen[map] or not Road.IsZoneMap(map) then return end
        seen[map] = true
        list[#list + 1] = { map = map, label = label or RoadMap.Name(map) or ("Map " .. map) }
    end
    local day = Road.Day(dayKey)
    for _, m in ipairs(RoadMap.MapsOf(Road.Trail(dayKey), day and day.events or {})) do Add(m.map) end
    local here = Road.Position()
    if here then Add(Road.ZoneOf(here), (RoadMap.Name(Road.ZoneOf(here)) or "Here") .. " (where you are)") end
    -- Every other zone on your road.
    local others = {}
    for _, e in ipairs(Road.Events()) do
        local zone = e.map and Road.ZoneOf(e.map)
        if zone and not seen[zone] and Road.IsZoneMap(zone) then
            seen[zone] = true
            others[#others + 1] = { map = zone, label = RoadMap.Name(zone) or ("Map " .. zone) }
        end
    end
    table.sort(others, function(a, b) return a.label < b.label end)
    if #others > 0 then
        list[#list + 1] = { heading = true, label = "Other places on your road" }
        for i = 1, math.min(#others, 20) do list[#list + 1] = others[i] end
    end
    -- Any zone at all, by continent.
    local zones = RoadMap.ZoneChoices()
    if #zones > 0 then
        list[#list + 1] = { heading = true, label = "Every zone" }
        for _, z in ipairs(zones) do list[#list + 1] = z end
    end
    return list
end

-- The map to place a dot on: the event's, else the day's most used one, else where you are.
local function MapForPlacing()
    if draft.map then return draft.map end
    local day = RPF.Road.Day(editingDay)
    local maps = RPF.RoadMap.MapsOf(RPF.Road.Trail(editingDay), day and day.events or {})
    if maps[1] then return maps[1].map end
    return (RPF.Road.Position())
end

local function Build()
    editor = CreateFrame("Frame", "RPForgeRoadEditor", UIParent, UI.BACKDROP_TEMPLATE)
    editor:SetSize(420, 300)
    editor:SetPoint("CENTER", 0, 60)
    editor:SetFrameStrata("FULLSCREEN")
    editor:SetToplevel(true)
    editor:EnableMouse(true)
    editor:SetMovable(true)
    editor:RegisterForDrag("LeftButton")
    editor:SetScript("OnDragStart", function(self) self:StartMoving() end)
    editor:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(editor, "window", "accent")
    tinsert(UISpecialFrames, "RPForgeRoadEditor")
    local e = editor

    e.title = UI.Text(e, "", 15, "accent")
    e.title:SetPoint("TOPLEFT", 16, -14)
    e.close = UI.Button(e, "X", 26, 24)
    e.close:SetPoint("TOPRIGHT", -10, -10)
    e.close:SetScript("OnClick", function() e:Hide() end)

    e.time = UI.Field(e, "TIME (HH:MM)", 90, 5, function() end)
    e.time:SetPoint("TOPLEFT", 16, -46)
    e.where = UI.Field(e, "WHERE", 290, 120, function() end)
    e.where:SetPoint("TOPLEFT", 116, -46)
    e.text = UI.Field(e, "WHAT HAPPENED", 388, 200, function() end)
    e.text:SetPoint("TOPLEFT", 16, -100)

    e.position = UI.Text(e, "", 11, "muted")
    e.position:SetPoint("TOPLEFT", 16, -160)
    e.place = UI.Button(e, "Place on the map", 140, 24)
    e.place:SetPoint("TOPLEFT", 16, -180)
    e.place:SetScript("OnClick", function()
        local map = MapForPlacing()
        if not map then
            e.problem:SetText("There's no map for this day to place it on.")
            return
        end
        -- Keep what's typed while the map is open.
        draft.text, draft.where = e.text.box:GetText(), e.where.box:GetText()
        local day = RPF.Road.Day(editingDay)
        RPF.RoadMap.OpenLarge(map, RPF.Road.Trail(editingDay), day and day.events or {}, nil,
            "Where did it happen?", { maps = RoadEditor.MapChoices(editingDay), onPick = function(m, x, y)
                draft.map, draft.x, draft.y = m, x, y
                e:Show()
                e:Raise()
                Refresh()
            end })
    end)
    e.unplace = UI.Button(e, "Take it off the map", 140, 24)
    e.unplace:SetPoint("LEFT", e.place, "RIGHT", 8, 0)
    e.unplace:SetScript("OnClick", function()
        draft.map, draft.x, draft.y = nil, nil, nil
        Refresh()
    end)

    e.problem = UI.Text(e, "", 11, "bad")
    e.problem:SetPoint("TOPLEFT", 16, -216)
    e.problem:SetPoint("RIGHT", -16, 0)

    e.save = UI.Button(e, "Save", 90, 26, "primary")
    e.save:SetPoint("BOTTOMRIGHT", -16, 14)
    e.save:SetScript("OnClick", function() RoadEditor.Save() end)
    e.cancel = UI.Button(e, "Cancel", 80, 26)
    e.cancel:SetPoint("RIGHT", e.save, "LEFT", -8, 0)
    e.cancel:SetScript("OnClick", function() e:Hide() end)
    e.remove = UI.Button(e, "Remove", 90, 26)
    e.remove:SetPoint("BOTTOMLEFT", 16, 14)
    e.remove:SetScript("OnClick", function(self)
        UI.ShowMenu(self, {
            { "Remove it from my road", function()
                if editing then RPF.Road.Remove(editing) end
                e:Hide()
            end },
            { "Keep it", nil },
        })
    end)
    e:Hide()
end

-- Open the editor. event: the event to change, or nil for a new one on dayKey. at (optional, for a new one):
-- { map, x, y } to start with a dot there.
function RoadEditor.Open(event, dayKey, at)
    if not editor then Build() end
    editing = event
    editingDay = dayKey or (event and RPF.Road.DayKey(event.at or time())) or RPF.Road.DayKey(time())
    if event then
        draft = { at = event.at, text = event.text, where = event.where, map = event.map, x = event.x, y = event.y }
    else
        -- A new event: now when it's today, else the end of that day's road.
        local day = RPF.Road.Day(editingDay)
        local when = editingDay == RPF.Road.DayKey(time()) and time() or (day and day.at) or (DayStart(editingDay) or time()) + 12 * 3600
        draft = { at = when, where = RPF.Journal.Here and editingDay == RPF.Road.DayKey(time()) and RPF.Journal.Here() or nil }
        if at then draft.map, draft.x, draft.y = at.map, at.x, at.y end
    end
    Refresh()
    editor:Show()
    editor:Raise()
    if not event then editor.text.box:SetFocus() end
    return editor
end

-- Save what's in the editor.
function RoadEditor.Save()
    local e = editor
    local at = RoadEditor.ParseTime(editingDay, e.time.box:GetText())
    if not at then
        e.problem:SetText("The time should look like 14:30.")
        return false
    end
    local text = strtrim(e.text.box:GetText() or "")
    local where = strtrim(e.where.box:GetText() or "")
    if editing then
        -- An automatic event keeps its own wording unless you changed it.
        local changedText = text ~= "" and text ~= RPF.Road.Line(editing) and text or nil
        RPF.Road.Update(editing, {
            at = at ~= editing.at and at or nil,
            text = changedText or (text == "" and false) or nil,
            where = where ~= "" and where or false,
            map = draft.map or false, x = draft.x or false, y = draft.y or false,
        })
    else
        if text == "" then
            e.problem:SetText("Write what happened first.")
            return false
        end
        RPF.Road.AddNote({ at = at, text = text, where = where ~= "" and where or nil, map = draft.map, x = draft.x, y = draft.y })
    end
    e:Hide()
    return true
end
