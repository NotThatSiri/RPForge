-- RP Forge: What's new.
--
-- After an update, a panel shows what was added since the version you last played, even across several
-- updates, newest first. Each item says what it is in a few lines and has a button that takes you to it
-- (the button fits your setup: "Turn on" when the feature is off, "Open" when it's on). Items you've read
-- lose their "new" mark.
-- The list has everything RP Forge can do, from the first version. The first time it shows after an update,
-- all of it counts as new, so everyone starts with the whole tour; after that, only what came since.
-- It never opens on a fresh install, waits a few seconds after login and until you're out of combat, and
-- can be turned off (the toggle in the panel). /rpf new or Settings > General opens it any time.
--
-- Adding an item: put it at the top of NOTES with the version it comes in. Keep it for players: what it
-- does and where to find it, not how it's made.
local _, RPF = ...
local UI = RPF.UI

local WhatsNew = {}
RPF.WhatsNew = WhatsNew

local function Chat() return RPF.GetModule("RPChat") end

-- Newest first. id: stays the same forever (it remembers that you read it). action(): returns the button's
-- label and what it does, or nil for no button.
WhatsNew.NOTES = {
    { id = "writing", version = "0.10.10", title = "Letters, books and maps you can read",
        body = "Items of the Letter, Book, Document, Poster and Map kinds can be read now: right-click one in your "
            .. "bag. On your own, Write on it (in the bag's menu or Forge > Items) to write its pages: a book "
            .. "has up to 8.\n\n"
            .. "Write it in one of your languages and readers see only the words they know. Seal a letter for "
            .. "someone and only they can break the seal. Mark a spot on a map, and it shows on the game's map "
            .. "of that zone. Whatever you write goes along when you give it.",
        action = function() return "Open my bag", function() RPF.Items.OpenBag() end end },
    { id = "lessons", version = "0.10.4", title = "Language lessons",
        body = "Teach a friend a language you're Fluent in (75% or more): right-click them and pick Teach "
            .. "Thalassian, or use Teach my target on Profile > Languages. If they say yes, a 30-minute lesson "
            .. "starts.\n\n"
            .. "While it runs, what you say in that language teaches them more than usual, and you can give them "
            .. "words to guess: they see the word in the language and pick its meaning from four. A right answer is "
            .. "worth 1%. Up to 10% a day from each teacher, and never past the teacher's own fluency.",
        action = function() return "Open Languages", function() UI.OpenProfile("languages") end end },
    { id = "immersion", version = "0.10.3", title = "Full immersion",
        body = "Turn on Full immersion on Profile > Languages and what others say in a language you don't fully "
            .. "know is scrambled, the way the game scrambles a language you don't speak. That counts Common too: "
            .. "a High Elf with 1% Common sees almost nothing, and reads more as they learn it.\n\n"
            .. "Pick the chats it works in: Say, Yell and Emote at first, so party and raid chat stay readable. "
            .. "*Actions* and (OOC) always stay readable.",
        action = function() return "Open Languages", function() UI.OpenProfile("languages") end end },
    { id = "language-fluency", version = "0.10.2", title = "Fluency and learning by hearing",
        body = "Fluency now decides how much you understand: at 50% you read about half the words of a line in "
            .. "that language, at 100% all of it. The same number says how much of it you speak.\n\n"
            .. "You learn by hearing: every word you hear teaches you a little, at most 3% a day for each "
            .. "language. That counts the game's own speech too, so a High Elf who doesn't know Common slowly "
            .. "picks it up. Each language shows its rank (A few words, Basics, Conversational, Fluent, Native) "
            .. "on Profile > Languages.",
        action = function() return "Open Languages", function() UI.OpenProfile("languages") end end },
    { id = "speak-languages", version = "0.10.1", title = "Speak a language",
        body = "While In Character, what you say is spoken in your language: [Thalassian] Fandu lo neph'o. "
            .. "RP Forge users who know it read your words; everyone else sees the language. *Actions*, (OOC) "
            .. "and links stay as written, and long posts work too.\n\n"
            .. "Your languages come from the race on your profile, not your game race, so a High Elf speaks "
            .. "Thalassian and no Common. Choose what you speak above the RP chat box (\"Speaking: ...\"); add "
            .. "languages, set their fluency and unlearn the ones you don't want in that list on Profile > "
            .. "Languages.\n\n"
            .. "The game's chat box speaks it too. If you still use Glyphic, RP Forge leaves the game's chat box "
            .. "to it. Fluency, learning and lessons from your friends are coming next.",
        action = function() return "Open Languages", function() UI.OpenProfile("languages") end end },
    { id = "glyph-accents", version = "0.10.0", title = "New accents",
        body = "Accents now come from Glyphic, an RP languages addon by JesseMods: Gilnean, Kul Tiran, Draenei, "
            .. "Goblin, Vrykul and Pirate are new, and Dwarven, Orcish and Troll are Glyphic's, with the odd "
            .. "flourish at the end of a line. If you picked Dwarven, Orcish or Trollish before, you have the new "
            .. "one already. Gnomish, Kaldorei, Forsaken, Tauren and your own accents stay.\n\n"
            .. "Pick yours on your profile's Voice tab (Light, Medium or Strong). Languages are coming next: "
            .. "speaking Thalassian, Dwarven and more, with fluency and lessons from your friends.",
        action = function() return "Open Voice", function() UI.OpenWindow("profile") end end },
    { id = "npcs", version = "0.9.3", title = "NPCs and Wanted bounties",
        body = "World > NPCs keeps the people of your stories, like places: target a game NPC and click + My "
            .. "target, or click + My own for a character you make up (target whoever plays them). Give them a "
            .. "title, a few words and a home; targeting them marks where they were last seen.\n\n"
            .. "Wanted bounties: put a bounty on an NPC or a player (Character > Bounties, + Wanted). Pick what "
            .. "for (find them, defeat them, bring them in) and the quest is made for you. A game NPC that dies "
            .. "while you target it counts, and so does a duel you win; the rest is reported done in the quest "
            .. "log, for the one who offered it to confirm. A player who is wanted is told, and can say no.\n\n"
            .. "New blueprint nodes: Meet someone, Defeat someone, Targeting them?, Reported done and Ask them "
            .. "to confirm. Roleplay only: RP coins, never real gold.",
        action = function() return "Open NPCs", function() UI.OpenWindow("npcs") end end },
    { id = "bounties", version = "0.9.2", title = "Bounties and contracts",
        body = "Offer one of your quests as a bounty: pick it in Forge > Quest maker, target someone, and click "
            .. "Offer as a bounty. Set a reward in RP coins, and a deadline to make it a contract.\n\n"
            .. "Unlike a quest you give, a bounty stays linked: you see their steps in Character > Bounties, and when "
            .. "they complete it the reward is offered to them like any gift. The reward is set aside while it "
            .. "runs, and comes back if it's declined, failed, called off or runs out of time.\n\n"
            .. "Roleplay only: RP coins, never real gold.",
        action = function() return "Open Bounties", function() UI.OpenWindow("bounties") end end },
    { id = "quests", version = "0.9.1", title = "Quests",
        body = "Make quests in Forge > Quest maker: a name, what it's about, and up to six steps. What happens is "
            .. "built from blueprints that belong to the quest, with new nodes: Quest started, Step reached, "
            .. "Quest completed, On the step?, Start a quest, Complete this step, Complete the quest, Fail the "
            .. "quest and Give a reward (RP coins). A quest's blueprints only listen while you're on it.\n\n"
            .. "Give a quest to the player you target: they get their own copy to keep, with the items it uses. "
            .. "Quests go in packs too. Your quest log is Character > Quests, and quests go on your road.",
        action = function() return "Open the quest log", function() UI.OpenWindow("quests") end end },
    { id = "packs", version = "0.9.0", title = "Packs",
        body = "Share what you made: Forge > Packs. Make a pack, name it, and pick what goes in: items (with "
            .. "their workflows), effects, places (with their shops), rules and blueprints. Copy its code to "
            .. "paste anywhere, or send it to the player you target.\n\n"
            .. "Add someone's pack with Paste a code (or when they send it): you see what's inside and who made "
            .. "it first. Added packs can be switched off or removed, and a newer one replaces the old.\n\n"
            .. "Packs only hold RP Forge things: roleplay only, no game items or gold.",
        action = function() return "Open Packs", function() UI.OpenWindow("packs") end end },
    { id = "workflows", version = "0.8.3", title = "Item workflows",
        body = "Items have a Workflow tab (Forge > Items): the blueprints that start when the item is used. "
            .. "They're part of the item and go with it when you give, trade or sell it. Forge > Blueprints "
            .. "shows free-standing blueprints and item workflows apart.\n\n"
            .. "Containers too: with a workflow, right-clicking a container runs it, and the new nodes Is it "
            .. "locked?, Unlock it, Lock it and Open it act on that box. A lock pick and a skill check, a riddle...\n\n"
            .. "And: fold the groups of nodes, Duplicate a node, Notes on the canvas, and a line that says what "
            .. "to check (no start, a node never reached, an If without a check).",
        action = function() return "Open Blueprints", function() UI.OpenWindow("blueprints") end end },
    { id = "blueprints2", version = "0.8.2", title = "More for blueprints",
        body = "New nodes: Random chance, Only once, Every Nth time, Wait, Skill check (rolls d20 + your "
            .. "bonus in the dice roller, then Pass or Fail), Make an effect (right on the node), a Message on "
            .. "screen and a Sound.\n\n"
            .. "Open as blueprint: on an item's Words and use tab, or on a rule, to build on what it does.\n\n"
            .. "An item's blueprint now travels with it when you give, trade or sell it.",
        action = function() return "Open Blueprints", function() UI.OpenWindow("blueprints") end end },
    { id = "blueprints", version = "0.8.0", title = "Blueprints",
        body = "Forge > Blueprints: make things happen by joining nodes with wires. Start with something "
            .. "that happens (an item used, arriving at a place, staying, an emote there), check things (in "
            .. "character? have an effect or an item? health below?), use If, And, Or and Not, and do things "
            .. "(add an effect, heal, give an item, a line in your RP chat).\n\n"
            .. "Drag nodes by their title, drag from a dot on the right to a dot on the left to join them. "
            .. "An item with a blueprint can be used, even if it does nothing itself.\n\n"
            .. "Blueprints only do what RP Forge offers, only to your own character.",
        action = function() return "Open Blueprints", function() UI.OpenWindow("blueprints") end end },
    { id = "vendors", version = "0.7.8", title = "Stands and shops",
        body = "Sell your RP Forge items for RP coins. My stand (in your bag, or /rpf stand): name it, "
            .. "right-click items in your bag to put them up, click one to set its price, and open it. Others "
            .. "buy from your bag while you're online: Browse their stand on your frame.\n\n"
            .. "A place can have a shop too (the Shop button on a place): while you're there, a Shop button "
            .. "shows and you buy with your RP coins.\n\n"
            .. "Roleplay only: no game gold or items change hands.",
        action = function() return "Open my stand", function() if RPF.Vendors then RPF.Vendors.EditStand(nil) end end end },
    { id = "trade", version = "0.7.7", title = "Trading",
        body = "Trade RP Forge items and RP coins with another RP Forge user, like the game's trade window: "
            .. "target them and click Trade in your bag (or Trade on their frame, or /rpf trade). Right-click "
            .. "items in your bag to put them in, click your RP coins to add some. Both accept, then you swap; "
            .. "any change clears both accepts.\n\n"
            .. "Roleplay only: no game gold or items change hands.",
        action = function() return "Open my bag", function() RPF.Items.OpenBag() end end },
    { id = "links", version = "0.7.6", title = "Item links and seeing gear",
        body = "Link your RP Forge items in chat: while typing (in the RP chat or the game's chat box), "
            .. "shift-click an item in your bag. Everyone reads [RP item: Mug of Ale]; in the RP chat, RP Forge "
            .. "users see a link in its colour and can hover it to see the item.\n\n"
            .. "See what someone wears: the Gear button on their profile, or See their gear on your target's "
            .. "frame. Your own gear window has Others can see my gear, on to start.",
        action = function() return "Open my bag", function() RPF.Items.OpenBag() end end },
    { id = "giving", version = "0.7.5", title = "Giving and RP coins",
        body = "Give RP Forge items and RP coins to other RP Forge users: target them, then shift-click an "
            .. "item in your bag and pick Give, or click your RP coins at the bottom of your bag. They see what "
            .. "it is and accept or decline; only then does it leave your bag. It looks and works the same for "
            .. "them, with <Made by you> in its tooltip.\n\n"
            .. "RP coins are yours to set (click them in your bag). Items can have an RP price for shops.\n\n"
            .. "Roleplay only: no game gold or items ever change hands, and RP Forge never touches your real "
            .. "items or money.",
        action = function() return "Open my bag", function() RPF.Items.OpenBag() end end },
    { id = "containers", version = "0.7.4", title = "Bags and containers",
        body = "Items can be containers now (Forge > Items, the Container tab).\n\n"
            .. "A bag goes in one of the four bag slots at the top of your bag and adds its slots: right-click "
            .. "it in your bag. Take it out again when it's empty.\n\n"
            .. "A container you open, like a lockbox, a letter case or a quiver, stays one item in your bag "
            .. "and holds its own things: right-click to open it. It can hold only one group of kinds "
            .. "(only writing), and it can be locked with a key item you have to carry.",
        action = function() return "Open my bag", function() RPF.Items.OpenBag() end end },
    { id = "gear", version = "0.7.1", title = "RP gear",
        body = "Your character can wear RP Forge items: /rpf gear, or My gear on your sheet or bag. Head to "
            .. "feet, neck, two rings, two trinkets, main and off hand, shirt and tabard, like the character "
            .. "pane.\n\n"
            .. "On an item's When worn tab, say where it's worn and what it gives: armor, abilities, a skill, "
            .. "max health, or weapon damage like 1d8. Worn gear adds to your sheet, and your sheet shows "
            .. "Armor. Weapons get an Attack button: to hit, then damage, in the dice roller.\n\n"
            .. "Right-click an item in your bag to wear it, right-click it in your gear to take it off. "
            .. "RP gear is roleplay only: it has nothing to do with your real equipment.",
        action = function() return "Open my gear", function() if RPF.Gear then RPF.Gear.Open() end end end },
    { id = "items", version = "0.7.0", title = "Items and your bag",
        body = "Make your own items for roleplay: Forge > Items. Give one a name, an icon, a quality colour, "
            .. "a kind (from weapon to love letter, or your own) and some words, and say what using it does: an effect (ale makes you Tipsy), healing, a line in "
            .. "your RP chat or on your road, and whether it's used up.\n\n"
            .. "Put some in your bag (/rpf bag): right-click to use, click to move, shift-click to split or "
            .. "throw away. Rules can give you items or check that you have one.\n\n"
            .. "RP Forge items are roleplay only: they are not game items, have no gold value and are never "
            .. "traded for gold. RP Forge never touches your real items or money.",
        action = function() return "Open Items", function() UI.OpenWindow("items") end end },
    { id = "rules", version = "0.6.7", title = "Rules",
        body = "Rules for your places: Forge > Rules. When you arrive at a place, leave it, stay a while, or do "
            .. "an emote there (/sit, /pray, /drink...), if you're in character, have an effect or not, are hurt, "
            .. "or it's evening, then add or remove an effect, heal, take damage, or write a line in your RP chat "
            .. "or on your road.\n\n"
            .. "Start from a ready-made one: rest at any camp for 2 minutes and start Resting, /drink at a tavern "
            .. "and get Tipsy, /pray at a shrine and feel Blessed, or linger somewhere dangerous and get hurt. "
            .. "Each rule can be turned off, waits a while before it happens again, and has Try it now.\n\n"
            .. "Rules only ever touch your own character.",
        action = function() return "Open Rules", function() UI.OpenWindow("rules") end end },
    { id = "places", version = "0.6.4", title = "Places",
        body = "Save places in the world: World > Places. Stand somewhere and click + Here, or + On the map and "
            .. "click the spot. Give it a name, a kind (tavern, camp, home, shrine, market, danger) and a size, "
            .. "from 10 to 100 yards. Or type /rpf place The Rusty Anvil.\n\n"
            .. "RP Forge knows when you arrive, how long you stay and when you leave, and shows the place's name "
            .. "for a moment when you arrive, like a zone's. Your places are for all your characters.\n\n"
            .. "Each place shows the rules that happen there (+ A rule here makes one), and your places "
            .. "show as small gold diamonds on your road's maps in the Diary and the book.",
        action = function() return "Open Places", function() UI.OpenWindow("places") end end },
    { id = "status-frames", version = "0.6.1", title = "Status frames",
        body = "A small frame on your screen with your roleplay name, your health and your effects as a buff "
            .. "bar: hover an effect to read it, right-click to take it off. Choose when it shows: In "
            .. "character, Out of character, Both or None (right-click the frame, or Frame on your sheet).\n\n"
            .. "Target an RP Forge user who shares their health and a second frame shows theirs: their health "
            .. "and their effects (hover to read what each does). It goes away when you have no such target.\n\n"
            .. "Drag either frame where you like.",
        action = function() return "Open your sheet", function() UI.OpenWindow("sheet") end end },
    { id = "effects-2", version = "0.6.0", title = "More from effects",
        body = "Effects can do more now. Make your own with an icon from the game's icons, and tick \"Save it\" "
            .. "to use it again: it gets a button next to the ready-made ones, for all your characters. "
            .. "Right-click a saved one to delete it.\n\n"
            .. "An effect can now raise or lower one skill (+3 Stealth) and your max health (+5), as well as "
            .. "your abilities and health each minute. The ready-made ones have icons.\n\n"
            .. "On someone's profile, their effects show with icons: hover them to read what each one does.",
        action = function() return "Open your effects", function() if RPF.Effects then RPF.Effects.Open() end end end },
    { id = "effects", version = "0.5.6", title = "Effects",
        body = "Put effects on your character: Bleeding, Blessed, Inspired, Poisoned, Exhausted, Resting or "
            .. "Tipsy, or make your own with a name, how long it lasts, changes to your abilities, and health "
            .. "gained or lost each minute. Click Effects on your sheet.\n\n"
            .. "Ability changes count in your checks and skills (Blessed makes Perception 2 higher), and health "
            .. "changes tick each minute while you're logged in. You're told when an effect wears off. RP Forge "
            .. "users see your effects with your health, on your tooltip and profile.",
        action = function() return "Open your effects", function() if RPF.Effects then RPF.Effects.Open() end end end },
    { id = "health", version = "0.5.4", title = "Health",
        body = "Your character's health for roleplay fights, on your sheet: a bar, -5 / -1 / +1 / +5, an "
            .. "amount to take or heal, your max, and Full for after a rest. It says how you're doing: Unhurt, "
            .. "Hurt, Wounded, Badly wounded or Down.\n\n"
            .. "It's shared with RP Forge users in your group or nearby: they see it on your tooltip and your "
            .. "profile (\"Health: 12 / 20, Hurt\"), and you see theirs. Untick Share on the sheet to keep it to "
            .. "yourself. From chat: /rpf hp -3, /rpf hp +4, /rpf hp max 20.",
        action = function() return "Open your sheet", function() UI.OpenWindow("sheet") end end },
    { id = "sheet", version = "0.5.3", title = "Character sheet",
        body = "Each of your characters has a sheet now: Character > Sheet. It's a light take on a 5e sheet: "
            .. "the six abilities with their modifiers (14 is +2), a proficiency bonus, the usual skills (tick the "
            .. "ones your character is trained in), and notes.\n\n"
            .. "Click an ability or a skill to roll a check with the dice roller: \"Ashe rolls 1d20+5 for "
            .. "Perception: 12 + 5 = 17\". Shift-click for a hidden roll. Or type /rpf check perception.",
        action = function() return "Open your sheet", function() UI.OpenWindow("sheet") end end },
    { id = "dice", version = "0.5.0", title = "Dice roller",
        body = "Roll dice for your roleplay: click Dice in the RP chat's title, or type /rpf dice. Click the "
            .. "dice to build a roll (two d20 and a d6, say), + and - for the number added, give a reason if you "
            .. "like (\"Martha notices the hidden door\"), and Roll.\n\n"
            .. "Rolls use the game's own /roll, so the results are real and everyone around sees them. RP Forge "
            .. "adds them up and shows the total in the RP chat, for you and the RP Forge users with you: "
            .. "\"Ashe rolls 2d20+3: 14 + 9 + 3 = 26\". A hidden roll keeps the result to you; others see only "
            .. "that you rolled.\n\n"
            .. "Quick rolls: /rpf roll 1d20+2 Perception.",
        action = function() return "Open the dice roller", function() if RPF.Dice then RPF.Dice.Open() end end end },
    { id = "road-editor", version = "0.4.29", title = "Edit your road",
        body = "Your road is yours to tell. Click anything on it, in the Diary's road list or the book's What "
            .. "happened, to change what it says, when, where, or its dot on the map, or to remove it.\n\n"
            .. "Add events of your own with \"+ Add an event\" on a road day: \"Lit a candle for Bram at the "
            .. "chapel.\" Place them on the map with a click, or right-click a spot on a road day's large map to "
            .. "add one right there. The book tells them in your own words.\n\n"
            .. "Your road also guesses less: places count as new only when the game says you discovered them, "
            .. "and gear only when you got it since RP Forge was there.",
        action = function() return "Open your Diary", function() UI.OpenWindow("diary") end end },
    { id = "home-journal", version = "0.4.24", title = "Your Journal on Home",
        body = "Home now has three Journal cards under the RP Forge card: the people from your Journal you saw "
            .. "this week (click one to see what you've done together), today's Diary with a button to write, "
            .. "and the last day of your road, with a button to open it as a book.",
        action = function() return "Go Home", function() UI.OpenWindow("home") end end },
    { id = "road-flights-gear", version = "0.4.24", title = "Flights, gear and times of day",
        body = "Your road now notes your flights (\"Flew to Westfall.\") and new gear: \"My Magician's Mantle "
            .. "made way for Berylline Pads.\" Gear counts when it's uncommon or better and you've never worn "
            .. "it before, so swapping between pieces you have isn't news.\n\n"
            .. "In the book, a day spread over the morning, afternoon, evening or night is written out a part "
            .. "at a time.",
        action = function() return "Open the book", function() if RPF.Book then RPF.Book.Open() end end end },
    { id = "together", version = "0.4.23", title = "Together",
        body = "Everyone in your Journal now has a Together tab on their page, next to Profile and Journal.\n\n"
            .. "At a glance: when and where you first met, when you last saw them, how many days you've spent "
            .. "in a group and for how long. Below that, what you did together, day by day: time grouped, "
            .. "places you stayed together, running into them, groups you joined, tasks you saw through and "
            .. "dungeons you went into while they were with you, how much they spoke in the RP chat, and your "
            .. "Diary entries about them (click one to open it).",
        action = function() return "Open your Journal", function() UI.OpenWindow("people") end end },
    { id = "relationship-share", version = "0.4.22", title = "Share a relationship",
        body = "A relationship has two sides, and now the other player can write theirs. Click \"Send to them\" "
            .. "on a relationship: if they use RP Forge, they get what you wrote between your names, the type, "
            .. "whether you're family, and the opinion your character shows. Your real opinions, importance, "
            .. "honesty and the story stay with you.\n\n"
            .. "When someone sends you their side, a card asks whether to look at it. On your Relationships page "
            .. "it waits in a bar: Use it fills in their side, and Ignore leaves everything as it was. They can "
            .. "send again whenever their side changes.",
        action = function() return "Open Relationships", function() UI.OpenWindow("relationships") end end },
    { id = "book", version = "0.4.15", title = "Your road as a book",
        body = "Your road can now be read as a book. On the left page, each day is written out in your "
            .. "character's voice: \"I stayed forty minutes at Darkshire. Later, Beggar's Haunt and Raven Hill. "
            .. "I travelled with Kiri for an hour...\", followed by what you wrote in your Diary that day.\n\n"
            .. "On the right page, every place you stayed has a snapshot of the map, with when, how "
            .. "long, and who was with you. Click a snapshot to open it large.\n\n"
            .. "Open it with the Book button in the Diary, Open as a book on a road day, or /rpf book.",
        action = function() return "Open the book", function() if RPF.Book then RPF.Book.Open() end end end },
    { id = "road-stays", version = "0.4.14", title = "Where you stayed, and with whom",
        body = "A day of your road now says where you stayed and for how long (\"Darkshire, Duskwood  45 min\"), "
            .. "who was with you there, and how long you spent with each person that day. Passing through a "
            .. "place for a minute or two doesn't count as a stay.\n\n"
            .. "Click a road map to open it large: drag it to move around, and use the mouse wheel to zoom in "
            .. "and out.",
        action = function() return "Open your Diary", function() UI.OpenWindow("diary") end end },
    { id = "road-map", version = "0.4.11", title = "Your road on the map",
        body = "Each day of your road now has a map. Open a \"Your road\" day in the Diary and click Map: a close "
            .. "up of where you went, with the path you walked drawn on it and a pin for each thing that happened "
            .. "(hover a pin to read it). Whole zone shows all of it. A day across several zones has a map for "
            .. "each.\n\n"
            .. "People are on your road too: \"Wrote Kiri into my Journal.\" when you add someone, and \"Ran into "
            .. "Kiri.\" when you come across someone from your Journal (at most once every two hours each). Their "
            .. "Journal page says when and where you met.\n\n"
            .. "The list of a day also shows where each thing happened.",
        action = function() return "Open your Diary", function() UI.OpenWindow("diary") end end },
    { id = "road", version = "0.4.9", title = "Your road",
        body = "Your Diary now keeps your road for you. As you play, RP Forge writes down, in your character's "
            .. "voice, the tasks you take on, see through or lay aside; places you set foot in for the first "
            .. "time; dungeons you venture into; the groups you join and who's in them; levels; falls; and rare finds.\n\n"
            .. "Each day gets a \"Your road\" row in the Diary, next to what you wrote yourself. Click it to "
            .. "read the day, and \"Write about this day\" to add your own entry for it. The Road button shows "
            .. "only your road, and the search finds things in it too.\n\n"
            .. "Turn it off with \"Keep my road\" at the top of the Diary.",
        action = function() return "Open your Diary", function() UI.OpenWindow("diary") end end },
    { id = "diary", version = "0.4.5", title = "Your Diary",
        body = "A Diary for each of your characters, at the top of the Journal. Write about your day: what your "
            .. "character did, who they met, what they made of it. Each entry gets the date and the place you're "
            .. "in, and is in character or out of character.\n\n"
            .. "An entry can be about your own character, or name people from your Journal. Their Journal page "
            .. "shows how many entries are about them, with a button to write a new one.\n\n"
            .. "Search your Diary, or show only IC, only OOC, or the entries about one person. Wrote it a day "
            .. "late? Move it to the day before with the arrows. /rpf diary starts a new entry.",
        action = function() return "Open your Diary", function() UI.OpenWindow("diary") end end },
    { id = "relationships", version = "0.4.4", title = "Relationships",
        body = "A new Relationships page in the Journal: your character and someone else, written down the way "
            .. "you'd plan it for a story. The other person can be someone in your Journal, or any name you "
            .. "type, NPCs included.\n\n"
            .. "Say what kind of relationship it is and whether they're family, and what each is to the other "
            .. "(\"Aldric is the mentor of Kiri\", \"Kiri is the student of Aldric\"). Set the opinion each "
            .. "shows of the other, from -5 Hatred to +5 Adoring.\n\n"
            .. "Turn on Advanced for what each really feels, how much it matters to each, and how honest each is. "
            .. "RP Forge points out when what someone shows hides what they feel. There's room for the "
            .. "relationship's story too.\n\n"
            .. "Open it from the Relationship button on someone's page.",
        action = function() return "Open Relationships", function() UI.OpenWindow("relationships") end end },
    { id = "journal-person", version = "0.4.2", title = "How you know them",
        body = "Everyone in your Journal now has a Journal side to their page, next to their profile. Click them "
            .. "on the People page, or switch between Profile and Journal at the top of their page.\n\n"
            .. "Note how your character knows them (stranger, friend, family, rival, foe and more) and how you "
            .. "know the player (RP partner, friend, guildmate, or someone to avoid). Write what your character "
            .. "knows about them, your own notes, tags, and their other characters.\n\n"
            .. "It also shows what the game can tell: whether they're in your guild and their rank, on your "
            .. "friends list, in your group, and which roleplay addon they use. Only you see any of it.",
        action = function() return "Open your Journal", function() UI.OpenWindow("people") end end },
    { id = "journal-people", version = "0.4.0", title = "Your Journal: people",
        body = "The start of the Journal: the people you meet and want to remember. The People page now lists only "
            .. "the people you add, so it's yours rather than everyone RP Forge has heard.\n\n"
            .. "Right-click someone (in the world, their portrait, their name in chat, or a message in the RP chat) "
            .. "and choose Add to Journal, or target them and type /rpf add. Inspect, in the same menus, opens "
            .. "anyone's profile.\n\n"
            .. "Each Journal is your character's own. More is coming: how you know them, what you did together, and "
            .. "your own road.",
        action = function() return "Open your Journal", function() UI.OpenWindow("people") end end },
    { id = "journal-nearby", version = "0.4.0", title = "When they're nearby",
        body = "When someone in your Journal comes near or joins your group, a small card pops up with when and "
            .. "where you last saw them. Click it to open their profile.\n\n"
            .. "At most once every half hour for each person. Turn it off at the top of the People page.",
        action = function() return "Open your Journal", function() UI.OpenWindow("people") end end },
    { id = "ooc-brackets", version = "0.3.38", title = "OOC, *actions* and emotes",
        body = "Text in single brackets, (like this), now counts as out of character, as well as ((double)). "
            .. "So does a whole line that starts with OOC, such as \"OOC: brb\" or \"[OOC] lag\". The RP chat "
            .. "dims it, and your accent leaves it alone.\n\n"
            .. "*Actions* between stars in what people say or yell now show in the emote colour.\n\n"
            .. "Game emotes work in the RP chat box: /kneel, /wave, /bow Name and the rest, and other game "
            .. "commands like /roll too.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "chat-mentions", version = "0.3.35", title = "Names and mentions",
        body = "Names of people in the RP chat now show in their colour: their roleplay name's colour, or their "
            .. "class colour.\n\n"
            .. "When someone says one of your names, it stands out, the message is marked, and a sound plays. "
            .. "While the RP chat is closed, the RP button gets a dot.\n\n"
            .. "Your names are your first name, your roleplay name and your nicknames. You can write your own "
            .. "list and pick the sound in Settings > Chat.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "chat-log", version = "0.3.35", title = "Message menu, chat log and Group only",
        body = "Right-click a message for a menu: copy it, see only that person's messages, see their "
            .. "conversation with whoever they had targeted, whisper them, or open their profile.\n\n"
            .. "The chat log shows one person's messages, or a few people's: \"+ Add person\" puts more in. It "
            .. "can search, and show what others said to them too. /rpf log Name opens it.\n\n"
            .. "\"Everyone\" in the RP chat's title switches to \"Group only\": just you and your party or raid.",
        action = function()
            return "Open the chat log", function() if RPF.ChatLog then RPF.ChatLog.Open() end end
        end },
    { id = "whats-new", version = "0.3.34", title = "What's new",
        body = "This panel. After an update it shows what was added since you last played, even if you skipped a "
            .. "few updates. Each item has a button that takes you to it.\n\n"
            .. "It waits until you're out of combat, and you can turn it off below. Open it any time with /rpf new "
            .. "or in Settings.",
        action = function() return "Open Settings", function() UI.OpenSettings("general") end end },
    { id = "accent-editor", version = "0.3.33", title = "Make your own accent",
        body = "Make an accent of your own: start empty, or copy one like Dwarven and change it.\n\n"
            .. "Each change says what you write and what it becomes, as a whole word or phrase (\"you\" becomes \"ye\"), "
            .. "a word ending (\"ing\" becomes \"in'\") or a word beginning, and from which strength it's used. "
            .. "Try it at the bottom shows the result while you edit.\n\n"
            .. "Your accents can be used by all your characters, whatever their race. Like the others, they only "
            .. "change your words while you're In Character.",
        action = function() return "Open the Voice tab", function() UI.OpenProfile("voice") end end },
    { id = "backgrounds-places", version = "0.3.32", title = "More banner backgrounds",
        body = "The banner on Home can show far more of the game's own pictures: places such as the Scarlet Crusade, "
            .. "the dungeons, raids and battlegrounds, and every class's talent art, as well as the race pictures.\n\n"
            .. "Only pictures your game has are listed.",
        action = function() return "Choose a background", function() UI.OpenWindow("backgrounds") end end },
    { id = "no-profile", version = "0.3.31", title = "New characters start without a profile",
        body = "A new character, or one without a profile, no longer takes over another character's profile. It "
            .. "has none until you make one or pick one, and others see only its name.\n\n"
            .. "If a character picked up the wrong profile before, choose \"No profile\" in the profile menu.",
        action = function() return "Open your profile", function() UI.OpenProfile() end end },
    { id = "whispers-window", version = "0.3.28", title = "A window for whispers",
        body = "Whispers can have their own window, with a tab for each person. New whispers put a small dot on the "
            .. "RP button by your chat, and a count in the RP chat's title.\n\n"
            .. "Type /w and a name, or /r to answer, in the RP chat or the Whispers window. Names you know are "
            .. "suggested as you type, first and last name.",
        action = function()
            if RPF.db.settings.chatWhispers then
                return "Open Whispers", function() if RPF.Whispers then RPF.Whispers.Show() end end
            end
            return "Turn on the Whispers window", function()
                RPF.db.settings.chatWhispers = true
                local chat = Chat()
                if chat and chat.UpdateMode then chat.UpdateMode() end
                if RPF.Whispers then RPF.Whispers.Show() end
            end
        end },
    { id = "chat-commands", version = "0.3.26", title = "Party, raid and a Chat tab",
        body = "With \"Party and raid in RP chat\" on, the RP chat shows your group's messages and you can write to "
            .. "them with /p and /ra, like the game's chat. The box stays on what you picked until you switch.\n\n"
            .. "Every chat setting is now together on the Chat tab in Settings, with a list of the commands.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "chat-copy-clear", version = "0.3.29", title = "Copy, links and clearing",
        body = "Right-click a message in the RP chat to copy it. Links in messages (items, spells, quests, players) "
            .. "can be clicked like in the game's chat.\n\n"
            .. "\"Clear\" in the RP chat's title empties the log, after one more click to be sure.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "typing-everywhere", version = "0.3.21", title = "Typing indicator everywhere",
        body = "\"Kiri is typing...\" now also works when you write in the game's own chat box (say, emote, party "
            .. "and raid). While the RP chat is closed, a small bar under your chat shows who's typing. Drag it "
            .. "to move it.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "accents-forever", version = "0.3.21", title = "Accents made for Forever",
        body = "Accents are for the races in the game, and only your faction's: Dwarven, Gnomish and Kaldorei, or "
            .. "Orcish, Trollish, Forsaken and Tauren. Your own race's are listed first; a toggle on the Voice tab "
            .. "shows the others.\n\n"
            .. "Accents change your words only while you're In Character, and you see them as you type.",
        action = function() return "Open the Voice tab", function() UI.OpenProfile("voice") end end },
    { id = "rp-button", version = "0.3.24", title = "RP button on your chat",
        body = "A small \"RP\" button above your General chat tab opens and closes the RP chat. It can be turned off "
            .. "on the Chat tab in Settings.",
        action = nil },
    { id = "accents", version = "0.3.13", title = "Accents",
        body = "Give your character an accent on the Voice tab of your profile, at Light, Medium or Strong. It "
            .. "changes what you say and yell from the RP chat, and the words in \"quotes\" when you emote. "
            .. "*Actions*, OOC and links are left alone, and capitals are kept.\n\n"
            .. "You see it as you type: each word changes once you finish it. Try it on the Voice tab shows "
            .. "your own text with the accent. The RP chat shows your accent above the box; click it to change it.",
        action = function() return "Open the Voice tab", function() UI.OpenProfile("voice") end end },
    { id = "typing-indicator", version = "0.3.11", title = "Typing indicator",
        body = "\"Kiri is typing...\" shows above the RP chat box while an RP Forge user near you writes, and goes "
            .. "away when they post or stop. They see the same when you type.\n\n"
            .. "It only goes to RP Forge users you can see or heard recently, and never in whispers. It can be "
            .. "turned off on the Chat tab in Settings.",
        action = function() return "Open chat settings", function() UI.OpenSettings("chat") end end },
    { id = "chat-targets", version = "0.3.5", title = "Who people are talking to",
        body = "The RP chat shows whom a message was aimed at: \"Kiri -> Bram says: ...\", with roleplay names "
            .. "when known. For other players this works when the game can see them (target, mouseover, group "
            .. "or nameplates).\n\n"
            .. "Messages in a row from the same person stay together under one name and portrait. Point at one "
            .. "to see its time.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "chat-typing-box", version = "0.3.3", title = "Writing in the RP chat",
        body = "Write straight into the box at the bottom of the RP chat. Start with /s, /e or /y to switch "
            .. "between Say, Emote and Yell, like the game's chat; the box takes that chat colour and stays on it.\n\n"
            .. "Enter sends and Shift+Enter starts a new line. Long posts are split between words into several "
            .. "messages marked (1/3), (2/3), (3/3), and a counter shows how many it will be.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "portrait-shape", version = "0.3.2", title = "Portrait shape",
        body = "Your portrait on Home can be round, in a thin ring of the theme's colour, or square, a close-up "
            .. "that fills the frame. Choose it in Settings > Appearance.",
        action = function() return "Open Appearance", function() UI.OpenSettings("appearance") end end },
    { id = "rp-chat", version = "0.3.0", title = "The RP chat window",
        body = "A chat window just for roleplay: Say, Emote and Yell from people nearby, without trade, guild "
            .. "or system messages. Your normal chat stays as it is.\n\n"
            .. "Each message shows the speaker's portrait, their roleplay name in its colour, and the time. "
            .. "Speech in emotes is coloured like Say. Pick game style (Kiri says: Well met.) or story style "
            .. "(Kiri: \"Well met.\") in Settings > Chat.\n\n"
            .. "Open it with /rpf chat, the RP button by your chat, or a key under Key Bindings > AddOns.",
        action = function() return "Open the RP chat", function() local chat = Chat() if chat then chat.Show() end end end },
    { id = "my-profile", version = "0.2.11", title = "See your profile as others do",
        body = "The Profile page in the side menu shows your own profile the way other players see it, with Edit "
            .. "profile and your profile switcher at the top.",
        action = function() return "Open your profile", function() UI.OpenWindow("myprofile") end end },
    { id = "people", version = "0.2.10", title = "Reading profiles",
        body = "Open anyone's roleplay profile: details, first impressions, traits, appearance, history and their "
            .. "theme tune. It works for profiles from RP Forge, Total RP 3, MyRolePlay and XRP, and keeps them for "
            .. "later, even when they're offline.\n\n"
            .. "Right-click someone and choose Inspect, or target them and type /rpf view.",
        action = function() return "Open People", function() UI.OpenWindow("people") end end },
    { id = "theme-tune", version = "0.2.9", title = "Theme tune",
        body = "Pick a song from the game's music as your character's theme tune, on the Persona tab. Choose... "
            .. "opens a searchable list of every track; Play previews it. Others can play it from your profile, "
            .. "in RP Forge or Total RP 3.",
        action = function() return "Open the Persona tab", function() UI.OpenProfile("persona") end end },
    { id = "traits", version = "0.2.6", title = "Traits",
        body = "Up to ten traits on the Traits tab, such as Brave or Cautious: your own or from a list of common "
            .. "pairs. They show as dots, like a tabletop character sheet: click a dot towards the side that fits "
            .. "your character.",
        action = function() return "Open the Traits tab", function() UI.OpenProfile("traits") end end },
    { id = "persona", version = "0.2.6", title = "Icon, name colour and first impressions",
        body = "On the Persona tab: a profile icon from the game's icons (search by name), a colour for your "
            .. "roleplay name (with your class colours to pick from), and up to five first impressions: what "
            .. "people notice about your character.\n\n"
            .. "Home shows your first impressions under your banner, and Total RP 3 users see them too.",
        action = function() return "Open the Persona tab", function() UI.OpenProfile("persona") end end },
    { id = "trp3-choice", version = "0.2.5", title = "Total RP 3: keep it or move over",
        body = "If you have Total RP 3, RP Forge asks once what you'd like: keep Total RP 3 for your profile (Home "
            .. "then shows it), or move your profiles into RP Forge. Moving copies them all and turns Total RP 3 "
            .. "off; its saved data is kept.\n\n"
            .. "Settings > General shows your choice, with Choose again.",
        action = function() return "Open Settings", function() UI.OpenSettings("general") end end },
    { id = "sharing", version = "0.2.4", title = "Profiles shared with other RP addons",
        body = "Players using Total RP 3, MyRolePlay or XRP see your RP Forge profile, and you see theirs.\n\n"
            .. "Player tooltips show their roleplay name, full title, status (In character, Looking for RP, Out "
            .. "of character) and what they're doing.",
        action = nil },
    { id = "home-banner", version = "0.2.1", title = "Your banner on Home",
        body = "Home opens with your character's banner: portrait, roleplay name, full title, race, class and "
            .. "guild, over a picture from the game. Change background picks another.\n\n"
            .. "Under it: your status (In character, Looking for RP, Out of character) and what you're doing "
            .. "right now. Click either to change it.",
        action = function() return "Open Home", function() UI.OpenWindow("home") end end },
    { id = "profiles", version = "0.2.0", title = "Your roleplay profile",
        body = "Write your character's profile: names and titles, nickname, pronouns, race, class, age, height, "
            .. "eyes, birthplace, home and house; your status, what you're doing and an OOC note; appearance and "
            .. "history. Everything saves as you type.\n\n"
            .. "Make as many profiles as you like, and copy, rename or delete them. All your characters can use "
            .. "them, and each remembers its own.",
        action = function() return "Open your profile", function() UI.OpenProfile() end end },
    { id = "bug-reports", version = "0.1.3", title = "Bug reports",
        body = "/rpf bug (or Report a bug on the About page) opens everything a bug report needs: versions, "
            .. "settings, other addons and recent errors. Copy it into the bug report form on GitHub.\n\n"
            .. "When something goes wrong, RP Forge says so once in chat.",
        action = function() return "Open a bug report", function() if RPF.OpenBugReport then RPF.OpenBugReport() end end end },
    { id = "minimap-button", version = "0.1.2", title = "Minimap button",
        body = "The anvil by your minimap opens RP Forge; right-click it for Settings. Drag it around the "
            .. "minimap, or hide it with /rpf minimap.",
        action = nil },
    { id = "window-and-themes", version = "0.1.2", title = "The RP Forge window and themes",
        body = "/rpf opens the RP Forge window, with a side menu for its pages. Drag it by the title bar; Escape "
            .. "closes it, and /rpf reset brings it back to the middle.\n\n"
            .. "Three looks: Parchment (warm paper and ink), Forge (charcoal and embers) and Arcane (slate blue "
            .. "and teal), in Settings > Appearance.",
        action = function() return "Choose a theme", function() UI.OpenSettings("appearance") end end },
    { id = "who-and-updates", version = "0.1.1", title = "Who's around, and updates",
        body = "/rpf who (or Who's around? on Home) lists the RP Forge users near you, in your guild and group, "
            .. "and their versions.\n\n"
            .. "When someone has a newer RP Forge, you're told once, so you know to update.",
        action = function() return "Who's around?", function() if SlashCmdList and SlashCmdList.RPFORGE then SlashCmdList.RPFORGE("who") end end end },
}

-- Versions ---------------------------------------------------------------------------------------------

-- "0.3.10" > "0.3.9": compare number by number.
local function Newer(a, b)
    local function Parts(v)
        local t = {}
        for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local pa, pb = Parts(a), Parts(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x > y end
    end
    return false
end
WhatsNew.Newer = Newer

local function Read()
    RPF.db.whatsNewRead = RPF.db.whatsNewRead or {}
    return RPF.db.whatsNewRead
end

-- Items not opened yet (only ones that came in after you installed RP Forge count).
function WhatsNew.UnreadCount()
    local read, count = Read(), 0
    local since = RPF.db.whatsNewSince
    for _, note in ipairs(WhatsNew.NOTES) do
        if not read[note.id] and (not since or Newer(note.version, since)) then count = count + 1 end
    end
    return count
end

-- Lines: the versions grouped by their first two numbers (0.3.38 is on the 0.3 line), each a milestone.
local LINE_NAMES = { ["0.1"] = "Foundation", ["0.2"] = "Profile & Persona", ["0.3"] = "Chat", ["0.4"] = "Journal",
    ["0.5"] = "Character", ["0.6"] = "Places & Triggers", ["0.7"] = "Items & Coins", ["0.8"] = "Blueprints", ["0.9"] = "Packs & Quests" }
local TAB_LINES = 4 -- this many of the newest lines get their own tab; the rest are under "Older"
local function Line(version) return tostring(version):match("^(%d+%.%d+)") or tostring(version) end
WhatsNew.Line = Line

-- Every line that has items, newest first.
local function Lines()
    local list, seen = {}, {}
    for _, note in ipairs(WhatsNew.NOTES) do
        local line = Line(note.version)
        if not seen[line] then
            seen[line] = true
            list[#list + 1] = line
        end
    end
    table.sort(list, function(a, b) return Newer(a, b) end)
    return list
end

-- The panel ----------------------------------------------------------------------------------------------

local panel
local shown = {}   -- the notes in the list now
local selected = 1

local function Paint()
    local read = Read()
    for i, row in ipairs(panel.rows) do
        local note = shown[row.index]
        if note then
            local isSelected = row.index == selected
            if isSelected then
                UI.Backdrop(row, "selected", "accent")
            elseif row:IsMouseOver() then
                UI.Backdrop(row, "panelAlt", "panelAlt")
            else
                row:SetBackdrop(nil)
            end
            UI.SetTextColor(row.label, isSelected and "accent" or "text")
            row.dot:SetShown(not read[note.id] and note.isNew)
        end
    end
end

local function Select(index)
    local note = shown[index]
    if not note then return end
    selected = index
    Read()[note.id] = true
    panel.title:SetText(note.title)
    panel.version:SetText("Added in " .. note.version)
    panel.body:SetText(note.body)
    local label, run
    if note.action then label, run = note.action() end
    panel.action:SetShown(label ~= nil)
    if label then
        panel.action.label:SetText(label)
        panel.action:SetWidth(math.max(150, panel.action.label:GetStringWidth() + 30))
        panel.action.run = run
    end
    panel.prev:SetEnabled(index > 1)
    panel.next:SetEnabled(index < #shown)
    panel.position:SetText(index .. " of " .. #shown)
    Paint()
    if panel.PaintTabs then panel.PaintTabs() end
    if WhatsNew.OnUnreadChanged then WhatsNew.OnUnreadChanged() end
end

local ROW_HEIGHT = 26

local function Build()
    panel = CreateFrame("Frame", "RPForgeWhatsNew", UIParent)
    panel:SetAllPoints(UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel.themeKey = UI.themeKey
    tinsert(UISpecialFrames, "RPForgeWhatsNew") -- Esc closes it
    local shade = panel:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.6)

    local box = UI.Panel(panel, "window", "accent")
    box:SetSize(820, 500)
    box:SetPoint("CENTER")
    box:EnableMouse(true)
    local scale = math.min(1, (UIParent:GetWidth() - 40) / 820, (UIParent:GetHeight() - 40) / 500)
    if scale > 0 then box:SetScale(scale) end

    local eyebrow = UI.Text(box, "WHAT'S NEW", 10, "accent")
    eyebrow:SetPoint("TOPLEFT", 28, -22)
    panel.heading = UI.Text(box, "", 20, "text")
    panel.heading:SetPoint("TOPLEFT", eyebrow, "BOTTOMLEFT", 0, -6)
    panel.sub = UI.Text(box, "", 11, "muted")
    panel.sub:SetPoint("TOPLEFT", panel.heading, "BOTTOMLEFT", 0, -6)
    local close = CreateFrame("Button", nil, box)
    close:SetSize(28, 28)
    close:SetPoint("TOPRIGHT", -8, -8)
    close.label = UI.Text(close, "X", 14, "muted", "CENTER")
    close.label:SetPoint("CENTER")
    close:SetScript("OnEnter", function(self) UI.SetTextColor(self.label, "bad") end)
    close:SetScript("OnLeave", function(self) UI.SetTextColor(self.label, "muted") end)
    close:SetScript("OnClick", function() panel:Hide() end)
    UI.Divider(box, -96, 28)

    -- Above the list: tabs for New (after an update), All, and each line (0.3, 0.2, 0.1 ...).
    panel.tabs = {}
    panel.tabArea = CreateFrame("Frame", nil, box)
    panel.tabArea:SetPoint("TOPLEFT", 28, -108)
    panel.tabArea:SetSize(250, 24)

    -- Left: the list, grouped by version.
    local list = UI.Panel(box, "panel", "border")
    list:SetPoint("TOPLEFT", 28, -138)
    list:SetPoint("BOTTOMLEFT", 28, 64)
    list:SetWidth(250)
    local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -14, 6)
    panel.listContent = CreateFrame("Frame", nil, scroll)
    panel.listContent:SetSize(226, 10)
    scroll:SetScrollChild(panel.listContent)
    UI.SkinScrollBar(scroll)
    panel.rows, panel.headers = {}, {}

    -- Right: the selected item.
    local right = CreateFrame("Frame", nil, box)
    right:SetPoint("TOPLEFT", box, "TOPLEFT", 302, -112)
    right:SetPoint("BOTTOMRIGHT", -28, 64)
    panel.title = UI.Text(right, "", 18, "accent")
    panel.title:SetPoint("TOPLEFT", 0, 0)
    panel.title:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    panel.title:SetJustifyH("LEFT")
    panel.version = UI.Text(right, "", 10, "muted")
    panel.version:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
    panel.body = UI.Text(right, "", 13, "text")
    panel.body:SetPoint("TOPLEFT", panel.version, "BOTTOMLEFT", 0, -16)
    panel.body:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    panel.body:SetJustifyH("LEFT")
    panel.body:SetSpacing(4)
    panel.action = UI.Button(right, "", 180, 30, "primary")
    panel.action:SetPoint("BOTTOMLEFT", 0, 0)
    panel.action:SetScript("OnClick", function(self)
        panel:Hide()
        if self.run then RPF.SafeCall("what's new", self.run) end
    end)

    -- Bottom: the toggle, stepping, closing.
    panel.auto = UI.Toggle(box, "Show this after updates", nil,
        function() return RPF.db.settings.whatsNewAuto ~= false end,
        function(on) RPF.db.settings.whatsNewAuto = on end)
    panel.auto:SetPoint("BOTTOMLEFT", 28, 22)
    panel.auto:SetWidth(220)
    local done = UI.Button(box, "Close", 90, 26, "primary")
    done:SetPoint("BOTTOMRIGHT", -28, 18)
    done:SetScript("OnClick", function() panel:Hide() end)
    panel.next = UI.Button(box, "Next", 80, 26)
    panel.next:SetPoint("RIGHT", done, "LEFT", -12, 0)
    panel.next:SetScript("OnClick", function() Select(selected + 1) end)
    panel.prev = UI.Button(box, "Previous", 80, 26)
    panel.prev:SetPoint("RIGHT", panel.next, "LEFT", -6, 0)
    panel.prev:SetScript("OnClick", function() Select(selected - 1) end)
    panel.position = UI.Text(box, "", 10, "muted", "RIGHT")
    panel.position:SetPoint("RIGHT", panel.prev, "LEFT", -12, 0)
end

-- Fill the list: notes newer than `since` are marked new and come first; with onlyNew, only those.
local function Fill(since, onlyNew, line)
    shown = {}
    local read = Read()
    local installedAt = RPF.db.whatsNewSince
    for _, note in ipairs(WhatsNew.NOTES) do
        local isNew = since == nil and true or Newer(note.version, since)
        if installedAt and not Newer(note.version, installedAt) then isNew = false end
        note.isNew = isNew and not read[note.id]
        if (isNew or not onlyNew) and (not line or Line(note.version) == line) then
            shown[#shown + 1] = note
        end
    end
    -- Newest version first (the list order breaks ties).
    local order = {}
    for i, note in ipairs(shown) do order[note] = i end
    table.sort(shown, function(a, b)
        if a.version ~= b.version then return Newer(a.version, b.version) end
        return order[a] < order[b]
    end)

    for _, row in ipairs(panel.rows) do row:Hide() end
    for _, header in ipairs(panel.headers) do header:Hide() end
    local y, lastVersion, headers = 0, nil, 0
    for i, note in ipairs(shown) do
        if note.version ~= lastVersion then
            lastVersion = note.version
            headers = headers + 1
            local header = panel.headers[headers]
            if not header then
                header = UI.Text(panel.listContent, "", 10, "muted")
                panel.headers[headers] = header
            end
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", 8, -y - 6)
            header:SetText("VERSION " .. note.version)
            header:Show()
            y = y + 24
        end
        local row = panel.rows[i]
        if not row then
            row = CreateFrame("Button", nil, panel.listContent, UI.BACKDROP_TEMPLATE)
            row:SetHeight(ROW_HEIGHT)
            row.dot = row:CreateTexture(nil, "OVERLAY")
            row.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
            row.dot:SetSize(7, 7)
            row.dot:SetPoint("LEFT", 8, 0)
            local a = UI.Color("accent")
            row.dot:SetVertexColor(a[1], a[2], a[3], 1)
            row.label = UI.Text(row, "", 12, "text")
            row.label:SetPoint("LEFT", 22, 0)
            row.label:SetPoint("RIGHT", -6, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            row:SetScript("OnEnter", Paint)
            row:SetScript("OnLeave", Paint)
            row:SetScript("OnClick", function(self) Select(self.index) end)
            panel.rows[i] = row
        end
        row.index = i
        row.label:SetText(note.title)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", panel.listContent, "RIGHT", 0, 0)
        row:Show()
        y = y + ROW_HEIGHT + 2
    end
    panel.listContent:SetHeight(math.max(10, y))
end

-- Open the panel. since: the version you came from (after an update), or nil for everything.
local view = { since = nil, tab = "all" } -- what the panel shows now

-- The first item not read yet in the list, or the first one.
local function FirstUnread()
    for i, note in ipairs(shown) do
        if note.isNew then return i end
    end
    return 1
end

local function PaintTabs()
    local olderPicked
    for _, line in ipairs(panel.older or {}) do if line == view.tab then olderPicked = line end end
    for _, tab in ipairs(panel.tabs) do
        local isOlder = tab.key == "older"
        tab.style = (tab.key == view.tab or (isOlder and olderPicked)) and "primary" or nil
        tab:Refresh()
        if isOlder then tab.label:SetText(olderPicked or "Older") end
        -- A dot on a line with items you haven't read (on Older: any of its lines).
        local unread, read = false, Read()
        for _, note in ipairs(WhatsNew.NOTES) do
            local line = Line(note.version)
            local onTab = tab.key == "all" or tab.key == "new" or line == tab.key
            if isOlder then
                for _, l in ipairs(panel.older or {}) do if l == line then onTab = true end end
            end
            if note.isNew and not read[note.id] and onTab then unread = true end
        end
        tab.dot:SetShown(unread and tab.key ~= "all")
    end
end

-- Switch tab: "new", "all" or a line ("0.3").
local function ShowTab(key)
    view.tab = key
    if key == "new" then
        Fill(view.since, true)
        if #shown == 0 then
            view.tab = "all"
            Fill(view.since, false)
        end
    elseif key == "all" then
        Fill(view.since, false)
    else
        Fill(view.since, false, key)
    end
    PaintTabs()
    Select(FirstUnread())
end
WhatsNew.ShowTab = function(key) if panel and panel:IsShown() then ShowTab(key) end end

local function BuildTabs(withNew)
    for _, tab in ipairs(panel.tabs) do tab:Hide() end
    local keys = {}
    if withNew then keys[#keys + 1] = "new" end
    keys[#keys + 1] = "all"
    -- The newest lines get a tab each; older ones go in one "Older" drop-down.
    panel.older = {}
    for i, line in ipairs(Lines()) do
        if i <= TAB_LINES then keys[#keys + 1] = line else panel.older[#panel.older + 1] = line end
    end
    if #panel.older > 0 then keys[#keys + 1] = "older" end
    local gap = 4
    local olderWidth = #panel.older > 0 and 64 or 0
    local plain = #keys - (olderWidth > 0 and 1 or 0)
    local width = math.floor((250 - olderWidth - gap * (#keys - 1)) / plain)
    local x = 0
    for i, key in ipairs(keys) do
        local tab = panel.tabs[i]
        if not tab then
            tab = UI.Button(panel.tabArea, "", width, 22)
            tab.dot = tab:CreateTexture(nil, "OVERLAY")
            tab.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
            tab.dot:SetSize(6, 6)
            tab.dot:SetPoint("TOPRIGHT", -4, -4)
            local a = UI.Color("accent")
            tab.dot:SetVertexColor(a[1], a[2], a[3], 1)
            tab:SetScript("OnClick", function(self)
                if self.key ~= "older" then return ShowTab(self.key) end
                local items, read = {}, Read()
                for _, line in ipairs(panel.older) do
                    local unread = false
                    for _, note in ipairs(WhatsNew.NOTES) do
                        if note.isNew and not read[note.id] and Line(note.version) == line then unread = true end
                    end
                    items[#items + 1] = { line .. (LINE_NAMES[line] and ("  " .. LINE_NAMES[line]) or "") .. (unread and "  (new)" or ""),
                        function() ShowTab(line) end, checked = view.tab == line }
                end
                UI.ShowMenu(self, items)
            end)
            tab:HookScript("OnEnter", function(self)
                if not self.tip then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.tip, 0.9, 0.9, 0.9, true)
                GameTooltip:Show()
            end)
            tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
            panel.tabs[i] = tab
        end
        tab.key = key
        local w = key == "older" and olderWidth or width
        tab:SetWidth(w)
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", panel.tabArea, "LEFT", x, 0)
        x = x + w + gap
        if key == "older" then
            tab.label:SetText("Older")
            tab.tip = "Earlier versions: " .. table.concat(panel.older, ", ") .. "."
        elseif key == "new" then
            tab.label:SetText("New")
            tab.tip = "What came since you last played."
        elseif key == "all" then
            tab.label:SetText("All")
            tab.tip = "Everything RP Forge can do."
        else
            tab.label:SetText(key)
            tab.tip = "Version " .. key .. (LINE_NAMES[key] and (": " .. LINE_NAMES[key]) or "")
        end
        tab:Show()
    end
end

-- Open the panel. since: the version you came from (after an update), or nil for everything.
function WhatsNew.Show(since)
    if panel and panel.themeKey ~= UI.themeKey then
        panel:Hide()
        panel = nil
    end
    if not panel then Build() end
    panel.PaintTabs = PaintTabs
    view.since = since
    -- After an update there's a New tab (unless everything is new: then All says it).
    local withNew = since ~= nil and since ~= "0"
    BuildTabs(withNew)
    Fill(since, since ~= nil)
    local count = #shown
    panel.heading:SetText("RP Forge " .. RPF.VERSION)
    if since == "0" then
        Fill(nil, false)
        count = #shown
        panel.sub:SetText("Everything RP Forge can do, newest first: " .. count .. " things to look at.")
    elseif since and count > 0 then
        panel.sub:SetText("Since you last played (" .. since .. "): " .. count .. (count == 1 and " new thing" or " new things") .. ".")
    else
        withNew = false
        BuildTabs(false)
        panel.sub:SetText("Everything RP Forge can do, newest first. Items with a dot are new to you.")
    end
    panel.auto:Refresh()
    panel:Show()
    ShowTab(withNew and "new" or "all")
end

function WhatsNew.Hide()
    if panel then panel:Hide() end
end

-- After an update ----------------------------------------------------------------------------------------

local pendingSince

RPF.Listen("UPDATED", function(previous)
    pendingSince = previous
end)

-- The version you started from: items up to it are never "new". A fresh install starts at its own
-- version (nothing pops up). The first update that has What's new starts at the beginning ("0"), so the
-- whole list is new. Each later update starts at the version you came from, so what you didn't open from
-- before stops counting as new. (UPDATED comes just before DATA_READY.)
local BEGINNING = "0"
RPF.Listen("DATA_READY", function()
    if not RPF.db.whatsNewSince then
        if pendingSince then pendingSince = BEGINNING end
        RPF.db.whatsNewSince = pendingSince or RPF.VERSION
    elseif pendingSince then
        RPF.db.whatsNewSince = pendingSince
    end
end)

local waitingForCombat = false
local function ShowPending()
    if not pendingSince or RPF.db.settings.whatsNewAuto == false then return end
    local hasNew = false
    for _, note in ipairs(WhatsNew.NOTES) do
        if Newer(note.version, pendingSince) then hasNew = true end
    end
    if not hasNew then
        pendingSince = nil
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        waitingForCombat = true
        return
    end
    local since = pendingSince
    pendingSince = nil
    WhatsNew.Show(since)
end

RPF.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then C_Timer.After(4, ShowPending) end
end)
RPF.OnEvent("PLAYER_REGEN_ENABLED", function()
    if waitingForCombat then
        waitingForCombat = false
        C_Timer.After(2, ShowPending)
    end
end)

RPF.AddCommand("new", "Show what's new in RP Forge", function() WhatsNew.Show() end)
