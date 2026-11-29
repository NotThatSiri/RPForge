-- RP Forge: effects (Character, 0.5).
--
-- Timed effects you put on yourself: Bleeding, Blessed, Exhausted, or your own. An effect can change
-- abilities (their modifiers, so their checks and skills roll with it) and health each minute, for a number
-- of minutes or until you remove it. Health only changes while you're logged in (nothing ticks while
-- you're away), and you're told when an effect wears off. The names are shared with your health
-- (Health.lua), so RP Forge users see "Effects: Bleeding, Blessed" on your tooltip and profile.
--
-- RPF.char.sheet.effects = { { id, name, started, duration (seconds, or nil), abilities = { WIS = 2 },
--   hpPerMinute, lastTick } }
local _, RPF = ...
local UI = RPF.UI

local Effects = {}
RPF.Effects = Effects

local AWAY = 5 * 60 -- a longer gap between ticks: you were logged out, nothing ticks for it

-- Ready-made effects.
Effects.PRESETS = {
    { name = "Bleeding", minutes = 5, hpPerMinute = -1, tip = "Lose 1 health a minute." },
    { name = "Blessed", minutes = 10, abilities = { WIS = 2 }, tip = "+2 to Wisdom." },
    { name = "Inspired", minutes = 10, abilities = { CHA = 2 }, tip = "+2 to Charisma." },
    { name = "Poisoned", minutes = 10, abilities = { STR = -2, DEX = -2 }, tip = "-2 to Strength and Dexterity." },
    { name = "Exhausted", abilities = { STR = -2, DEX = -2 }, tip = "-2 to Strength and Dexterity, until you rest." },
    { name = "Resting", minutes = 10, hpPerMinute = 1, tip = "Gain 1 health a minute." },
    { name = "Tipsy", minutes = 30, abilities = { DEX = -2, CHA = 2 }, tip = "-2 to Dexterity, +2 to Charisma." },
}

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
    for i = #list, 1, -1 do
        local left = Effects.Left(list[i], now)
        if left and left <= 0 then
            local gone = table.remove(list, i)
            RPF.Print(gone.name .. " has worn off.")
            Changed()
        end
    end
    return list
end

-- Put an effect on yourself: { name, minutes (nil: until removed), abilities, hpPerMinute }.
function Effects.Add(spec)
    local list = Store()
    if not list or not spec or not spec.name or strtrim(spec.name) == "" then return nil end
    local n = 1
    for _, e in ipairs(list) do n = math.max(n, (e.id or 0) + 1) end
    local abilities = {}
    for key, value in pairs(spec.abilities or {}) do
        value = math.floor(tonumber(value) or 0)
        if value ~= 0 then abilities[key] = math.max(-10, math.min(10, value)) end
    end
    local minutes = tonumber(spec.minutes)
    local effect = {
        id = n, name = strtrim(spec.name):sub(1, 40), started = time(), lastTick = time(),
        duration = minutes and minutes > 0 and math.floor(minutes * 60) or nil,
        abilities = abilities, hpPerMinute = math.floor(tonumber(spec.hpPerMinute) or 0),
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

-- What your effects add to an ability's modifier.
function Effects.AbilityBonus(key)
    local total = 0
    for _, e in ipairs(Effects.List()) do total = total + (e.abilities and e.abilities[key] or 0) end
    return total
end

-- "+2 to Wisdom, 1 health a minute" for an effect.
function Effects.Describe(effect)
    local parts = {}
    for _, a in ipairs(RPF.Sheet.ABILITIES) do
        local v = effect.abilities and effect.abilities[a[1]]
        if v and v ~= 0 then parts[#parts + 1] = RPF.Sheet.Signed(v) .. " to " .. a[2] end
    end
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

-- The window -------------------------------------------------------------------------------------------------

local window
local ROWS = 6

local function Render()
    if not window then return end
    local list = Effects.List()
    for i, row in ipairs(window.rows) do
        local e = list[i]
        row:SetShown(e ~= nil)
        if e then
            row.id = e.id
            row.name:SetText(e.name)
            row.what:SetText(Effects.Describe(e))
            row.left:SetText(Effects.LeftText(e))
        end
    end
    window.none:SetShown(#list == 0)
end

local function Build()
    window = CreateFrame("Frame", "RPForgeEffects", UIParent, UI.BACKDROP_TEMPLATE)
    window:SetSize(460, 560)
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
        row.name = UI.Text(row, "", 12, "accent")
        row.name:SetPoint("TOPLEFT", 8, -5)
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
        local b = UI.Button(w, preset.name, 101, 24)
        b:SetPoint("TOPLEFT", 16 + col * 106, y - 16 - row * 28)
        b:SetScript("OnClick", function() Effects.Add(preset) end)
        UI.Tooltip(b, preset.name, preset.tip .. (preset.minutes and (" " .. preset.minutes .. " minutes.") or ""))
        w.presets[i] = b
    end

    -- Your own.
    y = y - 16 - 2 * 28 - 10
    local ownLabel = UI.Text(w, "YOUR OWN", 10, "muted")
    ownLabel:SetPoint("TOPLEFT", 16, y)
    w.ownName = UI.Field(w, "NAME", 200, 40, function() end)
    w.ownName:SetPoint("TOPLEFT", 16, y - 14)
    w.ownMinutes = UI.Field(w, "MINUTES (EMPTY: UNTIL REMOVED)", 200, 4, function() end)
    w.ownMinutes:SetPoint("TOPLEFT", 228, y - 14)
    -- Ability changes and health a minute: small - value + steppers.
    w.own = { abilities = {}, hp = 0 }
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
        return { Show = Show, minus = minus, plus = plus, value = value }
    end
    w.steppers = {}
    for i, a in ipairs(RPF.Sheet.ABILITIES) do
        local key = a[1]
        w.steppers[key] = Stepper(key, 16 + (i - 1) * 72, y - 64, function() return w.own.abilities[key] or 0 end,
            function(v) w.own.abilities[key] = math.max(-10, math.min(10, v)) end)
    end
    w.steppers.hp = Stepper("HEALTH A MINUTE", 16, y - 104, function() return w.own.hp end,
        function(v) w.own.hp = math.max(-20, math.min(20, v)) end)
    w.add = UI.Button(w, "Add", 100, 26, "primary")
    w.add:SetPoint("TOPRIGHT", -16, y - 112)
    w.add:SetScript("OnClick", function()
        local name = strtrim(w.ownName.box:GetText() or "")
        if name == "" then
            w.problem:SetText("Give it a name first.")
            return
        end
        Effects.Add({ name = name, minutes = tonumber(w.ownMinutes.box:GetText()), abilities = w.own.abilities, hpPerMinute = w.own.hp })
        w.ownName:SetValue("")
        w.ownMinutes:SetValue("")
        w.own = { abilities = {}, hp = 0 }
        for _, s in pairs(w.steppers) do s.Show() end
        w.problem:SetText("")
    end)
    w.problem = UI.Text(w, "", 11, "bad")
    w.problem:SetPoint("TOPLEFT", 16, y - 142)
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
