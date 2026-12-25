-- RP Forge: blueprints (0.8).
--
-- A blueprint is nodes on a canvas joined by wires. A start node (an item used, arriving at a place...) begins
-- a run; white wires ("flow") say what happens next; yes/no wires carry a check's answer into logic. Nodes only
-- do what RP Forge provides: no typed code, so a blueprint can't do harm, never touches real items or gold, and
-- never speaks for you in the game's chat.
--
-- RPF.db.blueprints = { { id, name, on, nodes = { [node id] = { id, type, x, y, p = { params } } },
--                         links = { { from, out, to, inp } }, nextNode } }
-- Ports: flow ("in" / "next", "yes", "no") and bool (a check's "out" into "cond", "a", "b").
local _, RPF = ...

local Blueprints = {}
RPF.Blueprints = Blueprints

local MAX_STEPS = 200 -- per run: a loop of wires can't run forever

-- Node types ------------------------------------------------------------------------------------------------------
-- kind: start, check, logic, action. ins / outs: { { port, "flow" | "bool", label } }. params: { { key, control,
-- label, default } } with control item | place | emote | effect | part | number | text | percent.

local FLOW_IN = { "in", "flow", "" }
local NEXT = { "next", "flow", "" }
local OUT = { "out", "bool", "" }

Blueprints.TYPES = {
    -- Starts.
    { key = "itemUsed", kind = "start", title = "Item used", outs = { NEXT },
        params = { { "item", "item", "Item" } }, help = "When you use this item (right-click it in your bag)." },
    { key = "arrive", kind = "start", title = "Arrive at a place", outs = { NEXT },
        params = { { "place", "place", "Place", "kind:camp" }, { "wait", "number", "Wait (min)", 10 } },
        help = "When you arrive at one of your places, or any place of a kind." },
    { key = "leave", kind = "start", title = "Leave a place", outs = { NEXT },
        params = { { "place", "place", "Place", "kind:camp" }, { "wait", "number", "Wait (min)", 10 } } },
    { key = "stay", kind = "start", title = "Stay at a place", outs = { NEXT },
        params = { { "place", "place", "Place", "kind:camp" }, { "minutes", "number", "For (min)", 2 },
            { "wait", "number", "Wait (min)", 10 } }, help = "Once a visit, when you've been there long enough." },
    { key = "emote", kind = "start", title = "Emote at a place", outs = { NEXT },
        params = { { "place", "place", "Place", "kind:tavern" }, { "emote", "emote", "Emote", "DRINK" },
            { "wait", "number", "Wait (min)", 0 } } },
    -- Checks: yes or no.
    { key = "ic", kind = "check", title = "In character?", outs = { OUT } },
    { key = "hasEffect", kind = "check", title = "Has the effect?", outs = { OUT }, params = { { "effect", "effect", "Effect" } } },
    { key = "hasItem", kind = "check", title = "Has the item?", outs = { OUT }, params = { { "item", "item", "Item" } } },
    { key = "hpBelow", kind = "check", title = "Health below?", outs = { OUT }, params = { { "n", "number", "Below", 10 } } },
    { key = "timeOfDay", kind = "check", title = "Time of day?", outs = { OUT }, params = { { "part", "part", "It's", "evening" } } },
    { key = "isLocked", kind = "check", title = "Is it locked?", outs = { OUT },
        help = "The container that was used (when its blueprint starts with Item used): is it locked?" },
    { key = "chance", kind = "check", title = "Random chance", outs = { OUT }, params = { { "percent", "number", "Yes, % of the time", 50 } },
        help = "Yes as often as you say: 30 is yes about three times in ten." },
    -- Logic.
    { key = "if", kind = "logic", title = "If", ins = { FLOW_IN, { "cond", "bool", "Check" } },
        outs = { { "yes", "flow", "Yes" }, { "no", "flow", "No" } }, help = "Goes on by Yes or No, by the check joined to it." },
    { key = "and", kind = "logic", title = "And", ins = { { "a", "bool", "" }, { "b", "bool", "" } }, outs = { OUT } },
    { key = "or", kind = "logic", title = "Or", ins = { { "a", "bool", "" }, { "b", "bool", "" } }, outs = { OUT } },
    { key = "not", kind = "logic", title = "Not", ins = { { "a", "bool", "" } }, outs = { OUT } },
    { key = "once", kind = "logic", title = "Only once", ins = { FLOW_IN }, outs = { NEXT },
        help = "Goes on the first time only. Change the blueprint to let it happen again." },
    { key = "count", kind = "logic", title = "Every Nth time", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "n", "number", "Every", 3 } }, help = "Goes on every Nth time it's reached: the 3rd, 6th, 9th..." },
    -- Actions.
    { key = "addEffect", kind = "action", title = "Add an effect", ins = { FLOW_IN }, outs = { NEXT }, params = { { "effect", "effect", "Effect" } } },
    { key = "removeEffect", kind = "action", title = "Remove an effect", ins = { FLOW_IN }, outs = { NEXT }, params = { { "effect", "effect", "Effect" } } },
    { key = "heal", kind = "action", title = "Heal", ins = { FLOW_IN }, outs = { NEXT }, params = { { "n", "number", "Health", 5 } } },
    { key = "damage", kind = "action", title = "Take damage", ins = { FLOW_IN }, outs = { NEXT }, params = { { "n", "number", "Health", 2 } } },
    { key = "giveItem", kind = "action", title = "Give me an item", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "item", "item", "Item" }, { "n", "number", "How many", 1 } } },
    { key = "takeItem", kind = "action", title = "Take an item", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "item", "item", "Item" }, { "n", "number", "How many", 1 } } },
    { key = "chat", kind = "action", title = "Line in my RP chat", ins = { FLOW_IN }, outs = { NEXT }, params = { { "text", "text", "Words" } } },
    { key = "road", kind = "action", title = "Line on my road", ins = { FLOW_IN }, outs = { NEXT }, params = { { "text", "text", "Words" } } },
    { key = "unlock", kind = "action", title = "Unlock it", ins = { FLOW_IN }, outs = { NEXT },
        help = "Unlocks the container that was used; it stays unlocked." },
    { key = "lock", kind = "action", title = "Lock it", ins = { FLOW_IN }, outs = { NEXT },
        help = "Locks the container that was used." },
    { key = "open", kind = "action", title = "Open it", ins = { FLOW_IN }, outs = { NEXT },
        help = "Opens the container that was used (even a locked one: the blueprint is its lock)." },
    { key = "makeEffect", kind = "action", title = "Make an effect", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "name", "text", "Name", "A feeling" }, { "minutes", "number", "Minutes (0: until removed)", 10 },
            { "ability", "ability", "Ability", "CON" }, { "amount", "signed", "By", 1 } },
        help = "An effect of your own, made right here: a name, how long, and an ability it changes." },
    { key = "wait", kind = "action", title = "Wait", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "seconds", "number", "Seconds", 5 } }, help = "Then goes on, after this many seconds." },
    { key = "skillCheck", kind = "action", title = "Skill check", ins = { FLOW_IN },
        outs = { { "pass", "flow", "Pass" }, { "fail", "flow", "Fail" } },
        params = { { "skill", "skill", "Skill", "perception" }, { "dc", "number", "Against", 12 } },
        help = "Rolls d20 + your bonus from your sheet (in the dice roller, for all to see), then goes on by Pass or Fail." },
    { key = "message", kind = "action", title = "Message on screen", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "text", "text", "Words" } }, help = "Big words in the middle of your screen (only you see them)." },
    { key = "sound", kind = "action", title = "Play a sound", ins = { FLOW_IN }, outs = { NEXT },
        params = { { "sound", "sound", "Sound", "bell" } } },
    -- NPCs (0.9): the people of your stories (World > NPCs), or a player.
    { key = "meetNpc", kind = "start", title = "Meet someone", outs = { NEXT },
        params = { { "who", "npc", "Who" }, { "wait", "number", "Wait (min)", 0 } },
        help = "When you target them: a game NPC from World > NPCs, the player who plays one of your own NPCs, or a player." },
    { key = "defeatNpc", kind = "start", title = "Defeat someone", outs = { NEXT },
        params = { { "who", "npc", "Who" } },
        help = "A game NPC that dies while you target it (you or your group got it), or a player you beat in a duel. "
            .. "Your own NPCs can't die in the game: use Reported done and Ask them to confirm." },
    { key = "targeting", kind = "check", title = "Targeting them?", outs = { OUT }, params = { { "who", "npc", "Who" } } },
    -- Quests (0.9): a quest's steps are built from these.
    { key = "questStarted", kind = "start", title = "Quest started", outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } }, help = "When the quest is started (taken on, or started over)." },
    { key = "stepReached", kind = "start", title = "Step reached", outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" }, { "step", "number", "Step", 1 } },
        help = "When the quest gets to this step (step 1 comes right as it starts)." },
    { key = "questDone", kind = "start", title = "Quest completed", outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } }, help = "When the quest is completed: a good place for its reward." },
    { key = "reported", kind = "start", title = "Reported done", outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" }, { "step", "number", "Step (0: any)", 1 } },
        help = "When you click Report it done on the quest in your quest log (the button shows at this step). "
            .. "Join it to Ask them to confirm, or to Complete this step." },
    { key = "onStep", kind = "check", title = "On the step?", outs = { OUT }, group = "quest",
        params = { { "quest", "quest", "Quest" }, { "step", "number", "Step (0: any)", 1 } },
        help = "Yes when you're on this quest, at this step. Join an If to it, after Arrive at a place for example." },
    { key = "startQuest", kind = "action", title = "Start a quest", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } }, help = "Takes the quest on (or starts it over), from step 1." },
    { key = "completeStep", kind = "action", title = "Complete this step", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } }, help = "On to the next step; after the last one, the quest is completed." },
    { key = "completeQuest", kind = "action", title = "Complete the quest", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } } },
    { key = "failQuest", kind = "action", title = "Fail the quest", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" } }, help = "It ends, failed. It can be started over from the quest log." },
    { key = "reward", kind = "action", title = "Give a reward", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "gold", "number", "Gold", 0 }, { "silver", "number", "Silver", 5 }, { "copper", "number", "Copper", 0 } },
        help = "RP coins into your bag (roleplay only, never real gold). For an item, use Give me an item." },
    { key = "askProof", kind = "action", title = "Ask them to confirm", ins = { FLOW_IN }, outs = { NEXT }, group = "quest",
        params = { { "quest", "quest", "Quest" }, { "text", "text", "What you tell them", "It's done." } },
        help = "Whoever gave you the quest (or the bounty) is asked to confirm the step; when they do, it's completed. "
            .. "On a quest of your own, it's completed right away." },
}
Blueprints.KINDS = { { "start", "Starts" }, { "check", "Checks" }, { "logic", "Logic" }, { "action", "Actions" }, { "note", "Notes" } }
table.insert(Blueprints.TYPES, { key = "note", kind = "note", title = "Note", params = { { "text", "text", "Words" } },
    help = "Words on the canvas, to explain your blueprint. It does nothing." })

