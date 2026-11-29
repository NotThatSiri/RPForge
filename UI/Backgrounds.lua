-- RP Forge: banner backgrounds from the game's own pictures.
--
-- Three kinds, each picked by a key saved with the profile:
--   races    "Dwarf"                the dressing-room picture behind your character (four pieces, 318 x 383)
--   places   "screen:Name"          a loading screen (dungeons, raids, battlegrounds, continents)
--   classes  "talent:PaladinHoly"   a talent tree's background (four pieces, 320 x 384)
-- Only pictures this client really has are offered: each is checked before it's listed.
local _, RPF = ...
local UI = RPF.UI

local Backgrounds = {}
UI.Backgrounds = Backgrounds

-- Races --------------------------------------------------------------------------------------------

local RACE_PATH = "Interface\\DressUpFrame\\DressUpBackground-"
-- piece number, x, y, width, height
local RACE_PIECES = {
    { 1, 0, 0, 256, 255 },
    { 2, 256, 0, 62, 255 },
    { 3, 0, -255, 256, 128 },
    { 4, 256, -255, 62, 128 },
}
Backgrounds.WIDTH, Backgrounds.HEIGHT = 318, 383

-- Races in the original game, used when the client can't list its races.
local FALLBACK_RACES = {
    { file = "Human", name = "Human" }, { file = "Dwarf", name = "Dwarf" },
    { file = "NightElf", name = "Night Elf" }, { file = "Gnome", name = "Gnome" },
    { file = "Orc", name = "Orc" }, { file = "Scourge", name = "Undead" },
    { file = "Tauren", name = "Tauren" }, { file = "Troll", name = "Troll" },
}

-- Only playable races have dressing-room pictures. The game's race list also holds NPC races (Broken,
-- Fel Orc, Forest Troll...) whose pictures load but are empty, so those are left out.
local PLAYABLE = {
    Human = true, Dwarf = true, NightElf = true, Gnome = true, Orc = true, Scourge = true, Tauren = true,
    Troll = true, BloodElf = true, Draenei = true, Goblin = true, Worgen = true, Pandaren = true,
    Nightborne = true, HighmountainTauren = true, VoidElf = true, LightforgedDraenei = true,
    ZandalariTroll = true, KulTiran = true, DarkIronDwarf = true, Vulpera = true, MagharOrc = true,
    Mechagnome = true, Dracthyr = true, EarthenDwarf = true,
}

-- Places: loading screens. Each lists the file names (or file IDs) it may have; the first one the client
-- has is used. coords: the part of the texture that holds the picture (left, right, top, bottom).
local SCREEN_PATH = "Interface\\Glues\\LoadingScreens\\LoadScreen"
local CLASSIC_COORDS = { 0.02, 0.98, 0.24, 0.82 }
local SCREENS = {
    { key = "ScarletCrusade", name = "Scarlet Crusade", files = { "ScarletMonastery", "Monastery" } },
    { key = "ScarletGraveyard", name = "Scarlet Monastery Graveyard", files = { "ScarletMonastery2" } },
    { key = "EasternKingdoms", name = "Eastern Kingdoms", files = { "EasternKingdom", "EasternKingdoms" } },
    { key = "Kalimdor", name = "Kalimdor", files = { "Kalimdor" } },
    { key = "Dalaran", name = "City of Dalaran", files = { 7963775 }, coords = { 0, 1, 0.12, 0.88 } },
    { key = "Wetlands", name = "Excavation Site: Wetlands", files = { 7963777 }, coords = { 0.066, 0.934, 0.17, 0.83 } },
    { key = "RagefireChasm", name = "Ragefire Chasm", files = { "RagefireChasm" } },
    { key = "WailingCaverns", name = "Wailing Caverns", files = { "WailingCaverns" } },
    { key = "Deadmines", name = "The Deadmines", files = { "Deadmines" } },
    { key = "ShadowfangKeep", name = "Shadowfang Keep", files = { "ShadowFangKeep", "ShadowfangKeep" } },
    { key = "BlackfathomDeeps", name = "Blackfathom Deeps", files = { "BlackFathomDeeps", "BlackfathomDeeps" } },
    { key = "Stockade", name = "The Stockade", files = { 131870, "StormwindStockades", "Stockades" } },
    { key = "Gnomeregan", name = "Gnomeregan", files = { "Gnomeregan" } },
    { key = "RazorfenKraul", name = "Razorfen Kraul", files = { 131865, "RazorfenKraul" } },
    { key = "RazorfenDowns", name = "Razorfen Downs", files = { "RazorfenDowns", "RazorfenDown" } },
    { key = "Uldaman", name = "Uldaman", files = { "Uldaman" } },
    { key = "ZulFarrak", name = "Zul'Farrak", files = { "ZulFarrak", "Zulfarrak" } },
    { key = "Maraudon", name = "Maraudon", files = { "Maraudon" } },
    { key = "SunkenTemple", name = "Sunken Temple", files = { "SunkenTemple", "TempleOfAtalHakkar" } },
    { key = "BlackrockDepths", name = "Blackrock Depths", files = { "BlackrockDepths" } },
    { key = "BlackrockSpire", name = "Blackrock Spire", files = { "BlackrockSpire" } },
    { key = "DireMaul", name = "Dire Maul", files = { "DireMaul" } },
    { key = "Scholomance", name = "Scholomance", files = { "Scholomance" } },
    { key = "Stratholme", name = "Stratholme", files = { "Stratholme" } },
    { key = "MoltenCore", name = "Molten Core", files = { "MoltenCore" } },
    { key = "OnyxiasLair", name = "Onyxia's Lair", files = { "OnyxiasLair", "Onyxia" } },
    { key = "BlackwingLair", name = "Blackwing Lair", files = { "BlackwingLair" } },
    { key = "ZulGurub", name = "Zul'Gurub", files = { "ZulGurub" } },
    { key = "AhnQiraj", name = "Ahn'Qiraj", files = { "AhnQiraj", "AhnQirajTemple", "AhnQirajRuins" } },
    { key = "Naxxramas", name = "Naxxramas", files = { "Naxxramas" } },
    { key = "WarsongGulch", name = "Warsong Gulch", files = { "WarsongGulch" } },
    { key = "ArathiBasin", name = "Arathi Basin", files = { "ArathiBasin" } },
    { key = "AlteracValley", name = "Alterac Valley", files = { "AlteracValley" } },
}

