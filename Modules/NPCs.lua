-- RP Forge: NPCs (0.9 Packs & Quests, part 4).
--
-- The characters of your stories, kept like places: a game NPC you saved by targeting it (matched by its NPC id,
-- or its name), or an NPC of your own (made up, played by you or someone else: matched by who plays them). Each
-- has a name, a title, a few words, a home place and where they were last seen. Quests and bounties use them:
-- Meet someone (you target them), Defeat someone (a game NPC dies while you target it, or a player loses a duel to
-- you), and Wanted bounties on them. They travel with the quests that use them, and in packs.
--
-- RPF.db.npcs = { { id, uid, name, title, kind = "game" | "own", gameName, npcId, playedBy, text, place,
--                   map, x, y, seen, from, pack } }
-- A "who" in a node is an NPC's id, or "player:Name" for a player character (Wanted bounties on players).
local _, RPF = ...
local UI = RPF.UI

local NPCs = {}
RPF.NPCs = NPCs

NPCs.KINDS = { { "game", "Game NPC" }, { "own", "My own" } }

local function Changed() RPF.Send("NPCS_CHANGED") end
local function Me() return (RPF.PlayerName and RPF.PlayerName("player")) or UnitName("player") end

-- Names from messages may carry a realm; the one you targeted may not.
local function Same(a, b)
    if not a or not b then return false end
    return a == b or tostring(a):match("^[^-]+") == tostring(b):match("^[^-]+")
end
NPCs.Same = Same

-- Data ---------------------------------------------------------------------------------------------------------

function NPCs.All()
    RPF.db.npcs = RPF.db.npcs or {}
    return RPF.db.npcs
end

function NPCs.Get(id)
    if id == nil then return nil end
    for _, n in ipairs(NPCs.All()) do if n.id == id then return n end end
    return nil
end

function NPCs.ByUid(uid)
    if uid == nil then return nil end
    for _, n in ipairs(NPCs.All()) do if n.uid == uid then return n end end
    return nil
end

function NPCs.IdOf(uid)
    local n = NPCs.ByUid(uid)
    return n and n.id
end

function NPCs.New(fields)
    fields = fields or {}
    local n = 1
    for _, other in ipairs(NPCs.All()) do n = math.max(n, (other.id or 0) + 1) end
    local npc = { id = n, uid = "RPN-" .. tostring(Me()) .. "-" .. time() .. "-" .. n,
        name = strtrim(tostring(fields.name or "A new NPC")):sub(1, 50), title = fields.title or "",
        kind = fields.kind or "own", gameName = fields.gameName, npcId = fields.npcId, playedBy = fields.playedBy, text = "" }
    if RPF.Road then
        local map, x, y = RPF.Road.Position()
        if map and x then npc.map, npc.x, npc.y, npc.seen = map, x, y, time() end
    end
    table.insert(NPCs.All(), npc)
    Changed()
    return npc
end

function NPCs.Set(id, key, value)
    local npc = NPCs.Get(id)
    if not npc then return end
    if key == "name" then value = strtrim(tostring(value or "")):sub(1, 50); if value == "" then value = "An NPC" end end
    if key == "title" then value = strtrim(tostring(value or "")):sub(1, 40) end
    npc[key] = value
    Changed()
end

function NPCs.Remove(id)
    local all = NPCs.All()
    for i, n in ipairs(all) do
        if n.id == id then table.remove(all, i); Changed(); return end
    end
end

-- "Grek, the Smuggler"
function NPCs.FullName(npc)
    if not npc then return "someone who's gone" end
    return npc.name .. ((npc.title and npc.title ~= "") and (", " .. npc.title) or "")
end

-- A who in words: "Grek", "Kiri (a player)".
function NPCs.WhoText(value)
    if type(value) == "string" then
        local name = value:match("^player:(.+)$")
        if name then return name .. " (a player)" end
    end
    local npc = NPCs.Get(value)
    return npc and npc.name or "someone who's gone"
end

-- Where they were last seen: "Westfall", or nil.
function NPCs.SeenText(npc)
    if not npc or not npc.map then return nil end
    return RPF.RoadMap and RPF.RoadMap.Name(RPF.Road and RPF.Road.ZoneOf(npc.map) or npc.map) or nil
end

-- Who a unit is: { player = "Name" } for a player, { name, npcId } for an NPC, or nil (none, or hidden).
local function Plain(v) if RPF.IsSecret(v) then return nil end return v end

