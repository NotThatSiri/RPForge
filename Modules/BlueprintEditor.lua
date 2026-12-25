-- RP Forge: the blueprint editor (0.8), and Forge > Blueprints.
--
-- A canvas: nodes you drag by their title, dots on their sides (inputs left, outputs right), curved wires
-- between them (white: what happens next; gold: yes/no). Drag from an output dot to an input dot to join them;
-- right-click a dot to unjoin it; right-click a title to delete the node. Drag the background to look around,
-- mouse wheel to zoom. The palette on the left adds nodes.
local _, RPF = ...
local UI = RPF.UI

local Editor = {}
RPF.BlueprintEditor = Editor

local B = function() return RPF.Blueprints end

local NODE_W, HEADER, PORT_ROW, PARAM_ROW = 190, 22, 18, 40
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local KIND_COLOURS = {
    start = { 0.26, 0.58, 0.32 }, check = { 0.26, 0.46, 0.76 }, logic = { 0.56, 0.36, 0.72 }, action = { 0.78, 0.46, 0.2 },
    note = { 0.72, 0.64, 0.24 },
}
local WIRE_COLOURS = { flow = { 0.92, 0.92, 0.92 }, bool = { 1, 0.78, 0.25 } }

local window
local bp          -- the blueprint being edited
local zoom = 1
local frames = {} -- node id -> frame
local pool = {}   -- type key -> { frames not in use }
local wires = {}  -- line textures
local connecting  -- { from, out, kind } while dragging a wire
local Render

