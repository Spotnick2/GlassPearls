# The framework and shared modules

Each file's design, as it was built and reviewed: the contracts the tests check. Read a file's
section before changing that file, and update it in the same PR. The pearls are
[PEARLS.md](PEARLS.md); the index of both is the Layout of [CLAUDE.md](../CLAUDE.md).

## `Compat.lua`

- **`Compat.lua`**: `GlassPearls.API`, the only route to client APIs that moved or may be absent:
  `IsSecret`, `RegisterEvents` (reports failures), `NoteCombat` / `InCombat`, `Restricted` (#203: any
  `C_RestrictedActions` addon restriction type not Inactive, Activating included, and their names; an
  unreadable one recorded, not counted; a `HasRestrictions` function is blocked under one, out of combat
  too), `Fail(key, err)` (the
  **one** failure recorder, read by `/gpearls failures`), `AddOnVersion`, `ClientBuild`,
  `SafeFrame` (a template and whether it applied, read raw), `AutoHideScrollBar` (GlassChat's). No
  build constant or per-build warning (#148: the root rule, a new build is a diff). A subset of
  GlassMail's; lift more from there when a pearl needs it.

## `Theme.lua`

- **`Theme.lua`**: the look, its material fixed once at `ADDON_LOADED`. **WoW Forever by default**
  (`DialogBorderDarkTemplate`, Blizzard's fonts and widgets). **Glass UI's glass** with
  `## OptionalDeps: GlassUI`, when its suite speaks API 1 (Glass Pearls is a dynamic member of its
  roster, GlassUI#163) and "Use Glass UI appearance" is on: it builds the answered preset and
  reports `built`. The model is `..\Stakeout\Theme.lua`; the contract is `..\GlassUI\docs\SUITE.md`
  and `SUITE-LOOK.md`. **Otherwise the own look** (#119, the owner: "select theme between Forever and
  Pearl though if GlassUI is not there"; Codex three rounds): `GlassPearlsDB.look` = `forever` |
  `pearl` | nil (unanswered, reads as Forever; not in DEFAULTS, so an explicit "forever" is kept as
  chosen); Pearl = `NewGlass("pearl")` with our recipe (no suite body or accent, `Following()` false,
  not live), a build that fails recorded (`theme pearl`), said, Forever instead. Reports to Glass UI:
  `declined` = the label of what was built only when our switch is off; a failed suite build keeps its
  `reason`; any other unusable answer adds nothing; a local Pearl reports `built = nil` (Glass UI reads
  `built` as following). `Settings.SetLook` stamps `core.look` whenever the raw value changes (so the
  first "forever" travels); synced, registered after `core.glassui`. **Live tint and accent** (#117, Codex two rounds,
  GlassChat's `Suite.lua` the model): registered for EventRegistry `GlassUI.Suite.LookChanged`
  **before** the one `Look()` pull; each change (payload read-only: only its tint and accent strings
  copied) repaints every shell (backing, tint, wash; class shade with the PEW retry), every `Accent`
  title and each `OnLook` consumer (the mark wheel's highlight), at once and in combat (our own
  regions' colours only), then reports `live = true` and the effective `look`; a key the suite
  can't answer is ours, named (`glasspearls`, `font`: a title's first colour) and flagged `own`; a
  throwing suite call is recorded (`theme Body`...), a repaint that throws is recorded (`theme
  look`) and not reported. No `Look` or EventRegistry: built once, `live = false`. Helpers:
  `Window`, `Reading`, `Control`, `Accent` (`AccentRGB` for a texture's tint, `OnLook` to follow it),
  `NewGlass`; `Active`, `Following`, `Glass`.

## `UI.lua`

- **`UI.lua`**: the shared widgets (`Label`, `Header`, `Tooltip`, `Button`, `Check`, `Gear`,
  `Radios` (stacked, or `{ across = true }` on one row), `Number`, `Search`, `SetList`: a paged list of one sync set), Blizzard templates in both looks; a
  value control returns a `refresh`.

## `Pearls.lua`

- **`Pearls.lua`**: the registry. `Pearls.Register{ key, name, desc, default, category, section,
  Enable, Disable, defaults, configure, help, onReset, onSettingChanged, Start }` (`onSettingChanged` after any
  change of its settings, from any route, sync included: for a pearl that must rebuild; `Start` once at login for
  every pearl, on or off, after the enables: for a pearl that must finish a cleanup while off, #90); `IsOn`, `IsLive`, `NeedsReload`,
  `PendingReload`, `Set`, `List`, `Categories` (in `CATEGORIES` order), `InCategory`, `Search`,
  `Setting` / `SetSetting` / `ResetSettings` (a pearl's own settings in
  `GlassPearlsDB.settings[key]`), `StartAll` (at login). Only what differs from a default is saved.
  `Enable` / `Disable` / `configure` / `onReset` run under `pcall`: a pearl that throws is recorded
  and the others keep running.

## `AccountSync.lua`

- **`AccountSync.lua`**: `GlassPearls.AccountSync`, one LibAccountSync-1.0 snapshot instance on
  the wire tag `"GlassPearls"` (**permanent: never change it**). `AS.On(kind, fn)`,
  `AS.Send(kind, body)`, `IsEnabled` / `SetEnabled`, `Lines()` for `/gpearls sync`. Payloads are
  `"<kind>\n<body>"`; handlers validate the body and never run it. The store is
  `GlassPearlsSyncDB`, its own SavedVariable, because it holds the household key: never fold it
  into `GlassPearlsDB` or anything exported. Asks the library for the 32 KB ceiling
  (`maxPayload`). Its purpose here is keeping settings in sync across the owner's accounts.

## `SettingsSync.lua`

- **`SettingsSync.lua`**: that sync (#4), automatic. A pure core (`SS.Core`: `Compare`, `Encode`,
  `Decode` (strict, all or nothing), `Merge`, `Stamp`, `Clean`) over a registry and a store, and
  a live layer on GlassPearls. **Per-key last-writer-wins**: a local change stamps its key
  `{ t = GetServerTime(), o = this character's GUID, s = saved counter }`, ordered t, o, s
  everywhere. What travels: every pearl's on/off (`on.<key>`), each pearl's settings
  (`<key>.<name>`: booleans, integers with `ranges`, strings with `choices`), `core.glassui`, and
  sets (`RegisterSet`, `SetAdd`/`SetRemove`/`SetHas`/`SetMembers`/`SetClear`; `OnSetChanged(id, fn)` after a
  local or received change of a set, #41) with per-member
  stamps and **permanent tombstones**. Keys from a newer version are kept, merged and relayed,
  never applied, and adopted once known; a key a release removed is listed in `SS.RETIRED` (#194: today
  `bagsfull.greysFirst`), neither kept nor relayed, and `Clean` drops what was saved of it. Choices saved before a key synced (an upgrade) are
  **seeded** at start with a stamp at time 1, so they travel but lose to any real edit. Sends:
  change (2 s debounce), login (+5 s), a new or returning peer (60 s check), retries with backoff.
  Delivery is per peer through `onResult`: only "sent" ends the backoff; a pending handshake
  (`Send` returns 0) or a later "failed" retries once per attempt, and a failed peer is forgotten
  so its next appearance sends again; turning sharing back on sends at once. Replies only when
  holding something newer. Receiving applies
  through the same setters with stamping suppressed. A fixed byte budget per part (see the file's
  header; `test_sync_budget` fills every part). Up to `SETS_MAX` (10) sets share the `SET_MAX` (200)
  entries, and the registry holds up to `KNOWN_MAX` (200) keys (sets raised from 4, #15, and to 10
  with the keys from 128, #53; entries lowered from 300 after v0.1.0-alpha1, #29, to give the known
  keys room; keys to 200 with origins cut from 32 to 24 bytes, #112). `core.glassui` registers first,
  then each pearl's switch and its settings by name, so a full registry refuses the same pearl keys
  every time, each recorded (`settings sync <id>: not synced`). **Origins are at most 24 B** (a
  Forever player GUID is 20; the only producer is `UnitGUID("player")` or `"unknown"`): a deliberate
  break, a longer one rejects its payload and `Clean` drops a saved stamp, tombstone or unknown key
  carrying one (never truncate an origin). The format's decoder rejects more of any of them (alpha1
  more than 160 values or 8 sets; alpha2-8 more than 192 values), so change them only before a
  release or with a format change; with more than 160 keys registered, every account needs the same
  version. Two peers at the unknown-key cap reply to each other forever: #115. The store is `GlassPearlsDB.sync`; integers are
  written with `%.0f` (Lua 5.1's `%d` is 32-bit on Windows).

## `Core\ToolItems.lua`

- **`Core\ToolItems.lua`**: **generated** by `Tools\gen_tools.py` from the client's ItemSparse and
  TotemCategory tables (`References\Forever\db`, the `wago-tools` skill): every item the client
  marks as a tool (`TotemCategoryID > 0`: picks, knives, hammers, spanners, rods, shaman totems,
  the philosopher's stone). Never edit it; re-run the script on a new build.
- **The server's hotfixes** (#205): `gen_tools.py` and `gen_restock.py` read each table with the server's hotfixed
  rows on top (`Tools\wago_tables.py`, through `wago.py where <Table> --hotfix`), since those are what the live client
  plays with; the generated header names each table's push. Run `wago.py hotfixes <tables> --build <build>` first:
  a table never checked at the build stops the script (`--no-hotfix`: the build's own rows). The hotfixed ItemSparse also holds rows
  this client asked the server for, so a later cache can have fewer: **an item the regenerated diff drops is checked
  before it is accepted**, above all a tool. The other generators read the build's own rows.

## `Core\Bags.lua`

- **`Core\Bags.lua`**: bag facts for any pearl. `Slot`, `Snapshot`, `Fits(itemID, qty, snap)` →
  true / false / **nil when it can't be told** (GlassMail's measured room rules: a partial stack is
  room, a matching specialty bag takes its family, bags 0-4), `FreeGeneral`, `SetItems`,
  `ItemFacts`, `SellPriceLine(tooltipData)` / `TooltipPrice(bag, slot)` (the tooltip's sell price, a
  plain whole number above 0, else nil; #161), `Eligible(slot, opts)` and `Candidates(opts)`: what may be destroyed, on **known data
  only** (anything uncached, unread or secret makes a stack ineligible: a lock, a use, a refund state;
  only bags whose family reads plainly 0), cheapest first by the whole stack's value (a grey first on a tie;
  #194 removed greys first), `opts.onUncached(itemID)` told of an uncached stack; a slot without a quality
  (optional in ContainerItemInfo) takes the item info's, and is "not cached" while that can't be read (Codex on
  #195); `opts.uses` (#101) lets a
  white consumable or item with a use through under either scope (a plain white still needs `scope =
  "white"`), never a companion or mount (`NEVER_USES`) or an unread subclass. **Values** (#194): a single
  item's tooltip price, else the item info price; with `opts.auction`, the higher of that and
  `AuctionUnit(itemID, link)`, Glass House's API v1 (a variant link's own price, `LinkVariant`: its item string
  carries exactly one bonus ID, Glass House's rule, and `GetPrice` says `exact`; an ordinary link is exact too, so
  it never comes first, Codex on #195; else `GetMarket`, else `GetPrice` of the link or ID, each feature-detected, a whole number above 0 seen within `AUCTION_MAX_AGE` (7 days) and never ahead of
  `GetServerTime()`, all in one pcall), claimed only by a stack `C_Item.IsBound` reads plainly false (unreadable
  with a higher auction price: refused); a candidate's `source` is `"auction"` or `"vendor"`. `ItemFacts` also
  gives `bindType`. `Snapshot(true)` is **strict** for an automatic
  action: a bag whose family can't be read, or a stack whose lock can't (`Slot`'s `lockKnown`),
  offers no room. `Take(itemID, qty, snap)` is `Fits` that also reserves the room it found
  (partial stacks, then a matching specialty bag, then general), leaving `snap` as it was on
  false or nil (#36).

## `Core\Merchant.lua`

- **`Core\Merchant.lua`**: the merchant session for any pearl (#15, #14): `IsOpen`,
  `Session` (a counter per visit), `On(key, fn)` (registers `MERCHANT_SHOW` / `MERCHANT_CLOSED` /
  `PLAYER_ENTERING_WORLD` when the first pearl listens; a repeated close is told once; **a show while
  a visit is open, or a loading screen, first tells every listener `MERCHANT_CLOSED` for that
  visit**, audit #61), `Current(s)`, `After(delay, s, fn)` (only
  if visit `s` is still open), and one pearl's outcome for a visit that another waits for:
  `Report(key, s, outcome)` (the first counts; another or a closed visit's is ignored) and
  `Await(key, s, seconds, fn)` (told the report, or "skip" after `seconds`; nothing once closed).
  `Hold(key, s)` (#209): `key` will report for visit `s` however long that takes, so its waiters
  wait past their `seconds` until the report or the close; a wait that already ended "skip" stays
  ended, and a hold never carries to another visit (the junk seller holds while the game asks about
  a tradeable item, so restock doesn't give up on the visit).
  Deliberately small: what a pearl does at a merchant stays in it.

## `Core\AuraAlert.lua`

- **`Core\AuraAlert.lua`**: what the aura-alert pearls share (#21). `AA.Read(id)`: one player aura by
  ID inside one pcall, answering present (plain table and fields, with its source unit), absent (nil
  AND `C_Secrets.ShouldSpellAuraBeSecret(id)` plainly false) or unknown; when present also the stack count
  and the aura instance ID (#149), each plain whole number or nil, read in its own pcall. `AA.Sounds.New(failKey)`:
  the client's aura sounds (register out of combat and out of any addon restriction, else the missing IDs
  read "held" and `heldBy` names why, #203: `AddAuraSound` is `HasRestrictions`, blocked at a reload inside
  a dungeon on 71346; the pearls retry at `PLAYER_REGEN_ENABLED` and `ADDON_RESTRICTION_STATE_CHANGED`,
  payload unread; remove some or all; refusals recorded; `Label(id)` for the reports).
  `AA.Source(unit)`: a plain, non-empty name or nil. `AA.Entry.New(ids)`: one alert's evidence,
  per ID an aura answer and an overlay answer kept apart; an ID is present (aura present or overlay
  shown), gone, or unknown; the entry shows while any ID is present and clears once every ID that
  made it show is gone; an unknown read keeps a known expiration (the countdown runs on); expiry is
  evidence, never a forced clear. Fixate uses its read and sounds.

## `Core\Notice.lua`

- **`Core\Notice.lua`**: the centre text any pearl shows (`Notice.Show(text)`): our own,
  click-through, `CENTER` +200 under the fixate alert, held 6 s then faded, replaced by a new one;
  never Blizzard's raid warning, whose `AddMessage` runs `UpdateCenterScreenAnchors` and moves the
  private-aura anchor.

## `Core\BagMarks.lua`

- **`Core\BagMarks.lua`**: marks on Blizzard's bag buttons for any pearl (#38, #41). `Add(id, { anchor, x, y,
  size, atlas, color, active(), prepare(), shows(bag, slot, ctx) })`, `Hook()` (once: a `hooksecurefunc` on each
  `ContainerFrameContainer.ContainerFrames` frame's and `ContainerFrameCombinedBags`'s `UpdateItems`),
  `Refresh(id)` (our own pass over the open bags; inactive hides that kind), `Marks(id)`. Our own child frame
  per button and kind in a weak table (nothing written on Blizzard's buttons; bag and slot read every time,
  they're pooled); none created in combat, decorated after it by the core's own `PLAYER_REGEN_ENABLED`.

## `Core\EquipSets.lua`

- **`Core\EquipSets.lua`**: which equipment sets hold **one copy** (#142), by location, never by item ID (a
  list of set item IDs can't prove a copy is outside every set). `ForLocation(loc)` / `ForGUID(guid)` (through
  `C_Item.GetItemLocation`) answer a display string of names, `false` (plainly in none) or `nil` (unknown). A
  bag slot: the client's `C_Container.GetContainerItemEquipmentSetInfo` (`inSet`, `setList` shown as given; no
  Blizzard caller). Worn (`ForWornSlot`): each set's `GetItemLocations`, `Decode` (Blizzard's
  `EquipmentManager_GetLocationData` packing with the `ITEM_INVENTORY_LOCATION_*` constants: the slot, `false`
  for a bag, the bank or the special values -1 / 0 / 1, `nil` unreadable); a match names the set at once, "in
  none" only after every value of every set read. `|` escaped in both. Unmeasured.

## `Core\Compass.lua`

- **`Core\Compass.lua`**: the compass ring any pearl points with (#93's, shared in #139), **drawn by
  LibCompass-1.0** (#172, `tag: r2`; requires MINOR 2+ for the lens label and per-target arrival: older or
  absent, no ring, recorded once as `compass library`). The library draws (lens with an icon or a label, rim,
  arrow and arc at `bearing - facing`, "n yd" capsule, tooltip on mouse motion only, Alt-drag clamped to the
  screen) and evaluates each frame while shown; this file is the **owners' adapter over one instance** (made
  on the first `Want`; `near = false`, `home = { -110, -160 }`, the library's place for GlassPearls beside
  NodeRadar's ring). **Owners**: `Register(owner, { priority, Point(continent, north, west), Icon, Label,
  Tooltip, Hidden, near?, Arrive? })`; one target table per owner (`arrive` = `near` or false, `position` =
  `Point` at HereBeDragons' world position, no `instance`: HBD's north and west are UnitPosition's, only the
  instance ID may differ). `Want` shows the highest-priority owner's target, **even while that owner keeps
  it hidden** (`Hidden` is the library's `policy`: exactly false shows); `Drop` decides from the winner before
  removal and hands the ring over only if it was showing or arriving (`onArrive` -> the owner's `Arrive`),
  else it stays hidden until a `Want`; `Changed` is applied at the owner's next `Want` as a **fresh target
  table** (the library refreshes an owned tooltip only for a new table). The tint follows `Theme.Active()`
  (bronze or pearl, `SetStyle` at a `Want` when it changed). The saved spot is the library's `position`
  store over `GlassPearlsCharDB.booksCompass` (the key kept from #93). `Position()`, `Angle`, `Facing` stay
  ours (the route list; `Media\CompassArrow.tga` its row arrow); the library reports failures to
  `API.Fail("compass <kind>")`. Books' owner is registered in `Pearls\Books.lua` (quiet or combat hides it; its target's
  nearest spot; arrival within `NEAR`; `Changed` when its target changes).

## `Options.lua`

- **`Options.lua`**: **our own options window**, on Leatrix Plus's layout (the owner's choice;
  `References\Addons\Miscellaneous\LeatrixPlus`, All Rights Reserved: the layout is the model,
  nothing is copied). Left: the name, the version, Home, each category that has pearls, Settings.
  Right: two columns of sections, a checkbox per pearl, a gear opening its Configuration Panel in
  the same window (Reset, Help, Back to Main Menu), `*` after a pearl without `Disable`, Reload
  while a change waits, a search box. Built on first open, re-read on every show; Esc through
  `table.insert(UISpecialFrames, ...)` (never reassign it). Reload calls `ReloadUI()` from its own
  click (unmeasured: if `ADDON_ACTION_FORBIDDEN` names it, "Type /reload" replaces the button).
  **A Configuration Panel scrolls only when taller than its space** (#107): `page.content` (what
  `configure` gets, and what tests read) sits in a holder, the child of a clipping
  `UIPanelScrollFrameTemplate` that starts `PANEL_INSET` (8) above and left of it (for a checkbox
  placed 4 left of its header) and ends `PANEL_BAR` (22) from the right and `PANEL_BOTTOM` (70) above
  Reset and Help; `FitPanel` sizes the holder to the lowest shown part (nested frames included,
  never shorter than the view, left alone while the layout reads nil), as the last refresher and a
  frame later; the bar shows only with a range. Lay a panel out to fit (about 310 tall, two columns
  of about 300 and 210 wide): the scroll is the safety net (a rogue's nine reagents, a font).
  Plus a small Esc > Options > AddOns page with an "Open Glass Pearls" button. **The look (#119):**
  Settings > Appearance has radios WoW Forever / Pearl (greyed out, labels too, with "Set in Glass UI" while
  the "Use Glass UI appearance" box is ticked, at once when it changes);
  `LookPending` is the Glass UI switch changed since load, or, while not following, the own look (nil
  read as Forever) differing from the one at load. **The look question** (`GlassPearlsLookPrompt`): asked
  while no look is chosen and Glass UI isn't driving it (existing installs once too), 10 s after the
  session's first initial-login PEW, deferred past combat, once a session; one state: a button rechecks,
  saves through `SetLook` and closes; Pearl prints "type /reload to apply" (`ReloadUI` is protected, never
  called); closed unanswered asks again next login. Any chosen look (sync, Settings) closes it or cancels a
  deferred one through `Options.Refresh`.

## `Minimap.lua`

- **`Minimap.lua`**: the glass pearl on the minimap (#121; `Media\Pearl.tga`, also the TOC's
  `## IconTexture`). **Hand-made, no library**: LibDBIcon needs LibDataBroker-1.1, which has no published
  licence (GlassMiniMapBar's LICENSE says so too), and its copy at hand drew wrong on Forever (Codex, three
  rounds). AltStable's recipe (`SheetUI.lua`, the same owner's, MIT): `GlassPearlsMinimapButton`, a plain
  Button child of `Minimap` (named and with `btn.icon` = the pearl: a collector such as the owner's
  GlassMiniMapBar scans Minimap's named children and reads that field), 31 px, the tracking border; on the
  ellipse of the minimap's half width and height + 10 (99 while it reads 0) at the saved angle (default
  200), following `Minimap:HookScript("OnSizeChanged")` (a refusal recorded, `minimap size`); `Place` does
  nothing once a collector reparents it. Left-drag around the ring; **one `stopDrag` from `OnDragStop` and
  `OnHide`**, and the drag's update stops before writing when the parent isn't `Minimap` (a collector
  grabbing it mid-drag). Left-click toggles the options, right-click opens Settings. `GlassPearlsDB.minimap
  = { hide, angle }`, per account, never synced, each field checked at login (`M.Clean`); the setter saves
  `hide` itself. Settings > "Show the minimap button", `/gpearls minimap`. Made at `PLAYER_LOGIN`.

## `GlassPearls.lua`

- **`GlassPearls.lua`**: bootstrap (saved settings, the look at `ADDON_LOADED`; no build warning,
  #148), `GP.Settings`, and `/gpearls` (`/glasspearls`): no argument toggles the window. A pearl's
  key with `on`/`off` switches it; a pearl command of the same name as its key takes every other
  argument (`/gpearls fixate`, `/gpearls fixate test`). Loads last.
