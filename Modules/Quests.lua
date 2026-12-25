-- RP Forge: quests (0.9 Packs & Quests, part 2).
--
-- A quest has a name, a few words and steps. What happens at each step is built from blueprints that belong to
-- the quest: they start with Quest started, Step reached or Quest completed, and do things with the quest nodes
-- (Complete this step, Complete the quest, Fail the quest, Give a reward) and every other node. A quest's
-- blueprints only listen while you're on it. Give a quest to the player you target: they get a copy of it (with
-- the items and effects its blueprints use) and keep it. Quests travel in packs too.
--
-- RPF.db.quests   = { { id, uid, name, text, steps = { "words", ... }, by, from, pack } }
-- RPF.char.quests = { [quest uid] = { state = "active" | "done" | "failed" | "left", step, at, ended,
--                                     proof = { step, text, at } (waiting for the giver to confirm) } }
-- A quest's blueprints are RPF.db.blueprints with bp.quest = the quest's id.
local _, RPF = ...
local UI = RPF.UI

local Quests = {}
RPF.Quests = Quests

local MAX_STEPS = 6
Quests.MAX_STEPS = MAX_STEPS

local function Changed() RPF.Send("QUESTS_CHANGED") end
local function Me() return (RPF.PlayerName and RPF.PlayerName("player")) or UnitName("player") end
local function B() return RPF.Blueprints end

local function Notice(text)
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, { r = 1, g = 0.82, b = 0.45 })
    end
    RPF.Print(text)
end

-- The quests -------------------------------------------------------------------------------------------------------

function Quests.All()
    RPF.db.quests = RPF.db.quests or {}
    return RPF.db.quests
end

function Quests.Get(id)
    if id == nil then return nil end
    for _, q in ipairs(Quests.All()) do if q.id == id then return q end end
    return nil
end

function Quests.ByUid(uid)
    if uid == nil then return nil end
    for _, q in ipairs(Quests.All()) do if q.uid == uid then return q end end
    return nil
end

function Quests.IdOf(uid)
    local q = Quests.ByUid(uid)
    return q and q.id
end

