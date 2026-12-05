-- RP Forge: map snapshots for your road (Journal part 5, 0.4).
--
-- Draws a zone's map from the game's own map art (C_Map map art tiles), your path across it that day as a
-- line, and a pin for each thing that happened there (hover a pin to read it). No image files of our own:
-- the map is the game's, the path and pins are drawn in code.
--
-- local snap = RPF.RoadMap.New(parent)   snap:Draw(mapID, trail, events, width, height)
-- trail: { { t, map, x, y } }, events: road events (with map, x, y). Only the points on mapID are drawn.
local _, RPF = ...
local UI = RPF.UI

local RoadMap = {}
RPF.RoadMap = RoadMap

local PIN = 7          -- a dot for something that happened
local STAY_PIN = 9     -- the dot for where you stayed
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- a filled circle, tinted
local BREAK = 10 * 60   -- no line across a gap longer than this (you logged out, took a flight...)
local MAX_POINTS = 600  -- the path is thinned to at most this many points

local MARK = 7 -- a place marker's size
local PIN_COLOURS = {
    person = "accent", quest = "good", group = "good", death = "bad", level = "warn", item = "warn",
    zone = "text", place = "text", dungeon = "accent", stay = "accent", flight = "text", gear = "warn", note = "accent", arrive = "accent",
}

