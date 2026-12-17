# Glass Pearls: plan

## M0: scaffold (done, 2026-10-25)

Repo, TOC, `.pkgmeta` with LibGlass r11 and LibAccountSync r5 pinned, CI (tests at the pins,
packager dry run, exact zip contents, GitHub Release and Wago upload on a tag), deploy script, the
pearl registry, `/gpearls`, the own-account link. Release setup in #1/#2 (CurseForge 1764704,
Wago `kGr9LxKy`).

## M1: the bags-full helper and the foundations it needs (v0.1.0)

Reviewed adversarially with Codex before coding (7 rounds, consensus on 2026-10-25). Built blind:
the client is unavailable until 2026-11-04, so every client claim is checked against the 70532 API
dump and `wow-ui-source`, covered by unit tests, and listed below for day one. **No v0.1.0 tag
until PearlsProbe's steps 1-3 pass** and the code is adjusted to what they show.

| Issue | What | State |
|---|---|---|
| #3 | The options window (Leatrix Plus's layout) and the look: WoW Forever by default, Glass UI's when present | done |
| #4 | Settings follow you across your accounts (automatic, per-key last-writer-wins) | done |
| #5 | PearlsProbe: what the client must confirm on day one | next (built after #6, owner 2026-10-25) |
| #6 | Bags full helper (pearl `bagsfull`) | built; its action waits for the probe |
| #10 | Map landmarks (pearl `landmarks`): entrances, boats, zeppelins, the tram, flight points, zone levels | built; its positions and icons wait for day one |
| #12 | Low spell ranks (pearl `spellranks`): the bar scan, the cast warning, Update all | built; the update path waits for day one |
| #15 | Sell junk & repair (pearl `junk`), guild funds first | built; selling and guild repair wait for day one |
| #17 | Fixate alert (pearl `fixate`), any client language | built; both paths wait for day one |
| #19 | Uncrushable (pearl `uncrushable`): the character panel line and `/gpearls uncrushable` | built; the numbers and placement wait for day one |
| #21 | Buff alerts (pearl `buffs`): Clearcasting, Innervate, Power Infusion, the Blessings, with time left | built; the overlay and combat paths wait for day one |
| #22 | Paladin tank reminders (pearl `paladintank`): Righteous Fury off or ending (Salvation retired, #98) | built; the IDs and the Cooldown Manager wait for day one |
| #27 | Training reminder (pearl `training`): a level-up toast, next ranks in spell tooltips, talent points, the other spec | built; the trainer match, the tooltip and dual spec wait for day one |
| #14 | Restock (pearl `restock`): food, water, ammunition and class reagents at a merchant, after the junk seller | built; the purchase API, the events and the refusal names wait for day one |
| #34 | Raid mark wheel (pearl `markwheel`): the eight marks at the cursor, from a key; pings stay the client's own (its unit-menu entry removed, #82) | built; the secure click and the art wait for day one |
| #47 | Auto gossip (pearl `autogossip`): lone options by a setting, and the options you keep choosing; gossip only | built; the icons, the event order, the button hook and the picks wait for day one |
| #36 | Faster loot (pearl `fastloot`): every slot that safely fits, as the loot window opens; the coins-only text | built; the race with the client's auto loot, the events and the loot methods wait for day one |
| #42 | Low-rank buffs (pearl `lowbuffs`): a single-target buff on you at a lower rank than its caster could cast; the opt-in whisper to people you know | built; the source units, the downrank rule and the whisper wait for day one |
| #43 | Instance gear reminders (pearl `instancegear`): the Argent Dawn trinket in Scholomance and Stratholme | built; the instance and standing reads, the bank count and the event order wait for day one |
| #38 | Hunter pet care (pearl `petcare`): the feeding reminder and Feed button, what the pet eats, the missing, dead or Passive checks | built; the Feed button, the bag marks, the Passive read and the level band wait for day one |
| #37 | Social automation (pearl `social`, off by default): summons, resurrections, invites from people you know, declining duels | built; each call from addon code and whether each popup closes itself wait for day one |
| #40 | Easy delete (pearl `easydelete`, off by default): DELETE filled in for good items up to a chosen quality | built; the fill from addon code and taint wait for day one |
| #44 | Quest loot sparkle (pearl `sparkle`, off by default): the outline mode kept off so quest loot sparkles | built; the CVars, their effect and the restore wait for day one |
| #86 | Untrained gear (pearl `untrained`): gear red only for a skill your class and race can still learn, in yellow with a note | built; the tooltip's red slot-line side and its data colour wait for day one |
| #110 | Gathering tracking (pearl `gathertrack`): Find Herbs and Find Minerals back on at login and after a death, never fighting a player's off | built; the IDs, both on together, the GCD, stealth and mounted, and the death and login paths wait for a check in game |
| #104 | World buff announcer (pearl `worldbuffs`): "may drop in about N s" when a turn-in NPC speaks, "is on you" when it lands; Might of Stormwind on landing only | built; the GUIDs, delays, spell IDs and Might of Stormwind's speaker wait for a check in game |
| #79 | Quest loot sparkle's stars (experimental option `stars`): NodeRadar's twinkling stars on the soft-interact quest object | built; the stars measured 2026-11-06 (with NodeRadar's values); the quest test waits |
| #90 | The stars' three interact CVars claimed like NodeRadar's marker (two are secure: temps never reached them) | built; the claim at the defaults, the put-back and a full exit wait for a check in game |
| #45 | Trade summary (pearl `trades`, off by default): the money and items of each completed trade, in chat and a local log | built; the completion message and the event order wait for day one |
| #200 | Mute noisy sounds (pearl `mute`, off by default): the wolves' sounds and the crafting sounds muted while a mailbox, merchant or auction house is open (or always) | built; the files and the mute's behaviour measured (MuteProbe); the window events and a mute across a logout wait for a check in game |
| #177 | Bags for trades (pearl `tradebags`): the bags open with a trade you start (by option one you receive) and close with it | built; who started the trade, the partner's GUID and taint from opening the bags wait for a check in game |
| #39 | Train all (pearl `trainall`, off by default): a Train all button at the class trainer | built; `BuyTrainerService` from addon code and the trainer tooltip's identity wait for day one |
| #41 | Junk spotlight (pearl `junkspot`, off by default): what the junk seller may sell, marked in the bags and tooltips | built; the marks beside pet care's and the tooltip owner wait for day one |
| #64 | Easy fishing (pearl `fishing`): one key casts and reels in; the Interact Key (claimed with the sparkle's stars, #198), focused sounds and hidden NPC names while fishing (temp CVars) | built; the channel ID, the key's edges, the bobber's reach, the claims and the temp CVars wait for day one |
| #72 | Library books (pearl `books`): the books you still need on the world map and minimap, and a note when you come near one | built; the bank count, the pins and the hand spots wait for day one |
| #93 | Library books' compass (setting `compass`): NodeRadar's compass toward the toast's book until reached, 150 yd away or no longer needed | built; the arrow's direction, the art and the drag wait for a check in game |
| #77 | Invite from whispers (pearl `whisperinvite`, off by default): "inv" or "invite" from a Battle.net friend, friend or guild member (Recent Allies by option) sends a group invite | built; the invite calls, the Battle.net game account fields and the queue reads wait for day one |
| #165 | Group finder locations (pearl `lfglocation`): where a listing's people are, under the group finder's tooltip | built; zones measured (#167: the leader's only); the other members by /who as a setting (#168, measured by LFGWhoProbe); the placement and the /who lookups wait for a check in game |
| #61 | Audit: the pearls that sell, buy, pick or destroy (Junk, Restock, AutoGossip, the bags-full delete) | done offline ([docs/AUDIT.md](AUDIT.md): 15 findings fixed, each with a witness test); its day-one lines are below, marked "audit #61" |
| GlassUI#163 | Glass UI lists Glass Pearls as a dynamic member | Glass UI's session |