-- The ones you made (not given to you, not from a pack).
function Quests.Mine()
    local list = {}
    for _, q in ipairs(Quests.All()) do if not q.from and not q.pack then list[#list + 1] = q end end
    return list
end

function Quests.New(name)
    local n = 1
    for _, q in ipairs(Quests.All()) do n = math.max(n, (q.id or 0) + 1) end
    local quest = { id = n, uid = "RPQ-" .. tostring(Me()) .. "-" .. time() .. "-" .. n, name = name or "A new quest",
        text = "", steps = { "" } }
    table.insert(Quests.All(), quest)
    Changed()
    return quest
end

-- The blueprints that belong to a quest.
function Quests.Blueprints(id)
    local list = {}
    for _, bp in ipairs(B().All()) do if bp.quest == id then list[#list + 1] = bp end end
    return list
end

local function RemoveBlueprints(id)
    local all = B().All()
    for i = #all, 1, -1 do if all[i].quest == id then table.remove(all, i) end end
    B().Changed()
end

function Quests.Remove(id)
    local all = Quests.All()
    for i, q in ipairs(all) do
        if q.id == id then
            RemoveBlueprints(id)
            if RPF.char and RPF.char.quests then RPF.char.quests[q.uid] = nil end
            table.remove(all, i)
            Changed()
            return
        end
    end
end

-- A new blueprint for a quest, with its start ready: "start", "done", or a step number.
function Quests.NewBlueprint(quest, when)
    local bp = B().New(quest.name .. (when == "start" and ": when it starts" or when == "done" and ": when it's completed"
        or (": step " .. tostring(when))))
    bp.quest = quest.id
    local start = B().AddNode(bp, when == "start" and "questStarted" or when == "done" and "questDone" or "stepReached", 40, 60)
    if start and type(when) == "number" then start.p.step = when end
    Changed()
    return bp
end

-- Steps: words for each, up to MAX_STEPS.
function Quests.AddStep(quest)
    if #quest.steps >= MAX_STEPS then return false end
    quest.steps[#quest.steps + 1] = ""
    Changed()
    return true
end

function Quests.RemoveStep(quest, i)
    if #quest.steps <= 1 then return false end
    table.remove(quest.steps, i)
    Changed()
    return true
end

-- Progress (this character's) ------------------------------------------------------------------------------------

local function Log()
    RPF.char.quests = RPF.char.quests or {}
    return RPF.char.quests
end

function Quests.Progress(quest) return quest and Log()[quest.uid] end

function Quests.Active(id)
    local q = Quests.Get(id)
    local pr = q and Log()[q.uid]
    return pr ~= nil and pr.state == "active"
end

-- On the quest, at this step (0: any step)?
function Quests.OnStep(id, step)
    local q = Quests.Get(id)
    local pr = q and Log()[q.uid]
    return pr ~= nil and pr.state == "active" and (step == 0 or pr.step == step)
end

-- The quest's blueprints for what just happened (not too deep: quests that start each other stop somewhere).
local depth = 0
local function FireQuest(kind, quest, step)
    if depth >= 10 or not B() then return end
    depth = depth + 1
    RPF.SafeCall("quest", B().Fire, kind, { quest = quest.id, step = step })
    depth = depth - 1
end

local function StepText(quest, step)
    local words = quest.steps[step]
    return (words and words ~= "") and words or ("step " .. step)
end
Quests.StepText = StepText

local function Road(how, quest, text)
    if RPF.Road then RPF.Road.Record("quest", { how = how, title = quest.name, rp = true, text = text }) end
end

-- Take it on (or start it over) from step 1.
function Quests.Start(id)
    local q = Quests.Get(id)
    if not q then return false end
    local pr = Log()[q.uid]
    if pr and pr.state == "active" then return false end
    pr = { state = "active", step = 1, at = time() }
    Log()[q.uid] = pr
    Road("took", q)
    Notice("Quest started: " .. q.name .. "  -  " .. StepText(q, 1))
    Changed()
    RPF.Send("QUEST_PROGRESS", q)
    FireQuest("questStarted", q)
    if pr.state == "active" and pr.step == 1 and Log()[q.uid] == pr then FireQuest("stepReached", q, 1) end
    return true
end

function Quests.Complete(id)
    local q = Quests.Get(id)
    if not Quests.Active(id) then return false end
    local pr = Log()[q.uid]
    pr.state, pr.ended = "done", time()
    Road("done", q)
    Notice("Quest completed: " .. q.name)
    Changed()
    RPF.Send("QUEST_PROGRESS", q)
    FireQuest("questDone", q)
    return true
end

-- On to the next step; after the last one, it's completed.
function Quests.CompleteStep(id)
    local q = Quests.Get(id)
    if not Quests.Active(id) then return false end
    local pr = Log()[q.uid]
    if pr.step >= #q.steps then return Quests.Complete(id) end
    pr.step = pr.step + 1
    Notice(q.name .. ": " .. StepText(q, pr.step))
    Changed()
    RPF.Send("QUEST_PROGRESS", q)
    FireQuest("stepReached", q, pr.step)
    return true
end

function Quests.Fail(id)
    local q = Quests.Get(id)
    if not Quests.Active(id) then return false end
    local pr = Log()[q.uid]
    pr.state, pr.ended = "failed", time()
    Road("left", q, "Failed at a task: " .. q.name .. ".")
    Notice("Quest failed: " .. q.name)
    Changed()
    RPF.Send("QUEST_PROGRESS", q)
    return true
end

function Quests.GiveUp(id)
    local q = Quests.Get(id)
    if not Quests.Active(id) then return false end
    local pr = Log()[q.uid]
    pr.state, pr.ended = "left", time()
    Road("left", q)
    Changed()
    RPF.Send("QUEST_PROGRESS", q)
    return true
end

-- Fail it with a reason ("The deadline passed.").
function Quests.FailWith(id, why)
    local q = Quests.Get(id)
    if Quests.Fail(id) and why then RPF.Print(q.name .. ": " .. why) end
end

-- Off the log (it can be started again from Forge > Quest maker).
function Quests.Clear(id)
    local q = Quests.Get(id)
    if q then Log()[q.uid] = nil; Changed() end
end

-- "Step 2 of 4", "Completed", "Failed", "Given up" or "Not started".
function Quests.StateText(quest)
    local pr = Quests.Progress(quest)
    if not pr then return "Not started" end
    if pr.state == "active" then return "Step " .. pr.step .. " of " .. #quest.steps end
    if pr.state == "done" then return "Completed" end
    if pr.state == "failed" then return "Failed" end
    return "Given up"
end

-- Sharing ------------------------------------------------------------------------------------------------------------
-- A quest goes as data: its words and steps, and its blueprints with the items, effects and NPCs they use. Places stay
-- behind (but "any Tavern" goes), unless place(value) says what they become (in a pack).

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

function Quests.Pack(quest, place)
    local o = { items = {}, effects = {}, npcs = {}, place = place }
    local bps = {}
    for _, bp in ipairs(Quests.Blueprints(quest.id)) do bps[#bps + 1] = B().Serialize(bp, o) end
    return { uid = quest.uid, name = quest.name, text = quest.text, steps = Copy(quest.steps), by = quest.by or Me(),
        blueprints = bps, items = o.items, effects = o.effects, npcs = o.npcs }
end

local function Valid(data)
    return type(data) == "table" and type(data.uid) == "string" and type(data.name) == "string"
end

-- The quest itself (before its blueprints): new, or the one with its uid. Your own quests stay as they are.
function Quests.Shell(data, from)
    if not Valid(data) then return nil end
    local quest = Quests.ByUid(data.uid)
    if quest and not quest.from and not quest.pack then return quest, true end
    if not quest then
        local n = 1
        for _, q in ipairs(Quests.All()) do n = math.max(n, (q.id or 0) + 1) end
        quest = { id = n, uid = data.uid:sub(1, 80) }
        table.insert(Quests.All(), quest)
    end
    quest.name = data.name:sub(1, 60)
    quest.text = tostring(data.text or ""):sub(1, 500)
    quest.steps = {}
    for i, words in ipairs(type(data.steps) == "table" and data.steps or {}) do
        if i <= MAX_STEPS then quest.steps[i] = tostring(words):sub(1, 200) end
    end
    if #quest.steps == 0 then quest.steps[1] = "" end
    quest.by, quest.from = tostring(data.by or from or "someone"):sub(1, 60), from or "someone"
    return quest
end

-- Add a quest someone shared (replacing what they sent of it before). o.place(value): what its places become;
-- o.pack: the pack it came in. Returns the quest.
function Quests.Receive(data, from, o)
    o = o or {}
    local quest, mine = Quests.Shell(data, from)
    if not quest or mine then return quest end
    quest.pack = o.pack
    local byUid = {}
    for _, design in ipairs(type(data.items) == "table" and data.items or {}) do
        local item = RPF.Giving.Receive(design, from)
        if item then byUid[item.uid] = item.id end
    end
    for _, item in ipairs(RPF.Items.All()) do if item.uid then byUid[item.uid] = byUid[item.uid] or item.id end end
    local npcByUid = {}
    for _, design in ipairs(type(data.npcs) == "table" and data.npcs or {}) do
        local id = RPF.NPCs and RPF.NPCs.Receive(design, from, { pack = o.pack })
        if id then npcByUid[design.uid] = id end
    end
    local effects = {}
    for name, spec in pairs(type(data.effects) == "table" and data.effects or {}) do
        if type(name) == "string" and type(spec) == "table" then effects[name] = spec end
    end
    RemoveBlueprints(quest.id)
    for _, sent in ipairs(type(data.blueprints) == "table" and data.blueprints or {}) do
        local bp = B().Deserialize(sent, { item = function(uid) return byUid[uid] end, place = o.place,
            npc = function(uid) return npcByUid[uid] end })
        if bp then
            bp.quest, bp.from, bp.pack, bp.effects = quest.id, from, o.pack, next(effects) and effects or nil
        end
    end
    B().Changed()
    Changed()
    return quest
end

-- Giving a quest: "QO" (long) the quest; "QR" their answer (1 or 0, then its name).
local function Safe(encoded)
    return (encoded:gsub("[%c|]", function(c) return string.format("~%02x", c:byte()) end))
end

function Quests.Give(quest, name)
    if not name then return false, "Target the player you want to give it to." end
    local send = RPF.Comm.SendLong or RPF.Comm.Send
    if not send("QO", Safe(RPF.Giving.Encode(Quests.Pack(quest))), "WHISPER", name) then
        return false, "It's too big to send: put it in a pack and share the code instead."
    end
    RPF.Print("you offered the quest \"" .. quest.name .. "\" to " .. name .. ".")
    return true
end

local offers = {} -- { from, data }
function Quests.Offers() return offers end

RPF.Comm.On("QO", function(payload, sender)
    local data = RPF.Giving.Decode(payload)
    if not Valid(data) then return end
    offers[#offers + 1] = { from = sender, data = data }
    Quests.ShowOffer()
end)

RPF.Comm.On("QR", function(payload, sender)
    local yes, name = tostring(payload):match("^([01])(.*)$")
    if not yes then return end
    RPF.Print(sender .. (yes == "1" and " took on your quest \"" or " turned down your quest \"") .. name .. "\".")
end)

-- Reporting a step done, and asking the giver to confirm it --------------------------------------------------------------
-- "QP" asks: quest uid, step, words, the quest's name. "QK" answers: quest uid, step, 1 or 0.

-- Who confirms a quest's steps: who offered the bounty (while it runs), or who gave you the quest. Nil: your own.
function Quests.Giver(quest)
    if quest.bounty and not quest.bounty.ended then return quest.bounty.from end
    if quest.from and not quest.pack then return quest.from end
    return nil
end

-- A blueprint of the quest starts with Reported done at the step you're on: the quest log shows the button.
function Quests.CanReport(quest)
    local pr = Quests.Progress(quest)
    if not pr or pr.state ~= "active" then return false end
    for _, bp in ipairs(Quests.Blueprints(quest.id)) do
        if bp.on then
            for _, node in pairs(bp.nodes) do
                if node.type == "reported" and ((node.p.step or 0) == 0 or node.p.step == pr.step) then return true end
            end
        end
    end
    return false
end

function Quests.Report(id)
    local q = Quests.Get(id)
    if not q or not Quests.Active(id) then return false end
    FireQuest("reported", q, Log()[q.uid].step)
    return true
end

local function Plain(text) return (tostring(text or ""):gsub("[%c|]", " ")) end

-- Ask the giver to confirm the step you're on (on your own quest, it's done right away).
function Quests.AskProof(id, text)
    local q = Quests.Get(id)
    if not q or not Quests.Active(id) then return false end
    local pr = Log()[q.uid]
    local giver = Quests.Giver(q)
    if not giver then return Quests.CompleteStep(id) end
    text = Plain(text ~= "" and text or "It's done."):sub(1, 120)
    RPF.Comm.Send("QP", q.uid .. "\031" .. pr.step .. "\031" .. text .. "\031" .. Plain(q.name):sub(1, 60), "WHISPER", giver)
    pr.proof = { step = pr.step, text = text, at = time() }
    RPF.Print("you asked " .. giver .. " to confirm: \"" .. text .. "\"")
    Changed()
    return true
end

RPF.Comm.On("QK", function(payload, sender)
    local uid, step, yes = tostring(payload):match("^([^\031]+)\031(%d+)\031([01])$")
    local q = uid and Quests.ByUid(uid)
    if not q or not Quests.Active(q.id) then return end
    local giver = Quests.Giver(q)
    local pr = Log()[q.uid]
    if not giver or not RPF.NPCs or not RPF.NPCs.Same(giver, sender) or not pr.proof or pr.step ~= tonumber(step) then return end
    pr.proof = nil
    if yes == "1" then
        RPF.Print(sender .. " confirmed it.")
        Quests.CompleteStep(q.id)
    else
        RPF.Print(sender .. " says not yet: \"" .. q.name .. "\" stays at " .. StepText(q, pr.step) .. ".")
        Changed()
    end
end)

-- On the giver's side: someone asks you to confirm a step of a quest you made, or of a bounty you offered.
local asks = {} -- { from, uid, step, text, name }
local askWindow

local function Asked(uid, from)
    local q = Quests.ByUid(uid)
    if q and not q.from and not q.pack then return true end
    for _, r in ipairs(RPF.Bounties and RPF.Bounties.Posted() or {}) do
        if r.quest == uid and RPF.NPCs and RPF.NPCs.Same(r.to, from) then return true end
    end
    return false
end

local function ShowAsk()
    local a = asks[1]
    if not a or (askWindow and askWindow:IsShown()) then return end
    if not askWindow then
        local w = CreateFrame("Frame", "RPForgeQuestConfirm", UIParent, UI.BACKDROP_TEMPLATE)
        askWindow = w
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
        w.who = UI.Text(w, "", 11, "muted")
        w.who:SetPoint("TOPLEFT", 16, -14)
        w.title = UI.Text(w, "", 14, "accent")
        w.title:SetPoint("TOPLEFT", 16, -32)
        w.title:SetPoint("RIGHT", -16, 0)
        w.title:SetWordWrap(false)
        w.text = UI.Text(w, "", 12, "text")
        w.text:SetPoint("TOPLEFT", 16, -56)
        w.text:SetPoint("RIGHT", -16, 0)
        w.text:SetJustifyH("LEFT")
        w.text:SetSpacing(3)
        local function Reply(yes)
            local x = table.remove(asks, 1)
            w:Hide()
            if x then RPF.Comm.Send("QK", x.uid .. "\031" .. x.step .. "\031" .. (yes and "1" or "0"), "WHISPER", x.from) end
            ShowAsk()
        end
        w.yes = UI.Button(w, "Confirm", 100, 26, "primary")
        w.yes:SetPoint("BOTTOMRIGHT", -16, 12)
        w.yes:SetScript("OnClick", function() Reply(true) end)
        w.no = UI.Button(w, "Not yet", 90, 26)
        w.no:SetPoint("RIGHT", w.yes, "LEFT", -8, 0)
        w.no:SetScript("OnClick", function() Reply(false) end)
        w:Hide()
    end
    local w = askWindow
    local q = Quests.ByUid(a.uid)
    w.who:SetText(a.from .. " asks you to confirm")
    w.title:SetText(a.name)
    w.text:SetText("\"" .. a.text .. "\"\n\n" .. UI.ColorCode("muted") .. "Step " .. a.step
        .. ((q and q.steps[a.step] and q.steps[a.step] ~= "") and (": " .. q.steps[a.step]) or "") .. "|r")
    w:Show()
    w:Raise()
end

RPF.Comm.On("QP", function(payload, sender)
    local uid, step, text, name = tostring(payload):match("^([^\031]+)\031(%d+)\031([^\031]*)\031(.*)$")
    if not uid or not Asked(uid, sender) then return end
    for _, a in ipairs(asks) do if a.uid == uid and a.from == sender then return end end
    asks[#asks + 1] = { from = sender, uid = uid, step = tonumber(step), text = text, name = name }
    ShowAsk()
end)

local offerWindow

local function Answer(take)
    local offer = table.remove(offers, 1)
    offerWindow:Hide()
    if offer then
        local quest
        if take then
            quest = Quests.Receive(offer.data, offer.from)
            if quest then
                if RPF.char.quests then RPF.char.quests[quest.uid] = nil end
                -- A bounty stays linked to who offered it (set before starting, so they hear of it).
                quest.bounty = offer.bounty and RPF.Bounties and RPF.Bounties.Taken(offer, quest) or nil
                Quests.Start(quest.id)
            end
        end
        if offer.bounty and RPF.Bounties then
            RPF.Bounties.Answer(offer, take)
        else
            RPF.Comm.Send("QR", (take and "1" or "0") .. offer.data.name:sub(1, 60), "WHISPER", offer.from)
        end
    end
    Quests.ShowOffer()
end

function Quests.ShowOffer()
    local offer = offers[1]
    if not offer or (offerWindow and offerWindow:IsShown()) then return offerWindow end
    if not offerWindow then
        local w = CreateFrame("Frame", "RPForgeQuestOffer", UIParent, UI.BACKDROP_TEMPLATE)
        offerWindow = w
        w:SetSize(400, 280)
        w:SetPoint("CENTER", 0, 80)
        w:SetFrameStrata("DIALOG")
        w:SetToplevel(true)
        w:EnableMouse(true)
        w:SetMovable(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        UI.Backdrop(w, "window", "accent")
        w.who = UI.Text(w, "", 11, "muted")
        w.who:SetPoint("TOPLEFT", 16, -14)
        w.title = UI.Text(w, "", 15, "accent")
        w.title:SetPoint("TOPLEFT", 16, -32)
        w.title:SetPoint("RIGHT", -16, 0)
        w.title:SetWordWrap(false)
        w.text = UI.Text(w, "", 11, "text")
        w.text:SetPoint("TOPLEFT", 16, -58)
        w.text:SetPoint("RIGHT", -16, 0)
        w.text:SetJustifyH("LEFT")
        w.text:SetSpacing(3)
        w.safe = UI.Text(w, "You get your own copy of the quest, to keep. It only does what RP Forge offers, to your own "
            .. "character. Roleplay only: no game items or gold.", 10, "muted")
        w.safe:SetPoint("BOTTOMLEFT", 16, 46)
        w.safe:SetPoint("RIGHT", -16, 0)
        w.safe:SetJustifyH("LEFT")
        w.take = UI.Button(w, "Take it on", 110, 26, "primary")
        w.take:SetPoint("BOTTOMRIGHT", -16, 12)
        w.take:SetScript("OnClick", function() Answer(true) end)
        w.no = UI.Button(w, "No thanks", 100, 26)
        w.no:SetPoint("RIGHT", w.take, "LEFT", -8, 0)
        w.no:SetScript("OnClick", function() Answer(false) end)
        w:Hide()
    end
    local w, data = offerWindow, offer.data
    w.who:SetText(offer.from .. (offer.bounty and " offers you a bounty" or " offers you a quest"))
    w.title:SetText(data.name)
    local steps = type(data.steps) == "table" and #data.steps or 1
    local first = type(data.steps) == "table" and data.steps[1]
    local terms = offer.bounty and RPF.Bounties and RPF.Bounties.TermsText(offer.bounty, offer.from)
    w.text:SetText(tostring(data.text or "") .. "\n\n" .. UI.ColorCode("muted") .. steps .. (steps == 1 and " step" or " steps")
        .. ((first and first ~= "") and (". First: " .. tostring(first)) or "") .. "|r" .. (terms and ("\n\n" .. terms) or ""))
    w:Show()
    w:Raise()
    return w
end

-- Pages ---------------------------------------------------------------------------------------------------------------

local ROWS = 11

local function Row(frame, i, onClick)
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
    row:SetScript("OnClick", onClick)
    return row
end

local function GiveToTarget(quest)
    if not quest then return end
    local name, why = RPF.Giving.Target()
    if not name then RPF.Print(why); return end
    local ok, problem = Quests.Give(quest, name)
    if not ok then RPF.Print(problem) end
end

-- Forge > Quest maker: making them ------------------------------------------------------------------------------------------

local maker
local makerSelected

local function MakerSelected() return makerSelected and Quests.Get(makerSelected) end

local RenderMaker

local function BlueprintMenu(owner, quest)
    local items = { { "When it starts", function() RPF.BlueprintEditor.Open(Quests.NewBlueprint(quest, "start").id) end } }
    for i = 1, #quest.steps do
        items[#items + 1] = { "At step " .. i .. ((quest.steps[i] ~= "") and (": " .. quest.steps[i]) or ""),
            function() RPF.BlueprintEditor.Open(Quests.NewBlueprint(quest, i).id) end }
    end
    items[#items + 1] = { "When it's completed", function() RPF.BlueprintEditor.Open(Quests.NewBlueprint(quest, "done").id) end }
    UI.ShowMenu(owner, items)
end

RenderMaker = function()
    if not maker then return end
    local list = Quests.Mine()
    for i, row in ipairs(maker.rows) do
        local q = list[i]
        row:SetShown(q ~= nil)
        if q then
            row.id = q.id
            row.name:SetText(q.name)
            local n = #Quests.Blueprints(q.id)
            row.sub:SetText(#q.steps .. (#q.steps == 1 and " step" or " steps") .. "  -  " .. n .. (n == 1 and " blueprint" or " blueprints"))
            UI.Backdrop(row, q.id == makerSelected and "selected" or "panel", q.id == makerSelected and "accent" or "border")
        end
    end
    maker.empty:SetShown(#list == 0)
    local e = maker.editor
    local quest = MakerSelected()
    if quest and (quest.from or quest.pack) then quest = nil end
    e:SetShown(quest ~= nil)
    if not quest then return end
    if not e.name.box:HasFocus() then e.name:SetValue(quest.name) end
    if not (e.words.edit and e.words.edit:HasFocus()) then e.words:SetValue(quest.text or "") end
    local y
    for i, step in ipairs(e.steps) do
        local shown = quest.steps[i] ~= nil
        step:SetShown(shown)
        if shown then
            if not step.box:HasFocus() then step.box:SetText(quest.steps[i]) end
            step.remove:SetShown(#quest.steps > 1)
            y = -132 - (i - 1) * 26
        end
    end
    e.addStep:ClearAllPoints()
    e.addStep:SetPoint("TOPLEFT", 0, y - 28)
    e.addStep:SetShown(#quest.steps < MAX_STEPS)
    local bps = Quests.Blueprints(quest.id)
    for i, row in ipairs(e.bps) do
        local bp = bps[i]
        row:SetShown(bp ~= nil)
        if bp then
            row.id = bp.id
            local count, starts = RPF.BlueprintEditor.Summary(bp)
            row.label:SetText(bp.name .. "  " .. UI.ColorCode("muted") .. count .. " nodes" .. (starts[1] and ("  -  " .. starts[1]) or "") .. "|r")
        end
    end
    e.noBps:SetShown(#bps == 0)
    e.moreBps:SetShown(#bps > #e.bps)
    e.moreBps.label:SetText((#bps - #e.bps) .. " more")
end

UI.RegisterPage({
    key = "questmaker",
    title = "Quest maker",
    section = "Forge",
    sectionOrder = 5,
    order = 35,
    build = function(frame)
        maker = frame
        local heading = UI.Text(frame, "Quest maker", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local new = UI.Button(frame, "+ New", 70, 24, "primary")
        new:SetPoint("TOPLEFT", 170, -24)
        new:SetScript("OnClick", function()
            local quest = Quests.New()
            makerSelected = quest.id
            RenderMaker()
            maker.editor.name.box:SetFocus()
        end)
        local hint = UI.Text(frame, "Make quests: steps, and blueprints for what happens.", 11, "muted")
        hint:SetPoint("TOPLEFT", 28, -58)
        maker.rows = {}
        for i = 1, ROWS do
            maker.rows[i] = Row(frame, i, function(self) makerSelected = self.id; RenderMaker() end)
        end
        maker.empty = UI.Text(frame, "No quests yet.\n\nClick + New, name it, write what it's about, and write its steps. "
            .. "Then add blueprints for what happens: when it starts, at each step, and when it's completed. For example: "
            .. "Step reached 1, Arrive at a place (the Rusty Anvil), an If with On the step? 1, then Complete this step.\n\n"
            .. "Give it to the player you target (they keep a copy), or put it in a pack.", 11, "muted")
        maker.empty:SetPoint("TOPLEFT", 28, -90)
        maker.empty:SetWidth(272)

        local e = CreateFrame("Frame", nil, frame)
        e:SetPoint("TOPLEFT", 324, -64)
        e:SetPoint("BOTTOMRIGHT", -28, 16)
        maker.editor = e
        e.name = UI.Field(e, "NAME", 260, 60, function(text)
            local q = MakerSelected()
            if q then q.name = strtrim(text) ~= "" and strtrim(text) or "A quest"; RenderMaker() end
        end)
        e.name:SetPoint("TOPLEFT", 0, 0)
        e.delete = UI.Button(e, "Delete", 80, 24)
        e.delete:SetPoint("TOPRIGHT", 0, -16)
        e.delete:SetScript("OnClick", function(self)
            local q = MakerSelected()
            if not q then return end
            UI.ShowMenu(self, { { "Delete this quest and its blueprints", function()
                Quests.Remove(q.id)
                local first = Quests.Mine()[1]
                makerSelected = first and first.id
                RenderMaker()
            end }, { "Keep it", nil } })
        end)
        e.words = UI.TextArea(e, "WHAT IT'S ABOUT", 40, 500, function(text)
            local q = MakerSelected()
            if q then q.text = text end
        end)
        e.words:SetPoint("TOPLEFT", 0, -50)
        e.words:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        local stepsLabel = UI.Text(e, "STEPS  " .. UI.ColorCode("muted") .. "(what the player reads at each one)|r", 10, "muted")
        stepsLabel:SetPoint("TOPLEFT", 0, -116)
        e.steps = {}
        for i = 1, MAX_STEPS do
            local step = CreateFrame("Frame", nil, e)
            step:SetHeight(22)
            step:SetPoint("TOPLEFT", 0, -132 - (i - 1) * 26)
            step:SetPoint("RIGHT", e, "RIGHT", 0, 0)
            step.number = UI.Text(step, i .. ".", 11, "muted")
            step.number:SetPoint("LEFT", 0, 0)
            step.box = UI.EditBox(step, 300, 22)
            step.box:SetPoint("LEFT", 18, 0)
            step.box:SetPoint("RIGHT", -28, 0)
            step.box:SetMaxLetters(200)
            step.box:SetScript("OnTextChanged", function(self, userInput)
                local q = MakerSelected()
                if userInput and q and q.steps[i] then q.steps[i] = self:GetText() end
            end)
            step.remove = UI.Button(step, "x", 22, 22)
            step.remove:SetPoint("RIGHT", 0, 0)
            step.remove:SetScript("OnClick", function()
                local q = MakerSelected()
                if q then Quests.RemoveStep(q, i); RenderMaker() end
            end)
            e.steps[i] = step
        end
        e.addStep = UI.Button(e, "+ A step", 90, 22)
        e.addStep:SetScript("OnClick", function()
            local q = MakerSelected()
            if q and Quests.AddStep(q) then RenderMaker(); e.steps[#q.steps].box:SetFocus() end
        end)
        local bpLabel = UI.Text(e, "BLUEPRINTS  " .. UI.ColorCode("muted") .. "(what happens; they belong to the quest)|r", 10, "muted")
        bpLabel:SetPoint("TOPLEFT", 0, -322)
        e.addBp = UI.MakeDropdown(UI.Button(e, "+ A blueprint", 130, 22))
        e.addBp:SetPoint("TOPRIGHT", 0, -316)
        e.addBp:SetScript("OnClick", function(self) local q = MakerSelected(); if q then BlueprintMenu(self, q) end end)
        e.bps = {}
        for i = 1, 4 do
            local row = CreateFrame("Button", nil, e, UI.BACKDROP_TEMPLATE)
            row:SetHeight(24)
            row:SetPoint("TOPLEFT", 0, -344 - (i - 1) * 27)
            row:SetPoint("RIGHT", e, "RIGHT", 0, 0)
            UI.Backdrop(row, "panel", "border")
            row.label = UI.Text(row, "", 11, "text")
            row.label:SetPoint("LEFT", 8, 0)
            row.label:SetPoint("RIGHT", -60, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            row.open = UI.Text(row, "Open", 11, "accent", "RIGHT")
            row.open:SetPoint("RIGHT", -30, 0)
            row.remove = UI.Button(row, "x", 20, 20)
            row.remove:SetPoint("RIGHT", -2, 0)
            row.remove:SetScript("OnClick", function(self)
                local id = row.id
                UI.ShowMenu(self, { { "Delete this blueprint", function() B().Remove(id); RenderMaker() end }, { "Keep it", nil } })
            end)
            row:SetScript("OnClick", function(self) RPF.BlueprintEditor.Open(self.id) end)
            e.bps[i] = row
        end
        e.noBps = UI.Text(e, "None yet: + A blueprint makes one, with its start ready.", 11, "muted")
        e.noBps:SetPoint("TOPLEFT", 0, -350)
        e.moreBps = UI.MakeDropdown(UI.Button(e, "", 90, 22))
        e.moreBps:SetPoint("TOPRIGHT", -138, -316)
        e.moreBps:SetScript("OnClick", function(self)
            local q = MakerSelected()
            if not q then return end
            local items = {}
            for i, bp in ipairs(Quests.Blueprints(q.id)) do
                if i > #e.bps then items[#items + 1] = { bp.name, function() RPF.BlueprintEditor.Open(bp.id) end } end
            end
            UI.ShowMenu(self, items)
        end)
        e.try = UI.Button(e, "Start it myself", 120, 28, "primary")
        e.try:SetPoint("TOPLEFT", 0, -456)
        e.try:SetScript("OnClick", function()
            local q = MakerSelected()
            if not q then return end
            if not Quests.Start(q.id) then RPF.Print("you're on it already (Character > Quests).") end
        end)
        e.give = UI.Button(e, "Give to my target", 140, 28)
        e.give:SetPoint("LEFT", e.try, "RIGHT", 8, 0)
        e.give:SetScript("OnClick", function() GiveToTarget(MakerSelected()) end)
        e.bounty = UI.Button(e, "Offer as a bounty", 140, 28)
        e.bounty:SetPoint("LEFT", e.give, "RIGHT", 8, 0)
        e.bounty:SetScript("OnClick", function()
            local q = MakerSelected()
            if q and RPF.Bounties then RPF.Bounties.PostWindow(q) end
        end)
        local safe = UI.Text(e, "Roleplay only: quests only do what RP Forge offers, and rewards are RP coins and RP Forge items.", 10, "muted")
        safe:SetPoint("BOTTOMLEFT", 0, 0)
        safe:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        safe:SetJustifyH("LEFT")
        e:Hide()
    end,
    onShow = function()
        if not MakerSelected() then
            local first = Quests.Mine()[1]
            makerSelected = first and first.id
        end
        RenderMaker()
    end,
})

-- Character > Quests: the quest log ------------------------------------------------------------------------------------

local log
local logSelected

-- On the log: quests you've started, and ones given to you. Active first, then the newest.
function Quests.LogList()
    local list = {}
    for _, q in ipairs(Quests.All()) do
        if Quests.Progress(q) or q.from then list[#list + 1] = q end
    end
    local function Rank(q)
        local pr = Quests.Progress(q)
        if pr and pr.state == "active" then return 0 end
        return pr and 2 or 1
    end
    table.sort(list, function(a, b)
        local ra, rb = Rank(a), Rank(b)
        if ra ~= rb then return ra < rb end
        local pa, pb = Quests.Progress(a), Quests.Progress(b)
        return ((pa and pa.at) or 0) > ((pb and pb.at) or 0)
    end)
    return list
end

local function LogSelected() return logSelected and Quests.Get(logSelected) end

-- The steps as the player sees them: the ones done, the one now, and how many are left.
function Quests.StepsText(quest)
    local pr = Quests.Progress(quest)
    local lines = {}
    local muted = UI.ColorCode("muted")
    if not pr then
        return muted .. #quest.steps .. (#quest.steps == 1 and " step." or " steps.") .. "|r"
    end
    local upTo = pr.state == "active" and pr.step or #quest.steps
    if pr.state ~= "done" and pr.state ~= "active" then upTo = pr.step end
    for i = 1, math.min(upTo, #quest.steps) do
        local now = pr.state == "active" and i == pr.step
        local words = StepText(quest, i)
        if now then
            lines[#lines + 1] = UI.ColorCode("accent") .. "> |r" .. words
        else
            lines[#lines + 1] = muted .. "   " .. words .. "  (done)|r"
        end
    end
    local left = #quest.steps - upTo
    if pr.state == "active" and left > 0 then
        lines[#lines + 1] = muted .. "   " .. left .. (left == 1 and " more step" or " more steps") .. "|r"
    end
    return table.concat(lines, "\n")
end

local function RenderLog()
    if not log then return end
    local list = Quests.LogList()
    for i, row in ipairs(log.rows) do
        local q = list[i]
        row:SetShown(q ~= nil)
        if q then
            row.id = q.id
            local pr = Quests.Progress(q)
            local active = pr and pr.state == "active"
            row.name:SetText((active and "" or UI.ColorCode("muted")) .. q.name .. (active and "" or "|r"))
            row.sub:SetText(Quests.StateText(q) .. (q.from and ("  -  from " .. q.from) or ""))
            UI.Backdrop(row, q.id == logSelected and "selected" or "panel", q.id == logSelected and "accent" or "border")
        end
    end
    log.empty:SetShown(#list == 0)
    local e = log.detail
    local quest = LogSelected()
    e:SetShown(quest ~= nil)
    if not quest then return end
    local pr = Quests.Progress(quest)
    e.title:SetText(quest.name)
    e.by:SetText((quest.from and ("From " .. quest.from) or quest.pack and "From a pack" or "Made by you") .. "  -  " .. Quests.StateText(quest)
        .. ((quest.bounty and RPF.Bounties) and ("\n" .. RPF.Bounties.TakenText(quest)) or ""))
    e.text:SetText(quest.text or "")
    e.steps:ClearAllPoints()
    e.steps:SetPoint("TOPLEFT", e.text, "BOTTOMLEFT", 0, (quest.text or "") ~= "" and -16 or 0)
    e.steps:SetPoint("RIGHT", e, "RIGHT", 0, 0)
    e.steps:SetText(Quests.StepsText(quest))
    local active = pr and pr.state == "active"
    local canReport = active and Quests.CanReport(quest)
    e.report:SetShown(canReport)
    e.report:SetText(pr and pr.proof and "Report it again" or "Report it done")
    local giver = Quests.Giver(quest)
    e.waiting:SetText((active and pr.proof and giver) and ("Waiting for " .. giver .. " to confirm.") or "")
    e.giveUp:SetShown(active)
    e.start:SetShown(not active)
    e.start:SetText(pr and "Start over" or "Start it")
    e.forget:SetShown(not active)
    e.forget:SetText(quest.from and "Forget it" or "Off the log")
end

UI.RegisterPage({
    key = "quests",
    title = "Quests",
    section = "Character",
    sectionOrder = 2,
    order = 25,
    build = function(frame)
        log = frame
        local heading = UI.Text(frame, "Quests", 20, "accent")
        heading:SetPoint("TOPLEFT", 28, -24)
        local hint = UI.Text(frame, "The quests you're on, and the ones you've seen through.", 11, "muted")
        hint:SetPoint("TOPLEFT", 28, -58)
        log.rows = {}
        for i = 1, ROWS do
            log.rows[i] = Row(frame, i, function(self) logSelected = self.id; RenderLog() end)
        end
        log.empty = UI.Text(frame, "No quests yet.\n\nSomeone can give you one (target them: they offer it, you take it "
            .. "on), it can come in a pack, or make your own in Forge > Quest maker.", 11, "muted")
        log.empty:SetPoint("TOPLEFT", 28, -90)
        log.empty:SetWidth(272)

        local e = CreateFrame("Frame", nil, frame)
        e:SetPoint("TOPLEFT", 324, -64)
        e:SetPoint("BOTTOMRIGHT", -28, 16)
        log.detail = e
        e.title = UI.Text(e, "", 18, "accent")
        e.title:SetPoint("TOPLEFT", 0, 0)
        e.title:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.title:SetJustifyH("LEFT")
        e.by = UI.Text(e, "", 11, "muted")
        e.by:SetPoint("TOPLEFT", 0, -28)
        e.text = UI.Text(e, "", 12, "text")
        e.text:SetPoint("TOPLEFT", 0, -66)
        e.text:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        e.text:SetJustifyH("LEFT")
        e.text:SetSpacing(3)
        e.steps = UI.Text(e, "", 12, "text")
        e.steps:SetJustifyH("LEFT")
        e.steps:SetSpacing(6)
        e.start = UI.Button(e, "Start it", 120, 28, "primary")
        e.start:SetPoint("BOTTOMLEFT", 0, 30)
        e.start:SetScript("OnClick", function()
            local q = LogSelected()
            if q then Quests.Start(q.id) end
        end)
        e.report = UI.Button(e, "Report it done", 140, 28, "primary")
        e.report:SetPoint("BOTTOMLEFT", 0, 64)
        e.report:SetScript("OnClick", function() local q = LogSelected(); if q then Quests.Report(q.id) end end)
        UI.Tooltip(e.report, "Report it done", "Tell the quest this step is done (a fight in roleplay, someone found, "
            .. "something handed over). Whoever gave it to you may be asked to confirm.")
        e.waiting = UI.Text(e, "", 11, "muted")
        e.waiting:SetPoint("LEFT", e.report, "RIGHT", 10, 0)
        e.giveUp = UI.Button(e, "Give up", 100, 28)
        e.giveUp:SetPoint("BOTTOMLEFT", 0, 30)
        e.giveUp:SetScript("OnClick", function(self)
            local q = LogSelected()
            if not q then return end
            UI.ShowMenu(self, { { "Give up on this quest", function() Quests.GiveUp(q.id) end }, { "Keep at it", nil } })
        end)
        e.give = UI.Button(e, "Give to my target", 150, 28)
        e.give:SetPoint("BOTTOMLEFT", 128, 30)
        e.give:SetScript("OnClick", function() GiveToTarget(LogSelected()) end)
        e.forget = UI.Button(e, "Forget it", 110, 28)
        e.forget:SetPoint("BOTTOMRIGHT", 0, 30)
        e.forget:SetScript("OnClick", function(self)
            local q = LogSelected()
            if not q then return end
            local label = q.from and "Forget this quest (it goes)" or "Take it off the log (Forge > Quest maker keeps it)"
            UI.ShowMenu(self, { { label, function()
                if q.from then Quests.Remove(q.id) else Quests.Clear(q.id) end
                logSelected = nil
            end }, { "Keep it", nil } })
        end)
        local safe = UI.Text(e, "Roleplay only: quests only do what RP Forge offers, and rewards are RP coins and RP Forge items.", 10, "muted")
        safe:SetPoint("BOTTOMLEFT", 0, 0)
        safe:SetPoint("RIGHT", e, "RIGHT", 0, 0)
        safe:SetJustifyH("LEFT")
        e:Hide()
    end,
    onShow = function()
        if not LogSelected() or not (Quests.Progress(LogSelected()) or LogSelected().from) then
            local first = Quests.LogList()[1]
            logSelected = first and first.id
        end
        RenderLog()
    end,
})

RPF.Listen("QUESTS_CHANGED", function()
    if maker and maker:IsVisible() then RenderMaker() end
    if log and log:IsVisible() then
        if not LogSelected() then local first = Quests.LogList()[1]; logSelected = first and first.id end
        RenderLog()
    end
end)
RPF.Listen("BLUEPRINTS_CHANGED", function() if maker and maker:IsVisible() then RenderMaker() end end)

RPF.AddCommand("quests", "Your quest log (Character > Quests)", function() UI.OpenWindow("quests") end)