local byKey = {}
for _, t in ipairs(Blueprints.TYPES) do byKey[t.key] = t end
function Blueprints.Type(key) return byKey[key] end

-- The port of a node type: { port, "flow" | "bool", label } and whether it's an input.
function Blueprints.Port(typeKey, port)
    local t = byKey[typeKey]
    if not t then return nil end
    for _, p in ipairs(t.ins or {}) do if p[1] == port then return p, true end end
    for _, p in ipairs(t.outs or {}) do if p[1] == port then return p, false end end
    return nil
end

-- Data ---------------------------------------------------------------------------------------------------------------

local function Changed(bp)
    -- A change to a blueprint lets its "Only once" happen again, and its counts start over.
    if type(bp) == "table" and bp.nodes then
        for _, node in pairs(bp.nodes) do node.done, node.count = nil, nil end
    end
    RPF.Send("BLUEPRINTS_CHANGED")
end
Blueprints.Changed = Changed

function Blueprints.All()
    RPF.db.blueprints = RPF.db.blueprints or {}
    return RPF.db.blueprints
end

function Blueprints.Get(id)
    for _, bp in ipairs(Blueprints.All()) do if bp.id == id then return bp end end
    return nil
end

function Blueprints.New(name)
    local n = 1
    for _, bp in ipairs(Blueprints.All()) do n = math.max(n, (bp.id or 0) + 1) end
    local bp = { id = n, name = name or "A new blueprint", on = true, nodes = {}, links = {}, nextNode = 1 }
    table.insert(Blueprints.All(), bp)
    Changed()
    return bp
