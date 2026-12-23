# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

GlassPearls is a **quality-of-life addon for World of Warcraft: Forever 1.60.1** (Interface
`16001`), written in **Lua 5.1**. It has a single owner (Spotnick) and uses the same stack and
conventions as the sibling Forever addons: `..\GlassChat` (the template for this repo's tooling,
tests and CI, and the pilot consumer of LibAccountSync) and `..\GlassMail` (the closest in size and
shape). When this file doesn't cover something, check how those handle it before you invent a new
idiom.

**Goal:** many small quality-of-life touches in one addon, each one a **pearl**: a small,
independent feature the player switches on or off on its own. It wears WoW Forever's own look by
default and Glass UI's glass when Glass UI is installed (owner). The milestones, the plan and the
day-one checklist are [docs/PLAN.md](docs/PLAN.md).

**Status: v1.7.2** (2026-12-22; v1.7.1 2026-12-17; v1.7.0 2026-12-15; v1.6.0 2026-12-10; v1.5.0 2026-12-07; v1.4.0 2026-11-28; v1.3.0 2026-11-22; v1.2.0 2026-11-19; v1.1.0 2026-11-18; v1.0.2 2026-11-17; v1.0.1 2026-11-16; v1.0.0, the first release, 2026-11-15); M1 (docs/PLAN.md): the options window and the look (#3) and settings sync
(#4) and the first pearl, the bags-full helper (#6), are built, the second, map landmarks (#10), and the
third, low spell ranks (#12), the fourth, junk selling and repair (#15), the fifth, the fixate alert (#17), and the sixth,
uncrushable (#19), the seventh, buff alerts (#21), the eighth, the paladin tank reminders (#22), the ninth, the training reminder (#27), the tenth, restock (#14), the eleventh, the raid mark wheel (#34), the twelfth, auto gossip (#47), the thirteenth, faster loot (#36), the fourteenth, low-rank buffs (#42), the fifteenth, instance gear reminders (#43), and the sixteenth, hunter pet care (#38), and social automation (#37), easy delete (#40), quest loot sparkle (#44), trade summary (#45), train all (#39), the junk spotlight (#41), easy fishing (#64), library books (#72), invite from whispers (#77), untrained gear (#86), the world buff announcer (#104), gathering tracking (#110), waypoint routes (#139), the equipment set guard (#142), camp timers (#149), group finder locations (#165), bags for trades (#177), mute noisy sounds (#200), loot the boss's Real (#26); the day-one
probe (#5) follows. The pearls that sell, buy, pick or destroy were audited offline (#61,
[docs/AUDIT.md](docs/AUDIT.md): the property, the trace matrix, 15 findings with witness tests, the
declared exceptions). Nothing
has been measured in game for this addon: the client is unavailable until 2026-11-04, so every
client claim is on the day-one checklist in docs/PLAN.md.

## Layout

TOC load order: `Libs\LibGlass-1.0\LibGlass-1.0.xml` → `Libs\LibAccountSync-1.0\LibAccountSync-1.0.xml`
→ `Libs\LibCompass-1.0\LibCompass-1.0.xml` → `Libs\CallbackHandler-1.0\CallbackHandler-1.0.lua` → `Libs\HereBeDragons-2.0\HereBeDragons-2.0.lua` →
`Libs\HereBeDragons-2.0\HereBeDragons-Pins-2.0.lua` → `Compat.lua` → `Theme.lua` → `UI.lua` →
`AccountSync.lua` → `Pearls.lua` → `SettingsSync.lua` → `Core\ToolItems.lua` → `Core\Bags.lua` →
`Core\Merchant.lua` → `Core\AuraAlert.lua` → `Core\Notice.lua` → `Core\BagMarks.lua` → `Core\Compass.lua` → `Core\EquipSets.lua` →
`Data\Landmarks.lua` → `Data\SpellRanks.lua` → `Data\AuraDurations.lua` → `Data\Training.lua` → `Data\Restock.lua` → `Data\Books.lua` → `Data\GearSkills.lua` → `Data\Reals.lua` → *(pearl files: `Pearls\BagsFullFrame.lua` →
`Pearls\BagsFull.lua` → `Pearls\Landmarks.lua` → `Pearls\SpellRanksFrame.lua` →
`Pearls\SpellRanks.lua` → `Pearls\JunkFrame.lua` → `Pearls\Junk.lua` → `Pearls\FixateFrame.lua` →
`Pearls\Fixate.lua` → `Pearls\Uncrushable.lua` → `Pearls\BuffsFrame.lua` → `Pearls\Buffs.lua` → `Pearls\PaladinTank.lua` → `Pearls\TrainingFrame.lua` →
`Pearls\Training.lua` → `Pearls\RestockFrame.lua` → `Pearls\Restock.lua` → `Pearls\MarkWheelFrame.lua` →
`Pearls\MarkWheel.lua` → `Pearls\AutoGossipFrame.lua` → `Pearls\AutoGossip.lua` → `Pearls\FastLootFrame.lua` →
`Pearls\FastLoot.lua` → `Pearls\LowBuffs.lua` → `Pearls\InstanceGearFrame.lua` → `Pearls\InstanceGear.lua` →
`Pearls\PetCareFrame.lua` → `Pearls\PetCare.lua` → ... → `Pearls\Fishing.lua` → `Pearls\BooksFrame.lua` →
`Pearls\Books.lua` → ... → `Pearls\WayFrame.lua` → `Pearls\Way.lua` → `Pearls\SetGuard.lua` → `Pearls\CampFrame.lua` → `Pearls\Camp.lua` → `Pearls\LFGWho.lua` → `Pearls\LFGLocations.lua` → `Pearls\TradeBags.lua` → `Pearls\Mute.lua` → `Pearls\Reals.lua`)* →
`Options.lua` → `Minimap.lua` → `GlassPearls.lua`. Pearls load after
everything they may use (they register sets with settings sync at file scope; test_toc checks the
order) and before the options window and bootstrap.

**Each file's design is in [docs/CORE.md](docs/CORE.md) (the framework and shared modules) and
[docs/PEARLS.md](docs/PEARLS.md) (each pearl with its frame and data files)**: the contracts the
tests check and the reviews agreed, with every measured fact. **Read a file's section before
changing that file, and update it in the same PR.** Below, one line each.

- **`Libs\`**: two kinds. **Externals** (LibGlass-1.0, LibAccountSync-1.0, LibCompass-1.0): `.pkgmeta` pins,
  gitignored, never committed (tests read `..\LibCompass` or `$env:LIBCOMPASS`, like the others; the deploy takes the pins). **Vendored** (HereBeDragons-2.0 + Pins 2.18-release, CallbackHandler-1.0
  minor 8): committed **unmodified** with their notices, for the map landmarks' pins. Update one only
  by copying the new release over it whole (`References\Addons\Libraries\HereBeDragons`); test_toc
  checks the versions, the notices and that nothing is both.

- [`Compat.lua`](docs/CORE.md#compatlua): `GlassPearls.API`, the only route to client APIs that moved or may be absent (`IsSecret`, `RegisterEvents`, `InCombat`, `Restricted`, `SafeFrame`, ...), and `Fail(key, err)`, the **one** failure recorder (`/gpearls failures`). No build constant or per-build warning (#148).
- [`Theme.lua`](docs/CORE.md#themelua): the look, fixed once at `ADDON_LOADED`: WoW Forever by default, Glass UI's glass when its suite answers and the switch is on, else the own look (`GlassPearlsDB.look`, Forever or Pearl, #119); the suite's live tint and accent (#117). Helpers `Window`, `Reading`, `Control`, `Accent`, `NewGlass`.
- [`UI.lua`](docs/CORE.md#uilua): the shared widgets (`Label`, `Header`, `Tooltip`, `Button`, `Check`, `Gear`, `Radios`, `Number`, `Search`, `SetList`), Blizzard templates in both looks; a value control returns a `refresh`.
- [`Pearls.lua`](docs/CORE.md#pearlslua): the registry: `Pearls.Register{ key, name, desc, default, category, section, Enable, Disable, defaults, configure, help, onReset, onSettingChanged, Start }`, `IsOn`, `Set`, `Setting` / `SetSetting` (a pearl's own settings, only what differs from a default saved). `Enable` / `Disable` / `configure` / `onReset` run under `pcall`.
- [`AccountSync.lua`](docs/CORE.md#accountsynclua): one LibAccountSync-1.0 instance on the wire tag `"GlassPearls"` (**permanent: never change it**); payloads `"<kind>\n<body>"`, validated, never run. Its store `GlassPearlsSyncDB` holds the household key: **never fold it into `GlassPearlsDB` or anything exported**.
- [`SettingsSync.lua`](docs/CORE.md#settingssynclua): settings sync across the owner's accounts (#4): per-key last-writer-wins stamps, sets with permanent tombstones, `SS.RETIRED` for removed keys, a fixed byte budget per part (`test_sync_budget`), `SETS_MAX` 10, `SET_MAX` 200, `KNOWN_MAX` 200, origins at most 24 bytes. These limits are the wire format: read its section before changing one.
- [`Core\ToolItems.lua`](docs/CORE.md#coretoolitemslua): **generated** by `Tools\gen_tools.py` (every item the client marks as a tool): never edit it, re-run the script on a new build.
- [`Core\Bags.lua`](docs/CORE.md#corebagslua): bag facts for any pearl: `Slot`, `Snapshot` (`true`: strict, for an automatic action), `Fits` / `Take` (true, false, or **nil when it can't be told**), `Candidates` (what may be destroyed, on known data only), item values with Glass House's auction prices (#194).
- [`Core\Merchant.lua`](docs/CORE.md#coremerchantlua): the merchant session for any pearl (#15, #14): `IsOpen`, `Session`, `On`, `After`, and `Report` / `Await`, one pearl's outcome for a visit another waits for (restock waits for junk).
- [`Core\AuraAlert.lua`](docs/CORE.md#coreauraalertlua): what the aura-alert pearls share (#21): `AA.Read` (present, absent or unknown), the client's aura sounds (held under combat or an addon restriction, #203), `AA.Entry`.
- [`Core\Notice.lua`](docs/CORE.md#corenoticelua): the centre text any pearl shows (`Notice.Show`); never Blizzard's raid warning, which moves the private-aura anchor.
- [`Core\BagMarks.lua`](docs/CORE.md#corebagmarkslua): marks on Blizzard's bag buttons for any pearl (#38, #41): our own child frames in a weak table, nothing written on Blizzard's buttons.
- [`Core\EquipSets.lua`](docs/CORE.md#coreequipsetslua): which equipment sets hold one copy, by location, never by item ID (#142): `ForLocation` / `ForGUID` answer names, `false` (in none) or `nil` (unknown).
- [`Core\Compass.lua`](docs/CORE.md#corecompasslua): the compass ring any pearl points with (#93, #139), drawn by LibCompass-1.0 (MINOR 2+): an adapter over one instance, owners by priority (`Register`, `Want`, `Drop`, `Changed`).
- [`Options.lua`](docs/CORE.md#optionslua): our own options window (categories left, a checkbox per pearl right, a gear to its Configuration Panel, which scrolls only when taller than its space, #107), Settings > Appearance and the look question (#119).
- [`Minimap.lua`](docs/CORE.md#minimaplua): the glass pearl on the minimap (#121), hand-made, no library; `GlassPearlsDB.minimap = { hide, angle }`, never synced.
- [`GlassPearls.lua`](docs/CORE.md#glasspearlslua): bootstrap (saved settings, the look at `ADDON_LOADED`), `GP.Settings` and `/gpearls`; loads last.

The pearls, in the order they were built (files under `Pearls\` unless named):

- [The bags-full helper](docs/PEARLS.md#the-bags-full-helper-bagsfull) (`bagsfull`, #6, on; `BagsFull.lua`, `BagsFullFrame.lua`): when loot doesn't fit, offers the cheapest grey (or white) stack to destroy, then loots the row; the delete runs inside the window's click, decided again there.
- [Map landmarks](docs/PEARLS.md#map-landmarks-landmarks) (`landmarks`, #10, on; `Data\Landmarks.lua`, `Landmarks.lua`): dungeon and raid entrances, transports, flight points and zone levels on the world map and minimap (HereBeDragons pins, tooltip only). The data is generated: never edit it.
- [Low spell ranks](docs/PEARLS.md#low-spell-ranks-spellranks) (`spellranks`, #12, on; `Data\SpellRanks.lua`, `SpellRanks.lua`, `SpellRanksFrame.lua`): lists bar slots, macros and Click Casting bindings that cast a lower rank than you know, and updates them out of combat. The data is generated.
- [Sell junk & repair](docs/PEARLS.md#sell-junk--repair-junk) (`junk`, #15, on; `Junk.lua`, `JunkFrame.lua`): sells greys and the sell list at a merchant, one sale in flight, each confirmed, then repairs (guild funds first); reports each visit to restock.
- [The fixate alert](docs/PEARLS.md#the-fixate-alert-fixate) (`fixate`, #17, on; `Fixate.lua`, `FixateFrame.lua`): by spell ID only, never a name: the client's own aura sound, and the alert while the aura can be read.
- [Uncrushable](docs/PEARLS.md#uncrushable-uncrushable) (`uncrushable`, #19, on; `Uncrushable.lua`): how far you are from uncrushable, in the character stats, from Blizzard's Forever paper-doll math.
- [Buff alerts](docs/PEARLS.md#buff-alerts-buffs) (`buffs`, #21, on; `Data\AuraDurations.lua`, `Buffs.lua`, `BuffsFrame.lua`): Clearcasting, Innervate, Power Infusion and three Blessings, from aura reads and Blizzard's proc overlay. The durations are generated.
- [Paladin tank reminders](docs/PEARLS.md#paladin-tank-reminders-paladintank) (`paladintank`, #22, on; `PaladinTank.lua`): out of combat, Righteous Fury off or ending, for a paladin who knows it.
- [The training reminder](docs/PEARLS.md#the-training-reminder-training) (`training`, #27, on; `Data\Training.lua`, `Training.lua`, `TrainingFrame.lua`): at a level-up, what the trainer now teaches, only what is provably learnable. The data is generated from a curated list (`FIXES`, `NOT_TALENTS`).
- [Restock](docs/PEARLS.md#restock-restock) (`restock`, #14, on; `Data\Restock.lua`, `Restock.lua`, `RestockFrame.lua`): buys food, water, ammunition and reagents once junk reports the visit ready, one purchase in flight, under spending limits. The data is generated.
- [The raid mark wheel](docs/PEARLS.md#the-raid-mark-wheel-markwheel) (`markwheel`, #34, on; `MarkWheel.lua`, `MarkWheelFrame.lua`): a mark wheel on a key, the mark set by Blizzard's secure `raidtarget` action, out of combat only. **Never `Menu.ModifyMenu`** (#82: it tainted Blizzard's unit menus).
- [Auto gossip](docs/PEARLS.md#auto-gossip-autogossip) (`autogossip`, #47, on; `AutoGossip.lua`, `AutoGossipFrame.lua`): picks a gossip option (the always list, a vendor's lone option, the lone rule), never with quest business, and offers to remember repeated picks.
- [Faster loot](docs/PEARLS.md#faster-loot-fastloot) (`fastloot`, #36, on; `FastLoot.lua`, `FastLootFrame.lua`): with auto loot, takes every slot it safely can, one pass per loot session. It keeps its session listeners while off on purpose.
- [Low-rank buffs](docs/PEARLS.md#low-rank-buffs-lowbuffs) (`lowbuffs`, #42, on; `LowBuffs.lua`): says when another player's single-target buff lands at a lower rank than they could cast; an optional whisper to people you know.
- [Instance gear reminders](docs/PEARLS.md#instance-gear-reminders-instancegear) (`instancegear`, #43, on; `InstanceGear.lua`, `InstanceGearFrame.lua`): the Argent Dawn trinket in Scholomance and Stratholme, once per entry.
- [Hunter pet care](docs/PEARLS.md#hunter-pet-care-petcare) (`petcare`, #38, on; `PetCare.lua`, `PetCareFrame.lua`): hunters only: a feeding window with a secure Feed button, and dead, missing or passive pet warnings.
- [Social automation](docs/PEARLS.md#social-automation-social) (`social`, #37, **off**; `Social.lua`): answers summons, resurrections, duels and invites from people you know through the APIs the popups' own buttons call.
- [Easy delete](docs/PEARLS.md#easy-delete-easydelete) (`easydelete`, #40, **off**; `EasyDelete.lua`): types the delete confirmation's word for rare and better items; never for a set item.
- [Quest loot sparkle](docs/PEARLS.md#quest-loot-sparkle-sparkle) (`sparkle`, #44, **off**; `Sparkle.lua`, `SparkleStars.lua`): the loot sparkle through CVars, restored when off, and stars on the soft-interact target's nameplate, whose CVar claims easy fishing shares (#90, #198).
- [Trade summary](docs/PEARLS.md#trade-summary-trades) (`trades`, #45, **off**; `Trades.lua`): a chat line and a log of each completed trade's net money.
- [Train all](docs/PEARLS.md#train-all-trainall) (`trainall`, #39, **off**; `TrainAll.lua`, `TrainAllFrame.lua`): a button at a class trainer that buys its class spells, cheapest first, each confirmed.
- [Junk spotlight](docs/PEARLS.md#junk-spotlight-junkspot) (`junkspot`, #41, **off**; `JunkSpot.lua`): a coin on bag slots and a tooltip line for what the junk seller may sell.
- [Easy fishing](docs/PEARLS.md#easy-fishing-fishing) (`fishing`, #64, on; `Fishing.lua`): one key casts, then interacts; the interact CVars claimed during a cast, the rest as temp CVars.
- [Library books](docs/PEARLS.md#library-books-books) (`books`, #72, on; `Data\Books.lua`, `Books.lua`, `BooksFrame.lua`): WoW Forever's 40 library books on the maps, a toast nearby and the compass. The data is generated.
- [Invite from whispers](docs/PEARLS.md#invite-from-whispers-whisperinvite) (`whisperinvite`, #77, **off**; `WhisperInvite.lua`): invites someone you know who whispers `inv` or `invite`.
- [Untrained gear](docs/PEARLS.md#untrained-gear-untrained) (`untrained`, #86, on; `Data\GearSkills.lua`, `Untrained.lua`): a weapon or armor type's red tooltip line turned yellow when your class and race can still learn it. The data is generated.
- [World buff announcer](docs/PEARLS.md#world-buff-announcer-worldbuffs) (`worldbuffs`, #104, on; `WorldBuffs.lua`): world buffs about to drop (heard by the speaker's NPC ID) and received.
- [Gathering tracking](docs/PEARLS.md#gathering-tracking-gathertrack) (`gathertrack`, #110, on; `GatherTrack.lua`): turns Find Herbs and Find Minerals back on after a login or a revival.
- [Waypoint routes](docs/PEARLS.md#waypoint-routes-way) (`way`, #139, on; `Way.lua`, `WayFrame.lua`): pasted `/way` lines become a route: a step list, map pins and the compass.
- [Equipment set guard](docs/PEARLS.md#equipment-set-guard-setguard) (`setguard`, #142, on; `SetGuard.lua`): warns when a set item is destroyed, sold or disenchanted (it can stop none of them).
- [Camp timers](docs/PEARLS.md#camp-timers-camp) (`camp`, #149, on; `Camp.lua`, `CampFrame.lua`): the sleeping bag's Well-Rested stacks and the campfire.
- [Group finder locations](docs/PEARLS.md#group-finder-locations-lfglocation) (`lfglocation`, #165, on; `LFGLocations.lua`, `LFGWho.lua`): the zones of a listing's people beside the group finder's tooltip, and the members' zones by `/who` (#168).
- [Bags for trades](docs/PEARLS.md#bags-for-trades-tradebags) (`tradebags`, #177, on; `TradeBags.lua`): opens the bags for a trade and closes those it opened.
- [Mute noisy sounds](docs/PEARLS.md#mute-noisy-sounds-mute) (`mute`, #200, **off**; `Mute.lua`): mutes wolf, Alchemy and crafting sounds, at mail, merchants and the auction house or always.
- [Loot the boss's Real](docs/PEARLS.md#loot-the-bosss-real-reals) (`reals`, #26, on; `Data\Reals.lua`, `Reals.lua`): reminds you to loot a boss's Real in the listed dungeons. The data is generated.

### Adding a pearl

1. `Pearls\<Name>.lua`, starting `GlassPearls = GlassPearls or {}`, calling
   `GlassPearls.Pearls.Register{...}` at file scope and doing **nothing else until `Enable`**
   (no frames registered for events, no hooks). The key is the saved key: lower-case letters or
   digits, permanent. Give it a `category` from `Pearls.CATEGORIES` and a `section`.
2. List it in the TOC after `Pearls.lua` (test_toc checks the order); the deploy script follows
   the TOC.
3. Give it a `Disable` that undoes `Enable` where the client allows it. Where it can't (a
   `hooksecurefunc` can't be removed), omit `Disable` or make the hook check `Pearls.IsOn`; the
   window then shows `*` and Reload.
4. Options: `defaults` for its settings, read with `Pearls.Setting`, written with
   `Pearls.SetSetting`; `configure(panel, refreshers)` builds its panel from `GP.UI` widgets and
   adds each control's `refresh`; `help` for the Help button. Settings sync picks them up: give a
   string setting its `choices` and an integer one its `ranges`, or it won't travel. A list (a
   keep list) is a sync set: `SettingsSync.RegisterSet("<key>.<name>")` at file scope. Mind the
   budget: `test_sync_budget` fails if the known keys, each at its longest value, outgrow their 14 KB
   or the whole, every part full, its 31 KB, and `test_sync_registry` shows the registry's 200 (with
   #112: 155 keys and 7 of 10 sets, known keys about 10.5 KB; the 14 KB share is the real limit,
   about 55 more keys).
5. Slash commands of its own: `commands = { name = { help, run(arg) } }` (`/gpearls <name>`, listed
   by `/gpearls help`).
6. A test file `tests\test_<name>.lua` (the bags-full helper's four are the model), and a line in
   `CHANGELOG.md` under the next version.
7. Its design in a section of `docs/PEARLS.md` (each of its files, its settings, what is measured
   and what isn't), and one line in the Layout list above that links to it.

## Forever basics (shared with the siblings)

- One plain `GlassPearls.toc`, `## Interface: 16001` (**`11601` is a transposed-digit bug**).
  Never commit a literal version over `@project-version@`; the deploy script writes `dev` into its
  copy.
- One global namespace, `GlassPearls`; files start `GlassPearls = GlassPearls or {}` and alias it
  `local GP = GlassPearls`. A `_test` seam table exposes file-local internals to tests.
- **Extend Blizzard's UI; never replace it.** Only `hooksecurefunc`, `HookScript` and addon-owned
  frames. Never reassign a Blizzard global or method, never write a field onto a Blizzard frame.
- **Secret values:** test with `issecretvalue(v)` **before** any other use; never save one.
- **`RegisterEvent` throws on unknown names and returns `false` for refusals**: always
  `API.RegisterEvents`.
- `ReloadUI()` is protected. Options use `Settings.RegisterCanvasLayoutCategory`.
- SavedVariables persist as of 70009; read them at `ADDON_LOADED` / `PLAYER_LOGIN`, cope when
  they're absent, and **verify persistence only with a full client exit**.
- **IDs, never names**: never compare against or save an English display string (localized
  clients).

## References: read these before touching an unfamiliar API

- `C:\Projects\WoW\References\Docs\PORTING-TBC-TO-FOREVER.md`: measured, addon-agnostic field
  notes. Treat them as fact. New addon-agnostic findings go there, not into a copy here.
- `C:\Projects\WoW\References\Forever\api\`: the API dumps; use the highest build (the root
  CLAUDE.md's rule). This repo was made against 1.60.1.70532 and checked against 1.60.1.70959 (#132);
  `tests\kit.pin` names the build its tests run against. **Presence is not a contract.**
- `C:\Projects\WoW\References\Docs\EMBEDDED-LIBRARIES.md`, `LIBGLASS-MIGRATION.md`: library rules.
  `..\LibGlass\README.md` and `..\LibAccountSync\README.md`: the two libraries' contracts.
- `C:\Projects\WoW\wow-ui-source` (branch `forever`): the client's own FrameXML; line numbers match
  in-game error traces.
- `C:\Projects\WoW\References\Addons\`: third-party addons as **behaviour references only**. Check
  each one's licence before reading closely, and never copy code from one that isn't permissive.
  This repo is MIT.

## Toolchain and commands

Lua 5.1 at `C:\Program Files (x86)\Lua\5.1\` (`lua.exe`, `luac.exe`). No build step.

```powershell
pwsh tests\run.ps1                                                   # luac -p on the TOC files, then every tests\test_*.lua (needs ..\LibGlass and ..\LibAccountSync, or $env:LIBGLASS / $env:LIBACCOUNTSYNC)
pwsh tests\run.ps1 -KitDev                                           # the same against the ..\WowTestKit working copy, not the pin
& 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_boot.lua      # one test, from the repo root, once run.ps1 has fetched the kit
pwsh Tools\deploy.ps1                                                # copy the addon and its three libraries, at their .pkgmeta pins, into AddOns
pwsh Tools\deploy.ps1 -SiblingLibs                                   # the same with ..\LibGlass, ..\LibAccountSync, ..\LibCompass as they are (local library work)
```

- Default AddOns path: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`
  (`-AddOnsPath` to change).
- The deploy takes each library at its `.pkgmeta` pin (#175: `References\Tools\Use-LibAt.ps1 -Pin
  -KeepSet -PassThru`, clean cached copies, each commit printed); a `$env:LIB*` already set wins, and a
  pin that can't be resolved deploys nothing. `-SiblingLibs` deploys the sibling checkouts instead.
- In game: `/reload`. It loads a brand-new addon folder, new textures and a changed TOC (re-measured
  2026-11-16, the porting guide's §5); a full client exit only tests persistence. Errors: Bugsy's
  `!Bugsy.lua` after the `/reload` (the root CLAUDE.md).
- The tests load the sibling library checkouts as they are and warn when one is off its `.pkgmeta`
  pin; CI fetches the pins (`tests\fetch_external.sh`) and also checks the packaged zip's exact
  contents.
- The test scaffolding is WowTestKit (`C:\Projects\WoW\WowTestKit`; its README is the reference)
  at the commit and client build `tests\kit.pin` names. `tests\run.ps1` puts that commit in
  `%LOCALAPPDATA%\WowTestKit\<sha>` and hands off to the kit's runner; CI fetches it with
  `tests\fetch_kit.sh`. `tests\kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap
  copies: never edit them here. A kit need is an issue on the kit, worked around in
  `tests\wow_stubs.lua` with a `-- WowTestKit:` comment meanwhile.
- Shell heredocs in this environment can collapse `\\` to `\`: write files that contain Lua
  backslash escapes or Windows paths with the Write/Edit tools.

## Testing

WowTestKit's core, plus GlassChat's Battle.net stubs: `tests\wow_stubs.lua` loads the kit (its README)
and models what the pearls need (bags, items, the cursor, loot, merchants, auras, secure actions,
gossip, CVars, ...), and `tests\harness.lua` gives `loadAddon` (`opts.before`, `opts.pearls =
false`), `newChat` and `chatHas`. **What the stubs model and the knobs that drive them (`WoW.*`) are
listed in [tests/README.md](tests/README.md)**: check it before writing a stub. A stub is added only
for something in the pinned build's dump or Blizzard's source, and its comment says which. Kit.API 2
(#132): a widget method the build lacks reads nil, so a Blizzard mixin method the addon calls is
allowed with `Kit.allowMethods`, and a stub returns a secret it is handed without touching it
(`done()` fails on a swallowed secret touch). `tests\test_methods.lua` (and `_glass`) exercises the
addon, then `Kit.checkMethods` fails on any widget method the pinned build lacks on that type: a new
pearl's window or command goes in its exercise.

**The unit tests are the main proof until 2026-11-04** (owner): one test file per concern, every
new assertion mutation-tested (break the behaviour, confirm it goes red; list them in the PR).
Offline tests can't cover taint, real secrets or rendering; that's PearlsProbe (#5) and the
day-one checklist.

## Workflow and releasing

- Every change goes through a GitHub issue → branch off `main` → PR with `Closes #N`. Never
  commit to `main`. `luac -p` clean and tests green before committing; check the PR's
  `package-check` run after pushing.
- **Never merge a PR without the owner's approval** (owner, 2026-10-25). The one exception: a
  documentation-only PR where a review would add nothing, which may be merged and reported. A PR
  touching `.github/workflows/`, the TOC or any Lua is never that.
- **Plans** get an adversarial review before coding (the `codex-consult` skill). Verify its
  claims; push back on complexity.
- **Releasing** follows `C:\Projects\WoW\References\Docs\RELEASING.md`; `package-check.yml` and
  `tests/release_files.sh` are its templates (only the `REPO-SPECIFIC` steps are this repo's).
  - CurseForge project **1764704** builds a release from every tag through its webhook and
    `.pkgmeta`. No CurseForge key lives in the repo, and the packager never uploads from CI.
  - The tag's run publishes CI's own checked zip as a GitHub Release (with `release.json`) and
    uploads it to Wago Addons, project **`kGr9LxKy`** (https://addons.wago.io/addons/kGr9LxKy),
    with the `WAGO_API_TOKEN` repo secret (set 2026-10-25).
  - The TOC carries both IDs (`X-Curse-Project-ID`, `X-Wago-ID`); test_toc checks them.
  - The notes are the tag's `## vX.Y.Z` section of `CHANGELOG.md`, which always has one: the
    release-files step reads the newest heading on every run and fails without one.
  - `README.curseforge.md` (tracked since v1.5.0, never packaged: `.pkgmeta` `ignore`) is the CurseForge and
    Wago description, a presentation page linking to `README.md` for the full guide, pasted by hand.
  - **A release tag (`vX.Y.Z`, not an alpha or beta) updates both READMEs** in its prep PR (RELEASING.md §3,
    #71): `README.md` and `README.curseforge.md` describe what that release does and nothing it no longer
    does. The PR says whether `README.curseforge.md` changed, since the owner pastes it after the release.

## Conventions

- **Right-size for a single maintainer.** Each pearl stays small; the simplest thing that works,
  no speculative abstraction. A pearl that outgrows this addon becomes its own.
- **Measured beats reasoned.** If a claim about the client can be checked in game, check it.
- Match the surrounding code's idiom. Keep pure refactors in their own commit.
