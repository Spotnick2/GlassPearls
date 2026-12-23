# Changelog

## v1.7.2 - 2026-12-23

Balnazzar's Real counts when you loot it, and restock and the tool protection know the game's latest items.

- **Loot the boss's Real**: Balnazzar's Real is now seen taken, so the reminder ends when you loot it. Four bosses of
  the Shaper's Terrace were missing: Cinder, Snowtalon, Bolt and Vitrix. `/gpearls reals dismiss`, or the button in
  its settings, ends the reminders still waiting (#218).
- **Restock**: food and water values follow the game's December changes (the Manna Biscuits, Essence Mango, Blessed
  Sunfruit, Morning Glory Dew), and it knows Warm Apple Juice, Precision Arrow, Doomshot, Rockshard Pellets and
  Miniature Cannon Balls (#205).
- **Bags full helper** and **sell junk**: six more tools they never destroy or sell: Pip's Skinner, Yeti Skinner,
  Twilight Forgehammer, Combat Tuning Wrench, Quel'Serrar and Quel'Shalla, the Perfect Darkness (#205).

## v1.7.1 - 2026-12-17

The junk seller copes with an item you can still trade, and Forever's raids are on the map.

- **Sell junk & repair**: an item you can still trade (looted in a group in the last two hours) no longer stops the
  whole sale. The game asks before selling it; the junk seller now waits for your answer, then sells the rest, and
  doesn't offer that item again this session. Restock still buys once you've answered (#209).
- **Map landmarks**: the entrances of Forever's raids, Hyjal Summit (Mount Hyjal) and The Barrow Deeps (Mount
  Hyjal and Winterspring). Molten Core, Blackwing Lair and Zul'Gurub no longer have a pin: they aren't open on
  Forever.

## v1.7.0 - 2026-12-15

A new pearl, loot the boss's Real. The fixate and buff alerts' sounds survive a reload inside a dungeon.

- **Loot the boss's Real** (new, on by default): in the dungeons whose bosses each give a Tarnished Undermine Real
  once a day (Blackrock Depths and Spire, Dire Maul, Scholomance, Stratholme, Sunken Temple, Blackmaw Hold, the
  Shaper's Terrace), from level 52, after you kill a boss whose Real you haven't taken today: "Check <boss> for your
  Tarnished Undermine Real" in the middle of the screen and in chat, with a sound. The first comes 8 seconds after
  the kill (or when the fight ends), then one after each later fight, three at most; leaving the dungeon names the
  ones still waiting. Taking the Real from the loot window counts the boss as done until the daily reset. Nothing at
  the cap. `/gpearls reals` lists what's done today and what's waiting (#26).
- **Fixate alert** and **buff alerts**: logging in or reloading inside a dungeon no longer raises a burst of
  "action blocked" errors, and their sounds are no longer left off for the rest of the session. The game
  doesn't let add-ons set up those sounds while its add-on restrictions are on (inside instances, during
  encounters), so they now wait and are set up as soon as the restriction lifts. `/gpearls fixate` and
  `/gpearls buffs` say a sound is "held" and by what (#203).

## v1.6.0 - 2026-12-10

A new pearl, mute noisy sounds. The bags full helper now weighs auction prices, and low spell ranks checks macros
and Click Casting.

- **Mute noisy sounds** (new, off by default): while a mailbox, a merchant or the auction house is open, or
  always, mutes the wolves' idle, alert and aggro sounds (the shamans' Ghost Wolves around the auction house;
  every wolf, hunter pets too), Alchemy's crafting sound, and the crafting loop most professions share (First Aid, Tailoring,
  Cooking, sharpening stones). Each group has its own switch (#200).
- **Easy fishing**: the key now really turns on the game's Interact Key while you fish. Its two settings are protected
  from temporary changes, so the pearl never set them and reeling in worked only if you had turned the Interact Key on
  yourself. They're now changed for the cast and put back when it ends, unless you changed them meanwhile; the quest loot
  sparkle's stars share them (#198).
- **Restock**: food and drink values follow the game's build 71309. Most food and drink restores about 25%
  more, merchants' included, so it picks the same merchant food and water as before. A few with their own
  effect don't (the Manna Biscuits, Essence Mango, Scorpid Surprise, ...), and Murloc Fin Soup now restores
  as much as level 5 food. Food or water you carry that now restores less than what the merchant sells no
  longer counts toward your target (#176).
- **Training reminder** and **train all**: the trainer lists are refreshed; a rogue who knows Shank 2 is never
  told Shank 1 is waiting (#152, #176).
- **Map landmarks**: a dungeon's or raid's levels are now the game's own group finder ranges, so several
  moved (Wailing Caverns 15-24, Dire Maul East 54-60 and West and North 56-60, Stratholme 58-60, ...), and the
  four new dungeons show a maximum too (Hall of Thanes 13-20) (#160).
- **Map landmarks**: flight points are drawn once each. Every zone listed its whole continent's, so the
  continent map stacked about two dozen copies of each. The Eastern Plaguelands towers and the game's retired
  flight points are no longer shown, and Nighthaven's druid flight point shows to druids only (#181).
- **Map landmarks**: the five newest dungeons have their entrance: The Shaper's Terrace (Un'Goro Crater),
  Blackmaw Hold (Azshara), Alcaz Prison (Dustwallow Marsh), The Drowned City (Stranglethorn Vale) and
  Krol'dok Stronghold (Riverglades) (#158). The skyboats between Zephras Isle and Dalaran, and between Zephras
  Isle and the cliffs north of Thunder Bluff, are shown at both ends (#180).
- **Social automation**: after it accepts a group invite, the invite window closes once you've joined, instead
  of staying on screen (#186).
- **Low spell ranks**: a macro on your bars that casts a low rank is now listed. The game reports a macro's
  button differently than documented, so until now none was found (#159). Only a macro whose text names a
  rank (`Flamestrike(Rank 3)`) is listed: one with no rank casts your highest (#196).
- **Low spell ranks**: spells bound in Click Casting are checked too. A binding made with a lower rank keeps
  casting it, so it's listed "in Click Casting", and Update or Update all raises it to your highest rank.
  Close Click Casting's own window first (#156).
- **Sell junk & repair**: a damaged item is valued at what the merchant actually pays, its tooltip price, so
  the "worth" total and the cheapest-first order are right for worn gear (#161).
- **Bags full helper**: Esc closes it, like the X (#155). Loot worth exactly as much as the cheapest item it
  could destroy is now "not worth picking up", since that swap gains nothing (#153). A warlock's Drain Soul on
  a kill with full bags no longer opens it to make room: the error comes from the Soul Shard, and there was no
  loot to make room for (#154).
- **Bags full helper**: one list, cheapest first. White food, drink and items with a use now sit in that list
  next to the greys, so a stack of cheap bread is suggested first when it's worth the least. The arrows still
  browse to another item. With Glass House installed, an item is worth the higher of its vendor price and a
  recent auction price (Glass House's market value when it has one, so a single cheap listing doesn't set it;
  marked "(AH)"), for your bags and for the loot, so something that sells well at the
  auction house is no longer suggested as cheap junk. An item not yet loaded by the game is asked for and
  considered once it arrives. "Greys first" is gone, and `/gpearls cheapest` lists the first three (#194).
- **Sell junk & repair** and **junk spotlight**: grey items in your reagent bag are sold and marked too (#157).
- `/gpearls version` names the client build and no longer a build the add-on was "measured on" (#148).

## v1.5.0 - 2026-12-07

Two new pearls: bags for trades and group finder locations.

- **Bags for trades** (new, Social, on by default): when you start a trade, from a player's menu or with
  /trade, your bags open with the trade window and close again with it. Bags you already had open are left
  as they are, and nothing opens or closes in combat. A setting does the same when the other player starts
  the trade, another keeps the bags open afterwards. An add-on that replaces Blizzard's bags gets its window
  opened, but not closed (#177).
- **Group finder locations** (new, Social, on by default): hovering a listing in the group finder shows,
  under the game's tooltip, the zone of the player, or of a group's leader: the game gives no zone for the
  other members. No box when it gives none (#165, #167).
  - **The other members' zones, by /who** (a setting, off by default): the other members show "?" until you
    look them up. A left click on the listing, or a key (Key Bindings > Glass Pearls) while you hover it,
    sends one exact /who for the next one: one at a time, at most one every 5 seconds. The answer is the
    sub-zone, kept 15 minutes. Its two chat lines are hidden, except once you've sent a /who of your own that
    session (#168).
- **Social automation**: an accepted summon no longer leaves the game's summon window on screen, blank, after
  you arrive. It closes as the window's own Accept button would. It is left when another window is open
  or with the gamepad interface on (#171).
- **The compass** (library books and waypoint routes) is now drawn by LibCompass-1.0, the ring NodeRadar
  uses: the same look, the route's step number in the lens. Its default place moves a little to the left,
  beside NodeRadar's ring; a spot you dragged it to is kept (#172).

## v1.4.0 - 2026-11-28

An Update ranks button in the spellbook.

- **Low spell ranks**: an Update ranks button in your spellbook (bottom left) checks your action bars and
  puts the highest rank on them in one click, whenever you like; what it can't change (macros) is listed.
  It can be switched off in the pearl's options (#162).

## v1.3.0 - 2026-11-22

A new pearl: camp timers.

- **Camp timers** (new, Interface, on by default): while you rest in a Cozy Sleeping Bag, a bar shows your
  Well-Rested stacks and the time to the next one, and a 10 second countdown (with the game's countdown
  sound) before the third, or, already at 3 stacks, before the minute that puts them back to their full 2 hours:
  get up when it says 3/3. Next to a campfire, a bar shows the time left until its camp benefits, gone once
  they're given. After a /reload the bag's time waits for its next stack (#149).

## v1.2.0 - 2026-11-19

A new pearl: the equipment set guard.

- **Equipment set guard** (new, Loot & Bags, on by default): you're warned before losing an item in one of
  your Equipment Sets. Destroying a set item keeps the game's own confirmation, with the sets named under
  it. Selling and disenchanting can't be stopped by an add-on, so at a merchant the tooltip says to take
  care, a set item you right-clicked there that leaves your bags is pointed to the Buyback tab, and during
  a Disenchant you're told which set item it may be on, so you can move or press Esc. Each warning has its
  own switch (#142, #144).
- **Easy delete**: never fills in DELETE for an item in an Equipment Set (#142).

## v1.1.0 - 2026-11-18

A new pearl, waypoint routes, and a vendor fix for auto gossip.

- **Waypoint routes** (new, Interface, on by default): paste `/way` lines (`/gpearls way paste`, or `/way`
  when no other add-on uses it) and follow them step by step. The compass under your character points at
  the current step; within 10 yards it's done and the next one is current. A step list shows each step's
  direction and distance (Previous, Next, or click a step), and numbered pins mark them on the world map
  and the minimap. The route is kept for your character until you clear it. Coordinates without a zone
  are the map you're on; a line with a zone name alone (`Duskwood`) makes the ones after it that
  zone's (#139).
- **Library books**: the compass is now shared with waypoint routes; a route, while you follow one, has it
  first (#139).
- **Auto gossip**: a vendor whose only option is to show its goods now opens them, even when the
  NPC would talk first (a new switch, "Always open a vendor's goods", on by default). And an option
  you keep choosing that auto gossip doesn't pick is now offered to always pick; until now a
  single option was never offered, even when it wasn't picked (#137).
- **Settings on your other accounts**: the account library is updated. A message is now credited
  only to the character it proves it came from, also right after you switch characters, and a
  last message sent as you log out reaches your other accounts.

## v1.0.2 - 2026-11-17

A hotfix for client build 70959.

- **Social automation**: group invites from people you know are accepted again. Since client build
  70888 every invite was left to you, read as a quest session (#133).

## v1.0.1 - 2026-11-16

A small fix release.

- **Bags full helper**: with "Loot window at cursor" on, near the right edge of the screen it now
  opens on the loot window's left instead of covering it (#129).
- **Low-rank buffs**: a buff recast at the same low rank over one you already have is now noticed
  too, not only a buff you didn't have (#129).

## v1.0.0 - 2026-11-15

The first release: 28 pearls, two looks of its own (WoW Forever and Pearl) or Glass UI's glass, a
pearl on the minimap, and your settings on all your own accounts.

- **The options window** (`/gpearls`): pages on the left (Home, each category of features,
  Settings), the features in two columns with one checkbox each, a gear beside a feature with
  options that opens its own panel (Reset, Help, Back to Main Menu), a `*` on a feature that needs
  a reload to switch off and a Reload button while one waits, and a search box over every feature.
  Esc closes it; Esc > Options > AddOns > Glass Pearls has a button to it. A feature's panel
  that is taller than the window scrolls; Buff alerts and Restock are laid out in two columns
  so they fit.
- **Two looks of its own: WoW Forever or Pearl**, the glass material, picked in Settings >
  Appearance (after a /reload) and asked once when none is chosen yet. With Glass UI installed,
  Glass Pearls follows its glass instead (Settings > "Use Glass UI appearance" turns that off), and
  Glass UI's tint and accent apply at once when you change them there, no reload needed.
- **A glass pearl on the minimap**: left-click opens the options window, right-click Settings; drag it
  around the minimap. Settings > "Show the minimap button" (or `/gpearls minimap`) hides it. Minimap
  button collectors pick it up like any other. The pearl is also Glass Pearls' icon in the AddOns
  list.
- Each feature is switched on or off on its own, and only your choices are saved.
- **Your settings follow you across your own WoW accounts** on the same Battle.net account,
  automatically: change something on one and the others pick it up, including an account that was
  offline at the time. The most recent change wins, setting by setting. Settings > "Share settings
  with my other WoW accounts" turns it off; `/gpearls sync` shows what was last sent and received.
  Keep all your accounts on the same Glass Pearls version: this one syncs more settings than the
  alphas, and an older alpha may stop accepting what a newer version sends.
- **Bags full helper** (Loot & Bags, on by default): when loot doesn't fit, it offers to destroy
  the cheapest item in your bags and loot in one click.
  - It only shows when an item really doesn't fit: a partial stack or a matching herb / mining bag
    counts as room. After "Inventory is full" at a node or quest object, it helps make room.
  - It offers grey items, or grey and white (white needs a second click), cheapest first by vendor
    value times stack, greys first. Quest items, tools, equipment-set items, consumables,
    containers, reagents, ammunition, recipes, keys and items with a use are never offered.
  - Browse the suggestions with < >, or never suggest an item again with the X (on all your
    characters and accounts); quest loot is picked first. When the loot is worth less than
    anything in your bags it says so, and "Choose anyway" is there if you want it.
  - When a white stack is cheaper than the suggestion (a few pieces of bread against a grey worth
    more), it shows under it too, so you can pick it instead: food and items with a use included,
    never quest items, tools, equipment-set items, companions or mounts. It needs a second click.
    The gear's "Also offer the cheapest white item" turns it off.
  - The gear: grey only or grey and white, greys first, the cheaper white item, and the
    never-suggest list. `/gpearls cheapest` shows the first suggestion, and the cheaper white
    item, any time.
- **Map landmarks** (Interface, on by default): dungeon and raid entrances, boats, zeppelins and
  the Deeprun Tram on the world map (zone and continent) and the minimap, and flight points where
  the game's map shows none.
  - Hover an icon for its tooltip: a dungeon's name and suggested levels (one icon for Blackrock
    Mountain's five and Dire Maul's three), a boat's or zeppelin's destinations (the other
    faction's are marked), a flight master's name. Clicks go through to the map.
  - Hover a zone on a continent map for its level range under its name, when the game shows none.
  - The gear: each kind on the world map and the minimap on its own, the zone levels, the icon size.
- **Low spell ranks** (Combat, on by default): tells you when a spell on your action bars, or one
  you cast, is a lower rank than one you know, and fixes the buttons in one click.
  - After combat, a list: "Earth Shock  Rank 1 > Rank 4 (2 buttons)", with **Keep** for a rank you
    use low on purpose (on all your accounts), **Update** on a row for that spell alone, **Later**
    and **Update all** (same place, same key).
  - It checks at login, after you learn a spell (once the trainer window closes) and after a
    dual-spec swap; `/gpearls ranks` any time. Spells in macros are listed, never edited.
  - The gear: when it checks, whether casts and macros are listed, and the kept ranks.
- **Sell junk & repair** (Loot & Bags, on by default): at a merchant, sells your junk, then
  repairs, guild funds first when your guild allows it.
  - Grey items with a price, and anything on your sell list (`/gpearls sell`, shift-click the
    item). Never your keep list (`/gpearls keep`), quest items, tools, equipment-set items or
    refundable purchases; not unbound grey gear or greys with a use unless you list them.
  - Cheapest first, one at a time, each checked just before it goes. Buyback-safe in the gear sells
    only what the buyback page can still hold. Hold Shift as you open the merchant to skip a visit.
  - Repair: guild funds first, then your money (like Blizzard's guild repair button), or your money
    only. A guild that says `[noautorepair]` is never charged.
- **Fixate alert** (Combat, on by default): a sound and an alert when a mob fixates on you, in any
  client language: it goes by spell ID, and the alert shows the spell's name in your game's
  language, its icon and a countdown. The game hides most aura details in combat, so the sound is
  played by the game itself when it allows it; `/gpearls fixate` tells what it allowed, and
  `/gpearls fixate test` shows the alert to place it.
- **Uncrushable** (Combat, on by default): a line at the bottom of the character panel's stats
  says whether a boss three levels above you can crush you, with miss, dodge, parry and block
  against it in its tooltip (they must reach 100%: the usual 102.4% rule). Shown when you carry a
  shield, or always. `/gpearls uncrushable` prints it in chat.
- **Buff alerts** (Combat, on by default): an alert when Clearcasting, Innervate, Power Infusion
  or a paladin's Blessing of Protection, Sacrifice or Freedom lands on you, from yourself or another
  player: its icon, its name in your game's language, who gave it, and its time left ("~" when
  only estimated). Each buff has its own switch and sound (Clearcasting's sound off by default).
  `/gpearls buffs test` shows them to place them.
- **Paladin tank reminders** (Combat, on by default, paladins only): out of combat, with a shield, a
  reminder when Righteous Fury is off, and a heads-up a minute before it ends. In any client
  language. In combat, Blizzard's Cooldown Manager can alert when Righteous Fury drops. (The
  Salvation reminder of the earlier alphas is gone: WoW Forever removed Salvation.)
- **Training reminder** (Combat, on by default): when you level, a toast lists the spells and ranks
  your class trainer now teaches you, what was already waiting, the talent points you have to
  spend (Talented's early ones included) and what it costs. Only what you can really learn. Spell
  tooltips say when the next ranks come. With dual spec, your other spec's waiting talent ranks.
  Trainer lists from WhatsTraining (thanks, Sveng), up to date with the trainers of build 70888:
  the new spells, the new levels and costs, nothing the game removed, and the Mutilate, Lacerate
  and bear ranks no longer shown as missing a talent or a requirement.
- **Restock** (Loot & Bags, on by default): at a merchant, after selling junk and repairing, tops up
  your food, water (if you use mana), arrows or bullets (hunters) and class reagents, with the best
  the merchant has that you can use. Only what's at least as good counts toward a target, so you
  move up as you level. At most half your money and 5 gold a visit (both settings); "Ask first" to
  confirm each time; Shift skips it. Leaves to Buffy the reagents Buffy restocks. Below the level cap,
  a visit with food to buy asks first (a setting: ask, don't buy food, or buy as the rest).
- **Raid mark wheel** (Social, on by default): a wheel of the eight raid marks at your cursor. Bind
  its key in Key Bindings > Glass Pearls, point at a unit (in the world, on its nameplate or on a
  group frame) and press it (no right-click menu entry: an addon's entry broke an enemy's menu). Click a mark to
  set it (the same mark again removes it), the centre to clear it, outside or Esc to close. Out of
  combat; in a raid, as the leader or an assistant. It opens and closes with a short animation, in
  WoW Forever's own wheel art or Glass UI's glass. Pings are the game's own: its Ping key.
- **Auto gossip** (Automation, on by default): when an NPC has a single gossip option, it's picked for
  you (never the hearthstone binding or the spirit healer, by default; a setting chooses). When you
  keep choosing the same option at an NPC, it offers to always pick it for you, on all your
  characters. Never in combat, with Shift held, or while the NPC has a quest for you; anything
  that costs money, binds your hearthstone or resets talents still asks you first. `/gpearls
  gossip` shows the NPC's options.
- **Faster loot** (Loot & Bags, on by default): with auto loot on, everything that will fit in your
  bags is taken the moment the loot window opens. Bind-on-pickup still asks you; a group's rolls and
  master loot, and anything that may not fit, are left to the game. When a corpse has only money,
  the amount floats up where you clicked (a setting). `/gpearls fastloot` shows the last pass.
- **Low-rank buffs** (Social, on by default): when another player's Fortitude, Arcane Intellect,
  Mark of the Wild, Thorns, Blessing, Divine Spirit or Shadow Protection lands on you at a lower
  rank than they could cast, a chat line says so, once per person and buff a session. A lower rank
  on a lower-level player is the game's rule and never said, and book ranks are never expected.
  Casters from level 60 by default (a setting). Optionally a polite whisper, only to your group,
  guild or friends. `/gpearls lowbuffs` shows what was said.
- **Instance gear reminders** (Combat, on by default): entering Scholomance or Stratholme without
  an Argent Dawn trinket equipped (Scourgestones drop only while one is), below Exalted, a line in
  your chat and a short text in the middle of the screen say "Equip your Argent Dawn Commission",
  or that it's in your bank. Once per entry, not after a `/reload` inside. "Also at Exalted" is a
  setting. `/gpearls instancegear` shows what it reads.
- **Hunter pet care** (Combat, on by default; hunters only):
  - **Feeding:** when your pet drops to Content (or, by a setting, only Unhappy), a line in your
    chat and a small window with a **Feed** button. One click feeds it the food chosen from your
    bags: the cheapest within 10 levels of your pet, else the highest level. "Never feed this"
    leaves a food out, on all your characters. Out of combat only; closed, it stays closed until
    your pet has been happy again.
  - **What your pet eats:** a line in item tooltips (the default), a mark on your bag buttons, both,
    or neither.
  - **Pet checks:** "Your pet is dead", "You have no pet out" or "Your pet is on Passive", at the
    start of a fight and at a ready check (both on), or out of combat when it disappears (off).
  - `/gpearls petcare` shows what it reads; `never` and `forget` manage the list.
- **Social automation** (Automation, off by default): answers Blizzard's popups for you, each with its own
  switch: accepts a summon after 2 seconds (hold Shift to stay), a resurrection once you and your group are
  out of combat, and a group invite from a friend, a guild mate or your group; optionally declines duels from
  anyone not positively known. Never a group finder invite, a scenario summon or a resurrection with
  sickness. `/gpearls social` shows what it did.
- **Easy delete** (Loot & Bags, off by default): when the game asks you to type DELETE to destroy a Rare
  or better item, it is filled in and the item named in your chat, so one click on Yes confirms. Up to Epic
  by default (a setting: Rare, Epic or Legendary); above it you still type it.
- **Quest loot sparkle** (Loot & Bags, off by default): keeps the game's sparkle on lootable quest items by
  turning the outline mode off, and again after a graphics preset puts it back. Switched off, your own
  outline settings come back (the game may need a restart to show them). `/gpearls sparkle` shows the
  settings; `/gpearls sparkle restore` finishes putting yours back if a change was refused. They are the
  game's own saved settings: disabling the add-on leaves them as they are, so switch the pearl off first.
- **Trade summary** (Social, off by default): after each completed trade, one line in your chat: "You gave
  12g to Name" or "You received 3g from Name" (or how your money changed, when both sides offered), and
  the items each way. The last 10 are kept in its panel, on that character only; `/gpearls trades`.
- **Train all** (Combat, off by default): a Train all button on your class trainer's window learns every
  class spell it offers, cheapest first, while your money lasts; its tooltip shows the count and the cost.
  Only class spells: never riding, weapon skills, pet training or professions. `/gpearls trainall`.
- **Junk spotlight** (Loot & Bags, off by default): a coin on the bag items Sell junk & repair may sell at the
  next merchant, and a tooltip line ("Eligible for automatic sale", with its value, or "Kept: on your keep
  list"). By the seller's own rules and lists; it shows nothing while the seller doesn't sell.
- **Easy fishing** (Professions, on by default): never click the bobber. Bind "Fish, then reel in" (Key
  Bindings > Glass Pearls): press it to cast, press it again on the splash to reel in. While you fish, the
  game's own Interact Key is on and reaches the bobber, so its Interact key works too (a controller already
  does this). Optionally, while you fish, the splash louder (music, ambience and pet sounds off, effects and
  master volume up, a volume setting) and NPC names hidden. Everything is put back when you stop, and none
  of your own settings is ever saved or rewritten. `/gpearls fishing`, `/gpearls fishing reset`.
- **Library books** (Interface, on by default): WoW Forever's 40 library books on the world map (zone and
  continent) and the minimap, each place a book you still need can be found; hover one for the book and
  where. Within 100 yards of one, a note that stays until you click OK, and a line in chat; it comes again
  only after you've gone 150 yards away. Books you carry, keep in your bank or have handed in aren't shown.
  The bank is read when you open it, so open it once for the notes to start. `/gpearls books`.
  Then a compass under your character points at that book until you reach it, go 150 yards away or no longer
  need it (NodeRadar's compass; Alt-drag to move it, `/gpearls books compass reset`; restart the game once
  for its art).
- **Invite from whispers** (Social, off by default): a Battle.net friend, a friend or a guild member who
  whispers you "inv" or "invite" gets a group invite (a Battle.net whisper invites the character they're
  playing here). Only when you're on your own or lead the group, it has room and you're not in a
  battleground queue; never turns a party into a raid; one request per person every 10 seconds; optionally
  your Recent Allies too. `/gpearls whisperinvite`.
- **Quest loot sparkle**: an experimental option, twinkling stars on the quest object you're facing (within
  about 15 yards; or on any object you're facing, to try the look), the gathering sparkle of NodeRadar's
  marker. While on, three interact settings are changed and saved; yours come back when the stars go off,
  and one you or another add-on change meanwhile stays yours. (The game doesn't let add-ons change two of
  them for the session only, so before this the stars showed only where NodeRadar had set them.)
  `/gpearls sparkle target` says what the game reports about the object you're facing. New art: restart the
  game once after installing.
- **Untrained gear** (Loot & Bags, on by default): a weapon or armor you can't use only because you haven't
  learned its skill yet (a warrior's plate before 40, a mage's first sword) shows its type in yellow instead
  of red in its tooltip, with a note: who teaches it (a weapon master, or your class trainer for armor) and
  from which level. Gear your class or race can never use, and anything else red, is left as it is.
- **Gathering tracking** (Professions, on by default): Find Herbs and Find Minerals come back on by themselves
  at login and when you come back to life, on characters that know them. Never in combat (it costs a global
  cooldown), and it waits while you cast, are stealthed or on a taxi. Turn one off yourself and it stays off until
  your next login or death.
- **World buff announcer** (Combat, on by default): when the NPC who takes Onyxia's or Nefarian's head, Rend's
  head or Hakkar's heart speaks, "Rallying Cry of the Dragonslayer may drop in about 14 s" (Warchief's Blessing
  6 s, Spirit of Zandalar 30-50 s), then "is on you" once it lands on you: a chat line, a text in the middle of
  the screen and a sound for each (the sound can be turned off). A buff that lands without its line heard (you
  were out of range, or it dropped on another layer) still says "is on you", for every drop, and one that lands
  during a fight says it after the fight; Might of
  Stormwind, whose announcer isn't known yet, only says that. On WoW Forever, Warchief's Blessing's announcer
  often can't be recognized, so that buff is usually told only when it lands. Only what your own game hears, so you must be where it's announced; nothing is sent to anyone. The NPC
  is recognized by its ID, never its words, in every client language. New sounds: restart the game once after
  installing.
- LibGlass r12 and LibAccountSync r6 embedded; HereBeDragons 2.18 and CallbackHandler-1.0 included.
