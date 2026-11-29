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

local PIN = 11
local BREAK = 10 * 60   -- no line across a gap longer than this (you logged out, took a flight...)
local MAX_POINTS = 600  -- the path is thinned to at most this many points

local PIN_COLOURS = {
    person = "accent", quest = "good", group = "good", death = "bad", level = "warn", item = "warn",
    zone = "text", place = "text", dungeon = "accent",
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
local MIN_SPAN = 0.18
local PAD = 0.05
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

-- The maps a day touched, most used first: { { map, count } }.
function RoadMap.MapsOf(trail, events)
    local count, list = {}, {}
    local Zone = RPF.Road.ZoneOf
    for _, p in ipairs(trail or {}) do
        local zone = Zone(p[2])
        count[zone] = (count[zone] or 0) + 1
    end
    for _, e in ipairs(events or {}) do
        if e.map and e.x then
            local zone = Zone(e.map)
            count[zone] = (count[zone] or 0) + 3
        end
    end
    for map, n in pairs(count) do list[#list + 1] = { map = map, count = n } end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list
end

function RoadMap.New(parent)
    local snap = CreateFrame("Frame", nil, parent, UI.BACKDROP_TEMPLATE)
    UI.Backdrop(snap, "panelAlt", "border")
    snap.holder = CreateFrame("Frame", nil, snap)
    snap.holder:SetPoint("TOPLEFT", 1, -1)
    snap.tiles, snap.lines, snap.dots, snap.pins, snap.overlays = {}, {}, {}, {}, {}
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
        local c = UI.Color("accent")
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
            pin = CreateFrame("Frame", nil, snap.holder, UI.BACKDROP_TEMPLATE)
            pin:SetSize(PIN, PIN)
            pin:SetFrameLevel(snap.holder:GetFrameLevel() + 5)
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

    local function HideAll(list) for _, item in pairs(list) do item:Hide() end end

    -- Draw mapID at (at most) width x height, keeping the map's shape. Returns the size used.
    -- closeUp: zoom in on where you went (the path and the pins), instead of the whole zone.
    function snap:Draw(mapID, trail, events, width, height, closeUp)
        HideAll(self.tiles); HideAll(self.lines); HideAll(self.dots); HideAll(self.pins)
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
        local scale = fit * zoom
        local w, h = layerW * scale, layerH * scale
        self.holder:ClearAllPoints()
        self.holder:SetPoint("TOPLEFT", self, "TOPLEFT", 1 - left * w, -1 + top * h)
        self.holder:SetSize(w, h)
        self.zoom = zoom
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
                UI.Backdrop(pin, PIN_COLOURS[e.kind] or "text", "window")
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", self.holder, "TOPLEFT", x * w, -y * h)
            end
        end
        return w + 2, h + 2
    end

    return snap
end