-- Geometry (board coordinates: x right, y down from the board's top left) ----------------------------------------

local function PortCount(t) return math.max(#(t.ins or {}), #(t.outs or {})) end

local function NodeHeight(t)
    return HEADER + PortCount(t) * PORT_ROW + #(t.params or {}) * PARAM_ROW + 8
end

-- Where a port's dot is, in board coordinates.
local function PortPoint(node, port)
    local t = B().Type(node.type)
    for i, p in ipairs(t.ins or {}) do
        if p[1] == port then return node.x, node.y + HEADER + (i - 1) * PORT_ROW + PORT_ROW / 2 end
    end
    for i, p in ipairs(t.outs or {}) do
        if p[1] == port then return node.x + NODE_W, node.y + HEADER + (i - 1) * PORT_ROW + PORT_ROW / 2 end
    end
    return node.x, node.y
end

-- The cursor in board coordinates.
local function CursorOnBoard()
    local board = window.board
    local scale = board:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    return cx - (board:GetLeft() or 0), (board:GetTop() or 0) - cy
end

-- Wires ------------------------------------------------------------------------------------------------------------

local wireIndex = 0
local function Segment(x1, y1, x2, y2, colour)
    wireIndex = wireIndex + 1
    local line = wires[wireIndex]
    if not line then
        line = window.wireLayer:CreateLine(nil, "ARTWORK")
        line:SetThickness(2.5)
        wires[wireIndex] = line
    end
    line:SetColorTexture(colour[1], colour[2], colour[3], 0.95)
    line:SetStartPoint("TOPLEFT", window.board, x1, -y1)
    line:SetEndPoint("TOPLEFT", window.board, x2, -y2)
    line:Show()
end

-- A curve from one dot to another (a cubic, in a dozen straight pieces).
local function Curve(x1, y1, x2, y2, colour)
    local bend = math.max(40, math.abs(x2 - x1) / 2)
    local ax, ay, bx, by = x1 + bend, y1, x2 - bend, y2
    local px, py = x1, y1
    for i = 1, 12 do
        local t = i / 12
        local u = 1 - t
        local x = u * u * u * x1 + 3 * u * u * t * ax + 3 * u * t * t * bx + t * t * t * x2
        local y = u * u * u * y1 + 3 * u * u * t * ay + 3 * u * t * t * by + t * t * t * y2
        Segment(px, py, x, y, colour)
        px, py = x, y
    end
end

local function DrawWires()
    wireIndex = 0
    for _, l in ipairs(bp.links) do
        local a, b = bp.nodes[l.from], bp.nodes[l.to]
        if a and b then
            local port = B().Port(a.type, l.out)
            local x1, y1 = PortPoint(a, l.out)
            local x2, y2 = PortPoint(b, l.inp)
            Curve(x1, y1, x2, y2, WIRE_COLOURS[port and port[2] or "flow"])
        end
    end
    if connecting then
        local a = bp.nodes[connecting.from]
        if a then
            local x1, y1 = PortPoint(a, connecting.out)
            local x2, y2 = CursorOnBoard()
            Curve(x1, y1, x2, y2, WIRE_COLOURS[connecting.kind])
        end
    end
    for i = wireIndex + 1, #wires do wires[i]:Hide() end
end
Editor.DrawWires = function() if window and bp then DrawWires() end end

-- Parameter controls ---------------------------------------------------------------------------------------------

local function Choices(control)
    local list = {}
    if control == "item" then
        for _, item in ipairs(RPF.Items and RPF.Items.All() or {}) do list[#list + 1] = { item.id, RPF.Items.ColouredName(item) } end
    elseif control == "place" then
        for _, p in ipairs(RPF.Places and RPF.Places.All() or {}) do list[#list + 1] = { p.id, p.name } end
        for _, k in ipairs(RPF.Places and RPF.Places.KINDS or {}) do list[#list + 1] = { "kind:" .. k[1], "any " .. k[2] } end
    elseif control == "emote" then
        list = RPF.Rules and RPF.Rules.EMOTES or {}
    elseif control == "effect" then
        for _, name in ipairs(RPF.Rules and RPF.Rules.EffectNames() or {}) do list[#list + 1] = { name, name } end
    elseif control == "part" then
        list = RPF.Rules and RPF.Rules.PARTS or {}
    elseif control == "ability" then
        for _, a in ipairs(RPF.Sheet and RPF.Sheet.ABILITIES or {}) do list[#list + 1] = { a[1], a[2] } end
    elseif control == "skill" then
        for _, s in ipairs(RPF.Sheet and RPF.Sheet.SKILLS or {}) do list[#list + 1] = { s[1], s[2] } end
        for _, a in ipairs(RPF.Sheet and RPF.Sheet.ABILITIES or {}) do list[#list + 1] = { a[1], a[2] .. " (ability)" } end
    elseif control == "sound" then
        for _, s in ipairs(RPF.Mentions and RPF.Mentions.SOUNDS or {}) do list[#list + 1] = { s.key, s.label } end
    elseif control == "quest" then
        for _, q in ipairs(RPF.Quests and RPF.Quests.All() or {}) do list[#list + 1] = { q.id, q.name } end
    elseif control == "npc" then
        for _, n in ipairs(RPF.NPCs and RPF.NPCs.All() or {}) do list[#list + 1] = { n.id, RPF.NPCs.FullName(n) } end
    end
    return list
end

local function ParamControl(f, param, y)
    local key, control, label = param[1], param[2], param[3]
    local text = UI.Text(f, string.upper(label), 9, "muted")
    text:SetPoint("TOPLEFT", 10, y)
    local c
    if control == "number" or control == "signed" then
        local low, high = control == "signed" and -20 or 0, control == "signed" and 20 or 999
        c = CreateFrame("Frame", nil, f)
        c:SetSize(90, 20)
        c.minus = UI.Button(c, "-", 20, 20)
        c.minus:SetPoint("LEFT")
        c.value = UI.Text(c, "", 12, "text", "CENTER")
        c.value:SetPoint("LEFT", c.minus, "RIGHT", 0, 0)
        c.value:SetWidth(40)
        c.plus = UI.Button(c, "+", 20, 20)
        c.plus:SetPoint("LEFT", c.value, "RIGHT", 0, 0)
        local function Step(by)
            local node = bp.nodes[f.nodeId]
            if IsShiftKeyDown and IsShiftKeyDown() then by = by * 10 end
            node.p[key] = math.max(low, math.min(high, (node.p[key] or 0) + by))
            c.value:SetText(tostring(node.p[key]))
            B().Changed()
        end
        c.minus:SetScript("OnClick", function() Step(-1) end)
        c.plus:SetScript("OnClick", function() Step(1) end)
        function c:Show_(value) self.value:SetText(tostring(value or 0)) end
    elseif control == "text" then
        c = UI.EditBox(f, NODE_W - 20, 22)
        c:SetMaxLetters(120)
        c:SetScript("OnTextChanged", function(self, userInput)
            if not userInput then return end
            local node = bp.nodes[f.nodeId]
            node.p[key] = strtrim(self:GetText() or "")
            B().Changed()
        end)
        function c:Show_(value) if not self:HasFocus() then self:SetText(value or "") end end
    else
        c = UI.MakeDropdown(UI.Button(f, "", NODE_W - 20, 22))
        c:SetScript("OnClick", function(self)
            local node = bp.nodes[f.nodeId]
            local items = {}
            for _, choice in ipairs(Choices(control)) do
                local value = choice[1]
                items[#items + 1] = { choice[2], function() node.p[key] = value; B().Changed() end, checked = node.p[key] == value }
            end
            if #items == 0 then
                items[1] = { control == "item" and "Make items in Forge > Items first" or control == "quest" and "Make quests in Forge > Quest maker first"
                    or control == "npc" and "Save NPCs in World > NPCs first"
                    or "Nothing to pick", nil, disabled = true }
            end
            UI.ShowMenu(self, items)
        end)
        function c:Show_(value) self.label:SetText(B().ValueText(control, value)) end
    end
    c:SetPoint("TOPLEFT", 10, y - 12)
    c.key = key
    return c
end

-- Nodes ------------------------------------------------------------------------------------------------------------

local dragging -- { frame, startX, startY, cursorX, cursorY }

local function Port(f, port, isIn, i)
    local dot = CreateFrame("Button", nil, f)
    dot:SetSize(14, 14)
    dot:SetPoint("CENTER", f, "TOPLEFT", isIn and 0 or NODE_W, -(HEADER + (i - 1) * PORT_ROW + PORT_ROW / 2))
    dot:SetFrameLevel(f:GetFrameLevel() + 5)
    dot.tex = dot:CreateTexture(nil, "OVERLAY")
    dot.tex:SetTexture(ROUND)
    dot.tex:SetAllPoints()
    local c = WIRE_COLOURS[port[2]]
    dot.tex:SetVertexColor(c[1], c[2], c[3], 1)
    dot.port, dot.isIn, dot.kind = port[1], isIn, port[2]
    if port[3] and port[3] ~= "" then
        dot.label = UI.Text(f, port[3], 10, "text", isIn and "LEFT" or "RIGHT")
        if isIn then dot.label:SetPoint("LEFT", dot, "RIGHT", 2, 0) else dot.label:SetPoint("RIGHT", dot, "LEFT", -2, 0) end
    end
    dot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    dot:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and not self.isIn then
            connecting = { from = f.nodeId, out = self.port, kind = self.kind }
        end
    end)
    dot:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if self.isIn then
                B().Disconnect(bp, f.nodeId, self.port)
            else
                for i2 = #bp.links, 1, -1 do
                    local l = bp.links[i2]
                    if l.from == f.nodeId and l.out == self.port then table.remove(bp.links, i2) end
                end
                B().Changed()
            end
        end
    end)
    dot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.kind == "flow" and "What happens next" or "Yes or no", 1, 1, 1)
        GameTooltip:AddLine(self.isIn and "Drag a wire here. Right-click to unjoin." or "Drag from here to a dot on another node. Right-click to unjoin.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return dot
end

local function BuildNode(typeKey)
    local t = B().Type(typeKey)
    local f = CreateFrame("Frame", nil, window.board, UI.BACKDROP_TEMPLATE)
    f:SetFrameLevel(window.board:GetFrameLevel() + 4) -- over the wires
    f:SetSize(NODE_W, NodeHeight(t))
    UI.Backdrop(f, "panel", "border")
    f.header = CreateFrame("Button", nil, f, UI.BACKDROP_TEMPLATE)
    f.header:SetPoint("TOPLEFT", 1, -1)
    f.header:SetPoint("TOPRIGHT", -1, -1)
    f.header:SetHeight(HEADER - 2)
    f.header.bg = f.header:CreateTexture(nil, "BACKGROUND")
    f.header.bg:SetAllPoints()
    f.header.bg:SetTexture(UI.WHITE)
    local c = KIND_COLOURS[t.kind]
    f.header.bg:SetVertexColor(c[1], c[2], c[3], 0.9)
    f.title = UI.Text(f.header, t.title, 11, "text")
    f.title:SetPoint("LEFT", 8, 0)
    f.title:SetTextColor(1, 1, 1, 1)
    f.header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.header:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local node = bp.nodes[f.nodeId]
        local cx, cy = CursorOnBoard()
        dragging = { frame = f, node = node, startX = node.x, startY = node.y, cursorX = cx, cursorY = cy }
    end)
    f.header:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            local id = f.nodeId
            UI.ShowMenu(self, {
                { "Duplicate it", function() B().Duplicate(bp, id) end },
                "-",
                { "Delete this node", function() B().RemoveNode(bp, id) end },
                { "Keep it", nil },
            })
        end
    end)
    f.header:SetScript("OnEnter", function(self)
        if not t.help then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(t.title, 1, 1, 1)
        GameTooltip:AddLine(t.help, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.dots = {}
    for i, p in ipairs(t.ins or {}) do f.dots[#f.dots + 1] = Port(f, p, true, i) end
    for i, p in ipairs(t.outs or {}) do f.dots[#f.dots + 1] = Port(f, p, false, i) end
    f.controls = {}
    local y = -(HEADER + PortCount(t) * PORT_ROW + 2)
    for _, param in ipairs(t.params or {}) do
        f.controls[#f.controls + 1] = ParamControl(f, param, y)
        y = y - PARAM_ROW
    end
    f.typeKey = typeKey
    return f
end

local function NodeFrame(node)
    local list = pool[node.type] or {}
    pool[node.type] = list
    local f = table.remove(list) or BuildNode(node.type)
    f.nodeId = node.id
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", window.board, "TOPLEFT", node.x, -node.y)
    for _, c in ipairs(f.controls) do c:Show_(node.p[c.key]) end
    f:Show()
    return f
end

-- The window -------------------------------------------------------------------------------------------------------

Render = function()
    if not window or not window:IsShown() or not bp then return end
    for id, f in pairs(frames) do
        f:Hide()
        table.insert(pool[f.typeKey], f)
        frames[id] = nil
    end
    for id, node in pairs(bp.nodes) do frames[id] = NodeFrame(node) end
    if not window.name.box:HasFocus() then window.name:SetValue(bp.name) end
    window.on:Refresh()
    window.empty:SetShown(next(bp.nodes) == nil)
    local problems = B().Problems(bp)
    window.problems:SetText(#problems > 0 and ("To check: " .. table.concat(problems, "; ") .. ".") or "")
    DrawWires()
end
Editor.Render = function() Render() end

local function AddFromPalette(typeKey)
    -- In the middle of what you see.
    local canvas = window.canvas
    local x = (canvas:GetWidth() / 2) / zoom - window.panX / zoom - NODE_W / 2
    local y = (canvas:GetHeight() / 2) / zoom + window.panY / zoom - 40
    -- Not right on top of the last one.
    local n = 0
    for _ in pairs(bp.nodes) do n = n + 1 end
    B().AddNode(bp, typeKey, math.floor(x + (n % 5) * 24), math.floor(y + (n % 5) * 24))
end

local function Place()
    window.board:ClearAllPoints()
    window.board:SetPoint("TOPLEFT", window.canvas, "TOPLEFT", window.panX / zoom, window.panY / zoom)
end

local function Build()
    window = CreateFrame("Frame", "RPForgeBlueprint", UIParent, UI.BACKDROP_TEMPLATE)
    local w = window
    w:SetSize(1000, 640)
    w:SetPoint("CENTER")
    w:SetFrameStrata("DIALOG")
    w:SetToplevel(true)
    w:SetClampedToScreen(true)
    w:EnableMouse(true)
    w:SetMovable(true)
    UI.Backdrop(w, "window", "border")
    tinsert(UISpecialFrames, "RPForgeBlueprint")
    -- Drag the window by its edges and title (the canvas catches its own drags, for looking around). No strip
    -- over the top: it would sit on the X, the name and On.
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function() w:StartMoving() end)
    w:SetScript("OnDragStop", function() w:StopMovingOrSizing() end)
    local heading = UI.Text(w, "BLUEPRINT", 13, "accent")
    heading:SetPoint("TOPLEFT", 16, -14)
    w.name = UI.Field(w, "", 260, 50, function(text)
        if bp then bp.name = strtrim(text) ~= "" and strtrim(text) or "A blueprint"; RPF.Send("BLUEPRINTS_LISTED") end
    end)
    w.name:SetPoint("TOPLEFT", 110, -2)
    w.on = UI.Toggle(w, "On", nil, function() return bp and bp.on end, function(on) if bp then bp.on = on; RPF.Send("BLUEPRINTS_LISTED") end end)
    w.on:SetPoint("TOPLEFT", 390, -12)
    w.on:SetWidth(60)
    w.close = UI.Button(w, "X", 26, 24)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)

    -- The palette: every kind of node, in a list that scrolls with the mouse wheel when it's taller than the window.
    local palette = CreateFrame("Frame", nil, w)
    palette:SetPoint("TOPLEFT", 12, -44)
    palette:SetPoint("BOTTOMLEFT", 12, 30)
    palette:SetWidth(170)
    palette:SetClipsChildren(true)
    palette:EnableMouseWheel(true)
    local list = CreateFrame("Frame", nil, palette)
    list:SetWidth(170)
    local y = 0
    w.paletteButtons, w.paletteHeaders = {}, {}
    local folded = {}
    local Layout -- below: places the headers and buttons (a folded group shows only its header)
    for _, kind in ipairs(B().KINDS) do
        local header = CreateFrame("Button", nil, list)
        header:SetSize(160, 14)
        header.label = UI.Text(header, "", 10, "muted")
        header.label:SetPoint("LEFT")
        header.kind, header.title = kind[1], string.upper(kind[2])
        header:SetScript("OnClick", function(self)
            folded[self.kind] = not folded[self.kind] or nil
            Layout()
        end)
        UI.Tooltip(header, kind[2], "Click to fold or unfold this group.")
        w.paletteHeaders[#w.paletteHeaders + 1] = header
        for _, t in ipairs(B().TYPES) do
            if t.kind == kind[1] then
                local b = UI.Button(list, t.title, 160, 19)
                b.label:SetWidth(150)
                b.kind = t.kind
                local key = t.key
                b:SetScript("OnClick", function() AddFromPalette(key) end)
                if t.help then UI.Tooltip(b, t.title, t.help) end
                w.paletteButtons[key] = b
                w.paletteButtons[#w.paletteButtons + 1] = b
            end
        end
    end
    Layout = function()
        y = 0
        for _, header in ipairs(w.paletteHeaders) do
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", 0, y)
            header.label:SetText((folded[header.kind] and "+ " or "- ") .. header.title)
            y = y - 16
            for _, b in ipairs(w.paletteButtons) do
                if b.kind == header.kind then
                    b:SetShown(not folded[header.kind])
                    if not folded[header.kind] then
                        b:ClearAllPoints()
                        b:SetPoint("TOPLEFT", 0, y)
                        y = y - 20
                    end
                end
            end
            y = y - 6
        end
        list:SetHeight(math.max(1, -y))
        if w.PlacePalette then w.PlacePalette() end
    end
    w.FoldGroup = function(kind, fold) folded[kind] = fold or nil; Layout() end
    Layout()
    w.palette, w.paletteList, w.paletteOffset = palette, list, 0
    -- A scroll bar on the right: a track, and a handle as tall as the part you see. Drag it, or click the track.
    local track = CreateFrame("Button", nil, palette, UI.BACKDROP_TEMPLATE)
    track:SetPoint("TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", 0, 0)
    track:SetWidth(6)
    UI.Backdrop(track, "panelAlt", "panelAlt")
    local thumb = CreateFrame("Button", nil, track, UI.BACKDROP_TEMPLATE)
    thumb:SetWidth(6)
    UI.Backdrop(thumb, "border", "border")
    thumb:SetScript("OnEnter", function(self) UI.Backdrop(self, "accent", "accent") end)
    thumb:SetScript("OnLeave", function(self) if not w.paletteDrag then UI.Backdrop(self, "border", "border") end end)
    w.paletteTrack, w.paletteThumb = track, thumb
    local function Most() return math.max(0, -y - (palette:GetHeight() or 0)) end
    local function PlacePalette()
        local most = Most()
        w.paletteOffset = math.max(0, math.min(most, w.paletteOffset))
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", palette, "TOPLEFT", 0, w.paletteOffset)
        -- The bar only when there's more than fits.
        local view = palette:GetHeight() or 0
        track:SetShown(most > 0)
        if most > 0 and view > 0 then
            local h = math.max(24, view * view / -y)
            thumb:SetHeight(h)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", track, "TOP", 0, -(view - h) * (w.paletteOffset / most))
            w.paletteThumbSpan = view - h
        end
    end
    w.PlacePalette = PlacePalette
    thumb:SetScript("OnMouseDown", function()
        local _, cy = GetCursorPosition()
        w.paletteDrag = { y = cy / thumb:GetEffectiveScale(), offset = w.paletteOffset }
    end)
    thumb:SetScript("OnMouseUp", function()
        w.paletteDrag = nil
        UI.Backdrop(thumb, "border", "border")
    end)
    track:SetScript("OnClick", function(self)
        -- Jump: the handle's middle to where you clicked.
        local _, cy = GetCursorPosition()
        cy = cy / self:GetEffectiveScale()
        local top = self:GetTop() or 0
        local span = w.paletteThumbSpan or 1
        local at = (top - cy - (thumb:GetHeight() or 0) / 2) / math.max(1, span)
        w.paletteOffset = at * Most()
        PlacePalette()
    end)
    -- Dragging the handle, as the cursor moves.
    track:SetScript("OnUpdate", function()
        local d = w.paletteDrag
        if not d then return end
        if not IsMouseButtonDown("LeftButton") then
            w.paletteDrag = nil
            UI.Backdrop(thumb, "border", "border")
            return
        end
        local _, cy = GetCursorPosition()
        cy = cy / thumb:GetEffectiveScale()
        local span = math.max(1, w.paletteThumbSpan or 1)
        w.paletteOffset = d.offset + (d.y - cy) / span * Most()
        PlacePalette()
    end)
    palette:SetScript("OnMouseWheel", function(_, delta)
        w.paletteOffset = w.paletteOffset - delta * 40
        PlacePalette()
    end)
    palette:SetScript("OnSizeChanged", PlacePalette)
    PlacePalette()

    -- The canvas.
    w.canvas = CreateFrame("Frame", nil, w, UI.BACKDROP_TEMPLATE)
    w.canvas:SetPoint("TOPLEFT", 192, -44)
    w.canvas:SetPoint("BOTTOMRIGHT", -12, 30)
    UI.Backdrop(w.canvas, "panelAlt", "border")
    w.canvas:SetClipsChildren(true)
    w.canvas:EnableMouse(true)
    w.canvas:EnableMouseWheel(true)
    w.board = CreateFrame("Frame", nil, w.canvas)
    w.board:SetSize(4000, 4000)
    w.wireLayer = CreateFrame("Frame", nil, w.board)
    w.wireLayer:SetAllPoints()
    w.wireLayer:SetFrameLevel(w.board:GetFrameLevel() + 1) -- under the nodes
    w.panX, w.panY = 0, 0
    Place()
    w.canvas:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            local cx, cy = GetCursorPosition()
            w.panning = { x = cx, y = cy, panX = w.panX, panY = w.panY }
        end
    end)
    w.canvas:SetScript("OnMouseUp", function() w.panning = nil end)
    w.canvas:SetScript("OnMouseWheel", function(_, delta)
        zoom = math.max(0.5, math.min(1.5, zoom + delta * 0.1))
        w.board:SetScale(zoom)
        Place()
        DrawWires()
    end)
    w.empty = UI.Text(w.canvas, "Add a node from the left: start with one of the Starts (an item used, arriving at a place...), "
        .. "then an Action, and drag a wire from the first one's right dot to the other's left dot.", 12, "muted", "CENTER")
    w.empty:SetPoint("CENTER")
    w.empty:SetWidth(420)
    w.hint = UI.Text(w, "Drag a node by its title. Drag from a dot on the right to a dot on the left to join them; right-click a dot "
        .. "to unjoin, a title to delete. Drag the background to look around; mouse wheel to zoom.", 10, "muted")
    w.problems = UI.Text(w, "", 11, "bad", "RIGHT")
    w.problems:SetPoint("TOPRIGHT", -46, -16)
    w.problems:SetPoint("LEFT", w, "LEFT", 470, 0)
    w.problems:SetWordWrap(false)
    w.hint:SetPoint("BOTTOMLEFT", 16, 10)
    w.hint:SetPoint("RIGHT", -16, 0)
    w.hint:SetJustifyH("LEFT")

    -- Dragging nodes, panning and drawing a wire as the cursor moves; letting go joins a wire.
    w:SetScript("OnUpdate", function()
        if dragging then
            if not IsMouseButtonDown("LeftButton") then
                dragging = nil
                return
            end
            local cx, cy = CursorOnBoard()
            local node = dragging.node
            node.x = math.floor(dragging.startX + cx - dragging.cursorX)
            node.y = math.floor(dragging.startY + cy - dragging.cursorY)
            dragging.frame:ClearAllPoints()
            dragging.frame:SetPoint("TOPLEFT", w.board, "TOPLEFT", node.x, -node.y)
            DrawWires()
        elseif w.panning then
            local cx, cy = GetCursorPosition()
            local scale = w:GetEffectiveScale()
            w.panX = w.panning.panX + (cx - w.panning.x) / scale
            w.panY = w.panning.panY + (cy - w.panning.y) / scale
            Place()
        elseif connecting then
            if IsMouseButtonDown("LeftButton") then
                DrawWires()
            else
                Editor.Drop()
            end
        end
    end)
    w:SetScript("OnHide", function() dragging, connecting, w.panning = nil, nil, nil end)
    w:Hide()
end

-- Let go of a wire: on an input dot, join them.
function Editor.Drop()
    local c = connecting
    connecting = nil
    if not c then return end
    for id, f in pairs(frames) do
        for _, dot in ipairs(f.dots) do
            if dot.isIn and dot:IsMouseOver() then
                local ok, why = B().Connect(bp, c.from, c.out, id, dot.port)
                if not ok then RPF.Print(why) end
                return
            end
        end
    end
    DrawWires()
end

-- Start a wire by hand (for tests and keyboard-free use): from a node's output to another's input.
function Editor.Join(from, out, to, inp)
    return B().Connect(bp, from, out, to, inp)
end

function Editor.Open(id)
    bp = B().Get(id)
    if not bp then return nil end
    if not window then Build() end
    window:Show()
    window:Raise()
    Render()
    return window
end

function Editor.Editing() return window and window:IsShown() and bp end

RPF.Listen("BLUEPRINTS_CHANGED", function()
    if not window or not window:IsShown() then return end
    -- Typing in a node: keep the box (redraw the rest next time).
    for _, f in pairs(frames) do
        for _, c in ipairs(f.controls) do
            if c.HasFocus and c:HasFocus() then return end
        end
    end
    Render()
end)
RPF.Listen("ITEMS_CHANGED", function() Render() end)
RPF.Listen("PLACES_CHANGED", function() Render() end)

-- Forge > Blueprints -------------------------------------------------------------------------------------------------

local page
local selected
local ROWS = 11

local function Selected() return selected and B().Get(selected) end

-- "Starts: Item used (Mug of Ale), Arrive at a place (any Camp)".
function Editor.Summary(blueprint)
    local starts, count = {}, 0
    for _, node in pairs(blueprint.nodes) do
        count = count + 1
        local t = B().Type(node.type)
        if t and t.kind == "start" then
            local param = t.params and t.params[1]
            starts[#starts + 1] = t.title .. (param and (" (" .. B().ValueText(param[2], node.p[param[1]]) .. ")") or "")
        end
    end
    table.sort(starts)
    return count, starts
end

local view = "free" -- the list: "free" (places, emotes...) or "items" (item workflows)

local function RenderPage()
    if not page then return end
    local all = {}
    for _, bpRow in ipairs(B().All()) do
        -- A quest's blueprints are in Forge > Quest maker.
        local owned = B().OwnerItem(bpRow) ~= nil
        if not bpRow.quest and (view == "items") == owned then all[#all + 1] = bpRow end
    end
    page.view:SetValue(view)
    for i, row in ipairs(page.rows) do
        local bpRow = all[i]
        row:SetShown(bpRow ~= nil)
        if bpRow then
            row.id = bpRow.id
            row.name:SetText(bpRow.name .. (bpRow.on and "" or ("  " .. UI.ColorCode("muted") .. "(off)|r"))
                .. (bpRow.from and ("  " .. UI.ColorCode("muted") .. "(from " .. bpRow.from .. ")|r") or ""))
            local count, starts = Editor.Summary(bpRow)
            local owner = B().OwnerItem(bpRow)
            local item = owner and RPF.Items and RPF.Items.Get(owner)
            row.sub:SetText(item and ("Workflow of " .. item.name .. "  -  " .. count .. " nodes")
                or (count .. " nodes" .. (#starts > 0 and ("  -  " .. starts[1]) or "")))
            UI.Backdrop(row, bpRow.id == selected and "selected" or "panel", bpRow.id == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#all == 0)
    page.empty:SetText(view == "items" and "No item workflows yet.\n\nOpen an item in Forge > Items and use its Workflow "
        .. "tab: a blueprint that starts when the item is used, and goes with the item." or page.emptyText)
    local blueprint = Selected()
    local e = page.editor
    e:SetShown(blueprint ~= nil)
    if not blueprint then return end
    if not e.name.box:HasFocus() then e.name:SetValue(blueprint.name) end
    e.on:Refresh()
    local count, starts = Editor.Summary(blueprint)
    local problems = B().Problems(blueprint)
    e.summary:SetText(count == 0 and (UI.ColorCode("muted") .. "Empty: open the editor to add nodes.|r")
        or ("Starts when: " .. (#starts > 0 and table.concat(starts, "; ") or (UI.ColorCode("bad") .. "nothing (add a Start)|r"))
            .. (#problems > 0 and ("\n\n" .. UI.ColorCode("bad") .. "To check: " .. table.concat(problems, "; ") .. ".|r") or "")))
end

UI.RegisterPage({
    key = "blueprints",
    title = "Blueprints",
    section = "Forge",
    sectionOrder = 5,
    order = 40,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Blueprints", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New", 70, 24, "primary")
        new:SetPoint("TOPLEFT", 170, -24)
        new:SetScript("OnClick", function()
            local blueprint = B().New()
            selected = blueprint.id
            RenderPage()
            Editor.Open(blueprint.id)
        end)
        -- Free-standing blueprints, or the workflows of your items.
        page.view = UI.Segmented(frame, { { "free", "Free-standing" }, { "items", "Item workflows" } }, 130, function(key)
            view = key
            RenderPage()
        end)
        page.view:SetPoint("TOPLEFT", 28, -54)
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
            row:SetScript("OnClick", function(self) selected = self.id; RenderPage() end)
            row:SetScript("OnDoubleClick", function(self) Editor.Open(self.id) end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "No blueprints yet.\n\nClick + New: a canvas opens where you put nodes and join them "
            .. "with wires. For example: Item used (a Healing Potion), then an If with Health below 10, then Heal 8 on Yes "
            .. "and a line in your RP chat on No.\n\nBlueprints only do what RP Forge offers, and only to your own character.", 11, "muted")
        page.emptyText = page.empty:GetText()
        page.empty:SetPoint("TOPLEFT", 28, -86)
        page.empty:SetWidth(272)

        local e = CreateFrame("Frame", nil, frame)
        e:SetPoint("TOPLEFT", 324, -64)
        e:SetPoint("BOTTOMRIGHT", -28, 16)
        page.editor = e
        e.name = UI.Field(e, "NAME", 260, 50, function(text)
            local blueprint = Selected()
            if blueprint then blueprint.name = strtrim(text) ~= "" and strtrim(text) or "A blueprint"; RenderPage() end
        end)
        e.name:SetPoint("TOPLEFT", 0, 0)
        e.on = UI.Toggle(e, "On", nil, function() local b = Selected() return b and b.on end,
            function(on) local b = Selected(); if b then b.on = on; RenderPage() end end)
        e.on:SetPoint("TOPLEFT", 280, -20)
        e.on:SetWidth(60)
        e.open = UI.Button(e, "Open the editor", 150, 28, "primary")
        e.open:SetPoint("TOPLEFT", 0, -60)
        e.open:SetScript("OnClick", function() if selected then Editor.Open(selected) end end)
        e.delete = UI.Button(e, "Delete", 80, 24)
        e.delete:SetPoint("TOPRIGHT", 0, -16)
        e.delete:SetScript("OnClick", function(self)
            local id = selected
            UI.ShowMenu(self, { { "Delete this blueprint", function()
                B().Remove(id)
                local first = B().All()[1]
                selected = first and first.id
                RenderPage()
            end }, { "Keep it", nil } })
        end)
        e.summary = UI.Text(e, "", 12, "text")
        e.summary:SetPoint("TOPLEFT", 0, -104)
        e.summary:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.summary:SetJustifyH("LEFT")
        e.summary:SetSpacing(3)
        e.safe = UI.Text(e, "Blueprints only do what RP Forge offers (no typed code), only to your own character, "
            .. "and never with your real items, gold, or the game's chat.", 10, "muted")
        e.safe:SetPoint("BOTTOMLEFT", 0, 0)
        e.safe:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.safe:SetJustifyH("LEFT")
        e:Hide()
    end,
    onShow = function()
        if not Selected() or Selected().quest then
            selected = nil
            for _, b in ipairs(B().All()) do if not b.quest then selected = b.id break end end
        end
        local sel = Selected()
        if sel then view = B().OwnerItem(sel) and "items" or "free" end
        RenderPage()
    end,
})

RPF.Listen("BLUEPRINTS_CHANGED", function() if page and page:IsVisible() then RenderPage() end end)
RPF.Listen("BLUEPRINTS_LISTED", function() if page and page:IsVisible() then RenderPage() end end)