-- Classes: talent tree backgrounds, four pieces each.
local TALENT_PATH = "Interface\\TalentFrame\\"
local TALENT_PIECES = {
    { "-TopLeft", 0, 0, 256, 256 },
    { "-TopRight", 256, 0, 64, 256 },
    { "-BottomLeft", 0, -256, 256, 128 },
    { "-BottomRight", 256, -256, 64, 128 },
}
local TALENTS = {
    { "Warrior", { { "WarriorArms", "Arms" }, { "WarriorFury", "Fury" }, { "WarriorProtection", "Protection" } } },
    { "Paladin", { { "PaladinHoly", "Holy" }, { "PaladinProtection", "Protection" }, { "PaladinCombat", "Retribution" } } },
    { "Hunter", { { "HunterBeastMastery", "Beast Mastery" }, { "HunterMarksmanship", "Marksmanship" }, { "HunterSurvival", "Survival" } } },
    { "Rogue", { { "RogueAssassination", "Assassination" }, { "RogueCombat", "Combat" }, { "RogueSubtlety", "Subtlety" } } },
    { "Priest", { { "PriestDiscipline", "Discipline" }, { "PriestHoly", "Holy" }, { "PriestShadow", "Shadow" } } },
    { "Shaman", { { "ShamanElementalCombat", "Elemental" }, { "ShamanEnhancement", "Enhancement" }, { "ShamanRestoration", "Restoration" } } },
    { "Mage", { { "MageArcane", "Arcane" }, { "MageFire", "Fire" }, { "MageFrost", "Frost" } } },
    { "Warlock", { { "WarlockCurses", "Affliction" }, { "WarlockSummoning", "Demonology" }, { "WarlockDestruction", "Destruction" } } },
    { "Druid", { { "DruidBalance", "Balance" }, { "DruidFeralCombat", "Feral" }, { "DruidRestoration", "Restoration" } } },
}

-- Does the client have this file? File IDs and paths both work.
local probe
local function Exists(file)
    if type(file) == "string" and GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, file)
        if ok then return id ~= nil end
    end
    probe = probe or UIParent:CreateTexture(nil, "BACKGROUND")
    local ok = probe:SetTexture(file)
    probe:SetTexture(nil)
    return ok ~= false
end
Backgrounds.Exists = Exists

function Backgrounds.PlayerRace()
    local _, file = UnitRace("player")
    return file
end

