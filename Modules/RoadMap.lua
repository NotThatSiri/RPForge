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

-- The maps a day touched, most used first: { { map, count } }.
function RoadMap.MapsOf(trail, events)
    local count, list = {}, {}
    for _, p in ipairs(trail or {}) do count[p[2]] = (count[p[2]] or 0) + 1 end
    for _, e in ipairs(events or {}) do
        if e.map and e.x then count[e.map] = (count[e.map] or 0) + 3 end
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
    snap.tiles, snap.lines, snap.dots, snap.pins = {}, {}, {}, {}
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
    function snap:Draw(mapID, trail, events, width, height)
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
        local scale = math.min((width - 2) / layerW, (height - 2) / layerH)
        local w, h = layerW * scale, layerH * scale
        self:SetSize(w + 2, h + 2)
        self.holder:SetSize(w, h)
        self.holder:SetClipsChildren(true)
        local cols = math.max(1, math.ceil(layerW / tileW))
        for i, texture in ipairs(textures) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            local t = Tile(i)
            t:SetTexture(texture)
            t:SetSize(tileW * scale, tileH * scale)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self.holder, "TOPLEFT", col * tileW * scale, -row * tileH * scale)
        end

        -- The path: the points on this map, thinned, broken where there's a long gap.
        local points = {}
        for _, p in ipairs(trail or {}) do
            if p[2] == mapID then points[#points + 1] = p end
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
            if e.map == mapID and e.x and e.y then
                k = k + 1
                local pin = Pin(k)
                pin.event = e
                UI.Backdrop(pin, PIN_COLOURS[e.kind] or "text", "window")
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", self.holder, "TOPLEFT", e.x * w, -e.y * h)
            end
        end
        return w + 2, h + 2
    end

    return snap
end
