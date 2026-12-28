-- RP Forge: status frames (Character, 0.6).
--
-- Two small frames on your screen, like the game's player and target frames, for roleplay:
--   yours     your roleplay name, a health bar, and your effects as a buff bar (hover an icon to read it,
--             right-click to take it off). Shown In character, Out of character, Both or None
--             (settings.statusFrame; "both" to start). IC counts Storyteller; OOC counts Looking for RP.
--   target's  when you target an RP Forge user who shares their health: their name, health and effects.
--             Gone when you have no such target. (settings.targetStatus, on to start.)
-- Both can be dragged; where you put them is kept (settings.statusPos, settings.targetStatusPos).
-- Left-click a frame to open the profile; right-click for its options. /rpf status ic | ooc | both | none | target.
-- First impressions (glances) show as small icons under the health bar (settings.statusImpressions).
local _, RPF = ...
local UI = RPF.UI

local StatusFrames = {}
RPF.StatusFrames = StatusFrames

local WIDTH = 230
local ICON, GAP, PER_ROW = 24, 4, 8
local MODES = { { "ic", "In character" }, { "ooc", "Out of character" }, { "both", "Both" }, { "none", "None" } }
StatusFrames.MODES = MODES

local mine, theirs

-- Settings -----------------------------------------------------------------------------------------------------

function StatusFrames.Mode() return RPF.db.settings.statusFrame or "both" end
function StatusFrames.TargetOn() return RPF.db.settings.targetStatus ~= false end
function StatusFrames.ImpressionsOn() return RPF.db.settings.statusImpressions ~= false end

-- Your roleplay status from your profile as others see it: "ic", "ooc", or nil when there's none.
local function MyStatus()
    local fields = RPF.Sharing.GetProfile(RPF.Sharing.MergedName("player")) or {}
    local fc = fields.FC
    -- Looking for RP (3) is in character, open to walk-ups.
    if fc == "2" or fc == "3" or fc == "4" then return "ic" end
    if fc == "1" then return "ooc" end
    return nil
end
StatusFrames.MyStatus = MyStatus

function StatusFrames.ShowsMine()
    local mode = StatusFrames.Mode()
    if mode == "none" then return false end
    if mode == "both" then return true end
    return MyStatus() == mode
end

-- Building a frame -------------------------------------------------------------------------------------------

local function SavePosition(frame, key)
    local point, _, relative, x, y = frame:GetPoint()
    RPF.db.settings[key] = { point = point, relative = relative, x = x, y = y }
end

local function Place(frame, key, default)
    local pos = RPF.db.settings[key]
    frame:ClearAllPoints()
    if type(pos) == "table" and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relative or pos.point, pos.x or 0, pos.y or 0)
    else
        frame:SetPoint(default[1], UIParent, default[1], default[2], default[3])
    end
end

