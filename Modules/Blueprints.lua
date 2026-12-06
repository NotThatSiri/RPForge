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
    -- Logic.
    { key = "if", kind = "logic", title = "If", ins = { FLOW_IN, { "cond", "bool", "Check" } },
        outs = { { "yes", "flow", "Yes" }, { "no", "flow", "No" } }, help = "Goes on by Yes or No, by the check joined to it." },
    { key = "and", kind = "logic", title = "And", ins = { { "a", "bool", "" }, { "b", "bool", "" } }, outs = { OUT } },
    { key = "or", kind = "logic", title = "Or", ins = { { "a", "bool", "" }, { "b", "bool", "" } }, outs = { OUT } },
    { key = "not", kind = "logic", title = "Not", ins = { { "a", "bool", "" } }, outs = { OUT } },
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
}
Blueprints.KINDS = { { "start", "Starts" }, { "check", "Checks" }, { "logic", "Logic" }, { "action", "Actions" } }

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

local function Changed() RPF.Send("BLUEPRINTS_CHANGED") end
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
        end
        node.p[param[1]] = default
    end
    bp.nodes[node.id] = node
    Changed()
    return node
end

function Blueprints.RemoveNode(bp, nodeId)
    bp.nodes[nodeId] = nil
    for i = #bp.links, 1, -1 do
        local l = bp.links[i]
        if l.from == nodeId or l.to == nodeId then table.remove(bp.links, i) end
    end
    Changed()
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
    Changed()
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
local function Answer(bp, node, depth)
    if depth > 20 then return false end
    local function Input(port)
        for _, l in ipairs(bp.links) do
            if l.to == node.id and l.inp == port then
                local from = bp.nodes[l.from]
                if from then return Answer(bp, from, depth + 1) end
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
    end
    if not cond then return false end
    return RPF.Rules.IfsHold({ ifs = { cond } })
end
Blueprints.Answer = Answer

-- Do an action node (as a rule's Then would).
local function Act(bp, node)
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
                        if c.to == node.id and c.inp == "cond" and bp.nodes[c.from] then yes = Answer(bp, bp.nodes[c.from], 0) end
                    end
                    Follow(bp, node.id, yes and "yes" or "no", budget)
                elseif byKey[node.type] and byKey[node.type].kind == "action" then
                    Act(bp, node)
                    Follow(bp, node.id, "next", budget)
                end
            end
        end
    end
end

-- Run a blueprint from one of its start nodes.
function Blueprints.RunFrom(bp, startNode)
    startNode.lastRun = time()
    Follow(bp, startNode.id, "next", { left = MAX_STEPS })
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
function Blueprints.Fire(startType, event)
    local ran = false
    for _, bp in ipairs(Blueprints.All()) do
        if bp.on then
            for _, node in pairs(bp.nodes) do
                if node.type == startType then
                    local p, match = node.p, false
                    if startType == "itemUsed" then match = p.item == event.item
                    elseif startType == "emote" then match = PlaceMatches(p.place, event.place) and p.emote == event.emote
                    else match = PlaceMatches(p.place, event.place) end
                    if match and Waited(node) then
                        Blueprints.RunFrom(bp, node)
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
        if bp.on then
            for _, node in pairs(bp.nodes) do
                if node.type == "itemUsed" and node.p.item == itemId then return true end
            end
        end
    end
    return false
end

RPF.Listen("PLACE_ENTERED", function(place) Blueprints.Fire("arrive", { place = place }) end)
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
            if bp.on then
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
                    if ITEM_PARAMS[k] then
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
                        if k == "itemUid" then p.item = byUid[v] elseif type(v) ~= "table" then p[k] = v end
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
