-- RP Forge: the character sheet (Character, 0.5).
--
-- A light take on a 5e sheet, for each of your characters: the six abilities (scores and their modifiers),
-- a proficiency bonus, the usual skills (tick the ones your character is trained in), and notes. Click an
-- ability or a skill to roll a check with the dice roller: "rolls 1d20+5 for Perception: 12 + 5 = 17".
--
-- RPF.char.sheet = { abilities = { STR = 10, ... }, proficiency = 2, skills = { perception = true }, notes }
local _, RPF = ...
local UI = RPF.UI

local Sheet = {}
RPF.Sheet = Sheet

Sheet.ABILITIES = {
    { "STR", "Strength" }, { "DEX", "Dexterity" }, { "CON", "Constitution" },
    { "INT", "Intelligence" }, { "WIS", "Wisdom" }, { "CHA", "Charisma" },
}
Sheet.SKILLS = {
    { "acrobatics", "Acrobatics", "DEX" }, { "animal", "Animal Handling", "WIS" }, { "arcana", "Arcana", "INT" },
    { "athletics", "Athletics", "STR" }, { "deception", "Deception", "CHA" }, { "history", "History", "INT" },
    { "insight", "Insight", "WIS" }, { "intimidation", "Intimidation", "CHA" }, { "investigation", "Investigation", "INT" },
    { "medicine", "Medicine", "WIS" }, { "nature", "Nature", "INT" }, { "perception", "Perception", "WIS" },
    { "performance", "Performance", "CHA" }, { "persuasion", "Persuasion", "CHA" }, { "religion", "Religion", "INT" },
    { "sleight", "Sleight of Hand", "DEX" }, { "stealth", "Stealth", "DEX" }, { "survival", "Survival", "WIS" },
}
local MIN_SCORE, MAX_SCORE = 1, 30

-- Data ---------------------------------------------------------------------------------------------------------

function Sheet.Data()
    if not RPF.char then return nil end
    local sheet = RPF.char.sheet or {}
    RPF.char.sheet = sheet
    sheet.abilities = sheet.abilities or {}
    for _, a in ipairs(Sheet.ABILITIES) do sheet.abilities[a[1]] = sheet.abilities[a[1]] or 10 end
    sheet.proficiency = sheet.proficiency or 2
    sheet.skills = sheet.skills or {}
    return sheet
end

-- 5e: (score - 10) / 2, rounded down. 14 -> +2, 9 -> -1.
function Sheet.Modifier(score) return math.floor(((tonumber(score) or 10) - 10) / 2) end

-- An ability's modifier with your effects (Effects.lua: Blessed makes Wisdom +2 more) and worn gear (Gear.lua).
function Sheet.AbilityMod(key)
    local sheet = Sheet.Data()
    if not sheet then return 0 end
    return Sheet.Modifier(sheet.abilities[key]) + (RPF.Effects and RPF.Effects.AbilityBonus(key) or 0)
        + (RPF.Gear and RPF.Gear.AbilityBonus(key) or 0)
end

-- "+2", "0", "-1".
function Sheet.Signed(n) return (n > 0 and "+" or "") .. n end

function Sheet.AbilityName(key)
    for _, a in ipairs(Sheet.ABILITIES) do if a[1] == key then return a[2] end end
    return key
end

function Sheet.Skill(key)
    for _, s in ipairs(Sheet.SKILLS) do
        if s[1] == key then return s end
    end
    return nil
end

-- A skill's bonus: its ability's modifier, plus the proficiency bonus when trained.
function Sheet.SkillBonus(key)
    local sheet, skill = Sheet.Data(), Sheet.Skill(key)
    if not sheet or not skill then return 0 end
    return Sheet.AbilityMod(skill[3]) + (sheet.skills[key] and sheet.proficiency or 0)
        + (RPF.Effects and RPF.Effects.SkillBonus(key) or 0) + (RPF.Gear and RPF.Gear.SkillBonus(key) or 0)
end

function Sheet.SetScore(key, score)
    local sheet = Sheet.Data()
    if not sheet then return end
    sheet.abilities[key] = math.max(MIN_SCORE, math.min(MAX_SCORE, math.floor(tonumber(score) or 10)))
    RPF.Send("SHEET_CHANGED")
end

function Sheet.SetProficiency(n)
    local sheet = Sheet.Data()
    if not sheet then return end
    sheet.proficiency = math.max(0, math.min(10, math.floor(tonumber(n) or 2)))
    RPF.Send("SHEET_CHANGED")
end

function Sheet.SetTrained(key, on)
    local sheet = Sheet.Data()
    if not sheet then return end
    sheet.skills[key] = on and true or nil
    RPF.Send("SHEET_CHANGED")
