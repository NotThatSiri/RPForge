-- RP Forge: things you read (0.10.10): letters, books, documents, posters and maps.
--
-- An item of a writing kind has pages (item.pages, each up to PAGE_MAX letters; how many depends on the kind),
-- may be written in one of your languages (item.writtenIn: readers see the words they know, the rest in the
-- language), a letter may be sealed for someone (item.sealFor: only they can break the seal; item.sealBroken
-- once they have), and a map has a spot (item.map = { map, x, y }, drawn on the game's own map art). The
-- pages travel with the item when it's given, traded, sold or packed (Giving.Pack).
--
-- The window: one page at a time on paper (the Parchment theme's colours, like the Book), with Write it for
-- the items you made.
local _, RPF = ...
local UI = RPF.UI

local Writing = {}
RPF.Writing = Writing

-- How many pages each writing kind can have.
Writing.KINDS = { letter = 2, document = 2, poster = 1, book = 8, map = 1 }
Writing.PAGE_MAX = 1000

local TITLE_FONT = "Fonts\\MORPHEUS.TTF" -- the game's book lettering
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- a filled circle, for the wax seal
local WIDTH, HEIGHT = 520, 620
local MAP_W, MAP_H = 456, 250

local function Changed()
    RPF.Send("ITEMS_CHANGED")
    RPF.Send("BAG_CHANGED")
end

function Writing.IsWriting(item) return item ~= nil and Writing.KINDS[item.kind] ~= nil end
function Writing.MaxPages(item) return Writing.KINDS[item.kind] or 1 end

-- Yours: you made it (not given to you).
function Writing.Mine(item) return item ~= nil and not item.from end

-- Its pages, or nil when nothing is written on it.
function Writing.Pages(item)
    if type(item.pages) == "table" and #item.pages > 0 then return item.pages end
    return nil
end

function Writing.HasWords(item)
    for _, p in ipairs(Writing.Pages(item) or {}) do if p ~= "" then return true end end
    return item.kind == "map" and type(item.map) == "table" and item.map.map ~= nil
end

-- Something to open: words on it, a map, or a seal.
function Writing.Readable(item)
    return Writing.IsWriting(item) and (Writing.HasWords(item) or Writing.Mine(item) or (item.sealFor or "") ~= "")
end

-- Seals ----------------------------------------------------------------------------------------------------

local function Short(name) return (tostring(name or ""):match("^([^%-]+)") or ""):lower() end

function Writing.IsAddressee(item)
    local me = RPF.PlayerName and RPF.PlayerName("player") or UnitName("player")
    return (item.sealFor or "") ~= "" and Short(item.sealFor) == Short(me)
end

-- Sealed for someone and not broken yet (your own letters you can always read).
function Writing.Sealed(item)
    return (item.sealFor or "") ~= "" and not item.sealBroken and not Writing.Mine(item)
end

function Writing.BreakSeal(item)
    if not Writing.Sealed(item) or not Writing.IsAddressee(item) then return false end
    item.sealBroken = true
    Changed()
    return true
end

-- Writing it (your own items) -----------------------------------------------------------------------------

function Writing.SetPage(item, i, text)
    item.pages = type(item.pages) == "table" and item.pages or {}
    i = math.max(1, math.min(Writing.MaxPages(item), i))
    for k = #item.pages + 1, i - 1 do item.pages[k] = "" end
    item.pages[i] = tostring(text or ""):sub(1, Writing.PAGE_MAX)
    RPF.Send("ITEMS_CHANGED")
end

function Writing.AddPage(item)
    item.pages = type(item.pages) == "table" and item.pages or {}
    if #item.pages == 0 then item.pages[1] = "" end
    if #item.pages >= Writing.MaxPages(item) then return nil end
    item.pages[#item.pages + 1] = ""
    RPF.Send("ITEMS_CHANGED")
    return #item.pages
end

function Writing.RemovePage(item, i)
    if type(item.pages) ~= "table" or not item.pages[i] then return end
    table.remove(item.pages, i)
    RPF.Send("ITEMS_CHANGED")
end

function Writing.SetLanguage(item, id)
    item.writtenIn = id
    RPF.Send("ITEMS_CHANGED")
end

function Writing.SetSeal(item, name)
    name = strtrim(tostring(name or "")):sub(1, 60)
    item.sealFor = name ~= "" and name or nil
    item.sealBroken = nil
    Changed()
end

function Writing.SetSpot(item, map, x, y)
    item.map = map and { map = map, x = x, y = y } or nil
    Changed()
end

-- Reading it -----------------------------------------------------------------------------------------------

local taught = {} -- the pages that taught you a little this session

-- Page i as you see it: in a language you don't fully know, the words you know and the rest in it. Returns the
-- text and whether any of it is in the language.
function Writing.ShownPage(item, i)
    local text = (Writing.Pages(item) or {})[i] or ""
    local L = RPF.Languages
    if Writing.Mine(item) or not item.writtenIn or not L or not L.ReadWritten then return text, false end
    local shown, foreign = L.ReadWritten(text, item.writtenIn)
    local key = tostring(item.uid or item.id) .. ":" .. i
    if foreign and not taught[key] then
        taught[key] = true
        L.Heard(item.writtenIn, text)
    end
    return shown, foreign
end

local function LanguageName(id)
    return id and RPF.Languages and RPF.Languages.Name(id) or nil
end

-- Lines for its tooltip: { text, r, g, b }.
function Writing.TooltipLines(item)
    local lines = {}
    if not Writing.IsWriting(item) then return lines end
    local lang = LanguageName(item.writtenIn)
    if lang then lines[#lines + 1] = { "Written in " .. lang, 1, 1, 1 } end
    if (item.sealFor or "") ~= "" then
        if item.sealBroken then
            lines[#lines + 1] = { "Its seal is broken (it was for " .. item.sealFor .. ")", 0.7, 0.7, 0.7 }
        else
            lines[#lines + 1] = { "Sealed for " .. item.sealFor, 1, 0.45, 0.35 }
        end
    end
    if item.kind == "map" and type(item.map) == "table" and item.map.map and RPF.RoadMap then
        local zone = RPF.RoadMap.Name(item.map.map)
        if zone then lines[#lines + 1] = { "A map of " .. zone, 1, 1, 1 } end
    end
    local pages = Writing.Pages(item)
    if pages and #pages > 1 then lines[#lines + 1] = { #pages .. " pages", 1, 1, 1 } end
    -- (Only on your own copies: not on an offer's preview.)
    if item.id and RPF.Items.Get(item.id) == item and Writing.Readable(item) then
        lines[#lines + 1] = { "<Right-click to read>", 0.12, 1, 0 }
    end
    return lines
end

-- The window ---------------------------------------------------------------------------------------------------

local win
local shownId     -- the item shown
local page = 1
local writing = false -- writing it (your own) or reading it

local function Colour(key)
    return RPF.Book and RPF.Book.Colour and RPF.Book.Colour(key) or UI.Color(key)
end

local function Ink(fs, key)
    local c = Colour(key or "text")
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetShadowColor(0, 0, 0, 0)
end

local function Text(parent, text, size, key, justify)
    local fs = UI.Text(parent, text, size, key, justify)
    Ink(fs, key)
    return fs
end

local function Item() return shownId and RPF.Items.Get(shownId) or nil end

local Render

local function SpotPins(item)
    local m = item.map
    if type(m) ~= "table" or not m.map or not m.x then return {} end
    return { { kind = "stay", name = item.name, where = item.name, map = m.map, x = m.x, y = m.y } }
end

local function Build()
    win = CreateFrame("Frame", "RPForgeReading", UIParent, UI.BACKDROP_TEMPLATE)
    win:SetSize(WIDTH, HEIGHT)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    tinsert(UISpecialFrames, "RPForgeReading")
    -- Dark leather around a sheet of paper (like the Book).
    win:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
    win:SetBackdropColor(0.24, 0.14, 0.07, 1)
    win:SetBackdropBorderColor(0.45, 0.30, 0.16, 1)

    local paper = CreateFrame("Frame", nil, win, UI.BACKDROP_TEMPLATE)
    paper:SetPoint("TOPLEFT", 12, -12)
    paper:SetPoint("BOTTOMRIGHT", -12, 12)
    paper:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
    local bg, edge = Colour("panel"), Colour("border")
    paper:SetBackdropColor(bg[1], bg[2], bg[3], 1)
    paper:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
    win.paper = paper

    win.title = Text(paper, "", 20, "text")
    win.title:SetFont(TITLE_FONT, 20, "")
    win.title:SetPoint("TOPLEFT", 20, -16)
    win.title:SetPoint("RIGHT", -40, 0)
    win.title:SetJustifyH("LEFT")
    win.byline = Text(paper, "", 11, "muted")
    win.byline:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -4)
    win.byline:SetPoint("RIGHT", -20, 0)
    win.byline:SetJustifyH("LEFT")

    win.close = CreateFrame("Button", nil, paper)
    win.close:SetSize(24, 24)
    win.close:SetPoint("TOPRIGHT", -8, -8)
    win.close.label = Text(win.close, "x", 18, "muted", "CENTER")
    win.close.label:SetFont(TITLE_FONT, 18, "")
    win.close.label:SetPoint("CENTER")
    win.close:SetScript("OnClick", function() win:Hide() end)
    win.close:SetScript("OnEnter", function(self) Ink(self.label, "accent") end)
    win.close:SetScript("OnLeave", function(self) Ink(self.label, "muted") end)

    -- The body: a map (maps), then the page.
    local body = CreateFrame("Frame", nil, paper)
    body:SetPoint("TOPLEFT", 20, -68)
    body:SetPoint("BOTTOMRIGHT", -20, 118)
    win.body = body

    win.mapFrame = CreateFrame("Frame", nil, body, UI.BACKDROP_TEMPLATE)
    win.mapFrame:SetSize(MAP_W + 6, MAP_H + 6)
    win.mapFrame:SetPoint("TOPLEFT", 0, 0)
    win.mapFrame:SetBackdrop({ bgFile = UI.WHITE, edgeFile = UI.WHITE, edgeSize = 1 })
    local alt = Colour("panelAlt")
    win.mapFrame:SetBackdropColor(alt[1], alt[2], alt[3], 1)
    win.mapFrame:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
    win.snap = RPF.RoadMap.New(win.mapFrame, Colour)
    win.snap:SetPoint("TOPLEFT", 3, -3)
    win.mapNone = Text(win.mapFrame, "", 12, "muted", "CENTER")
    win.mapNone:SetPoint("CENTER")
    win.mapNone:SetWidth(MAP_W - 40)
    -- Click the map: open it large.
    win.mapFrame:EnableMouse(true)
    win.mapFrame:SetScript("OnMouseUp", function()
        local item = Item()
        if item and type(item.map) == "table" and item.map.map then
            RPF.RoadMap.OpenLarge(item.map.map, {}, SpotPins(item), nil, item.name)
        end
    end)

    -- Reading: the page's words, scrolled when long.
    local scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    UI.SkinScrollBar(scroll)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetSize(WIDTH - 90, 10)
    scroll:SetScrollChild(holder)
    win.words = Text(holder, "", 13, "text")
    win.words:SetPoint("TOPLEFT", 0, 0)
    win.words:SetWidth(WIDTH - 90)
    win.words:SetJustifyH("LEFT")
    win.words:SetJustifyV("TOP")
    win.words:SetSpacing(3)
    win.scroll, win.holder = scroll, holder

    -- Writing: the page in a box to type in.
    win.edit = UI.TextArea(body, "PAGE 1", 200, Writing.PAGE_MAX, function(text)
        local item = Item()
        if item and Writing.Mine(item) then Writing.SetPage(item, page, text) end
        win.count:SetText((#text) .. " / " .. Writing.PAGE_MAX)
    end)
    win.edit:SetPoint("BOTTOMRIGHT", 0, 0)
    win.count = Text(body, "", 10, "muted", "RIGHT")
    win.count:SetPoint("TOPRIGHT", win.edit, "TOPRIGHT", 0, 0)

    -- The seal: wax over the page until it's broken.
    local seal = CreateFrame("Frame", nil, paper)
    seal:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    seal:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
    seal:SetFrameLevel(body:GetFrameLevel() + 30)
    seal.wax = seal:CreateTexture(nil, "ARTWORK")
    seal.wax:SetTexture(ROUND)
    seal.wax:SetSize(92, 92)
    seal.wax:SetPoint("CENTER", 0, 40)
    local red = Colour("accent")
    seal.wax:SetVertexColor(red[1], red[2], red[3], 1)
    seal.ring = seal:CreateTexture(nil, "ARTWORK", nil, 1)
    seal.ring:SetTexture(ROUND)
    seal.ring:SetSize(64, 64)
    seal.ring:SetPoint("CENTER", seal.wax, "CENTER")
    seal.ring:SetVertexColor(red[1] * 0.75, red[2] * 0.75, red[3] * 0.75, 1)
    seal.mark = seal:CreateFontString(nil, "OVERLAY")
    seal.mark:SetFont(TITLE_FONT, 30, "")
    seal.mark:SetPoint("CENTER", seal.wax, "CENTER", 0, -1)
    seal.mark:SetTextColor(0.95, 0.75, 0.55, 1)
    seal.text = Text(seal, "", 13, "text", "CENTER")
    seal.text:SetPoint("TOP", seal.wax, "BOTTOM", 0, -14)
    seal.text:SetWidth(WIDTH - 100)
    seal.breakIt = UI.Button(seal, "Break the seal", 140, 26)
    seal.breakIt:SetPoint("TOP", seal.text, "BOTTOM", 0, -14)
    seal.breakIt:SetScript("OnClick", function()
        local item = Item()
        if item and Writing.BreakSeal(item) then
            RPF.Print("you break the seal on " .. RPF.Items.ColouredName(item) .. ".")
            Render()
        end
    end)
    win.seal = seal

    -- Turning pages.
    win.prev = UI.Button(paper, "<", 30, 24)
    win.prev:SetPoint("BOTTOM", paper, "BOTTOM", -80, 84)
    win.prev:SetScript("OnClick", function() page = page - 1; Render() end)
    win.next = UI.Button(paper, ">", 30, 24)
    win.next:SetPoint("BOTTOM", paper, "BOTTOM", 80, 84)
    win.next:SetScript("OnClick", function() page = page + 1; Render() end)
    win.pageText = Text(paper, "", 12, "muted", "CENTER")
    win.pageText:SetPoint("BOTTOM", paper, "BOTTOM", 0, 90)

    -- Reading: Write it (yours), the map large.
    win.writeIt = UI.Button(paper, "Write it", 110, 26)
    win.writeIt:SetPoint("BOTTOMLEFT", 16, 14)
    win.writeIt:SetScript("OnClick", function() writing = true; Render() end)
    UI.Tooltip(win.writeIt, "Write it", "Write on it, or change what's written.")
    win.large = UI.Button(paper, "Open the map large", 150, 26)
    win.large:SetPoint("LEFT", win.writeIt, "RIGHT", 8, 0)
    win.large:SetScript("OnClick", function()
        local item = Item()
        if item and type(item.map) == "table" and item.map.map then
            RPF.RoadMap.OpenLarge(item.map.map, {}, SpotPins(item), nil, item.name)
        end
    end)

    -- Writing: the language, the seal or the spot, pages, Done.
    win.lang = UI.MakeDropdown(UI.Button(paper, "", 190, 24))
    win.lang:SetPoint("BOTTOMLEFT", 16, 48)
    win.lang:SetScript("OnClick", function(self)
        local item = Item()
        if not item then return end
        local list = { { "Plain words (no language)", function() Writing.SetLanguage(item, nil); Render() end,
            checked = item.writtenIn == nil } }
        for _, l in ipairs(RPF.Languages and RPF.Languages.Known() or {}) do
            if not (RPF.Glyph and RPF.Glyph.Language and RPF.Glyph.Language.IsNoTongue(l.id)) then
                local id = l.id
                list[#list + 1] = { l.name, function() Writing.SetLanguage(item, id); Render() end, checked = item.writtenIn == id }
            end
        end
        UI.ShowMenu(self, list)
    end)
    UI.Tooltip(win.lang, "Written in", "Write it in one of your languages: readers see the words they know, and the rest in the language. You always read your own.")

    win.sealLabel = Text(paper, "SEALED FOR", 10, "muted")
    win.sealLabel:SetPoint("LEFT", win.lang, "RIGHT", 12, 0)
    win.sealFor = UI.EditBox(paper, 150, 24)
    win.sealFor:SetPoint("LEFT", win.sealLabel, "RIGHT", 6, 0)
    win.sealFor:SetMaxLetters(60)
    win.sealFor:SetScript("OnTextChanged", function(self, userInput)
        local item = Item()
        if userInput and item and Writing.Mine(item) then Writing.SetSeal(item, self:GetText()) end
    end)
    win.sealFor:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    UI.Tooltip(win.sealFor, "Sealed for", "A character's name: only they can break the seal and read it. Leave it empty for an open letter.")

    win.here = UI.Button(paper, "Mark where I stand", 140, 24)
    win.here:SetPoint("LEFT", win.lang, "RIGHT", 8, 0)
    win.here:SetScript("OnClick", function()
        local item = Item()
        local map, x, y = RPF.Road and RPF.Road.Position()
        if not item then return end
        if not (map and x) then RPF.Print("there's no map here to mark."); return end
        Writing.SetSpot(item, map, x, y)
        Render()
    end)
    win.pick = UI.Button(paper, "Pick on the map", 120, 24)
    win.pick:SetPoint("LEFT", win.here, "RIGHT", 6, 0)
    win.pick:SetScript("OnClick", function()
        local item = Item()
        if not item then return end
        local id = item.id
        local maps = RPF.Places and RPF.Places.MapChoices() or {}
        local start = (type(item.map) == "table" and item.map.map) or (RPF.Road and RPF.Road.Position())
        if not start then
            for _, m in ipairs(maps) do if m.map then start = m.map break end end
        end
        if not start then RPF.Print("there's no map to pick a spot on."); return end
        RPF.RoadMap.OpenLarge(start, {}, SpotPins(item), nil, "Where is it? Click the spot.",
            { maps = maps, onPick = function(m, x, y)
                local it = RPF.Items.Get(id)
                if it then Writing.SetSpot(it, m, x, y); Render() end
            end })
    end)

    win.addPage = UI.Button(paper, "Add a page", 100, 26)
    win.addPage:SetPoint("BOTTOMLEFT", 16, 14)
    win.addPage:SetScript("OnClick", function()
        local item = Item()
        local n = item and Writing.AddPage(item)
        if n then page = n end
        Render()
    end)
    win.removePage = UI.Button(paper, "Remove this page", 130, 26)
    win.removePage:SetPoint("LEFT", win.addPage, "RIGHT", 8, 0)
    win.removePage:SetScript("OnClick", function()
        local item = Item()
        if item then Writing.RemovePage(item, page) end
        Render()
    end)
    win.done = UI.Button(paper, "Done", 90, 26)
    win.done:SetPoint("BOTTOMRIGHT", -16, 14)
    win.done:SetScript("OnClick", function() writing = false; Render() end)

    win:SetScript("OnHide", function() writing = false end)
end

Render = function()
    if not win or not win:IsShown() then return end
    local item = Item()
    if not item then win:Hide() return end
    local mine = Writing.Mine(item)
    if not mine then writing = false end
    local sealed = Writing.Sealed(item)
    local isMap = item.kind == "map"
    local pages = Writing.Pages(item) or {}
    local count = math.max(1, #pages)
    if writing then count = math.max(1, math.min(Writing.MaxPages(item), #pages)) end
    page = math.max(1, math.min(count, page))

    win.title:SetText(item.name)
    local by = item.madeBy or item.from or (mine and (RPF.PlayerName and RPF.PlayerName("player"))) or nil
    local parts = {}
    parts[#parts + 1] = RPF.Items.KindText(item)
    if by then parts[#parts + 1] = "by " .. by end
    local lang = LanguageName(item.writtenIn)
    if lang then parts[#parts + 1] = "written in " .. lang end
    win.byline:SetText(table.concat(parts, "   ·   "))

    -- The map, for maps.
    local mapH = 0
    win.mapFrame:SetShown(isMap and not sealed)
    if isMap and not sealed then
        mapH = MAP_H + 16
        local m = type(item.map) == "table" and item.map or nil
        if m and m.map then
            win.mapNone:Hide()
            win.snap:Show()
            -- (Drawn again only when the spot changes, not on every letter typed.)
            local key = item.id .. ":" .. m.map .. ":" .. tostring(m.x) .. ":" .. tostring(m.y)
            if win.drawn ~= key then
                win.drawn = key
                local w, h = win.snap:Draw(m.map, {}, SpotPins(item), MAP_W, MAP_H, false)
                win.mapSize = { w or MAP_W, h or MAP_H }
            end
            win.mapFrame:SetSize(win.mapSize[1] + 4, win.mapSize[2] + 4)
            mapH = win.mapSize[2] + 16
        else
            win.snap:Hide()
            win.drawn = nil
            win.mapFrame:SetSize(MAP_W + 6, 80)
            mapH = 96
            win.mapNone:SetText(mine and "No spot marked yet. Write it, then Mark where I stand or Pick on the map." or "No spot is marked on this map.")
            win.mapNone:Show()
        end
    end

    -- The page.
    win.seal:SetShown(sealed)
    win.scroll:SetShown(not writing and not sealed)
    win.edit:SetShown(writing)
    win.count:SetShown(writing)
    win.scroll:ClearAllPoints()
    win.scroll:SetPoint("TOPLEFT", 0, -mapH)
    win.scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    win.edit:ClearAllPoints()
    win.edit:SetPoint("TOPLEFT", 0, -mapH)
    win.edit:SetPoint("BOTTOMRIGHT", 0, 0)
    if sealed then
        win.seal.mark:SetText((item.madeBy or item.from or "?"):sub(1, 1):upper())
        if Writing.IsAddressee(item) then
            win.seal.text:SetText("Sealed for you.\nBreak the seal to read it.")
            win.seal.breakIt:Show()
        else
            win.seal.text:SetText("Sealed for " .. item.sealFor .. ".\nOnly they can break the seal.")
            win.seal.breakIt:Hide()
        end
    elseif writing then
        win.edit.label:SetText(isMap and "A NOTE ON THE MAP" or ("PAGE " .. page))
        if not win.edit.edit:HasFocus() then win.edit:SetValue(pages[page] or "") end
        win.count:SetText(#(pages[page] or "") .. " / " .. Writing.PAGE_MAX)
    else
        local shown = Writing.ShownPage(item, page)
        if shown == "" then
            win.words:SetText(isMap and "" or "Nothing is written here.")
            Ink(win.words, "muted")
        else
            win.words:SetText(shown)
            Ink(win.words, "text")
        end
        win.holder:SetHeight(math.max(10, win.words:GetStringHeight() + 8))
        win.scroll:SetVerticalScroll(0)
    end

    -- Pages.
    local turn = count > 1 and not sealed
    win.prev:SetShown(turn)
    win.next:SetShown(turn)
    win.pageText:SetShown(turn)
    if turn then
        win.pageText:SetText("Page " .. page .. " of " .. count)
        win.prev:SetEnabled(page > 1)
        win.next:SetEnabled(page < count)
    end

    -- Buttons.
    local multi = Writing.MaxPages(item) > 1
    win.writeIt:SetShown(mine and not writing)
    win.large:SetShown(not writing and isMap and not sealed and type(item.map) == "table" and item.map.map ~= nil)
    win.large:ClearAllPoints()
    if mine then win.large:SetPoint("LEFT", win.writeIt, "RIGHT", 8, 0) else win.large:SetPoint("BOTTOMLEFT", 16, 14) end
    win.lang:SetShown(writing)
    win.lang.label:SetText("Written in: " .. (lang or "plain words"))
    local letter = item.kind == "letter"
    win.sealLabel:SetShown(writing and letter)
    win.sealFor:SetShown(writing and letter)
    if writing and letter and not win.sealFor:HasFocus() then win.sealFor:SetText(item.sealFor or "") end
    win.here:SetShown(writing and isMap)
    win.pick:SetShown(writing and isMap)
    win.addPage:SetShown(writing and multi)
    win.addPage:SetEnabled(#pages < Writing.MaxPages(item))
    win.removePage:SetShown(writing and multi and #pages > 1)
    win.done:SetShown(writing)
end

-- Open an item to read (or, for your own, to write: write = true).
function Writing.Open(id, write)
    local item = RPF.Items.Get(id)
    if not item or not Writing.IsWriting(item) then return end
    if not win then Build() end
    if shownId ~= id then page = 1 end
    shownId = id
    writing = (write == true or (Writing.Mine(item) and not Writing.HasWords(item))) and Writing.Mine(item)
    win:Show()
    win:Raise()
    Render()
end

RPF.Listen("ITEMS_CHANGED", function() if win and win:IsShown() then Render() end end)