end

function Blueprints.Remove(id)
    local all = Blueprints.All()
    for i, bp in ipairs(all) do if bp.id == id then table.remove(all, i); Changed(); return end end
end

-- Add a node of a type at x, y. Returns it.
function Blueprints.AddNode(bp, typeKey, x, y)
    local t = byKey[typeKey]
    if not t then return nil end
    local node = { id = bp.nextNode or 1, type = typeKey, x = x or 0, y = y or 0, p = {} }
    bp.nextNode = node.id + 1
    for _, param in ipairs(t.params or {}) do
        local default = param[4]
        if default == nil and param[2] == "item" then
            local first = RPF.Items and RPF.Items.All()[1]
            default = first and first.id
        elseif default == nil and param[2] == "effect" then
            local names = RPF.Rules and RPF.Rules.EffectNames() or {}
            default = names[1]
        elseif default == nil and param[2] == "quest" then
            -- A quest's own blueprint: its quest. Otherwise the first one you have.
            local first = RPF.Quests and RPF.Quests.All()[1]
            default = bp.quest or (first and first.id)
        elseif default == nil and param[2] == "npc" then
            local first = RPF.NPCs and RPF.NPCs.All()[1]
            default = first and first.id
        end
        node.p[param[1]] = default
    end
    bp.nodes[node.id] = node
    Changed(bp)
    return node
end

-- A copy of a node, with its settings, a little to the side (not its wires).
function Blueprints.Duplicate(bp, nodeId)
    local node = bp.nodes[nodeId]
    if not node then return nil end
    local copy = Blueprints.AddNode(bp, node.type, node.x + 30, node.y + 30)
    for k, v in pairs(node.p) do copy.p[k] = v end
    Changed(bp)
    return copy
end