function NPCs.WhoOf(unit)
    if not Plain(UnitExists(unit)) then return nil end
    local player = RPF.PlayerName(unit)
    if player then return { player = player } end
    if Plain(UnitIsPlayer(unit)) then return nil end
    local name = Plain(UnitName(unit))
    local guid = RPF.UnitGUID(unit)
    local npcId = guid and tonumber(tostring(guid):match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if not name and not npcId then return nil end
    return { name = name, npcId = npcId, guid = guid }
end

-- Is who (from WhoOf, a kill or a duel) the one a node means (an NPC's id, or "player:Name")?
function NPCs.Matches(value, who)
    if value == nil or not who then return false end
    if type(value) == "string" then
        local name = value:match("^player:(.+)$")
        return (name and who.player and Same(name, who.player)) or false
    end
    local npc = NPCs.Get(value)
    if not npc then return false end
    if npc.kind == "own" then return (npc.playedBy and who.player and Same(npc.playedBy, who.player)) or false end
    if who.player then return false end
    if npc.npcId and who.npcId then return npc.npcId == who.npcId end
    return (who.name and npc.gameName and who.name:lower() == npc.gameName:lower()) or false
end

-- The NPCs a who is (several can be the same game NPC).
function NPCs.Find(who)
    local list = {}
    for _, npc in ipairs(NPCs.All()) do if NPCs.Matches(npc.id, who) then list[#list + 1] = npc end end
    return list
end

function NPCs.Targeting(value) return NPCs.Matches(value, NPCs.WhoOf("target")) end

-- Save your target: a game NPC (or the one you have of it), or a new NPC of your own played by the player.
-- Returns the NPC, or nil and why.
function NPCs.FromTarget()
    local who = NPCs.WhoOf("target")
    if not who then return nil, "Target an NPC, or the player who plays one of yours." end
    local found = NPCs.Find(who)
    if found[1] then return found[1], nil, true end
    if who.player then
        return NPCs.New({ name = "A new NPC", kind = "own", playedBy = who.player })
    end
    return NPCs.New({ name = who.name or "An NPC", kind = "game", gameName = who.name, npcId = who.npcId })
end

-- Sharing: an NPC as data (its home place stays behind), and one received. ---------------------------------------

function NPCs.Pack(npc)
    return { uid = npc.uid, name = npc.name, title = npc.title, kind = npc.kind, gameName = npc.gameName, npcId = npc.npcId,
        playedBy = npc.playedBy, text = npc.text, map = npc.map, x = npc.x, y = npc.y, seen = npc.seen }
end

-- Add (or update) an NPC someone shared. Your own NPCs stay as they are. Returns its id.
function NPCs.Receive(data, from, o)
    if type(data) ~= "table" or type(data.uid) ~= "string" or type(data.name) ~= "string" then return nil end
    o = o or {}
    local npc = NPCs.ByUid(data.uid)
    if npc and not npc.from and not npc.pack then return npc.id end
    if not npc then
        local n = 1
        for _, other in ipairs(NPCs.All()) do n = math.max(n, (other.id or 0) + 1) end
        npc = { id = n, uid = data.uid:sub(1, 80) }
        table.insert(NPCs.All(), npc)
    end
    npc.name = data.name:sub(1, 50)
    npc.title = tostring(data.title or ""):sub(1, 40)
    npc.kind = data.kind == "game" and "game" or "own"
    npc.gameName = type(data.gameName) == "string" and data.gameName:sub(1, 60) or nil
    npc.npcId = tonumber(data.npcId)
    npc.playedBy = type(data.playedBy) == "string" and data.playedBy:sub(1, 60) or nil
    npc.text = tostring(data.text or ""):sub(1, 500)
    if tonumber(data.map) and tonumber(data.x) and tonumber(data.y) then
        npc.map, npc.x, npc.y, npc.seen = tonumber(data.map), tonumber(data.x), tonumber(data.y), tonumber(data.seen)
    end
    npc.from, npc.pack = from or "someone", o.pack
    Changed()
    return npc.id
end

-- Meeting and defeating -----------------------------------------------------------------------------------------

local alive = {}    -- guid -> who: game NPCs you targeted alive (and could fight)
local defeated = {} -- guid -> true: each NPC is defeated once

local function Defeated(who)
    if who.guid then
        if defeated[who.guid] then return end
        defeated[who.guid] = true
    end
    RPF.Send("NPC_DEFEATED", who)
end
NPCs.Defeated = Defeated

local function Seen(who)
    local map, x, y
    if RPF.Road then map, x, y = RPF.Road.Position() end
    if not map or not x then return end
    for _, npc in ipairs(NPCs.Find(who)) do npc.map, npc.x, npc.y, npc.seen = map, x, y, time() end
end

-- Your target died: a game NPC you or your group got (not someone else's).
local function CheckTargetDead()
    local guid = RPF.UnitGUID("target")
    local who = guid and alive[guid]
    if not who or not Plain(UnitIsDead("target")) then return end
    alive[guid] = nil
    if Plain(UnitIsTapDenied and UnitIsTapDenied("target")) then return end
    Defeated(who)
end
NPCs.CheckTargetDead = CheckTargetDead

RPF.OnEvent("PLAYER_TARGET_CHANGED", function()
    local who = NPCs.WhoOf("target")
    if not who then return end
    if who.guid and not who.player then
        if Plain(UnitIsDead("target")) then return end -- a body isn't a meeting
        if Plain(UnitCanAttack("player", "target")) then alive[who.guid] = who end
    end
    Seen(who)
    RPF.Send("NPC_MET", who)
end)
RPF.OnEvent("UNIT_HEALTH", function(unit) if unit == "target" then CheckTargetDead() end end)

-- The combat log, where the game still gives it: a killing blow by you or your group.
if CombatLogGetCurrentEventInfo then
    local frame = CreateFrame("Frame")
    if pcall(frame.RegisterEvent, frame, "COMBAT_LOG_EVENT_UNFILTERED") then
        frame:SetScript("OnEvent", function()
            RPF.SafeCall("npcs combat log", function()
                local _, sub, _, _, _, _, _, guid, name = CombatLogGetCurrentEventInfo()
                if sub ~= "PARTY_KILL" or RPF.IsSecret(guid) or type(guid) ~= "string" then return end
                local npcId = tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
                if not npcId then return end
                alive[guid] = nil
                Defeated({ guid = guid, npcId = npcId, name = Plain(name) })
            end)
        end)
    end
end

-- Duels you win: "Kiri has defeated Bram in a duel" (the game's own words, in any language).
local function Pattern(format)
    if type(format) ~= "string" then return nil end
    local order = {}
    local p = format:gsub("%%(%d)%$s", function(i) order[#order + 1] = tonumber(i); return "\001" end)
    p = p:gsub("%%s", function() order[#order + 1] = #order + 1; return "\001" end)
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\001", "(.+)")
    return "^" .. p .. "$", order
end
local duelPatterns = {}
for _, key in ipairs({ "DUEL_WINNER_KNOCKOUT", "DUEL_WINNER_RETREAT" }) do
    local p, order = Pattern(_G[key])
    if p then duelPatterns[#duelPatterns + 1] = { p, order } end
end

function NPCs.OnSystem(message)
    if type(message) ~= "string" or RPF.IsSecret(message) then return end
    for _, d in ipairs(duelPatterns) do
        local got = { message:match(d[1]) }
        if #got >= 2 then
            local by = {}
            for i, n in ipairs(d[2]) do by[n] = got[i] end
            if Same(by[1], Me()) and by[2] then Defeated({ player = by[2] }) end
            return
        end
    end
end
RPF.OnEvent("CHAT_MSG_SYSTEM", function(message) NPCs.OnSystem(message) end)

-- World > NPCs ----------------------------------------------------------------------------------------------------

local ROWS = 11
local page
local selected

local function Selected() return selected and NPCs.Get(selected) end

local Render

local function Ago(t)
    if not t then return "" end
    local s = time() - t
    if s < 86400 then return "today" end
    local d = math.floor(s / 86400)
    return d == 1 and "yesterday" or (d .. " days ago")
end

local function BuildEditor(frame)
    local e = CreateFrame("Frame", nil, frame)
    e:SetPoint("TOPLEFT", 324, -64)
    e:SetPoint("BOTTOMRIGHT", -28, 16)
    page.editor = e

    e.name = UI.Field(e, "NAME", 220, 50, function(text) if selected then NPCs.Set(selected, "name", text) end end)
    e.name:SetPoint("TOPLEFT", 0, 0)
    e.title = UI.Field(e, "TITLE  " .. UI.ColorCode("muted") .. "(the Smuggler)|r", 180, 40, function(text) if selected then NPCs.Set(selected, "title", text) end end)
    e.title:SetPoint("TOPLEFT", 232, 0)
    e.delete = UI.Button(e, "Delete", 70, 24)
    e.delete:SetPoint("TOPRIGHT", 0, -16)
    e.delete:SetScript("OnClick", function(self)
        local id = selected
        UI.ShowMenu(self, { { "Delete this NPC", function()
            NPCs.Remove(id)
            local first = NPCs.All()[1]
            selected = first and first.id
            Render()
        end }, { "Keep them", nil } })
    end)

    local kindLabel = UI.Text(e, "KIND", 10, "muted")
    kindLabel:SetPoint("TOPLEFT", 0, -50)
    local choices = {}
    for _, k in ipairs(NPCs.KINDS) do choices[#choices + 1] = { k[1], k[2] } end
    e.kind = UI.Segmented(e, choices, 90, function(kind) if selected then NPCs.Set(selected, "kind", kind) end end)
    e.kind:SetPoint("TOPLEFT", 0, -66)
    e.who = UI.Text(e, "", 11, "muted")
    e.who:SetPoint("TOPLEFT", 200, -56)
    e.who:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.who:SetJustifyH("LEFT")
    e.useTarget = UI.Button(e, "Use my target", 120, 22)
    e.useTarget:SetPoint("TOPLEFT", 200, -72)
    e.useTarget:SetScript("OnClick", function()
        local npc = Selected()
        local who = NPCs.WhoOf("target")
        if not npc then return end
        if npc.kind == "own" then
            if not who or not who.player then RPF.Print("target the player who plays " .. npc.name .. "."); return end
            npc.playedBy = who.player
        else
            if not who or who.player then RPF.Print("target the game NPC " .. npc.name .. " is."); return end
            npc.gameName, npc.npcId = who.name, who.npcId
        end
        Changed()
    end)
    UI.Tooltip(e.useTarget, "Use my target", "A game NPC: the one you target is them. Your own NPC: the player you target plays them.")

    e.words = UI.TextArea(e, "WHO THEY ARE", 50, 500, function(text) local npc = Selected(); if npc then npc.text = text end end)
    e.words:SetPoint("TOPLEFT", 0, -104)
    e.words:SetPoint("RIGHT", e, "RIGHT", 0, 0)

    local homeLabel = UI.Text(e, "HOME", 10, "muted")
    homeLabel:SetPoint("TOPLEFT", 0, -180)
    e.home = UI.MakeDropdown(UI.Button(e, "", 170, 24))
    e.home:SetPoint("TOPLEFT", 0, -196)
    e.home:SetScript("OnClick", function(self)
        local npc = Selected()
        if not npc then return end
        local items = { { "None", function() NPCs.Set(npc.id, "place", nil) end, checked = npc.place == nil } }
        for _, p in ipairs(RPF.Places and RPF.Places.All() or {}) do
            local id = p.id
            items[#items + 1] = { p.name, function() NPCs.Set(npc.id, "place", id) end, checked = npc.place == id }
        end
        UI.ShowMenu(self, items)
    end)
    UI.Tooltip(e.home, "Home", "One of your places (World > Places) where they can be found.")
    e.seen = UI.Text(e, "", 11, "muted")
    e.seen:SetPoint("TOPLEFT", 186, -182)
    e.seen:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.seen:SetJustifyH("LEFT")
    e.seenHere = UI.Button(e, "Seen here", 90, 24)
    e.seenHere:SetPoint("TOPLEFT", 186, -196)
    e.seenHere:SetScript("OnClick", function()
        local npc = Selected()
        local map, x, y = RPF.Road.Position()
        if not npc or not x then RPF.Print("there's no map position here (inside a dungeon, or on a flight)."); return end
        npc.map, npc.x, npc.y, npc.seen = map, x, y, time()
        Changed()
    end)
    UI.Tooltip(e.seenHere, "Seen here", "Mark where you're standing as where they were last seen. Targeting them does this too.")
    e.wanted = UI.Button(e, "Wanted bounty", 120, 24, "primary")
    e.wanted:SetPoint("LEFT", e.seenHere, "RIGHT", 8, 0)
    e.wanted:SetScript("OnClick", function() local npc = Selected(); if npc and RPF.Bounties then RPF.Bounties.WantedWindow(npc.id) end end)
    UI.Tooltip(e.wanted, "Wanted bounty", "Put a bounty on them: offer it to the player you target, with a reward in RP coins.")

    e.snap = RPF.RoadMap.New(e)
    e.snap.showPlaces = false
    e.snap:SetPoint("TOPLEFT", 0, -230)
    e.noMap = UI.Text(e, "Not seen anywhere yet: target them, or click Seen here where they are.", 11, "muted")
    e.noMap:SetPoint("TOPLEFT", 0, -236)
    RPF.RoadMap.ClickToEnlarge(e.snap, function() local npc = Selected() return npc and npc.name end)
    e:Hide()
end

Render = function()
    if not page then return end
    local all = NPCs.All()
    local here = NPCs.WhoOf("target")
    for i, row in ipairs(page.rows) do
        local npc = all[i]
        row:SetShown(npc ~= nil)
        if npc then
            row.id = npc.id
            local targeted = here and NPCs.Matches(npc.id, here)
            row.name:SetText(NPCs.FullName(npc) .. (targeted and ("  " .. UI.ColorCode("good") .. "(your target)|r") or ""))
            local seen = NPCs.SeenText(npc)
            row.sub:SetText((npc.kind == "game" and "Game NPC" or "My own") .. (seen and ("  -  " .. seen) or "")
                .. (npc.from and ("  -  from " .. npc.from) or ""))
            UI.Backdrop(row, npc.id == selected and "selected" or "panel", npc.id == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#all == 0)
    local npc = Selected()
    local e = page.editor
    e:SetShown(npc ~= nil)
    if not npc then return end
    if not e.name.box:HasFocus() then e.name:SetValue(npc.name) end
    if not e.title.box:HasFocus() then e.title:SetValue(npc.title) end
    if not e.words.edit:HasFocus() then e.words:SetValue(npc.text) end
    e.kind:SetValue(npc.kind)
    if npc.kind == "own" then
        e.who:SetText(npc.playedBy and ("Played by " .. npc.playedBy) or "Played by nobody yet: target who plays them.")
    else
        e.who:SetText(npc.gameName and ("In the game: " .. npc.gameName .. (npc.npcId and (" (NPC " .. npc.npcId .. ")") or ""))
            or "Not linked yet: target them in the game.")
    end
    local home = npc.place and RPF.Places and RPF.Places.Get(npc.place)
    e.home.label:SetText(home and home.name or "None")
    local seen = NPCs.SeenText(npc)
    e.seen:SetText(seen and ("Last seen: " .. seen .. (npc.seen and (", " .. Ago(npc.seen)) or "")) or "")
    e.noMap:SetShown(npc.map == nil)
    e.snap:SetShown(npc.map ~= nil)
    if npc.map then
        local width = math.max(200, e:GetWidth())
        e.snap:Draw(npc.map, {}, { { kind = "stay", name = npc.name, where = seen or "", at = 0, map = npc.map, x = npc.x, y = npc.y } },
            width, math.max(100, e:GetHeight() - 230), true)
    end
end

UI.RegisterPage({
    key = "npcs",
    title = "NPCs",
    section = "World",
    sectionOrder = 4,
    order = 20,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "NPCs", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local fromTarget = UI.Button(frame, "+ My target", 100, 24, "primary")
        fromTarget:SetPoint("TOPLEFT", 120, -24)
        fromTarget:SetScript("OnClick", function()
            local npc, why = NPCs.FromTarget()
            if not npc then RPF.Print(why); return end
            selected = npc.id
            Render()
        end)
        UI.Tooltip(fromTarget, "Your target", "Save the game NPC you target, or make an NPC of your own played by the player you target.")
        local own = UI.Button(frame, "+ My own", 90, 24)
        own:SetPoint("LEFT", fromTarget, "RIGHT", 6, 0)
        own:SetScript("OnClick", function()
            local npc = NPCs.New({ kind = "own" })
            selected = npc.id
            Render()
            page.editor.name.box:SetFocus()
        end)
        UI.Tooltip(own, "An NPC of your own", "A character you make up: played by you, or by whoever you pick.")

        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -64 - (i - 1) * 44)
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
        page.empty = UI.Text(frame, "No NPCs yet.\n\nTarget an NPC in the world and click + My target, or click + My own "
            .. "for a character you make up (target whoever plays them). Quests can then ask you to meet or defeat them, "
            .. "and you can put a Wanted bounty on them.", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -70)
        page.empty:SetWidth(272)
        BuildEditor(frame)
    end,
    onShow = function()
        if not Selected() then
            local first = NPCs.All()[1]
            selected = first and first.id
        end
        Render()
    end,
})

local function Refresh() if page and page:IsVisible() then Render() end end
RPF.Listen("NPCS_CHANGED", Refresh)
RPF.Listen("PLACES_CHANGED", Refresh)
RPF.Listen("NPC_MET", Refresh)

RPF.AddCommand("npc", "Save your target as an NPC (World > NPCs)", function()
    local npc, why, had = NPCs.FromTarget()
    if not npc then RPF.Print(why); return end
    RPF.Print((had and "you already have " or "saved ") .. NPCs.FullName(npc) .. ". Open World > NPCs to change them.")
end)
