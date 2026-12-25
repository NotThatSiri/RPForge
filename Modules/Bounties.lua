-- RP Forge: bounties and contracts (0.9 Packs & Quests, part 3).
--
-- A bounty is one of your quests offered to the player you target, with a reward in RP coins and, for a contract,
-- a deadline. Unlike a quest you give, it stays linked: their steps are reported back to you, and when they complete
-- it the reward is offered to them through the usual giving (they accept it like any gift). The reward is set aside
-- from your RP coins while the bounty runs, and comes back if it's declined, failed, given up, called off or runs
-- out of time. Roleplay only: RP coins, never real gold.
--
-- RPF.char.bounties = { { id, quest (uid), name, to, reward, held, seconds, deadline, state, step, steps, at } }
--   state: offered | taken | done | paid | declined | failed | left | cancelled | expired | unanswered
-- On the one who took it: quest.bounty = { id, from, reward, seconds, deadline, at, ended }
-- Messages: "BO" an offer (long): id, reward, seconds, the quest; "BA" the answer; "BP" progress: id, state, step,
-- steps; "BC" called off.
-- Wanted: a bounty on someone (an NPC from World > NPCs, or a player): its quest is made for you (find them, defeat
-- them, or bring them in). A player who is wanted is told ("BW": id, quest name, who it's offered to) and can say no
-- ("BN": id), which calls it off.
local _, RPF = ...
local UI = RPF.UI

local Bounties = {}
RPF.Bounties = Bounties

local SEP = "\031"
local ANSWER_SECONDS = 600  -- an offer nobody answers ends after this
local GRACE_SECONDS = 300   -- a deadline passed this long ago: it's over on your side too
Bounties.DEADLINES = { { 0, "None" }, { 3600, "1 hour" }, { 86400, "1 day" }, { 604800, "1 week" } }

local ENDED = { declined = true, failed = true, left = true, cancelled = true, expired = true, unanswered = true, paid = true }

local function Changed() RPF.Send("BOUNTIES_CHANGED") end
local function G() return RPF.Giving end
local function CoinsText(copper) return G().CoinText(copper) .. " RP coins" end

-- Names from messages may carry a realm; the one you targeted may not.
local function Same(a, b)
    if not a or not b then return false end
    return a == b or tostring(a):match("^[^-]+") == tostring(b):match("^[^-]+")
end

local function Safe(encoded)
    return (encoded:gsub("[%c|]", function(c) return string.format("~%02x", c:byte()) end))
end

function Bounties.Duration(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds >= 86400 then local n = math.floor(seconds / 86400 + 0.5); return n .. (n == 1 and " day" or " days") end
    if seconds >= 3600 then local n = math.floor(seconds / 3600 + 0.5); return n .. (n == 1 and " hour" or " hours") end
    local n = math.max(1, math.floor(seconds / 60 + 0.5))
    return n .. (n == 1 and " minute" or " minutes")
end

local function DueText(deadline)
    if not deadline then return nil end
    local left = deadline - time()
    if left <= 0 then return "past its deadline" end
    return "due in " .. Bounties.Duration(left)
end

-- The ones you posted ------------------------------------------------------------------------------------------------

function Bounties.Posted()
    RPF.char.bounties = RPF.char.bounties or {}
    return RPF.char.bounties
end

function Bounties.Get(id)
    for _, r in ipairs(Bounties.Posted()) do if r.id == id then return r end end
    return nil
end

-- The reward set aside goes back into your bag.
local function Release(r)
    if (r.held or 0) > 0 then
        G().AddCoins(r.held)
        r.held = 0
    end
end

local serial = 0

-- Offer a quest as a bounty to name: reward in copper, seconds to do it in (0: no deadline). True and the record, or
-- false and why.
function Bounties.Post(quest, name, reward, seconds)
    if not quest then return false, "Pick a quest first." end
    if not name then return false, "Target the player you want to offer it to." end
    reward = math.max(0, math.floor(tonumber(reward) or 0))
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if reward > G().Coins() then return false, "You don't have that many RP coins for the reward." end
    serial = serial + 1
    local id = "B" .. time() .. "-" .. serial .. "-" .. math.random(100, 999)
    local payload = id .. SEP .. reward .. SEP .. seconds .. SEP .. Safe(G().Encode(RPF.Quests.Pack(quest)))
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    if not send("BO", payload, "WHISPER", name) then return false, "It couldn't be sent (is it too big, or are they away?)." end
    if reward > 0 then G().TakeCoins(reward) end
    local r = { id = id, quest = quest.uid, name = quest.name, to = name, reward = reward, held = reward, seconds = seconds,
        state = "offered", step = 0, steps = #quest.steps, at = time() }
    table.insert(Bounties.Posted(), 1, r)
    RPF.Print("you offered " .. name .. " the bounty \"" .. quest.name .. "\"" .. (reward > 0 and (" for " .. CoinsText(reward)) or "")
        .. ". The reward is set aside until it's paid or the bounty ends.")
    Changed()
    return true, r
end

-- Pay the reward: offered to them through the usual giving (they accept it like a gift).
function Bounties.Pay(r)
    if not r or r.state ~= "done" then return false end
    if (r.reward or 0) == 0 then r.state = "paid"; Changed(); return true end
    Release(r)
    local ok, why = G().Offer(r.to, nil, 0, r.reward)
    if ok then
        r.state = "paid"
    else
        RPF.Print("the reward for \"" .. r.name .. "\" couldn't be offered: " .. tostring(why) .. " Pay it from Bounties when you can.")
    end
    Changed()
    return ok
end

-- Call it off: the reward comes back; their quest stays theirs, without a reward.
function Bounties.Cancel(r)
    if not r or (r.state ~= "offered" and r.state ~= "taken") then return false end
    Release(r)
    r.state = "cancelled"
    RPF.Comm.Send("BC", r.id, "WHISPER", r.to)
    Changed()
    return true
end

function Bounties.Forget(r)
    if not r or not ENDED[r.state] then return false end
    local all = Bounties.Posted()
    for i, other in ipairs(all) do if other == r then table.remove(all, i) end end
    Changed()
    return true
end

local STATE_TEXT = { offered = "Offered: waiting for an answer", declined = "Declined", done = "Completed: the reward is to be paid",
    paid = "Completed, and the reward offered", failed = "Failed", left = "Given up", cancelled = "Called off",
    expired = "The deadline passed", unanswered = "No answer" }

function Bounties.StateText(r)
    if r.state == "taken" then
        return (r.step > 0 and ("Step " .. r.step .. " of " .. r.steps) or "Taken on") .. (r.deadline and ("  -  " .. DueText(r.deadline)) or "")
    end
    return STATE_TEXT[r.state] or r.state
end

-- Their answer.
RPF.Comm.On("BA", function(payload, sender)
    local id, yes = tostring(payload):match("^([^\031]+)\031(.*)$")
    local r = Bounties.Get(id)
    if not r or r.state ~= "offered" or not Same(r.to, sender) then return end
    if yes == "1" then
        r.state, r.taken = "taken", time()
        r.deadline = (r.seconds or 0) > 0 and (time() + r.seconds) or nil
        RPF.Print(sender .. " took on your bounty \"" .. r.name .. "\".")
    else
        r.state = "declined"
        Release(r)
        RPF.Print(sender .. " turned down your bounty \"" .. r.name .. "\". The reward is back in your bag.")
    end
    Changed()
end)

-- How they're doing.
RPF.Comm.On("BP", function(payload, sender)
    local id, state, step, steps = tostring(payload):match("^([^\031]+)\031([^\031]*)\031([^\031]*)\031(.*)$")
    local r = Bounties.Get(id)
    if not r or not Same(r.to, sender) or (r.state ~= "taken" and r.state ~= "offered") then return end
    r.step, r.steps = tonumber(step) or r.step, tonumber(steps) or r.steps
    if state == "active" then
        r.state = "taken"
        RPF.Print(sender .. ": step " .. r.step .. " of " .. r.steps .. " on your bounty \"" .. r.name .. "\".")
    elseif state == "done" then
        r.state = "done"
        RPF.Print(sender .. " completed your bounty \"" .. r.name .. "\".")
        Bounties.Pay(r)
    elseif state == "failed" or state == "left" then
        r.state = state
        Release(r)
        RPF.Print(sender .. (state == "failed" and " failed" or " gave up") .. " your bounty \"" .. r.name .. "\". The reward is back in your bag.")
    end
    Changed()
end)

-- The ones you took ---------------------------------------------------------------------------------------------------

local function Taken()
    local list = {}
    for _, q in ipairs(RPF.Quests and RPF.Quests.All() or {}) do if q.bounty then list[#list + 1] = q end end
    return list
end
Bounties.TakenList = Taken

-- "Bounty: 5s RP coins, paid by Bram when you complete it. Deadline: 1 day."
function Bounties.TermsText(b, from)
    local reward = tonumber(b.reward) or 0
    return UI.ColorCode("accent") .. "Bounty|r: " .. (reward > 0 and (CoinsText(reward) .. ", paid by " .. from .. " when you complete it") or "no reward")
        .. ((tonumber(b.seconds) or 0) > 0 and (". Deadline: " .. Bounties.Duration(b.seconds) .. " (a contract)") or "") .. "."
end

-- On the quest log: "Bounty from Bram: 5s RP coins  -  due in 3 hours".
function Bounties.TakenText(quest)
    local b = quest.bounty
    local pr = RPF.Quests.Progress(quest)
    local text = "Bounty from " .. b.from .. ": " .. ((b.reward or 0) > 0 and CoinsText(b.reward) or "no reward")
    if b.ended == "cancelled" then return text .. "  -  called off" end
    if pr and pr.state == "active" and b.deadline then text = text .. "  -  " .. DueText(b.deadline) end
    return text
end

-- Taking it (from the quest offer window): what goes on the quest.
function Bounties.Taken(offer, quest)
    local b = offer.bounty
    return { id = b.id, from = offer.from, reward = b.reward, seconds = b.seconds,
        deadline = (b.seconds or 0) > 0 and (time() + b.seconds) or nil, at = time() }
end

function Bounties.Answer(offer, take)
    RPF.Comm.Send("BA", offer.bounty.id .. SEP .. (take and "1" or "0"), "WHISPER", offer.from)
end

RPF.Comm.On("BO", function(payload, sender)
    local id, reward, seconds, data = tostring(payload):match("^([^\031]+)\031(%d+)\031(%d+)\031(.*)$")
    if not id then return end
    data = G().Decode(data)
    if type(data) ~= "table" or type(data.uid) ~= "string" or type(data.name) ~= "string" then return end
    local offers = RPF.Quests.Offers()
    offers[#offers + 1] = { from = sender, data = data,
        bounty = { id = id, reward = tonumber(reward) or 0, seconds = math.min(tonumber(seconds) or 0, 60 * 86400) } }
    RPF.Quests.ShowOffer()
end)

-- Tell who offered it how it's going (and nothing after it ends).
RPF.Listen("QUEST_PROGRESS", function(quest)
    local b = quest and quest.bounty
    if not b or b.ended then return end
    local pr = RPF.Quests.Progress(quest)
    if not pr then return end
    RPF.Comm.Send("BP", b.id .. SEP .. pr.state .. SEP .. (pr.step or 0) .. SEP .. #quest.steps, "WHISPER", b.from)
    if pr.state ~= "active" then
        b.ended = pr.state
        if pr.state == "done" and (b.reward or 0) > 0 then
            RPF.Print(b.from .. " will offer you the reward: " .. CoinsText(b.reward) .. ".")
        end
    end
end)

-- Called off by who offered it.
RPF.Comm.On("BC", function(payload, sender)
    for _, q in ipairs(Taken()) do
        local b = q.bounty
        if b.id == payload and Same(b.from, sender) and not b.ended then
            b.ended = "cancelled"
            RPF.Print(sender .. " called off the bounty \"" .. q.name .. "\". The quest stays yours, without a reward.")
            RPF.Send("QUESTS_CHANGED")
            Changed()
        end
    end
end)

-- Time: contracts past their deadline fail; offers nobody answered end.
function Bounties.Check()
    local now = time()
    for _, q in ipairs(Taken()) do
        local b = q.bounty
        if not b.ended and b.deadline and now > b.deadline and RPF.Quests.Active(q.id) then
            RPF.Quests.FailWith(q.id, "the deadline passed.")
        end
    end
    for _, r in ipairs(Bounties.Posted()) do
        if r.state == "offered" and now - r.at > ANSWER_SECONDS then
            r.state = "unanswered"
            Release(r)
            Changed()
        elseif r.state == "taken" and r.deadline and now > r.deadline + GRACE_SECONDS then
            r.state = "expired"
            Release(r)
            RPF.Print("your bounty \"" .. r.name .. "\" for " .. r.to .. " ran out of time. The reward is back in your bag.")
            Changed()
        end
    end
end

RPF.Listen("DATA_READY", function()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, function() RPF.SafeCall("bounties", Bounties.Check) end) end
end)

-- Offering one: reward and deadline --------------------------------------------------------------------------------

local post

function Bounties.PostWindow(quest)
    if not post then
        post = CreateFrame("Frame", "RPForgeBountyPost", UIParent, UI.BACKDROP_TEMPLATE)
        local w = post
        w:SetSize(360, 270)
        w:SetPoint("CENTER", 0, 100)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        w:SetMovable(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        UI.Backdrop(w, "window", "accent")
        tinsert(UISpecialFrames, "RPForgeBountyPost")
        w.title = UI.Text(w, "Offer as a bounty", 14, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.quest = UI.Text(w, "", 12, "text")
        w.quest:SetPoint("TOPLEFT", 16, -38)
        w.quest:SetPoint("RIGHT", -16, 0)
        w.quest:SetWordWrap(false)
        w.to = UI.Text(w, "", 11, "muted")
        w.to:SetPoint("TOPLEFT", 16, -58)
        local rewardLabel = UI.Text(w, "REWARD (RP COINS)", 10, "muted")
        rewardLabel:SetPoint("TOPLEFT", 16, -84)
        w.boxes = {}
        for i, part in ipairs({ { "GOLD", "ffd700" }, { "SILVER", "c7c7cf" }, { "COPPER", "eda55f" } }) do
            local label = UI.Text(w, "|cff" .. part[2] .. part[1] .. "|r", 9, "text")
            label:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -100)
            local box = UI.EditBox(w, 80, 22)
            box:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -114)
            box:SetMaxLetters(i == 1 and 5 or 2)
            box:SetNumeric(true)
            w.boxes[i] = box
        end
        local deadlineLabel = UI.Text(w, "DEADLINE  " .. UI.ColorCode("muted") .. "(with one, it's a contract)|r", 10, "muted")
        deadlineLabel:SetPoint("TOPLEFT", 16, -146)
        local choices = {}
        for _, d in ipairs(Bounties.DEADLINES) do choices[#choices + 1] = { d[1], d[2] } end
        w.deadline = UI.Segmented(w, choices, 76, function(v) w.seconds = v end)
        w.deadline:SetPoint("TOPLEFT", 16, -162)
        w.note = UI.Text(w, "The reward is set aside from your RP coins until it's paid or the bounty ends. Roleplay only: "
            .. "RP coins, never real gold.", 10, "muted")
        w.note:SetPoint("TOPLEFT", 16, -196)
        w.note:SetPoint("RIGHT", -16, 0)
        w.note:SetJustifyH("LEFT")
        w.ok = UI.Button(w, "Offer it", 100, 26, "primary")
        w.ok:SetPoint("BOTTOMRIGHT", -16, 12)
        w.ok:SetScript("OnClick", function()
            local name, why = G().Target()
            if not name then RPF.Print(why); return end
            local reward = G().ToCopper(w.boxes[1]:GetText(), w.boxes[2]:GetText(), w.boxes[3]:GetText())
            local ok, problem = Bounties.Post(w.questRef, name, reward, w.seconds or 0)
            if ok then w:Hide() else RPF.Print(problem) end
        end)
        w.cancel = UI.Button(w, "Cancel", 80, 26)
        w.cancel:SetPoint("RIGHT", w.ok, "LEFT", -8, 0)
        w.cancel:SetScript("OnClick", function() w:Hide() end)
    end
    local w = post
    w.questRef = quest
    w.quest:SetText(quest.name .. UI.ColorCode("muted") .. "  (" .. #quest.steps .. (#quest.steps == 1 and " step" or " steps") .. ")|r")
    local name = G().Target()
    w.to:SetText(name and ("To " .. name .. " (your target)") or (UI.ColorCode("bad") .. "Target the player you want to offer it to.|r"))
    for i, v in ipairs({ "0", "5", "0" }) do w.boxes[i]:SetText(v) end
    w.seconds = 0
    w.deadline:SetValue(0)
    w:Show()
    w:Raise()
    return w
end

-- Wanted -------------------------------------------------------------------------------------------------------------

Bounties.GOALS = { { "find", "Find them" }, { "defeat", "Defeat them" }, { "bring", "Bring them in" } }

local function WhoName(who)
    if type(who) == "string" then return who:match("^player:(.+)$") or who end
    local npc = RPF.NPCs and RPF.NPCs.Get(who)
    return npc and RPF.NPCs.FullName(npc) or "someone"
end

-- One blueprint of the quest: a start, then (when on the step) an action.
local function Wire(quest, name, start, startParams, step, action, actionParams)
    local B = RPF.Blueprints
    local bp = B.New(quest.name .. ": " .. name)
    bp.quest = quest.id
    local s = B.AddNode(bp, start, 40, 60)
    for k, v in pairs(startParams or {}) do s.p[k] = v end
    local check = B.AddNode(bp, "onStep", 40, 200)
    check.p.quest, check.p.step = quest.id, step
    local iff = B.AddNode(bp, "if", 260, 60)
    local act = B.AddNode(bp, action, 460, 60)
    act.p.quest = quest.id
    for k, v in pairs(actionParams or {}) do act.p[k] = v end
    B.Connect(bp, s.id, "next", iff.id, "in")
    B.Connect(bp, check.id, "out", iff.id, "cond")
    B.Connect(bp, iff.id, "yes", act.id, "in")
    return bp
end

-- Make the quest of a Wanted bounty: who (an NPC's id, or "player:Name") and the goal. Returns the quest.
function Bounties.MakeWanted(who, goal)
    local Quests, NPCs = RPF.Quests, RPF.NPCs
    local name = WhoName(who)
    local short = type(who) == "string" and name or ((NPCs.Get(who) or {}).name or name)
    local npc = type(who) == "number" and NPCs.Get(who) or nil
    local me = (RPF.PlayerName and RPF.PlayerName("player")) or UnitName("player")
    local quest = Quests.New("Wanted: " .. name:sub(1, 50))
    quest.wanted = { who = who, goal = goal }
    local lines = {}
    if npc and npc.text and npc.text ~= "" then lines[#lines + 1] = npc.text end
    local seen = npc and NPCs.SeenText(npc)
    if seen then lines[#lines + 1] = "Last seen: " .. seen .. "." end
    local home = npc and npc.place and RPF.Places and RPF.Places.Get(npc.place)
    if home then lines[#lines + 1] = "Known to be found at " .. home.name .. "." end
    if type(who) == "string" then lines[#lines + 1] = "A player character: roleplay it with them, by their leave." end
    quest.text = table.concat(lines, "\n"):sub(1, 500)
    local findWords = "Find " .. short .. (npc and npc.kind == "game" and "" or " (target them)") .. "."
    -- Every step can be reported done, for the poster to confirm (roleplay can't always be seen).
    if goal == "find" then
        quest.steps = { findWords }
        Wire(quest, "found", "meetNpc", { who = who }, 1, "completeStep")
        Wire(quest, "reported found", "reported", { quest = quest.id, step = 1 }, 1, "askProof", { text = "I found " .. short .. "." })
    elseif goal == "defeat" and npc and npc.kind == "game" then
        quest.steps = { "Find and defeat " .. short .. "." }
        Wire(quest, "defeated", "defeatNpc", { who = who }, 1, "completeStep")
        Wire(quest, "reported defeated", "reported", { quest = quest.id, step = 1 }, 1, "askProof", { text = short .. " is defeated." })
    else
        local last = goal == "defeat"
            and ("Defeat " .. short .. (type(who) == "string" and " (in a duel, or in roleplay: then report it done)." or " in roleplay, then report it done."))
            or ("Bring " .. short .. " to " .. me .. ", then report it done.")
        quest.steps = { findWords, last }
        Wire(quest, "found", "meetNpc", { who = who }, 1, "completeStep")
        Wire(quest, "reported found", "reported", { quest = quest.id, step = 1 }, 1, "askProof", { text = "I found " .. short .. "." })
        if goal == "defeat" and type(who) == "string" then
            Wire(quest, "duel", "defeatNpc", { who = who }, 2, "completeStep")
        end
        Wire(quest, goal == "defeat" and "reported defeated" or "reported brought in", "reported", { quest = quest.id, step = 2 }, 2,
            "askProof", { text = short .. (goal == "defeat" and " is defeated." or " is brought in.") })
    end
    RPF.Blueprints.Changed()
    RPF.Send("QUESTS_CHANGED")
    return quest
end

-- Post a Wanted bounty to name (the hunter). True and the record, or false and why.
function Bounties.PostWanted(who, goal, name, reward, seconds)
    if who == nil then return false, "Pick who's wanted." end
    if not name then return false, "Target the player you want to offer it to." end
    local wantedPlayer = type(who) == "string" and who:match("^player:(.+)$")
    if wantedPlayer and Same(wantedPlayer, name) then return false, "They can't hunt themselves: target someone else to offer it to." end
    if reward and tonumber(reward) and tonumber(reward) > G().Coins() then return false, "You don't have that many RP coins for the reward." end
    local quest = Bounties.MakeWanted(who, goal)
    local ok, r = Bounties.Post(quest, name, reward, seconds)
    if not ok then RPF.Quests.Remove(quest.id); return false, r end
    if wantedPlayer then
        r.wanted = wantedPlayer
        RPF.Comm.Send("BW", r.id .. SEP .. quest.name:gsub("[%c|]", " ") .. SEP .. name, "WHISPER", wantedPlayer)
    end
    return true, r
end

-- You're wanted: told out of character, and you can say no.
local wantedAsks = {}
local wantedWindow

local function ShowWantedAsk()
    local a = wantedAsks[1]
    if not a or (wantedWindow and wantedWindow:IsShown()) then return end
    if not wantedWindow then
        local w = CreateFrame("Frame", "RPForgeWantedNotice", UIParent, UI.BACKDROP_TEMPLATE)
        wantedWindow = w
        w:SetSize(380, 170)
        w:SetPoint("CENTER", 0, 140)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        w:SetMovable(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        UI.Backdrop(w, "window", "accent")
        w.title = UI.Text(w, "You're wanted (OOC)", 14, "accent")
        w.title:SetPoint("TOPLEFT", 16, -14)
        w.text = UI.Text(w, "", 12, "text")
        w.text:SetPoint("TOPLEFT", 16, -40)
        w.text:SetPoint("RIGHT", -16, 0)
        w.text:SetJustifyH("LEFT")
        w.text:SetSpacing(3)
        local function Reply(no)
            local x = table.remove(wantedAsks, 1)
            w:Hide()
            if x and no then RPF.Comm.Send("BN", x.id, "WHISPER", x.from) end
            ShowWantedAsk()
        end
        w.ok = UI.Button(w, "That's fine", 100, 26, "primary")
        w.ok:SetPoint("BOTTOMRIGHT", -16, 12)
        w.ok:SetScript("OnClick", function() Reply(false) end)
        w.no = UI.Button(w, "No, call it off", 120, 26)
        w.no:SetPoint("RIGHT", w.ok, "LEFT", -8, 0)
        w.no:SetScript("OnClick", function() Reply(true) end)
        w:Hide()
    end
    wantedWindow.text:SetText(a.from .. " put a bounty on your character: " .. UI.ColorCode("accent") .. a.name .. "|r, offered to "
        .. a.hunter .. ".\n\nIt's roleplay only. If you'd rather not, say no and it's called off.")
    wantedWindow:Show()
    wantedWindow:Raise()
end

RPF.Comm.On("BW", function(payload, sender)
    local id, name, hunter = tostring(payload):match("^([^\031]+)\031([^\031]*)\031(.*)$")
    if not id then return end
    wantedAsks[#wantedAsks + 1] = { id = id, from = sender, name = name, hunter = hunter }
    ShowWantedAsk()
end)

RPF.Comm.On("BN", function(payload, sender)
    local r = Bounties.Get(payload)
    if not r or not r.wanted or not Same(r.wanted, sender) then return end
    if Bounties.Cancel(r) then
        RPF.Print(sender .. " would rather not be wanted: \"" .. r.name .. "\" is called off, and the reward is back in your bag.")
    end
end)

-- The Wanted window: who, the goal, the reward and a deadline; offered to the player you target.
local wantedPost

function Bounties.WantedWindow(npcId)
    if not wantedPost then
        wantedPost = CreateFrame("Frame", "RPForgeWantedPost", UIParent, UI.BACKDROP_TEMPLATE)
        local w = wantedPost
        w:SetSize(380, 350)
        w:SetPoint("CENTER", 0, 100)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        w:SetMovable(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        UI.Backdrop(w, "window", "accent")
        tinsert(UISpecialFrames, "RPForgeWantedPost")
        w.heading = UI.Text(w, "Wanted bounty", 14, "accent")
        w.heading:SetPoint("TOPLEFT", 16, -14)
        local whoLabel = UI.Text(w, "WANTED", 10, "muted")
        whoLabel:SetPoint("TOPLEFT", 16, -40)
        w.whoButton = UI.MakeDropdown(UI.Button(w, "", 200, 24))
        w.whoButton:SetPoint("TOPLEFT", 16, -56)
        w.player = UI.EditBox(w, 130, 24)
        w.player:SetPoint("LEFT", w.whoButton, "RIGHT", 8, 0)
        w.player:SetMaxLetters(60)
        w.whoButton:SetScript("OnClick", function(self)
            local items = {}
            for _, n in ipairs(RPF.NPCs and RPF.NPCs.All() or {}) do
                local id = n.id
                items[#items + 1] = { RPF.NPCs.FullName(n), function() w.who = id; w.Refresh() end, checked = w.who == id }
            end
            if #items > 0 then items[#items + 1] = "-" end
            items[#items + 1] = { "A player (type their name)", function() w.who = "player"; w.Refresh() end, checked = w.who == "player" }
            UI.ShowMenu(self, items)
        end)
        local goalLabel = UI.Text(w, "WHAT FOR", 10, "muted")
        goalLabel:SetPoint("TOPLEFT", 16, -90)
        local goals = {}
        for _, g in ipairs(Bounties.GOALS) do goals[#goals + 1] = { g[1], g[2] } end
        w.goal = UI.Segmented(w, goals, 110, function(v) w.goalKey = v end)
        w.goal:SetPoint("TOPLEFT", 16, -106)
        local rewardLabel = UI.Text(w, "REWARD (RP COINS)", 10, "muted")
        rewardLabel:SetPoint("TOPLEFT", 16, -140)
        w.boxes = {}
        for i, part in ipairs({ { "GOLD", "ffd700" }, { "SILVER", "c7c7cf" }, { "COPPER", "eda55f" } }) do
            local label = UI.Text(w, "|cff" .. part[2] .. part[1] .. "|r", 9, "text")
            label:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -156)
            local box = UI.EditBox(w, 80, 22)
            box:SetPoint("TOPLEFT", 16 + (i - 1) * 90, -170)
            box:SetMaxLetters(i == 1 and 5 or 2)
            box:SetNumeric(true)
            w.boxes[i] = box
        end
        local deadlineLabel = UI.Text(w, "DEADLINE  " .. UI.ColorCode("muted") .. "(with one, it's a contract)|r", 10, "muted")
        deadlineLabel:SetPoint("TOPLEFT", 16, -202)
        local choices = {}
        for _, d in ipairs(Bounties.DEADLINES) do choices[#choices + 1] = { d[1], d[2] } end
        w.deadline = UI.Segmented(w, choices, 80, function(v) w.seconds = v end)
        w.deadline:SetPoint("TOPLEFT", 16, -218)
        w.to = UI.Text(w, "", 11, "muted")
        w.to:SetPoint("TOPLEFT", 16, -254)
        w.to:SetPoint("RIGHT", -16, 0)
        w.to:SetJustifyH("LEFT")
        w.note = UI.Text(w, "Its quest is made for you (Forge > Quest maker). A player who's wanted is told, and can say no. "
            .. "Roleplay only: RP coins, never real gold.", 10, "muted")
        w.note:SetPoint("TOPLEFT", 16, -274)
        w.note:SetPoint("RIGHT", -16, 0)
        w.note:SetJustifyH("LEFT")
        w.ok = UI.Button(w, "Offer it", 100, 26, "primary")
        w.ok:SetPoint("BOTTOMRIGHT", -16, 12)
        w.ok:SetScript("OnClick", function()
            local who = w.who
            if who == "player" then
                local typed = strtrim(w.player:GetText() or "")
                who = typed ~= "" and ("player:" .. typed) or nil
                if not who then RPF.Print("type the name of the player who's wanted."); return end
            end
            local name, why = G().Target()
            if not name then RPF.Print(why); return end
            local reward = G().ToCopper(w.boxes[1]:GetText(), w.boxes[2]:GetText(), w.boxes[3]:GetText())
            local ok, problem = Bounties.PostWanted(who, w.goalKey or "find", name, reward, w.seconds or 0)
            if ok then w:Hide() else RPF.Print(problem) end
        end)
        w.cancel = UI.Button(w, "Cancel", 80, 26)
        w.cancel:SetPoint("RIGHT", w.ok, "LEFT", -8, 0)
        w.cancel:SetScript("OnClick", function() w:Hide() end)
        function w.Refresh()
            w.player:SetShown(w.who == "player")
            w.whoButton.label:SetText(w.who == "player" and "A player" or (w.who and RPF.NPCs.WhoText(w.who)) or "(pick)")
            local name = G().Target()
            w.to:SetText(name and ("To " .. name .. " (your target)") or (UI.ColorCode("bad") .. "Target the player you want to offer it to.|r"))
        end
    end
    local w = wantedPost
    local first = RPF.NPCs and RPF.NPCs.All()[1]
    w.who = npcId or (first and first.id) or "player"
    w.player:SetText("")
    w.goalKey = "find"
    w.goal:SetValue("find")
    for i, v in ipairs({ "0", "5", "0" }) do w.boxes[i]:SetText(v) end
    w.seconds = 0
    w.deadline:SetValue(0)
    w.Refresh()
    w:Show()
    w:Raise()
    return w
end

RPF.OnEvent("PLAYER_TARGET_CHANGED", function()
    if wantedPost and wantedPost:IsShown() then wantedPost.Refresh() end
    if post and post:IsShown() and post.questRef then
        local name = G().Target()
        post.to:SetText(name and ("To " .. name .. " (your target)") or (UI.ColorCode("bad") .. "Target the player you want to offer it to.|r"))
    end
end)

-- Character > Bounties ----------------------------------------------------------------------------------------------------

local page
local view = "posted"
local selected -- a posted bounty's id, or a taken quest's id

local function List() return view == "posted" and Bounties.Posted() or Taken() end
local function Selected()
    if not selected then return nil end
    if view == "posted" then return Bounties.Get(selected) end
    return RPF.Quests.Get(selected)
end

local ROWS = 11

local function Render()
    if not page then return end
    page.view:SetValue(view)
    local list = List()
    for i, row in ipairs(page.rows) do
        local x = list[i]
        row:SetShown(x ~= nil)
        if x then
            row.key = x.id
            if view == "posted" then
                local over = ENDED[x.state]
                row.name:SetText((over and UI.ColorCode("muted") or "") .. x.name .. (over and "|r" or ""))
                row.sub:SetText(x.to .. "  -  " .. Bounties.StateText(x))
            else
                local b = x.bounty
                row.name:SetText(((b.ended) and UI.ColorCode("muted") or "") .. x.name .. (b.ended and "|r" or ""))
                row.sub:SetText("From " .. b.from .. "  -  " .. RPF.Quests.StateText(x))
            end
            UI.Backdrop(row, x.id == selected and "selected" or "panel", x.id == selected and "accent" or "border")
        end
    end
    page.empty:SetShown(#list == 0)
    page.empty:SetText(view == "posted"
        and "No bounties yet.\n\nClick + Wanted to put a bounty on someone, or in Forge > Quest maker pick a quest, target someone and click Offer as a bounty: set a "
            .. "reward in RP coins, and a deadline for a contract. You see how they're doing here, and the reward is "
            .. "offered to them when they complete it."
        or "No bounties taken.\n\nWhen someone offers you one, you see the reward and any deadline before you take it on.")
    local e = page.detail
    local x = Selected()
    e:SetShown(x ~= nil)
    if not x then return end
    e.title:SetText(x.name)
    if view == "posted" then
        e.line:SetText("Offered to " .. x.to .. "  -  " .. Bounties.StateText(x))
        e.info:SetText("Reward: " .. ((x.reward or 0) > 0 and CoinsText(x.reward) or "none")
            .. ((x.held or 0) > 0 and ("  " .. UI.ColorCode("muted") .. "(set aside)|r") or "")
            .. "\nDeadline: " .. ((x.seconds or 0) > 0 and (Bounties.Duration(x.seconds) .. (x.deadline and ("  -  " .. DueText(x.deadline)) or "")) or "none")
            .. "\nOffered " .. date("%d %b, %H:%M", x.at))
        e.pay:SetShown(x.state == "done")
        e.cancel:SetShown(x.state == "offered" or x.state == "taken")
        e.forget:SetShown(ENDED[x.state] or false)
        e.log:Hide()
    else
        local b = x.bounty
        e.line:SetText("From " .. b.from .. "  -  " .. RPF.Quests.StateText(x))
        e.info:SetText(Bounties.TakenText(x) .. "\n\n" .. RPF.Quests.StepsText(x))
        e.pay:Hide()
        e.cancel:Hide()
        e.forget:Hide()
        e.log:Show()
    end
end

UI.RegisterPage({
    key = "bounties",
    title = "Bounties",
    section = "Character",
    sectionOrder = 2,
    order = 26,
    build = function(frame)
        page = frame
        local heading = UI.Text(frame, "Bounties", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        page.view = UI.Segmented(frame, { { "posted", "Offered" }, { "taken", "Taken" } }, 130, function(key)
            view = key
            local first = List()[1]
            selected = first and first.id
            Render()
        end)
        page.view:SetPoint("TOPLEFT", 28, -54)
        local wanted = UI.Button(frame, "+ Wanted", 90, 24, "primary")
        wanted:SetPoint("TOPLEFT", 140, -24)
        wanted:SetScript("OnClick", function() Bounties.WantedWindow() end)
        UI.Tooltip(wanted, "Wanted bounty", "Put a bounty on someone: an NPC from World > NPCs, or a player. Offered to the "
            .. "player you target, with a reward in RP coins.")
        page.rows = {}
        for i = 1, ROWS do
            local row = CreateFrame("Button", nil, frame, UI.BACKDROP_TEMPLATE)
            row:SetSize(272, 40)
            row:SetPoint("TOPLEFT", 28, -84 - (i - 1) * 44)
            UI.Backdrop(row, "panel", "border")
            row.name = UI.Text(row, "", 12, "text")
            row.name:SetPoint("TOPLEFT", 10, -6)
            row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetWordWrap(false)
            row.sub = UI.Text(row, "", 10, "muted")
            row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
            row.sub:SetPoint("RIGHT", -8, 0)
            row.sub:SetWordWrap(false)
            row:SetScript("OnClick", function(self) selected = self.key; Render() end)
            page.rows[i] = row
        end
        page.empty = UI.Text(frame, "", 11, "muted")
        page.empty:SetPoint("TOPLEFT", 28, -90)
        page.empty:SetWidth(272)

        local e = CreateFrame("Frame", nil, frame)
        e:SetPoint("TOPLEFT", 324, -64)
        e:SetPoint("BOTTOMRIGHT", -28, 16)
        page.detail = e
        e.title = UI.Text(e, "", 18, "accent")
        e.title:SetPoint("TOPLEFT", 0, 0)
        e.title:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.title:SetJustifyH("LEFT")
        e.line = UI.Text(e, "", 11, "muted")
        e.line:SetPoint("TOPLEFT", 0, -28)
        e.info = UI.Text(e, "", 12, "text")
        e.info:SetPoint("TOPLEFT", 0, -56)
        e.info:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.info:SetJustifyH("LEFT")
        e.info:SetSpacing(5)
        e.pay = UI.Button(e, "Offer the reward", 150, 28, "primary")
        e.pay:SetPoint("BOTTOMLEFT", 0, 30)
        e.pay:SetScript("OnClick", function() local x = Selected(); if x then Bounties.Pay(x) end end)
        e.cancel = UI.Button(e, "Call it off", 110, 28)
        e.cancel:SetPoint("BOTTOMLEFT", 0, 30)
        e.cancel:SetScript("OnClick", function(self)
            local x = Selected()
            if not x then return end
            UI.ShowMenu(self, { { "Call off this bounty (the reward comes back)", function() Bounties.Cancel(x) end }, { "Keep it", nil } })
        end)
        e.forget = UI.Button(e, "Remove", 90, 28)
        e.forget:SetPoint("BOTTOMRIGHT", 0, 30)
        e.forget:SetScript("OnClick", function()
            local x = Selected()
            if x and Bounties.Forget(x) then selected = nil; local first = List()[1]; selected = first and first.id; Render() end
        end)
        e.log = UI.Button(e, "Open the quest log", 160, 28, "primary")
        e.log:SetPoint("BOTTOMLEFT", 0, 30)
        e.log:SetScript("OnClick", function() UI.OpenWindow("quests") end)
        local safe = UI.Text(e, "Roleplay only: rewards are RP coins, offered through RP Forge giving. Never real gold or items.", 10, "muted")
        safe:SetPoint("BOTTOMLEFT", 0, 0)
        safe:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        safe:SetJustifyH("LEFT")
        e:Hide()
    end,
    onShow = function()
        if not Selected() then
            local first = List()[1]
            selected = first and first.id
        end
        Render()
    end,
})

RPF.Listen("BOUNTIES_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.Listen("QUESTS_CHANGED", function() if page and page:IsVisible() then Render() end end)
RPF.AddCommand("bounties", "Bounties you offered and took (Character > Bounties)", function() UI.OpenWindow("bounties") end)
