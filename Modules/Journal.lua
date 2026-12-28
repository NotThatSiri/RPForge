-- RP Forge: the Journal (0.4).
--
-- A journal of your travels, for each of your characters: the people you meet and choose to add, and
-- later what you did together and your own road. Nothing is shared; it stays on your computer.
--
-- People are only in the Journal when you add them: right-click someone (in the world, their portrait,
-- their name in chat, a message in the RP chat) and pick "Add to Journal", or /rpf add with them
-- targeted. RP Forge still remembers the roleplay profiles it hears (Sharing.lua), so "Inspect" works
-- for anyone, added or not.
--
-- RPF.char.journal.people[name] = { added, seen, guid, class, race, level, guild, faction }
-- name is the character's full name as the profile sharing uses it (Sharing.MergedName). What the game
-- tells about them (class, level, guild...) is noted when they're added and again whenever you see them.
local _, RPF = ...
local UI = RPF.UI
local Sharing = RPF.Sharing

local Journal = {}
RPF.Journal = Journal

local function Store()
    if not RPF.char then return nil end
    RPF.char.journal = RPF.char.journal or {}
    RPF.char.journal.people = RPF.char.journal.people or {}
    return RPF.char.journal
end

local function Plain(value)
    if value == nil or RPF.IsSecret(value) then return nil end
    return value
end

-- Names ------------------------------------------------------------------------------------------------

-- The full name of a player unit, or nil (not a player, or the game hides who it is).
function Journal.NameOfUnit(unit)
    if not unit or RPF.IsSecret(unit) or not UnitExists(unit) or not UnitIsPlayer(unit) then return nil end
    return Sharing.MergedName(unit)
end

