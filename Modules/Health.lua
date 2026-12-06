-- RP Forge: health (Character, 0.5).
--
-- Your character's health for roleplay fights: current and max on the sheet (RPF.char.sheet.hp), with a
-- state worked out from them (Unhurt, Hurt, Wounded, Badly wounded, Down). With "Share my health" on (it is
-- by default), RP Forge users in your group or nearby are told when it changes, and see it on your
-- tooltip and your profile. Someone's tooltip that has no health yet asks them for it (at most once a
-- minute each).
local _, RPF = ...
local UI = RPF.UI

local Health = {}
RPF.Health = Health

local MAX_HP = 9999
local SHARE_DELAY = 1.5     -- seconds: a few quick clicks send one message
local ASK_EVERY = 60        -- seconds between asking the same person
local FRESH = 30 * 60       -- what someone told is shown for this long

local known = {}            -- bare name -> { cur, max, at }
local asked = {}            -- bare name -> GetTime()

local function Bare(name) return strlower((tostring(name or ""):gsub("%-.*$", ""))) end

-- Data ------------------------------------------------------------------------------------------------------

function Health.Data()
    local sheet = RPF.Sheet and RPF.Sheet.Data()
    if not sheet then return nil end
    sheet.hp = sheet.hp or { cur = 10, max = 10 }
    return sheet.hp
end

function Health.SharingOn() return RPF.db.settings.shareHealth ~= false end

-- What your effects (Effects.lua) and worn gear (Gear.lua) add to your max health.
function Health.Bonus()
    return (RPF.Effects and RPF.Effects.MaxHpBonus() or 0) + (RPF.Gear and RPF.Gear.MaxHpBonus() or 0)
end

-- Your max health with your effects and gear: +5 max health from a helm counts here.
function Health.Max()
    local hp = Health.Data()
    if not hp then return 1 end
    return math.max(1, hp.max + Health.Bonus())
end

-- The state of cur out of max: label and colour key.
function Health.State(cur, max)
    cur, max = tonumber(cur) or 0, math.max(1, tonumber(max) or 1)
    if cur <= 0 then return "Down", "bad" end
    if cur >= max then return "Unhurt", "good" end
    if cur * 4 <= max then return "Badly wounded", "bad" end
    if cur * 2 <= max then return "Wounded", "warn" end
    return "Hurt", "text"
end

-- "12 / 20, Wounded".
function Health.Text(cur, max)
    return cur .. " / " .. max .. ", " .. (Health.State(cur, max))
end

local Share

-- Set your health: cur and/or max (nil keeps it). Shared a moment later.
function Health.Set(cur, max)
    local hp = Health.Data()
    if not hp then return end
    hp.max = math.max(1, math.min(MAX_HP, math.floor(tonumber(max) or hp.max)))
    hp.cur = math.max(0, math.min(Health.Max(), math.floor(tonumber(cur) or hp.cur)))
    RPF.Send("HEALTH_CHANGED")
    Share()
end

-- Take damage, or heal (amounts are counted as positive).
function Health.Damage(amount)
    local hp = Health.Data()
    if hp then Health.Set(hp.cur - math.max(0, math.floor(tonumber(amount) or 0))) end
end

function Health.Heal(amount)
    local hp = Health.Data()
    if hp then Health.Set(hp.cur + math.max(0, math.floor(tonumber(amount) or 0))) end
end

-- Sharing ---------------------------------------------------------------------------------------------------
-- "HP" carries cur/max and your character's ID (your own coming back through your group is skipped); "HQ"
-- asks for it.

local SEP = "\031"
local shareSerial = 0

local function Payload()
    local hp = Health.Data()
    if not hp then return nil end
    local effects = RPF.Effects and RPF.Effects.Names() or ""
    return hp.cur .. SEP .. Health.Max() .. SEP .. (UnitGUID and UnitGUID("player") or "") .. SEP .. effects:sub(1, 150)
end

