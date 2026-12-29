-- RP Forge: messages between players.
--
-- Uses the game's hidden addon messages. Every message is
--     <protocol>\t<kind>\t<payload>
-- where <kind> names what it is (V = version). Features register a handler per kind.
-- Messages are queued and sent at a steady pace so the game never throttles us.
--
-- Reach: guild, party/raid, whispers, and a hidden chat channel that every RP Forge user joins,
-- so players outside your guild and group can be reached too.
local _, RPF = ...

local Comm = {}
RPF.Comm = Comm

Comm.PREFIX = "RPForge"
Comm.CHANNEL_NAME = "RPForgeNet"

local MAX_LENGTH = 250
local BURST, REFILL_PER_SECOND = 6, 1

local handlers = {}
local queue = {}
local tokens = BURST
local ticker

local SendAddon = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
local RegisterPrefix = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix

-- Names ------------------------------------------------------------------------

local function PlayerName()
    local name, realm = UnitFullName("player")
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

-- A sender in a short, comparable form (no realm when it is our own realm).
function Comm.ShortName(sender)
    if Ambiguate then return Ambiguate(sender or "", "none") end
    return (tostring(sender or ""):gsub("%-.*$", ""))
end

function Comm.IsSelf(sender)
    local short = Comm.ShortName(sender)
    return short == UnitName("player") or sender == PlayerName()
end

-- The hidden channel -------------------------------------------------------------

function Comm.ChannelID()
    local id = GetChannelName(Comm.CHANNEL_NAME)
    return (id and id > 0) and id or nil
end

local function HideChannelFromChat()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local frame = _G["ChatFrame" .. i]
        if frame and ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(frame, Comm.CHANNEL_NAME) end
    end
end

-- A new channel gets the lowest free number. The game's own channels (General /1, Trade /2, LocalDefense /3,
-- LookingForGroup /4) are joined a little after login, so RP Forge waits for them and never takes their numbers.
local MAX_CHANNELS = 20

local function FreeNumber()
    for i = 1, MAX_CHANNELS do
        if (GetChannelName(i) or 0) == 0 then return i end
    end
    return nil
end

-- Safe when the number it would get is past the game's channels (/5 or higher), or, after waiting a while for them,
-- anything but /1. Never /1: that's General's.
function Comm.SafeToJoin(patient)
    local n = FreeNumber()
    if not n or n == 1 then return false end
    return n >= 5 or patient == true
end

local joining = false

-- General's number when it isn't /1 (it was pushed off by an older RP Forge), or nil.
function Comm.GeneralElsewhere()
    for i = 2, MAX_CHANNELS do
        local id, name = GetChannelName(i)
        if (id or 0) > 0 and type(name) == "string" and not RPF.IsSecret(name) and name:match("^General") then return i end
    end
    return nil
end

-- /1 is empty: say once how to put General back (RP Forge won't take /1 meanwhile).
local told = false
local function TellAboutGeneral()
    if told or FreeNumber() ~= 1 then return end
    told = true
    local n = Comm.GeneralElsewhere()
    RPF.Print("your /1 is empty" .. (n and (" and General is /" .. n) or "") .. ". RP Forge leaves /1 for General: type "
        .. (n and ("/leave " .. n .. " and then ") or "") .. "/join General to put it back, and RP Forge joins its own "
        .. "channel right after. /rpf channel shows your channels.")
end

-- One timer waiting to try again at a time (the channel events can call JoinChannel too).
local retrying = false
local function Later(seconds, fn)
    if retrying then return end
    retrying = true
    C_Timer.After(seconds, function() retrying = false; fn() end)
end

local function Ready()
    HideChannelFromChat()
    RPF.Send("CHANNEL_READY")
end

local function JoinChannel(attempt)
    if not RPF.db.settings.network then return end
    local id = Comm.ChannelID()
    if id == 1 then
        -- Joined before General (older RP Forge): give /1 back, join again later.
        if LeaveChannelByName then LeaveChannelByName(Comm.CHANNEL_NAME) end
        Later(15, function() JoinChannel(1) end)
        return
    end
    if id then Ready() return end
    if joining then return end
    if not Comm.SafeToJoin(attempt >= 8) then
        -- Wait for the game's channels (about two minutes before settling for what's there). Joining or leaving a
        -- channel tries again too (below).
        if attempt >= 8 then TellAboutGeneral() end
        -- Keep looking (every 15 seconds at first, then every 30): it joins as soon as it can.
        Later(attempt < 8 and 15 or 30, function() JoinChannel(attempt + 1) end)
        return
    end
    joining = true
    if JoinTemporaryChannel then JoinTemporaryChannel(Comm.CHANNEL_NAME) end
    C_Timer.After(2, function()
        joining = false
        if Comm.ChannelID() then
            Ready()
        else
            RPF.Debug("could not join the RP Forge channel; trying again.")
            Later(30, function() JoinChannel(attempt + 1) end)
        end
    end)