-- A full name from a name and a realm (as the game's menus give them).
function Journal.FullName(name, realm)
    name, realm = Plain(name), Plain(realm)
    if type(name) ~= "string" or name == "" then return nil end
    if AddOn_Chomp and AddOn_Chomp.NameMergedRealm then
        local ok, merged = pcall(AddOn_Chomp.NameMergedRealm, name, realm)
        if ok and merged then return merged end
    end
    return (realm and realm ~= "" and not name:find("-", 1, true)) and (name .. "-" .. realm) or name
end

local function IsMe(name)
    return name ~= nil and name == Sharing.MergedName("player")
end

-- What the game tells about a player unit.
local function Facts(unit)
    local facts = { guid = Plain(RPF.UnitGUID(unit)) }
    local _, class = UnitClass(unit)
    local race = UnitRace(unit)
    facts.class, facts.race = Plain(class), Plain(race)
    local level = Plain(UnitLevel(unit))
    if type(level) == "number" and level > 0 then facts.level = level end
    local guild = GetGuildInfo and Plain((GetGuildInfo(unit)))
    facts.guild = guild
    facts.faction = Plain((UnitFactionGroup(unit)))
    return facts
end

-- People -----------------------------------------------------------------------------------------------

function Journal.Has(name)
    local store = Store()
    return name ~= nil and store ~= nil and store.people[name] ~= nil
end

function Journal.Get(name)
    local store = Store()
    return store and name and store.people[name] or nil
end

-- Everyone in the Journal: a list of { name, entry }.
function Journal.People()
    local store, list = Store(), {}
    if not store then return list end
    for name, entry in pairs(store.people) do list[#list + 1] = { name = name, entry = entry } end
    return list
end

function Journal.Count()
    local n = 0
    local store = Store()
    if store then for _ in pairs(store.people) do n = n + 1 end end
    return n
end

-- Where you are now: "Goldshire, Elwynn Forest", or just the zone.
local function Here()
    local zone = GetRealZoneText and Plain(GetRealZoneText()) or (GetZoneText and Plain(GetZoneText()))
    local sub = GetSubZoneText and Plain(GetSubZoneText())
    if type(zone) ~= "string" or zone == "" then return nil end
    if type(sub) == "string" and sub ~= "" and sub ~= zone then return sub .. ", " .. zone end
    return zone
end
Journal.Here = Here

-- Note what the game tells about them now (when seen, or added), and where you are.
local function Note(entry, unit)
    for key, value in pairs(Facts(unit)) do
        if value ~= nil then entry[key] = value end
    end
    entry.seen = time()
    entry.where = Here() or entry.where
end

-- Add someone. unit (optional) lets the game fill in their class, race, level and guild.
function Journal.Add(name, unit)
    local store = Store()
    if not store or not name or IsMe(name) then return false end
    if store.people[name] then return true end
    -- met / metWhere: when and where you added them (where you met), never changed after.
    local entry = { added = time(), met = time(), metWhere = Here() }
    if unit and Journal.NameOfUnit(unit) == name then Note(entry, unit) end
    store.people[name] = entry
    Sharing.RequestProfile(name)
    RPF.Print((Ambiguate and Ambiguate(name, "none") or name) .. " added to your Journal.")
    RPF.Send("JOURNAL_ADDED", name)
    RPF.Send("JOURNAL_CHANGED", name)
    return true
end

function Journal.Remove(name)
    local store = Store()
    if not store or not store.people[name] then return end
    store.people[name] = nil
    RPF.Send("JOURNAL_CHANGED", name)
end

-- How you know them ------------------------------------------------------------------------------------
-- In character (what your character thinks they are to each other) and out of character (you, the player).
-- Each is { key, label, colour }. Avoid is out of character only.

Journal.IC_RELATIONS = {
    { "stranger", "Stranger" }, { "acquaintance", "Acquaintance" }, { "friend", "Friend", "good" },
    { "close", "Close friend", "good" }, { "family", "Family", "good" }, { "romance", "Romance", "accent" },
    { "ally", "Ally", "good" }, { "mentor", "Mentor" }, { "student", "Student" }, { "rival", "Rival", "warn" },
    { "foe", "Foe", "bad" },
}
Journal.OOC_RELATIONS = {
    { "met", "Met" }, { "partner", "RP partner", "good" }, { "friend", "Friend", "good" },
    { "guildmate", "Guildmate" }, { "avoid", "Avoid", "bad" },
}

-- The label and colour of a relationship key from one of the lists above, or nil.
function Journal.RelationLabel(list, key)
    if not key then return nil end
    for _, item in ipairs(list) do
        if item[1] == key then return item[2], item[3] or "text" end
    end
    return nil
end

-- Their relationships as coloured text: "Friend", "Rival  /  Avoid (OOC)", or "" when none is set.
function Journal.RelationText(entry)
    if not entry then return "" end
    local parts = {}
    local ic, icColour = Journal.RelationLabel(Journal.IC_RELATIONS, entry.ic)
    if ic then parts[#parts + 1] = UI.ColorCode(icColour) .. ic .. "|r" end
    local ooc, oocColour = Journal.RelationLabel(Journal.OOC_RELATIONS, entry.ooc)
    if ooc then parts[#parts + 1] = UI.ColorCode(oocColour) .. ooc .. " (OOC)|r" end
    return table.concat(parts, "  /  ")
end

-- Change something you wrote about them (ic, ooc, icNote, oocNote, tags, alts). quiet: don't tell the
-- pages (while typing a note, so the page doesn't redraw under you).
local TEXT_LIMIT = 4000
function Journal.Set(name, key, value, quiet)
    local entry = Journal.Get(name)
    if not entry then return end
    if type(value) == "string" then
        value = value:sub(1, TEXT_LIMIT)
        if strtrim(value) == "" then value = nil end
    end
    entry[key] = value
    if not quiet then RPF.Send("JOURNAL_CHANGED", name) end
end

-- Connections: what the game can tell about the two of you -------------------------------------------------


-- Without the realm: "Kiri Stormcrest".
local function Bare(name)
    if type(name) ~= "string" then return "" end
    return (name:gsub("%-.*$", ""))
end

local function GuildMember(name)
    if not (IsInGuild and IsInGuild()) or not GetNumGuildMembers or not GetGuildRosterInfo then return nil end
    local bare = Bare(name)
    for i = 1, (GetNumGuildMembers() or 0) do
        local member, rank, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if Plain(member) and Bare(member) == bare then return { rank = Plain(rank), online = Plain(online) } end
    end
    return nil
end

local function OnFriendsList(name, guid)
    if not C_FriendList then return false end
    if guid and C_FriendList.IsFriend then
        local ok, yes = pcall(C_FriendList.IsFriend, guid)
        if ok and yes then return true end
    end
    if C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        local bare = Bare(name)
        for i = 1, (C_FriendList.GetNumFriends() or 0) do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and Plain(info.name) and Bare(info.name) == bare then return true end
        end
    end
    return false
end

local function Ignored(name)
    if not (C_FriendList and C_FriendList.IsIgnored) then return false end
    local ok, yes = pcall(C_FriendList.IsIgnored, Bare(name))
    return ok and yes == true
end

local inGroup = {} -- names in your group (kept by GroupChanged below)

-- A list of { text, colour } lines about how you're connected: guild, friends list, group, their addon.
function Journal.Connections(name)
    local lines = {}
    local entry = Journal.Get(name) or {}
    local function Line(text, colour) lines[#lines + 1] = { text, colour or "text" } end

    local myGuild = IsInGuild and IsInGuild() and GetGuildInfo and Plain((GetGuildInfo("player"))) or nil
    local member = GuildMember(name)
    if member then
        -- Two lines: guild names are long, and the column is narrow.
        Line("In your guild" .. (myGuild and (" <" .. myGuild .. ">") or ""), "good")
        if member.rank or member.online then
            local rank = member.rank and ("Rank: " .. member.rank) or ""
            Line(rank .. (member.online and ((rank ~= "" and ", " or "") .. "online now") or ""), "good")
        end
    elseif myGuild and entry.guild == myGuild then
        Line("In your guild, <" .. myGuild .. ">", "good")
    elseif entry.guild then
        Line("In the guild <" .. entry.guild .. ">")
    end
    if OnFriendsList(name, entry.guid) then Line("On your friends list", "good") end
    if Ignored(name) then Line("On your ignore list", "bad") end
    if inGroup[name] then Line("In your group now", "good") end

    local fields = Sharing.GetProfile(name)
    local heard = RPF.db.people and RPF.db.people[name]
    fields = fields or (heard and heard.fields)
    local va = fields and Plain(fields.VA)
    if type(va) == "string" and va ~= "" then
        local addons = Sharing.AddonsText and Sharing.AddonsText(va)
        if addons then Line("Uses " .. addons, "muted") end
    end
    local met = entry.met or entry.added
    if met then
        local metWhere = entry.metWhere or (not entry.met and entry.where) or nil
        Line("Met " .. Journal.Ago(met) .. (metWhere and (" at " .. metWhere) or ""), "muted")
    end
    local level = entry.level and ("Level " .. entry.level) or nil
    if level then Line(level .. " when you last saw them", "muted") end
    if #lines == 0 then Line("Nothing the game can tell yet. Seeing them, or a guild or friends list, fills this in.", "muted") end
    return lines
end

-- Ask the game for the guild list (the answer comes as GUILD_ROSTER_UPDATE).
function Journal.RequestGuild()
    if not (IsInGuild and IsInGuild()) then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
end

-- When someone in your Journal comes near ------------------------------------------------------------
--
-- A small card at the top of the screen: "Kiri Stormcrest is nearby", or "joined your group", with when
-- and where you last saw them. Click it to inspect them. At most once every half hour for each person,
-- and not in the first seconds after logging in (when everyone in your group "joins" again).

local TOAST_GAP = 30 * 60
local QUIET_AFTER_LOGIN = 8
local TOAST_SECONDS = 7
local lastToast = {}   -- name -> GetTime(), this session only
local quietUntil = math.huge
local toast, queue = nil, {}

function Journal.ToastsOn() return RPF.db.settings.journalToasts ~= false end

-- "3 days ago", "an hour ago"...
local function Ago(when)
    local s = time() - (when or 0)
    if s < 120 then return "just now" end
    if s < 3600 then return math.floor(s / 60) .. " minutes ago" end
    if s < 7200 then return "an hour ago" end
    if s < 86400 then return math.floor(s / 3600) .. " hours ago" end
    if s < 172800 then return "yesterday" end
    return math.floor(s / 86400) .. " days ago"
end
Journal.Ago = Ago

-- Their roleplay name, or their character name.
local function Shown(name)
    local fields = Sharing.GetProfile(name)
    if fields and type(fields.NA) == "string" and fields.NA ~= "" then return fields.NA, fields end
    return Ambiguate and Ambiguate(name, "none") or name, fields
end

local ShowNext
local function BuildToast()
    toast = CreateFrame("Button", "RPForgeJournalToast", UIParent, UI.BACKDROP_TEMPLATE)
    toast:SetSize(320, 62)
    toast:SetPoint("TOP", 0, -140)
    toast:SetFrameStrata("HIGH")
    toast.serial, toast.hold = 0, false
    UI.Backdrop(toast, "window", "accent")
    toast.icon = UI.IconButton(toast, 40)
    toast.icon:SetPoint("LEFT", 11, 0)
    toast.icon:EnableMouse(false)
    toast.name = UI.Text(toast, "", 13, "accent")
    toast.name:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, -2)
    toast.name:SetPoint("RIGHT", -10, 0)
    toast.name:SetWordWrap(false)
    toast.line = UI.Text(toast, "", 11, "text")
    toast.line:SetPoint("TOPLEFT", toast.name, "BOTTOMLEFT", 0, -3)
    toast.line:SetPoint("RIGHT", -10, 0)
    toast.line:SetWordWrap(false)
    toast.last = UI.Text(toast, "", 10, "muted")
    toast.last:SetPoint("TOPLEFT", toast.line, "BOTTOMLEFT", 0, -3)
    toast.last:SetPoint("RIGHT", -10, 0)
    toast.last:SetWordWrap(false)
    toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    toast:SetScript("OnClick", function(self, button)
        if button == "LeftButton" and self.person then UI.ViewProfile(self.person) end
        self:Hide()
    end)
    toast:SetScript("OnEnter", function(self) self.hold = true end)
    toast:SetScript("OnLeave", function(self) self.hold = false end)
    toast:SetScript("OnHide", function() C_Timer.After(0.3, ShowNext) end)
    toast:Hide()
end

local function HideLater(card, serial)
    C_Timer.After(TOAST_SECONDS, function()
        if card.serial ~= serial or not card:IsShown() then return end
        if card.hold then HideLater(card, serial) return end
        card:Hide()
    end)
end

ShowNext = function()
    if toast and toast:IsShown() then return end
    local item = table.remove(queue, 1)
    if not item then return end
    if not toast then BuildToast() end
    local shown, fields = Shown(item.name)
    toast.person = item.name
    toast.icon:SetIcon(fields and fields.IC and fields.IC ~= "" and (tonumber(fields.IC) or fields.IC) or nil)
    toast.name:SetText(shown)
    local relation = Journal.RelationText(Journal.Get(item.name))
    toast.line:SetText((item.how == "group" and "joined your group" or "is nearby")
        .. (relation ~= "" and ("  -  " .. relation) or ""))
    toast.last:SetText(item.seen and ("Last seen " .. Ago(item.seen) .. (item.where and (" in " .. item.where) or ""))
        or ("Added to your Journal " .. Ago(item.added)))
    toast.serial = (toast.serial or 0) + 1
    toast:Show()
    HideLater(toast, toast.serial)
end

-- how: "near" or "group". seen/where: when and where you saw them before this.
local function Toast(name, how, seen, where, added)
    if not Journal.ToastsOn() or GetTime() < quietUntil then return end
    -- In your group already: they're with you, not news.
    if how ~= "group" and inGroup[name] then return end
    if lastToast[name] and GetTime() - lastToast[name] < TOAST_GAP then return end
    -- Seen moments ago (a /reload, a short walk away): not news.
    if seen and time() - seen < 5 * 60 and how ~= "group" then
        lastToast[name] = GetTime()
        return
    end
    lastToast[name] = GetTime()
    for _, item in ipairs(queue) do if item.name == name then return end end
    queue[#queue + 1] = { name = name, how = how, seen = seen, where = where, added = added }
    ShowNext()
end
Journal.Toast = Toast

-- Seen someone who is in the Journal: a card if it's been a while, and keep what we know up to date.
local function Seen(unit, how)
    local name = Journal.NameOfUnit(unit)
    local entry = name and Journal.Get(name)
    if not entry then return end
    local seen, where = entry.seen, entry.where
    Note(entry, unit)
    Toast(name, how or "near", seen, where, entry.added)
    RPF.Send("JOURNAL_SEEN", name, how or "near")
end
Journal.Seen = Seen

-- inGroup (above): names in your group, to tell who just joined. silent: only learn who is there (after a
-- login or /reload, when everyone "joins" again). A member whose name the game can't tell yet stays in.
local function GroupChanged(silent)
    local now, unknown = {}, false
    local units = {}
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
    else
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    for _, unit in ipairs(units) do
        local name = Journal.NameOfUnit(unit)
        if name then
            now[name] = true
            if not inGroup[name] and not silent then Seen(unit, "group") end
        elseif UnitExists(unit) and not RPF.IsSecret(unit) and not Plain(UnitName(unit)) then
            unknown = true
        end
    end
    if unknown then for name in pairs(inGroup) do now[name] = true end end
    inGroup = now
end

RPF.OnEvent("PLAYER_TARGET_CHANGED", function() Seen("target") end)
RPF.OnEvent("UPDATE_MOUSEOVER_UNIT", function() Seen("mouseover") end)
RPF.OnEvent("NAME_PLATE_UNIT_ADDED", function(unit) if not RPF.IsSecret(unit) then Seen(unit) end end)
RPF.OnEvent("GROUP_ROSTER_UPDATE", function()
    GroupChanged()
    RPF.Send("JOURNAL_CONNECTIONS")
end)
RPF.OnEvent("GUILD_ROSTER_UPDATE", function() RPF.Send("JOURNAL_CONNECTIONS") end)
RPF.OnEvent("FRIENDLIST_UPDATE", function() RPF.Send("JOURNAL_CONNECTIONS") end)
RPF.OnEvent("PLAYER_ENTERING_WORLD", function()
    quietUntil = GetTime() + QUIET_AFTER_LOGIN
    GroupChanged(true)
    C_Timer.After(QUIET_AFTER_LOGIN, function() GroupChanged(true) end)
end)

-- The menu items: Inspect, and Add to (or Remove from) the Journal ---------------------------------------

-- The items for a person, as { label, fn } pairs (used by the game's menus and RP Forge's own).
function Journal.MenuItems(name, unit)
    if not name or IsMe(name) then return {} end
    local items = { { "Inspect", function() UI.ViewProfile(name) end } }
    if Journal.Has(name) then
        items[#items + 1] = { "Remove from Journal", function() Journal.Remove(name) end }
    else
        items[#items + 1] = { "Add to Journal", function() Journal.Add(name, unit) end }
    end
    if RPF.Lessons then
        for _, item in ipairs(RPF.Lessons.MenuItems(name)) do items[#items + 1] = item end
    end
    return items
end

-- The game's right-click menus on players: in the world, portraits, group and raid frames, names in chat,
-- the friends and guild lists.
local MENU_TAGS = {
    "MENU_UNIT_PLAYER", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_RAID", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_FRIEND_OFFLINE",
    "MENU_UNIT_GUILD", "MENU_UNIT_GUILD_OFFLINE", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
    "MENU_UNIT_COMMUNITIES_MEMBER", "MENU_UNIT_CHAT_ROSTER",
}

local function NameFromMenu(contextData)
    if type(contextData) ~= "table" then return nil end
    local unit = Plain(contextData.unit)
    local name = unit and Journal.NameOfUnit(unit)
    if name then return name, unit end
    if unit and UnitExists(unit) and not UnitIsPlayer(unit) then return nil end -- a creature
    return Journal.FullName(contextData.name, contextData.server), nil
end

local function AddToGameMenus()
    if not (Menu and Menu.ModifyMenu) then return end
    for _, tag in ipairs(MENU_TAGS) do
        Menu.ModifyMenu(tag, function(_, root, contextData)
            local ok, name, unit = pcall(NameFromMenu, contextData)
            if not ok or not name or IsMe(name) then return end
            root:CreateDivider()
            root:CreateTitle("RP Forge")
            for _, item in ipairs(Journal.MenuItems(name, unit)) do
                local run = item[2]
                root:CreateButton(item[1], function() RPF.SafeCall("journal menu", run) end)
            end
        end)
    end
end

RPF.Listen("DATA_READY", function()
    Store()
    RPF.SafeCall("journal menus", AddToGameMenus)
end)

RPF.AddCommand("add", "Add your target to your Journal", function()
    local name = Journal.NameOfUnit("target")
    if not name or IsMe(name) then
        RPF.Print("target a player to add them to your Journal.")
        return
    end
    if Journal.Has(name) then
        RPF.Print("they're already in your Journal.")
        return
    end
    Journal.Add(name, "target")
end)