## Waiting for the client (day one: 2026-11-04)

Each line is a claim the code relies on that only the live client can settle.

**The scaffold and the window (#3)**
- [ ] Loads clean (`/reload`, Bugsy shows nothing from `AddOns/GlassPearls/`, `/gpearls failures` says none).
- [ ] `/gpearls` opens the window; Esc closes it; it drags; it opens in combat.
- [ ] The Forever look: `DialogBorderDarkTemplate` renders as Blizzard's dark dialog (screenshot).
- [ ] The search box (`SearchBoxTemplate`) shows "Search options" and its clear button.
- [ ] The gear texture (`Interface\WorldMap\GEAR_64GREY`) shows beside a pearl with options.
- [ ] **Reload: `ReloadUI()` from the button's own click reloads, or raises
      `ADDON_ACTION_FORBIDDEN`** (the porting guide calls it protected; Leatrix Plus's Forever build
      calls it from a click). If refused, the button gives way to "Type /reload" (built, tested).
- [ ] With Glass UI (after GlassUI#163): glass windows, `/glassui suite` lists Glass Pearls as
      following; unticking "Use Glass UI appearance" + reload gives the Forever look, listed as declined.
- [ ] The Esc > Options > AddOns page shows on its first visit and its button opens the window.
- [ ] `GlassPearlsDB`, `GlassPearlsCharDB`, `GlassPearlsSyncDB` are written after a full client exit.
- [x] The client build is still 1.60.1.70532; if not, a new dump (`forever-api-dump` skill). It wasn't:
      70959, dumped and diffed; the one change that touched us, `PARTY_INVITE_REQUEST`, fixed (#133) and the
      build bumped (#132).

**Settings sync (#4)** (needs two of your accounts online on the same Battle.net account)
- [ ] `/gpearls sync` on both: the link sees the other account ("Battle.net: usable", a trusted peer).
- [ ] Switch a pearl or change a setting on one: it changes on the other within a few seconds,
      and `/gpearls sync` there says "last received … from <name>, 1 applied".
- [ ] Log the second account in after a change made while it was away: it catches up at login.
- [ ] Change different settings on both while one is offline, bring it back: both keep both changes.
- [ ] Sharing off on one (Settings): nothing is sent or applied either way.
- [ ] A near-full snapshot (a long keep list, #6) sends without a hitch (hashing ~130 ms, LibAccountSync README).

**The bags-full helper (#6)** (fill your bags with a few grey and white items first)
- [ ] **`DeleteCursorItem` from the window's button deletes the grey item** (one click), or
      `ADDON_ACTION_FORBIDDEN` names it: then "by hand" mode must show and the item stay in the bag.
      The reference addons call it from their own clicks; probe step 1 measures it first.
- [ ] **The loot follows** (`LootSlot` after `BAG_UPDATE_DELAYED`): the ring lands in the freed slot.
      If refused, the loot window stays and the player clicks the row (change it to "highlight the row").
- [ ] `ADDON_ACTION_FORBIDDEN` for `DeleteCursorItem`: does it fire inside the call (the refusal is read
      right after it) or a frame later (then the cursor still holding the item is what catches it;
      audit #61)?
- [ ] The full-bags error names (`GetGameMessageInfo`) for a corpse, a herb or ore node, a quest
      object and a quest reward; add them to `BF.FULL_ERRORS` (only `ERR_INV_FULL` is in so far).
- [ ] Loot that fits on a partial stack or in a herb / mining bag: no prompt.
- [ ] A white item: the first click says "Click again to destroy", the second destroys.
- [ ] The window sits right of the loot window; dragged, it stays where it was put after a /reload.
- [ ] "Loot window at cursor" (`lootUnderMouse`, #129): open loot near each screen edge and take a
      screenshot each time. Near the right edge the helper sits on the loot window's left; nowhere
      does it cover the loot rows. Also at a non-default UI scale.
- [ ] With Glass House (#194): a grey that sells well at auction is valued at its auction price, marked
      "(AH)", and ordered by it; a bind-on-pickup loot row keeps its vendor price; scanning the auction
      house with the helper open redraws it.
- [ ] Tooltips on both cards (Blizzard's bag and loot tooltips).
- [ ] The X: the item isn't offered again, on another character, and after a sync on another account.
- [ ] Auto-loot on: the helper still shows for the rows that didn't fit.
- [ ] Combat: it hides and comes back after.

**Map landmarks (#10)** (`Tools\landmarks\report.txt` lists each position's source and confidence)
- [ ] HereBeDragons-Pins loads from our copy (no Lua error; `/gpearls failures` names no `pearl landmarks`).
- [ ] **The icons sit where they belong** on the zone and the continent maps, and the minimap: walk
      or fly past a few "hand" entrances first (Blackrock Mountain, Dire Maul, Onyxia's Lair, the
      new Forever dungeons, Hyjal Summit and The Barrow Deeps' two doors, #210) and a few "client" ones; correct `entrances.csv` and
      regenerate. A swapped axis would put everything mirrored across the zone: check one first.
- [ ] Docks: Menethil, Auberdine's three piers, Ratchet, Booty Bay, the zeppelin towers, the
      Deeprun Tram ends, Stormwind Harbor, Tanaris and the Riverglades.
- [ ] The icons: which of the atlases (`Dungeon`, `Raid`, `TransportShip`, `TransportZeppelin`,
      `TransportTram`, `TaxiNode_Neutral`) the client has, and how the file fallback looks (screenshot).
- [ ] Tooltips: names (localized from `GetLFGDungeonInfo` when it gives them), level colours like
      Blizzard's zone label, "(Horde only)" on the other faction's zeppelins, the destinations.
- [ ] Clicks pass through to the map (zoom out with a right-click on an icon still works);
      NodeRadar's waypoints untouched.
- [ ] **Flight points away from a flight master:** does `C_TaxiMap.GetTaxiNodesForMap` answer
      in the open world? Where `ShouldMapShowTaxiNodes` is true, Blizzard's own pins must show and
      ours not (no doubles). Undiscovered ones greyed; `TAXI_NODE_STATUS_CHANGED` after learning one.
- [ ] **The zone level line:** hover a zone on the Kalimdor and Eastern Kingdoms maps: its range
      just under Blizzard's name (or its description line), only when Blizzard shows none
      (`C_Map.GetMapLevels`). Check where the
      area label provider's `Label` really is (`WorldMapFrame.dataProviders`).
- [ ] Switching it off in the window removes every pin at once; on again brings them back.

**Low spell ranks (#12)** (a shaman or any class with ranked spells; a second spec for the swap)
- [ ] **Does learning a rank update the active bars by itself?** And does it leave the other
      spec's bars on the old rank (the owner's case)? Learn a rank, look at both specs' bars.
- [ ] **Update all**: `PlaceAction` from our button's click places the rank, without
      `ADDON_ACTION_FORBIDDEN` (`/gpearls failures`), and the old rank lands on the cursor and is
      cleared. If refused, the popup's "by hand" line must show and nothing change.
- [ ] `C_Spell.PickupSpell(rank1)` picks up exactly rank 1 (not upgraded by the client).
- [ ] `GetActionInfo` gives each rank's own ID; `IsSpellKnown` is true for a lower rank once a
      higher one is learned; `GetOverrideSpell` on a talent-modified spell.
- [ ] The pages: the stance and form bars (warrior, druid) are scanned and labelled; nothing on a
      vehicle or possess bar is ever listed; the slot ceiling (180) holds.
- [ ] `GetMacroSpell` for a `#showtooltip` macro: the macro row appears.
- [ ] The cast warning: `UNIT_SPELLCAST_SUCCEEDED`'s spell ID in combat (plain or secret); casts
      from a key, a macro, an item, a proc, a triggered or channelled spell. Any that fire on
      their own go on a suppression list.
- [ ] The spec swap: `ACTIVE_TALENT_GROUP_CHANGED` and the bars' reload timing (is the second
      pass at 6 s enough?).
- [ ] A class trainer holds the check until its window closes; a profession trainer doesn't.
- [ ] The popup in both looks (screenshot); Keep survives a sync to the other account.

**Sell junk & repair (#15)** (bags with greys, a listed white, a refundable purchase; a guild with repair rights)
- [ ] **Selling from a timer at a merchant**: `C_Container.UseContainerItem` from our `MERCHANT_SHOW`
      timer sells, no `ADDON_ACTION_FORBIDDEN` (`/gpearls failures`). One sale at a time: fast
      enough? Does the slot read empty by `BAG_UPDATE_DELAYED` (the confirmation), and within 1 s?
- [ ] The refusal names: a merchant that doesn't buy (`ERR_VENDOR_DOESNT_BUY`?) and the gold cap
      (`ERR_TOO_MUCH_GOLD`?), through `GetGameMessageInfo`.
- [ ] Not sold: unbound grey gear, a grey with a use, a refundable purchase (`C_Item.CanBeRefunded`),
      a quest item, the Hearthstone. Items that report a price and can't be sold: add them to
      `J.UNSELLABLE`.
- [ ] Buyback-safe with 10 already on the page: two sold, the cheapest; all recoverable after.
- [ ] Blizzard's own Sell All Junk button is on the merchant window (Mainline frame) and ours
      doesn't fight it.
- [ ] **Guild repair**: with the allowance covering it ("Repaired with guild funds."); with it short
      (does `RepairAllItems(true)` take the rest from you, or repair nothing?); what
      `GetGuildBankWithdrawMoney` / `GetGuildBankMoney` read before the bank is opened.
- [ ] `UPDATE_INVENTORY_DURABILITY` after a repair, and the cost read again (the settle rule).
- [ ] Shift held as the merchant opens skips both; the money lines match what the money did.
- [ ] **`MERCHANT_CLOSED` when the client never says so** (audit #61: the session now closes itself on
      a `MERCHANT_SHOW` with no close before it and at a loading screen; measure what the client
      sends): click a second vendor with the first window open; hearth or take a portal with it open.
      A close the client never sends at all would leave a run believing the vendor is still there.
- [ ] `UPDATE_INVENTORY_DURABILITY` from a hit with the merchant window open: the cost rises and the
      repair stays unsettled, "couldn't be confirmed" (audit #61).
- [ ] The buyback page's newest entry is the highest index: `GetBuybackItemLink(GetNumBuybackItems())`
      is the sale just made (audit #61: the growth evidence).

**Fixate alert (#17)** (somewhere a mob fixates: find one; `/gpearls fixate` before and after)
- [ ] **`AddAuraSound` from addon code**: `/gpearls fixate` says "the client plays it" for the four
      spells (an ID back), and the raid-warning sound (file 567397) **plays in combat** when a
      fixate lands. Refused: the status says so and the alert plays Glass Pearls' own sound.
- [ ] `ShouldSpellAuraBeSecret` for the four, in and out of combat (`/gpearls fixate` shows it);
      `GetPlayerAuraBySpellID` in combat: present, or unknown?
- [ ] For each fixate met: the aura's actual ID on the player (add any other to `F.SPELLS`), its
      caster (`GetAuraCasterGUID` when readable), and the mob's threat and target values
      alongside (to judge a targeting fallback later).
- [ ] On a non-English client (or with the game's language switched): the alert's headline is the
      local spell name.
- [ ] The alert in both looks (screenshot); `/gpearls fixate test` drags and remembers.

**Uncrushable (#19)** (a warrior or paladin with a shield; ideally a known uncrushable set)
- [ ] `UnitDefenseSkill`, `GetDodgeChance`, `GetParryChance`, `GetBlockChance` match the
      character sheet; the line's total matches a hand calculation (miss + dodge + parry + block
      against a +3 boss); a known uncrushable tank reads Uncrushable.
- [ ] Are stats secret in combat (`C_Secrets.ShouldUnitStatsBeSecret`)? The line says "stats
      unavailable in combat" then, never a number.
- [ ] The line in the stats pane's footer (screenshot, both looks): readable, not over the
      scroll bar, hidden on the pet pane; its tooltip.
- [ ] What `C_SpecializationInfo.GetSpecialization()` / `GetSpecializationRoleEnum` return (for a
      tank-spec option later).

**Buff alerts (#21)** (a druid, mage or shaman for Clearcasting; a friend to Innervate, Power Infusion and Bless you)
- [ ] `/gpearls buffs` per ID: the aura's secrecy in and out of combat, whether
      `IsSpellOverlayed` answers, and the client's sound registered or refused.
- [ ] **Blizzard's proc overlay**: does `SPELL_ACTIVATION_OVERLAY_SHOW` / `_HIDE` fire for
      Clearcasting (and the others), with a plain spell ID, and is it the aura's ID? Its timing
      against the proc being consumed.
- [ ] A buff from another player: "from <name>"; self-cast: none. The times: exact when read,
      `~` when overlay-only, matching the buff.
- [ ] Which ID an item or set proc gives (Wit's End, the T2 / Scarlet Enclave sets).
- [ ] `AddAuraSound` for a helpful aura plays (in combat too).
- [ ] The buff row and the fixate alert together on screen (screenshot), both looks.
- [ ] **Blizzard's Cooldown Manager** (Edit Mode): what it tracks of these for your class, and
      whether it makes some entries redundant (the owner hasn't used it before: adjust as we go).

**Paladin tank reminders (#22)** (a paladin with a shield)
- [ ] The IDs a paladin really has: Righteous Fury 25780 or the rune 407627 (`/gpearls paladintank`
      shows the last reads).
- [x] Salvation: gone from the client since 70862 (1038 and 25895 left SpellName and the Cooldown
      Manager's paladin set), so its reminder is retired (#98).
- [ ] No Salvation at the trainer or in the spellbook; if another paladin buff now reduces threat,
      #98 becomes a rework.
- [ ] Out of combat: "is off" when Fury is off, gone when it's on; "ends in" under a minute (does
      Fury have a duration here?).
- [ ] Hidden in combat, back after; after a death it waits for a proven read.
- [ ] **The Cooldown Manager** (Edit Mode): Righteous Fury tracked, an On Aura Removed alert for
      Fury that fires in combat. Adjust the pearl's pointer to what it really offers.
- [ ] Placement with the other alerts (screenshot), both looks.

**Training reminder (#27)** (any class, a few levels from the next trainer spells)
- [ ] Level up: the toast's new and waiting spells match the class trainer's list; learning one at
      the trainer takes it off the open toast.
- [ ] Spell tooltips in the spellbook (and on the action bars): the next ranks and their levels.
- [ ] Talent points: the count is right (`C_Traits` tree currency), also at levels 5-9 with the
      Legacy talent Talented (1225474: talent points from level 5 instead of 10; learned at the
      class trainer or in the talent tree, owner 2026-10-29): a level-up toast at 5-9 shows them.
- [ ] Dual spec (Forever has it, owner 2026-10-29; the measurement at 70245 found one spec
      group): the other spec's waiting talent ranks, as last seen, and are ranks
      learned in one spec known in the other?
- [x] Righteous Fury's trainer level: 10 in both the trainer list and the client's SpellLevels since
      70862 (16 at 70532; #97).
- [ ] The refreshed lists (#97): a class trainer visit on a druid or a paladin shows what the toast
      and Train all count (the new spells, the 70888 levels and costs).
- [ ] Placement (screenshot), both looks.

**Restock (#14)** (a mage and a hunter, a food and drink vendor, a reagent vendor, a bowyer)
- [ ] Below the level cap (#84): `GetMaxPlayerLevel()` reads 60; a visit with food to buy opens the Ask
      window; at 60 it buys on its own.
- [ ] `BuyMerchantItem(index, n)`: is `n` in items (Blizzard's "buy multiple" says so)? A pack item
      (vials, 5 per pack) bought 10 at a time? A request above `GetMerchantItemMaxStack`?
- [ ] After a purchase: `BAG_UPDATE_DELAYED` arrives, and the count is complete by then (within 2 s).
- [ ] The refusal names through `GetGameMessageInfo`: not enough money, bags full, sold out (a
      limited-stock item), and whether `ERR_ITEM_MAX_COUNT` exists.
- [ ] Forever loads Mainline's merchant frame (`C_MerchantFrame.GetItemInfo`); `MERCHANT_HIGH_PRICE_COST`.
- [ ] Ammo: equipped arrows stay in the quiver (the ammo slot points at them), so the bag count covers it.
- [ ] The junk seller then restock in one visit: the order, the money line of each.
- [ ] Value order in game (water, bread); the Manna Biscuit counting as both; the defaults and limits feel right.
- [ ] Buffy installed: its reagents left to it while its restock is on, bought when off.
- [ ] Ask first: the window beside the merchant (screenshot), both looks.
- [ ] **One pack first** (audit #61): the first automatic purchase at a vendor a single pack, the money
      and the count read before and after (the count is in items, multiples of the pack); then the
      usual targets.
- [ ] Does `GetCursorInfo` ever return a secret, or throw? (Audit #61: either stops a run as "cursor".)
- [ ] The Ask window with a rogue's ten lines (nine reagents and food): all shown, the total right.

**Raid mark wheel (#34)** (solo, then a party, then a raid as a member and as an assistant)
- [ ] The key (Key Bindings > Glass Pearls) opens the wheel over a mob in the world, a player, yourself
      and a party frame; with nameplates on and with them off (off: a mob not targeted is refused,
      "target it or show its nameplate").
- [ ] Are an NPC's GUIDs secret out of combat? (Decides whether the GUID check helps for mobs; the
      epoch covers them either way.)
- [ ] A click on a mark marks the unit (Blizzard's `raidtarget` action), the same mark again removes
      it, the centre clears it, outside or Esc closes. No `ADDON_ACTION_FORBIDDEN`. Exactly one
      action per click, with `ActionButtonUseKeyDown` on and off.
- [x] The menu entry: **measured broken and removed** (#82, 2026-11-06). An enemy NPC's menu with it
      drew every row at one spot (`FrameUtil.lua:223`, a secret `frameLeft` "while execution tainted by
      'GlassPearls'"); fine with the entry off. No `Menu.ModifyMenu` any more.
- [ ] The art: `gamepad-radial-menu-wheelbg`, `-selected`, `-bottomtext` and `Radial_Wheel_Icon_Close`
      exist; the highlight lines up with the segments and the icons (screenshot); `RAID_TARGET_1..8`
      exist (the label's names).
- [ ] The animations: open and close are smooth, centred on the cursor, in both looks.
- [ ] Combat: pulling with the wheel open closes it; the key in combat says why. In a raid as a
      plain member: refused; as an assistant: allowed.
- [ ] Blizzard's Ping key: bound by default? (The panel's note.)

**Auto gossip (#47)** (a vendor, an innkeeper, a flight master, a class trainer, a spirit healer, a
story NPC, a multi-page NPC)
- [ ] `/gpearls gossip` at each: the icons' fileIDs (the binder 132052/136458 and healer 132054
      refusals; the `services` icons and the four `Interface\GossipFrame\*GossipIcon` paths it
      resolves), `gossipOptionID` present or hidden, `selectOptionWhenOnlyOption` where.
- [ ] `/gpearls gossip trace`: the order of show, refresh, selects, confirmations,
      `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` (its type) and closes (`interactionIsContinuing`), in
      particular at a binder, a talent master and a spirit healer against their confirmations; does
      Blizzard's lone pick come before our decision a frame later?
- [ ] A pick works from our handler (`SelectOption(id)`): no taint, no `ADDON_ACTION_FORBIDDEN`. A
      paid option still shows Blizzard's popup; binding and talent wipe are never answered by us.
- [ ] The PreClick hook: on the real gossip buttons (scrolled ones too), fired by a mouse click and
      by the gamepad; Blizzard's lone pick and a popup's Accept or Enter never count.
- [ ] The offer after the third pick, in both looks; never in combat; Always then picks it.
- [ ] Enter in a code popup, an innkeeper you're already bound at, a spirit healer alive and dead,
      a paid always option, a trainer's unlearn option, one option ID at two NPCs.
- [ ] A multi-page NPC stops after 3 automatic picks; quickly talking again after an ambiguous close.
- [ ] An innkeeper's bind option put on the always list (`/gpearls gossip always <id>`): our pick, the
      bind popup once, the option off the list and said (audit #61: `CONFIRM_BINDER` after our own
      pick); the talent master's unlearn option the same way.
- [ ] Lone options that start something: at a raid boss or an event NPC, `/gpearls gossip` before
      talking, with Shift held; what the rule would pick there is #62's evidence.

**Faster loot (#36)** (solo, then a group with each loot method; a corpse with coins only)
- [ ] `LootSlot` from our handler: no `ADDON_ACTION_BLOCKED` or forbidden. Is it faster than the
      client's own auto loot, and does the race leave anything behind or raise errors?
- [ ] A trace: `LOOT_READY` / `LOOT_OPENED` / `LOOT_CLOSED` order and payloads (plain booleans? the
      auto-loot key gives `false`?), slot counts at each, lock states, clear events, bag updates;
      does `LOOT_READY` repeat for one corpse?
- [ ] On versus off, comparing final bags and the loot left: one free slot and two items (one a
      quest item); several rows of one stackable item and a partial stack; a matching specialty bag.
- [ ] Bind on pickup (several rows): the prompt as usual, never answered by us; accept, cancel,
      Escape with ordinary loot beside it.
- [ ] Every loot method: free-for-all, round-robin, group, need before greed, master, and an item
      left after everyone passes.
- [ ] Full bags: no "Inventory is full" spam from us, and the bags-full helper's destroy works beside it.
- [ ] Money, currency, fishing, containers from bags, skinning, mining and herbs; the gamepad's loot
      all; closing and reopening with loot outstanding; server throttling with no gaps.
- [ ] The coin text: the right amount at the corpse, rising and fading; `PLAYER_MONEY` and
      `CHAT_MSG_MONEY` within 2 s with the window closed, solo and for a group share.

**Low-rank buffs (#42)** (a level-60 priest, mage, druid and paladin on alts of 37, 38, 50 and 60)
- [ ] `sourceUnit` on a buff from a party member, a raid member, a targeted stranger, a stranger
      with only a nameplate, and a stranger with no token (unattributed: nothing said).
- [ ] A same-rank recast over a running buff (#129): `expirationTime`, `duration` and `sourceUnit`
      before and after, with the recast seconds apart and immediately after; the expiration moves
      later and `sourceUnit` names the new caster (else `LB.REAPPLY` or the trigger changes). Does the
      expiration ever move later without a recast (other aura updates)? A lower rank over a higher
      one is refused by the game (the premise).
- [ ] The caster's `UnitGUID`, `UnitLevel`, `UnitClass`, `UnitIsPlayer` and `GetUnitName(unit, false)`
      plain out of combat; the name is the first name and surname.
- [ ] The downrank rule: a 60's Fortitude lands at rank 4 on a 37 and rank 5 on a 38, and nothing
      is said; a lower rank cast on a 60 is said once, and a recast says nothing more.
- [ ] The trainer ranks of Fortitude and the Blessings need no book on Forever.
- [ ] Buffs gained in combat are never judged after it; no read in combat.
- [ ] The whisper (opt-in): delivered to a party member by the `GetUnitName` form; refused in an
      instance; `InChatMessagingLockdown` and the chat restriction state in the open world; no
      taint, no forbidden action.

**Instance gear reminders (#43)** (a character below Exalted with the Argent Dawn and the Commission)
- [ ] `GetInstanceInfo()` in Scholomance and both sides of Stratholme: `instanceType` and
      `instanceID` (289 / 329), plain.
- [ ] `GetFactionDataByID(529).reaction`, plain, on a character who has met the Argent Dawn and one
      who hasn't.
- [ ] `GetInventoryItemID` on slots 13 and 14 with the Commission worn: nothing said.
- [ ] `GetItemCount(12846, true)` away from the bank with the Commission banked: counted after a
      full client exit and a fresh login? After a bank visit?
- [ ] The `PLAYER_ENTERING_WORLD` / `PLAYER_LEAVING_WORLD` order and payloads at login, a reload, an
      ordinary entry, a corpse return, a summon into the instance, a logout to character select, a
      disconnect and relogin.
- [ ] The reminder 5 s after the loading screen, once; none after a `/reload` inside.
- [ ] The centre text: its first show in combat, beside the fixate alert, the buff alerts and a moved
      raid warning frame.

**Hunter pet care (#38)** (a hunter with a pet; food in and out of its diet)
- [ ] `C_PetInfo.GetPetHappiness` and `HasPetUI` as happiness falls, plain; `UNIT_HAPPINESS`'s timing
      and payload.
- [ ] `CanPetEatItem` on foods in and out of the pet's diet, plain; the tooltip line.
- [ ] The Feed button: casts Feed Pet and feeds the chosen bag slot through `target-bag` /
      `target-slot` (does Feed Pet enter item targeting at once on this build?); no
      `ADDON_ACTION_BLOCKED`; the happiness rises. A failed cast; repeated clicks while feeding.
- [ ] The level band: food 10, 20 and 30+ levels below the pet: accepted? Happiness gained?
- [ ] The bag marks on Blizzard's bags, separate and combined; the `UI-PetHappiness` atlas. No taint:
      open the bags in combat after the hooks ran, and use an item from them in combat.
- [ ] `GetPetActionInfo`: the Passive token slot, `PET_PASSIVE_TEXTURE`, its `isActive`; readable
      inside `PLAYER_REGEN_DISABLED` and at a `READY_CHECK` in combat?
- [ ] The pet unit when dead: does `UnitExists("pet")` stay true with `UnitIsDead`? Does `UNIT_FLAGS`
      fire on its death? After a taxi, a loading screen and a resurrection: the 10 s check.
- [ ] "Away" stays quiet mounted, feigning death, under Eyes of the Beast and at the stable master;
      it warns once after Dismiss Pet.
- [ ] The window hidden as a fight starts; nothing refused (`ADDON_ACTION_BLOCKED`) with the Feed
      button its child.
- [ ] Taint checks: mind the measured `taintLog` bug (porting guide); compare with logging off and
      finish with it off.

**Social automation (#37)** (two accounts in a group, a guild mate, a friend; a warlock or a meeting stone)
- [ ] Each call from addon code: `C_SummonInfo.ConfirmSummon`, `AcceptResurrect`, `CancelDuel`,
      `AcceptGroup`; no `ADDON_ACTION_BLOCKED`.
- [ ] Whether each popup closes itself after our answer: the summon (`CANCEL_SUMMON` or the loading
      screen), the resurrection (`PLAYER_ALIVE`), the duel (`DUEL_FINISHED`), and above all the invite
      (`PARTY_INVITE_CANCEL`?); once grouped, what the invite popup's timeout or a Decline click does.
- [ ] The payloads plain: `CONFIRM_SUMMON`'s, `RESURRECT_REQUEST`'s, `PARTY_INVITE_REQUEST`'s GUID and
      roles; `DUEL_REQUESTED`'s name format (first name and surname, as `GetUnitName(unit, false)`?).
- [ ] `IsGuildMember(guid)` and `C_BattleNet.GetAccountInfoByGUID` for a guild mate and a Battle.net
      friend; the duel challenger found by unit (targeted, grouped, on a nameplate).
- [ ] `StaticPopup_Visible` for each popup name while shown; a summon with combat in the 2 s.
- [ ] The summon popup's close (#171): a lone summon auto-accepted: the teleport happens, the popup is gone
      (no blank one after arrival), the note says accepted, Bugsy shows nothing from `AddOns/GlassPearls/`.
      **Then the next Blizzard popup** reusing the frame (an invite, a resurrection, a delete confirmation):
      shown and answered normally, nothing blocked. A gamepad transition after our close (so a later
      `PopupClosed` runs the stock gamepad listener), then a popup. Compared with a manual Accept under the
      taint log, on and off (porting guide: compare, finish with it off). With another popup open, or the
      gamepad UI on: the popup left, the note says why.

**Easy delete (#40)** (an epic and a rare to destroy, one of them a quest item)
- [ ] The fill from addon code: Yes enabled; delete through Yes and through Enter, for the ordinary and
      the quest popup; cancel and reopen; the popup frame reused by another popup afterwards.
- [ ] Taint: with the taint log on and off (porting guide: compare, finish with it off).
- [ ] `DELETE_ITEM_CONFIRM`'s payload (the GUID present), its order against Blizzard's handler.

**Quest loot sparkle (#44)** (a quest with loot on corpses or objects)
- [ ] The five CVars on Forever, their values and `GetCVarInfo` flags (coupled: a graphics CVar changing
      its engine one?); the sparkle shown on quest loot after the apply.
- [ ] `CVAR_UPDATE`'s payload; whether a graphics preset fires it; `GX_RESTARTED`. The graphics panel's
      Apply and Cancel (its outline dropdowns commit on Apply: an Apply can overwrite ours, re-applied 1 s
      later); raid settings.
- [ ] `SetCVar` from the timer; what the restore shows before and after a full restart.
- [x] Measured 2026-11-06 (#88): the settings persist with every add-on disabled (`graphicsOutlineMode` and
      `raidGraphicsOutlineMode` in `Config.wtf`, `outlineModeShowLootEffectWhenDisabled` in the account's
      `config-cache.wtf`; the recorded before values 2, 2, 0), so the sparkle stays; the pearl says to switch
      it off first. With outlines off the client's sparkle also marks a quest-giver NPC ("!"), not only loot.
- [x] Measured 2026-11-06 (`/gpearls sparkle`): all five read the wanted values after the apply (loot effect
      1, the four outline modes 0); the sparkle shows on quest objects from a distance.

**Untrained gear (#86)** (a low warrior with plate; a mage with a sword and an axe; a shaman with a two-handed mace)
- [ ] The weapon or armor type is the **right side of the slot line** ("Two-Hand  Sword", "Chest  Plate") and the
      only red side when only the skill is missing; its tooltip data's `rightColor` is RED_FONT_COLOR; `_G[equipLoc]`
      equals the slot text; `lineData.lineIndex` names the right font string (GameTooltip, ItemRefTooltip,
      the shopping tooltips).
- [ ] A level requirement or a class restriction shows as its own red line (so it vetoes).
- [ ] SkillRaceClassInfo's conventions: rows flagged 0x100 really can't be trained (shaman two-handed maces and
      axes); a race's starting skill is known from level 1; plate and mail at 40, polearms at 20.

**World buff announcer (#104)** (in Orgrimmar or Stormwind when a head is turned in; the Crossroads; Booty Bay or
Yojamba Isle for Zandalar; `/gpearls worldbuffs` right after each)
- [ ] `CHAT_MSG_MONSTER_YELL` / `_SAY` from a turn-in NPC: the 12th value is a plain `Creature-...` GUID with the
      NPC ID in its 6th field (the log shows the NPC and event; "unreadable" counts would mean it isn't).
      2026-11-14 (#106): Warchief's Blessing landed in Orgrimmar with **no line heard** in the 90 s before it (an
      empty ring, from a build that kept only readable lines). The ring now keeps unreadable lines with why: the
      next window-less receipt tells an unreadable sender from no line at all.
      **2026-11-15 (#113): Thrall's two yells before the 01:44 drop came with the GUID missing** (`why = "missing"`,
      6 s and 0 s before, owner in Orgrimmar): no speaker matched, no warning. The herald's and the other NPCs'
      still to see.
- [ ] The speakers: Runthak 14392 / Mattingly 14394 (Onyxia), Saurfang 14720 / Stonebridge 14721 (Nefarian),
      Thrall 4949 and the herald 10719 (Rend), the emissary 15076 (yell) and Molthor 14875 (say) for Zandalar.
- [ ] The delays from the first line to receipt (the log's "s after the line"): about 14, 12, 6, 30-50.
- [ ] Which spell ID lands: the classic ID, the 3553xx one or Forever's 1304xxx copy (the log's spell).
- [ ] **Might of Stormwind's speaker**: the log's "heard before" lines when it lands; then map its (event, NPC)
      and delay in `WB.BUFFS`.
- [ ] Do the sounds play (`Media\WorldBuffYell.ogg`, `WorldBuffDrop.ogg`; after a `/reload`)?

**Gathering tracking (#110)** (a herbalist-miner; `/gpearls gathertrack` after each)
- [ ] Which spell ID the tracking entries report (2383 / 8387, 2580 / 8388), and that both stay on together.
- [ ] Log in with both off: both on within about 5 s, the second a GCD after the first; nothing in chat or errors.
- [ ] Die, release, run back: on again at the corpse; die and take a resurrection: on again; die in an instance and
      come out: on again after the loading screen.
- [ ] Turn one off by hand right after it came on: it stays off until the next login or death.
- [ ] Stealthed, mounted, on a taxi: what happens (it waits for stealth and the taxi; mounted is unmeasured).
- [ ] `/reload` with tracking off: it stays off.
- [ ] Thrall's other lines: a false warning seen?

**Quest loot sparkle's stars (#79)** (a quest with objects to click; an ordinary herb or chest nearby)
- [x] Our temps alone make the plate appear: **no, measured 2026-11-06**: `SoftTargetInteract` and
      `SoftTargetInteractRange` read secure (`GetCVarInfo`), so the pearl never set them; they read 3 and 60 only
      because NodeRadar's marker set them on the owner's other account (its save: old 1 and 10), stored in no WTF
      file (server-side). Replaced by #90's persistent claims.
- [x] #90, measured 2026-11-07 (the owner, 70790): from the client's defaults, the stars on: all three "ours
      (yours was 1 / 10.000000 / 0)"; off: 1, 10.000000, 0 back. `SetCVar` on the two secure CVars works from
      Glass Pearls out of combat; the client reads the range back as "10.000000" (the report shows numbers).
- [ ] #90: a `/reload` and a full exit with the stars on: no claim lost, the values ours again after 5 s; with
      the stars off at the next login, put back.
- [x] Measured 2026-11-06 (with those two at 3 and 60): the soft-interact icon on a quest crystal, the stars on
      it within reach, the client's sparkle from further away; the earlier "No soft-interact object plate" was
      right (the only object near was a decorative crate). The client's sparkle also shows on a quest crystal the
      player can't interact with (no icon, no plate, `target` says none): sparkle without stars means the client
      offers no interaction, nothing the pearl can change.
- [ ] Switching the stars off shows the player's own values again (`/gpearls sparkle`).
- [ ] Fishing with the stars on: the icon "waiting: easy fishing" while it holds the temp, judged after.
- [ ] `C_QuestLog.UnitIsRelatedToActiveQuest` on a quest object's plate and on an ordinary interactable
      (`/gpearls sparkle target`), and on the owner's screenshot rocks (two sparkle, one doesn't).
- [ ] The stars' look next to the client's sparkle; the 15-yard reach; the art after a `/reload`.

**Trade summary (#45)** (two characters trading money and items)
- [ ] `ERR_TRADE_COMPLETE` by `GetGameMessageInfo` after a trade; its order against `TRADE_CLOSED` and
      `PLAYER_MONEY` (does the ambiguous order, a message after the next window opened, ever happen?).
- [ ] Accept, change an offer, accept again: do the accepts reset (the last read is taken as traded)?
- [ ] `GetUnitName("NPC", false)` during a trade; the item getters' returns (name, texture, count).

**Bags for trades (#177)** (two characters, bags closed, mouse and keyboard)
- [ ] Trade from the other player's menu: the bags open with the window, and close with it (traded or
      cancelled); `/gpearls tradebags` says "opened (your trade)", then "opened, then closed".
- [ ] When does the starter's `TRADE_SHOW` come: at once, or once the other player accepts? Either way
      within the 65 s window.
- [ ] `UnitGUID("NPC")` reads plainly at `TRADE_SHOW`, and equals the GUID asked.
- [ ] The other player starts it: the bags stay closed ("received, left closed"); with the setting, they
      open. Does the receiver get `TRADE_REQUEST` (the "Trade with ...?" popup) first?
- [ ] After a trade that opened the bags, use a potion from the bags in combat: no blocked action in Bugsy.
- [ ] A bag replacement add-on (none installed today): its window opens with the trade and stays open after;
      `/gpearls tradebags` says "Blizzard's bags didn't open".

**Mute noisy sounds (#200)** (the pearl on, at Orgrimmar's auction house and a mailbox)
- [ ] The auction house open: the wolves group (idle, alert, aggro) silences the Ghost Wolves (the probe muted
      the form's too); closed, they come back. Are the idle sounds alone enough?
- [ ] Someone crafting at the mailbox: Alchemy, bandages and sharpening stones quiet while it's open (the
      stones' finish, 568424, is from the tables, never listened to).
- [ ] Walking away from an open auction house, mailbox and merchant: each close event comes (or the interaction
      manager's HIDE), and `/gpearls mute` says no window is open and nothing is muted.
- [ ] Two mutes of one file, then one unmute: heard again (do mutes stack? the first pass unmutes a held file
      before re-muting it either way).
- [ ] `always`, then a logout and login: the files muted again (the first pass re-mutes; whether the client
      kept them across the logout is unmeasured).
- [ ] Switched on at an open mailbox (`IsInteractingWithNpcOfType`): muted at once.

**Train all (#39)** (a character with spells waiting at its class trainer)
- [ ] `BuyTrainerService` from addon code, repeated outside the click: if it needs a hardware event,
      the button becomes "Train next" (the cheapest per click); if it is forbidden even in our click, the
      pearl is pointless. Pacing between purchases.
- [ ] `C_TooltipInfo.GetTrainerService(i)`'s `type` and `id` for a class spell (a wrapper spell or
      another type gets its own look, never a name fallback).
- [ ] The event order after a purchase (`PLAYER_MONEY`, `SPELLS_CHANGED`, `TRAINER_UPDATE`).
- [ ] The button's place on Forever's trainer frame, with large totals and UI scale; riding and weapon
      masters show no button work (nothing of ours).

**Junk spotlight (#41)** (greys, a listed white, a kept item, a quest item in the bags)
- [ ] The coins on Blizzard's bags, separate and combined, beside pet care's marks (a hunter); the
      `Coin-Gold` atlas; no taint (open the bags in combat after the hooks ran).
- [ ] The tooltip line on a bag item: `GameTooltip:GetOwner()` is the bag button and its `GetBagID` /
      `GetID` read; none on a merchant's, a link's or a comparison tooltip.
- [ ] A lock (picking an item up) hides its coin and putting it back restores it (`ITEM_LOCK_CHANGED`).

**Easy fishing (#64)** (a character with Fishing and a pole, by water; a key bound to "Fish, then reel in")
- [ ] The spell ID the channel reports (`UNIT_SPELLCAST_CHANNEL_START`'s third value and
      `UnitChannelInfo`'s eighth): a ladder ID (7620/7731/7732/18248), 1229271, or another.
- [ ] `GetBindingKey("GLASSPEARLS_FISH")` still returns the key while our override holds it (the sync
      relies on it, as the reference addon does).
- [ ] The key: our **hidden** button through the real override casts once per press, in all four
      combinations of `ActionButtonUseKeyDown` and `ActionButtonUseKeyHeldSpell`; holding the key through
      the channel start (the override changes under it): no instant reel or cancel.
- [ ] Interact: reaches the bobber at full cast distance with range 60 / arc 2; against a hard target;
      against another object nearby (a herb, a chest); the game's own Interact key works too.
- [ ] The claims (#198), with "Enable Interact Key" off in the options and the stars off: a cast turns
      `SoftTargetInteract`, `SoftTargetInteractRange` and `SoftTargetIconGameObject` to 3 / 60 / 1
      (`/gpearls fishing` lists them "ours (yours was ...)"), the key reels in, and the cast's end puts the
      player's values back; with the stars on, nothing changes across a cast; a cast in combat or right after
      login (the 5 s settle); a `/reload` mid-cast (put back at the loading screen, claimed again once settled);
      whether a client crash mid-cast leaves the three at ours after a restart (the record isn't saved).
- [ ] Temp CVars: `GetCVarInfo` for each of our 14 names (public, not secure, not read-only); `GetCVar`
      reads the temp; numeric formatting of the volume readback; set then removed restores the player's
      own value (listen and look: a removal can't be read back); a player's own change of one of them during
      a session; whether temps survive `/reload`, a relog and a **full client exit** (if they do, add the
      saved ledger the review deferred); any refusal or throw in combat.
- [ ] The sounds: the splash heard with the game in the background; music and ambience back after every
      exit path. The NPC names hidden and back.
- [ ] Input style: Gamepad → Mkb and Mkb → Gamepad during a session; with a removal left over; with the
      pearl off. The controller's own interact still works after a session.
- [ ] Combat entering and leaving in both override modes; Disable and re-enable under lockdown; no
      blocked-action message; the binding settles after.
- [ ] Exit paths: a reel, an interruption (moving), the channel running out, a quick recast, a loading
      screen, switching on or `/reload` during a channel: the session, the temps and the key settle each time.
- [ ] `UPDATE_BINDINGS` after our own override calls (no loop, by design).

**Library books (#72)** (a character with books still to find; one with a book in the bank)
- [ ] #172, the compass drawn by LibCompass-1.0 r2 (also r2's first check in game; a library bug goes to
      LibCompass as r3): after a `/reload` (it loads the library's new textures), a route's step number in
      the lens and a book's icon; a book's arrival at 10 yd (the ring's own frame and the ticker); a route
      drawn at 0 yd; the rim bronze and pearl; the tooltip, also after the target changes under the cursor;
      Alt-drag, a saved spot kept from before, and a dragged spot kept across a full client exit and
      relaunch; the default place beside NodeRadar's ring; Bugsy clean.
- [ ] #93, the compass: after a toast, the arrow points at the book walking around it (NodeRadar's convention
      on our spots), the distance falls, it ends within 10 yd; hidden in a fight and back after; on a flight
      and back; the art after a `/reload`; Alt-drag, a `/reload` keeps the spot; a cave book points at
      the entrance and ends there.
- [ ] **The bank count before the bank is opened** (decides `B.BANK_COUNT_UNOPENED`): a known banked book's
      `C_Item.GetItemCount(item, true)` right after login and `/reload`, after opening the bank, and after
      moving it out and back. If it counts the bank before opening, set the constant true.
- [ ] `C_QuestLog.IsQuestFlaggedCompleted` for a handed-in book (and when it turns true after
      `QUEST_TURNED_IN`); whether an alt's turn-ins show (they shouldn't: per character).
- [ ] The pins by sight on the zone and continent maps and the minimap: the icon, each Wowhead spot, and the
      hand spots (Ta'zo's mural, the Dreamers' cave entrance, Scourge, the Luddite's Guide); the minimap pins
      updating live, also where the position can't be read (a city, a cave, an instance entrance).
- [ ] Bewitchments and Glamours: Moonbrook (our hand spot) or Zephras Isle (Wowhead's eight); whether the
      Liminal and the Arcane and the Luddite's Guide exist in Forever (no object, no quest on Wowhead).
- [ ] Nearby: the toast within 100 yards, once; again only after 150; the chat line; quiet in an instance, dead
      and on a flight; two books near each other (Burning Steppes); the distance against the map's.
- [ ] `HBD:GetPlayerWorldPosition()` in a city, a cave and an instance (plain, nil or secret).

**Invite from whispers (#77)** (two accounts that are Battle.net friends; a guild mate; a stranger)
- [ ] `C_PartyInfo.InviteUnit("Name Surname")` from addon code, with the whisper's own sender string: the
      invite arrives (and a sender from another realm, if one can whisper).
- [ ] A Battle.net whisper: `bnSenderID` (13th) plain; `BNGetFriendIndex`, and the game account's
      `wowProjectID` (18?), `realmID`, `isInCurrentRegion`, `factionName`, `playerGuid`; `C_BattleNet.InviteFriend`
      invites; a friend appearing offline reads `isOnline` false; two characters online is left to you.
- [ ] `IsGuildMember(guid)`, `C_FriendList.IsFriend(guid)`, `GetAccountInfoByGUID(guid).isFriend` and
      `C_RecentAllies.IsRecentAllyByGUID(guid)` for each kind of sender.
- [ ] The queue reads idle: `GetMaxBattlefieldID()`, each `GetBattlefieldStatus(i)`, whether `NUM_LE_LFG_CATEGORYS`
      exists (and `GetLFGMode` per category); then queued for a battleground.
- [ ] `C_PartyInfo.CanInvite()` solo, as leader, as a member; `IsPartyFull()` at 5.
- [ ] Whisper payloads inside an instance (plain or secret).

**Equipment set guard (#142)** (two sets sharing an item; a second copy of a set item outside the set)
- [x] The game's own tooltip names an item's sets ("Equipment Sets: Shadow, Discipline", bag and worn items;
      2026-11-19): our line dropped (#144).
- [x] The disenchant warning named the right item and set (Tattered Mittens, Discipline; 2026-11-19).
- [x] At a merchant, a bag set item's tooltip shows the red "Careful when selling" line (2026-11-19).
- [ ] `setList`'s look with two sets (the separator, in `/gpearls setguard`).
- [ ] `C_Container.GetContainerItemEquipmentSetInfo` and `C_EquipmentSet.GetItemLocations` agree; a set slot
      left empty or ignored decodes as nothing; the second copy is never named.
- [ ] Destroy: at `DELETE_ITEM_CONFIRM` the cursor's location (or `GetItemLocation(guid)`) reads the set; the
      warning under each popup (grey, rare, quest), gone with Yes, No and Esc; easy delete leaves a set item.
- [ ] The hook: a right-click at a merchant runs it with the item still in its slot (or the slot already
      empty: then no sale warning is possible); the sold item's GUID then has no location, or a buyback one.
- [ ] Disenchant: Esc and moving still cancel after the warning.
- [ ] `/gpearls setguard` against the equipment manager.

**Group finder locations (#165)** (the group finder's Browse page, a solo listing and a group listing)
- [x] `areaName` is filled for a solo player and a group's leader, never the other members (2026-11-29,
      71139): the box lists only those with a zone (#167).
- [ ] The box sits under Blizzard's tooltip at its width, above it near the bottom of the screen, beside
      it when neither fits (a 10-person group on a small screen); never over it, no flicker beyond a frame.
- [ ] Closing the finder or switching tabs while hovering hides the box; reopening doesn't bring it back.
- [ ] Row selection, Invite, Send Message and the right-click menu still work; Bugsy shows no taint
      naming GlassPearls.

**Group finder locations: the members setting (#168)** (on, a group listing, chat open; LFGWhoProbe measured
the routes on 71139)
- [ ] A left click on a listing looks up its next "?" member; its zone replaces the "?" within a second.
- [ ] The key (Key Bindings > Glass Pearls) does the same over a hovered listing, through `Bindings.xml`
      (the probe pressed an override binding instead).
- [ ] The two chat lines of the pearl's own lookup are hidden: the client's `WHO_LIST_GUILD_FORMAT` /
      `WHO_LIST_FORMAT` match the raw answer line, `WHO_NUM_RESULTS` is the total's format, and each system
      line has its own `lineID`.
- [ ] `C_ChatInfo.GetChatLineText(lineID)` returns a system line's original text inside a chat filter.
- [ ] A typed `/who` shows as usual, and the pearl's own lines aren't hidden after it that session.
- [ ] The server answers a lookup every 5 s (no who throttle message).
- [ ] In an instance or chat lockdown: no lookup, no hint, nothing broken; back to normal outside.

**The probe (#5):** its steps are added here by its PR.

## Candidate pearls after M1

Owner to fill in. For each: what it does, the client API it relies on (in the newest dump, and
measured with a ForeverProbe module where the dump can't say), its default, and whether it can
switch off live or needs a `/reload`.