-- What may be wrong with a blueprint, in words (empty when nothing).
function Blueprints.Problems(bp)
    local list, starts, reached = {}, 0, {}
    for _, l in ipairs(bp.links) do reached[l.to .. ":" .. l.inp] = true end
    local leaving = {}
    for _, l in ipairs(bp.links) do leaving[l.from] = true end
    local names = {}
    local function Add(text) if not names[text] then names[text] = true; list[#list + 1] = text end end
    for id, node in pairs(bp.nodes) do
        local t = byKey[node.type]
        if t then
            if t.kind == "start" then
                starts = starts + 1
                if not leaving[id] then Add(t.title .. " isn't joined to anything") end
            elseif t.kind ~= "note" then
                for _, port in ipairs(t.ins or {}) do
                    if port[1] == "in" and not reached[id .. ":in"] then Add(t.title .. " is never reached") end
                end
                if node.type == "if" and not reached[id .. ":cond"] then Add("an If has no check joined to it") end
            end
            for _, param in ipairs(t.params or {}) do
                local v = node.p[param[1]]
                if param[2] == "item" and (not v or not (RPF.Items and RPF.Items.Get(v))) then Add(t.title .. " has no item (or it's gone)") end
                if param[2] == "place" and type(v) == "number" and not (RPF.Places and RPF.Places.Get(v)) then Add(t.title .. " has a place that's gone") end
                if param[2] == "quest" and (not v or not (RPF.Quests and RPF.Quests.Get(v))) then Add(t.title .. " has no quest (or it's gone)") end
                if param[2] == "npc" and (v == nil or (type(v) == "number" and not (RPF.NPCs and RPF.NPCs.Get(v)))) then
                    Add(t.title .. " has nobody (or they're gone)")
                end
            end
        end
    end
    if next(bp.nodes) and starts == 0 then table.insert(list, 1, "no Start: nothing begins it") end
    return list
end

function Blueprints.RemoveNode(bp, nodeId)
    bp.nodes[nodeId] = nil
    for i = #bp.links, 1, -1 do
        local l = bp.links[i]
        if l.from == nodeId or l.to == nodeId then table.remove(bp.links, i) end
    end
    Changed(bp)
end

-- Join an output to an input. Flow to flow, yes/no to a check input. A check input takes one wire (a new one
-- replaces it); a flow output can go to several places (they happen in order). True, or false and why.
function Blueprints.Connect(bp, from, out, to, inp)
    local a, b = bp.nodes[from], bp.nodes[to]
    if not a or not b or from == to then return false, "That can't be joined." end
    local pOut, outIsIn = Blueprints.Port(a.type, out)
    local pIn, inIsIn = Blueprints.Port(b.type, inp)
    if not pOut or outIsIn or not pIn or not inIsIn then return false, "Join an output (right) to an input (left)." end
    if pOut[2] ~= pIn[2] then
        return false, pOut[2] == "flow" and "A white wire goes to a white input." or "A yes/no wire goes to a yes/no input."
    end
    for i = #bp.links, 1, -1 do
        local l = bp.links[i]
        if l.from == from and l.out == out and l.to == to and l.inp == inp then return true end
        if pIn[2] == "bool" and l.to == to and l.inp == inp then table.remove(bp.links, i) end
    end
    bp.links[#bp.links + 1] = { from = from, out = out, to = to, inp = inp }
    Changed(bp)
    return true
end

function Blueprints.Disconnect(bp, to, inp)
    for i = #bp.links, 1, -1 do
        local l = bp.links[i]
        if l.to == to and l.inp == inp then table.remove(bp.links, i) end
    end
    Changed()
end

-- Running ------------------------------------------------------------------------------------------------------

-- A check node's answer (and logic of checks), following the yes/no wires into it.
local function Answer(bp, node, depth, ctx)
    if depth > 20 then return false end
    local function Input(port)
        for _, l in ipairs(bp.links) do
            if l.to == node.id and l.inp == port then
                local from = bp.nodes[l.from]
                if from then return Answer(bp, from, depth + 1, ctx) end
            end
        end
        return nil
    end
    local t, p = node.type, node.p
    if t == "and" then return Input("a") == true and Input("b") == true end
    if t == "or" then return Input("a") == true or Input("b") == true end
    if t == "not" then return not Input("a") end
    if not RPF.Rules then return false end
    local cond
    if t == "ic" then cond = { kind = "ic" }
    elseif t == "hasEffect" then cond = { kind = "has", effect = p.effect }
    elseif t == "hasItem" then cond = { kind = "hasItem", item = p.item }
    elseif t == "hpBelow" then cond = { kind = "hpBelow", n = p.n }
    elseif t == "timeOfDay" then cond = { kind = "part", part = p.part }
    elseif t == "chance" then return math.random(1, 100) <= (p.percent or 0)
    elseif t == "targeting" then
        return RPF.NPCs and RPF.NPCs.Targeting(p.who) or false
    elseif t == "onStep" then
        return RPF.Quests and RPF.Quests.OnStep(p.quest, p.step or 0) or false
    elseif t == "isLocked" then
        local stack = ctx and ctx.stack
        local item = stack and RPF.Items and RPF.Items.Get(stack.id)
        return item and RPF.Containers and RPF.Containers.Locked(stack, item) and true or false
    end
    if not cond then return false end
    return RPF.Rules.IfsHold({ ifs = { cond } })
end
Blueprints.Answer = Answer

-- Do an action node (as a rule's Then would).
-- The bag slot of the stack a run started from (it may have moved in the bag), or nil.
local function SlotOf(stack)
    local slots = stack and RPF.Items and RPF.Items.Slots() or {}
    for s = 1, RPF.Items and RPF.Items.Capacity() or 0 do if slots[s] == stack then return s end end
    return nil
end

local function Act(bp, node, ctx)
    local t, p = node.type, node.p
    local thens = {}
    if t == "addEffect" and p.effect then thens[1] = { kind = "add", effect = p.effect, spec = bp.effects and bp.effects[p.effect] }
    elseif t == "removeEffect" and p.effect then thens[1] = { kind = "remove", effect = p.effect }
    elseif t == "heal" then thens[1] = { kind = "heal", n = p.n or 0 }
    elseif t == "damage" then thens[1] = { kind = "damage", n = p.n or 0 }
    elseif t == "giveItem" or t == "takeItem" then
        for _ = 1, math.max(1, math.min(200, p.n or 1)) do
            thens[#thens + 1] = { kind = t, item = p.item }
        end
    elseif t == "chat" then thens[1] = { kind = "chat", text = p.text }
    elseif t == "road" then thens[1] = { kind = "road", text = p.text }
    elseif t == "makeEffect" and p.name and p.name ~= "" then
        local spec = { name = p.name, minutes = (p.minutes or 0) > 0 and p.minutes or nil }
        if p.ability and (p.amount or 0) ~= 0 then spec.abilities = { [p.ability] = p.amount } end
        thens[1] = { kind = "add", effect = p.name, spec = spec }
    elseif t == "message" and p.text and p.text ~= "" then
        if RaidNotice_AddMessage and RaidWarningFrame then
            RaidNotice_AddMessage(RaidWarningFrame, p.text, { r = 1, g = 0.82, b = 0.45 })
        elseif UIErrorsFrame then
            UIErrorsFrame:AddMessage(p.text, 1, 0.82, 0.45)
        end
    elseif t == "sound" and RPF.Mentions then
        RPF.Mentions.PlaySound(p.sound or "bell", true)
    elseif (t == "unlock" or t == "lock") and ctx and ctx.stack then
        ctx.stack.unlocked = (t == "unlock") or nil
        if t == "lock" and RPF.Containers then RPF.Containers.CloseIf(ctx.stack) end
        RPF.Send("BAG_CHANGED")
    elseif t == "open" and ctx and ctx.stack and RPF.Containers then
        local s = SlotOf(ctx.stack)
        if s then RPF.Containers.Open(s, true) end
    elseif RPF.Quests and (t == "startQuest" or t == "completeStep" or t == "completeQuest" or t == "failQuest") then
        local id = p.quest or bp.quest
        if t == "startQuest" then RPF.Quests.Start(id)
        elseif t == "completeStep" then RPF.Quests.CompleteStep(id)
        elseif t == "completeQuest" then RPF.Quests.Complete(id)
        else RPF.Quests.Fail(id) end
    elseif t == "askProof" and RPF.Quests then
        RPF.Quests.AskProof(p.quest or bp.quest, p.text)
    elseif t == "reward" and RPF.Giving then
        local copper = RPF.Giving.ToCopper(p.gold, p.silver, p.copper)
        if copper > 0 then
            RPF.Giving.AddCoins(copper)
            RPF.Print("you got " .. RPF.Giving.CoinText(copper) .. " (RP coins).")
        end
    end
    if #thens > 0 and RPF.Rules then RPF.Rules.Run({ thens = thens }) end
end

-- Follow the flow from a node's output port: each wire in order, as far as it goes.
local function Follow(bp, nodeId, port, budget)
    for _, l in ipairs(bp.links) do
        if budget.left <= 0 then return end
        if l.from == nodeId and l.out == port then
            local node = bp.nodes[l.to]
            if node then
                budget.left = budget.left - 1
                if node.type == "if" then
                    local yes = false
                    for _, c in ipairs(bp.links) do
                        if c.to == node.id and c.inp == "cond" and bp.nodes[c.from] then yes = Answer(bp, bp.nodes[c.from], 0, budget.ctx) end
                    end
                    Follow(bp, node.id, yes and "yes" or "no", budget)
                elseif node.type == "once" then
                    if not node.done then
                        node.done = true
                        Follow(bp, node.id, "next", budget)
                    end
                elseif node.type == "count" then
                    node.count = (node.count or 0) + 1
                    if node.count % math.max(1, node.p.n or 1) == 0 then Follow(bp, node.id, "next", budget) end
                elseif node.type == "wait" then
                    local id = node.id
                    C_Timer.After(math.max(0, math.min(3600, node.p.seconds or 0)), function()
                        RPF.SafeCall("blueprint wait", Follow, bp, id, "next", budget)
                    end)
                elseif node.type == "skillCheck" then
                    Blueprints.SkillCheck(bp, node, budget)
                elseif byKey[node.type] and byKey[node.type].kind == "action" then
                    Act(bp, node, budget.ctx)
                    Follow(bp, node.id, "next", budget)
                end
            end
        end
    end
end

-- A skill check: d20 + your bonus in the dice roller (everyone sees it), then Pass or Fail when it lands.
local checks = {} -- reason -> { go }
function Blueprints.SkillCheck(bp, node, budget)
    local Sheet = RPF.Sheet
    local key = node.p.skill or "perception"
    local skill = Sheet and Sheet.Skill(key)
    local bonus = Sheet and (skill and Sheet.SkillBonus(key) or Sheet.AbilityMod(key)) or 0
    local name = skill and skill[2] or (Sheet and Sheet.AbilityName(key)) or key
    local reason = name .. " check (" .. (node.p.dc or 10) .. ")"
    local function Go(total)
        RPF.SafeCall("blueprint check", Follow, bp, node.id, total >= (node.p.dc or 10) and "pass" or "fail", budget)
    end
    if RPF.Dice and Sheet then
        checks[reason] = { go = Go }
        local ok = RPF.Dice.Roll(Sheet.D20(bonus), reason)
        if ok then return end
        checks[reason] = nil
    end
    Go(math.random(1, 20) + bonus) -- no dice roller (or a roll already going): rolled here
end

RPF.Listen("DICE_ROLLED", function(entry)
    local c = entry and checks[entry.reason]
    if not c then return end
    checks[entry.reason] = nil
    c.go(entry.total or 0)
end)

-- Run a blueprint from one of its start nodes.
-- ctx: what started it ({ stack } for an item used: the bag stack, so container nodes know which box).
function Blueprints.RunFrom(bp, startNode, ctx)
    startNode.lastRun = time()
    Follow(bp, startNode.id, "next", { left = MAX_STEPS, ctx = ctx })
end

local function PlaceMatches(want, place)
    if not place or not want then return false end
    if type(want) == "string" and want:match("^kind:") then return place.kind == want:sub(6) end
    return place.id == want
end

local function Waited(node)
    local wait = node.p.wait or 0
    return not node.lastRun or time() - node.lastRun >= wait * 60
end

-- Something happened: run every blueprint (switched on) with a start node that matches.
--   itemUsed { item }, arrive / leave { place }, emote { place, emote }, stay (from the ticker) { place, node }
local QUEST_STARTS = { questStarted = true, stepReached = true, questDone = true, reported = true }

-- A quest's blueprints listen only while you're on the quest (its own starts come from the quest itself).
local function Listening(bp, startType)
    if not bp.on then return false end
    if not bp.quest or QUEST_STARTS[startType] then return true end
    return RPF.Quests and RPF.Quests.Active(bp.quest) or false
end
Blueprints.Listening = Listening

function Blueprints.Fire(startType, event)
    local ran = false
    for _, bp in ipairs(Blueprints.All()) do
        if Listening(bp, startType) then
            for _, node in pairs(bp.nodes) do
                if node.type == startType then
                    local p, match = node.p, false
                    if startType == "itemUsed" then match = p.item == event.item
                    elseif startType == "reported" then
                        match = p.quest == event.quest and ((p.step or 0) == 0 or p.step == event.step)
                    elseif QUEST_STARTS[startType] then
                        match = p.quest == event.quest and (startType ~= "stepReached" or (p.step or 1) == event.step)
                    elseif startType == "meetNpc" or startType == "defeatNpc" then
                        match = RPF.NPCs ~= nil and RPF.NPCs.Matches(p.who, event.who)
                    elseif startType == "emote" then match = PlaceMatches(p.place, event.place) and p.emote == event.emote
                    else match = PlaceMatches(p.place, event.place) end
                    if match and (QUEST_STARTS[startType] or Waited(node)) then
                        Blueprints.RunFrom(bp, node, event)
                        ran = true
                    end
                end
            end
        end
    end
    return ran
end

-- Does a blueprint start when this item is used? (Then the item can be used.)
function Blueprints.StartsWithItem(itemId)
    for _, bp in ipairs(Blueprints.All()) do
        if Listening(bp, "itemUsed") then
            for _, node in pairs(bp.nodes) do
                if node.type == "itemUsed" and node.p.item == itemId then return true end
            end
        end
    end
    return false
end

RPF.Listen("PLACE_ENTERED", function(place) Blueprints.Fire("arrive", { place = place }) end)
RPF.Listen("NPC_MET", function(who) Blueprints.Fire("meetNpc", { who = who }) end)
RPF.Listen("NPC_DEFEATED", function(who) Blueprints.Fire("defeatNpc", { who = who }) end)
RPF.Listen("PLACE_LEFT", function(place)
    Blueprints.Fire("leave", { place = place })
    Blueprints.stayed[place.id] = nil
end)
RPF.Listen("EMOTE_DONE", function(token)
    for _, h in ipairs(RPF.Places and RPF.Places.Here() or {}) do
        Blueprints.Fire("emote", { place = h.place, emote = token })
    end
end)

-- Staying: once a visit per start node, when you've been there long enough.
Blueprints.stayed = {} -- place id -> { [blueprint id .. ":" .. node id] = true }
function Blueprints.CheckStays()
    for _, h in ipairs(RPF.Places and RPF.Places.Here() or {}) do
        local minutes = (time() - h.since) / 60
        local done = Blueprints.stayed[h.place.id] or {}
        Blueprints.stayed[h.place.id] = done
        for _, bp in ipairs(Blueprints.All()) do
            if Listening(bp, "stay") then
                for _, node in pairs(bp.nodes) do
                    local key = bp.id .. ":" .. node.id
                    if node.type == "stay" and not done[key] and PlaceMatches(node.p.place, h.place)
                        and minutes >= (node.p.minutes or 1) and Waited(node) then
                        done[key] = true
                        Blueprints.RunFrom(bp, node)
                    end
                end
            end
        end
    end
end

RPF.Listen("DATA_READY", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(5, function() RPF.SafeCall("blueprints", Blueprints.CheckStays) end)
    end
end)

-- Words ----------------------------------------------------------------------------------------------------------

-- A parameter's value in words, for a node: "Mug of Ale", "any Camp", "/drink", "evening", "5".
function Blueprints.ValueText(control, value)
    if value == nil or value == "" then return "(pick)" end
    if control == "item" then
        local item = RPF.Items and RPF.Items.Get(value)
        return item and item.name or "an item that's gone"
    elseif control == "place" then
        return RPF.Rules and RPF.Rules.PlaceText(value) or tostring(value)
    elseif control == "emote" then
        return RPF.Rules and RPF.Rules.Label(RPF.Rules.EMOTES, value) or tostring(value)
    elseif control == "skill" or control == "ability" then
        local skill = RPF.Sheet and RPF.Sheet.Skill(value)
        return skill and skill[2] or (RPF.Sheet and RPF.Sheet.AbilityName(value)) or tostring(value)
    elseif control == "sound" then
        for _, s in ipairs(RPF.Mentions and RPF.Mentions.SOUNDS or {}) do if s.key == value then return s.label end end
    elseif control == "quest" then
        local quest = RPF.Quests and RPF.Quests.Get(value)
        return quest and quest.name or "a quest that's gone"
    elseif control == "npc" then
        return RPF.NPCs and RPF.NPCs.WhoText(value) or tostring(value)
    end
    return tostring(value)
end

-- Blueprints that travel with an item -----------------------------------------------------------------------------
-- A blueprint that starts with "Item used" for an item is part of that item: giving, trading or selling the item
-- sends it along (Giving.Pack), and the one who gets the item gets it too, switched on, for their copy. Only the
-- item's own starts travel (places are yours); other items it uses go by their uid, with their designs; effects
-- you made go with their details. A received blueprint can only do what these nodes do, to their own character.

local ITEM_PARAMS = { item = true }

-- The blueprints that start when this item is used.
function Blueprints.ForItem(itemId)
    local list = {}
    for _, bp in ipairs(Blueprints.All()) do
        for _, node in pairs(bp.nodes) do
            if node.type == "itemUsed" and node.p.item == itemId then list[#list + 1] = bp break end
        end
    end
    return list
end

-- The item a blueprint belongs to: every start in it is "Item used" for that one item. Nil for a free-standing one.
function Blueprints.OwnerItem(bp)
    local owner
    for _, node in pairs(bp.nodes) do
        local t = byKey[node.type]
        if t and t.kind == "start" then
            if node.type ~= "itemUsed" or not node.p.item or (owner and owner ~= node.p.item) then return nil end
            owner = node.p.item
        end
    end
    return owner
end

-- Copies of them, ready to send: { blueprints = { ... }, items = { designs }, effects = { name = spec } } or nil.
function Blueprints.PackForItem(item)
    local list = Blueprints.ForItem(item.id)
    if #list == 0 then return nil end
    local out, items, effects, seen = {}, {}, {}, {}
    for _, bp in ipairs(list) do
        local nodes, keep = {}, {}
        for id, node in pairs(bp.nodes) do
            local t = byKey[node.type]
            local isStart = t and t.kind == "start"
            if t and (not isStart or (node.type == "itemUsed" and node.p.item == item.id)) then
                local p = {}
                for k, v in pairs(node.p) do
                    if k == "quest" then
                        local quest = RPF.Quests and RPF.Quests.Get(v)
                        p.questUid = quest and quest.uid
                    elseif k == "who" and type(v) == "number" then
                        local npc = RPF.NPCs and RPF.NPCs.Get(v)
                        p.whoUid = npc and npc.uid
                    elseif ITEM_PARAMS[k] then
                        local other = RPF.Items and RPF.Items.Get(v)
                        if other then
                            p.itemUid = other.uid
                            if other.id ~= item.id and not seen[other.uid] then
                                seen[other.uid] = true
                                items[#items + 1] = RPF.Giving.Pack(other)
                            end
                        end
                    else
                        p[k] = v
                    end
                end
                if node.p.effect and RPF.Rules then
                    local spec = RPF.Rules.EffectSpec(node.p.effect)
                    if spec and (spec.abilities or spec.skills or spec.maxHp or spec.hpPerMinute or spec.minutes or spec.icon) then
                        effects[node.p.effect] = spec
                    end
                end
                nodes[#nodes + 1] = { id = id, type = node.type, x = node.x, y = node.y, p = p }
                keep[id] = true
            end
        end
        local links = {}
        for _, l in ipairs(bp.links) do
            if keep[l.from] and keep[l.to] then links[#links + 1] = { from = l.from, out = l.out, to = l.to, inp = l.inp } end
        end
        out[#out + 1] = { name = bp.name, nodes = nodes, links = links }
    end
    return { blueprints = out, items = items, effects = effects }
end

-- Install what came with an item from someone: their blueprints for it (replacing what they sent before).
function Blueprints.Install(item, packed, from)
    if type(packed) ~= "table" or type(packed.blueprints) ~= "table" then return 0 end
    -- The other items first, so their uids mean something here.
    local byUid = { [item.uid] = item.id }
    for _, design in ipairs(type(packed.items) == "table" and packed.items or {}) do
        local other = RPF.Giving.Receive(design, from)
        if other then byUid[other.uid] = other.id end
    end
    for _, other in ipairs(RPF.Items.All()) do if other.uid then byUid[other.uid] = byUid[other.uid] or other.id end end
    -- What they sent for this item before goes.
    local all = Blueprints.All()
    for i = #all, 1, -1 do
        if all[i].forItem == item.id and all[i].from == from then table.remove(all, i) end
    end
    local installed = 0
    for _, sent in ipairs(packed.blueprints) do
        if type(sent) == "table" and type(sent.nodes) == "table" then
            local bp = Blueprints.New(type(sent.name) == "string" and sent.name:sub(1, 50) or item.name)
            bp.from, bp.forItem = from, item.id
            bp.effects = type(packed.effects) == "table" and packed.effects or nil
            local maxId = 0
            for _, n in ipairs(sent.nodes) do
                if type(n) == "table" and byKey[n.type] and type(n.id) == "number" then
                    local p = {}
                    for k, v in pairs(type(n.p) == "table" and n.p or {}) do
                        if k == "itemUid" then p.item = byUid[v]
                        elseif k == "questUid" then p.quest = RPF.Quests and RPF.Quests.IdOf(v)
                        elseif k == "whoUid" then p.who = RPF.NPCs and RPF.NPCs.IdOf(v)
                        elseif type(v) ~= "table" then p[k] = v end
                    end
                    bp.nodes[n.id] = { id = n.id, type = n.type, x = tonumber(n.x) or 0, y = tonumber(n.y) or 0, p = p }
                    maxId = math.max(maxId, n.id)
                end
            end
            bp.nextNode = maxId + 1
            for _, l in ipairs(type(sent.links) == "table" and sent.links or {}) do
                if type(l) == "table" and bp.nodes[l.from] and bp.nodes[l.to] then
                    bp.links[#bp.links + 1] = { from = l.from, out = tostring(l.out), to = l.to, inp = tostring(l.inp) }
                end
            end
            installed = installed + 1
        end
    end
    Changed()
    return installed
end

-- A blueprint as plain data, to send (a quest's, or a pack's): items and quests by uid. o.place(value) says what a
-- place becomes (nil: it can't come along; any "kind:" stays); o.items collects the designs of items it uses (once
-- each, by o.seen); o.effects collects the details of effects you made.
function Blueprints.Serialize(bp, o)
    o = o or {}
    local nodes = {}
    for id, node in pairs(bp.nodes) do
        local p = {}
        for k, v in pairs(node.p) do
            if k == "item" then
                local item = RPF.Items and RPF.Items.Get(v)
                p.itemUid = item and item.uid
                if item and o.items then
                    o.seen = o.seen or {}
                    if not o.seen[item.uid] then
                        o.seen[item.uid] = true
                        o.items[#o.items + 1] = RPF.Giving.Pack(item, true)
                    end
                end
            elseif k == "quest" then
                local quest = RPF.Quests and RPF.Quests.Get(v)
                p.questUid = quest and quest.uid
            elseif k == "place" then
                if type(v) == "string" and v:match("^kind:") then p.place = v
                elseif o.place then p.place = o.place(v) end
            elseif k == "who" and type(v) == "number" then
                local npc = RPF.NPCs and RPF.NPCs.Get(v)
                p.whoUid = npc and npc.uid
                if npc and o.npcs then
                    o.seenNpc = o.seenNpc or {}
                    if not o.seenNpc[npc.uid] then
                        o.seenNpc[npc.uid] = true
                        o.npcs[#o.npcs + 1] = RPF.NPCs.Pack(npc)
                    end
                end
            else
                p[k] = v
            end
        end
        if o.effects and node.p.effect and RPF.Rules then
            local spec = RPF.Rules.EffectSpec(node.p.effect)
            if spec and (spec.abilities or spec.skills or spec.maxHp or spec.hpPerMinute or spec.minutes or spec.icon) then
                o.effects[node.p.effect] = spec
            end
        end
        nodes[#nodes + 1] = { id = id, type = node.type, x = node.x, y = node.y, p = p }
    end
    local links = {}
    for _, l in ipairs(bp.links) do links[#links + 1] = { from = l.from, out = l.out, to = l.to, inp = l.inp } end
    return { name = bp.name, nodes = nodes, links = links }
end

-- Make a blueprint from what Serialize gave (from someone else: checked as it's read). o.item(uid) and o.place(value)
-- say what they become here. Returns the new blueprint, or nil.
function Blueprints.Deserialize(sent, o)
    if type(sent) ~= "table" or type(sent.nodes) ~= "table" then return nil end
    o = o or {}
    local bp = Blueprints.New(tostring(sent.name or "A blueprint"):sub(1, 50))
    local maxId = 0
    for _, n in ipairs(sent.nodes) do
        if type(n) == "table" and byKey[n.type] and type(n.id) == "number" then
            local p = {}
            for k, v in pairs(type(n.p) == "table" and n.p or {}) do
                if k == "itemUid" then p.item = o.item and o.item(v)
                elseif k == "questUid" then p.quest = RPF.Quests and RPF.Quests.IdOf(v)
                elseif k == "whoUid" then p.who = (o.npc and o.npc(v)) or (RPF.NPCs and RPF.NPCs.IdOf(v))
                elseif k == "place" then
                    if type(v) == "string" and v:match("^kind:") then p.place = v
                    elseif o.place then p.place = o.place(v) end
                elseif type(v) ~= "table" then p[k] = v end
            end
            bp.nodes[n.id] = { id = n.id, type = n.type, x = tonumber(n.x) or 0, y = tonumber(n.y) or 0, p = p }
            maxId = math.max(maxId, n.id)
        end
    end
    bp.nextNode = maxId + 1
    for _, l in ipairs(type(sent.links) == "table" and sent.links or {}) do
        if type(l) == "table" and bp.nodes[l.from] and bp.nodes[l.to] then
            bp.links[#bp.links + 1] = { from = l.from, out = tostring(l.out), to = l.to, inp = tostring(l.inp) }
        end
    end
    Changed()
    return bp
end

-- Open as blueprint ------------------------------------------------------------------------------------------------
-- An item's "when used", or a rule, made into a blueprint to build on: the same things, as nodes and wires.

-- Actions in a row from a node's output: { { type, params } }. Returns the last node.
local function Chain(bp, fromNode, fromPort, actions, x, y)
    local last, port = fromNode, fromPort
    for _, a in ipairs(actions) do
        local node = Blueprints.AddNode(bp, a[1], x, y)
        for k, v in pairs(a[2] or {}) do node.p[k] = v end
        Blueprints.Connect(bp, last.id, port, node.id, "in")
        last, port = node, "next"
        x = x + 220
    end
    return last
end

-- The item's own "when used" as a blueprint (the item's settings move into it, so nothing happens twice).
function Blueprints.FromItem(item)
    local existing = Blueprints.ForItem(item.id)
    if #existing > 0 then return existing[1] end
    local bp = Blueprints.New(item.name)
    local start = Blueprints.AddNode(bp, "itemUsed", 20, 40)
    start.p.item = item.id
    local use, actions = item.use or {}, {}
    if use.effect and use.effect ~= "" then actions[#actions + 1] = { "addEffect", { effect = use.effect } } end
    if (use.heal or 0) > 0 then actions[#actions + 1] = { "heal", { n = use.heal } } end
    if use.chat and use.chat ~= "" then actions[#actions + 1] = { "chat", { text = use.chat } } end
    if use.road and use.road ~= "" then actions[#actions + 1] = { "road", { text = use.road } } end
    Chain(bp, start, "next", actions, 260, 40)
    item.use = {}
    RPF.Send("ITEMS_CHANGED")
    return bp
end

-- A rule as a blueprint: its When as a start, its Ifs as checks into an If, its Thens on Yes. The rule is switched
-- off (the blueprint does it now).
local RULE_STARTS = { enter = "arrive", leave = "leave", stay = "stay", emote = "emote" }
local RULE_ACTIONS = { add = "addEffect", remove = "removeEffect", heal = "heal", damage = "damage", chat = "chat",
    road = "road", giveItem = "giveItem", takeItem = "takeItem" }
function Blueprints.FromRule(rule)
    local w = rule.when or {}
    local bp = Blueprints.New(rule.name or "A rule")
    local start = Blueprints.AddNode(bp, RULE_STARTS[w.kind] or "arrive", 20, 40)
    start.p.place = w.place
    if w.kind == "stay" then start.p.minutes = w.minutes or 1 end
    if w.kind == "emote" then start.p.emote = w.emote end
    start.p.wait = rule.cooldown or 10
    -- The checks.
    local checks = {}
    for i, c in ipairs(rule.ifs or {}) do
        local y = 200 + (i - 1) * 140
        local node, negate
        if c.kind == "ic" then node = Blueprints.AddNode(bp, "ic", 20, y)
        elseif c.kind == "has" or c.kind == "lacks" then
            node = Blueprints.AddNode(bp, "hasEffect", 20, y); node.p.effect = c.effect; negate = c.kind == "lacks"
        elseif c.kind == "hasItem" or c.kind == "lacksItem" then
            node = Blueprints.AddNode(bp, "hasItem", 20, y); node.p.item = c.item; negate = c.kind == "lacksItem"
        elseif c.kind == "hpBelow" then node = Blueprints.AddNode(bp, "hpBelow", 20, y); node.p.n = c.n
        elseif c.kind == "part" then node = Blueprints.AddNode(bp, "timeOfDay", 20, y); node.p.part = c.part
        end
        if node and negate then
            local notNode = Blueprints.AddNode(bp, "not", 240, y)
            Blueprints.Connect(bp, node.id, "out", notNode.id, "a")
            node = notNode
        end
        if node then checks[#checks + 1] = node end
    end
    local actions = {}
    for _, t in ipairs(rule.thens or {}) do
        local key = RULE_ACTIONS[t.kind]
        if key then actions[#actions + 1] = { key, { effect = t.effect, n = t.n, text = t.text, item = t.item } } end
    end
    if #checks == 0 then
        Chain(bp, start, "next", actions, 260, 40)
    else
        local cond = checks[1]
        if #checks > 1 then
            local andNode = Blueprints.AddNode(bp, "and", 460, 220)
            Blueprints.Connect(bp, checks[1].id, "out", andNode.id, "a")
            Blueprints.Connect(bp, checks[2].id, "out", andNode.id, "b")
            cond = andNode
        end
        local ifNode = Blueprints.AddNode(bp, "if", 260, 40)
        Blueprints.Connect(bp, start.id, "next", ifNode.id, "in")
        Blueprints.Connect(bp, cond.id, "out", ifNode.id, "cond")
        Chain(bp, ifNode, "yes", actions, 480, 40)
    end
    rule.on = false
    RPF.Send("RULES_CHANGED")
    return bp
end