-- Every race the client knows that has a background, sorted by name: { { file, name }, ... }.
local races
function Backgrounds.Races()
    if races then return races end
    local list, seen = {}, {}
    if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
        for id = 1, 40 do
            local info = C_CreatureInfo.GetRaceInfo(id)
            local file = info and info.clientFileString
            if file and PLAYABLE[file] and not seen[file] then
                seen[file] = true
                list[#list + 1] = { file = file, name = info.raceName or file }
            end
        end
    end
    if #list == 0 then list = FALLBACK_RACES end
    races = {}
    for _, race in ipairs(list) do
        if Exists(RACE_PATH .. race.file .. "1") then races[#races + 1] = race end
    end
    table.sort(races, function(a, b) return a.name < b.name end)
    return races
end

function Backgrounds.RaceName(file)
    for _, race in ipairs(Backgrounds.Races()) do
        if race.file == file then return race.name end
    end
    return file
end

-- The places this client has a loading screen for: { { key = "screen:...", name, texture, coords }, ... }.
local places
function Backgrounds.Places()
    if places then return places end
    places = {}
    for _, screen in ipairs(SCREENS) do
        for _, file in ipairs(screen.files) do
            local texture = type(file) == "number" and file or (SCREEN_PATH .. file)
            if Exists(texture) then
                places[#places + 1] = { key = "screen:" .. screen.key, name = screen.name, texture = texture,
                    coords = screen.coords or CLASSIC_COORDS }
                break
            end
        end
    end
    return places
end

-- The talent backgrounds this client has, by class: { { key = "talent:...", name = "Paladin: Holy" }, ... }.
local classes
function Backgrounds.Classes()
    if classes then return classes end
    classes = {}
    for _, class in ipairs(TALENTS) do
        local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class[1]:upper()]) or class[1]
        for _, tree in ipairs(class[2]) do
            if Exists(TALENT_PATH .. tree[1] .. "-TopLeft") then
                classes[#classes + 1] = { key = "talent:" .. tree[1], name = className .. ": " .. tree[2] }
            end
        end
    end
    return classes
end

local function FindPlace(key)
    for _, place in ipairs(Backgrounds.Places()) do
        if place.key == key then return place end
    end
end

-- A frame for a picture; Apply fills and sizes it.
function Backgrounds.CreateArt(parent)
    local art = CreateFrame("Frame", nil, parent)
    art:SetSize(Backgrounds.WIDTH, Backgrounds.HEIGHT)
    art.w, art.h = Backgrounds.WIDTH, Backgrounds.HEIGHT
    art.pieces = {}
    for i = 1, 4 do art.pieces[i] = art:CreateTexture(nil, "BACKGROUND") end
    return art
end

local function Pieces(art, path, pieces, width, height)
    for i, piece in ipairs(pieces) do
        local tex = art.pieces[i]
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", piece[2], piece[3])
        tex:SetSize(piece[4], piece[5])
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetTexture(path .. piece[1])
        tex:Show()
    end
    art.w, art.h = width, height
    art:SetSize(width, height)
end

-- Show a background on an art frame: a race file name ("Dwarf"), "screen:..." or "talent:...". Returns
-- false when the client has no such picture.
function Backgrounds.Apply(art, key)
    if type(key) ~= "string" then
        art:Hide()
        return false
    end
    local kind, name = key:match("^(%a+):(.+)$")
    if kind == "screen" then
        local place = FindPlace(key)
        if not place then
            art:Hide()
            return false
        end
        -- One texture, cut to the picture. 1024 wide; the height follows the picture's shape.
        local c = place.coords
        local width = 1024 * (c[2] - c[1])
        local height = 1024 * (c[4] - c[3])
        local tex = art.pieces[1]
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", 0, 0)
        tex:SetSize(width, height)
        tex:SetTexture(place.texture)
        tex:SetTexCoord(c[1], c[2], c[3], c[4])
        tex:Show()
        for i = 2, 4 do art.pieces[i]:Hide() end
        art.w, art.h = width, height
        art:SetSize(width, height)
    elseif kind == "talent" then
        if not Exists(TALENT_PATH .. name .. "-TopLeft") then
            art:Hide()
            return false
        end
        Pieces(art, TALENT_PATH .. name, TALENT_PIECES, 320, 384)
    else
        if not Exists(RACE_PATH .. key .. "1") then
            art:Hide()
            return false
        end
        Pieces(art, RACE_PATH .. key, RACE_PIECES, Backgrounds.WIDTH, Backgrounds.HEIGHT)
    end
    art:Show()
    return true
end

-- Scale the art to fill `frame`, and show a band of it `focus` of the way down (0 = top).
function Backgrounds.Fit(art, frame, focus)
    local width, height = frame:GetWidth(), frame:GetHeight()
    if not width or width <= 0 then return end
    local w, h = art.w or Backgrounds.WIDTH, art.h or Backgrounds.HEIGHT
    -- Fill the width; a wide picture (a loading screen) may need more to fill the height as well.
    local scale = math.max(width / w, (height or 0) / h)
    art:SetScale(scale)
    local spareY = h * scale - height
    local spareX = w * scale - width
    art:ClearAllPoints()
    art:SetPoint("TOPLEFT", frame, "TOPLEFT", -(math.max(0, spareX) / 2) / scale,
        (math.max(0, spareY) * (focus or 0.35)) / scale)
end