end

-- "1d20+5", "1d20", "1d20-1".
local function D20(bonus)
    if bonus == 0 then return "1d20" end
    return "1d20" .. (bonus > 0 and "+" or "") .. bonus
end
Sheet.D20 = D20

-- Roll a check: a skill ("perception") or an ability ("WIS"). hidden: only you see the result.
function Sheet.Check(key, hidden)
    local sheet = Sheet.Data()
    if not sheet or not RPF.Dice then return nil end
    local skill = Sheet.Skill(key)
    if skill then return RPF.Dice.Roll(D20(Sheet.SkillBonus(key)), skill[2], hidden) end
    if sheet.abilities[key] then
        return RPF.Dice.Roll(D20(Sheet.AbilityMod(key)), Sheet.AbilityName(key), hidden)
    end
    return nil, "There's no skill or ability called \"" .. tostring(key) .. "\"."
end

-- A skill or ability from what you typed: "perception", "sleight", "str", "Strength".
function Sheet.Find(text)
    text = strlower(strtrim(tostring(text or "")))
    if text == "" then return nil end
    for _, a in ipairs(Sheet.ABILITIES) do
        if strlower(a[1]) == text or strlower(a[2]) == text then return a[1] end
    end
    for _, s in ipairs(Sheet.SKILLS) do
        if s[1] == text or strlower(s[2]) == text or strlower(s[2]):sub(1, #text) == text then return s[1] end
    end
    return nil
end

-- The page --------------------------------------------------------------------------------------------------------

local page

local function Render()
    if not page then return end
    local sheet = Sheet.Data()
    if not sheet then return end
    for _, box in ipairs(page.abilities) do
        local score = sheet.abilities[box.key]
        box.score:SetText(tostring(score))
        -- With effects: the modifier in their colour (better or worse).
        local base, mod = Sheet.Modifier(score), Sheet.AbilityMod(box.key)
        box.mod:SetText(Sheet.Signed(mod))
        UI.SetTextColor(box.mod, mod > base and "good" or (mod < base and "bad" or "accent"))
    end
    page.prof:SetText(Sheet.Signed(sheet.proficiency))
    if page.armor and RPF.Gear then page.armor:SetText(tostring(RPF.Gear.Armor())) end
    for _, row in ipairs(page.skills) do
        local trained = sheet.skills[row.key] == true
        row.box:SetShown(true)
        row.fill:SetShown(trained)
        row.bonus:SetText(Sheet.Signed(Sheet.SkillBonus(row.key)))
        UI.SetTextColor(row.name, trained and "text" or "muted")
    end
    if not page.notes.edit:HasFocus() then page.notes:SetValue(sheet.notes) end
    if page.health and RPF.Health then RPF.Health.RenderPanel(page.health) end
    -- Effects on you now, with the time left.
    local parts = {}
    for _, e in ipairs(RPF.Effects and RPF.Effects.List() or {}) do
        parts[#parts + 1] = UI.IconMarkup(e.icon or RPF.Effects.DEFAULT_ICON, 14) .. " " .. e.name .. " "
            .. UI.ColorCode("muted") .. RPF.Effects.LeftText(e) .. "|r"
    end
    page.effects:SetText(#parts > 0 and (UI.ColorCode("muted") .. "Effects:|r " .. table.concat(parts, ", ")) or "")
end

local function AbilityBox(parent, key, name)
    local box = CreateFrame("Button", nil, parent, UI.BACKDROP_TEMPLATE)
    box:SetSize(150, 72)
    UI.Backdrop(box, "panel", "border")
    box.key = key
    box.label = UI.Text(box, strupper(name), 10, "muted")
    box.label:SetPoint("TOP", 0, -8)
    box.mod = UI.Text(box, "+0", 22, "accent", "CENTER")
    box.mod:SetPoint("TOP", 0, -22)
    box.minus = UI.Button(box, "-", 26, 20)
    box.minus:SetPoint("BOTTOMLEFT", 8, 6)
    box.minus:SetScript("OnClick", function()
        local sheet = Sheet.Data()
        Sheet.SetScore(key, sheet.abilities[key] - 1)
    end)
    box.plus = UI.Button(box, "+", 26, 20)
    box.plus:SetPoint("BOTTOMRIGHT", -8, 6)
    box.plus:SetScript("OnClick", function()
        local sheet = Sheet.Data()
        Sheet.SetScore(key, sheet.abilities[key] + 1)
    end)
    box.score = UI.Text(box, "10", 12, "text", "CENTER")
    box.score:SetPoint("BOTTOM", 0, 10)
    box:SetScript("OnEnter", function(self)
        UI.Backdrop(self, "panelAlt", "accent")
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(name .. " check", 1, 1, 1)
        GameTooltip:AddLine("Click to roll " .. D20(Sheet.AbilityMod(key)) .. ". Shift-click for a hidden roll.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function(self) UI.Backdrop(self, "panel", "border"); GameTooltip:Hide() end)
    box:SetScript("OnClick", function() Sheet.Check(key, IsShiftKeyDown and IsShiftKeyDown()) end)
    return box
end

local function SkillRow(parent, skill)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(22)
    row.key = skill[1]
    -- Trained: a box to tick.
    row.box = CreateFrame("Button", nil, row, UI.BACKDROP_TEMPLATE)
    row.box:SetSize(14, 14)
    row.box:SetPoint("LEFT", 0, 0)
    UI.Backdrop(row.box, "panelAlt", "border")
    row.fill = row.box:CreateTexture(nil, "ARTWORK")
    row.fill:SetTexture(UI.WHITE)
    row.fill:SetPoint("TOPLEFT", 3, -3)
    row.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    local a = UI.Color("accent")
    row.fill:SetVertexColor(a[1], a[2], a[3], 1)
    row.box:SetScript("OnClick", function() Sheet.SetTrained(skill[1], not Sheet.Data().skills[skill[1]]) end)
    UI.Tooltip(row.box, "Trained", "Tick it if your character is trained in " .. skill[2] .. ": the proficiency bonus is added.")
    row.bonus = UI.Text(row, "+0", 12, "accent", "RIGHT")
    row.bonus:SetPoint("LEFT", row.box, "RIGHT", 4, 0)
    row.bonus:SetWidth(30)
    row.name = UI.Text(row, skill[2], 12, "text")
    row.name:SetPoint("LEFT", row.bonus, "RIGHT", 10, 0)
    row.ability = UI.Text(row, "(" .. skill[3] .. ")", 10, "muted")
    row.ability:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row:SetScript("OnEnter", function(self)
        UI.SetTextColor(self.name, "accent")
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(skill[2], 1, 1, 1)
        GameTooltip:AddLine("Click to roll " .. D20(Sheet.SkillBonus(skill[1])) .. ". Shift-click for a hidden roll.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        UI.SetTextColor(self.name, Sheet.Data().skills[skill[1]] and "text" or "muted")
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function() Sheet.Check(skill[1], IsShiftKeyDown and IsShiftKeyDown()) end)
    return row
end

UI.RegisterPage({
    key = "sheet",
    title = "Sheet",
    section = "Character",
    sectionOrder = 2,
    order = 20,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Character sheet", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local hint = UI.Text(frame, "Click an ability or skill to roll. Shift-click: hidden.", 11, "muted")
        hint:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -6)
        local dice = UI.Button(frame, "Dice roller", 110, 24)
        dice:SetPoint("TOPRIGHT", -28, -24)
        dice:SetScript("OnClick", function() if RPF.Dice then RPF.Dice.Toggle() end end)
        -- When your status frame shows (StatusFrames.lua).
        local status = UI.Button(frame, "", 150, 24)
        local function StatusLabel()
            local mode = RPF.StatusFrames and RPF.StatusFrames.Mode() or "both"
            for _, m in ipairs(RPF.StatusFrames and RPF.StatusFrames.MODES or {}) do
                if m[1] == mode then return "Frame: " .. m[2] end
            end
            return "Frame"
        end
        UI.MakeDropdown(status)
        status.label:SetText(StatusLabel())
        status:SetScript("OnClick", function(self)
            if not RPF.StatusFrames then return end
            local items = {}
            for _, m in ipairs(RPF.StatusFrames.MODES) do
                local mode = m[1]
                items[#items + 1] = { m[2], function()
                    RPF.StatusFrames.SetMode(mode)
                    self.label:SetText(StatusLabel())
                end, checked = RPF.StatusFrames.Mode() == mode }
            end
            local SF = RPF.StatusFrames
            items[#items + 1] = "-"
            items[#items + 1] = { "Show my target's status", function() SF.SetTargetOn(not SF.TargetOn()) end, checked = SF.TargetOn() }
            items[#items + 1] = { "Show first impressions", function() SF.SetImpressionsOn(not SF.ImpressionsOn()) end,
                checked = SF.ImpressionsOn() }
            UI.ShowMenu(self, items)
        end)
        UI.Tooltip(status, "Your status frame", "A small frame on your screen with your health and effects. Show it In character, Out of character, Both, or None.")
        local effects = UI.Button(frame, "Effects", 90, 24)
        effects:SetPoint("RIGHT", dice, "LEFT", -8, 0)
        status:SetPoint("RIGHT", effects, "LEFT", -8, 0)
        effects:SetScript("OnClick", function() if RPF.Effects then RPF.Effects.Toggle() end end)
        UI.Tooltip(effects, "Effects", "Put effects on yourself, such as Bleeding or Blessed, or make your own.")
        page.effects = UI.Text(frame, "", 11, "text", "RIGHT")
        page.effects:SetPoint("TOPRIGHT", -28, -54)
        page.effects:SetWidth(380)
        page.effects:SetWordWrap(false)

        -- Abilities: two columns of three, under health.
        local abilitiesLabel = UI.Text(frame, "ABILITIES", 10, "muted")
        abilitiesLabel:SetPoint("TOPLEFT", 28, -176)
        page.abilities = {}
        for i, a in ipairs(Sheet.ABILITIES) do
            local box = AbilityBox(frame, a[1], a[2])
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            box:SetPoint("TOPLEFT", 28 + col * 160, -192 - row * 80)
            page.abilities[i] = box
        end

        -- Proficiency bonus.
        local profLabel = UI.Text(frame, "PROFICIENCY BONUS", 10, "muted")
        profLabel:SetPoint("TOPLEFT", 28, -436)
        local profMinus = UI.Button(frame, "-", 26, 22)
        profMinus:SetPoint("TOPLEFT", 28, -452)
        profMinus:SetScript("OnClick", function() Sheet.SetProficiency(Sheet.Data().proficiency - 1) end)
        page.prof = UI.Text(frame, "+2", 16, "accent", "CENTER")
        page.prof:SetPoint("LEFT", profMinus, "RIGHT", 6, 0)
        page.prof:SetWidth(36)
        local profPlus = UI.Button(frame, "+", 26, 22)
        profPlus:SetPoint("LEFT", page.prof, "RIGHT", 6, 0)
        profPlus:SetScript("OnClick", function() Sheet.SetProficiency(Sheet.Data().proficiency + 1) end)
        UI.Tooltip(profPlus, "Proficiency bonus", "Added to the skills your character is trained in. +2 at the start; 5e raises it with level.")

        -- Armor (Gear.lua): 10 + Dexterity + what your RP gear gives.
        if RPF.Gear then
            local armorLabel = UI.Text(frame, "ARMOR", 10, "muted")
            armorLabel:SetPoint("TOPLEFT", 190, -436)
            page.armor = UI.Text(frame, "10", 16, "accent")
            page.armor:SetPoint("TOPLEFT", 190, -454)
            local gear = UI.Button(frame, "My gear", 80, 22)
            gear:SetPoint("LEFT", page.armor, "RIGHT", 14, 0)
            gear:SetScript("OnClick", function() RPF.Gear.Toggle() end)
            UI.Tooltip(gear, "Armor", "10 + your Dexterity modifier + the armor your RP gear gives. Open your gear to wear items.")
        end

        -- Health (Health.lua), at the top.
        if RPF.Health then
            page.health = RPF.Health.BuildPanel(frame)
            page.health:SetPoint("TOPLEFT", 28, -76)
        end

        -- Notes.
        page.notes = UI.TextArea(frame, "NOTES: FEATURES, GEAR, ANYTHING ELSE", 80, 4000, function(text)
            local sheet = Sheet.Data()
            if sheet then sheet.notes = strtrim(text) ~= "" and text or nil end
        end)
        page.notes:SetPoint("TOPLEFT", 28, -490)
        page.notes:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 338, 16)

        -- Skills.
        local skillsLabel = UI.Text(frame, "SKILLS (TICK THE ONES YOU'RE TRAINED IN)", 10, "muted")
        skillsLabel:SetPoint("TOPLEFT", 370, -74)
        page.skills = {}
        for i, skill in ipairs(Sheet.SKILLS) do
            local row = SkillRow(frame, skill)
            row:SetPoint("TOPLEFT", 370, -92 - (i - 1) * 25)
            row:SetPoint("RIGHT", frame, "RIGHT", -28, 0)
            page.skills[i] = row
        end
    end,
    onShow = Render,
})

RPF.Listen("SHEET_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("HEALTH_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("EFFECTS_CHANGED", function() if page and page:IsVisible() then Render() end end)

-- /rpf check perception (or an ability: /rpf check str).
RPF.AddCommand("check", "Roll a check from your sheet: /rpf check perception (or str, dex...)", function(rest)
    local key = Sheet.Find(rest)
    if not key then
        RPF.Print("which skill or ability? For example /rpf check perception, or /rpf check str.")
        return
    end
    local ok, problem = Sheet.Check(key)
    if not ok and problem then RPF.Print(problem) end
end)