-- The map's name: "Elwynn Forest".
function RoadMap.Name(mapID)
    if not (C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and info and info.name or nil
end

-- The art for a map: layer (sizes) and its tile textures, or nil.
function RoadMap.Art(mapID)
    if not (mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
    local okLayers, layers = pcall(C_Map.GetMapArtLayers, mapID)
    if not okLayers or type(layers) ~= "table" or not layers[1] then return nil end
    local okTextures, textures = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
    if not okTextures or type(textures) ~= "table" or #textures == 0 then return nil end
    return layers[1], textures
end

-- The areas of a map you've explored, as the game gives them (only those: the game doesn't tell addons
-- about the parts you haven't seen). Highlight-only areas are left out.
function RoadMap.Explored(mapID)
    if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return {} end
    local ok, areas = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
    if not ok or type(areas) ~= "table" then return {} end
    local list = {}
    for _, area in ipairs(areas) do
        if not area.isShownByMouseOver and area.textureWidth and area.textureHeight then list[#list + 1] = area end
    end
    return list
end

-- The box (0 to 1) around the day's path and pins on mapID: { minX, minY, maxX, maxY }, or nil.
function RoadMap.Bounds(mapID, trail, events)
    local ToZone = RPF.Road.ToZone
    local minX, minY, maxX, maxY
    local function Add(m, x, y)
        if m ~= mapID and x then m, x, y = ToZone(m, x, y) end
        if m ~= mapID or not x or not y then return end
        minX, maxX = math.min(minX or x, x), math.max(maxX or x, x)
        minY, maxY = math.min(minY or y, y), math.max(maxY or y, y)
    end
    for _, p in ipairs(trail or {}) do Add(p[2], p[3], p[4]) end
    for _, e in ipairs(events or {}) do Add(e.map, e.x, e.y) end
    if not minX then return nil end
    return { minX, minY, maxX, maxY }
end

-- How far to zoom for a box, with the view's shape (width / height): zoom, left, top (the map's part at
-- the view's top left corner, 0 to 1). A little room around the box; never closer than MIN_SPAN of the map.
local MIN_SPAN = 0.32
local PAD = 0.08
function RoadMap.Zoom(box, aspect)
    local cx, cy = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
    -- The view has the map's shape, so the same share of the map's width and height fills it.
    local span = math.max(box[3] - box[1] + 2 * PAD, box[4] - box[2] + 2 * PAD, MIN_SPAN)
    span = math.min(1, span)
    local left = math.max(0, math.min(1 - span, cx - span / 2))
    local top = math.max(0, math.min(1 - span, cy - span / 2))
    return 1 / span, left, top
end

-- Every area of a map, explored or not, from RP Forge's own list (MapOverlayData.lua, made from the
-- game's tables). Maps not on the list fall back to the parts you've explored.
function RoadMap.Areas(mapID)
    local data = RPF.MapOverlayData
    if data and C_Map and C_Map.GetMapArtID then
        local ok, art = pcall(C_Map.GetMapArtID, mapID)
        local list = ok and art and data[art]
        if list then
            local areas = {}
            for i, a in ipairs(list) do
                areas[i] = { textureWidth = a[1], textureHeight = a[2], offsetX = a[3], offsetY = a[4], fileDataIDs = a[5] }
            end
            return areas
        end
    end
    return RoadMap.Explored(mapID)
end

-- Every zone of the world, by continent, for map lists: { { label = "Eastern Kingdoms (A-M)", more = fn } }.
-- The zones come from the game's own map tree; each continent's are split in halves so a list fits.
local ZONE, CONTINENT = 3, 2
local function Children(map, kind, all)
    if not (C_Map and C_Map.GetMapChildrenInfo) then return {} end
    local ok, list = pcall(C_Map.GetMapChildrenInfo, map, kind, all)
    return ok and type(list) == "table" and list or {}
end

function RoadMap.Continents()
    local found = Children(947, CONTINENT, false)
    if #found == 0 then found = Children(946, CONTINENT, true) end
    local list = {}
    for _, c in ipairs(found) do
        if c.mapID and c.name then list[#list + 1] = { map = c.mapID, name = c.name } end
    end
    if #list == 0 then
        -- Kalimdor and the Eastern Kingdoms, if the game didn't say.
        for _, id in ipairs({ 1414, 1415 }) do
            local name = RoadMap.Name(id)
            if name then list[#list + 1] = { map = id, name = name } end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function RoadMap.ZonesOf(continent)
    local seen, list = {}, {}
    for _, z in ipairs(Children(continent, ZONE, false)) do
        if z.mapID and z.name and not seen[z.mapID] then
            seen[z.mapID] = true
            list[#list + 1] = { map = z.mapID, label = z.name }
        end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return list
end

local HALF = 24
function RoadMap.ZoneChoices()
    local list = {}
    for _, c in ipairs(RoadMap.Continents()) do
        local zones = RoadMap.ZonesOf(c.map)
        if #zones > 0 then
            if #zones <= HALF then
                list[#list + 1] = { label = c.name, more = function() return zones end }
            else
                local half = math.ceil(#zones / 2)
                local first, second = {}, {}
                for i, z in ipairs(zones) do if i <= half then first[#first + 1] = z else second[#second + 1] = z end end
                local function Letter(z) return z.label:sub(1, 1):upper() end
                list[#list + 1] = { label = c.name .. " (" .. Letter(first[1]) .. "-" .. Letter(first[#first]) .. ")", more = function() return first end }
                list[#list + 1] = { label = c.name .. " (" .. Letter(second[1]) .. "-" .. Letter(second[#second]) .. ")", more = function() return second end }
            end
        end
    end
    return list
end

-- The maps a day touched, most used first: { { map, count } }.
-- A map counts when something happened on it, or you walked there a while (a minute of path): a flight
-- crossing a corner of a zone (path noted before 0.4.30) doesn't make it a map of the day.
local MIN_PATH_POINTS = 12
function RoadMap.MapsOf(trail, events)
    local count, points, pins, list = {}, {}, {}, {}
    local Zone = RPF.Road.ZoneOf
    for _, p in ipairs(trail or {}) do
        local zone = Zone(p[2])
        count[zone] = (count[zone] or 0) + 1
        points[zone] = (points[zone] or 0) + 1
    end
    for _, e in ipairs(events or {}) do
        if e.map and e.x then
            local zone = Zone(e.map)
            count[zone] = (count[zone] or 0) + 3
            pins[zone] = (pins[zone] or 0) + 1
        end
    end
    for map, n in pairs(count) do
        -- (Points noted on a continent's map, before 0.4.21, are left out.)
        if RPF.Road.IsZoneMap(map) and ((pins[map] or 0) > 0 or (points[map] or 0) >= MIN_PATH_POINTS) then
            list[#list + 1] = { map = map, count = n }
        end
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list
end

-- colours (optional): a function from a colour key to { r, g, b }, instead of the window theme's (the Book
-- uses the Parchment theme's).
-- dotSize (optional): how big the dots are (the stay's is a bit bigger); the large map's are bigger.
function RoadMap.New(parent, colours, dotSize)
    local snap = CreateFrame("Frame", nil, parent, UI.BACKDROP_TEMPLATE)
    local Colour = colours or UI.Color
    local pinSize = dotSize or PIN
    local stayPinSize = pinSize + (STAY_PIN - PIN)
    local function Back(frame, bgKey, borderKey)
        if not frame.SetBackdrop then Mixin(frame, BackdropTemplateMixin) end
        frame:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
        local bg, border = Colour(bgKey), Colour(borderKey)
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    end
    Back(snap, "panelAlt", "border")
    snap.holder = CreateFrame("Frame", nil, snap)
    snap.holder:SetPoint("TOPLEFT", 1, -1)
    snap.tiles, snap.lines, snap.dots, snap.pins, snap.overlays, snap.marks = {}, {}, {}, {}, {}, {}
    -- Your places (World > Places) as small diamonds; the Places page turns this off.
    snap.showPlaces = true
    snap.none = UI.Text(snap, "There's no map to show for this place.", 11, "muted", "CENTER")
    snap.none:SetPoint("CENTER")

    local function Tile(i)
        local t = snap.tiles[i]
        if not t then
            t = snap.holder:CreateTexture(nil, "BACKGROUND")
            snap.tiles[i] = t
        end
        t:Show()
        return t
    end

    local function Segment(i, x1, y1, x2, y2)
        local c = Colour("accent")
        if snap.holder.CreateLine then
            local line = snap.lines[i]
            if not line then
                line = snap.holder:CreateLine(nil, "ARTWORK")
                line:SetThickness(2.5)
                snap.lines[i] = line
            end
            line:SetColorTexture(c[1], c[2], c[3], 0.9)
            line:SetStartPoint("TOPLEFT", snap.holder, x1, -y1)
            line:SetEndPoint("TOPLEFT", snap.holder, x2, -y2)
            line:Show()
        else
            -- No lines on this client: a dot at the end of each step.
            local dot = snap.dots[i]
            if not dot then
                dot = snap.holder:CreateTexture(nil, "ARTWORK")
                dot:SetTexture(UI.WHITE)
                dot:SetSize(3, 3)
                snap.dots[i] = dot
            end
            dot:SetVertexColor(c[1], c[2], c[3], 0.9)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", snap.holder, "TOPLEFT", x2, -y2)
            dot:Show()
        end
    end

    local function Pin(i)
        local pin = snap.pins[i]
        if not pin then
            -- A round dot with a thin dark edge: two circles, one over the other.
            pin = CreateFrame("Frame", nil, snap.holder)
            pin:SetSize(PIN, PIN)
            pin:SetFrameLevel(snap.holder:GetFrameLevel() + 5)
            -- The circle image fades out at its edge, which makes a small dot look see-through: each
            -- circle is drawn twice, one over the other, so the dot is solid.
            pin.edge = pin:CreateTexture(nil, "ARTWORK")
            pin.edge:SetTexture(ROUND)
            pin.edge:SetPoint("TOPLEFT", -1.5, 1.5)
            pin.edge:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
            pin.edge2 = pin:CreateTexture(nil, "ARTWORK", nil, 1)
            pin.edge2:SetTexture(ROUND)
            pin.edge2:SetAllPoints(pin.edge)
            pin.fill = pin:CreateTexture(nil, "OVERLAY")
            pin.fill:SetTexture(ROUND)
            pin.fill:SetAllPoints()
            pin.fill2 = pin:CreateTexture(nil, "OVERLAY", nil, 1)
            pin.fill2:SetTexture(ROUND)
            pin.fill2:SetAllPoints()
            pin:EnableMouse(true)
            pin:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(date("%H:%M", self.event.at or 0), 0.7, 0.7, 0.7)
                GameTooltip:AddLine(RPF.Road.Line(self.event), 1, 1, 1, true)
                if self.event.where then GameTooltip:AddLine(self.event.where, 0.7, 0.7, 0.7, true) end
                GameTooltip:Show()
            end)
            pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
            snap.pins[i] = pin
        end
        pin:Show()
        return pin
    end

    -- A place marker: a small diamond (a square turned on its corner) with a dark edge.
    local function Mark(i)
        local mark = snap.marks[i]
        if not mark then
            mark = CreateFrame("Frame", nil, snap.holder)
            mark:SetSize(MARK + 4, MARK + 4)
            mark.edge = mark:CreateTexture(nil, "ARTWORK")
            mark.edge:SetTexture(UI.WHITE)
            mark.edge:SetSize(MARK + 2, MARK + 2)
            mark.edge:SetPoint("CENTER")
            mark.fill = mark:CreateTexture(nil, "OVERLAY")
            mark.fill:SetTexture(UI.WHITE)
            mark.fill:SetSize(MARK - 1, MARK - 1)
            mark.fill:SetPoint("CENTER")
            if mark.edge.SetRotation then
                mark.edge:SetRotation(math.pi / 4)
                mark.fill:SetRotation(math.pi / 4)
            end
            mark:EnableMouse(true)
            mark:SetScript("OnEnter", function(self)
                local p = self.place
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(p.name, 1, 1, 1)
                GameTooltip:AddLine("Your place: " .. RPF.Places.KindName(p.kind) .. ", " .. p.size .. " yards", 0.7, 0.7, 0.7)
                local rules = RPF.Rules and RPF.Rules.ForPlace(p) or {}
                for _, r in ipairs(rules) do GameTooltip:AddLine("Rule: " .. r.name, 0.7, 0.7, 0.7) end
                GameTooltip:Show()
            end)
            mark:SetScript("OnLeave", function() GameTooltip:Hide() end)
            snap.marks[i] = mark
        end
        mark:Show()
        return mark
    end

    local function HideAll(list) for _, item in pairs(list) do item:Hide() end end

    -- Draw mapID at (at most) width x height, keeping the map's shape. Returns the size used.
    -- closeUp: zoom in on where you went (the path and the pins), instead of the whole zone.
    -- view (optional): { zoom, left, top } to show exactly that part (the large map, dragged or zoomed).
    function snap:Draw(mapID, trail, events, width, height, closeUp, view)
        self.args = { mapID, trail, events, width, height, closeUp }
        HideAll(self.tiles); HideAll(self.lines); HideAll(self.dots); HideAll(self.pins); HideAll(self.marks)
        local layer, textures = RoadMap.Art(mapID)
        if not layer then
            self:SetSize(width, math.min(height, 120))
            self.none:Show()
            return width, math.min(height, 120)
        end
        self.none:Hide()
        local layerW = tonumber(layer.layerWidth) or 1002
        local layerH = tonumber(layer.layerHeight) or 668
        local tileW = tonumber(layer.tileWidth) or 256
        local tileH = tonumber(layer.tileHeight) or 256
        -- The view keeps the map's shape; the whole map fits it exactly.
        local fit = math.min((width - 2) / layerW, (height - 2) / layerH)
        local viewW, viewH = layerW * fit, layerH * fit
        self:SetSize(viewW + 2, viewH + 2)
        self:SetClipsChildren(true)
        -- Close up: the part of the map around the day's path and pins, as large as the view allows.
        local zoom, left, top = 1, 0, 0
        if closeUp then
            local box = RoadMap.Bounds(mapID, trail, events)
            if box then
                zoom, left, top = RoadMap.Zoom(box, viewW / viewH)
            end
        end
        if view then zoom, left, top = view.zoom, view.left, view.top end
        local scale = fit * zoom
        local w, h = layerW * scale, layerH * scale
        self.holder:SetSize(w, h)
        self.zoom = zoom
        self.view = { zoom = zoom, left = left, top = top }
        self.fullW, self.fullH = w, h
        self:Place()
        local cols = math.max(1, math.ceil(layerW / tileW))
        for i, texture in ipairs(textures) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            local t = Tile(i)
            t:SetTexture(texture)
            t:SetSize(tileW * scale, tileH * scale)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self.holder, "TOPLEFT", col * tileW * scale, -row * tileH * scale)
        end

        -- The map's areas (woods, roads, towns) drawn over the blank parchment. Each area comes in pieces
        -- of at most tileW x tileH; the last piece of a row or column is cut from a power-of-two file.
        HideAll(self.overlays)
        local o = 0
        for _, area in ipairs(RoadMap.Areas(mapID)) do
            local wide = math.ceil(area.textureWidth / tileW)
            local tall = math.ceil(area.textureHeight / tileH)
            for j = 1, tall do
                local pixelH = (j < tall) and tileH or (area.textureHeight - tileH * (tall - 1))
                local fileH = 16
                while fileH < pixelH do fileH = fileH * 2 end
                for k = 1, wide do
                    local file = area.fileDataIDs and area.fileDataIDs[(j - 1) * wide + k]
                    if file then
                        local pixelW = (k < wide) and tileW or (area.textureWidth - tileW * (wide - 1))
                        local fileW = 16
                        while fileW < pixelW do fileW = fileW * 2 end
                        o = o + 1
                        local t = self.overlays[o]
                        if not t then
                            t = self.holder:CreateTexture(nil, "BORDER")
                            self.overlays[o] = t
                        end
                        t:SetTexture(file)
                        t:SetTexCoord(0, pixelW / fileW, 0, pixelH / fileH)
                        t:SetSize(pixelW * scale, pixelH * scale)
                        t:ClearAllPoints()
                        t:SetPoint("TOPLEFT", self.holder, "TOPLEFT",
                            (area.offsetX + tileW * (k - 1)) * scale, -(area.offsetY + tileH * (j - 1)) * scale)
                        t:Show()
                    end
                end
            end
        end

        -- The path: the points on this map, thinned, broken where there's a long gap.
        -- (Points noted on a close-up map, before 0.4.12, are moved onto the zone's map.)
        local points = {}
        local ToZone = RPF.Road.ToZone
        for _, p in ipairs(trail or {}) do
            local m, x, y = p[2], p[3], p[4]
            if m ~= mapID then m, x, y = ToZone(m, x, y) end
            if m == mapID then points[#points + 1] = { p[1], m, x, y } end
        end
        local step = math.max(1, math.ceil(#points / MAX_POINTS))
        local n, prev = 0, nil
        for i = 1, #points, step do
            local p = points[i]
            if prev and p[1] - prev[1] <= BREAK * step then
                n = n + 1
                Segment(n, prev[3] * w, prev[4] * h, p[3] * w, p[4] * h)
            end
            prev = p
        end

        -- The pins.
        local k = 0
        for _, e in ipairs(events or {}) do
            local m, x, y = e.map, e.x, e.y
            if m and x and m ~= mapID then m, x, y = ToZone(m, x, y) end
            if m == mapID and x and y then
                k = k + 1
                local pin = Pin(k)
                pin.event = e
                -- Where you stayed is the larger dot; the things that happened there sit on top of it.
                local size = e.kind == "stay" and stayPinSize or pinSize
                pin:SetSize(size, size)
                pin:SetFrameLevel(self.holder:GetFrameLevel() + (e.kind == "stay" and 4 or 6))
                local fill, edge = Colour(PIN_COLOURS[e.kind] or "text"), Colour("text")
                pin.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
                pin.fill2:SetVertexColor(fill[1], fill[2], fill[3], 1)
                pin.edge:SetVertexColor(edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6, 1)
                pin.edge2:SetVertexColor(edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6, 1)
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", self.holder, "TOPLEFT", x * w, -y * h)
            end
        end

        -- Your places on this map, under the dots.
        if self.showPlaces and RPF.Places then
            local j = 0
            local fill, edge = Colour("warn"), Colour("text")
            for _, p in ipairs(RPF.Places.All()) do
                local m, x, y = p.map, p.x, p.y
                if m and x and m ~= mapID then m, x, y = ToZone(m, x, y) end
                if m == mapID and x and y then
                    j = j + 1
                    local mark = Mark(j)
                    mark.place = p
                    mark:SetFrameLevel(self.holder:GetFrameLevel() + 3)
                    mark.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
                    mark.edge:SetVertexColor(edge[1] * 0.6, edge[2] * 0.6, edge[3] * 0.6, 1)
                    mark:ClearAllPoints()
                    mark:SetPoint("CENTER", self.holder, "TOPLEFT", x * w, -y * h)
                end
            end
        end
        return w + 2, h + 2
    end

    -- Put the map where the view says.
    function snap:Place()
        local v = self.view
        self.holder:ClearAllPoints()
        self.holder:SetPoint("TOPLEFT", self, "TOPLEFT", 1 - v.left * self.fullW, -1 + v.top * self.fullH)
    end

    -- Move the map by dx, dy (pixels; up is positive), keeping it inside the view.
    function snap:Pan(dx, dy)
        local v = self.view
        if not v or not self.fullW then return end
        local most = 1 - 1 / v.zoom
        v.left = math.max(0, math.min(most, v.left - dx / self.fullW))
        v.top = math.max(0, math.min(most, v.top + dy / self.fullH))
        self:Place()
    end

    -- Zoom in (factor > 1) or out, around the middle of the view; never further out than the whole map.
    function snap:ZoomBy(factor)
        local v, a = self.view, self.args
        if not v or not a then return end
        local zoom = math.max(1, math.min(RoadMap.MAX_ZOOM, v.zoom * factor))
        local cx, cy = v.left + 0.5 / v.zoom, v.top + 0.5 / v.zoom
        local most = 1 - 1 / zoom
        local view = { zoom = zoom, left = math.max(0, math.min(most, cx - 0.5 / zoom)),
            top = math.max(0, math.min(most, cy - 0.5 / zoom)) }
        self:Draw(a[1], a[2], a[3], a[4], a[5], a[6], view)
    end

    return snap
end

RoadMap.MAX_ZOOM = 10

-- The large map: a window over the game with the same map, bigger. Drag to move around, mouse wheel to
-- zoom, Escape or X to close. opts (optional):
--   onPick(map, x, y)  pick a spot: a click (not a drag) on the map calls it and closes the window
--   dayKey             a road day: right-click a spot to add an event there (RoadEditor.lua)
--   maps               { { map, label }, ... }: a button to switch to another map (when there's more than one)
local large
local HINT = "Drag to move around, mouse wheel to zoom."

-- Where the cursor is on the map now, as x and y from 0 to 1, or nil when it's off the map.
local function CursorOnMap(snap)
    if not snap.fullW or not snap.holder:GetLeft() then return nil end
    local cx, cy = GetCursorPosition()
    local scale = snap.holder:GetEffectiveScale()
    cx, cy = cx / scale, cy / scale
    local x = (cx - snap.holder:GetLeft()) / snap.fullW
    local y = (snap.holder:GetTop() - cy) / snap.fullH
    if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000
end
RoadMap.CursorOnMap = CursorOnMap

function RoadMap.OpenLarge(mapID, trail, events, view, title, opts)
    if not large then
        large = CreateFrame("Frame", "RPForgeRoadMap", UIParent, UI.BACKDROP_TEMPLATE)
        large:SetSize(940, 680)
        large:SetPoint("CENTER")
        large:SetFrameStrata("DIALOG")
        large:SetToplevel(true)
        large:EnableMouse(true)
        UI.Backdrop(large, "window", "accent")
        tinsert(UISpecialFrames, "RPForgeRoadMap")
        large.title = UI.Text(large, "", 15, "accent")
        large.title:SetPoint("TOPLEFT", 16, -12)
        large.hint = UI.Text(large, HINT, 10, "muted")
        large.hint:SetPoint("LEFT", large.title, "RIGHT", 14, 0)
        large.close = UI.Button(large, "X", 26, 24)
        large.close:SetPoint("TOPRIGHT", -10, -8)
        -- Another map: the maps given in opts.maps.
        large.mapButton = UI.MakeDropdown(UI.Button(large, "", 200, 24))
        large.mapButton:SetPoint("RIGHT", large.close, "LEFT", -8, 0)
        large.mapButton.label:SetWordWrap(false)
        -- A list of maps: { map, label }, { heading = true, label }, or { label, more = function() return list end }
        -- for a second list (a continent's zones).
        local function ShowMaps(owner, list)
            local items = {}
            for _, m in ipairs(list) do
                local map = m.map
                if m.heading then
                    items[#items + 1] = { m.label, nil, disabled = true }
                elseif m.more then
                    items[#items + 1] = { m.label .. "  >", function() ShowMaps(owner, m.more()) end }
                else
                    items[#items + 1] = { m.label, function()
                        local a = large.snap.args
                        large.shownMap = map
                        large.mapButton.label:SetText(m.label)
                        large.snap:Draw(map, a and a[2] or {}, a and a[3] or {}, 920, 630, false)
                    end, checked = map == large.shownMap }
                end
            end
            UI.ShowMenu(owner, items)
        end
        large.mapButton:SetScript("OnClick", function(self) ShowMaps(self, large.maps or {}) end)
        large.close:SetScript("OnClick", function() large:Hide() end)
        large.snap = RoadMap.New(large)
        large.snap:SetPoint("TOP", 0, -40)
        local snap = large.snap
        snap.dragFrom, snap.moved = false, 0
        snap:EnableMouse(true)
        snap:EnableMouseWheel(true)
        snap:SetScript("OnMouseDown", function(self, button)
            if button ~= "LeftButton" then return end
            local x, y = GetCursorPosition()
            self.dragFrom, self.moved = { x, y }, 0
        end)
        snap:SetScript("OnMouseUp", function(self, button)
            local wasClick = self.moved < 5
            self.dragFrom = false
            local map = self.args and self.args[1]
            if button == "LeftButton" and wasClick and large.onPick and map then
                local x, y = CursorOnMap(self)
                if x then
                    local pick = large.onPick
                    large.onPick = nil
                    large:Hide()
                    RPF.SafeCall("map pick", pick, map, x, y)
                end
            elseif button == "RightButton" and large.dayKey and map and RPF.RoadEditor then
                local x, y = CursorOnMap(self)
                if x then RPF.RoadEditor.Open(nil, large.dayKey, { map = map, x = x, y = y }) end
            end
        end)
        snap:SetScript("OnHide", function(self) self.dragFrom = false end)
        snap:SetScript("OnUpdate", function(self)
            if not self.dragFrom then return end
            local x, y = GetCursorPosition()
            local scale = self:GetEffectiveScale()
            local dx, dy = (x - self.dragFrom[1]) / scale, (y - self.dragFrom[2]) / scale
            if dx ~= 0 or dy ~= 0 then
                self.moved = self.moved + math.abs(dx) + math.abs(dy)
                self:Pan(dx, dy)
                self.dragFrom = { x, y }
            end
        end)
        snap:SetScript("OnMouseWheel", function(self, delta) self:ZoomBy(delta > 0 and 1.25 or 0.8) end)
        large:SetScript("OnHide", function() large.onPick = nil end)
    end
    opts = opts or {}
    large.maps, large.shownMap = opts.maps, mapID
    local choices = 0
    for _, m in ipairs(opts.maps or {}) do if not m.heading then choices = choices + (m.more and 2 or 1) end end
    large.mapButton:SetShown(choices > 1)
    large.mapButton.label:SetText(RoadMap.Name(mapID) or ("Map " .. tostring(mapID)))
    large.onPick = opts.onPick
    large.dayKey = opts.dayKey
    large.title:SetText(title or RoadMap.Name(mapID) or "")
    large.hint:SetText(opts.onPick and "Click where it happened. Drag to move around, mouse wheel to zoom."
        or (opts.dayKey and (HINT .. " Right-click a spot to add an event there.")) or HINT)
    large:Show()
    large:Raise()
    large.snap:Draw(mapID, trail, events, 920, 630, false, view)
    return large
end

-- Make a snapshot open the large map when clicked: the whole zone, to zoom in from with the mouse wheel.
-- dayKey (optional, a function): the road day it shows, so a right-click there can add an event.
function RoadMap.ClickToEnlarge(snap, title, dayKey)
    snap:EnableMouse(true)
    snap:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not self.args then return end
        local a = self.args
        local v = self.view
        RoadMap.OpenLarge(a[1], a[2], a[3], nil, type(title) == "function" and title() or title,
            { dayKey = dayKey and dayKey() or nil })
    end)
    snap:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Click to open the map large.", 1, 1, 1)
        GameTooltip:Show()
    end)
    snap:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