local function SendNow()
    if not Health.SharingOn() then return end
    local payload = Payload()
    if not payload then return end
    local group = RPF.Comm.GroupChannel and RPF.Comm.GroupChannel()
    if group then RPF.Comm.Send("HP", payload, group) end
    local chat = RPF.RPChat
    for _, name in ipairs(chat and chat.NearbyForgeUsers and chat.NearbyForgeUsers() or {}) do
        RPF.Comm.Send("HP", payload, "WHISPER", name)
    end
end

Share = function()
    shareSerial = shareSerial + 1
    local serial = shareSerial
    C_Timer.After(SHARE_DELAY, function()
        if serial == shareSerial then SendNow() end
    end)
end
Health.ShareNow = SendNow
Health.Share = function() Share() end

RPF.Comm.On("HP", function(payload, sender)
    local cur, max, guid, effects = strsplit(SEP, payload or "")
    cur, max = tonumber(cur), tonumber(max)
    if not cur or not max or max < 1 then return end
    if guid and guid ~= "" and UnitGUID and guid == UnitGUID("player") then return end
    known[Bare(sender)] = { cur = math.max(0, math.min(cur, max)), max = math.min(max, MAX_HP), at = time(),
        effects = effects and effects ~= "" and effects:gsub("[%c|]", ""):sub(1, 150) or nil }
    RPF.Send("HEALTH_HEARD", sender)
end)

RPF.Comm.On("HQ", function(_, sender)
    if not Health.SharingOn() then return end
    local payload = Payload()
    if payload then RPF.Comm.Send("HP", payload, "WHISPER", sender) end
end)

-- What someone told about their health, if recent: { cur, max, at } or nil.
function Health.Of(name)
    -- Your own, as others see it (only while you share it).
    local me = RPF.Sharing.MergedName("player")
    if name and me and Bare(name) == Bare(me) then
        local hp = Health.SharingOn() and Health.Data()
        local effects = RPF.Effects and RPF.Effects.Names() or ""
        return hp and { cur = hp.cur, max = Health.Max(), at = time(), effects = effects ~= "" and effects or nil } or nil
    end
    local item = known[Bare(name)]
    if item and time() - item.at < FRESH then return item end
    return nil
end

-- Ask an RP Forge user for their health (when their tooltip shows and it isn't known).
function Health.Ask(name)
    local bare = Bare(name)
    if bare == "" or (asked[bare] and GetTime() - asked[bare] < ASK_EVERY) then return end
    asked[bare] = GetTime()
    RPF.Comm.Send("HQ", "1", "WHISPER", name)
end

-- When you last asked someone, and when they last told (for /rpf status check): GetTime() and time() or nil.
function Health.AskedAt(name) return asked[Bare(name)] end
function Health.HeardAt(name)
    local item = known[Bare(name)]
    return item and item.at or nil
end

-- On tooltips: "Health: 12 / 20, Wounded", in the state's colour.
local function UsesRPForge(name)
    local fields = RPF.Sharing.GetProfile(name)
    return fields and type(fields.VA) == "string" and fields.VA:find("RPForge/", 1, true) ~= nil
end

function Health.TooltipLine(tooltip, unit)
    if not unit or RPF.IsSecret(unit) or not UnitIsPlayer(unit) then return end
    local name = RPF.Sharing.MergedName(unit)
    if not name then return end
    local hp = Health.Of(name)
    if not hp then
        if name ~= RPF.Sharing.MergedName("player") and UsesRPForge(name) then Health.Ask(name) end
        return
    end
    local state, colour = Health.State(hp.cur, hp.max)
    -- (Tooltips are dark: the Forge theme's colours read well on them.)
    local forge = UI.THEMES and UI.THEMES.forge and UI.THEMES.forge.colors
    local c = forge and (forge[colour] or forge.text) or { 1, 1, 1 }
    tooltip:AddLine("Health: " .. hp.cur .. " / " .. hp.max .. ", " .. state, c[1], c[2], c[3])
    if hp.effects then tooltip:AddLine("Effects: " .. hp.effects, 0.85, 0.75, 1, true) end
    tooltip:Show()
end

local function OnTooltipUnit(tooltip)
    if tooltip ~= GameTooltip then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or unit == nil or RPF.IsSecret(unit) then unit = UnitExists("mouseover") and "mouseover" or nil end
    if unit then RPF.SafeCall("health tooltip", Health.TooltipLine, tooltip, unit) end
end

RPF.Listen("DATA_READY", function()
    if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnTooltipUnit)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
    end
end)

-- Tell your group when you join one, and everyone after logging in.
RPF.OnEvent("GROUP_ROSTER_UPDATE", function() Share() end)
RPF.OnEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(12, SendNow) end)

