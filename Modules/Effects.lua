-- RP Forge: effects (Character, 0.5; part 2 in 0.6).
--
-- Timed effects you put on yourself: Bleeding, Blessed, Exhausted, or your own. An effect can change
-- abilities (their modifiers, so their checks and skills roll with it), one skill, your max health, and
-- health each minute, for a number of minutes or until you remove it. Health only changes while you're
-- logged in (nothing ticks while you're away), and you're told when an effect wears off. Each effect has
-- an icon from the game's icons.
--
-- Your own effects can be saved to use again (RPF.db.savedEffects, for all your characters). The names are
-- shared with your health (Health.lua), so RP Forge users see "Effects: Bleeding, Blessed" on your tooltip
-- and profile; opening your profile asks for the details ("EQ"/"EF"), so they can read what each does.
--
-- RPF.char.sheet.effects = { { id, name, icon, started, duration (seconds, or nil), abilities = { WIS = 2 },
--   skills = { stealth = 2 }, maxHp, hpPerMinute, lastTick } }
local _, RPF = ...
local UI = RPF.UI

local Effects = {}
RPF.Effects = Effects

local AWAY = 5 * 60 -- a longer gap between ticks: you were logged out, nothing ticks for it
local SAVED_MAX = 12

-- Ready-made effects.
Effects.PRESETS = {
    { name = "Bleeding", icon = "Interface\\Icons\\Ability_Gouge", minutes = 5, hpPerMinute = -1, tip = "Lose 1 health a minute." },
    { name = "Blessed", icon = "Interface\\Icons\\Spell_Holy_HolyBolt", minutes = 10, abilities = { WIS = 2 }, tip = "+2 to Wisdom." },
    { name = "Inspired", icon = "Interface\\Icons\\Spell_Holy_MindSooth", minutes = 10, abilities = { CHA = 2 }, tip = "+2 to Charisma." },
    { name = "Poisoned", icon = "Interface\\Icons\\Spell_Nature_NullifyPoison", minutes = 10, abilities = { STR = -2, DEX = -2 }, tip = "-2 to Strength and Dexterity." },
    { name = "Exhausted", icon = "Interface\\Icons\\Spell_Nature_Sleep", abilities = { STR = -2, DEX = -2 }, tip = "-2 to Strength and Dexterity, until you rest." },
    { name = "Resting", icon = "Interface\\Icons\\Spell_Nature_Rejuvenation", minutes = 10, hpPerMinute = 1, tip = "Gain 1 health a minute." },
    { name = "Tipsy", icon = "Interface\\Icons\\INV_Drink_04", minutes = 30, abilities = { DEX = -2, CHA = 2 }, tip = "-2 to Dexterity, +2 to Charisma." },
}
Effects.DEFAULT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Data ---------------------------------------------------------------------------------------------------------

local function Store()
    local sheet = RPF.Sheet and RPF.Sheet.Data()
    if not sheet then return nil end
    sheet.effects = sheet.effects or {}
    return sheet.effects
end

local function Changed() RPF.Send("EFFECTS_CHANGED") end

-- Seconds left, or nil for "until removed".
function Effects.Left(effect, now)
    if not effect.duration then return nil end
    return math.max(0, effect.started + effect.duration - (now or time()))
end

-- "3 min", "45 s", "until removed".
function Effects.LeftText(effect)
    local left = Effects.Left(effect)
    if not left then return "until removed" end
    if left < 60 then return math.ceil(left) .. " s" end
    return math.ceil(left / 60) .. " min"
end

-- The effects on you now (the ones that have worn off are taken away, and you're told).
function Effects.List()
    local list = Store()
    if not list then return {} end
    local now = time()
    -- Take the worn-off ones away first, then tell everyone (who may ask for the list again).
    local gone = {}
    for i = #list, 1, -1 do
        local left = Effects.Left(list[i], now)
        if left and left <= 0 then table.insert(gone, 1, table.remove(list, i)) end
    end
    for _, e in ipairs(gone) do RPF.Print(e.name .. " has worn off.") end
    if #gone > 0 then Changed() end
    return list
end

local function Clamp(v, low, high) return math.max(low, math.min(high, math.floor(tonumber(v) or 0))) end

-- A clean copy of what an effect does: { name, icon, minutes, abilities, skills, maxHp, hpPerMinute }.
local function Clean(spec)
    local abilities, skills = {}, {}
    for key, value in pairs(spec.abilities or {}) do
        value = Clamp(value, -10, 10)
        if value ~= 0 then abilities[key] = value end
    end
    for key, value in pairs(spec.skills or {}) do
        value = Clamp(value, -10, 10)
        if value ~= 0 and RPF.Sheet.Skill(key) then skills[key] = value end
    end
    local minutes = tonumber(spec.minutes)
    return {
        name = strtrim(tostring(spec.name or "")):sub(1, 40),
        icon = spec.icon,
        minutes = minutes and minutes > 0 and math.floor(minutes) or nil,
        abilities = abilities, skills = skills,
        maxHp = Clamp(spec.maxHp, -100, 100), hpPerMinute = Clamp(spec.hpPerMinute, -20, 20),
    }
end

-- Put an effect on yourself: { name, icon, minutes (nil: until removed), abilities, skills, maxHp, hpPerMinute }.
function Effects.Add(spec)
    local list = Store()
    if not list or not spec or not spec.name or strtrim(spec.name) == "" then return nil end
    local clean = Clean(spec)
    local n = 1
    for _, e in ipairs(list) do n = math.max(n, (e.id or 0) + 1) end
    local effect = {
        id = n, name = clean.name, icon = clean.icon, started = time(), lastTick = time(),
        duration = clean.minutes and clean.minutes * 60 or nil,
        abilities = clean.abilities, skills = clean.skills, maxHp = clean.maxHp, hpPerMinute = clean.hpPerMinute,
    }
    list[#list + 1] = effect
    Changed()
    return effect
end

function Effects.Remove(id)
    local list = Store()
    if not list then return end
    for i, e in ipairs(list) do
        if e.id == id then
            table.remove(list, i)
            Changed()
            return
        end
    end
end

-- What your effects add to an ability's modifier, a skill's bonus, and your max health.
function Effects.AbilityBonus(key)
    local total = 0
    for _, e in ipairs(Effects.List()) do total = total + (e.abilities and e.abilities[key] or 0) end
    return total
end

function Effects.SkillBonus(key)
    local total = 0
    for _, e in ipairs(Effects.List()) do total = total + (e.skills and e.skills[key] or 0) end
    return total
end

function Effects.MaxHpBonus()
    local total = 0
    for _, e in ipairs(Effects.List()) do total = total + (e.maxHp or 0) end
    return total
end

-- "+2 to Wisdom, +2 to Stealth, +5 max health, lose 1 health a minute." for an effect.
function Effects.Describe(effect)
    local parts = {}
    for _, a in ipairs(RPF.Sheet.ABILITIES) do
        local v = effect.abilities and effect.abilities[a[1]]
        if v and v ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(v) .. " to " .. a[2] end
    end
    for _, s in ipairs(RPF.Sheet.SKILLS) do
        local v = effect.skills and effect.skills[s[1]]
        if v and v ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(v) .. " to " .. s[2] end
    end
    if effect.maxHp and effect.maxHp ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(effect.maxHp) .. " max health" end
    local hp = effect.hpPerMinute or 0
    if hp < 0 then parts[#parts + 1] = "lose " .. -hp .. " health a minute"
    elseif hp > 0 then parts[#parts + 1] = "gain " .. hp .. " health a minute" end
    if #parts == 0 then return "No changes, just how you are." end
    local text = table.concat(parts, ", ")
    return text:sub(1, 1):upper() .. text:sub(2) .. "."
end

-- The names of your effects, for sharing: "Bleeding, Blessed".
function Effects.Names()
    local names = {}
    for _, e in ipairs(Effects.List()) do names[#names + 1] = e.name end
    return table.concat(names, ", ")
end

-- Saved effects (yours, for all your characters) ----------------------------------------------------------------

function Effects.Saved()
    RPF.db.savedEffects = RPF.db.savedEffects or {}
    return RPF.db.savedEffects
end

-- Save an effect to use again (one with the same name is replaced). false when the list is full.
function Effects.Save(spec)
    local clean = Clean(spec)
    if clean.name == "" then return false end
    local saved = Effects.Saved()
    for i, s in ipairs(saved) do
        if strlower(s.name) == strlower(clean.name) then
            saved[i] = clean
            Changed()
            return true
        end
    end
    if #saved >= SAVED_MAX then return false end
    saved[#saved + 1] = clean
    Changed()
    return true
end

function Effects.DeleteSaved(index)
    local saved = Effects.Saved()
    if saved[index] then
        table.remove(saved, index)
        Changed()
    end
end

-- Ticking -------------------------------------------------------------------------------------------------------

-- Every few seconds: health changes for each whole minute that's passed, and worn-off effects go.
function Effects.Tick()
    local list = Effects.List()
    local now = time()
    for _, e in ipairs(list) do
        if e.hpPerMinute and e.hpPerMinute ~= 0 then
            if now - (e.lastTick or now) > AWAY then
                e.lastTick = now
            else
                local minutes = math.floor((now - (e.lastTick or now)) / 60)
                if minutes > 0 then
                    e.lastTick = e.lastTick + minutes * 60
                    if RPF.Health then
                        if e.hpPerMinute < 0 then RPF.Health.Damage(-e.hpPerMinute * minutes)
                        else RPF.Health.Heal(e.hpPerMinute * minutes) end
                    end
                end
            end
        else
            e.lastTick = now
        end
    end
end

RPF.Listen("DATA_READY", function()
    -- Back after being away: nothing ticked meanwhile.
    for _, e in ipairs(Store() or {}) do e.lastTick = time() end
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(5, function() RPF.SafeCall("effects", Effects.Tick) end)
    end
end)

-- Others' effects in detail --------------------------------------------------------------------------------------
-- "EQ" asks someone for their effects; "EF" answers: name, icon and what it does, for each (as many as fit).

local ITEM, FIELD = "\030", "\029"
local details = {} -- bare name -> { at, list = { { name, icon, what } } }
local askedAt = {}

local function Bare(name) return strlower((tostring(name or ""):gsub("%-.*$", ""))) end

local function DetailsPayload()
    local parts, length = {}, 0
    for _, e in ipairs(Effects.List()) do
        local icon = e.icon and tostring(e.icon):gsub("^Interface\\Icons\\", "") or ""
        local item = e.name:gsub("[%c]", "") .. FIELD .. icon:gsub("[%c]", "") .. FIELD .. Effects.Describe(e):sub(1, 70)
        if length + #item + 1 > 200 then break end
        parts[#parts + 1] = item
        length = length + #item + 1
    end
    return table.concat(parts, ITEM)
end

RPF.Comm.On("EQ", function(_, sender)
    if RPF.Health and not RPF.Health.SharingOn() then return end
    RPF.Comm.Send("EF", DetailsPayload(), "WHISPER", sender)
end)

RPF.Comm.On("EF", function(payload, sender)
    local list = {}
    for item in tostring(payload or ""):gmatch("[^" .. ITEM .. "]+") do
        local name, icon, what = strsplit(FIELD, item)
        if name and name ~= "" then
            -- A file ID stays a number; a short name gets the icons folder back.
            if icon == "" then icon = nil
            elseif tonumber(icon) then icon = tonumber(icon)
            elseif icon and not icon:find("[\\/]") then icon = "Interface\\Icons\\" .. icon end
            list[#list + 1] = { name = name:sub(1, 40), icon = icon, what = what and what:sub(1, 80) or "" }
        end
    end
    details[Bare(sender)] = { at = time(), list = list }
    RPF.Send("EFFECTS_HEARD", sender)
end)

-- Ask someone for their effects in detail (at most once a minute each; soon: after ten seconds, for an
-- effect we don't know yet).
function Effects.Ask(name, soon)
    local bare = Bare(name)
    if bare == "" or (askedAt[bare] and GetTime() - askedAt[bare] < (soon and 10 or 60)) then return end
    askedAt[bare] = GetTime()
    RPF.Comm.Send("EQ", "1", "WHISPER", name)
end

-- Someone's effects in detail, if they told: { { name, icon, what } } or nil. Yours: your own.
function Effects.DetailsOf(name)
    local me = RPF.Sharing and RPF.Sharing.MergedName("player")
    if me and Bare(name) == Bare(me) then
        local list = {}
        for _, e in ipairs(Effects.List()) do list[#list + 1] = { name = e.name, icon = e.icon, what = Effects.Describe(e) } end
        return list
    end
    local d = details[Bare(name)]
    if d and time() - d.at < 30 * 60 then return d.list end
    return nil
end

-- Someone's effects now: the names from their latest health ("Bleeding, Tipsy": what they have now, so one
-- they took off is gone), with the icon and what it does where they told us. One we don't know yet shows by
-- name, and we ask them about it. Yours: your own.
function Effects.Current(name, names)
    local me = RPF.Sharing and RPF.Sharing.MergedName("player")
    if me and Bare(name) == Bare(me) then return Effects.DetailsOf(name) or {} end
    local known = {}
    for _, e in ipairs(Effects.DetailsOf(name) or {}) do known[strlower(e.name)] = e end
    local list, missing = {}, false
    for part in tostring(names or ""):gmatch("[^,]+") do
        local effectName = strtrim(part)
        if effectName ~= "" then
            local e = known[strlower(effectName)]
            if e then
                list[#list + 1] = { name = e.name, icon = e.icon, what = e.what }
            else
                list[#list + 1] = { name = effectName }
                missing = true
            end
        end
    end
    if missing then Effects.Ask(name, true) end
    return list
end

-- The window -------------------------------------------------------------------------------------------------

local window
local ROWS = 6
local SAVED_SHOWN = 8

local function Render()
    if not window then return end
    local list = Effects.List()
    for i, row in ipairs(window.rows) do
        local e = list[i]
        row:SetShown(e ~= nil)
        if e then
            row.id = e.id
            row.icon:SetIcon(e.icon or Effects.DEFAULT_ICON)
            row.name:SetText(e.name)
            row.what:SetText(Effects.Describe(e))
            row.left:SetText(Effects.LeftText(e))
        end
    end
    window.none:SetShown(#list == 0)
    local saved = Effects.Saved()
    for i, b in ipairs(window.savedButtons) do
        local s = saved[i]
        b:SetShown(s ~= nil)
        if s then
            b.index = i
            b.label:SetText(s.name)
        end
    end
    window.noSaved:SetShown(#saved == 0)
end

local function Build()
    window = CreateFrame("Frame", "RPForgeEffects", UIParent, UI.BACKDROP_TEMPLATE)
    window:SetSize(500, 720)
    window:SetPoint("CENTER", 120, 0)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Backdrop(window, "window", "border")
    tinsert(UISpecialFrames, "RPForgeEffects")
    local w = window
    w.title = UI.Text(w, "EFFECTS", 13, "accent")
    w.title:SetPoint("TOPLEFT", 16, -14)
    w.close = UI.Button(w, "X", 26, 24)
    w.close:SetPoint("TOPRIGHT", -10, -10)
    w.close:SetScript("OnClick", function() w:Hide() end)

    -- On you now.
    local nowLabel = UI.Text(w, "ON YOU NOW", 10, "muted")
    nowLabel:SetPoint("TOPLEFT", 16, -46)
    w.rows = {}
    for i = 1, ROWS do
        local row = UI.Panel(w, "panel", "border")
        row:SetHeight(36)
        row:SetPoint("TOPLEFT", 16, -62 - (i - 1) * 40)
        row:SetPoint("RIGHT", w, "RIGHT", -16, 0)
        row.icon = UI.IconButton(row, 28)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:EnableMouse(false)
        row.name = UI.Text(row, "", 12, "accent")
        row.name:SetPoint("TOPLEFT", 40, -5)
        row.what = UI.Text(row, "", 10, "muted")
        row.what:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.what:SetPoint("RIGHT", -110, 0)
        row.what:SetWordWrap(false)
        row.left = UI.Text(row, "", 11, "text", "RIGHT")
        row.left:SetPoint("RIGHT", -40, 0)
        row.remove = UI.Button(row, "x", 24, 22)
        row.remove:SetPoint("RIGHT", -6, 0)
        row.remove:SetScript("OnClick", function() Effects.Remove(row.id) end)
        UI.Tooltip(row.remove, "Remove", "Take this effect off.")
        w.rows[i] = row
    end
    w.none = UI.Text(w, "No effects on you.", 11, "muted")
    w.none:SetPoint("TOPLEFT", 16, -66)

    -- Ready-made.
    local y = -62 - ROWS * 40 - 10
    local presetLabel = UI.Text(w, "ADD ONE", 10, "muted")
    presetLabel:SetPoint("TOPLEFT", 16, y)
    w.presets = {}
    for i, preset in ipairs(Effects.PRESETS) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local b = UI.Button(w, preset.name, 112, 24)
        b:SetPoint("TOPLEFT", 16 + col * 118, y - 16 - row * 28)
        b:SetScript("OnClick", function() Effects.Add(preset) end)
        UI.Tooltip(b, preset.name, preset.tip .. (preset.minutes and (" " .. preset.minutes .. " minutes.") or ""))
        w.presets[i] = b
    end

    -- Your saved ones: click to add, right-click to delete.
    y = y - 16 - 2 * 28 - 8
    local savedLabel = UI.Text(w, "YOUR SAVED ONES (RIGHT-CLICK TO DELETE)", 10, "muted")
    savedLabel:SetPoint("TOPLEFT", 16, y)
    w.savedButtons = {}
    for i = 1, SAVED_SHOWN do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local b = UI.Button(w, "", 112, 24)
        b:SetPoint("TOPLEFT", 16 + col * 118, y - 16 - row * 28)
        b.label:SetWordWrap(false)
        b.label:SetWidth(102)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            local s = Effects.Saved()[self.index]
            if not s then return end
            if button == "RightButton" then
                UI.ShowMenu(self, { { "Delete " .. s.name, function() Effects.DeleteSaved(self.index) end }, { "Keep it", nil } })
            else
                Effects.Add(s)
            end
        end)
        w.savedButtons[i] = b
    end
    w.noSaved = UI.Text(w, "None yet: tick \"Save it\" when you make one below.", 11, "muted")
    w.noSaved:SetPoint("TOPLEFT", 16, y - 20)

    -- Your own.
    y = y - 16 - 2 * 28 - 8
    local ownLabel = UI.Text(w, "YOUR OWN", 10, "muted")
    ownLabel:SetPoint("TOPLEFT", 16, y)
    w.own = { abilities = {}, skills = {}, hp = 0, maxHp = 0 }
    w.ownIcon = UI.IconButton(w, 40, function()
        UI.PickIcon(w.own.icon, function(icon) w.own.icon = icon; w.ownIcon:SetIcon(icon) end)
    end)
    w.ownIcon:SetPoint("TOPLEFT", 16, y - 16)
    w.ownIcon:SetIcon(Effects.DEFAULT_ICON)
    UI.Tooltip(w.ownIcon, "Icon", "Pick an icon from the game's icons.")
    w.ownName = UI.Field(w, "NAME", 190, 40, function() end)
    w.ownName:SetPoint("TOPLEFT", 64, y - 14)
    w.ownMinutes = UI.Field(w, "MINUTES (EMPTY: UNTIL REMOVED)", 210, 4, function() end)
    w.ownMinutes:SetPoint("TOPLEFT", 270, y - 14)
    -- Steppers: - value +.
    local function Stepper(label, x, yy, get, set)
        local text = UI.Text(w, label, 10, "muted")
        text:SetPoint("TOPLEFT", x, yy)
        local minus = UI.Button(w, "-", 20, 20)
        minus:SetPoint("TOPLEFT", x, yy - 14)
        local value = UI.Text(w, "0", 12, "text", "CENTER")
        value:SetPoint("LEFT", minus, "RIGHT", 0, 0)
        value:SetWidth(26)
        local plus = UI.Button(w, "+", 20, 20)
        plus:SetPoint("LEFT", value, "RIGHT", 0, 0)
        local function Show() value:SetText(RPF.Sheet.Signed(get())) end
        minus:SetScript("OnClick", function() set(get() - 1); Show() end)
        plus:SetScript("OnClick", function() set(get() + 1); Show() end)
        Show()
        return { Show = Show, minus = minus, plus = plus, value = value, label = text }
    end
    w.steppers = {}
    for i, a in ipairs(RPF.Sheet.ABILITIES) do
        local key = a[1]
        w.steppers[key] = Stepper(key, 16 + (i - 1) * 78, y - 64, function() return w.own.abilities[key] or 0 end,
            function(v) w.own.abilities[key] = math.max(-10, math.min(10, v)) end)
    end
    -- One skill: pick which, then how much.
    w.skillPick = UI.MakeDropdown(UI.Button(w, "Skill: none", 130, 20))
    w.skillPick:SetPoint("TOPLEFT", 16, y - 118)
    w.skillPick:SetScript("OnClick", function(self)
        local items = { { "None", function() w.own.skill = nil; w.own.skills = {}; self.label:SetText("Skill: none"); w.steppers.skill.Show() end } }
        for _, s in ipairs(RPF.Sheet.SKILLS) do
            local key, name = s[1], s[2]
            items[#items + 1] = { name, function()
                w.own.skill = key
                w.own.skills = { [key] = w.own.skills[w.own.skill or ""] or 0 }
                self.label:SetText(name)
                w.steppers.skill.Show()
            end, checked = w.own.skill == key }
        end
        UI.ShowMenu(self, items)
    end)
    w.steppers.skill = Stepper("SKILL", 160, y - 104, function() return w.own.skill and w.own.skills[w.own.skill] or 0 end,
        function(v) if w.own.skill then w.own.skills[w.own.skill] = math.max(-10, math.min(10, v)) end end)
    w.steppers.maxHp = Stepper("MAX HEALTH", 250, y - 104, function() return w.own.maxHp end,
        function(v) w.own.maxHp = math.max(-100, math.min(100, v)) end)
    w.steppers.hp = Stepper("HEALTH A MINUTE", 366, y - 104, function() return w.own.hp end,
        function(v) w.own.hp = math.max(-20, math.min(20, v)) end)
    w.saveIt = UI.Toggle(w, "Save it to use again", nil, function() return w.own.save end, function(on) w.own.save = on end)
    w.saveIt:SetPoint("TOPLEFT", 16, y - 152)
    w.saveIt:SetWidth(200)
    w.add = UI.Button(w, "Add", 100, 26, "primary")
    w.add:SetPoint("TOPRIGHT", -16, y - 150)
    w.add:SetScript("OnClick", function()
        local name = strtrim(w.ownName.box:GetText() or "")
        if name == "" then
            w.problem:SetText("Give it a name first.")
            return
        end
        local spec = { name = name, icon = w.own.icon, minutes = tonumber(w.ownMinutes.box:GetText()),
            abilities = w.own.abilities, skills = w.own.skills, maxHp = w.own.maxHp, hpPerMinute = w.own.hp }
        if w.own.save and not Effects.Save(spec) then
            w.problem:SetText("Your saved list is full: delete one first (right-click it).")
            return
        end
        Effects.Add(spec)
        w.ownName:SetValue("")
        w.ownMinutes:SetValue("")
        w.own = { abilities = {}, skills = {}, hp = 0, maxHp = 0 }
        w.ownIcon:SetIcon(Effects.DEFAULT_ICON)
        w.skillPick.label:SetText("Skill: none")
        for _, s in pairs(w.steppers) do s.Show() end
        w.saveIt:Refresh()
        w.problem:SetText("")
    end)
    w.problem = UI.Text(w, "", 11, "bad")
    w.problem:SetPoint("TOPLEFT", 16, y - 182)
    w.problem:SetPoint("RIGHT", w, "RIGHT", -16, 0)
    w.since = 0
    w:SetScript("OnUpdate", function(self, elapsed)
        self.since = (self.since or 0) + elapsed
        if self.since > 1 then self.since = 0; Render() end
    end)
    w:Hide()
end

function Effects.Open()
    if not window then Build() end
    window:Show()
    window:Raise()
    Render()
    return window
end

function Effects.Toggle()
    if window and window:IsShown() then window:Hide() else Effects.Open() end
end

RPF.Listen("EFFECTS_CHANGED", function()
    Render()
    -- Others see your effects with your health.
    if RPF.Health and RPF.Health.Share then RPF.Health.Share() end
end)

RPF.AddCommand("effects", "Your effects: open the list (/rpf effects)", function() Effects.Toggle() end)

-- In the side menu under Forge: opens the effects window beside the RP Forge window.
if UI.RegisterAction then
    UI.RegisterAction({ key = "effects", title = "Effects", section = "Forge", sectionOrder = 5, order = 20,
        action = function() Effects.Toggle() end })
end