end
Comm.JoinChannel = JoinChannel

-- /rpf channel: your channel numbers, and RP Forge's, and join now if it can.
function Comm.ChannelReport()
    local lines = {}
    for i = 1, MAX_CHANNELS do
        local id, name = GetChannelName(i)
        if (id or 0) > 0 then lines[#lines + 1] = "/" .. i .. " " .. tostring(RPF.IsSecret(name) and "?" or name) end
    end
    RPF.Print("your channels: " .. (#lines > 0 and table.concat(lines, ", ") or "none"))
    if not RPF.db.settings.network then
        RPF.Print("Player messages are off (Settings > General), so RP Forge has no channel.")
        return
    end
    local id = Comm.ChannelID()
    if id then RPF.Print(Comm.CHANNEL_NAME .. " is /" .. id .. ".") return end
    if FreeNumber() == 1 then
        told = false
        TellAboutGeneral()
        return
    end
    RPF.Print("joining " .. Comm.CHANNEL_NAME .. " now.")
    JoinChannel(40)
end

-- Who's offline -------------------------------------------------------------------
-- Whispering someone who has logged out makes the game say "No player named ... is currently playing."
-- RP Forge whispers RP Forge users nearby (typing, dice, health), and people who spoke a moment ago may
-- have logged out since. So: when the game says that about someone RP Forge just whispered, the line is
-- hidden, and they aren't whispered for a while, until they're heard from again.

local OFFLINE_FOR = 10 * 60 -- seconds before trying someone again
local OURS_WITHIN = 5       -- seconds: a "no player named" this soon after our whisper is ours
local offline = {}          -- bare name -> GetTime() it was found offline
local whispered = {}        -- bare name -> GetTime() of our last whisper

local function Bare(name) return strlower((tostring(name or ""):gsub("%-.*$", ""))) end
Comm.Bare = Bare

function Comm.IsOffline(name)
    local at = offline[Bare(name)]
    if not at then return false end
    if GetTime() - at > OFFLINE_FOR then
        offline[Bare(name)] = nil
        return false
    end
    return true
end

-- Heard from them: they're online.
function Comm.SeenOnline(name)
    offline[Bare(name)] = nil
end

local notFoundPattern
local function NotFound(message)
    if not notFoundPattern then
        local format = type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" and ERR_CHAT_PLAYER_NOT_FOUND_S
            or "No player named '%s' is currently playing."
        notFoundPattern = "^" .. format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    end
    return tostring(message or ""):match(notFoundPattern)
end

-- A "no player named" line: if it's about someone RP Forge just whispered, note them offline and say so
-- (true: hide the line). Your own whispers aren't RP Forge's, so their line still shows.
function Comm.OnNotFound(message)
    if RPF.IsSecret(message) then return false end
    local name = NotFound(message)
    if not name then return false end
    local bare = Bare(name)
    local at = whispered[bare]
    if not at or GetTime() - at > OURS_WITHIN then return false end
    offline[bare] = GetTime()
    return true
end

-- Sending ------------------------------------------------------------------------

local function Flush()
    while #queue > 0 and tokens >= 1 do
        local item = table.remove(queue, 1)
        local target = item.target
        local ok = true
        if item.channel == "CHANNEL" then
            target = Comm.ChannelID()
            ok = target ~= nil
        end
        if ok and item.channel == "WHISPER" and Comm.IsOffline(target) then ok = false end
        if ok then
            tokens = tokens - 1
            if item.channel == "WHISPER" then whispered[Bare(target)] = GetTime() end
            RPF.SafeCall("send " .. item.channel, SendAddon, Comm.PREFIX, item.text, item.channel, target)
        end
    end
    if #queue == 0 and tokens >= BURST and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function EnsureTicker()
    if ticker then return end
    ticker = C_Timer.NewTicker(1 / REFILL_PER_SECOND, function()
        tokens = math.min(BURST, tokens + 1)
        Flush()
    end)
end

-- Send a message. channel: "GUILD", "PARTY", "RAID", "WHISPER" (with target) or "CHANNEL".
function Comm.Send(kind, payload, channel, target)
    if not RPF.db.settings.network then return false end
    local text = RPF.PROTOCOL_VERSION .. "\t" .. kind .. "\t" .. tostring(payload or "")
    if #text > MAX_LENGTH then
        RPF.LogError("comm", "message too long (" .. #text .. "): " .. kind)
        return false
    end
    if channel == "GUILD" and not IsInGuild() then return false end
    if (channel == "PARTY" or channel == "RAID") and not IsInGroup() then return false end
    if channel == "CHANNEL" and not Comm.ChannelID() then return false end
    if channel == "WHISPER" and Comm.IsOffline(target) then return false end
    queue[#queue + 1] = { text = text, channel = channel, target = target }
    Flush()
    EnsureTicker()
    return true
end

-- A message longer than one: sent in parts ("ML": id, part, of, kind, piece) and put back together on the
-- other side, then handled as kind. Whispers only (one person: an item, a long answer).
local longSerial = 0
local PIECE = 190
local MAX_PIECES = 100 -- (40 before 0.10.10; a book's pages need more)
function Comm.SendLong(kind, payload, channel, target)
    payload = tostring(payload or "")
    local count = math.max(1, math.ceil(#payload / PIECE))
    if count > MAX_PIECES then
        RPF.LogError("comm", "message too long even in parts (" .. #payload .. "): " .. kind)
        return false
    end
    longSerial = longSerial + 1
    local id = tostring(time() % 100000) .. longSerial
    local sep = "\030"
    for i = 1, count do
        local piece = payload:sub((i - 1) * PIECE + 1, i * PIECE)
        if not Comm.Send("ML", id .. sep .. i .. sep .. count .. sep .. kind .. sep .. piece, channel, target) then return false end
    end
    return true
end

-- The group channel that fits right now, or nil when not grouped.
-- (Classic has no instance groups, so only raid and party.)
function Comm.GroupChannel()
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

-- Send to every place other RP Forge users might hear it.
function Comm.Broadcast(kind, payload)
    Comm.Send(kind, payload, "GUILD")
    local group = Comm.GroupChannel()
    if group then Comm.Send(kind, payload, group) end
    Comm.Send(kind, payload, "CHANNEL")
end

-- Receiving ------------------------------------------------------------------------

-- handler(payload, sender, channel, protocol)
function Comm.On(kind, handler)
    handlers[kind] = handler
end

RPF.OnEvent("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= Comm.PREFIX or Comm.IsSelf(sender) then return end
    Comm.SeenOnline(sender)
    local protocol, kind, payload = tostring(text):match("^(%d+)\t([^\t]+)\t(.*)$")
    if not protocol then return end
    protocol = tonumber(protocol)
    local handler = handlers[kind]
    if handler then
        handler(payload, sender, channel, protocol)
    end
end)

-- Parts of long messages, by sender and id, until all have come (or a minute has gone by).
local parts = {}
Comm.On("ML", function(payload, sender, channel, protocol)
    local id, i, count, kind, piece = tostring(payload):match("^([^\030]+)\030(%d+)\030(%d+)\030([^\030]+)\030(.*)$")
    if not id then return end
    i, count = tonumber(i), tonumber(count)
    if count < 1 or count > MAX_PIECES or i < 1 or i > count then return end
    local now = GetTime()
    for key, entry in pairs(parts) do if now - entry.at > 60 then parts[key] = nil end end
    local key = tostring(sender) .. "#" .. id
    local entry = parts[key] or { at = now, got = 0, pieces = {} }
    parts[key] = entry
    if not entry.pieces[i] then
        entry.pieces[i] = piece
        entry.got = entry.got + 1
    end
    if entry.got < count then return end
    parts[key] = nil
    local handler = handlers[kind]
    if handler and kind ~= "ML" then handler(table.concat(entry.pieces), sender, channel, protocol) end
end)

RPF.Listen("DATA_READY", function()
    if RegisterPrefix then RegisterPrefix(Comm.PREFIX) end
end)

RPF.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then
        C_Timer.After(10, function() JoinChannel(1) end)
    end
end)

-- Your channels changed (General came back to /1, say): join if RP Forge is still waiting.
local started = false
RPF.OnEvent("PLAYER_ENTERING_WORLD", function() started = true end)
RPF.OnEvent("CHANNEL_UI_UPDATE", function()
    if not started or joining or Comm.ChannelID() or not (RPF.db and RPF.db.settings and RPF.db.settings.network) then return end
    C_Timer.After(2, function() JoinChannel(40) end) -- one try (no new waiting)
end)

-- Hide the game's "No player named ..." for RP Forge's own whispers; anyone who speaks is online.
RPF.Listen("DATA_READY", function()
    if ChatFrame_AddMessageEventFilter then
        ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, message)
            local ok, ours = pcall(Comm.OnNotFound, message)
            return ok and ours or false
        end)
    end
end)
for _, event in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE",
    "CHAT_MSG_PARTY", "CHAT_MSG_RAID", "CHAT_MSG_WHISPER", "CHAT_MSG_GUILD" }) do
    RPF.OnEvent(event, function(_, sender)
        if type(sender) == "string" and not RPF.IsSecret(sender) then Comm.SeenOnline(sender) end
    end)
end