-- On the sheet ----------------------------------------------------------------------------------------------
-- Health.BuildPanel(parent) makes the HEALTH part of the sheet; Health.RenderPanel(panel) fills it in.

function Health.BuildPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetSize(310, 88)
    local label = UI.Text(panel, "HEALTH", 10, "muted")
    label:SetPoint("TOPLEFT", 0, 0)
    panel.state = UI.Text(panel, "", 10, "muted", "RIGHT")
    panel.state:SetPoint("TOPRIGHT", 0, 0)
    -- The bar: drawn in code.
    panel.bar = UI.Panel(panel, "panelAlt", "border")
    panel.bar:SetPoint("TOPLEFT", 0, -16)
    panel.bar:SetSize(310, 16)
    panel.fill = panel.bar:CreateTexture(nil, "ARTWORK")
    panel.fill:SetTexture(UI.WHITE)
    panel.fill:SetPoint("TOPLEFT", 1, -1)
    panel.fill:SetPoint("BOTTOMLEFT", 1, 1)
    panel.value = UI.Text(panel.bar, "", 11, "text", "CENTER")
    panel.value:SetPoint("CENTER")
    -- Quick buttons, an amount, Take and Heal.
    local function Small(text, x, onClick, tip)
        local b = UI.Button(panel, text, 34, 22)
        b:SetPoint("TOPLEFT", x, -40)
        b:SetScript("OnClick", onClick)
        if tip then UI.Tooltip(b, text, tip) end
        return b
    end
    Small("-5", 0, function() Health.Damage(5) end, "Take 5 damage.")
    Small("-1", 38, function() Health.Damage(1) end, "Take 1 damage.")
    Small("+1", 76, function() Health.Heal(1) end, "Heal 1.")
    Small("+5", 114, function() Health.Heal(5) end, "Heal 5.")
    panel.amount = UI.EditBox(panel, 50, 22)
    panel.amount:SetPoint("TOPLEFT", 158, -40)
    panel.amount:SetMaxLetters(4)
    panel.take = UI.Button(panel, "Take", 48, 22)
    panel.take:SetPoint("LEFT", panel.amount, "RIGHT", 4, 0)
    panel.take:SetScript("OnClick", function()
        Health.Damage(tonumber(panel.amount:GetText()) or 0)
        panel.amount:SetText("")
    end)
    UI.Tooltip(panel.take, "Take damage", "Take the amount written to the left.")
    panel.heal = UI.Button(panel, "Heal", 48, 22)
    panel.heal:SetPoint("LEFT", panel.take, "RIGHT", 2, 0)
    panel.heal:SetScript("OnClick", function()
        Health.Heal(tonumber(panel.amount:GetText()) or 0)
        panel.amount:SetText("")
    end)
    UI.Tooltip(panel.heal, "Heal", "Heal the amount written to the left.")
    -- Max, and sharing.
    local maxLabel = UI.Text(panel, "Max", 11, "muted")
    maxLabel:SetPoint("TOPLEFT", 0, -72)
    local maxMinus = UI.Button(panel, "-", 22, 20)
    maxMinus:SetPoint("LEFT", maxLabel, "RIGHT", 6, 0)
    maxMinus:SetScript("OnClick", function() Health.Set(nil, Health.Data().max - 1) end)
    panel.max = UI.Text(panel, "", 12, "text", "CENTER")
    panel.max:SetPoint("LEFT", maxMinus, "RIGHT", 2, 0)
    panel.max:SetWidth(34)
    local maxPlus = UI.Button(panel, "+", 22, 20)
    maxPlus:SetPoint("LEFT", panel.max, "RIGHT", 2, 0)
    maxPlus:SetScript("OnClick", function() Health.Set(nil, Health.Data().max + 1) end)
    local full = UI.Button(panel, "Full", 44, 20)
    full:SetPoint("LEFT", maxPlus, "RIGHT", 6, 0)
    full:SetScript("OnClick", function() Health.Set(Health.Data().max) end)
    UI.Tooltip(full, "Full health", "Back to full health, after a rest.")
    panel.share = UI.Toggle(panel, "Share", nil, Health.SharingOn, function(on)
        RPF.db.settings.shareHealth = on
        if on then SendNow() end
    end)
    panel.share:SetPoint("TOPLEFT", 214, -71)
    panel.share:SetWidth(96)
    panel.share:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Share my health: RP Forge users in your group or nearby see it on your tooltip and profile.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.share:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return panel
