# The pearls

Each pearl's design, with its frame and data files, as it was built and reviewed: the contracts
the tests check. Read a pearl's section before changing its files, and update it in the same PR.
The framework and shared modules are [CORE.md](CORE.md); the index of both is the Layout of
[CLAUDE.md](../CLAUDE.md).

## The bags-full helper (`bagsfull`)

- **`Pearls\BagsFull.lua`**: the bags-full helper (#6, pearl `bagsfull`, on by default). Shows when a
  loot row really doesn't fit, or after a full-bags error with no loot window ("make room"), except while
  the player channels Drain Soul (`UNIT_SPELLCAST_CHANNEL_START` with a plain ID of its rank group in
  `Data\SpellRanks.lua` or the client's two other spells of that name; at most `CHANNEL_MAX`, 16 s) and
  `SHARD_GRACE` (2) s after that channel's stop (#154: the shard a kill makes; when its error comes is
  unmeasured); a full-bags error then changes nothing, **only with no loot window open**: with one open it
  brings a dismissed helper back as before, since it may be the player's own loot attempt (Codex on #191). Loot worth no more
  than the cheapest offered stack is "not worth it" (#153: a tie gains nothing). Esc closes it as the X does
  (#155: `UISpecialFrames`; a hide that isn't `Frame.Hide` and leaves it not shown dismisses, so Blizzard's
  `CloseAllWindows` on death, a loading screen or loss of control does too; Alt-Z doesn't).
  **One list** (#194, replacing #101's white alternative row): greys (default) or grey and white items,
  plus, with `whiteAlt` (on), white food, drink and items with a use, all by value, the cheapest
  preselected and the arrows for another (the owner: "cheapest overall", with a way to pick another); a
  stack browsed to (`choice.pick`: bag, slot, ID, link) stays shown wherever a re-sort moves it, until it
  leaves the list or a new loot window, make-room session, destroy or X resets it;
  never quest items, tools, equipment-set items, refundable purchases, containers, reagents, ammunition,
  recipes, quivers, keys, fishing poles, companions or mounts, nor the never-suggest list (the sync set
  `bagsfull.keep`). **Values** are `Bags.Eligible`'s with `auction` (Glass House, `## OptionalDeps`); a loot
  row's auction price only when its `bindType` is plainly 0, 2 or 3 (none, on equip, on use; never pickup,
  quest or account-bound). Glass House's
  `PRICES_UPDATED` (`RegisterCallback(BF.GH_OWNER)` at Enable, unregistered at Disable, each in a pcall)
  re-decides only while loot is open or make-room is active. An uncached stack is asked for
  (`C_Item.RequestLoadItemDataByID`) once per item and session (a new loot window or make-room session
  clears that), and its `ITEM_DATA_LOAD_RESULT` (Blizzard's AsyncCallbackSystem pairs the two) or a
  `GET_ITEM_INFO_RECEIVED` decides again. A new make-room session (none open, or expired)
  starts from the cheapest. `/gpearls cheapest`: the first `CHEAPEST_SHOWN` (3). The action runs
  inside the window button's click: the whole decision made again at the click (a stale window never
  deletes: loot closed, row looted, room appeared), grey in one click, white armed by a
  second within 3 s, the cursor and slot lock confirmed, `DeleteCursorItem`; refused (the cursor
  still holds it, or `ADDON_ACTION_FORBIDDEN`) puts the item back and switches to **by hand** for
  the session; the loot (`LootSlot`) only once the slot is confirmed empty (`Bags.Slot` says
  "empty", never "unreadable"), with the row still holding that
  item (`LOOT_CLOSED` cancels it). A click acts only on what's shown: the fresh decision's own
  candidate (not merely one in its list) must be that exact stack (link and value included), and the
  target row's value unchanged, else "changed" and the window redraws (Codex on #194: a price or cache
  update may move another to the card); the white arm is the whole stack (`BF.ArmedFor`), dropped by any
  setting change. Unmeasured until day one: the delete and the loot path (probe), Glass House's prices.
- **`Pearls\BagsFullFrame.lua`**: its window (beside the loot window, or where the player dragged it,
  per character) and its Configuration Panel (quality scope, white food and items with a use, the
  never-suggest list); a value from the auction house reads "(AH)" (`Frame.AUCTION`; the value label one line, `CARD_W - 61` wide); the counter
  reads `index/n`, the arrows enabled when there's more than one.
  Beside the loot window means the side with room (#129: "loot window at cursor" puts it anywhere,
  `LootFrame.lua:254`): the right when it fits, else the left when it fits, else the roomier (ties:
  right), in screen units (each frame's edges times its own effective scale), decided at each
  placement; an unreadable, secret or throwing read keeps the right.

## Map landmarks (`landmarks`)

- **`Data\Landmarks.lua`**: **generated** by `Tools\gen_landmarks.py` (never edit it): dungeon and
  raid entrances (doors shared by several are one entry), boat, zeppelin, skyboat (Zephras Isle's, kind
  `skyboat`, #180) and tram stops, zone level ranges, and every zone map ID. The five Forever dungeons
  new since 70532 (#158) have no client trigger near their door: their spots are the pins Wowhead's
  dungeon guides label "Dungeon Entrance" (`hand`). Forever's two raids (#210, 71427) are Wowhead's raid
  guides' `/way` spots, also `hand`: Hyjal Summit at Mount Hyjal 89, 32
  (https://www.wowhead.com/forever/guide/raids/hyjal-summit-overview) and The Barrow Deeps at two doors,
  Mount Hyjal 70, 62 and Winterspring 52.8, 40.4 (https://www.wowhead.com/forever/guide/raids/barrow-deeps-overview;
  its third way in is through Blackmaw Hold, already pinned). LFGDungeons doesn't list them, so their
  rows have no `lfg` (a `door` key instead) and the tooltip shows our English name; their group finder
  difficulties are their own (242 for 20 players, 243 for 10). Molten Core, Blackwing Lair and Zul'Gurub
  are still in the group finder but aren't open on Forever (the owner, 2026-12-17: Wowhead's raid guides
  name only those two and Onyxia's Lair): the generator's `CLOSED` keeps them unpinned and refuses a row
  for one; take an ID out of it and add the row back when Blizzard opens it. Mount Hyjal and Shen'dralas
  have no zone level: their AreaTable rows have no ContentTuning and Wowhead's tooltips give none
  (checked 2026-12-17, #210; Riverglades stays at Wowhead's 36-44). Sources: the client's tables (`References\Forever\db`: AreaTrigger,
  TaxiPath / TaxiPathNode, TaxiNodes, UiMap*, LFGDungeons) where they have the answer, `Tools\landmarks\*.csv`
  (our verified list, with a confidence per entrance) otherwise. Dungeon and raid levels are the
  client's group finder's (#160): GroupFinderActivity's MinLevel and MaxLevelSuggestion for the
  activities each `entrances.csv` row names (`activity`, required, checked on its map; several: the
  widest); ContentTuning holds one level, not a range. Zone levels: the cached Wowhead zone pages.
  Positions are **world coordinates in the client tables' order: x north, y west**.
  `Tools\landmarks\report.txt` lists what came from where.
- **`Pearls\Landmarks.lua`**: map landmarks (#10, pearl `landmarks`, Interface > Maps, on by
  default). Pins through the vendored HereBeDragons-Pins on the world map (zone and continent) and
  the minimap, a frame per display, **tooltip only** (clicks pass through: a waypoint would fight
  NodeRadar's). HereBeDragons' world x is west, y north: every world call passes our `(y, x)`.
  Flight points come from `C_TaxiMap.GetTaxiNodesForMap` per zone, with Blizzard's faction and
  undiscovered rules, and none on a world map where `ShouldMapShowTaxiNodes` says Blizzard draws
  them. **Measured on 71309 (#181): every zone gives its whole continent's nodes**, in its own
  coordinates, to every class, `isUndiscovered` false for all: so a node goes on each zone's world map
  it lies inside (0-1), the first pin placed also to the continent (a zone where Blizzard draws them
  places none; one placed on no zone: the continent once, from a zone where ours are drawn), and on
  the minimap once at its world position (HereBeDragons' conversion); a node counts as placed only
  once HereBeDragons took the pin (it refuses a zone it can't convert, Codex on #189), else the next
  copy is tried; one without a plain ID only on the zones it lies in, never the continent or minimap. `LandmarkData.taxiHidden` (generated from
  TaxiNodes) hides the nodes nobody learns (a faction flag, `CharacterBitNumber` 0: the Eastern
  Plaguelands towers) and the retired `zzOLD` ones, and Nighthaven (62, 63) shows to druids only.
  The zone level line sits under Blizzard's area label (read for its position, never
  written), only when `C_Map.GetMapLevels` gives no range. Any setting change rebuilds.
  Unmeasured until day one: the icons, the positions marked "hand", the taxi API away from a
  flight master, Blizzard's label.

## Low spell ranks (`spellranks`)

- **`Data\SpellRanks.lua`**: **generated** by `Tools\gen_ranks.py` (never edit it): every class
  spell that comes in ranks, `groups[g]` (IDs, lowest rank first) and `ranks[id] = { g, rank,
  level }`, from the client's SkillLine (class trees: category 7 with flag 0x400; pet lines lack
  it), SkillLineAbility (Season of Discovery rune copies, `AcquireMethod` 3, dropped), Spell
  (`Rank N`), SpellName and SpellLevels. Names group ranks **offline only**. Two spells sharing a
  name (Lightning Shield's buff and its bolt) are split by their description's first sentence;
  two IDs of one spell at one rank (Seal of Righteousness 1) both stay; `Tools\ranks\exclude.csv`
  drops groups whose ranks are different spells (Detect Invisibility). `Tools\ranks\report.txt`
  lists every decision.
- **`Pearls\SpellRanks.lua`**: low spell ranks (#12, pearl `spellranks`, Combat > Spells, on by
  default). A spell is low when a higher rank of its group is known (`C_SpellBook.IsSpellKnown`,
  else `IsPlayerSpell`) and casts as itself (`C_Spell.GetOverrideSpell` is it, or a higher rank of
  the group); kept spells (the sync set `spellranks.keep`) never are. **IDs only.** The scan reads
  the player's own pages (the main six, multi bars, stance bars; never the vehicle, override,
  temporary-shapeshift, extra or multicast pages, read at scan time); macros are listed, never
  edited (`SR.MacroSlot`, measured on 71309, #159: a macro slot's `GetActionInfo` gives `"macro"`, the
  macro's **spell ID** and `"spell"`, `GetMacroSpell` of that ID is nil, the macro is found by
  `GetActionText`'s name through `GetMacroIndexByName`; `"item"` or an unreadable third value is no
  spell; none at all reads the ID as the index; a spell slot's ID is the rank on the bar, so no
  tooltip read), and only when the macro's own text (`GetMacroBody`) **casts** a low rank
  (`SR.MacroCast`, #196: the owner's rankless `/cast [@cursor] Flamestrike` was listed): `Name(Rank n)`
  with the client's `RANK`, in the arguments of a casting command (the client's `SLASH_CAST`, `_USE`,
  `_CASTSEQUENCE`, `_CASTRANDOM`, `_USERANDOM` words, else the English ones; never `#showtooltip` or
  `/say`), the whole name (first, or after `]`, `;`, `,`, `!` or a `reset=`); each rank named turned into
  its spell ID in the slot spell's group, the lowest one `SR.Judge` finds low is the row's (and Keep's),
  whatever rank the slot shows. Only the slot's own macro (Codex on #197): an index the slot gives is read
  alone; one found by name is refused when another macro shares that name or the count can't be read
  (`GetNumMacros`, `Constants.MacroConsts.MAX_ACCOUNT_MACROS`); no index, no text: not listed; a low rank seen cast
  (`UNIT_SPELLCAST_SUCCEEDED`) is listed too. **Click Casting** (#156, measured on 71309 by QuirksProbe
  `clickbind`: a bound rank stays as bound; `SetProfileByInfo` from a click or a timer takes at once): rows
  of kind `"click"` from `C_ClickBindings.GetProfileInfo`, entries of `Enum.ClickBindingType.Spell` with
  every field plain, one row per (spell, best) with its `bindings` (button, modifiers). One debounced
  scheduler (login, learning, a spec swap plus a second pass); never in combat or with a class
  trainer open. **Update all** runs in our button's click, out of combat, cursor empty; after each
  `PlaceAction` it reads the slot and the cursor again: a slot read as the best rank counts, a spell
  of the group on the cursor is cleared, anything else is left and said, a failed placement is
  undone only into an empty slot, and the first unclean result stops the run. Then the click rows (Codex
  two rounds): only after a bar pass that didn't stop, with the cursor plainly empty, and with
  `InClickBindingMode()` plainly nil or false (Blizzard's window open would save its own copy over ours);
  the profile read again, every entry plain (else no write), each entry still bound to a row's spell on
  one of its combinations raised to `SR.Judge` read now, **one** `SetProfileByInfo` of the whole copy, then
  read back by button and modifiers (what didn't take is said: set it by hand, `/cc`). `byHand` (a bar
  refused) skips bar rows only; click rows stay updatable. Unmeasured until
  day one: whether the client updates bars itself, `PlaceAction` from addon code, the page mapping.
- **`Pearls\SpellRanksFrame.lua`**: its popup (per row Update, which is Update all with that row alone, #75, and Keep; Later, Update all; position per character),
  the spellbook's **Update ranks** button (#162: our own, a child of `PlayerSpellsFrame.SpellBookFrame`, made at
  `ADDON_LOADED` "Blizzard_PlayerSpells" or at Enable when it already exists, bottom left at (75, 40) across from the
  paging controls, `SmartNavigationIgnoredTemplate` because the gamepad's smart navigation walks the book's children
  and its stick handlers expect a focused button in a page view; shown while on and `spellbook` (on); its click,
  `SR.UpdateNow`, scans, runs Update all on the bar rows inside the click, then shows what's left or says nothing was
  low) and its Configuration Panel (when it checks, the spellbook button, what it lists, Check now, the kept ranks).

## Sell junk & repair (`junk`)

- **`Pearls\Junk.lua`**: sell junk & repair (#15, pearl `junk`, Loot & Bags > Merchant, on by
  default). Junk, on known data only (`J.BAGS`: bags 0-4 and the reagent bag, `Bags.REAGENT` from the client's `Enum.BagIndex.ReagentBag` (5), #157; every
  other pearl reads 0-4 only): greys with a price, and the sell list (sync set
  `junk.sell`) up to rare. Never: the keep list (`junk.keep`), quest items, tools, equipment-set
  items, the Hearthstone, refundable purchases (`C_Item.CanBeRefunded`, even listed); the grey rule
  skips unbound grey gear and greys with a use. A single item's value (the order, the preview) is its bag
  tooltip's sell price, read by `J.Candidates` only (`Bags.TooltipPrice`), never by `Judge` (the marks
  and the re-read before a sale); a stack's, an unreadable one's or a 0 the item-info price × count;
  measured 71309 (#161), at a merchant: boots at 24/30 durability, item-info 121, tooltip 109, the
  sale +109; 0 durability and the line away from a merchant unmeasured (Blizzard's rule has no
  merchant condition). At `MERCHANT_SHOW` (+0.2 s; Shift skips the visit;
  never in combat): cheapest first, **one sale in flight**, each re-read just before (the pearl on,
  the visit still current, `autoSell` still on, same GUID, ID, count, link, a lock read as unlocked,
  still junk) and confirmed after (slot empty or holding another GUID, or the buyback page grew with
  this sale as its newest entry; 1 s without stops). Refusals by `GetGameMessageInfo` name
  (`ERR_VENDOR_DOESNT_BUY`, `ERR_TOO_MUCH_GOLD`; localized text as fallback), only while one of ours
  is in flight. Buyback-safe: the room left on the page, a promise conditioned on the player selling
  nothing meanwhile, and a best-effort link check before each sale and at the end. Money is
  reported as the change observed per phase, never attributed. Repair after selling settles: guild
  funds first (`RepairAllItems(true)`, which can take the player's money for what the allowance
  doesn't cover), then the player's money for what's left once the first settled (the cost read
  again **fell**, on `UPDATE_INVENTORY_DURABILITY`, within 2 s; risen is a hit, unsettled), the
  pearl, the visit, `autoRepair` and combat read again first, or "my money only"; `[noautorepair]`
  in the guild info, or an unreadable one, never charges the guild; nothing once the pearl is off, a
  settle wait pending included (audit #61). Commands `/gpearls sell [item]`, `keep`,
  `forget` (the pearl key `junk` is its on/off). It reports each visit's outcome
  (`Merchant.Report`) for restock: "skip" when a sale or repair may still land (a run ended
  unconfirmed, by the buyback check, refused or by combat; an unconfirmed repair; combat; switched
  off mid-visit), "ready" otherwise, from every terminal path. **A tradeable item** (#209: inside its loot trade window, the client asks first with
  `MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL`, and Blizzard's popup holds the item on the cursor): when the payload's link is
  the sale in flight's, that sale leaves flight and the run pauses, polling `GetCursorInfo` every `ASK_POLL` (0.2 s)
  while the visit and the run are live, never touching the popup or the cursor, and with no cap (a repair never runs
  beside an open popup); once the cursor reads plainly empty (Okay sold it or Cancel cleared it) it goes on with the
  next stack. While it asks, restock's wait for this visit is held (`Merchant.Hold`) until the run reports, so an
  answer after restock's 10 s still lets it buy. That stack is never counted as ours, and its GUID is skipped for `TRADE_WINDOW` (2 h) in this session
  (memory only, before the buyback cap; `/gpearls sell` lists it as skipped). Another link, or none in flight, changes
  nothing. JunkProbe (`Tools/JunkProbe`) measures the event's order on Forever. Unmeasured until day one.
- **`Pearls\JunkFrame.lua`**: its Configuration Panel (four switches, the two repair choices, the
  sell and keep lists).

## The fixate alert (`fixate`)

- **`Pearls\Fixate.lua`**: the fixate alert (#17, pearl `fixate`, Combat > Alerts, on by default).
  **Every client language: spell IDs only, never a name**; the alert's words are the client's
  (`C_Spell.GetSpellName` / `GetSpellTexture`). The IDs are the client's four spells named
  "Fixate" (`F.SPELLS`; add one found under another name by ID). Auras are secret in combat, so
  two paths: the **client's own sound** (`C_UnitAuras.AddAuraSound(Added, { unitToken = "player",
  spellID, ... })`, registered out of combat and out of any addon restriction (held until it lifts,
  #203), removed when off; refused is recorded), and the
  **alert when the aura can be read**: `RegisterUnitEvent("UNIT_AURA", "player")` with its payload
  never touched, then `GetPlayerAuraBySpellID` inside one pcall answering **present** (a plain
  table), **absent** (nil AND `C_Secrets.ShouldSpellAuraBeSecret(id)` plainly false; a spell can be
  always secret) or **unknown**; shown on present, cleared on absent or its own countdown ending,
  never on unknown. `/gpearls fixate` reports what the client allowed per spell; `fixate test`
  places the alert. Unverified in combat until day one.
- **`Pearls\FixateFrame.lua`**: the alert (icon, the client's spell name, a countdown; click-through,
  draggable during a test, position per character) and its panel.

## Uncrushable (`uncrushable`)

- **`Pearls\Uncrushable.lua`**: uncrushable (#19, pearl `uncrushable`, Combat > Tanking, on by default),
  the "Uncrush" macro's replacement. Blizzard's own Forever paper-doll math
  (`Camelot/PaperDollFrameStats.lua`): against a +3 boss, miss = `5 - ((level+3)*5 - defense) *
  0.04` clamped 0-100, dodge/parry/block each 0.6 lower and never below 0, block 0 without a
  shield; uncrushable at 100% (the 102.4% rule on equal-level numbers). Defense =
  `UnitDefenseSkill` base + modifier (combat ratings are always 0 here, which is why the macro was
  wrong). No crushing percentage is claimed, only the shortfall. An addon-owned line in the footer
  of `CharacterStatsPaneScrollBox` (Forever's stats pane), refreshed by a `hooksecurefunc` on
  `PaperDollFrame_UpdateStats` and the stat events (payloads untouched); shown with a shield
  (Blizzard's rule for its Block row; no measured spec), or always by option. `/gpearls
  uncrushable` prints it. Every value checked for secrecy.

## Buff alerts (`buffs`)

- **`Data\AuraDurations.lua`**: **generated** by `Tools\gen_durations.py` (SpellMisc → SpellDuration):
  each watched aura's full duration in seconds, for the approximate (`~`) timer.
- **`Pearls\Buffs.lua`**: buff alerts (#21, pearl `buffs`, Combat > Alerts, on by default):
  Clearcasting, Innervate, Power Infusion and the Blessings of Protection, Sacrifice and Freedom
  (`B.ENTRIES`, by ID, each with its own switch and sound). Evidence from `AA.Read` and from
  Blizzard's proc overlay (`SPELL_ACTIVATION_OVERLAY_SHOW` / `_HIDE` with a plain listed ID; a
  HIDE without one hides every overlay). Time left exact from a plain read, `~` from
  `AuraDurations` when only an overlay says so; "from <name>" when the aura names its source (not
  for self). `/gpearls buffs` reports, `buffs test` places. Unverified in combat until day one.
  Blizzard's Cooldown Manager tracks some of these for your own class: compare on day one.
- **`Pearls\BuffsFrame.lua`**: its frame (a row of slots, icon, client name, time, from, pulse;
  below the fixate alert, never overlapping) and its panel.

## Paladin tank reminders (`paladintank`)

- **`Pearls\PaladinTank.lua`**: paladin tank reminders (#22, pearl `paladintank`, Combat > Tanking, on
  by default). Only a paladin (classFile) who knows Righteous Fury (25780 or rune 407627); other
  classes register nothing. **Out of combat**, with a shield (option: without): "Righteous Fury is
  off" (both IDs proven absent), or "ends in 0:45" under 60 s (gone at 0 without claiming off). No
  Salvation reminder: the client removed Salvation (1038) and Mass Salvation (25895) in 70862 (#98).
  Unknown reads change nothing (last observed); a death forgets; hidden in combat, where
  Blizzard's Cooldown Manager is the pointer. No client sounds.

## The training reminder (`training`)

- **`Data\Training.lua`**: **generated** by `Tools\gen_training.py` (never edit it): what each class
  trainer teaches, from WhatsTraining's curated Forever lists (`References\Addons\Class\WhatsTraining`,
  by Sveng, MIT: read as text, never run), checked against the client's SpellName, SpellLevels and
  TraitDefinition (every `talent` a trait spell) (`Tools\training\report.txt`). Per class: entries
  `{ id, level, cost, req, talent, race, faction, skill }` and override groups. The client's own
  tables can't tell trainer spells from talents and quest rewards, which is why the curated list is
  the source. Where the list lags the client, `FIXES` in the script corrects an ID, checked on every
  run (a stale one stops it): today Mutilate's talent, 1310706 → 399956 (#97). `NOT_TALENTS` drops a
  talent the list gives that isn't one of the client's (also stale-checked): today Lacerate's 414647, a
  rune (SkillLineAbility AcquireMethod 3) that the requirement chain already asks for (#176).
- **`Pearls\Training.lua`**: the training reminder (#27, pearl `training`, Combat > Spells, on by
  default). On `PLAYER_LEVEL_UP` (held in combat), a toast: what the trainer now teaches (levels
  passed), what was already waiting, the other spec's waiting talent ranks, talent points, the
  cost. Listed only when **provably learnable**: level, every `req` known, the talent known, no
  `skill` (rogue poisons), itself provably unknown (`IsSpellKnown`, `IsSpellInSpellBook` without
  overrides, `IsPlayerSpell`, or a later member of its override or rank group); a read that throws
  or is secret is "can't tell", never listed. **Dual spec by remembering** (`charDB.training`): a
  spec group's talents and talent ranks recorded while it is active (Classic changes a spec's
  talents only while active), another group's waiting ranks shown "as last seen"; a group never
  seen says nothing. Talent points: `C_Traits.GetTreeCurrencyInfo` on the active config, only when
  plain, whole and at most 51 (so the Legacy talent "Talented" counts). Spell tooltips through
  `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell)` (once; it checks `IsOn`):
  the next ranks, from the trainer list. Unmeasured until day one.
- **`Pearls\TrainingFrame.lua`**: its toast (icon rows with the rank in the corner, text lines, OK,
  gone after 30 s unless the mouse is on it, position per character) and its panel.

## Restock (`restock`)

- **`Data\Restock.lua`**: **generated** by `Tools\gen_restock.py` (never edit it) from the client's
  Item, ItemSparse, ItemXItemEffect, ItemEffect, SpellEffect, SpellMisc, SpellDuration,
  SpellReagents, SkillLineAbility and SpellLevels tables, the server's hotfixes included (#205,
  [CORE.md](CORE.md#coretoolitemslua)): food (use spell aura 84) and water (85; alcohol has
  neither; the Manna Biscuits trigger both), `value` = the total restored (points × duration / 5 s,
  as the tooltips say), `bop` (bind on pickup: Forever's level-1 copies of high-end food are),
  `conjured`; ammo (2 arrows, 3 bullets) with its level; per class the reagents its own spells
  consume, only from the audited allowlist `Tools\restock\reagents.csv` (default targets), rune
  copies dropped; `higher`: the poison recipes' higher ranks (by the numeral in the name, checked
  against their levels), since the Poisons line isn't in `Data\SpellRanks.lua`.
  `Tools\restock\report.txt` lists the vendor lines' order, the poison ranks and every drop.
- **`Pearls\Restock.lua`**: restock (#14, pearl `restock`, Loot & Bags > Merchant, on by default).
  At a merchant, after the junk seller reports "ready" (`Merchant.Await`, 10 s, longer while it holds the
  wait for the game's question about a tradeable item, #209; "skip" or nothing
  means no restock this visit; 0.3 s after the show when Junk is off), never with Shift or in
  combat. `R.Plan`: an offer is a merchant item in the data, plain, priced below Blizzard's high
  price line, no extended cost or currency, purchasable, usable, in stock (`C_MerchantFrame
  .GetItemInfo`: price per pack of `stackCount`; `GetMerchantItemInfo` is gone); food and water (mana
  classes) the usable offer that restores most, never bind on pickup; ammo for a hunter's bow,
  crossbow or gun, the highest level; reagents of this class whose spell at its **highest known
  rank** consumes them, never while Buffy restocks them (read in a pcall; unreadable: its fixed
  list). Owned counts only **as good or better** (conjured included); `R.Count` reads every slot of
  bags 0-4, locked ones too, and is nil (the line skipped) if one can't be read. Wanted in whole
  packs rounded up. `R.Run`: one purchase in flight, each step reading the pearl and the visit, a
  cursor that reads plainly empty (a throw or a secret is unknown: "cursor" stops), the offer, the
  settings (a kind switched off ends its line, a lower target counts, by hand or by sync), the
  recount, room (`Bags.Fits` on a strict snapshot, fresh) and both limits (`budget`% of the money at
  the start, `maxSpend` gold, each the stricter of the plan's, shown by the Ask window, and the
  current; spent = the larger of the confirmed prices and the money observed gone) again; a chunk is
  whole packs, at most the merchant's max stack; `BuyMerchantItem`'s count is in items (Blizzard's
  own merchant frame); confirmed only when the count reaches exactly before + chunk within 2 s: a
  smaller increase stops the run, a larger one is recorded as bought and stops it ("More arrived
  than was bought"), audit #61. "Ask first" (`mode`) shows every line (12 rows: the largest reagent
  set plus water, food and ammunition) and buys from Buy's click, the shown counts as the most under
  the shown limits. **Food below the level cap** (#84, `foodUnderCap` = `ask` (default) | `off` | `buy`;
  `R.UnderCap`: `UnitLevel` below `GetMaxPlayerLevel()`, true when either can't be read): `ask` sends a
  visit whose plan has a food line to the Ask window (every line) even in `auto` mode; `off` leaves food
  out of `R.Plan` (a note says why); water never (the owner: food only). Settings: the four kinds, three
  targets, mode, the food rule, two limits, and one synced integer per allowlisted reagent (`r<itemID>`).
  Unmeasured until day one.
- **`Pearls\RestockFrame.lua`**: its "ask first" window (beside Blizzard's merchant frame, read for
  its position; `Ask(s, lines, limits)`, the limits captured with the plan and carried into `R.Run`)
  and its panel (the kinds and targets, mode, limits, this class's reagents).

## The raid mark wheel (`markwheel`)

- **`Pearls\MarkWheel.lua`**: the raid mark wheel (#34, pearl `markwheel`, Social > Group, on by
  default). Pings are the client's own (`Blizzard_PingUI`, its Ping key and wheel: only it can ping a
  world spot), so this is marks only, **out of combat only**. Opened by the key `GLASSPEARLS_MARKWHEEL`
  (root `Bindings.xml`, category "Glass Pearls", not in the TOC: the deploy copies it and the package
  check expects it) over a unit. **No entry in Blizzard's unit menus, and no `Menu.ModifyMenu` at all**
  (#82, removed): anything added through it becomes part of the description Blizzard's layout reads, so
  the layout runs tainted; an enemy NPC's menu stopped on a secret frame rect ("attempt to perform
  arithmetic on local 'frameLeft' (a secret number value, while execution tainted by 'GlassPearls')",
  FrameUtil.lua:223, measured), every row drawn at one spot. Don't add one back. The mark is set by Blizzard's secure `raidtarget` action, never by our code:
  **one `SecureActionButtonTemplate` button** (parented to UIParent, `AnyDown`+`AnyUp`,
  `useOnKeyDown=false`), **disarmed whenever no click is in progress**; the down edge does nothing;
  the release's insecure PreClick checks lockdown, the pearl, the session and the cursor, then sets
  `unit`, `marker`, `action` (`toggle` / `clear`) and `type` last; PostClick closes, which disarms. An
  up with no down of ours is ignored. The unit is a **session** `{ token, guid, epoch }`: the key
  resolves the mouseover at once with `UnitIsUnit` over target, player, focus, group, pets and
  nameplates. It holds while one epoch is
  unchanged (bumped by target, focus, pet, roster and world changes and by switching off; the open
  wheel's own plate removal closes it) and, when the GUID was plain at capture, while it reads the
  same (plain then secret is refused). Gates: combat, in a raid leader or assistant,
  `CanBeRaidTarget` not plainly false. Combat: closed inside `PLAYER_REGEN_DISABLED` (raw
  `InCombatLockdown()` still false); once locked nothing protected is touched and a separate frame
  finishes the cleanup at `PLAYER_REGEN_ENABLED`, on or off. Geometry: Blizzard's gamepad segments
  (`(g-1)*45` degrees from east), marks `M.MARKERS = { 2, 1, 8, 7, 6, 5, 4, 3 }` (skull at the top),
  Clear in the centre, outside cancels. `/gpearls markwheel [test]`. Unmeasured until day one.
- **`Pearls\MarkWheelFrame.lua`**: its art (never a parent or anchor of the button, click-through,
  in `UISpecialFrames`: hiding it ends the wheel), the open (0.15 s) and close (0.12 s) scale and
  alpha animations (a close hides only its own open), and its panel (the menu switch, the key, Test).
  WoW Forever: the gamepad radial art (`gamepad-radial-menu-wheelbg` / `-selected` /
  `-bottomtext`), the highlight turned `rad(angle - 270)` and offset as `GamepadRadial.lua:1111`
  does, scaled by the wheel atlas's width; glass: a LibGlass disc, the highlight in the suite's
  accent. An atlas only when `C_Texture.GetAtlasInfo` knows it; otherwise a plain disc and lines.

## Auto gossip (`autogossip`)

- **`Pearls\AutoGossip.lua`**: auto gossip (#47, pearl `autogossip`, Automation > NPCs, on by
  default). **Gossip only**: nothing while the NPC has quest business. Scope: ordinary gossip with an
  NPC (`GOSSIP_SHOW`'s `textureKit` plainly nil, `UnitExists("npc")` plainly true; a refresh keeps
  the show's scope). A **page** (show, refresh; ended by every close) is decided once, a frame
  later (`C_Timer.After(0)`, so Blizzard's own frame goes first), unless anything selected on it
  meanwhile (`hooksecurefunc` on `C_GossipInfo.SelectOption` / `SelectOptionByIndex`; ours are
  marked before the call). Never in combat, with Shift, with quest business, past the chain's cap,
  or when Blizzard's own lone pick applies (`GossipFrameShared.lua:191`). Picks an option of the
  sync set `autogossip.always` (two on a page: nothing; `ForceGossip` doesn't block it), else a
  **vendor's** lone option (#137, setting `vendors`, on: the vendor gossip icon, 132060 fixed plus
  its path resolved; Available; never one in `confirms`), **even on forced gossip and whatever
  `lone` says** (the owner: vendors' "Show me what's for sale." was left open, likely forced), else the
  lone option by the `lone` setting (`off` | `services` | `most`, the default: never the binder or
  spirit healer icons | `any`; icons are the override first, binder 132052/136458 and healer
  132054 fixed, services fixed plus `GetFileIDFromPath` of Blizzard's gossip icon paths, unresolved
  means not admitted). The same decision runs again on fresh state and must give the same option;
  selected by ID (else index), **never with `confirmed`**. A **chain** (one conversation): 3
  automatic picks, never the same ID twice, none after a pick by index; ends at a plainly
  terminal close, the NPC plainly gone a second after a close, 60 s without a page, a loading
  screen, or switching off; its timers carry its token. **Learning** counts only a `PreClick` on
  Blizzard's own option buttons (`GossipFrame.GreetingPanel.ScrollBox`: scanned at each decision,
  plus `ScrollUtil.AddInitializedFrameCallback`; option rows only), and only on a positive sign:
  a new page or an allowlisted service window (`SERVICE_TYPES`: never Binder, TalentMaster,
  SpiritHealer...). Silence is never clean (10 s, then dropped); two clicks before a sign: neither.
  `CONFIRM_BINDER` / `_TALENT_WIPE` / `_XP_LOSS` mark the pending pick, else **our own last pick**
  (kept 10 s; audit #61: an always-listed binder comes off the list at its first popup instead of
  asking at every inn); `GOSSIP_CONFIRM` / `GOSSIP_ENTER_CODE` name the option; all take it off the
  always list. The default lone rule and encounter starters are #62's question. After `repeats` (3)
  picks, the prompt offers Always / Not now / Never (sync set `autogossip.never`), never for the
  binder, the healer, a confirmed option or one this pearl's own `Decide` on that page picks
  (recorded at the click, `meta.auto`; #137: the old test, any lone option the `lone` rule's icon
  allows, also hid the ones forced gossip kept it from picking). Counts, names
  and confirms are local (`GlassPearlsDB.autogossip`, counts at most 200). `/gpearls gossip
  [list | trace | always <id> | forget <id>]`: the page's options with their IDs and icons, for
  day one. Unmeasured until day one.
- **`Pearls\AutoGossipFrame.lua`**: its prompt (one at a time, 30 s, hidden for a fight and offered
  again after, position per character) and its panel (the lone radios, the offer switch, repeats,
  the two lists through `UI.SetList`).

## Faster loot (`fastloot`)

- **`Pearls\FastLoot.lua`**: faster loot (#36, pearl `fastloot`, Loot & Bags > Loot, on by default).
  With auto loot on, takes every slot it safely can as the loot window opens. **One pass per loot
  session** (`LOOT_READY` / `LOOT_OPENED` to `LOOT_CLOSED`, a token per session), only when the
  event's payload says auto loot (a plain `false` is final; only a nil payload falls back to
  `GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE")`, both plain), consumed
  before its first `LootSlot` (a `LOOT_READY` with no slots yet leaves it to `LOOT_OPENED`), never
  repeated or retried, never while the bags-full helper's own loot is pending
  (`GP.BagsFull.state.pending`, read only). Just before its first `LootSlot` it calls `GP.Reals.BeforeLoot` (in a
  pcall, recorded as `pearl fastloot reals`) so the Real pearl reads the window first (#26). Slot 1 up, each in one `pcall`; left to the client:
  cleared, locked (must read plainly false), a type not positively Money / Currency / Item, an item
  a group's method may send to a roll or a list (`C_PartyInfo.GetLootMethod`: Group,
  Needbeforegreed, Masterlooter at or above `GetLootThreshold()`; Freeforall, Roundrobin, Personal
  never; unknown or unreadable fails closed), an unreadable ID or quantity, or an item that may
  not fit (`Bags.Take` on a strict snapshot). Never touches `LootFrame`, the bind-on-pickup popup
  (`ConfirmLootSlot` never called) or the errors. **It keeps its session listeners after the first
  enable, also while off** (they only follow sessions then), so a window closed while off never
  leaves the next corpse with a consumed pass: don't "clean that up". The client's own auto loot is
  expected to run beside it: a day-one check. **Coin text** (setting `coins`, on): a coins-only
  pass floats up the sum of the positive `PLAYER_MONEY` changes seen while a `CHAT_MSG_MONEY` came
  (its text never read), shown only when the window closed, the message came and the sum is
  positive within 2 s; else it expires silently. Its record starts, provisional, before the first
  `LootSlot` (the game may credit the money inside the call) and is confirmed only for a coins-only pass. `/gpearls fastloot`: the last pass (loot calls
  made, what was left by reason). Unmeasured until day one.
- **`Pearls\FastLootFrame.lua`**: its coin text (click-through, at the cursor, rises and fades,
  `TrainingFrame.Money` for the coins) and its panel (the `coins` switch).

## Low-rank buffs (`lowbuffs`)

- **`Pearls\LowBuffs.lua`**: low-rank buffs (#42, pearl `lowbuffs`, Social > Group, on by default;
  its two-control panel in the same file). When another player's **single-target** buff lands on
  you at a lower rank than they could cast, a chat line says so, once per caster (GUID) and buff a
  session. `LB.WATCH`: the first ranks of Fortitude, Arcane Intellect, Mark of the Wild, Thorns,
  the Blessings of Might and Wisdom (Light is gone from the client, #98), Divine Spirit and Shadow
  Protection (group buffs left out: the downrank rule is established for single-target ones);
  `SpellRankData.ranks[id]` is a
  positional `{ group, rank, level }`. **Expected rank**: the highest of the group the caster's
  class trainer lists (`TrainingData`: book ranks never), at most the caster's level minus a
  grace (0 below 10, 3 at 10-19, 2 to 49, 1 at 50-59, 0 at 60; a reference addon's, MIT) and at
  most **your level + 10** (the downrank rule: lower on a low-level player is correct). Only
  casters at or above `minLevel` (60, the owner); a caster seen at a higher level than before
  this session is never judged (sticky, recorded before any other exit). **Detection, out of
  combat only**: `UNIT_AURA` (payload untouched) queues one check a frame later; each watched ID
  is uninitialized, absent or present; a baseline (Enable, `PLAYER_ENTERING_WORLD`,
  `PLAYER_REGEN_ENABLED`) makes all uninitialized and reads at once; absent → present is
  judged, and so is a **recast of the same rank over a running buff** (#129: the game refuses a
  lower rank over a higher one, so that is the other way a low rank lands): present → present with
  the expiration more than `REAPPLY` (1 s, provisional) later than the last positive one, an
  unknown, absent or zero read in between clearing it; everything about the caster is read in
  that same check (`sourceUnit`, plain `UnitGUID`,
  `UnitIsPlayer`, not you by `UnitIsUnit`, `UnitLevel`, `UnitClass`, `GetUnitName(unit, false)`:
  the first name and surname on Camelot). **Whisper** (setting `whisper`, off): only to people
  you positively know (`UnitInParty`, `UnitInRaid` a positive index, `UnitIsInMyGuild`,
  `C_FriendList.IsFriend(guid)`), once per caster a session, 10 s apart, consumed at the attempt,
  never queued; refused in combat, dead, in an instance, under `InChatMessagingLockdown`, or
  unless the chat add-on restriction is plainly `Inactive`; `C_ChatInfo.SendChatMessage` in a
  pcall. `/gpearls lowbuffs`: the last 10 flags and skip counts. Unmeasured until day one.

## Instance gear reminders (`instancegear`)

- **`Pearls\InstanceGear.lua`**: instance gear reminders (#43, pearl `instancegear`, Combat > Instances, on
  by default). `IG.CASES`, one small table (keys and resistance gear will need their own design): the
  Argent Dawn trinket (setting `argentdawn`) in Scholomance 289 and Stratholme 329 (`GetInstanceInfo`'s
  8th return, `instanceType` plainly not `"none"`: it answers the continent outdoors), below Exalted with
  faction 529 (`C_Reputation.GetFactionDataByID(529).reaction`, plain integer 1-8; setting `exalted`:
  also at Exalted), when none of 23206, 23207, 19812, 13209, 12846 (every trinket whose spell allows
  Scourgestones; the Seal and Rune not in ItemSparse yet) is in slot 13 or 14. Then the first carried
  (`C_Item.GetItemCount`, which counts carried **and worn**, read only once nothing listed is worn) gives
  "Equip your <name>", else the first banked (`GetItemCount(id, true)` minus that) gives "is in your
  bank", else silence. Every unreadable read is silence; an unreadable count skips that item, never
  zero. **One check per entry**: `PLAYER_ENTERING_WORLD` opens an entry (a duplicate while one is open is
  ignored) and schedules a check 5 s later only when `isReloadingUi` is plainly false;
  `PLAYER_LEAVING_WORLD` and `Disable` close it, and a check runs only for the open entry's token, reading
  everything again. A chat line (the client's item and faction names, with fallbacks) and the centre
  text. `/gpearls instancegear [test]`: what it reads here (counts labelled "carried + worn" and "with
  bank"). Unmeasured until day one.
- **`Pearls\InstanceGearFrame.lua`**: its panel (the centre text is `Core\Notice.lua`).

## Hunter pet care (`petcare`)

- **`Pearls\PetCare.lua`**: hunter pet care (#38, pearl `petcare`, Combat > Pets, on by default). **Hunters
  only** (`UnitClass` classFile): any other class registers nothing, hooks nothing, builds nothing.
  - **Feeding** (`feed`, `feedAt` = `content` | `unhappy`): a live hunter pet (`HasPetUI`'s second return)
    whose `C_PetInfo.GetPetHappiness` is plainly at or below the threshold, out of combat. One drop:
    the chat line once (`PET_HAPPINESS1-3`; "no eligible food: n left out by your never-feed list, n not
    loaded yet", never "nothing to eat" when food was only left out), the window until happy, the pet
    gone, combat (offered again after) or Close (dismissed for the drop). Re-armed when the happiness
    reads plainly above, or a new pet (GUID) appears.
  - **The food** (`PC.Candidates`): bags 0-4, `CanPetEatItem` plainly true, not in the sync set
    `petcare.never`, cached (`Bags.ItemFacts` with a plain level; else `RequestLoadItemDataByID` once and
    `GET_ITEM_INFO_RECEIVED` chooses again), lock plainly false. A heuristic: within 10 levels of the
    pet, the cheapest per item first, else the highest level; ties by bag and slot.
  - **`PC.CanFeed`** (the Feed button's click): the pearl and window, `GetCursorInfo` empty,
    `SpellIsTargeting` plainly false, a live hunter pet still at or below the threshold (`PC.Mood()`
    "hungry": the test window never feeds a Happy pet), the slot still holding the item unlocked, still
    edible and not never-listed, `C_Spell.IsSpellUsable(6991)` plainly true. Refused: chosen again.
  - **Pet checks** (`missing`, `passive`; when: `atFight`, `atReady`, `away`): "Your pet is dead", "You
    have no pet out", "Your pet is on Passive" (the token slot whose texture key is
    `"PET_PASSIVE_TEXTURE"`, active; a live hunter pet only), only for a hunter who plainly knows Call
    Pet (883); chat plus `GP.Notice`. `PC.Warning` reads only what it needs and **never refuses because
    combat was noted**: the fight start (inside `PLAYER_REGEN_DISABLED`) and a ready check in combat use
    it. **Away** (off): 10 s after `UNIT_PET("player")`, `UNIT_FLAGS("pet")`, PEW, `PLAYER_ALIVE`,
    `PLAYER_UNGHOST`, `PLAYER_CONTROL_GAINED` (a newer trigger replaces it; expired in combat, checked
    at `PLAYER_REGEN_ENABLED`; stale on leaving the world or switching off); missing or dead only, once
    per absence (re-armed by a live pet; never silences the other two); quiet when dead, on a taxi,
    mounted, feigning death, without full control, the pet possessed, or at the stable master (an
    unreadable one counts as quiet). Payloads compared only when plain. `/gpearls petcare [never | forget |
    test]`. Unmeasured until day one.
- **`Pearls\PetCareFrame.lua`**: its window (position per character, the Feed button, Never feed this,
  Close), the tooltip line and the bag marks, and its panel. **The Feed button** is a
  `SecureActionButtonTemplate` (with `UIPanelButtonTemplate`), the window's child: `type` "spell", 6991,
  and `target-bag` / `target-slot`, which Blizzard's `OnActionButtonClick` uses after the action **whatever
  the action was** (`SecureTemplates.lua:772`), so it is **disarmed (all four cleared) whenever no click
  is in progress**; both edges, `useOnKeyDown` false, the release's PreClick arms it (type last), PostClick
  disarms. The window is protected in combat through its child: shown and hidden only out of combat
  (hidden inside `PLAYER_REGEN_DISABLED`), never in `UISpecialFrames`. **Tooltip** (`food` = `tooltip` |
  `both`): one `TooltipDataProcessor` item post-call. **Bag marks** (`bags` | `both`): `Core\BagMarks.lua`'s
  kind `petcare`.

## Social automation (`social`)

- **`Pearls\Social.lua`**: social automation (#37, pearl `social`, Automation > Players, **off** by default; its
  panel inside). Answers four popups through the API their own button calls (`C_SummonInfo.ConfirmSummon`,
  `AcceptResurrect`, `CancelDuel`, `AcceptGroup`), never showing, clicking or writing a popup, and hiding two
  after our accept, which nothing else closes (`popupClose`): the ordinary summon popup at once (#171, measured:
  it stays blank after arrival), and the invite popup once `IsInGroup()` reads plainly true and `IsInRaid()`
  plainly false, polled every 0.1 s until 3 s of `GetTime()` have passed, under the offer's token, the switch and
  Shift (#186, measured 71309 for a same-shard party invite only: joined 0.07-0.27 s after the accept, the popup
  still up; its `OnHide` then runs `DeclineGroup()` from our call, since its `inviteAccepted` is Blizzard's and
  never written here, and the group is kept). An invite whose `isCrossShard` isn't plainly false, or a raid join,
  keeps its popup (unmeasured: the join may still be settling); measure before widening it. No instance group can
  form during the wait: the accept needs `WillAcceptInviteRemoveQueues` plainly false. `StaticPopup_Hide(which)`
  as Blizzard's Accept button does, only when it reads shown
  (closed meanwhile: a silent no-op), is the one dialog shown (`StaticPopup_ForEachShownDialog`, its `which`;
  the hide then empties Blizzard's shown list, which it reallocates securely) and the gamepad UI reads plainly
  off; else left, noted. A token per kind, replaced by every new event before any filtering; each
  deferred step checks the token, the switch, Shift and `StaticPopup_Visible` for that popup. Summons: only
  Blizzard's ordinary `CONFIRM_SUMMON` popup, 2 s, out of combat, `PlayerCanTeleport`. Resurrections: polled
  each second within Blizzard's window, the same offerer, no sickness, the corpse delay over, you and your group
  out of combat. Duels (off): declined unless the challenger (by `GetUnitName(unit, false)`, first name and
  surname) is someone you know. Invites: someone you know (`S.Known(guid)`: Battle.net friend, friend,
  `IsGuildMember`, your group), no roles, not in a group or a queue. Unmeasured until day one.

## Easy delete (`easydelete`)

- **`Pearls\EasyDelete.lua`**: easy delete (#40, pearl `easydelete`, Loot & Bags > Bags, **off** by default; its
  panel inside). At `DELETE_ITEM_CONFIRM` (a token, replaced before any filtering), a frame later: the quality
  a whole number from Rare (3) to the current `upTo` (`rare` | `epic` | `legendary`, Heirloom 7 above all),
  the gamepad UI plainly off, `StaticPopup_FindVisible("DELETE_GOOD_ITEM")` (or the quest one) whose
  `data.itemGUID`, the payload's and the cursor item's GUID agree, the edit box empty, the link readable;
  then the box's own `SetText(DELETE_ITEM_CONFIRM_STRING)` (Blizzard's handler enables Yes) and a chat line
  with the link. Never a write on the dialog, never the delete itself. **Never for a set item** (#142): the
  cursor's location must read plainly in no set (`EquipSets.ForLocation` false; unreadable skips too),
  whatever the set guard's switch. Unmeasured until day one.

## Quest loot sparkle (`sparkle`)

- **`Pearls\Sparkle.lua`**: quest loot sparkle (#44, pearl `sparkle`, Loot & Bags > Loot, **off** by default; its
  trade-off is in `desc`; its one setting, and panel, are the stars', below). `SP.WANTED`: `outlineModeShowLootEffectWhenDisabled` "1" and
  the four outline modes "0" (a reference addon's facts). Applied out of combat at Enable, each loading screen
  and 1 s after any `CVAR_UPDATE` / `GX_RESTARTED` (one token; payloads unread); the player's values
  remembered once (`GlassPearlsDB.sparkle.before`). Disable restores, per CVar, only where it still reads ours
  (a set must answer a plain true), deferred past combat (`PLAYER_REGEN_ENABLED` kept while off), cancelled by
  switching back on; what can't be restored stays and `/gpearls sparkle restore` (while off) finishes it.
  Unmeasured until day one. Its panel is the stars' option (`stars` = `off` | `quest` | `all`, #79).
- **`Pearls\SparkleStars.lua`**: the sparkle's experimental stars (#79): NodeRadar's Marker.lua art and timings
  (MIT, the same owner; `Media\MarkerStar.tga`, `MarkerVapor.tga`, `SonarGlow.tga`, which the deploy copies and
  keeps and the package check expects) on the **soft-interact target's nameplate** (one at a time, within about 15
  yards): a UIParent child anchored to the plate's BOTTOM while the plate's unit reads `UnitIsGameObject` and
  `UnitIsUnit(unit, "softinteract")` true and, for `quest`, `C_QuestLog.UnitIsRelatedToActiveQuest`; the bound
  plate re-checked every 0.5 s pass, unbound at once on its token's `NAME_PLATE_UNIT_REMOVED`; it may bind in
  combat. The plate needs three CVars (`ST.CVARS`, easy fishing's spelling); `GetCVarInfo` calls two **secure**
  (measured 2026-11-06), so temps never reached them: **claimed like NodeRadar's marker, persistently with
  `SetCVar`** (#90, Codex four rounds; the file's header has the table). `GlassPearlsDB.sparkle.soft[name] =
  { old, ours, st }` (`owned`, `unconfirmed`, `release`, `retained`: our put-back may have happened, `cancelled`:
  someone else's change while on, theirs until off and on), `softActive` (a reload isn't a turn-on),
  `softPending` (this activation's first claims). Edges touch no CVar; **every read and write is in a pass, per
  name, right after a plain read** (no `CVAR_UPDATE`). No pass until `ST.SETTLE` (5) s after the first
  `PLAYER_ENTERING_WORLD` (the client's synced CVars arrive late) or while logging out; a name is **masked** in
  the gamepad UI (its saved value hidden); combat blocks writes, not judgments. **Two wanters** (#198, Codex four
  rounds): the stars while on, and easy fishing during a cast (`ST.Want(who, bool)`, which runs a pass;
  `ST.Wanted()` = either; `ST.WantedBy`), one record, the on edge the first wanter, the off edge the last;
  `ST.ClaimLines()` the rows both reports print. A name already at ours is the player's: never claimed or put back (NodeRadar's, likewise: whoever
  wrote a name puts it back). Logout puts ours back (settled, unmasked, out of combat), the record `retained`
  for the next login. `Start` (the registry's) arms the passes even with the pearl off. Tests:
  `test_sparkle_claims` (Codex's traces), `test_sparkle_claims_boot` (a whole-pearl-off login).
  `/gpearls sparkle target`: the soft-interact plate found without the quest test, every read labelled; a
  blocked identification says "could not determine", never "no plate". Unmeasured until day one.

## Trade summary (`trades`)

- **`Pearls\Trades.lua`**: trade summary (#45, pearl `trades`, Social > Trade, **off** by default; its panel, the
  log, inside). Completion only on the info message named `ERR_TRADE_COMPLETE` (by `GetGameMessageInfo`;
  the localized text as fallback). The money is the observed net change of `GetMoney` from `TRADE_SHOW` to
  `PLAYER_MONEY` after completion (or 2 s, or the next `TRADE_SHOW`); the window's offers only choose the
  wording ("You gave" / "You received") when one side offered and the purse moved by exactly that. The
  window (slots 1-6; 7 is the enchant slot) is read at every update while open. Two records, the active one
  and at most one closed one waiting 2 s for its message; `TRADE_SHOW` empties that slot (a confirmed one
  said, an unconfirmed one dropped) and a trade opened then, or within 2 s of a line, is **ambiguous and never
  reported** (the message names no trade). The log: the last 10 lines in `GlassPearlsCharDB.trades`, never
  synced. Unmeasured until day one.

## Train all (`trainall`)

- **`Pearls\TrainAll.lua`**: train all (#39, pearl `trainall`, Combat > Spells, **off** by default; no settings).
  Only a class trainer (`C_Trainer.GetTrainerType()` General, `IsTradeskillTrainer()` false) and only its
  class spells: available, a plain whole cost, not a profession, `C_TooltipInfo.GetTrainerService(i)` a Spell
  (type before id) whose ID `Data\Training.lua` has for this class, plainly unknown. A run (from the button)
  buys the cheapest first while the money lasts, one in flight, the list read again each step (indexes shift;
  the filter is never changed); confirmed only when the money reads exactly `before - cost` **and** the spell
  reads known (`TRAINER_UPDATE`, `PLAYER_MONEY`, `SPELLS_CHANGED`, after the buy, and at the 2 s deadline);
  the next step a frame later. Closing, combat and Disable end a run. Unmeasured until day one.
- **`Pearls\TrainAllFrame.lua`**: its button: our own, 80 px, parented to `ClassTrainerFrame` left of
  `ClassTrainerTrainButton` (read, never written), the count and cost in its tooltip (motion scripts while
  disabled), made once after `Blizzard_TrainerUI` loads.

## Junk spotlight (`junkspot`)

- **`Pearls\JunkSpot.lua`**: junk spotlight (#41, pearl `junkspot`, Loot & Bags > Merchant, **off** by default;
  its panel inside; `show` = `both` | `bags` | `tooltip`). Shows what the junk seller **may** sell: only while
  it sells (`junk` on and its `autoSell`), only the bags it sells from (`Junk.SellsFrom`), by `Junk.Judge` alone (the equipment-set snapshot
  once per pass). A coin (`Core\BagMarks.lua`'s kind `junkspot`) and a tooltip line, only for a bag button
  owner whose slot holds `data.id` ("Eligible for automatic sale: value" / "Kept: on your keep list"; a visit
  can still leave an eligible stack; a single item's value is the post-call's own data's sell price,
  `Bags.SellPriceLine`, never a second tooltip read, #161). Refreshed by the sell and keep sets' `SettingsSync.OnSetChanged`, Junk's
  `onSettingChanged`, `Enable` and `Disable`, `MERCHANT_CLOSED`, `EQUIPMENT_SETS_CHANGED` and
  `ITEM_LOCK_CHANGED` (Blizzard's lock handler never runs `UpdateItems`). Each refresh while on first installs the hooks its `show` needs, once each, so a seller switched on later gets them. Unmeasured until day one.

## Easy fishing (`fishing`)

- **`Pearls\Fishing.lua`**: easy fishing (#64, pearl `fishing`, Professions > Fishing, on by default; its panel
  inside; `interact` on, `sounds` and `names` off, `volume` 10-100). Never click the bobber. **A session** is a
  Fishing channel of the player's, from anywhere: `UNIT_SPELLCAST_CHANNEL_START` / `_STOP` with a plain ID of
  `F.CHANNEL` (the ladder 7620/7731/7732/18248 and 1229271; the 1240948 ladder is Forever's fishing *crafting*
  line, never cast), a watchdog reading `UnitChannelInfo` each second (plainly over: ended; unreadable 35 s:
  ended), `F.Adopt` at Enable and `PLAYER_ENTERING_WORLD` for a channel already running (switched on or
  `/reload` mid-cast; unreadable: 3 tries a second apart), ended by `PLAYER_LEAVING_WORLD` and Disable; a START
  while open renews it (one watchdog). **The Interact Key itself, its range 60 and the object icon are claims,
  not temps** (#198): `GetCVarInfo` reads the first two secure (measured 2026-11-06), so a temp never set them.
  They are the sparkle stars' claims (`ST.CVARS`, the same values): fishing wants them (`ST.Want("fishing",
  F.WantsClaims())` from every `F.Reconcile`: a session and `interact` on, never the style: the gamepad mask keeps a
  cast's records through a switch, Codex on #199), `SetCVar` with the
  player's value recorded and put back, if still ours, when the last wanter leaves (out of combat, after the
  login settles); a change of the player's during a cast stands until the next real activation. Documented
  limitations (Codex, four rounds; our review): a `/reload` mid-cast puts them back at its loading screen and
  claims them again once the new session settles, so a change made during that cast is ours again for the rest of
  it (theirs recorded, put back at its end); a client crash mid-cast saves no record (SavedVariables are written
  at a reload or logout), so the claims may stay until changed by hand: a day-one check. **Everything else is a temp CVar** (`C_CVar.SetTempCVar` /
  `RemoveTempCVar`): nothing of the player's is remembered or written. One reconciler: `held` (every name set
  without a throw: the cleanup marker, labelled applied / refused / unverified by the readback, which never
  decides it) against `F.Wanted()` (current state only: the interact group's arc and interact icon, only while
  `C_InputInterfaceStyle` plainly reads Mkb; the sounds; the NPC names). A name is set only when
  `GetCVarInfo` says plain, not secure, not read-only (the temp functions fail **silently** otherwise); a
  refused one isn't retried that session. **Gamepad**: Blizzard_Gamepad sets and removes the same soft-target
  temps itself, so each `INPUT_DEVICE_INTERFACE_TRANSITION` drops the interact names from `held` **unremoved**
  and reconciles a frame later. A guard frame (regen, the transition) is kept from the first Enable, also while
  off. Limitation: a temp has no owner (removing ours removes another addon's of the same name); no saved
  ledger until day one shows whether temps survive a reload; `/gpearls fishing reset` removes ours by hand.
  **The key** (root `Bindings.xml`, `GLASSPEARLS_FISH`): priority overrides on an owner frame for its keys
  (`GetBindingKey`), a click on our hidden `SecureActionButtonTemplate` (`GlassPearlsFishButton`) when idle,
  `INTERACTTARGET` in a session, none when off or Fishing unknown; applied only when different (recorded
  before the calls, so the `UPDATE_BINDINGS` they raise is a no-op), never under lockdown (recomputed at
  regen). The button: both edges, no `typerelease`, no `useOnKeyDown`, no snippets; **disarmed** except during
  a click: PreClick arms the highest known rank (not in lockdown, no session, no loot window), type last;
  PostClick disarms, never under lockdown. Unmeasured until day one.

## Library books (`books`)

- **`Data\Books.lua`**: **generated** by `Tools\gen_books.py` (never edit it): WoW Forever's 40 library books.
  The books are the client's (ItemSparse: "addition to any library's collection", bind on pickup, unique; the
  run fails if `Tools\books\books.csv` differs). Spots: Wowhead Forever's (the item's source object, the
  object's spawn points; shared cache, offline), each book **accepted in the CSV** (`spots` = `wowhead` or `hand`
  with its reason), zone positions converted with UiMapAssignment and validated by the generator (one build, one
  zone map per area, floor 0, finite, non-degenerate rectangles, continents 0 and 1), spots of one book within
  30 yd merged. Turn-in quests confirmed by Wowhead's cache, else `unconfirmed` or `absent`. `faction`, `status`,
  `entrance`, `note`. `Tools\books\report.txt` lists every decision (Wowhead's unused candidates included).
- **`Pearls\Books.lua`**: library books (#72, pearl `books`, Interface > Maps, on by default; `worldmap`,
  `minimap`, `nearby` all on). **States**, read fresh, unknown on any unreadable read: hidden (absent, or the
  other faction by `UnitFactionGroup`'s first return; an unreadable faction is unknown, never hidden), done
  (`IsQuestFlaggedCompleted` plainly true), have (carried or bank-inclusive count above 0, or remembered banked),
  need (all plainly absent **and the bank established**), unknown. The map shows need and unknown, the toast only
  need; an unconfirmed book is never need. **The bank**: recorded while open (`BANKFRAME_OPENED` to `_CLOSED`,
  synchronous at the close) in `GlassPearlsCharDB.books` (`bank`, `unsure`, `bankSeen`; item IDs only, never
  synced); a book plainly carried leaves the bank list; one whose counts can't be read during a visit is
  `unsure` (unknown) until resolved; until the first visit (`bankSeen`) a plain zero proves nothing, unless
  `B.BANK_COUNT_UNOPENED` (false: unmeasured). Refreshed a frame later (one token) on world entry, quest turn-in
  and log updates, bags, the bank events, `UNIT_FACTION` for the player; pins rebuilt when a state changed.
  **Nearby**: a 1 s ticker while on; HereBeDragons' position inside one pcall, every return plain; distance only
  to spots on the same continent (`GetWorldDistance` ignores the instance); a latch per book, alerted once within
  `ENTER` (100) yd, re-armed only by a plain reading `LEAVE` (150) yd from all its spots; quiet in an instance,
  dead, on a taxi (a book with no spot on this continent keeps its latch, #93). Several at once: a chat line
  each, the nearest on the toast. **The compass** (#93, `compass`, on; Codex three rounds): the toast's book
  is the target (in memory). Ended by arrival within `NEAR` (10) yd (backing away brings nothing back), its
  LEAVE re-arm, a state proved have / done / hidden, the pearl, `nearby` or `compass` off; kept and hidden
  while unknown, quiet, unreadable, on another continent or in combat (`B.InCombat`: noted combat, lockdown
  or `UnitAffectingCombat`). The ticker reconciles it every second, toast or not, in order: latches, the new
  target, then arrival or show. `/gpearls books [test | compass reset]` (reset works while off).
  Unmeasured until day one.
- **`Pearls\BooksFrame.lua`**: its toast (icon, name, where, how far; **stays until OK**: no timeout, not in
  `UISpecialFrames`; position per character) and its panel (the four switches, Test).

## Invite from whispers (`whisperinvite`)

- **`Pearls\WhisperInvite.lua`**: invite from whispers (#77, pearl `whisperinvite`, Social > Group, **off** by
  default; its panel inside; `recentAllies` off). A whisper whose whole text (trimmed, lower-cased) is `inv` or
  `invite`, from someone known by GUID (`WI.Known`: `GetAccountInfoByGUID(...).isFriend`, `C_FriendList.IsFriend`,
  `IsGuildMember`, and with the option `C_RecentAllies.IsRecentAllyByGUID`; never the group, never yourself),
  gets a group invite: `C_PartyInfo.InviteUnit(<the payload's sender string>)`, or for `CHAT_MSG_BN_WHISPER`
  (`bnSenderID`, a friend by `GetAccountInfoByID(...).isFriend`) `C_BattleNet.InviteFriend` on the **one** game
  account Blizzard's friends list would invite (WoW, online, `WOW_PROJECT_ID`, a realm, this region, your
  faction; every field checked plain; none or several is said and left to you). **Every gate needs positive
  evidence** (`WI.Gate`): solo, or leader (a raid assistant too); a party `IsPartyFull()` plainly false (never
  a raid conversion), a raid under 40; `CanInvite()` plainly true; no battleground `queued` / `confirm` and,
  only where `NUM_LE_LFG_CATEGORYS` exists, no `GetLFGMode` (a plain nil differs from unreadable); the sender
  already grouped is skipped silently. **The 10 s cooldown is consumed as soon as a known sender's keyword is
  recognized**, before any gate, so a skip is said once; keys: the character's GUID (shared by both paths) and
  `bn:<id>`. Nothing is whispered back. `/gpearls whisperinvite`: the last 10 requests. Unmeasured until day one.

## Untrained gear (`untrained`)

- **`Data\GearSkills.lua`**: **generated** by `Tools\gen_gearskills.py` (never edit it) from the client's SkillLine,
  SkillRaceClassInfo, ChrRaces and ChrClasses: `learn[classFile][raceID][skillLine] = minLevel` for each weapon (SkillLine
  category 6) and armor (8) skill a class and race can still learn (an applicable row with Availability 0 and no 0x100
  NOT_TRAINABLE flag, and none with Availability 1, a starting skill); race masks are two signed 32-bit words over
  ChrRaces' `PlayableRaceBit` (both 0: unrestricted, a convention no gear row uses); `subclass[itemClassID][subclassID]
  = skillLine` (weapons and armor, fixed; fishing poles and the rest left out); `kind`; English `names` for the
  report only. `Tools\gearskills\report.txt` has every class x race decision.
- **`Pearls\Untrained.lua`**: untrained gear (#86, pearl `untrained`, Loot & Bags > Bags, on by default; no settings).
  One `TooltipDataProcessor` item post-call (once; it checks `IsOn`): when the item maps to a skill line this
  character's class and race can still learn (`UnitClass` classFile, `UnitRace` raceID), and **the only red side** in
  the tooltip data (`leftColor` / `rightColor` at RED_FONT_COLOR) is the **right side of the slot line**, the line whose
  left text is `_G[itemEquipLoc]` from `GetItemInfoInstant` (the client prints the short type, "Sword", there;
  `GetItemSubClassInfo`'s name is the long one, used only in the note): that right font string (the post-call's own
  tooltip, `<name>TextRight<lineIndex>`) turned yellow, and a yellow note "Not trained yet: a weapon master teaches X"
  (armor: your class trainer) with "from level n" while below it. Any other red side, a secret or an unreadable read:
  left alone. Unmeasured until day one.

## World buff announcer (`worldbuffs`)

- **`Pearls\WorldBuffs.lua`**: world buff announcer (#104, pearl `worldbuffs`, Combat > Alerts, on by default; its panel
  inside; `dragonslayer`, `rend`, `zandalar`, `stormwind`, `sound`). Only what this client hears and sees; nothing sent.
  **Hearing**: `CHAT_MSG_MONSTER_YELL` / `_SAY`, only the 12th value (the sender GUID) read, its NPC ID
  (`WB.NpcID`: `Creature` or `Vehicle`, plain), never the text, name or language; a listed **(event, NPC) pair**
  (`WB.BUFFS`, game facts from a reference addon and Wowhead) opens its buff's **window** when none is open: a fixed
  bound (latest delay + grace) **checked against `GetTime()` on every use**, inside which later lines are ignored,
  even after receipt. The warning is a candidate ("may drop in about N s", from the first line heard): another line
  by the same NPC can warn for nothing; close turn-ins merge. **Receiving**: `UNIT_AURA` (payload untouched) queues
  one check a frame later, never in combat; per spell ID uninitialized / absent / present with its expiration and
  a `gap` flag after an unknown read; baselines at Enable, a switch turned on, PEW; **not** at regen end, whose
  read compares with before the fight, so a buff landed in combat is announced after it (#113). Received = absent ->
  present, or a positive expiration `REFRESH` (60) s later than the last positive one with no unknown between.
  "<buff> is on you" inside its window, once, **and without one** (#106: the line unheard; measured, Warchief's
  Blessing in Orgrimmar with nothing heard; it lands zone-wide and from other layers, often minutes apart), every drop
  said, its copies once (`WB.Copy`: an expiration within `QUIET` (60) s of the last announced one's, else, with no
  expiration, an announcement within 60 s; by expiration so a late post-combat one never hides the next drop, #113),
  a window's announcement included; **measured 2026-11-15: Thrall's yells came with the GUID missing** (nil 12th value), so no
  speaker matched; **Might of Stormwind** has no speaker mapped (its turn-in is 466, the speaker unmeasured).
  Never attributed to a turn-in. Expiry is
  silent (log `unconfirmed`). Sounds `Media\WorldBuffYell.ogg` / `WorldBuffDrop.ogg` (`PlaySoundFile`, Master; the
  deploy and the package check take `Media\*.ogg`). The day-one record: `GlassPearlsDB.worldbuffs.log` (10, IDs
  and numbers) and a ring of the last 8 lines heard (any NPC, 90 s; a line whose sender can't be read too, with
  `why` from `WB.Unreadable`: `secret`, `missing`, a GUID's kind, never the value), copied into the log on a
  window-less receipt to find Might of Stormwind's speaker and whether a buff's line came unreadable.
  `/gpearls worldbuffs [test]`. Unmeasured until checked in game.

## Gathering tracking (`gathertrack`)

- **`Pearls\GatherTrack.lua`**: gathering tracking (#110, pearl `gathertrack`, Professions > Gathering, on by
  default; **no settings**: a per-kind choice would be a synced key, and the sync registry was at 155 of its 160;
  #112 made room).
  Turns Find Herbs (2383, 8387) and Find Minerals (2580, 8388) back on through `C_Minimap.SetTracking(i, true)`, which
  casts the tracking spell from addon code and costs a GCD (NodeRadar's probe, 70450). **An arm** (one at most):
  the session's first `PLAYER_ENTERING_WORLD` with `isInitialLogin` plainly true (logged in dead: `died` instead),
  a revival (`PLAYER_DEAD` sets `died`, kept through release and loading screens; `PLAYER_ALIVE` / `PLAYER_UNGHOST` /
  PEW with `UnitIsDeadOrGhost` plainly false arms and clears it), or the pearl switched on after the registry's
  `Start` (a reload's `Enable` comes before it and arms nothing). Per kind pending / satisfied / gaveup; **satisfied
  is permanent for the arm** (seen active by any scan or `MINIMAP_UPDATE_TRACKING`, even before `nextAt`), so a
  player's off is never fought; a kind is dropped only when `IsPlayerSpell` of all its IDs is plainly false (an
  unreadable or late-filled list keeps it pending). Ended when nothing is pending, at 10 min ("dropped after
  waiting"), by `PLAYER_DEAD` or Disable. **A loading screen keeps the arm and gates everything** (`loading`: no
  step, mark or call; PEW resumes). **One scheduler**: `nextAt` (first wakeup 3 s after a login arm, 1 s otherwise;
  1.6 s after a call) and one tokened wakeup. A step scans again (indexes shift), waits without spending an attempt
  while `GT.Blocked` says no (combat, dead, feign death, taxi, no full control, vehicle, stealth, a cast or channel
  read plainly nil only, `NodeRadar.Learn.Busy()` not plainly false, the tracking spell's own
  `GetSpellCooldown().isActive`), then one call recorded in flight before it, judged 1.5 s later, 3 per kind.
  `/gpearls gathertrack`; the outcomes in `GlassPearlsCharDB.gathertrack` (10). Codex: three rounds to consensus.
  Unmeasured until checked in game.

## Waypoint routes (`way`)

- **`Pearls\Way.lua`**: waypoint routes (#139, pearl `way`, Interface > Maps, on by default; `worldmap`,
  `minimap`; Codex three rounds). Paste `/way` lines (the paste box, `/gpearls way paste`, `/way` alone) and
  get a route; the shared compass (`Core\Compass.lua`, owner `way`, priority 2: above the books, a hidden
  route reserving the ring) points at the current step; within `NEAR` (10) yd it is done and the next is
  current. **Parsing** (`W.Parse` / `ParseLine`): an optional leading `/word`, then `x y [note]` (the player's
  zone, read once per paste: HereBeDragons' `GetPlayerZone`, climbed from a dungeon / micro / orphan map
  through `GetMapInfo().parentMapID` to a zone, at most 5, cycles and secrets unreadable), `#mapID x y`
  (never climbed) or `Zone name x y` (the client's own localized names of `LandmarkData.zonemaps` and the
  two continents; exact, else one unique substring; several listed); `66,2` a comma decimal, `66.2, 34`
  a separator; 0-100, rounded to 0.01; a map must convert (`GetWorldCoordinatesFromZone`: west, north,
  continent, all plain). **A zone line** (a zone name or `#mapID` alone, with or without `/way`; the owner:
  bare coordinates are the map you stand on, Duskwood's pasted in Thunder Bluff landed there) makes the
  bare coordinates after it in that paste its zone's, until the next one; one `/way` with a zone alone
  says so and adds nothing. Notes lose `|` and control characters, 60 bytes on a character boundary. Bounds:
  20000 bytes, 200 lines, 100 steps; at most 5 problems said, then a count. A paste with no valid step leaves
  the route. A widely used waypoint add-on is the syntax's behaviour reference (All Rights Reserved, nothing
  copied). **The route** (`GlassPearlsCharDB.way` = `{ steps = { map, x, y, desc, done }, current, closed }`,
  never synced): `current` = `#steps + 1` is **complete** (kept across logins, said once). One `/way`
  appends (a new route; on a complete route the new step is current, armed); 100 is the whole route's cap.
  Previous / Next / a row: current, done or not, **disarmed** until a plain reading puts the player farther
  than `NEAR`. A step HereBeDragons can't place has no position: the route's own advance passes it (not done),
  chosen by hand it stays. `CleanRoute` at every Enable: invalid steps dropped, `done` kept on its step,
  `current` carried through the compaction. **The controller** (a 0.5 s ticker while there's a current step):
  eligibility first (`UnitIsDeadOrGhost`, `UnitOnTaxi`, `IsInInstance` each plainly false), then the
  position; **one advance per tick, the ring never advances a route**; it `Want`s the ring each tick, which
  is how the ring comes back (no window needed). Shown in combat. **`/way`**: claimed once a session, a
  frame after the registry's `Start` (or a later switch-on), only while `hash_SlashCmdList["/WAY"]` is nil and
  no `SLASH_*` global is plainly `/way` in any case; never taken over; off: it says so. `/gpearls way [x y
  note | paste | list | clear]`. Unmeasured until checked in game.
- **`Pearls\WayFrame.lua`**: its step list (per character `wayList`, kept by its top; as tall as the route up
  to 8 rows (`Height(n)`), the wheel beyond; number, an arrow at
  `bearing - facing` (`Compass.Angle`), the distance, or the zone on another continent, or "no position",
  coordinates and note; current highlighted, done dimmed and checked; repainted every 0.2 s while shown,
  scrolled to the current step only when it changes; Previous, Next, Paste, Clear; the X remembered as
  `closed` until a route is loaded or it's opened), the paste box (a multi-line edit box in a
  `UIPanelScrollFrameTemplate`, Load, Cancel), the pins (HereBeDragons-Pins, ref `WayFrame`: world map by map
  in 0-1, minimap by map in 0-1, **the current step's minimap pin by world position floating on the edge**;
  separate pools; a numbered disc, current gold, done grey; tooltip only) and its panel.

## Equipment set guard (`setguard`)

- **`Pearls\SetGuard.lua`**: equipment set guard (#142, pearl `setguard`, Loot & Bags > Bags, on by default;
  `destroy`, `sell`, `disenchant`, all on; its panel inside; Codex rounds to consensus). **None of the three
  warnings can stop anything** (a right-click sale can't be cancelled without replacing Blizzard's bag button;
  `SpellStopCasting` is protected): the help says so. **The game names an item's sets itself** ("Equipment
  Sets:", bag and worn items, measured 2026-11-19, #144), so no set names line. **Tooltip**: one item post-call
  (once; checks the pearl and `sell`), only at a merchant: `tooltipData.guid`'s location, a set item in bags 0-4
  -> a red "Careful when selling it to this merchant." (not "a right-click sells it": the Buyback tab
  doesn't). **Destroy**: `DELETE_ITEM_CONFIRM` (a token), a frame later, the cursor's location when it holds the
  payload GUID, else the GUID's; a set item: a chat line and our own click-through warning (UIParent child,
  strata DIALOG, grown to its text) anchored under the popup among six names (`SG.POPUPS`) whose `data.itemGUID`
  equals it, polled every 0.1 s (shown and the same GUID, read through `ask`; anything else hides it); no popup:
  `Notice`. **The uses**: one `hooksecurefunc(C_Container, "UseContainerItem")` (Blizzard's bag right-click,
  `Mainline/ContainerFrame.lua:1611`, which Forever loads; spell targeting; our junk seller), every call recorded
  (bag, slot, the GUID read right after the call, its sets; set item or not; `USES_MAX` 8, `KEEP` 5 s; one let go
  is done), a generation (`Forget`: Disable, loading screen) on every timer. **Disenchant** (13262, the only one,
  3 s): `SETTLE` (0.55) s after its `UNIT_SPELLCAST_START`, every unclaimed use within `PAIR` (0.5), either side, is that
  cast's (never a sale, never a later cast's; claimed even once the cast is over, but never a use made after
  its STOP / INTERRUPTED / FAILED / SUCCEEDED, by a use counter, since `GetTime()` ties within a frame), a set
  item among them warned
  ("Your Disenchant may be on <link>...", notice, sound) only while it is the live cast. **Sell**: a single set
  item used in bags 0-4 at a merchant with `sell` on, unclaimed, checked from `SALE_FROM` (1.1 s, past `PAIR`;
  a start near it still unsettled is waited for) to `SALE_UNTIL` (2.5 s) and at `BAG_UPDATE_DELAYED`: gone (no location, or neither a bag slot nor gear
  1-19: the buyback slots) -> "left your bags at this merchant: if you sold it, buy it back from the Buyback tab";
  still in its slot or unreadable: pending; held elsewhere: moved, dropped; the visit closing (`Merchant.On`,
  which also makes the session tracked) or the switch drops it. A visit already open when it's switched on isn't
  seen; dragging an item onto the merchant, a sale completed inside the call, `target-item` and inventory
  targeting aren't seen. `/gpearls setguard` lists the set items as the client reports them. Unmeasured.

## Camp timers (`camp`)

- **`Pearls\Camp.lua`**: camp timers (#149, pearl `camp`, Interface > Timers, on by default; `bag`, `campfire`,
  `countdown`, `sound`, all on; Codex eight rounds to consensus). The client's tables: the Cozy Sleeping Bag puts
  429960 (Well-Rested Tracking Aura: no duration, a periodic trigger every 60 s) on you, which adds a stack of
  429959 (Well-Rested, 2 h, up to 3, each refreshing it); 1229739 (Welcoming Campfire, 1 min) grants Camp
  Benefits (1229741) when it ends and comes back while you sit. One check reads the four a frame after `UNIT_AURA` (payload unread), at Enable, PEW
  and regen end; every callback carries a generation. **A presence** (one bag visit as far as the client can
  tell) starts at a plain present after anything else, at a plain present whose instance ID isn't plainly
  equal to the previous check's plain one, and at every PEW; `since` is its check's time; `entered` = `since`
  only after a plain absent or between two plain, different IDs. **One anchoring rule**: a Well-Rested
  application time (expiration - duration, both positive) later than `since` by more than `MARGIN` (0.5 s), the
  latest; else `entered`; else "waiting" (no time). A witnessed application (a plain count rise, or plainly
  absent -> present) is **pending** until a usable time, which then anchors whatever its margin; a check's
  time never anchors. Unresolved reads (tracking unknown; Well-Rested unknown, no count, no usable time) keep
  what is known and share one retry a second later (out of combat, 10 in a row); tracking unknown ends the
  presence. Overdue 3 s past the next stack: waiting. **Full** (the owner, 2026-11-21: the goal is 3 stacks
  at the full 2 h; at 3/3 each tick refreshes them, measured 1 h back to 2 h): 3 stacks given during the
  presence, by a witnessed rise to 3 or an application later than `since` + `MARGIN`; never at a presence's
  start; read before the tracking aura, so leaving in the same check still counts; once: `Notice` "3/3", the
  finish sound, the bar gone. **The countdown**: an anchor, not overdue, 2 or 3 stacks (not full) with a usable
  time now, Well-Rested lasting past the next tick + 3 s; the digit `ceil(left)` in (0, 10], shown and ticked once per
  change, zero silent. No campfire countdown (cut in review). The campfire: its own plain expiration; unknown
  keeps it, gone at a plain absent or once passed, hidden while Camp Benefits' application time (unknown keeps
  the last plain one) is no earlier than its own less `CAMP_SLACK` (2 s): the benefits given, the rest is a
  refresh. **Sounds**: only when due; tick 158565 then 25477, finish
  158566 then 25478 (`PlaySound(kit, "Master")`), the first with `willPlay` plainly true kept; both refused
  recorded (`camp sound <kind>`) and tried again next time. `/gpearls camp [test]`. Unmeasured until checked in
  game: whether 429960 is readable, the 60 s timing, `applications`, the instance ID on re-entry, the sounds,
  the campfire and its benefits landing within 2 s.
- **`Pearls\CampFrame.lua`**: its bars (one per view: icon, the client's name and the bag's "n/3", a
  `StatusBar` filled over the period, "m:ss" or "..." while waiting; click-through, draggable and raised above the options window (`FULLSCREEN_DIALOG`) during a test, its digits too,
  per character `camp`), its digits (`GameFont_Gigantic`, centre +260, click-through) and its panel.

## Group finder locations (`lfglocation`)

- **`Pearls\LFGLocations.lua`**: group finder locations (#165, pearl `lfglocation`, Social > Group, on by default;
  one setting, `members`, below; Codex rounds to consensus). Forever's group finder is `Blizzard_GroupFinder_VanillaStyle` (load on demand;
  the mainline one excludes camelot). **Hooks, once**, at `Enable` or a later `ADDON_LOADED` (any name, through
  `API.RegisterEvents`, unregistered once hooked or off), when the global `LFGBrowseSearchEntryTooltip_UpdateAndShow`,
  `LFGBrowseSearchEntryTooltip` and `LFGBrowseFrame` exist: `hooksecurefunc` on the function (a row's OnEnter and
  Blizzard's refresh of a hovered row both call it by name), `HookScript("OnHide")` on the tooltip and the browse page.
  Nothing written on Blizzard's tooltip (no field, size, point or child). **The people** (`LL.People`), as Blizzard's
  tooltip lists them: the leader (`GetSearchResultLeaderInfo`) at any size, then, only when `numMembers` is plainly at
  most 10, the members whose `isLeader` is plainly false; the getters are `SecretInChatMessagingLockdown` and
  `MayReturnNothing`, so the ID, each whole return and each field is read plain or not at all; a name plain and
  non-blank and `areaName` (LfgSearchResultPlayerInfo's, unused by Blizzard) plain and non-blank with `|` escaped,
  else no row (#167: measured 2026-11-29, 71139, the client fills `areaName` for a solo player and a group's leader,
  never the other members); the class colour from `C_ClassColor`. No row: no box. **The box**
  (`GlassPearlsLFGLocations`, UIParent child, `TooltipBackdropTemplate`, strata TOOLTIP, click-through, clamped): drawn
  by the hook only while on and both the tooltip and `LFGBrowseFrame` read plainly visible (the tooltip is a UIParent
  child: closing the finder or a tab switch may leave it shown), at least the tooltip's width; hidden by either
  `OnHide`, `Disable`, and its own `OnUpdate` (only while shown) when that stops being true; only a fresh
  `UpdateAndShow` shows it again. Below the tooltip; else above; else beside it, right then left; else invisible (alpha 0, still
  shown so its update can place it), never over the tooltip, which clamping would do (Codex on #166); screen pixels,
  plain, the vertical edges unreadable: below, the horizontal ones: invisible; chosen by the `OnUpdate` too since Blizzard anchors the tooltip right after the
  hook. Unmeasured until checked in game: the placement cases.
  **Members by /who** (#168, setting `members`, off; its panel inside; Codex 14 rounds, the plan on #168): every member
  with a plain name is listed, its `areaName`, else a looked-up zone (with "n min ago" from a minute), else a grey "?",
  and a footer ("Looking up X...", the click hint only when `LL.Ready` could send now, "Wait a few seconds"). **`LL.Ready`
  is the only send decision** (the footer, a row's left click, the key `GLASSPEARLS_LFGWHO` in `Bindings.xml` over the
  hovered listing): `LFGWho.Blocked` (one lookup at a time, 5 s apart, 10 s after someone else's `/who`, chat lockdown
  plainly false, the APIs), the listing's `isDelisted` and `hasSelf` both plainly false, `LL.Next` (the first member
  without `areaName`, answer or a 60 s pass after a timeout), its name converted. Rows: `HookScript("OnClick")` from a
  `hooksecurefunc` on `LFGBrowseSearchEntry_Init` and once over `LFGBrowseFrame.ScrollBox:EnumerateFrames()` (frames
  with a plain `resultID`), `resultID` read at click time; Blizzard's selection still toggles. The hovered `resultID`
  is kept from the tooltip hook until either `OnHide`. With `members` on, the box rereads it every 0.5 s (so the hint
  follows the pacing with the pointer still), stays shown at alpha 0 with no rows when nothing reads (chat lockdown),
  unplaced while empty, and redraws once when `members` turns on. Off: today's behaviour.
- **`Pearls\LFGWho.lua`**: the lookup engine behind it (#168; `docs/FOREVER-PROBE.md` has what LFGWhoProbe measured on
  71139). `C_FriendList.SendWho(WHO_TAG_EXACT .. ReplaceSurnameSeparatorWithLinkSeparator(name),
  Enum.SocialWhoOrigin.Social)`, never `SetWhoToUi`. **Reading** (the observer, `CHAT_MSG_SYSTEM` and `WHO_LIST_UPDATE`
  while `members` is on): only on our player line (a whole, anchored match of `WHO_LIST_GUILD_FORMAT` or
  `WHO_LIST_FORMAT`, positional specifiers honoured, the link target, i.e. the `%s` right after `|Hplayer:`, equal to the
  name or its linked form) or a `WHO_LIST_UPDATE`, while a lookup is open; `W.Accepted`: `GetNumWhoResults` plainly 1
  and 1, `GetWhoInfo(1)`'s `fullName` equal and `area` plain and non-blank. Cached 15 min, memory only; 3 s without:
  passed over 60 s. A zero total names nobody: no "not found". **Hiding** (a `ChatFrameUtil` message filter, only while
  no foreign `/who` was seen this session, within 2 s of our send; it writes no state and never waits for the
  observer, which may run before, between or after the chat frames): our player line when the list holds our answer,
  at most one per send, never one the observer saw and rejected; the `string.format(WHO_NUM_RESULTS, 1)` line that is
  the raw system event right after the answer the observer accepted. The text judged is `C_ChatInfo.GetChatLineText`'s
  original when given, and this frame's own text must match too. Documented limits: without the original, a frame
  judges what earlier filters made of a line (they must keep the `lineID`). **Someone else's `/who`**: a
  `hooksecurefunc(C_FriendList, "SendWho")` from the pearl's first Enable (ours exempt exactly once per send) abandons
  ours, starts the 10 s guard and stops hiding for the session; a first Enable after login (the registry's `Start` has
  run) assumes a `/who` it missed. If the route is already the UI's, Blizzard's Who handler selects the Who tab and
  shows the finder (`WhoList.lua:257-276`), even closed before the answer; left alone. `W.Stop` is the one cleanup
  (setting off, Disable); the pacing survives it. Unmeasured until checked in game: the formats and `lineID`s against
  the raw lines, `GetChatLineText` in a filter, the key through `Bindings.xml`, the 5 s pacing, instances.

## Bags for trades (`tradebags`)

- **`Pearls\TradeBags.lua`**: bags for trades (#177, pearl `tradebags`, Social > Trade, on by default; its panel
  inside; `received` off, `close` on; Codex one round on the plan). Forever's trade window opens the bags only in the gamepad
  UI (`Mainline/TradeFrame.lua:29-32`). **Yours**: one `hooksecurefunc("InitiateTrade")` (the unit menu, `/trade`;
  once, checks the pearl) records an ask `{ at, guid }`; at `TRADE_SHOW` the trade is yours when the ask is under
  `ASK_WINDOW` (65 s: the request popup's 60 s plus slack) and, when both read plainly, its GUID equals
  `UnitGUID("NPC")`; consumed by that `TRADE_SHOW`; someone else's `TRADE_REQUEST` forgets it; an item dropped on a
  player in the world isn't seen (the bags are open then). One session from `TRADE_SHOW` to the first
  `TRADE_CLOSED` (it fires twice), a token; a frame later: yours or `received`, `TradeFrame` shown, out of combat,
  the gamepad UI plainly off, `IsAnyBagOpen()` plainly false, then **`OpenAllBags()` with no frame** (a frame
  argument writes Blizzard's `FRAME_THAT_OPENED_BAGS`). The close (`close`, only bags this session opened, out of
  combat, gamepad off): `CloseBackpack` and `CloseBag(1..NUM_TOTAL_BAG_FRAMES)`, `CloseAllBags`' body without
  its write of that variable, never the keyring; a call that throws is recorded, the rest still closed, the report
  says how many failed. **A bag add-on** that hooks `OpenAllBags` and hides Blizzard's frames (it closes on
  `CloseAllBags`): Blizzard's bags read closed after the open, so its window, opened or already open, is left as it
  is (Codex on #178). A loading screen or Disable ends the session closing nothing.
  `/gpearls tradebags`: the last decision. Unmeasured until checked in game: who gets `TRADE_REQUEST`, the GUID,
  taint from bags opened by addon code.

## Mute noisy sounds (`mute`)

- **`Pearls\Mute.lua`**: mute noisy sounds (#200, pearl `mute`, System > Sound, **off** by default; its panel inside;
  `wolves`, `alchemy`, `crafting` on, `when` = `windows` | `always`; Codex three rounds). `M.GROUPS`: sound file IDs
  the owner picked by ear with MuteProbe (docs/FOREVER-PROBE.md), each with its soundkit: the wolf model's idle
  sounds plus its alert and aggro (every wolf's, hunter pets too; the probe's auction-house check muted them with
  the form's, never the idle ones alone), Alchemy's soundkit 1105, the crafting loop most professions share plus First
  Aid's and the sharpening stones' finish (568424, from the tables only). `MuteSoundFile` / `UnmuteSoundFile`
  (undocumented, return nothing; a mute stops a playing sound and **survives `/reload`**, a logout unmeasured; no
  read, no owner: an unmute undoes another add-on's mute of the file, the help says so). **Windows**: `MAIL_`,
  `MERCHANT_`, `AUCTION_HOUSE_` show and close, and `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` with a plain
  type of the three (Blizzard's frames close on that HIDE), set and clear `open[kind]`; `PLAYER_LEAVING_WORLD` (a
  guard frame kept from the first Enable, or from a `Start` that leaves files held, also while off, so a failed
  unmute is retried; Codex on #201) and Disable clear it;
  Enable adopts one already open (`C_PlayerInteractionManager.IsInteractingWithNpcOfType` of MailInfo, Merchant,
  Auctioneer, plainly true). **One reconciler**: wanted = the groups on, while `state.on` (set inside Enable and
  Disable: the registry marks a pearl live only after them) and a window is open or `always`. `held`
  (`GlassPearlsDB.mute.held`, saved, whole positive IDs only) is the cleanup evidence, `applied` (memory) what was
  muted this session: every wanted file not applied is muted (so the first pass re-mutes a held one, as an unmute
  then a mute: whether mutes stack is unmeasured), every held or applied one not wanted unmuted; a record goes only after a successful call, a throw is recorded once per file
  and session (`mute mute <id>`, `mute unmute <id>`) and retried by the next pass. The registry's `Start` runs a pass
  on or off, so a reload, crash or logout leaves nothing muted. Limit: `held` is per WoW account, a mute the
  client's: switching accounts without exiting can leave files muted. `/gpearls mute` (muted now, and what a
  failed call left to put right). Unmeasured: the window events in game, a mute across a logout, stacking.

## Loot the boss's Real (`reals`)

- **`Data\Reals.lua`**: **generated** by `Tools\gen_reals.py` (never edit it) from `Tools\reals\bosses.csv` (key,
  encounters, NPCs, count, map, evidence, forms: `measured` for Lower Blackrock Spire's eight, Stratholme and four of
  the Shaper's Terrace (#218, the pearl's own saved data), `reference` for the rest, the
  boss lists of community Forever add-ons used as game facts, never named in public), checked against the client's
  DungeonEncounter and Map: the run stops on an unknown encounter, one on another map, one at difficulty 215 (Season
  of Discovery's 20-player Sunken Temple raid), an encounter or NPC in two keys. `byEncounter`, `byNpc`, `shared` (more
  than one NPC: Dreamscythe and Weaver, Morphaz and Hazzas, the Ravasaur Hunters; **`forms`**, other IDs of the *same* corpse, join `byNpc` but
  never make a boss shared: Balnazzar's corpse carries Dathrohan's 10812, #218), `mapByKey`, `dungeons` (109, 229,
  230, 289, 329, 429, 2974, 3001), `keys` in the CSV's order, English `names` and `dungeonNames` for the command and a
  restored reminder only. `Tools\reals\report.txt` lists every encounter of those maps left out and why. Not in this
  build's table, so left out: Thaurissan's 245 and Emberseer's 276. King Op (3504)
  waits for a Real seen from him.
- **`Pearls\Reals.lua`**: loot the boss's Real (#26, pearl `reals`, Loot & Bags > Loot, on by default; `sound`; its
  panel inside; Codex five rounds to consensus, the plan on #26; LootBossProbe's measurements in
  docs/FOREVER-PROBE.md). **A kill**: `ENCOUNTER_END` with a plain listed ID and plain success 1, `IsInInstance` plainly
  true, the instance ID in `dungeons` and the key's own map, `UnitLevel` plainly 52 or more; nothing when the key is
  done today, credited in the last `RECENT` (60) s (a Real looted before its kill event), already pending (its other
  encounter ID joins) or at the cap (`GetCurrencyInfo(3469)` plain quantity at or above a plain maximum above 0).
  Pending = `{ key, name (the payload's, memory only), at, server, map, alerts }`. **Credit, never a fallback**: the
  loot window's evidence (from the first `LOOT_READY` / `LOOT_OPENED` that reads rows to `LOOT_CLOSED`; later reads add,
  never erase: per slot `real`, `realKey` when every `GetLootSourceInfo` GUID is a plain Creature or Vehicle whose NPC
  names one key, `handled`; `corpseKeys`; `complete` when every type and currency ID read plainly, and no row reads type
  0 the first time it's seen (another handler looted it first); a slot whose plain source GUIDs share none with the
  ones it was first read with starts a new window, before anything of that read is kept or logged: a close that never
  came); faster loot calls `R.BeforeLoot` just before its first `LootSlot` (a row may clear inside the call, and the
  handlers' order isn't promised; Codex on #206); a Real slot's first
  `LOOT_SLOT_CLEARED` (the client sends two; within `GAIN_KEEP` of `LOOT_CLOSED` it still uses the closed window) queues `{ key, at }` (`CLEARED_KEEP` 15 s, survives a new window), a gain
  (`CURRENCY_DISPLAY_UPDATE` 3469 with a plain positive change, else the plain quantity above the last) queues `{ at }`
  (`GAIN_KEEP` 2 s; a new window reads the quantity as the baseline), oldest pairs with oldest and credits that key: done today (`GlassPearlsCharDB.reals.done[key]` =
  server time + `GetSecondsUntilDailyReset`, else `GetQuestResetTime`, each plain in (0, 86400]; neither: no stamp),
  `recent`, pending cleared. A loading screen empties both queues. **Retired, not done**: a complete window with no
  Real whose `corpseKeys` hold a pending key that isn't `shared`. **Reminders**, at most `ALERTS` (3): the first `WAIT`
  (8) s after the kill out of combat (`API.InCombat`), else at the fight's end; then at each later
  `PLAYER_REGEN_ENABLED`, every entry at least `WAIT` old due; the cap read first (at it, all dropped silently); one
  `Notice` ("Check <name> for your <Real>" or "Check n bosses"), one chat line naming each, one `PlaySound(RAID_WARNING,
  "Master")` (a refusal recorded, `reals sound`). **Leaving**: a `PLAYER_ENTERING_WORLD` whose instance (0 outdoors)
  reads plainly other than the pending map: one line per entry with alerts under 3 unless at the cap, then all cleared;
  dead, a ghost or unreadable keeps them. **A /reload**: `reals.pending` saves `{ key, map, server, alerts }` (never the
  name); `R.TryRestore`, at each PEW, kill and loot window until one finds the instance and server time plain (until then
  `savePending` keeps the saved list beside new entries, and a credit or retirement removes that boss's saved entry
  too; switched off drops it), restores those in the same instance, under 30 min, not done, due at the next fight's
  end, named from the data. `reals.log`: the last 20 Real rows from an unlisted NPC in a listed dungeon (NPC, the
  `ENCOUNTER_END` within 60 s, instance), once a window each. `R.Clean` drops a row whose NPC the
  list has since gained. Switched off: everything pending dropped. **Dismissed** (`R.Dismiss`, `/gpearls reals dismiss` or
  the panel's button, #218): every pending boss and any saved one a restore waits for, none stamped done. `/gpearls reals
  [dismiss | test]`. Measured in Lower Blackrock Spire (71346) and Stratholme (2026-12-22); Dreamscythe and Weaver's corpses are the first live check.
