# RP Forge Roadmap

RP Forge is a roleplay addon for World of Warcraft Forever. It works alongside Total RP 3 and adds its own
systems on top. Everything that makes up the world (places, items, quests, vendors, campaigns) is made by
players in game, not hard-coded into the addon. It is built for Horde and Alliance alike.

## Versioning

RP Forge uses [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`.

- **Before 1.0 (`0.x`):** each minor version is one milestone below. Every build handed over to try in
  game gets the next patch number and a tag, so the number in game always says exactly which build it
  is: `0.2.0`, `0.2.1`, `0.2.2` and so on. Several small changes made together go into one build.
  Starting the next milestone resets it: `0.3.0`.
- **Release candidates:** `1.0.0-rc.1`, `1.0.0-rc.2` before the 1.0 release.
- **From 1.0:** major for changes that break saved data or compatibility between players, minor for new
  features, patch for fixes.
- **Saved data** and **player-to-player messages** have their own version numbers. Saved data upgrades itself
  when its version changes.
- The version lives in `RPForge.toc`. Every version gets one `CHANGELOG.md` entry and a git tag (`v0.1.0`).

## Milestones

| Version | Milestone | Contents |
|---|---|---|
| 0.1 | Foundation | Addon skeleton, saved data with upgrades, player messaging with a version check, UI kit, settings, error log and bug report |
| 0.2 | Profile & Persona | Own profile and IC/OOC/LFRP status; works with Total RP 3 both ways; first impressions, traits, tooltip and target info |
| 0.3 | Chat | RP chat window, typing indicator, accents for Alliance and Horde races and your own accents, mentions, chat log |
| 0.4 | Journal | The people you meet and choose to add, how you know them and what you did together; your road: quests, items, places and events |
| 0.5 | Character | 5e-style character sheet; effects (timed buffs and debuffs that change sheet values); Health |
| 0.6 | Places & Triggers | Save places (spot, size, type); When / If / Then rules; automatic effects such as resting at a campfire |
| 0.7 | Items & Coins | Item maker and bag; RP gear with stats and an equipment window; bags and containers; giving items and RP coins; vendors |
| 0.8 | Blueprints | A node editor: connect starts, checks, logic (If, And, Or, Not, chance, wait) and actions; the one engine behind items, places, rules and everything after |
| 0.9 | Packs & Quests | Share items, effects, places, rules and blueprints in packs; quests with objectives that complete themselves; bounties and contracts using the same checks |
| 0.10 | Languages | RP languages in your speech and the game's chat: fluency, broken speech, learning by hearing, lessons from a friend, full immersion per channel, accents (built on Glyphic, MIT) |
| 0.11 | Professions & Business | Professions trained by doing; gathering in places; crafting; player businesses |
| 0.12 | Progression & Houses | Renown, achievements and seasons from visible rules with caps and a log; surname Houses; guild companies with automatic membership |
| 0.13 | Campaigns | Tools for storytellers: run campaigns, hand out quests and items, follow the party |
| 0.14 | Sessions | IC session manager: automatic sessions with who, where, how long and the transcript, part of a campaign when there is one; linked from the Journal |
| 1.0 | Release | Feature freeze, group testing, polish, guide, public release |

The session log comes after Campaigns so a session can say which campaign it belongs to. Campaigns and
Sessions may move to 1.1 if that gets 1.0 out sooner. Blueprints come before Packs so packs carry them
from the start, and before Quests so quests are built on them.

## 0.2 Profile & Persona in detail

RP Forge shows Total RP 3 profiles and sends its own to Total RP 3 users, using the profile format that
Total RP 3, MyRolePlay and XRP share. When Total RP 3 is installed too, RP Forge asks once whether to keep
Total RP 3 for the profile (RP Forge reads it and adds its own parts) or to move the profiles into
RP Forge (Total RP 3 is then turned off; its saved data is kept). First impressions and traits are shared
with Total RP 3's glances and traits rather than kept twice.

| Order | Part | Contents |
|---|---|---|
| 1 | Your profile | Profile page: identity, status, about; several profiles to switch between |
| 2 | Home | Your character's banner: portrait, name, full title, race, class, guild; changeable background; status |
| 3 | Sharing | Send and receive profiles in the shared format; names and status in tooltips; remember people met |
| 4 | The Total RP 3 link | One-time choice; read Total RP 3 profiles; move Total RP 3 profiles into RP Forge |
| 5 | Persona | First impressions, trait sliders, name colour, profile icon, theme tune |
| 6 | Viewing profiles | Open anyone's profile; a People page of everyone met |

Home grows with each milestone: cards for people met, sessions, health, quests and progress appear as
those parts arrive.

## 0.3 Chat in detail

| Order | Part | Contents |
|---|---|---|
| 1 | RP chat window | Its own window with Say, Emote and Yell nearby: round portraits, roleplay names, coloured speech, dimmed OOC; game or story layout |
| 2 | Typing box | Multi-line typing in the RP chat window; Say / Emote / Yell; long posts split with (1/3) markers |
| 3 | Typing indicator | "Kiri is typing..." above the box, between RP Forge users nearby |
| 4 | Accents | Starter accents for Alliance and Horde races at three strengths |
| 5 | Your own accents | An editor for word swaps and endings |

Done in 0.3.41, with more than planned: whispers window, names and mentions, a message menu and chat log,
Group only, OOC brackets, game emotes in the RP chat box, and What's new. The session log and Sessions page
that were parts 6 and 7 moved to 0.12 Sessions.

## 0.4 Journal in detail

A journal of your travels, for IC and OOC alike, kept only on your computer. People are only in it when you
add them; RP Forge still remembers the profiles it hears, so tooltips and inspecting work for anyone.

| Order | Part | Contents |
|---|---|---|
| 1 | People you add | The People page becomes the Journal's people: only people you add. Right-click someone (in the world, their portrait, their name in chat, an RP chat message) to Inspect them or Add to Journal |
| 2 | A person's page | Who they are (from their profile); how you're connected (same guild and rank, friends list, grouped now, uses RP Forge); your IC and OOC relationship (Avoid is OOC only); notes, tags and alts |
| 3 | Relationships | Your character and a counterpart (someone in your Journal, or any name you type, such as an NPC); what each is to the other, family or not; the opinion each shows of the other, -5 to +5; in advanced, the real opinion each way, how much it matters to each, and how honest each is. Fill in both sides yourself, or send your half to a counterpart who uses RP Forge to fill in theirs (only shown opinions travel) |
| 4 | Diary | Your own journal, by day: dated entries you write, each in character or out of character, with the date and place filled in. An entry can be about your own character or name people from your Journal; a person's page lists the entries about them. Browse by day and month, search, and filter by person or IC/OOC |
| 5 | Your road (activity tracker) | Written into the Diary automatically, in an RP voice: quests taken, finished and laid aside; notable items; places visited; events such as levels, deaths and dungeon runs. Each day shows your own entries and your road together |
| 6 | Together | For each person: first met, last seen, how often and how long; a timeline of what you did together (grouped, traded, duels, dungeons, quests, roleplay in the RP chat) alongside your Diary entries about them |
| 7 | Home | Journal cards on Home: people met lately, today's Diary, and the last day's road |

Done in 0.4.31, with more than planned: map snapshots of each day (your path, a dot for everything that
happened, the whole zone from the game's own map tables), the Book (each day written out in your
character's voice with a snapshot of every place you stayed), stays and time together, flights and new
gear, sharing relationships, and an editor to change, remove or add events on your road.

## 0.5 Character in detail

A light, roleplay-friendly take on a 5e character sheet: quick to fill in, easy without knowing D&D, and
able to grow towards full 5e later.

| Order | Part | Contents |
|---|---|---|
| 1 | Dice roller | Dice by expression (2d20+3) with a reason; a button for each die (d4 to d20), + and - for the number added; hidden rolls; a log. Normal rolls use the game's own /roll, so the results can't be faked; the total shows in the RP chat for you and RP Forge users with you |
| 2 | Character sheet | The six abilities and their modifiers, a handful of RP-friendly skills, and notes; roll a check straight from the sheet |
| 3 | Health | Your character's health, shared with RP Forge users (on your tooltip and profile) so roleplay fights read the same for everyone |
| 4 | Effects | Timed effects you put on yourself (Bleeding, Blessed...) that change your sheet or your health. A storyteller giving effects to others comes with Campaigns (0.13), places giving them with Places & Triggers (0.6) |

## 0.6 Places & Triggers in detail

Places you save in the world, and simple rules that make things happen there, for your own character.
Rules a storyteller runs for a group come with Campaigns (0.13); sharing places comes with packs (0.7).

| Order | Part | Contents |
|---|---|---|
| 1 | Effects, part 2 | Save your own effects to use again; icons for effects; effects that change one skill or your max health; others' effects explained (what each does) on their profile |
| 2 | Places | Save a place where you stand or by clicking the map: name, size (10 to 100 yards), kind (tavern, camp, home, shrine, market, danger...); RP Forge knows when you enter, stay in or leave one. For your account, so all your characters can use them |
| 3 | Rules | When (enter, leave, stay N minutes, an emote there) / If (In Character, an effect or not, health below, time of day) / Then (add or remove an effect, heal or take damage, a line in your RP chat, a line on your road); ready-made rules to start from (campfire rest, tavern, shrine, danger) |
| 4 | Seeing places | A Places page with a map snapshot and the rules of each; your places as markers on your road's maps |

## 0.7 Items & Coins in detail

Items, gear, coins and shops for roleplay. **Roleplay only:** RP Forge items, gear and coins are made up
for your stories. They are not game items or gold, have no gold value, and are never traded for gold.
RP Forge never touches the game's items, equipment, trade window, mail, auction house or money, and
says so wherever items or coins change hands.

| Order | Part | Contents |
|---|---|---|
| 1 | Items and your bag | Item maker (name, icon, quality, kind or your own kind, words, stack size, what using it does: an effect, healing, a line in your RP chat or on your road, used up or not); a bag of 32 slots per character; rules can check for and give or take items |
| 2 | Equipment | An equipment window like the character pane (head to feet, neck, two rings, two trinkets, main and off hand, shirt, tabard), RP gear only; items get a slot and stats when worn (abilities, skills, max health, health per minute); Armor on the sheet; weapon damage and an Attack roll in the dice roller; others can see what you wear |
| 3 | Containers | Bag slots: bags that make your bag bigger; containers you open (a lockbox, a letter case), limited to some kinds, locked with a key item; no containers inside containers |
| 4 | Giving and coins | Give items to someone nearby with RP Forge (they accept or decline); RP coins (gold, silver, copper; roleplay only); item links in the RP chat; an item's price; giving away keeps the design with the copy |
| 5 | Vendors | Your own stand that others nearby can buy from with RP coins; shops at your places |

## 0.8 Blueprints in detail

A node editor: nodes on a canvas, joined by wires. White arrows say what happens next; yes/no wires carry
checks into logic. Nodes only do what RP Forge provides (no typed code), so a shared blueprint can't do
harm, never touches real items or gold, and never speaks for you in the game's chat.

| Kind | Nodes |
|---|---|
| Starts | An item used, received, thrown away, equipped or opened; arriving at, staying at or leaving a place; an emote; a dice roll; health below; a time of day; later, quest steps |
| Checks | In character, has an effect, has an item, health below, time of day, at a place, a skill check against a number |
| Logic | If, And, Or, Not, random chance, once only, wait, count |
| Actions | Add or remove an effect (pick one or make one inside the node), heal, damage, give or take an item, a line in the RP chat or on the road, a message on screen, a sound |

The simple Rules form stays as the easy way in, with "Open as blueprint" for more; items' "when used"
becomes a small blueprint. Numbers on wires (a roll's result as the amount healed) can come later.

| Order | Part | Contents |
|---|---|---|
| 1 | Editor and engine (0.8.0) | The canvas, wires, starts, checks, If/And/Or/Not, actions; Forge > Blueprints |
| 2 | More nodes (0.8.1-0.8.2) | Chance, once, every Nth, wait, skill check, make an effect, message, sound; Open as blueprint from items and rules; an item's blueprint travels with it (giving, trading, selling) |
| 3 | Blueprints that belong to things | A **Workflow** tab in the item maker that opens the item's own blueprint, like TRP3 Extended's workflows; item blueprints grouped under their item in Forge > Blueprints (the list keeps the free-standing ones: places, emotes); container nodes (Is it locked? Unlock it, Lock it, Open it) so a container's right-click can run its blueprint (a lock pick and a skill check instead of only a key); fold the node groups; copy and paste nodes; notes on the canvas; a check for mistakes (no start, a node joined to nothing, an If without a check, an item that's gone) |

Blueprints that belong to a thing travel with it and are edited from it. Quests and adventures (0.9) use the
same: a quest's steps and what happens at each are its own blueprints, part of the quest, shared with it.
Effects on other players (with their consent) wait for Campaigns.

## 0.9 Packs & Quests in detail

| Order | Part | Contents |
|---|---|---|
| 1 | Packs (0.9.0) | Bundle items (with their workflows), effects, places (with their shops), rules and blueprints; share as a code or send to your target; see what's inside before adding; switch off or remove |
| 2 | Quests (0.9.1) | Forge > Quest maker: a name, words and up to six steps, each built from the quest's own blueprints; give a quest to your target; Character > Quests, the quest log |
| 3 | Bounties and contracts (0.9.2) | A quest offered as a bounty with a reward in RP coins (set aside while it runs) and, for a contract, a deadline; stays linked, so steps come back and the reward is offered on completion |
| 4 | NPCs and Wanted (0.9.3) | World > NPCs: game NPCs you target and NPCs of your own (played by someone); Wanted bounties on an NPC or a player (find, defeat, bring in); Meet someone, Defeat someone (a kill while targeted, a duel won), Reported done and Ask them to confirm; a wanted player is told and can say no |

## 0.10 Languages in detail

Built on Glyphic by JesseMods (MIT licence, credited in CREDITS.md): its languages, Blizzard's word lists, its
accents and its full immersion, with these changes.

| Order | Part | Contents |
|---|---|---|
| 1 | Engine (0.10.0) | Glyphic's language engine, word lists and accents in RP Forge, replacing RP Forge's accents; `*actions*`, (OOC) and links are never translated |
| 2 | Speaking (0.10.1) | A language picker on the RP chat box; the game's chat box translated too; translations sent through RP Forge's messaging (only the real words, in parts when long), so long lines decode; your languages come from your RP profile's race, not your game race |
| 3 | Understanding and fluency (0.10.2) | One fluency per language (0-100%) that alone decides how much you understand and how well you speak; ranks that say what each level does; learning by hearing, from tagged lines and the game's own languages alike |
| 4 | Full immersion (0.10.3) | Languages you don't know stay unreadable, Common included; its own channel list, separate from the one for translating, so /p can stay readable |
| 5 | Lessons (0.10.4) | Someone fluent teaches you: right-click > Teach a language; their words count more while it lasts, and a quiz card (one of their words, four meanings) gives fluency for right answers; a daily limit for each pair |

## Principles

- **Players decide.** Content is made in game and shared in packs; the addon provides the tools.
- **Nothing counts in secret.** Progress (renown, achievements, levels) only comes from rules a player can
  see, with caps and a log of why it was given.
- **Both factions.** Faction changes flavour and wording, never what a player can do.
- **Our own code.** Other addons are studied for ideas only; no code is copied from them.