end

function Health.RenderPanel(panel)
    local hp = Health.Data()
    if not panel or not hp then return end
    local max = Health.Max()
    local state, colour = Health.State(hp.cur, max)
    panel.state:SetText(state)
    UI.SetTextColor(panel.state, colour)
    panel.value:SetText(hp.cur .. " / " .. max)
    local width = math.max(0, (panel.bar:GetWidth() - 2) * hp.cur / max)
    panel.fill:SetWidth(math.max(0.01, width))
    panel.fill:SetShown(hp.cur > 0)
    local c = UI.Color(colour == "text" and "accent" or colour)
    panel.fill:SetVertexColor(c[1], c[2], c[3], 0.85)
    -- Your own max, and what effects add to it.
    local bonus = max - hp.max
    panel.max:SetText(tostring(hp.max) .. (bonus ~= 0 and (" " .. UI.ColorCode(bonus > 0 and "good" or "bad") .. RPF.Sheet.Signed(bonus) .. "|r") or ""))
    panel.share:Refresh()
end

-- /rpf hp 12, /rpf hp -3 (take), /rpf hp +4 (heal), /rpf hp max 20.
RPF.AddCommand("hp", "Your health: /rpf hp -3 (take), /rpf hp +4 (heal), /rpf hp 12, /rpf hp max 20", function(rest)
    rest = strtrim(tostring(rest or ""))
    local hp = Health.Data()
    if not hp then return end
    local max = rest:match("^max%s+(%d+)$")
    if max then
        Health.Set(nil, tonumber(max))
    elseif rest:match("^%-%d+$") then
        Health.Damage(tonumber(rest:sub(2)))
    elseif rest:match("^%+%d+$") then
        Health.Heal(tonumber(rest:sub(2)))
    elseif rest:match("^%d+$") then
        Health.Set(tonumber(rest))
    elseif rest ~= "" then
        RPF.Print("try /rpf hp -3, /rpf hp +4, /rpf hp 12 or /rpf hp max 20.")
        return
    end
    hp = Health.Data()
    RPF.Print("health: " .. Health.Text(hp.cur, Health.Max()) .. ".")
end)

-- Effects or gear changed your max. More max health adds to your health too (put on a +5 helm: 15 / 20
-- becomes 20 / 25); less only keeps your health within the new max (take it off: 20 / 25 becomes 20 / 20).
RPF.Listen("EFFECTS_CHANGED", function()
    local hp = Health.Data()
    if not hp then return end
    local bonus = Health.Bonus()
    local before = hp.bonus or bonus
    hp.bonus = bonus
    local cur = hp.cur
    if bonus > before then cur = cur + (bonus - before) end
    cur = math.max(0, math.min(Health.Max(), cur))
    if cur ~= hp.cur then
        hp.cur = cur
        RPF.Send("HEALTH_CHANGED")
        Share()
    end
end)
