# Changelog

All notable changes to RP Forge are listed here. Versions follow [Semantic Versioning](https://semver.org).

## [0.10.11] - Unreleased

### Fixed
- Errors in party, raid and whisper chat during boss fights and in instances, where the game hides who is
  speaking. Those lines now show in the RP chat when only the speaker's character is hidden; when their name or
  words are hidden too, the line stays in the game's own chat window only.

## [0.10.10] - 2026-12-29

### Added
- **Letters, books, documents, posters and maps can be read.** Right-click one in your bag (or pick Read) to
  open it on a page. On your own, **Write on it** (in the bag's menu, or in Forge > Items) to write its pages:
  a book has up to 8 pages, letters and documents 2, posters and maps 1, each up to 1000 letters.
- **Written in a language.** Pick one of your languages for it: readers see the words they know (at their
  fluency, the same ones as in speech) and the rest in the language, and reading it teaches them a little.
  You always read your own.
- **Sealed letters.** Write a character's name under Sealed for: only they can break the wax seal and read it.
  Once broken, it stays broken, and the tooltip says so.
- **Maps with a spot.** Mark where you stand or pick the spot on the map, add a note, and the map shows that
  zone with your mark. Click it to open it large.
- What's written goes along when you give, trade, sell or pack the item. Giving a long book takes a little
  while (up to about a minute), and players need this version to receive one.

## [0.10.9] - 2026-12-28

### Changed
- **Lessons feel like teaching.** The teacher picks the word to guess from a few, each shown with what it is in
  the language (or lets RP Forge surprise the student). While the student guesses, the teacher sees the word,
  the four meanings they're choosing from, and the right answer in green. Then both see what was picked and
  whether it was right, and the last few words of the lesson.

### Fixed
- The lesson window's End lesson button sat on top of the word choices. The window is taller now.

## [0.10.8] - 2026-12-28

### Fixed
- **Full immersion** wouldn't tick while Languages were off. Its switch now shows what you chose, and turning it
  on turns Languages back on too. Settings > IC languages says when Languages are off.

## [0.10.7] - 2026-12-28

### Fixed
- **+ Add a language** could miss languages near the end of the alphabet, such as Thalassian: the list was
  taller than the screen. Long menus now wrap into columns.
- A language you'd only just started to pick up by hearing (under 1%) was on neither list. It can be added now.

## [0.10.6] - 2026-12-28

### Changed
- **Settings > IC languages**: the language options moved here from the profile's Languages tab, so they
  never get pushed away by a long list: Languages on, the chats you speak your language in, the game's chat
  box, learning by hearing, tag colours, and full immersion with the chats it scrambles. The Languages tab
  keeps your languages, with a **Settings...** button.

### Fixed
- Profile > Languages: the Unlearn button was cut off at the right edge.

## [0.10.5] - 2026-12-28

### Fixed
- Profile > Languages scrolls: with many languages the list and the switches below it no longer run out of
  the window. All your languages are listed there now (up to 40), not just the first 10.

### Changed
- **+ Add a language** (and `/rpf lang add <name>` without a number) adds it at 1% (A few words) instead of 100%: learn it by hearing or in lessons, or drag
  its slider to set how well your character knows it.

## [0.10.4] - 2026-12-28

Languages part 5: lessons.

### Added
- **Teach a language.** If you're Fluent (75%+) in a language, offer your target a 30-minute lesson: right-click
  a player and pick "Teach Thalassian", click **Teach my target...** on Profile > Languages, or type
  `/rpf teach <language>`. They get a window to say yes or not now.
- **During a lesson** a small window shows who you're with and the time left:
  - what the teacher says in the language counts about four times as much as ordinary hearing;
  - the teacher can **give a word to guess**: the student sees it in the language and picks its meaning from
    four. A right answer gives 1%, and the teacher sees how they did.
- **Limits**: up to 10% a day from each teacher in each language, and never past the teacher's own fluency.
  Either of you can end the lesson.

## [0.10.3] - 2026-12-28

Languages part 4: full immersion.

### Added
- **Full immersion** (off at first; Profile > Languages): what other players say in a language you don't
  fully know is scrambled, the way the game scrambles a language you don't speak. That includes Common, so a
  High Elf with 1% Common sees almost nothing of it, and reads more as fluency grows. At 100% it's untouched.
- **Choose the chats it works in**: Say, Yell and Emote at first, so party and raid chat stay readable. It's
  separate from the chats you speak your language in.
- *Actions* and (OOC) always stay readable, and in an emote only the "quoted" words are scrambled. Works in
  both the RP chat and the game's chat window. You still learn from what you hear while it's scrambled.

## [0.10.2] - 2026-12-28

Languages part 3: understanding and fluency.

### Added
- **Fluency decides how much you understand.** At 50% you read about half the words of a line in that
  language, the rest stays in the language; always the same words at the same fluency, and more as it grows.
  At 100% you read all of it. One number for each language, on each profile, decides both how much you
  understand and how much of it you speak.
- **Ranks**: Unknown, A few words, Basics, Conversational, Fluent, Native, shown next to each language on
  Profile > Languages (point at one for what it means).
- **Learn by hearing**: every word you hear in a language teaches you a little, at most 3% a day for each
  language. RP Forge and Glyphic languages count, and so does the game's own speech: plain lines from other
  players are in their everyday tongue, so a High Elf who doesn't know Common slowly learns it. Turn it off on
  Profile > Languages.

### Fixed
- Profile > Languages: the chats and switches now sit right under your languages instead of at the bottom,
  and the explanation no longer runs off the window.

## [0.10.1] - 2026-12-28

Languages part 2: speaking.

### Added
- **Speak a language.** While In Character, what you say in the RP chat box is spoken in your language:
  "[Thalassian] Fandu lo neph'o". *Actions*, (OOC) and links stay as you wrote them; in an emote only the
  "quoted" words change. Pick the language above the RP chat box ("Speaking: ..."), or /rpf lang.
- **Your languages come from your profile's race**, not your game race: a High Elf profile speaks Thalassian
  (and no Common) even on a Skyborne. Each profile has its own.
- **Profile > Languages**, a new tab: add languages (the peoples' first, then creatures and other tongues),
  set each one's fluency, choose your mother tongue, or go back to your race's. **Unlearn** keeps a language
  with its fluency but takes it out of the list you speak from; **Learn** brings it back. /rpf lang does the
  same from chat.
- **Languages on/off**: one switch for the whole system, at the top of the language menu above the RP chat box
  (or /rpf lang on|off). Off, you speak plainly and others' lines show just as they were sent.
- **Coloured language tags**: [Thalassian], [Dwarven]... show in their own colour in the RP chat and the game's
  chat window, whether or not you understand them (Glyphic's palette). Change a colour with the swatch on
  Profile > Languages (right-click for the default), or turn colours off there. Only you see your colours.
- **Choose where you speak it**: Profile > Languages, "Speak your language in": Say, Yell, Emote, Party, Raid,
  Whispers and Guild (off at first). In a chat you untick, what you write stays plain.

### Changed
- Accents and languages work while you are In Character **or Looking for RP**, and with **Keep Total RP 3**
  they follow your Total RP 3 status (before, only RP Forge's own status counted).
- **Total RP 3 users** (no RP Forge profile, their profile is in Total RP 3) get accents and languages too: the
  profile page shows the Voice and Languages tabs, kept for each character, and the languages come from the
  race in Total RP 3. Before, accents couldn't be chosen without an RP Forge profile.
- **RP Forge users who know the language read your words**, in the RP chat and the game's chat window; others
  see the language. **Long lines work**: the words go along in parts, so a post of any length can be read
  (Glyphic loses lines over about 110 letters). Glyphic users can read your short lines, and you
  can read theirs.
- **The game's chat box** speaks your language too (say, yell, emote, party, raid, whispers). If Glyphic is
  still on, RP Forge leaves the game's chat box to it, so nothing is translated twice.

## [0.10.0] - 2026-12-28

Languages part 1: the engine and new accents. RP Forge's languages and accents are built on Glyphic by
JesseMods (MIT licence, see CREDITS.md).

### Added
- **New accents** from Glyphic: Gilnean, Kul Tiran, Draenei, Goblin, Vrykul and Pirate, and Glyphic's Dwarven,
  Orcish and Troll, which now add the odd flourish at the end of a line ("...aye", "Lok'tar!").
- The language engine behind the coming languages: 66 languages, with Blizzard's own word lists for the
  playable races. Nothing uses it yet; speaking languages comes next.

### Changed
- Dwarven, Orcish and Trollish are now Glyphic's. If you chose one, your profile moves to it by itself.
  Gnomish, Kaldorei, Forsaken, Tauren and the accents you made yourself stay as they are.
- Accents never change `*actions*`, (OOC) or links, as before; Vrykul and Pirate can be chosen by anyone.

## [0.9.4] - 2026-12-28

### Fixed
- With **Keep Total RP 3**, your status frame showed "Out of character" while you were looking for RP or in
  character. It now shows your Total RP 3 status and glances, the same as Home.
- **Looking for RP** now counts as in character on the status frames.
- Your target's **glances** didn't show on the target frame until you opened their profile. Targeting someone
  now asks for them.
- The Journal's **"is nearby"** card kept popping up for people you'd been grouped with for hours. People in
  your group don't get it any more, and a login or /reload no longer says your whole group "joined" again.

## [0.9.3] - 2026-12-09

Packs & Quests part 4: NPCs and Wanted bounties.

### Added
- **World > NPCs** (/rpf npc saves your target): the people of your stories. A **game NPC** you target (matched by
  its NPC id), or an NPC **of your own** that you or someone else plays (matched by who plays them). Each has a
  name, a title, a few words, a home place, and where they were last seen (targeting them updates it, on a map).
- **Wanted bounties** (Character > Bounties, + Wanted, or Wanted bounty on an NPC): a bounty on an NPC or a player,
  to **find** them, **defeat** them or **bring them in**. Its quest is made for you, with a reward and a deadline
  like any bounty, and the NPC goes along with it.
- A game NPC that dies while you target it (you or your group got it) counts as defeated, and so does a player you
  beat in a duel. What can't be seen is **reported done** in the quest log, and the one who gave you the quest or
  bounty is asked to **confirm** it.
- A player who is wanted is told (out of character) and can say no, which calls the bounty off and returns the reward.
- New blueprint nodes: **Meet someone**, **Defeat someone**, **Targeting them?**, **Reported done** and **Ask them to
  confirm**. NPCs travel with the quests that use them, and in packs.
- Roleplay only: rewards are RP coins, never real gold or items.

### Fixed
- The RP chat box dropped digits at the start or end of a line with spaces in it: "15 sec" was sent as "5 sec".
- RP Forge's hidden channel could take **/1** when it joined before General, pushing General to another number.
  It now waits for the game's channels (General, Trade, LocalDefense, LookingForGroup) and never takes /1. If /1 is
  empty because General was pushed off, RP Forge says how to put it back (/leave the number, then /join General) and
  joins its own channel right after. **/rpf channel** lists your channel numbers and RP Forge's, and joins it now
  when it can.

## [0.9.2] - 2026-12-08

Packs & Quests part 3: bounties and contracts.

### Added
- **Bounties**: offer one of your quests to the player you target (Forge > Quest maker, Offer as a bounty), with a
  **reward** in RP coins and, for a **contract**, a deadline (1 hour, 1 day or 1 week).
- They see the reward and the deadline before they take it on. A bounty stays linked: their steps come back to you,
  and when they complete it the reward is offered to them through RP Forge giving (they accept it like a gift).
- The reward is **set aside** from your RP coins while the bounty runs, and comes back if it's declined, failed,
  given up, called off, not answered, or the deadline passes. A contract past its deadline fails on their side.
- **Character > Bounties** (/rpf bounties): the bounties you offered (how they're doing, call one off, offer the reward
  again) and the ones you took. The quest log shows a taken bounty's reward and deadline.
- Roleplay only: rewards are RP coins, never real gold or items.

### Changed
- **Inventory** is one window: your gear on the left and your bag on the right, with one border and one close
  button, moved as one. /rpf bag and /rpf gear still open one on its own; its My gear / My bag button makes it
  the inventory.
- Prefer them apart? Settings > General > **Inventory in one window** (on to start): off, Inventory opens your gear
  and bag as two windows you can move apart, and their My gear / My bag buttons open each other.

## [0.9.1] - 2026-12-07

Packs & Quests part 2: quests.

### Added
- **Quests** (Forge > Quest maker): a name, a few words about it, and up to six steps. What happens is built from
  **blueprints that belong to the quest** (+ A blueprint: when it starts, at a step, or when it's completed).
- New nodes: **Quest started**, **Step reached** and **Quest completed** (starts), **On the step?** (a check),
  **Start a quest**, **Complete this step**, **Complete the quest**, **Fail the quest** and **Give a reward**
  (RP coins). A quest's blueprints only listen while you're on it: Arrive at a place does nothing before.
- Any blueprint can start a quest: a letter that starts one when it's read, for example.
- **Give a quest** to the player you target: they see what it is and take it on or not. They get their own
  copy, with the items and effects its blueprints use, and keep it. Your places stay yours ("any Tavern" goes).
- **Quest log** (Character > Quests, /rpf quests): the quests you're on with the step you're at, the ones you
  completed, failed or gave up. Start them over, give them up, or give them on. Quests go on your road.
- **Packs** can hold quests, with the places their blueprints use.

### Changed
- **Inventory** (Character, or /rpf inventory) takes the place of My bag and My gear in the side menu:
  it opens your bag and your gear together, and closes both. /rpf bag and /rpf gear still open one.
- The side menu scrolls (mouse wheel) when there are more entries than fit in the window.
- What's New: the four newest versions keep their tabs; older ones (0.1 to 0.5) are in an **Older**
  drop-down, so the row of tabs isn't crowded.

## [0.9.0] - 2026-12-07

Packs & Quests part 1: packs.

### Added
- **Packs** (Forge > Packs, /rpf packs): bundle what you made to share it. Name a pack, write a few words
  about it, and pick what goes in: **items** (with their workflows), **effects**, **places** (with their
  shops: places can be shared at last), **rules** and **blueprints**. Rules and blueprints that use a place
  in the pack point at it on the other side too.
- Share a pack as a **code** (Copy its code: one line to paste anywhere) or **send it** to the player you
  target.
- **Add a pack** with Paste a code, or when someone sends you one: you see what's inside and who made it
  before anything is added. Added packs are listed with who made them; switch one **off** (its rules,
  blueprints and shops stop) or **remove** it (what it added goes; items you carry stay). A newer version
  from the same maker replaces the old one. A pack's effects work without taking your saved effect slots.
- Packs only hold RP Forge things, which only do what RP Forge offers: roleplay only, no game items or gold.

## [0.8.3] - 2026-12-06

Blueprints part 3: blueprints that belong to things.

### Added
- **Item workflows**: a **Workflow** tab in the item maker lists the blueprints that start when the item is
  used, opens them, and makes new ones (the first takes what using it does). They're part of the item and
  go with it when you give, trade or sell it, like TRP3 Extended's workflows.
- Forge > Blueprints shows **Free-standing** blueprints (places, emotes...) and **Item workflows** apart.
- **Container nodes**: **Is it locked?** (a check), **Unlock it**, **Lock it** and **Open it** act on the
  container that was used. With a workflow, right-clicking a container runs it instead of the key: a lock
  pick and a skill check, a riddle, anything. Shift-click still gives its menu (to throw it away).
- **Fold** a group in the node list by clicking its name.
- **Duplicate** a node (right-click its title): a copy with the same settings.
- **Notes**: words on the canvas, to explain your blueprint.
- **What to check**: the editor and the Blueprints page say what may be wrong: no start, a start joined to
  nothing, a node never reached, an If without a check, an item or place that's gone.

## [0.8.2] - 2026-12-06

Blueprints part 2: more nodes, and Open as blueprint.

### Added
- New nodes:
  - **Random chance** (yes N% of the time).
  - **Only once** (goes on the first time; changing the blueprint lets it happen again).
  - **Every Nth time**.
  - **Wait** (then goes on after a number of seconds).
  - **Skill check**: rolls d20 + your bonus from your sheet in the dice roller, for all to see, then goes
    on by **Pass** or **Fail** against the number you set.
  - **Make an effect**, right on the node: a name, how many minutes, and an ability it raises or lowers.
  - **Message on screen** (big words only you see) and **Play a sound**.
- **Open as blueprint** on an item's Words and use tab: what using it does becomes nodes to build on (and
  leaves the item's simple settings, so nothing happens twice). Then the button opens its blueprint.
- **Open as blueprint** on a rule: its When becomes a start, its Ifs checks into an If (two joined with
  And; "don't have" with Not), its Thens happen on Yes. The rule is switched off.

### Fixed
- The blueprint editor's list of nodes ran past the bottom of the window: it scrolls now, with a scroll bar
  (drag it, or click along it) and the mouse wheel.

## [0.8.1] - 2026-12-06

### Added
- **An item's blueprint travels with it.** A blueprint that starts with "Item used" for an item is part of
  that item now: giving, trading or selling the item sends it along, and the one who gets it gets the
  blueprint too, switched on, for their copy. Using it does what it did for you: other items it gives come
  with it, and effects you made keep what they do. Its other starts (places) stay with you.
- Tooltips say **"Use: does something special (a blueprint)"** for such items, also in offers, trades and
  shops. Received blueprints show in Forge > Blueprints with who they came from.

## [0.8.0] - 2026-12-06

Blueprints part 1: the editor and the engine.

### Added
- **Blueprints** (Forge > Blueprints): a canvas where you put **nodes** and join them with **wires**. White
  wires say what happens next; gold wires carry a yes or no. Drag a node by its title; drag from a dot on
  the right of one node to a dot on the left of another to join them; right-click a dot to unjoin it, a
  title to delete the node. Drag the background to look around, and use the mouse wheel to zoom.
- **Starts**: an item is used, arriving at a place, leaving it, staying there a number of minutes, an
  emote there. Place starts can wait a while before they happen again; staying happens once a visit.
- **Checks** (yes or no): in character, has an effect, has an item, health below, time of day.
- **Logic**: If (goes on by Yes or No), And, Or, Not.
- **Actions**: add or remove an effect, heal, take damage, give or take an item (how many), a line in your
  RP chat, a line on your road. Each setting is right on the node.
- An item a blueprint starts from **can be used** (right-click it in your bag), even if it does nothing
  itself; used-up items still go down by one.
- Blueprints can be switched off. A loop of wires stops after a while instead of running forever.
- Blueprints only do what RP Forge offers (no typed code), only to your own character, and never with your
  real items, gold or the game's chat.

## [0.7.12] - 2026-12-06

### Fixed
- In the item maker, the "Heals" label sat on top of the "When used" label. Each now sits over its own
  box, and the Use line says to right-click the item in your bag.

## [0.7.11] - 2026-12-06

### Fixed
- Giving only RP coins (no item) gave an error for the giver when the other player accepted, and the coins
  didn't go. They do now.

## [0.7.10] - 2026-12-06

### Fixed
- An effect someone took off stayed on their target frame and profile for you. Their effects now follow
  what they have right now; a new one shows by name at once, and its icon and what it does follow
  shortly after.

## [0.7.9] - 2026-12-06

### Fixed
- The stand window's "Open my stand" ran past its edge, and the stand and shop windows were always as
  tall as twelve items: they now fit what's on them.

## [0.7.8] - 2026-12-06

Items & Coins part 5: stands and shops.

### Added
- **Your stand** (My stand in your bag, or /rpf stand): give it a name, right-click items in your bag to
  put them up (up to twelve, at their RP price), click one to set its price, right-click to take it off,
  and tick **Open my stand**. While it's open and you're online, others can **Browse their stand** from
  your frame and buy with RP coins, straight from your bag; you get the RP coins. Their coins are set
  aside when they buy and come back if the sale doesn't go through (sold out, the price changed, closed).
- **Shops at your places** (the **Shop** button on a place): put any of your items in it with a price. While
  you're at that place, a **Shop** button shows on your screen; buy with your RP coins.
- One shop window for both, with each item's tooltip, price and what's left.
- Roleplay only: the shop and stand windows say that no game gold or items change hands.

### Fixed
- The bag window's buttons overlapped its title, and its help lines ran into each other: the buttons now
  have their own row (Trade, My gear, My stand, Make items) and the lines have room.

## [0.7.7] - 2026-12-06

### Added
- **Trading**, like the game's trade window but for RP Forge items and RP coins only: target another RP
  Forge user and click **Trade** in your bag (or **Trade** in their frame's menu, or /rpf trade). They
  open it or decline. Each side puts in up to **six** items (right-click them in your bag; click one in the
  trade to take it out) and some **RP coins**. Both **accept**, then you swap. Any change on either side
  clears both accepts; you can't accept without room in your bag for what you'd get; and if something
  you put in has left your bag by then, the trade is called off and nothing moves.
- Giving stays for a quick one-way gift.
- Roleplay only: the trade window says, in large letters, that no game gold or items change hands.

## [0.7.6] - 2026-12-06

Items & Coins part 4b: item links and seeing gear.

### Added
- **Item links**: while typing in the RP chat or the game's chat box, shift-click an item in your bag to
  put **[RP item: Mug of Ale]** in what you write. Everyone can read it; in the RP chat, RP Forge users see
  it as a link in the item's quality colour, and hovering it shows the item (the first time, RP Forge asks
  the person who linked it).
- **See what someone wears**: the **Gear** button on their profile, or **See their gear** in your target's
  frame menu, asks them and opens the gear window with their gear and Armor (look only).
- **Others can see my gear** in your gear window (on to start): turn it off and others are told you don't
  share it.

## [0.7.5] - 2026-12-06

Items & Coins part 4: giving and RP coins.

### Added
- **Give items** to another RP Forge user: target them, shift-click the item in your bag and pick
  **Give to ...** (the whole stack, or one). They see what it is, with its tooltip, and **accept or
  decline**; only then does it leave your bag and go into theirs. An offer that isn't answered goes away
  after two minutes. Containers are given empty.
- What you give **looks and works the same** for them: its icon, words, stats and what using it does
  (the effect it gives comes along), with **<Made by you>** in its tooltip, like a crafted item. Giving the
  same item again doesn't make a second copy of it.
- **RP coins**: gold, silver and copper at the bottom of your bag. Click them to **set your RP coins**
  (they're yours to decide) or to **give some** to the player you target, the same way as items.
- Items can have an **RP price** (Words and use tab), shown in the tooltip, for the shops to come.
- **Roleplay only**: no game gold or items ever change hands. The offer window, the coins and the coins
  window all say so.

### Changed
- A locked container **stays unlocked** once you unlock it with its key (right-click it, or shift-click:
  Unlock it with ...), and you can **lock it again** with the key. Only the item set as its key in the maker
  works. A new or received container starts locked.

### Fixed
- A locked container could only be thrown away by shift-clicking; right-clicking it now shows its menu
  (unlock, or throw it away) too.

## [0.7.4] - 2026-12-05

Items & Coins part 3: bags and containers.

### Added
- **Bags**: an item can be a bag (Forge > Items, the new **Container** tab, up to 20 slots). Your bag
  window has four **bag slots** at the top: right-click a bag in your bag (or pick it up and click a bag
  slot) and its slots are added to your bag. Click it in its bag slot to take it out again, once it's
  empty. Tooltips say "8 Slot Bag", like the game's.
- **Containers you open**: a lockbox, a letter case, a quiver (up to 16 slots). It stays one item in your
  bag and holds its own things: right-click it to open it, click to take something out, pick something up
  in your bag and click the container to put it in. It can hold **only one group** of kinds (only writing,
  only goods...) and it can be **locked** with a key item: it only opens while you carry the key (one
  inside it doesn't count). No containers inside containers; containers don't stack and aren't worn.
- Things inside containers count as carried for rules ("if I have the item"); rules only take items
  that aren't inside a container.

### Changed
- **Effects** has a side menu entry under **Forge** (it opens the effects window), and **Rules** moved
  from World to Forge.

## [0.7.3] - 2026-12-05

### Changed
- **My bag** and **My gear** in the side menu under Character: each opens its window beside the RP Forge
  window (click again to close it).
- **Items** moved to a new **Forge** section, for making things.
- More max health from gear or an effect **adds to your health too**, like Stamina in the game: put on
  a +5 Health helm and 20 / 20 becomes 25 / 25. Less max health only keeps your health within the new
  max (take it off: 25 / 25 becomes 20 / 20, but 18 / 25 stays 18 / 20).

## [0.7.2] - 2026-12-05

### Added
- Gear has a **type**: Cloth, Leather, Mail or Plate for armor; Sword, Axe, Mace, Dagger, Fist Weapon,
  Wand, Thrown, Staff, Polearm, Bow, Crossbow or Gun for weapons; Book, Orb, Lantern, Torch or Instrument
  held in the off hand. Only the types that go where it's worn can be picked (a dagger is one-hand, a staff
  two-hand), and picking one makes the item an Armor or Weapon.

### Changed
- Item tooltips read like the game's: the name, **RP Forge Item** where the game says Soulbound, where
  it's worn and its type ("Head   Plate"), damage ("1d8 Slashing Damage"), "2 Armor", "+1 Strength",
  "+5 Health", green "Equip: +2 Perception." and "Use:" lines, then its words in gold.

## [0.7.1] - 2026-12-05

Items & Coins part 2: RP gear.

### Added
- **RP gear** (/rpf gear, or My gear on your sheet and bag): an equipment window laid out like the
  character pane: head, neck, shoulders, back, chest, shirt, tabard, wrists, hands, waist, legs, feet,
  two rings, two trinkets, main hand and off hand. Right-click an item in your bag to wear it (or pick it
  up and click a slot); right-click it in your gear to take it off. Rings and trinkets fill either of their
  two slots; a two-hand weapon takes both hands.
- Items get a **When worn** tab: what it's worn as (head to feet, ring, one-hand, two-hand, shield...)
  and what it gives while worn: **armor**, ability bonuses, a skill bonus, max health, and for weapons
  **damage** (like 1d8 slashing) with Strength or Dexterity. Tooltips show it, like the game's.
- Worn gear adds to your **sheet** (abilities, skills), your **max health**, and a new **Armor** on the
  sheet: 10 + your Dexterity modifier + your gear's armor.
- **Attack** buttons in the equipment window for the weapons in your hands: rolls to hit (1d20 + ability
  + proficiency), then the damage (its dice + ability), in the dice roller.
- RP gear is roleplay only: it has nothing to do with your real equipment, and the window says so.

## [0.7.0] - 2026-12-05

Items & Coins part 1: items and your bag.

### Added
- **Items** (Character > Items, /rpf items): make your own items for roleplay. Each has a name, an icon
  from the game's icons, a quality colour (poor to legendary), a kind (food and drink, gear, writing,
  goods, keepsakes: 27 kinds from herb to wanted poster, or **your own kind**, typed in), words shown
  in its tooltip, and how many fit in a stack. Say what **using it**
  does: an effect (a ready-made or saved one), healing, a line in your RP chat, a line on your road,
  and whether it's used up. Your items are for all your characters.
- **Your bag** (/rpf bag, or My bag on the Items page): 32 slots for each character. Put items in from
  the Items page. Right-click to use; click to pick up and click a slot to put it down (onto the same
  item's stack, or swap); shift-click to split a stack or throw it away. Tooltips look like the game's.
- **Rules and items**: "If I have / don't have the item", and "Then give me / take the item". For
  example: stay at any Market for 5 minutes and get Fresh Bread.
- **Roleplay only**: RP Forge items are made up for your stories. They are not game items, have no gold
  value, and are never traded for gold; RP Forge never touches your real items, the trade window, mail,
  the auction house or your money. Every item's tooltip, the bag and the Items page say so.
- **/rpf mentions** says which names the RP chat pings you for, and why it last did (which word, in
  which message), to help track down a ping that shouldn't have happened.

### Changed
- In the RP chat, a roleplay name without a colour of its own now shows in the person's **class colour**
  instead of white. Names with their own colour keep it.

## [0.6.10] - 2026-12-05

### Added
- Status frames show the **status** after the name: "Ashe Voss - In character" (Out of character,
  Looking for RP, Storyteller), in its colour, for you and your target.
- Status frames show **first impressions** as small icons under the health bar; hover one to read it.
  Turn them off with "Show first impressions" (right-click a frame, or Frame on your sheet).
- **Left-click** a status frame to open the profile: yours, or your target's. (Dragging still moves it.)
- Tooltips show **which roleplay addons someone uses**, with versions: "TRP3 2.9 x RP Forge 0.6.10",
  "Kinship 1.2", "RP Forge 0.6.10". A person's Journal page says it too.
- When Total RP 3 (or another roleplay addon) sends your profile, RP Forge now **adds itself to the
  addons your profile lists**, so others can see you use both, and RP Forge users nearby find each other
  (dice, health, effects) even when Total RP 3 is the one sending.

### Changed
- Right-clicking **your target's frame** gives its own menu: open their profile, **hide my target's
  frame**, first impressions, put them back. Your own frame's menu keeps your status choices. Turn the
  target's frame back on from your frame's menu, Frame on your sheet, or /rpf status target.

## [0.6.9] - 2026-12-05

Places & Triggers part 4: seeing your places.

### Added
- **Your places on your road's maps**: small gold diamonds on the maps in the Diary, the book and the
  large map (hover one for its name, kind, size and rules). They're drawn under your road's dots.
- **Rules here** on each place (World > Places): the rules that happen there, for it by name or for any
  place of its kind (click one to open it; hover to read it), and **+ A rule here** to make one for
  this place, empty or from a ready-made one.

## [0.6.8] - 2026-12-05

### Changed
- A rule's place menu lists **your places first** (with their kind), then "any place of a kind", and
  has **+ A new place where I stand**: it saves the spot, named after the area you're in and of the
  kind the rule had ("any Camp" makes a camp), and uses it for the rule.

## [0.6.7] - 2026-12-05

Places & Triggers part 3: rules.

### Added
- **Rules** (World > Rules): *when* something happens at one of your places, *if* things are so, *then*
  something happens to your character.
  - **When**: you arrive at a place, leave it, stay there a number of minutes, or do an emote there
    (/sit, /kneel, /pray, /drink, /eat, /sleep, /dance, /bow, /cheer, /toast). The place can be one of
    yours, or any place of a kind ("any Camp").
  - **If** (up to two, or none for always): you're in character, you have an effect, you don't have one,
    your health is below a number, or it's morning, afternoon, evening or night.
  - **Then** (up to three): add an effect (a ready-made one, one you saved, or just a name), remove one,
    heal, take damage, a line in your RP chat, or a line on your road.
- Ready-made rules to start from: **Campfire rest** (stay at any camp for 2 minutes: Resting, and "Warmed
  myself by the fire." on your road), **A drink at the tavern** (/drink: Tipsy), **Prayer at a shrine**
  (/pray: Blessed, and "A calm settles over me."), and **Danger** (linger in a dangerous place while in
  character: 2 damage, and "Something stirs in the shadows.").
- Each rule can be switched off, waits a while before it can happen again (10 minutes to start), reads
  back as a sentence, and has **Try it now**. A "stay" rule happens once a visit. Rules are for all your
  characters and only ever touch your own.

## [0.6.6] - 2026-12-05

### Changed
- Picking a spot on the map (a new place, moving a place, placing an event of your own) is no longer
  stuck on the map you're in: the map button lists where you are, the zones of your places (or your
  road), and **every zone** by continent (Kalimdor, Eastern Kingdoms), each continent's zones in
  alphabetical halves so the list fits.

## [0.6.5] - 2026-12-05

### Added
- Your places and your road work together: arriving at one of your places goes on your road ("Arrived at
  The Rusty Anvil."; stepping out and back in within 15 minutes doesn't count again), and while you're
  there your stay is named after it ("The Rusty Anvil, Elwynn Forest, 45 min") in the Diary, the book and
  Together, instead of the game's area. In more than one of your places, the smallest counts.

## [0.6.4] - 2026-12-05

Places & Triggers part 2: places.

### Added
- **Places** (World > Places, a new section): save a place where you stand (**+ Here**, or
  /rpf place The Rusty Anvil) or by clicking the map (**+ On the map**). Each place has a name, a kind
  (tavern, camp, home, shrine, market, danger, other) and a size (10, 25, 50 or 100 yards from the
  middle). Move it here or on the map later, or delete it. Your places are for all your characters.
- RP Forge **knows when you arrive, how long you stay, and when you leave** a place (a look every two
  seconds; not on flights or inside dungeons). Arriving shows the place's name for a moment at the top
  of the screen, like a zone's; a toggle on the page turns that off.
- The page lists your places (and marks the one you're in) with a map snapshot of each.

## [0.6.3] - 2026-12-05

### Changed
- Dropdowns show a small chevron, drawn in your theme's colour, instead of a "v": the profile
  switcher, the mention sound, how you know someone, relationship types and suggestions, the status
  frame setting, an effect's skill, and the map pickers.

### Fixed
- The effects window was too narrow: the last ability and "health a minute" ran past its edge. It's
  wider, and its buttons and fields fill it evenly.

## [0.6.2] - 2026-12-05

### Fixed
- Your target's frame didn't show for other RP Forge users: their health was only asked for once their
  profile had said they use RP Forge, which can take a while or not happen. Now any player you target
  is asked (at most once a minute each); to players without RP Forge it's an addon message their game
  ignores.

### Added
- **/rpf status check** with someone targeted: why their frame does or doesn't show (asked when,
  heard or not, their addon and version).

## [0.6.1] - 2026-12-05

### Added
- **Your status frame:** a small frame on your screen with your roleplay name, a health bar, and your
  effects as a **buff bar**: each effect's icon with its time left. Hover one to read what it does;
  right-click it to take it off.
  - Choose when it shows: **In character** (Storyteller counts), **Out of character** (Looking for RP
    counts), **Both** (to start) or **None**. Right-click the frame, use **Frame** on your sheet, or
    /rpf status ic | ooc | both | none.
- **Your target's status frame:** when you target an RP Forge user who shares their health, a second
  frame shows their name, health and effects (hover an effect to read what it does). It goes away when
  you have no such target. Targeting one asks them for their health if you don't have it yet. Turn it
  off from the right-click menu.
- Drag either frame where you like; the place is kept. "Put them back where they started" in the
  right-click menu resets them.

## [0.6.0] - 2026-12-05

The start of the Places & Triggers milestone, with more from effects first.

### Added
- **Save your own effects** to use again: tick "Save it" when you make one. Saved effects get a button
  next to the ready-made ones, for all your characters (up to 12; one with the same name is replaced).
  Right-click one to delete it.
- **Icons** for effects: the ready-made ones have the game's icons, and your own pick any game icon.
  They show in the effects window and on your sheet.
- Effects can raise or lower **one skill** ("+3 to Stealth") and your **max health** ("+5 max health"),
  as well as abilities and health each minute. Your health stays within your max when an effect ends.
- **Others' effects explained:** on someone's profile, their effects show with their icons, and hovering
  them tells what each does. Opening their profile asks them for it.

### Fixed
- When several effects wore off at the same moment, the list could trip over itself.

## [0.5.7] - 2026-11-29

### Fixed
- "No player named ... is currently playing." kept appearing after someone near you logged out: RP Forge
  still sent them its hidden whispers (typing, dice, health). Now, when the game says someone isn't
  online, RP Forge stops whispering them for ten minutes (or until they're heard from again), and the
  game's line is hidden when it was RP Forge's whisper. Lines about whispers you wrote yourself still
  show.

## [0.5.6] - 2026-11-29

Character part 4: effects. With it, the Character milestone's parts are all in.

### Added
- **Effects** you put on yourself (Effects on the sheet, or /rpf effects):
  - ready-made: Bleeding (-1 health a minute, 5 min), Blessed (+2 Wisdom, 10 min), Inspired (+2 Charisma),
    Poisoned (-2 Strength and Dexterity), Exhausted (the same, until removed), Resting (+1 health a
    minute) and Tipsy (-2 Dexterity, +2 Charisma, 30 min);
  - your own: a name, minutes (or until removed), changes to any of the six abilities, and health
    gained or lost each minute.
- Ability changes count in that ability's checks and its skills (Blessed makes Perception 2 higher); the
  sheet shows a changed modifier in green or red. Health changes tick each whole minute while you're
  logged in, never for time away. You're told when an effect wears off.
- The sheet lists your effects with the time left, under its heading.
- **Shared** with your health: RP Forge users see "Effects: Bleeding, Blessed" on your tooltip and
  profile.

### Changed
- Health is at the top of the sheet, above the abilities.

## [0.5.5] - 2026-11-29

### Changed
- Your own health now shows on your own tooltip and your Profile page, as others see it (while Share is
  on), so you can check what they see.

## [0.5.4] - 2026-11-29

Character part 3: health.

### Added
- **Health** on your sheet: a bar with your current and max health, -5 / -1 / +1 / +5, an amount to
  **Take** or **Heal**, your **max**, and **Full** for after a rest. It says how you're doing: Unhurt,
  Hurt, Wounded (half or less), Badly wounded (a quarter or less) or Down.
- **Shared** with RP Forge users in your group or nearby, a moment after it changes. They see it on your
  **tooltip** and your **profile** ("Health: 12 / 20, Hurt"), and you see theirs. Pointing at an RP Forge
  user whose health you don't have yet asks them for it. Untick **Share** on the sheet to keep it to
  yourself.
- /rpf hp -3 (take), /rpf hp +4 (heal), /rpf hp 12, /rpf hp max 20.

### Changed
- The sheet's ability boxes are a little shorter, to make room for health.

## [0.5.3] - 2026-11-29

Character part 2: the character sheet.

### Added
- **Character sheet** (Character > Sheet), one for each of your characters, a light take on 5e:
  - the six **abilities**: set each score with - and +, and the modifier is worked out (14 is +2);
  - a **proficiency bonus** (+2 to start);
  - the 18 usual **skills**, each with its ability: tick the ones your character is trained in, and the
    proficiency bonus is added;
  - **notes** for features, gear and anything else.
- **Roll from the sheet:** click an ability or a skill to roll the check with the dice roller ("Ashe rolls
  1d20+5 for Perception: 12 + 5 = 17"). Shift-click for a hidden roll. /rpf check perception (or str,
  dex...) does the same from chat.

## [0.5.2] - 2026-11-29

### Added
- **Clear** for the dice log, next to its title (after one more click to be sure), or /rpf dice clear.

## [0.5.1] - 2026-11-29

### Fixed
- Your own rolls showed twice in the RP chat when you were in a group: the copy sent to your party came
  back to you, and with Forever's first-and-last names RP Forge didn't know it was yours. Rolls now carry
  your character's ID, so your own is skipped, and other people's rolls show their portrait.

## [0.5.0] - 2026-11-29

The start of the Character milestone: the dice roller.

### Added
- **Dice roller:** Dice in the RP chat's title, or /rpf dice.
  - A button for each die (d4, d6, d8, d10, d12, d20, drawn in the theme's colour) builds the roll: two
    clicks on d20 and one on d6 make 2d20+1d6. + and - change the number added. You can also type any
    roll, such as 3d8-2.
  - A reason for the roll, if you like ("Martha notices the hidden door").
  - **Normal rolls** use the game's own /roll for each die, so the results are real and everyone around
    sees them. RP Forge adds them up and shows the total in the RP chat, for you and for RP Forge users in
    your group or nearby: "Ashe rolls 2d20+3 for Martha notices the hidden door: 14 + 9 + 3 = 26".
  - **Hidden rolls** are rolled by RP Forge itself: you see the result, others only see that you rolled.
  - A log of your last rolls.
  - /rpf roll 1d20+2 Perception rolls straight away.

## [0.4.31] - 2026-11-29

### Fixed
- Placing an event on the map only offered one map (the day's most used, such as Stormwind). The large
  map now has a button to pick another: that day's maps, the zone you're in, or any other zone on your
  road.

## [0.4.30] - 2026-11-29

### Fixed
- Flights filled your road with places you only flew over ("Came upon Mirror Lake", "Set foot in
  Duskwood for the first time"). In the air RP Forge now notes nothing about places, no discoveries,
  path or stays, only the flight itself. The stay before you took off ends there.
- "Set foot in ... for the first time" could name a building ("Sentinel Tower") or come from the
  continent's map on a flight. It now only appears on the ground, with the zone's name from its map.
- A day's maps could include a zone you only flew over a corner of. A map now shows when something
  happened on it, or you walked there for a while.

## [0.4.29] - 2026-11-29

### Added
- **Edit your road.** Click an event in a road day's list in the Diary, or in the book's What happened,
  to change what it says, its time, its place, or its dot on the map, or to remove it (after one more
  click to be sure). Changing an automatic event's words only changes how that line reads.
- **Events of your own:** "+ Add an event" on a road day, or right-click a spot on a road day's large map
  to add one there. Place it on the map by clicking where it happened. The book tells your own events in
  your own words.

### Changed
- New places on your road come from the game's own "Discovered ..." message, so they're really new to
  your character, also from before RP Forge was installed. A level 37 walking back into Elwynn Forest no
  longer "sets foot there for the first time". The zone itself counts only when it's the first place you
  discover there.
- New gear on your road counts only gear you got since RP Forge was there (looted, a quest reward,
  bought or made). Putting your old helm back on isn't news.

### Fixed
- Things that happened in the same second could swap places in a day's list and the book.

## [0.4.28] - 2026-11-29

### Fixed
- Flights weren't on your road: they waited for game events this client doesn't send on flight paths.
  RP Forge now also looks every few seconds whether you're on a flight, and notes it when you land. The
  destination you pick at the flight master is used for it ("Flew to Stormwind, Elwynn").

## [0.4.27] - 2026-11-29

### Fixed
- Walking round a city (Stormwind's districts, a minute or two each) left no stay at all, so the Book
  had no snapshot for it. Short visits in the same zone now add up: when none of them is a stay on its
  own, together they're one stay in the zone ("Stormwind City, 6 min"). A real stay (two minutes or
  more in one spot) still shows under its own name.
- A stay that began without a map position (just after a hearthstone or a loading screen) gets one as
  soon as the game gives it, and the Book falls back to where your path was during the stay.

## [0.4.26] - 2026-11-29

### Added
- **What happened** in the Book: the day's whole road, line by line with times and places, as in the
  Diary, on the left page under your own entries. It scrolls when the day is long.

### Changed
- The Book's snapshots keep their dots to what happened during the stay (and the stay's own dot); the
  full list is on the left page now. The path still shows the way you came.

## [0.4.25] - 2026-11-29

### Fixed
- The Book's map snapshots had no path: they only drew the stay itself, where you barely move. Each
  snapshot now shows the way you came, from the end of the stay before (or the start of the day), as
  the Diary's map does.
- Some things on your road had no dot in the Book: only what happened during a stay got one. Each
  snapshot now has dots for what happened on the way too, and the day's last one for everything after
  it, so nothing is left out.

## [0.4.24] - 2026-11-29

Journal part 7 (Home), and the last parts of your road.

### Added
- **Journal cards on Home**, under the RP Forge card:
  - **People met lately:** people from your Journal you saw this week, most recent first. Click one to
    open their Together tab.
  - **Today's Diary:** what you wrote today (click to open), with **+ Write** and **Diary**.
  - **Your road:** the last day on your road, its short summary and the start of how the book tells it,
    with **Open the book**.
- **Flights** on your road: "Flew to Westfall from Goldshire, Elwynn Forest."
- **Gear** on your road: "My Magician's Mantle made way for Berylline Pads." It counts gear that's
  uncommon or better and that you've never worn before; swapping between pieces you have, shirts, and
  what you wear when you log in aren't news. The book adds "One more piece of gear changed too." when
  there's more.
- **Times of day** in the book: a day spread over the night, morning, afternoon or evening is written out
  a part at a time, under its name. Who you travelled with stays one paragraph for the whole day.
- The road's one-line summary in the Diary counts flights and new gear too.

## [0.4.23] - 2026-11-29

Journal part 6: Together.

### Added
- **Together**, a third tab on the page of everyone in your Journal (Profile | Journal | Together):
  - **At a glance:** first met (the day and where), last seen, days spent in a group together, and the
    time together in all.
  - **What we did together**, by day, newest first: time in a group together, places you stayed
    together, running into them, writing them into your Journal, joining groups with them and parting
    ways, tasks you saw through, dungeons you went into and levels you reached while they were with
    you, how much they spoke in the RP chat, and your Diary entries about them (click one to open it).
  - It's worked out from what RP Forge already notes, so nothing new is saved. The RP chat part
    covers what the chat log still has (its last 1000 messages).

## [0.4.22] - 2026-11-29

Finishes Journal part 3: sharing relationships between RP Forge users.

### Added
- **Send to them** on a relationship sends your side to the other player, if they use RP Forge: what you
  wrote between your names (both ways), the type, whether you're family, and the opinion your character
  shows. Your real opinions, importance, honesty and the story never leave your computer. You're told
  when it arrives ("Kiri has your side"), or if no answer comes ("they may be offline, or not use RP
  Forge").
- When someone sends you their side, a card asks: **Look at it** or **Not now**. It waits on your
  Relationships page (the list says "New from them"), in a bar with what they sent: **Use it** fills in
  their words and the opinion they show, and fills in your own words, the type and family only where
  they're still empty. **Ignore** leaves everything as it was. Nothing changes without you choosing.
- Shares from people on your ignore list are dropped.

## [0.4.21] - 2026-11-29

### Fixed
- A road day could list the continent's map (Eastern Kingdoms) next to the zone's: on flights and loading
  screens the game gives your position on the continent, and RP Forge noted it. Positions on continent
  and world maps are no longer noted, and ones noted before are left out of the maps.

## [0.4.20] - 2026-11-29

### Fixed
- Clicking a snapshot opened the large map zoomed in as far as the snapshot. It now opens on the whole
  zone; zoom in from there with the mouse wheel.
- Map dots looked see-through: the circle image fades out at its edge, which at this size covered most
  of the dot. Each dot and its dark rim are now solid.

## [0.4.19] - 2026-11-29

### Changed
- The Book has a dark brown cover around its parchment pages.
- The dots on road maps are small circles with a thin dark edge, instead of squares; the dot for where
  you stayed is a little larger than the others.
- The snapshots in the Book sit a little lower, so their tape no longer covers "Where I stayed".

## [0.4.18] - 2026-11-29

### Changed
- The Book is always in RP Forge's **Parchment** theme: its paper, ink, wax-red and border colours, for
  the pages, the text, the snapshot frames and tape, the map's path and dots, whatever theme the other
  windows use. Headings stay in the game's book lettering; the text has no shadow, like ink on paper.

## [0.4.17] - 2026-11-29

### Changed
- The Book's headings (your name, the days, the date, the places, your entries) are in the game's book
  lettering again, and the snapshots have their tape back, now in your theme's colours.

### Fixed
- A snapshot in the Book had no dot when nothing else happened during the stay. The place you stayed
  now always has its own, larger dot ("Stayed at Darkshire, 45 min."), with anything that happened
  there on top of it.

## [0.4.16] - 2026-11-29

### Changed
- The Book now uses RP Forge's own look, the window theme's colours, panels and text, like every other
  window. The parchment pages, book font, shading and tape were hard to read (seen in game).
- The day written out now follows right under the list of days, instead of far below it.
- Captions next to the snapshots stay inside the page, and wrap when a place name is long.

## [0.4.15] - 2026-11-29

### Added
- **The Book:** your road as an open journal, in a window of its own. Drag it by its cover; Escape or x
  closes it.
  - **Left page:** your character's name and level, the days to pick from (seven at a time), the day
    written out in your character's voice ("I stayed forty-five minutes at Darkshire. Later, Beggar's
    Haunt. I travelled with Kiri the Bold for an hour..."), what you wrote in your Diary that day (click
    an entry to open it), and "write about this day".
  - **Right page:** a snapshot of the map for each place you stayed, taped in, with the place, when you
    got there, how long you stayed, and who was with you. Three to a page. Click a snapshot to open it
    large.
  - Our own design: the pages are the game's parchment and the headings its book font; the cover,
    shading, photo frames and tape are drawn in code.
- Open it with **Book** at the top of the Diary, **Open as a book** on a road day, or **/rpf book**.

### Changed
- Close-up road maps aren't zoomed in as far (at least a third of the zone shows), with more room around
  the path.

## [0.4.14] - 2026-11-29

### Added
- **Where you stayed.** A road day's list starts with your stays: each place you spent two minutes or
  more (a named spot, or the zone), when you got there, how long you stayed, and who was with you there.
  A short pass through somewhere else doesn't split a stay. A stay ends when you leave; if the computer
  sleeps, it ends there and doesn't stretch over the gap.
- **Together:** how long you spent in a group with each person that day.
- **The large map:** click a road map to open it in a big window. Drag to move around, and use the mouse
  wheel to zoom in and out. Escape or X closes it.

## [0.4.13] - 2026-11-29

### Changed
- Road maps are now **whole**: the parts of a zone you haven't explored are drawn too, not only the ones
  you have. RP Forge keeps its own list of every piece of every zone map (Modules/MapOverlayData.lua),
  made from the game's own map tables for WoW Forever 1.60.1. Maps that aren't on the list still show
  the parts you've explored.

### For developers
- tools/map_overlays.py makes that list from the WorldMapOverlay and WorldMapOverlayTile tables
  (CSV from wago.tools, kept in tools/mapdata/). Run it again after a game update that changes maps.

## [0.4.12] - 2026-11-29

### Added
- Road maps: **Close up | Whole zone**. Close up (the default) zooms in on where you went that day, the
  path and the pins, with a little room around them.

### Fixed
- The road map was blank parchment: only the map's base was drawn. The parts of the zone you've explored
  (woods, roads, towns) are now drawn over it, as on the world map. Parts you haven't explored stay
  blank, because the game only gives addons the explored ones.
- Inside towns, caves and mines with their own close-up map, places were noted on that small map. They
  are now noted on the whole zone's map, and older ones are moved onto it when the map is drawn.

## [0.4.11] - 2026-11-29

### Added
- **Map snapshots of your road.** A road day in the Diary has List | Map. Map shows the zone's own map
  (the game's map art) with the path you walked that day as a line, and a pin for each thing that
  happened, coloured by kind. Hover a pin to read it. A day across several zones lets you pick the map.
- RP Forge now notes **where on the map** each thing on your road happened, and **your path**: a point
  every few steps while you travel (not inside dungeons). Paths are kept for 60 days; the road itself
  stays.
- **People on your road:** "Wrote Kiri the Bold into my Journal." when you add someone, and "Ran into Kiri
  the Bold." when you come across someone from your Journal (their nameplate, pointing at them,
  targeting them), at most once every two hours for each person.
- **Where you met** on a person's Journal page: "Met 3 days ago at Goldshire, Elwynn Forest".
- A road day's list shows where each thing happened, whenever the place changes.

## [0.4.10] - 2026-11-29

### Added
- **Groups on your road:** "Joined a group with Kiri the Bold and Bram.", "Tova and Sela joined us." (a
  few seconds' worth on one line), and "Parted ways with Kiri the Bold and Bram." when you leave. Raids
  get "Joined a raid of 18." and "Left the raid.". Names are roleplay names when RP Forge knows them.
  Logging in or reloading while grouped doesn't count as joining.
- **/rpf road** prints how many things are on your road and the last five, to check it's working.

## [0.4.9] - 2026-11-29

Journal part 5: your road, the activity tracker.

### Added
- **Your road.** RP Forge writes down what happens as you play, in your character's voice, for each of
  your characters:
  - quests you take on, see through, or lay aside ("Took on a task: The Fargodeep Mine.");
  - zones you set foot in for the first time, and named places in them you come upon;
  - dungeons and raids you venture into (once a visit);
  - levels, falls, and items you come by that are rare or better.
- In the **Diary**, each day with something on your road gets a "Your road" row with a summary
  ("3 quests, 2 new places, level 12"). Click it to read the day line by line, with times. "Write about
  this day" starts an entry for that day.
- The Diary's filters gain **Road** (only your road). IC, OOC and a person show only your entries, and
  the search looks in your road too.
- **Keep my road** at the top of the Diary turns it off. It's on by default.

### Changed
- The Diary's person filter is a smaller button (Anyone, or the person's first name), to make room for
  Road.

## [0.4.8] - 2026-11-29

### Fixed
- On someone's page, the "last seen" line also showed how you know them, and since the Relationship
  button it no longer fitted: it ended in green dots. How you know them is on the Journal side already,
  so the line now only says who they are and when and where you last saw them.

## [0.4.7] - 2026-11-29

### Changed
- Relationships: what each is to the other is now written in your own words. Only the two names are fixed:
  "Aldric [is sworn to] Kiri", "Kiri [owes a life debt to] Aldric". The suggestions fill in whole phrases
  ("is the mentor of"), and picking one still fills in the other way round if it's empty. Roles saved in
  0.4.4 become phrases ("mentor" becomes "is the mentor of").

## [0.4.6] - 2026-11-29

### Fixed
- Settings > Chat: the right-hand column (names and mentions, logs) ran past the edge of the window and
  its texts ran into the buttons. The sound is now picked from a menu (with a Play button), the names
  box has the whole width with Automatic under it, the log buttons fit side by side, and the hints are
  shorter.

## [0.4.5] - 2026-11-29

Journal part 4: the Diary.

### Added
- **Diary**, the first page of the Journal section: your own journal, one for each character. Each entry
  has a date, a place (filled in with where you are, and changeable), IC or OOC, a title, and as much
  text as you like.
  - An entry is about your own character, or names people from your Journal (click a name to take it
    off).
  - The list shows the newest first. Search it (titles, text, places, names, days), or show only IC,
    only OOC, or the entries about one person.
  - Move an entry a day earlier or later with the arrows, never past today. A new entry starts IC or OOC
    like your last one. An entry left empty is thrown away when you move on.
  - /rpf diary starts a new entry.
- On a person's Journal page: **Write about them** starts an entry about them, and a button shows how
  many entries are about them and opens the Diary on just those.

## [0.4.4] - 2026-11-29

Journal part 3: the relationship manager.

### Added
- **Relationships**, a new page in the Journal section. Each relationship is between your character and
  a counterpart: someone in your Journal, or any name you type (an NPC, too). Each character has its own.
  - **Type**, from the Journal's in-character list. For someone in your Journal, it's the same as how
    your character knows them on their page, and changing one changes the other.
  - **Family**, which switches the role suggestions to family ones (father, sister, cousin...).
  - **What each is to the other**, both ways: "Aldric is the mentor of Kiri", "Kiri is the student of
    Aldric". Type a role or pick a suggestion; picking one fills in the other way if it's still empty.
  - **The opinion each shows** of the other, from -5 Hatred to +5 Adoring.
  - **Advanced:** the opinion each really holds, how much it matters to each (Minor to Vital) and how
    honest each is (Open to Deceptive). When a shown opinion hides a different real one, the page says
    so.
  - **Its story so far**, in your own words.
- A **Relationship** button on everyone's page opens (or starts) your relationship with them.

## [0.4.3] - 2026-11-29

### Fixed
- On a person's Journal page, a long guild name cut off the line with their rank and whether they're
  online. The guild and the rank now have a line each.

## [0.4.2] - 2026-11-29

### Added
- **A person's Journal page.** Everyone in your Journal has a Journal side to their page, next to their
  profile: switch with Profile | Journal at the top. Clicking someone on the People page opens it.
- **How you know them:** in character (Stranger, Acquaintance, Friend, Close friend, Family, Romance,
  Ally, Mentor, Student, Rival, Foe) and out of character (Met, RP partner, Friend, Guildmate, Avoid).
  It shows on the People page, on their page, and on the card when they're nearby.
- **Notes:** what your character knows about them, notes for you out of character, tags, and their other
  characters. The People search finds all of these.
- **Connections** the game can tell: in your guild (with their rank and whether they're online) or which
  guild they're in, on your friends or ignore list, in your group now, the roleplay addon they use, and
  their level when you last saw them.

## [0.4.1] - 2026-11-29

### Fixed
- On the People page, the line under the heading ran underneath the search box. The search box now sits on
  the row of "Tell me when they're nearby", on the right.

## [0.4.0] - 2026-11-29

The start of the Journal milestone: the people you meet and choose to remember.

### Added
- **Your Journal.** A new Journal section in the side menu. Its People page lists only the people you add,
  most recently seen first, with their roleplay name, race, class, title and guild. Each of your
  characters has its own Journal, kept only on your computer.
- **Add to Journal and Inspect** in the game's right-click menus on players: in the world, portraits,
  party and raid frames, names in chat, and the friends and guild lists. The RP chat's message menu has
  them too, and a profile page has an Add to Journal (or Remove) button. /rpf add adds your target.
- When you add someone, RP Forge notes what the game tells about them (class, race, level, guild) and
  keeps it up to date whenever you see them, with when and where you last did.
- **When they're nearby:** a small card pops up when someone in your Journal comes near (their nameplate,
  pointing at them, targeting them) or joins your group, with when and where you last saw them. Click it
  to open their profile. At most once every half hour for each person, never in the first seconds after
  logging in, and it can be turned off at the top of the People page.

### Changed
- The People page no longer lists everyone RP Forge has heard: only the people you add. RP Forge still
  remembers the profiles it hears, so tooltips and Inspect work for anyone.
- The RP chat message menu's "View profile" is now Inspect, with Add to Journal next to it.

## [0.3.41] - 2026-11-28

### Fixed
- Long items in menus ran out past the menu's edge, for example "Conversation with Sigoblanc Fireheart
  and Nala'thira Luneth" in the message menu. Menus now grow to fit their longest item (up to a limit;
  anything longer ends in "...").

## [0.3.40] - 2026-11-28

### Added
- **Tabs in What's new:** All, and one for each line, 0.3, 0.2 and 0.1 (point at one to see its
  milestone: Chat & Session Log, Profile & Persona, Foundation). After an update a New tab comes first
  and is open. A dot on a tab means it has items you haven't read. New lines get their tab by themselves.

## [0.3.39] - 2026-11-28

### Changed
- **What's new covers everything.** The panel now lists every feature RP Forge has, from the first
  version: the RP Forge window and themes, your profile and banner, sharing with other RP addons, the
  People page, the RP chat, accents and the rest. 32 items in all, each with a button that takes you there
  where it can.
- The first time What's new shows after an update, all of it counts as new, so everyone gets the whole
  tour. After that, each update shows what came since the version you came from, and older items you
  didn't open stop counting as new.

## [0.3.38] - 2026-11-28

### Added
- **Game emotes in the RP chat box.** /kneel, /wave, /bow Name, /dance and every other emote the game
  has (in your client's language too) do the emote, instead of being said. Other game and addon commands
  work too (/roll, /who, /rpf ...). Commands only the game may run (/cast, /target, /use) say to use the
  game's chat box.
- "/e" (or /s, /y) with nothing after it and Enter switches the box to that mode. /p, /ra, /w and /r while
  they're turned off say which setting turns them on.

## [0.3.37] - 2026-11-28

### Changed
- **\*Actions\* in the emote colour.** In the RP chat, text between stars in say, yell, party, raid and
  whispers ("Well met. \*bows\*") shows in the emote colour, also inside quoted speech in an emote. A
  star left open ("\*waves") runs to the end. Item links are left alone.

## [0.3.36] - 2026-11-28

### Changed
- **OOC in single brackets.** (Like this) now counts as out of character, as well as ((double)), nested
  brackets, and a bracket left open to the end ("wait (brb"). So does a whole line that starts with OOC:
  "OOC: brb", "[OOC] lag", "(ooc) gtg", "ooc - one sec".
  - The RP chat dims it (in story style, an OOC line gets no quotes), and accents leave it alone, also
    while you type.
  - Brackets inside item links are left alone.

## [0.3.35] - 2026-11-28

### Added
- **Names in colour.** Names of people in the RP chat show in their colour (their roleplay name's colour,
  or their class colour): first names, roleplay names and nicknames of people in the chat and your group.
  Other people's names count only when written with a capital, so "will" isn't Will.
- **Mentions.** When someone says one of your names, it shows in the accent colour, the message gets an
  accent band, and a sound plays (Bell, Warning, Ready check or Map ping; at most one every few seconds).
  While the RP chat is closed, the RP button gets a dot and says how many times you were mentioned.
  - Your names (per character) are your first name, your roleplay name and your nicknames, kept up to
    date with your profile. You can write your own list instead, phrases too ("Old Tom"); "Automatic"
    goes back.
  - Settings > Chat has a new right-hand column: Highlight names, Sound when you're mentioned, the
    sound, and your names.
- **Message menu.** Right-click a message for: Copy message, Messages from (name), Conversation with
  (both of them, when they had someone targeted), Whisper (name) and View profile. Left-click stays
  free for links.
- **Chat log window.** Shows one person's messages from the RP chat log, or a few people's:
  - "+ Add person" puts more people in, from those in the log; click a name to take them out. With
    nobody picked it shows everyone.
  - "Messages to them too" also shows what others said with them targeted. A search box keeps only
    messages with those words.
  - New messages that fit appear as they come. /rpf log, /rpf log Name, or "Open the chat log" in
    Settings > Chat.
- **Group only.** "Everyone" in the RP chat's title switches to "Group only": just you and the people in
  your party or raid. It follows people joining and leaving.

### Changed
- The RP chat log keeps the last 1000 messages (was 200), so the chat log window can look further back.
  The windows still show the last 200.
- Settings > Chat: shorter hints, and the log buttons moved to the right-hand column.

## [0.3.34] - 2026-11-28

### Added
- **What's new.** After an update, a panel shows what was added since the version you last played, even
  across several updates, newest first:
  - Each item says what it is and has a button that takes you there. The button fits your setup, for
    example "Turn on the Whispers window" when it's off and "Open Whispers" when it's on.
  - Items you haven't read have a dot. Previous and Next step through them.
  - It doesn't open on a fresh install, waits a few seconds after you log in, and waits until you're out
    of combat. "Show this after updates" turns it off.
  - Open it any time with /rpf new or "What's new" in Settings > General (it shows how many are unread).

## [0.3.33] - 2026-11-28

### Added
- **Make your own accent.** "Make your own..." on the Voice tab (or in the accent menu) starts an empty
  accent, or a copy of one of your faction's accents, and opens the accent editor:
  - Give it a name, and add changes. Each change has a strength (Light, Medium or Strong: the lowest one
    that uses it), a kind (a word or phrase, a word ending like "ing" -> "in'", or a word beginning), what
    you write and what it becomes.
  - "Friend becomes lad or lass" works like Dwarven's.
  - Try it at the bottom shows your text with the accent, at the strength you pick, as you edit.
  - Everything is saved as you type. Delete accent removes it.
- Your accents are kept for the whole account: any character can use them, whatever its race or faction.
  Like the others, they only change your words while you are In Character. They're listed in the accent
  menu with "Edit ..." for the one you use.

## [0.3.32] - 2026-11-28

### Added
- **More banner backgrounds**, in three sections on the background page:
  - **Races**: the race pictures, as before.
  - **Places**: the game's loading screens, including the Scarlet Crusade (Scarlet Monastery), the
    classic dungeons and raids, the battlegrounds, the Eastern Kingdoms and Kalimdor, and Forever's City of
    Dalaran and Wetlands excavation.
  - **Classes**: every class's talent tree pictures (Paladin: Holy, Mage: Frost and so on).
- Only pictures your client really has are shown, so the list may be shorter than this.

## [0.3.31] - 2026-11-28

### Fixed
- A new character, or one without a profile, no longer takes over another character's profile. It now has
  **no profile** until you make one or choose one, and others see only its character name.

### Added
- The profile page says when a character has no profile, with **New profile** and **Use a profile...**
  buttons.
- **No profile** in the profile menu, to stop using a profile on this character. A character that already
  got another one's profile by mistake can choose it there.

### Changed
- Deleting a profile leaves the characters that used it with no profile, and the last profile can now be
  deleted too.

## [0.3.30] - 2026-11-25

### Fixed
- An error ("expected a full name") when someone in the RP chat had a monster or NPC targeted, for example
  in party chat during a dungeon. NPCs have no last name, and looking up their profile failed. Names
  without a profile are now simply shown without one.

## [0.3.29] - 2026-11-25

### Changed
- **Right-click a message to copy it** (it was a left-click), in the RP chat and the Whispers window.

### Fixed
- Links in messages (items, spells, quests, players) can be clicked again, as in the game's chat:
  click to open, Shift-click to put it in your chat box. Pointing at an item shows its tooltip.

## [0.3.28] - 2026-11-25

### Added
- **Whispers window.** With "Whispers window" on (Settings > Chat), whispers you get and send go to their
  own window, one tab per person:
  - Click a tab to read and answer. Right-click it to clear or close that conversation. Tabs that don't fit
    are under "More".
  - /w Name and /r in the RP chat box (or in the Whispers window) open the right tab. "/w Kiri Stormcrest
    hello" sends "hello" straight away. Name suggestions work in both boxes.
  - New whispers put a dot on the RP button by the game's chat (a click then opens the Whispers window) and
    a count in the RP chat's title ("Whispers (2)", click to open).
  - Whispers are kept per character, so they survive a reload.
- **Clear the chat log:** "Clear" in the RP chat title, "Clear" in the Whispers window (this conversation,
  or all whispers), the buttons in Settings > Chat, or /rpf clearchat. Each asks once more first.
- /rpf whispers opens or closes the Whispers window.

### Changed
- Whispers no longer show in the RP chat window. The setting is now called "Whispers window".
- The cogwheel on the RP chat opens Settings > Chat.

## [0.3.27] - 2026-11-25

### Added
- **Name suggestions for /w** in the RP chat box, like the game's chat. Names show up as you type, newest
  first: people you whispered with, your target, your group, online friends and guild, and people in the
  RP chat. Up and Down pick a name; Tab, Enter or a click takes it.

### Fixed
- /w works with first and last names. The name ends where a name RP Forge knows ends ("/w Kiri Stormcrest
  well met"). For a name it doesn't know, type the whole name and press Enter.

## [0.3.26] - 2026-11-25

### Added
- **Write to your party, raid and whispers from the RP chat box**, like the game's chat:
  - /p and /ra for party and raid (with "Party and raid in RP chat" on).
  - /w Name to whisper someone, and /r to answer the last whisper (with "Whispers in RP chat" on).
  - The box shows where it sends ("Party:", "To Kiri:") in that chat colour, and stays there until you
    switch with /s, /e or /y. Party and raid go back to Say when you leave the group.
  - Typing in party or raid tells your group you're typing. Typing a whisper tells no one.
- **Chat tab in Settings.** The RP chat layout, typing indicator, party and raid, whispers and the RP button
  have moved there from General and Appearance, with a list of the commands you can use in the box.

## [0.3.25] - 2026-11-25

### Added
- **Whispers in RP chat** (Settings > General, off at first): whispers you get show as "Name (whisper)",
  and ones you send as "You -> Name (whisper)", in the whisper colour.

## [0.3.24] - 2026-11-25

### Changed
- The RP button sits above the General chat tab instead of in the row of tabs.

## [0.3.23] - 2026-11-25

### Fixed
- You could see yourself as "typing" when you wrote in party or raid: your own message came back from the
  group and your name didn't match. Typing messages now carry your character's ID, and your own are ignored.

## [0.3.22] - 2026-11-25

### Added
- **Party and raid in RP chat** (Settings > General, off at first): the RP chat window also shows what
  your party and raid write, marked "(party)", "(raid)" or "(raid warning)" in their chat colours.
- **Click a message to copy it.** The text opens selected in a small box; Ctrl+C copies it and closes the
  box. Messages light up faintly when you point at them.
- **RP button on the chat:** a small "RP" button above the right end of the game's chat window opens and
  closes the RP chat. It can be turned off in Settings > General.

## [0.3.21] - 2026-11-25

### Added
- **Typing indicator for the game's chat box.** Typing in say or emote tells RP Forge users near you, and
  typing in party or raid tells your group, just like the RP chat window does.
- While the RP chat window is closed, a small bar under the chat shows who is typing ("Kiri is typing in
  party..."). Drag it to move it.
- **Show accents for other races** on the Voice tab. Without it you only see your own race's accents (your
  game race, or the race written on your profile).

### Changed
- Accents are only for the races in the game, and only for your faction:
  - Alliance: Dwarven, Gnomish, Kaldorei.
  - Horde: Orcish, Trollish, Forsaken, Tauren.
- Accents only change your words while your profile is **In Character**. The RP chat and the Voice tab say
  when it is off. Try it on the Voice tab works either way.

### Removed
- The Draenei, Gilnean, Sin'dorei and Goblin accents.

### Fixed
- The Gnomish accent had gone missing in 0.3.19.

## [0.3.20] - 2026-11-24

### Added
- **Talking to** next to Try it on the Voice tab (for Dwarven): your target, a man or a woman, so you can
  see "friend" become lad or lass without targeting anyone.

### Fixed
- Five-letter "-ing" words change too: "going" becomes "goin'", "doing" becomes "doin'". Short words
  where "ing" is part of the word stay ("thing", "bring", "swing").

## [0.3.19] - 2026-11-24

### Changed
- **Dwarven** uses the full word list from before: "friend", "mate", "buddy" and "pal" become lad or lass
  from your target's gender (laddie or lassie at Strong), and stay as they are without a target. Also
  "guys" becomes "lads", "nope" becomes "nae", and Strong covers more words (hasnae, werenae, and
  "dont" or "cant" typed without an apostrophe).
- "Evening" is left alone.

## [0.3.18] - 2026-11-24

### Changed
- The **Try it** box on the Voice tab changes as you type too, like the RP chat window. Choosing another
  accent or strength starts it again from the sample text in that accent.

## [0.3.17] - 2026-11-24

### Changed
- **Your accent shows as you type** in the RP chat window: each word changes as soon as you finish it,
  so you see what you will post before you send it.
- **Dwarven** now sounds like the game's dwarves (Falstad, Kurdran, quest text) instead of Scots:
  - Light: ye, yer, me, aye, lad/lass, -in'.
  - Medium: adds fer, tae, wi', an', 'em, 'tis, wee.
  - Strong: adds th', o', nae, och, cannae, dinnae, laddie/lassie.
- **Kaldorei** starts formal and saves Darnassian for Strong:
  - Light: no contractions ("I don't" becomes "I do not", "isn't it" becomes "is it not").
  - Medium: formal words (greetings, farewell, very well, thank you).
  - Strong: Ishnu-alah and Elune-adore.

### Fixed
- Words where "ing" is part of the word are left alone ("string", "spring", "during", "ceiling").
- An accent never changes its own words a second time (Draenei "by the Naaru" stays "by ze Naaru",
  Trollish "sometin'", Gilnean "smashin'").

## [0.3.16] - 2026-11-24

### Fixed
- Opening the RP chat could give "attempt to compare a secret string value" while nameplates were shown.
  The game hides who some nameplates belong to; RP Forge now skips those instead of failing (for
  portraits, "Name -> Target" and the typing indicator).

## [0.3.15] - 2026-11-24

### Added
- The RP chat window shows your accent above the typing box ("Accent: Dwarven, medium"). Click it to
  choose an accent and strength without leaving the chat, or to open the Voice tab and try it out.

### Fixed
- Pop-up menus open upwards when there is no room below them, and always stay on screen.

## [0.3.14] - 2026-11-24

### Fixed
- An error ("bad argument #1 to 'UnitFullName' ... Secret values are only allowed during untainted
  execution") could appear when someone's profile arrived while a player tooltip was open. The game now
  hides which unit a tooltip shows in some cases; RP Forge then uses the player under your mouse.

## [0.3.13] - 2026-11-24

### Added
- **Accents.** A new **Voice** tab in the profile editor lets each profile pick an accent and a strength
  (Light, Medium or Strong):
  - Alliance: Dwarven, Gnomish, Kaldorei, Draenei, Gilnean.
  - Horde: Orcish, Trollish, Forsaken, Tauren, Sin'dorei, Goblin.
- The accent changes what you post from the RP chat window: everything you say or yell, and only the
  words in "quotes" when you emote. *Actions*, ((OOC)), links and colour codes are left alone. Capitals
  are kept ("You" becomes "Ye", "YOU" becomes "YE").
- **Try it** on the Voice tab shows your own text and an emote with the accent applied.
- The RP chat typing box shows your accent in its corner.

## [0.3.12] - 2026-11-24

### Changed
- The RP chat typing box has no Say, Emote and Yell buttons any more. Type **/s**, **/e** (or /me) or
  **/y** at the start, like in the game's chat, to switch; the command disappears and the box shows
  "Say:", "Emote:" or "Yell:" with its border and text in that chat colour. It stays in that mode until
  you switch again.

## [0.3.11] - 2026-11-24

### Added
- **Typing indicator** in the RP chat: "Kiri Stormcrest is typing..." appears above the typing box while an
  RP Forge user near you writes in their RP chat, and disappears when they post, empty their box or stop
  for a few seconds. Others see the same when you type. It only goes to RP Forge users you can see or
  heard recently, by invisible addon whispers. **Settings > General > Typing indicator** turns it off.

## [0.3.10] - 2026-11-24

### Fixed
- Opening the RP chat gave the error "Cannot set tex coords when texture has mask" when a message came
  from someone out of sight with no profile icon (shown with their class icon).

## [0.3.9] - 2026-11-24

### Changed
- RP chat portraits use the same thin accent-coloured ring as the Home portrait, instead of the thick
  gold border.

## [0.3.8] - 2026-11-24

### Changed
- The round Home portrait now has a thin ring in the theme's accent colour, matching the square frame,
  instead of the thick gold border.

## [0.3.7] - 2026-11-24

### Changed
- The **Square** portrait shape no longer shows a moving 3D model. It uses the same still portrait as
  Circle, cropped to fill the square.

## [0.3.6] - 2026-11-24

### Fixed
- The round Home portrait had blocky orange corners instead of a frame. It now sits in the game's gold
  round border, the same one the RP chat uses.

## [0.3.5] - 2026-11-24

### Added
- RP chat shows **whom a message was aimed at**: "Kiri Stormcrest -> Sigoblanc Fireheart says:", using
  roleplay names when known. For other players this works when the game can see them (target, mouseover,
  group or nameplates).

### Changed
- Messages in a row from the same person now stay together under one name and portrait until someone
  else speaks, they switch between Say, Emote and Yell, change target, or pause for more than 15 minutes
  (it was 2 minutes, too short for RP). Point at a grouped message to see its time.

## [0.3.4] - 2026-11-24

### Added
- A **cogwheel** in the RP chat title bar opens Settings > Appearance, where the RP chat layout is chosen.

## [0.3.3] - 2026-11-24

### Added
- A **typing box** at the bottom of the RP chat window:
  - **Say**, **Emote** and **Yell** buttons choose how you post; it remembers your last choice. Starting
    with /s, /e (or /me) or /y switches for that post.
  - **Enter** sends, **Shift+Enter** starts a new line, Escape leaves the box. The box grows as you write.
  - Long posts are split at word boundaries into several messages marked **(1/3), (2/3), (3/3)**; a
    counter shows how many posts it will be. New lines become spaces, as the game can't send them.

### Fixed
- The RP chat was hard to read on the **Parchment** theme. Parchment now uses dark chat colours (ink for
  Say, amber for Emote, deep red for Yell), and very light class colours are darkened for names.

## [0.3.2] - 2026-11-24

### Added
- **Settings > Appearance > Portrait shape** for your portrait on Home:
  - **Circle** (the default): a round portrait in a ring of the theme's colour.
  - **Square**: a close-up of your character that fills the whole square.

### Fixed
- The Home portrait was round inside a square frame.

## [0.3.1] - 2026-11-24

### Fixed
- A warning, "Binding header RPFORGE was attempted to be loaded more than once", after logging in.

## [0.3.0] - 2026-11-24

The RP chat window, the start of the Chat & Session Log milestone.

### Added
- An **RP chat** window: only Say, Emote and Yell from people nearby, without trade, guild or system
  messages. Your normal chat stays as it is.
  - Each message shows the speaker's **portrait** in a round frame (their profile icon or class icon when
    the game can't show them), their **roleplay name** in its colour, and the time.
  - Speech in "quotes" inside emotes is coloured like Say; ((OOC)) text is dimmed.
  - Several messages in a row from the same person share one name and portrait.
  - Move it by its title bar and resize it from the corner; it remembers where it was and keeps the last
    messages after a reload.
- Open it with the **RP chat** button on Home, `/rpf chat`, or a key you set under Key Bindings >
  AddOns > RP Forge (there's also a key for the RP Forge window).
- **Settings > Appearance > RP chat layout:** game style (Kiri says: Well met.) or story style
  (Kiri: "Well met.").

## [0.2.15] - 2026-11-24

### Changed
- The **Settings** button in the title bar is a cogwheel again, coloured by the theme. The cogwheel
  image comes from an icon pack (see `NOTICE`).

## [0.2.14] - 2026-11-24

### Changed
- RP Forge no longer uses image files of its own; everything is drawn with simple shapes and text, or
  uses the game's own art.
  - The title bar has a **Settings** text button (highlighted while Settings is open) and a text **X**.
    The bug report window has the same X.
  - Your portrait on Home sits in a square frame with a thin border in the theme's colour.
  - Traits show as flat **pips** instead of round dots: faint when empty, full colour when filled.

## [0.2.13] - 2026-11-24

### Changed
- The Traits tab in the profile editor uses the same **dots** instead of sliders: click a dot towards the
  side that fits your character; click the same dot again to go back to balanced.

## [0.2.12] - 2026-11-24

### Changed
- Traits on profiles show as **dots**, like a tabletop character sheet: five on each side, filled from the
  middle towards the side the character leans to. One dot is a slight lean, five is completely; no
  filled dots means balanced. The side they lean to is highlighted.

## [0.2.11] - 2026-11-24

### Added
- A **Profile** page in the side menu, under Character: your own profile shown the way other players
  see it, with **Edit profile** and your profile switcher at the top. With Keep Total RP 3, it shows
  your Total RP 3 profile and **Edit in Total RP 3**.

### Changed
- **Edit profile** moved from the Home banner to the Profile page. **Done** in the editor goes back to it.
- `/rpf view` without a player targeted opens your Profile page.

### Fixed
- The People page could fail to open with "integer overflow" when someone's icon came from Total RP 3 in
  its packed form. Icons from other addons (including atlas icons) now show correctly everywhere.

## [0.2.10] - 2026-11-24

Viewing profiles, finishing the Profile & Persona milestone.

### Added
- A **People** page (side menu, under Character): everyone whose roleplay profile RP Forge has heard,
  most recent first, with their icon, roleplay name, title, race and class, status and when you last saw
  them. Search by name, title or race. Click someone to open their profile.
- A **profile viewer**: icon, name and full title, status, what they're doing, their OOC note, details
  (nickname, pronouns, age, height, eyes, birthplace, home, house, motto), first impressions, traits,
  appearance and history, and **Play theme** for their theme tune. It works for profiles from RP Forge,
  Total RP 3, MyRolePlay and XRP.
- `/rpf view` opens your target's profile, or your own when you have no player targeted.
- RP Forge keeps the profiles it hears (up to 500 people), so they can be read later, even offline. It
  does this also when Total RP 3 shares your profile.

## [0.2.9] - 2026-11-24

### Added
- **Theme tune** on the Persona tab: choose a song from the game's music. **Choose...** opens a
  searchable list of every track with its length; **Play** previews a track, clicking a row picks it.
  Play, stop or clear your tune from the Persona tab.
- Total RP 3 users can play your theme tune from your profile. **Move my profiles to RP Forge** also
  copies Total RP 3 theme tunes.

## [0.2.8] - 2026-11-24

### Added
- **Class colour presets** for your name colour: a row of swatches under Name colour, your own class first.
  Point at one to see the class; click to use it.

## [0.2.7] - 2026-11-24

### Added
- **Search** in the icon picker: type part of a name (for example sword, fire or book) to find icons
  among all of the game's icons. Point at an icon to see its name.

### Notes
- Icon names come from LibRPMedia, a shared roleplay library (public domain), included with its WoW
  Forever data. RP Forge is larger because of it (about 1.8 MB).

## [0.2.6] - 2026-11-24

Persona: how your character comes across.

### Added
- A **Persona** tab in the profile editor:
  - **Profile icon**, chosen from the game's own icons.
  - **Name colour** for your roleplay name.
  - Up to five **first impressions**: an icon, a title and what people notice.
- A **Traits** tab: up to ten trait sliders (for example Brave or Cautious), your own or from a list of
  common pairs.
- Home shows your first impressions as icons under the banner (hover to read them) and your name in your
  name colour.
- Total RP 3 users see your icon, name colour, first impressions (as glances) and traits.
- With **Keep Total RP 3**, Home shows your Total RP 3 glances and name colour. **Move my profiles to
  RP Forge** now also copies glances, custom traits, name colour and icon.

### Fixed
- An error ("Chomp.NameMergedRealm: expected a full name") could appear while standing near other
  players, when the game hadn't loaded someone's full name yet. ([#7](https://github.com/NotThatSiri/RPForge/issues/7))

## [0.2.5] - 2026-11-24

Choosing between Total RP 3 and RP Forge.

### Added
- When Total RP 3 is installed, RP Forge asks once what you'd like to do:
  - **Keep Total RP 3 for my profile:** Total RP 3 keeps editing and sharing your profile. Home shows your
    Total RP 3 profile, and **Edit in Total RP 3** opens it.
  - **Move my profiles to RP Forge:** every Total RP 3 profile is copied into RP Forge (names, titles,
    identity, status, currently, OOC note, appearance, history), then Total RP 3 and its add-ons are turned
    off and the game reloads. Total RP 3's saved data is kept.
  - **Decide later:** asks again at the next login.
- If you moved to RP Forge and Total RP 3 is turned on again, RP Forge asks again.
- **Settings > General** shows your choice, with **Choose again**.

## [0.2.4] - 2026-11-24

Sharing your profile with other roleplay addons.

### Added
- Players using Total RP 3, MyRolePlay or XRP can now see your RP Forge profile: your name, title, full
  title, status, what you're doing, your appearance, history and the other details.
- Player tooltips show other players' roleplay name, full title, status (In character, Looking for RP,
  Out of character) and what they're doing, if they use a roleplay addon.
- RP Forge remembers the profiles it hears, ready for a People page later.
- `/rpf sharing` says which addon shares your profile.

### Notes
- Only one addon can share your profile. If Total RP 3 (or MyRolePlay, XRP or Kinship) is running, it
  keeps doing so and RP Forge stays quiet; choosing between them comes in a later build.
- Profiles travel through LibMSP and Chomp, the shared libraries these addons use (see `Libs/README.txt`).

## [0.2.3] - 2026-11-24

### Fixed
- The background page listed races that only NPCs have (such as the Broken, Fel Orcs and Forest Trolls),
  which have no picture. It now only lists playable races.

## [0.2.2] - 2026-11-24

### Changed
- **Change background** opens a page of previews instead of a long list: a scrolling grid with a strip of
  each picture and its name. Click one to use it; **Done** goes back to Home.

## [0.2.1] - 2026-11-24

A new Home: your character's banner.

### Added
- **Banner** at the top of Home: your character's portrait in a ring, your RP name, your full title in
  < >, your race and class, and your guild.
- **Banner background** from the game's own pictures: it starts with your race's dressing-room background.
  **Change background** picks another race's. The choice is saved with each profile.
- **Status** buttons under the banner (In character, Looking for RP, Out of character) and your
  "currently" line. Click the line to change it.
- `/rpf profile` opens the profile editor.

### Changed
- The profile editor opens from **Edit profile** on Home instead of the side menu. **Done** goes back to
  Home.
- The RP Forge card (version, players heard, "Who's around?") sits under the status.

## [0.2.0] - 2026-11-24

Your roleplay profile.

### Added
- A **Profile** page in the side menu, under Character.
  - **Identity:** first and last name, title, full title, nickname, pronouns, race, class, age, height,
    eyes, birthplace, home and house.
  - **Status:** In character, Looking for RP or Out of character; what you're doing right now; an OOC
    note; a motto.
  - **About:** appearance and history.
  - Everything saves as you type. Your name shows at the top as others will see it, with your full
    title under it in < >, like Total RP 3.
- Several profiles: make new ones, copy, rename, delete and switch between them. Profiles are shared by
  all your characters; each character remembers which one it uses.
- The page uses the full width. A **Profile** button next to your name opens a menu to switch profiles
  or make, copy, rename and delete them.
- Thin scrollbars in the theme's colours, shown only when there is something to scroll.
- The window background is fully solid, so nothing behind it shows through.
- New profiles start Out of character, so nobody is shown as IC until they choose it. Copies keep the
  status of the profile they were copied from.

## [0.1.3] - 2026-11-24

Bug reports, finishing the Foundation milestone.

### Added
- `/rpf bug` and a **Report a bug** button on the About page open a window with everything a bug report
  needs: your RP Forge and game versions, your settings, your other loaded addons and the recent errors.
  Copy it into the bug report form on GitHub (the link is in the window).
- RP Forge now also keeps errors that happen in its buttons and windows, not just in its background work.
  Errors from other addons are left alone. This also works alongside BugGrabber and BugSack.
- The first time something goes wrong in a session, RP Forge says so once in chat and points to `/rpf bug`.
- The About page shows how many errors are logged.

## [0.1.2] - 2026-11-24

The RP Forge window, in its own look.

### Added
- The RP Forge window. `/rpf` opens it (`/rpf open` too).
  - Drag the title bar to move it; it remembers where you left it.
  - Escape or the X closes it. `/rpf reset` moves it back to the middle of the screen.
- A side menu with the main pages:
  - **Home:** your version (and whether a newer one is out), how many RP Forge players were heard, and
    a "Who's around?" button.
  - **About:** credits, licence and a link to the GitHub page to copy.
- **Settings**, opened with the cogwheel next to the X. Click it again to go back to the page you were on.
  - **General:** player messages and debug messages on or off, and a button to move the window back to
    the middle.
  - **Appearance:** themes and the minimap button.
- Three themes: **Parchment** (warm paper and dark ink, the default), **Forge** (charcoal with an ember
  glow) and **Arcane** (slate blue with a teal light). They change the window straight away.
  `/rpf theme parchment`, `forge` or `arcane` works too.
- A minimap button with an anvil. Left-click opens or closes RP Forge, right-click opens Settings >
  Appearance; drag it to move it around the minimap. `/rpf minimap` shows or hides it.
- RP Forge's own cogwheel and X icons, coloured by the theme.

### Changed
- `/rpf` on its own now opens the window. `/rpf help` lists the commands.

## [0.1.1] - 2026-11-24

### Added
- Update notice: RP Forge tells you when another player has a newer version. You hear it once per
  session, and again at login if that version was seen in the last 3 days.
- `/rpf who` lists the RP Forge users around you (guild, group and the RP Forge channel) and their
  versions. Newer versions show in green, older ones in orange.
- `/rpf network` turns player messages on or off.
- RP Forge joins a hidden channel, `RPForgeNet`, to reach players outside your guild and group. It does
  not show in your chat.
- Licensed under the Apache License 2.0 (`LICENSE`, `NOTICE`).

## [0.1.0] - 2026-11-24

### Added
- Addon skeleton for WoW Forever.
- Saved data for the account and for each character, with automatic upgrades between data versions.
- Error log: errors inside RP Forge are caught and kept so they can be reported.
- `/rpf` commands: `help`, `version`, `errors`, `debug`.