-- Right-click: your frame's options, or your target's.
local function OptionsMenu(owner)
    local items = {}
    if owner.isTarget then
        items[#items + 1] = { "Open their profile", function() if owner.who then UI.ViewProfile(owner.who) end end }
        items[#items + 1] = { "See their gear", function() if owner.who and RPF.Gear then RPF.Gear.Ask(owner.who) end end }
        items[#items + 1] = { "Browse their stand", function()
            if owner.who and RPF.Vendors then RPF.Vendors.Browse(owner.who) end
        end }
        items[#items + 1] = { "Trade (RP items)", function()
            if owner.who and RPF.Trade then
                local ok, why = RPF.Trade.Ask(owner.who)
                if not ok then RPF.Print(why) end
            end
        end }
        items[#items + 1] = "-"
        items[#items + 1] = { "Hide my target's frame", function() StatusFrames.SetTargetOn(false) end }
    else
        items[#items + 1] = { "Open my profile", function() UI.ViewProfile(RPF.Sharing.MergedName("player")) end }
        items[#items + 1] = "-"
        items[#items + 1] = { "Show my status:", nil, disabled = true }
        for _, m in ipairs(MODES) do
            local mode = m[1]
            items[#items + 1] = { "   " .. m[2], function() StatusFrames.SetMode(mode) end, checked = StatusFrames.Mode() == mode }
        end
        items[#items + 1] = "-"
        items[#items + 1] = { "Show my target's status", function() StatusFrames.SetTargetOn(not StatusFrames.TargetOn()) end,
            checked = StatusFrames.TargetOn() }
    end
    items[#items + 1] = { "Show first impressions", function() StatusFrames.SetImpressionsOn(not StatusFrames.ImpressionsOn()) end,
        checked = StatusFrames.ImpressionsOn() }
    items[#items + 1] = { "Put them back where they started", function() StatusFrames.ResetPositions() end }
    UI.ShowMenu(owner, items)
end

local GLANCE = 20 -- a first impression's icon

-- A first impression's icon: hover to read it.
local function Glance(f, i)
    local b = f.glances[i]
    if not b then
        b = UI.IconButton(f, GLANCE)
        b:SetScript("OnEnter", function(self)
            local g = self.glance
            if not g then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine(g.title ~= "" and g.title or "First impression", 1, 0.82, 0.45)
            if g.text ~= "" then GameTooltip:AddLine(g.text, 0.9, 0.9, 0.9, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function() if f.who then UI.ViewProfile(f.who) end end)
        f.glances[i] = b
    end
    b:Show()
    return b
end

local function Build(name, posKey, default, isTarget)
    local f = CreateFrame("Frame", name, UIParent, UI.BACKDROP_TEMPLATE)
    f:SetSize(WIDTH, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f.dragged = false
    f:SetScript("OnDragStart", function(self) self.dragged = true; self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, posKey)
    end)
    f:SetScript("OnMouseDown", function(self) self.dragged = false end)
    -- Left-click opens the profile (not after a drag); right-click, the options.
    f:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            OptionsMenu(self)
        elseif button == "LeftButton" and not self.dragged and self.who then
            UI.ViewProfile(self.who)
        end
        self.dragged = false
    end)
    UI.Backdrop(f, "window", "border")
    f.isTarget = isTarget
    f.name = UI.Text(f, "", 12, "accent")
    f.name:SetPoint("TOPLEFT", 8, -7)
    f.name:SetPoint("RIGHT", -8, 0)
    f.name:SetWordWrap(false)
    f.bar = UI.Panel(f, "panelAlt", "border")
    f.bar:SetPoint("TOPLEFT", 8, -24)
    f.bar:SetPoint("RIGHT", -8, 0)
    f.bar:SetHeight(14)
    f.fill = f.bar:CreateTexture(nil, "ARTWORK")
    f.fill:SetTexture(UI.WHITE)
    f.fill:SetPoint("TOPLEFT", 1, -1)
    f.fill:SetPoint("BOTTOMLEFT", 1, 1)
    f.value = UI.Text(f.bar, "", 10, "text", "CENTER")
    f.value:SetPoint("CENTER")
    f.icons, f.glances = {}, {}
    f.who = false
    Place(f, posKey, default)
    f.posKey, f.default = posKey, default
    f:Hide()
    return f
end

local function Icon(f, i)
    local b = f.icons[i]
    if not b then
        b = UI.IconButton(f, ICON)
        b.time = UI.Text(b, "", 9, "text", "CENTER")
        b.time:SetPoint("TOP", b, "BOTTOM", 0, -1)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", function(self)
            local e = self.effect
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine(e.name, 1, 0.82, 0.45)
            if e.what and e.what ~= "" then GameTooltip:AddLine(e.what, 0.9, 0.9, 0.9, true) end
            if e.left then GameTooltip:AddLine(e.left, 0.7, 0.7, 0.7) end
            if not f.isTarget then GameTooltip:AddLine("Right-click to take it off.", 0.6, 0.6, 0.6) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self, button)
            if button == "RightButton" and not f.isTarget and self.effect and self.effect.id and RPF.Effects then
                RPF.Effects.Remove(self.effect.id)
            end
        end)
        f.icons[i] = b
    end
    b:Show()
    return b
end

-- Fill a frame for who (their character name): the name shown, their status (FC), health (cur, max),
-- effects { { name, icon, what, left, short, id } } and first impressions (PE, when shown).
local function Fill(f, who, name, fc, cur, max, effects, pe)
    f.who = who
    local status, statusColour
    if RPF.Sharing.StatusText then status, statusColour = RPF.Sharing.StatusText(fc) end
    f.name:SetText((name or "") .. (status and ("  " .. UI.ColorCode("muted") .. "-|r  " .. UI.ColorCode(statusColour) .. status .. "|r") or ""))
    -- First impressions: a row of small icons under the health bar.
    local glances = StatusFrames.ImpressionsOn() and UI.ParseGlances and UI.ParseGlances(pe) or {}
    for i, g in ipairs(glances) do
        if i > PER_ROW then break end
        local b = Glance(f, i)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (i - 1) * (GLANCE + GAP), -44)
        b:SetIcon(g.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.glance = g
    end
    for i = math.min(#glances, PER_ROW) + 1, #f.glances do f.glances[i]:Hide() end
    local top = 44 + (#glances > 0 and (GLANCE + 6) or 0)
    local state, colour = RPF.Health.State(cur, max)
    f.value:SetText(cur .. " / " .. max .. "  " .. state)
    local width = math.max(0, (f.bar:GetWidth() > 0 and f.bar:GetWidth() or (WIDTH - 16)) - 2)
    f.fill:SetWidth(math.max(0.01, width * cur / max))
    f.fill:SetShown(cur > 0)
    local c = UI.Color(colour == "text" and "accent" or colour)
    f.fill:SetVertexColor(c[1], c[2], c[3], 0.85)
    for i, e in ipairs(effects) do
        local b = Icon(f, i)
        local col, row = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + col * (ICON + GAP), -top - row * (ICON + 14))
        b:SetIcon(e.icon or RPF.Effects.DEFAULT_ICON)
        b.time:SetText(e.short or "")
        b.effect = e
    end
    for i = #effects + 1, #f.icons do f.icons[i]:Hide() end
    local rows = math.ceil(#effects / PER_ROW)
    f:SetHeight(top + rows * (ICON + 14) + (rows > 0 and 2 or 0))
end

-- "4m", "45s", "" (until removed).
local function Short(effect)
    local left = RPF.Effects.Left(effect)
    if not left then return "" end
    if left < 60 then return math.ceil(left) .. "s" end
    if left < 3600 then return math.ceil(left / 60) .. "m" end
    return math.floor(left / 3600) .. "h"
end

-- Yours ----------------------------------------------------------------------------------------------------------

function StatusFrames.RenderMine()
    if not RPF.Health or not RPF.Effects then return end
    if not mine then mine = Build("RPForgeStatus", "statusPos", { "CENTER", -260, -190 }, false) end
    if not StatusFrames.ShowsMine() or not RPF.Health.Data() then
        mine:Hide()
        return
    end
    local effects = {}
    for _, e in ipairs(RPF.Effects.List()) do
        effects[#effects + 1] = { id = e.id, name = e.name, icon = e.icon, what = RPF.Effects.Describe(e),
            left = RPF.Effects.LeftText(e), short = Short(e) }
    end
    local me = RPF.Sharing.MergedName("player")
    local fields = RPF.Sharing.GetProfile(me) or {}
    Fill(mine, me, RPF.Relationships and RPF.Relationships.Shown(me) or me, fields.FC,
        RPF.Health.Data().cur, RPF.Health.Max(), effects, fields.PE)
    mine:Show()
end

-- Your target's ------------------------------------------------------------------------------------------------------

local function TargetName()
    if not UnitExists("target") or not UnitIsPlayer("target") then return nil end
    local name = RPF.Sharing.MergedName("target")
    if not name or name == RPF.Sharing.MergedName("player") then return nil end
    return name
end

function StatusFrames.RenderTarget()
    if not RPF.Health or not RPF.Effects then return end
    if not theirs then theirs = Build("RPForgeTargetStatus", "targetStatusPos", { "CENTER", 0, -190 }, true) end
    local name = StatusFrames.TargetOn() and TargetName()
    local hp = name and RPF.Health.Of(name)
    if not hp then
        theirs:Hide()
        return
    end
    -- What they have now (their latest health says), with icons where they told us.
    local effects = RPF.Effects.Current(name, hp.effects)
    local fields = RPF.Sharing.GetProfile(name) or {}
    Fill(theirs, name, RPF.Relationships and RPF.Relationships.Shown(name) or name, fields.FC, hp.cur, hp.max, effects, fields.PE)
    theirs:Show()
end

-- When things change ----------------------------------------------------------------------------------------------

function StatusFrames.SetMode(mode)
    RPF.db.settings.statusFrame = mode
    StatusFrames.RenderMine()
end

function StatusFrames.SetTargetOn(on)
    RPF.db.settings.targetStatus = on and true or false
    StatusFrames.RenderTarget()
end

function StatusFrames.SetImpressionsOn(on)
    RPF.db.settings.statusImpressions = on and true or false
    StatusFrames.RenderMine()
    StatusFrames.RenderTarget()
end

function StatusFrames.ResetPositions()
    RPF.db.settings.statusPos, RPF.db.settings.targetStatusPos = nil, nil
    for _, f in ipairs({ mine, theirs }) do
        if f then Place(f, f.posKey, f.default) end
    end
end

local function Both()
    StatusFrames.RenderMine()
    StatusFrames.RenderTarget()
end

RPF.Listen("DATA_READY", function()
    C_Timer.After(1, Both)
    -- Time left on your effects, every second.
    if C_Timer.NewTicker then
        C_Timer.NewTicker(1, function()
            if mine and mine:IsShown() then RPF.SafeCall("status frame", StatusFrames.RenderMine) end
        end)
    end
end)
RPF.Listen("HEALTH_CHANGED", StatusFrames.RenderMine)
RPF.Listen("EFFECTS_CHANGED", StatusFrames.RenderMine)
RPF.Listen("PROFILE_CHANGED", StatusFrames.RenderMine)
RPF.Listen("PERSON_UPDATED", function() StatusFrames.RenderMine(); StatusFrames.RenderTarget() end)
RPF.Listen("HEALTH_HEARD", StatusFrames.RenderTarget)
RPF.Listen("EFFECTS_HEARD", StatusFrames.RenderTarget)
RPF.OnEvent("PLAYER_TARGET_CHANGED", function()
    -- A new RP Forge target: ask for their health if it isn't known yet.
    local name = TargetName()
    -- Ask any player you target (at most once a minute each): their profile may not have said yet that they
    -- use RP Forge. To anyone without it, the ask is an addon message their game ignores.
    if name and RPF.Health and not RPF.Health.Of(name) then RPF.Health.Ask(name) end
    -- Their glances too (the tooltip alone doesn't bring them): the frame redraws when they arrive.
    if name and RPF.Sharing.RequestTarget then RPF.Sharing.RequestTarget(name) end
    StatusFrames.RenderTarget()
end)

-- Why your target's frame does or doesn't show.
function StatusFrames.Check()
    if not UnitExists("target") then return "You have no target." end
    if not UnitIsPlayer("target") then return "Your target isn't a player." end
    local name = RPF.Sharing.MergedName("target")
    if not name then return "The game doesn't tell who your target is right now." end
    if name == RPF.Sharing.MergedName("player") then return "That's you: your own frame shows your status." end
    if not StatusFrames.TargetOn() then return "Your target's frame is turned off (right-click your frame to turn it on)." end
    local fields = RPF.Sharing.GetProfile(name)
    local va = fields and type(fields.VA) == "string" and fields.VA or nil
    local addon = va and (va:match("RPForge/([^;]+)") and ("RP Forge " .. va:match("RPForge/([^;]+)")) or va:match("^([^/;]+)")) or "not known yet"
    local hp = RPF.Health and RPF.Health.Of(name)
    if hp then return name .. ": health " .. hp.cur .. " / " .. hp.max .. " heard; the frame should show. Their addon: " .. addon .. "." end
    local asked = RPF.Health and RPF.Health.AskedAt(name)
    local heard = RPF.Health and RPF.Health.HeardAt(name)
    local parts = { name .. ": no health heard" .. (heard and " lately" or "") .. "." }
    parts[#parts + 1] = asked and ("Asked " .. math.floor(GetTime() - asked) .. " s ago.") or "Not asked yet."
    parts[#parts + 1] = "Their addon: " .. addon .. "."
    parts[#parts + 1] = "They need RP Forge 0.5.6 or newer with Share ticked on their sheet."
    return table.concat(parts, " ")
end

RPF.AddCommand("status", "Your status frame: /rpf status ic | ooc | both | none, target (your target's frame on or off), or check (why your target's doesn't show)", function(rest)
    rest = strlower(strtrim(tostring(rest or "")))
    if rest == "check" then
        local name = UnitExists("target") and UnitIsPlayer("target") and RPF.Sharing.MergedName("target")
        if name and RPF.Health and not RPF.Health.Of(name) then RPF.Health.Ask(name) end
        RPF.Print(StatusFrames.Check())
        return
    end
    if rest == "target" then
        StatusFrames.SetTargetOn(not StatusFrames.TargetOn())
        RPF.Print("your target's frame is " .. (StatusFrames.TargetOn() and "on." or "off."))
        return
    end
    for _, m in ipairs(MODES) do
        if rest == m[1] then
            StatusFrames.SetMode(m[1])
            RPF.Print("your status frame shows: " .. m[2] .. ".")
            return
        end
    end
    RPF.Print("try /rpf status ic, ooc, both or none (now: " .. StatusFrames.Mode() .. "), or /rpf status check.")
end)
