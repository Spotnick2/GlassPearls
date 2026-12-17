# The tests

`pwsh tests\run.ps1` runs them (CLAUDE.md, "Toolchain and commands"); the scaffolding is
WowTestKit at the commit and build `kit.pin` names. Below, what `wow_stubs.lua` and `harness.lua`
add to the kit (moved here from CLAUDE.md, #211). Keep it current when a stub or knob is added.

WowTestKit's core, plus GlassChat's Battle.net stubs: `tests\wow_stubs.lua` loads the kit (strict
globals as an allowlist of APIs verified in the dump, secrets as throwing `newproxy` values, event
names validated against the pinned build, every widget method recorded, protected frames, timers,
`print` with the stray-`|` check `done()` fails on; the kit's README), then adds GlassPearls' own:
templates in `WoW.templates`, Battle.net and ChatThrottleLib for LibAccountSync, `WoW.installGlassUI` for a scriptable Glass UI suite,
`WoW.missingTemplates` for a template the client lacks, `WoW.reloadForbidden` for a refused
`ReloadUI`, the world map, `C_Map` / `C_TaxiMap` / `C_Texture` and a recording HereBeDragons fake,
`WoW.installFakeHBD`, which the harness installs in place of the vendored copy (with `GetPlayerZone` from
`WoW.playerZone` and `GetWorldCoordinatesFromZone` over `WoW.zoneRects`, and `WoW.mapInfo`'s `mapType` /
`parentMapID`, for waypoint routes), action slots,
macros, known spells, overrides and a spell on the cursor (`WoW.actions`, `WoW.known`,
`WoW.placeHook`, ...), and a merchant: selling, the buyback page, repair and guild funds
(`WoW.openMerchant`, `WoW.money`, `WoW.buyback`, `WoW.repairCost`, `WoW.guild`, `WoW.salesAsync`
(a pending sale's slot reads locked), `WoW.merchantGone` (no `MERCHANT_CLOSED`), `WoW.usedItems`
(`UseContainerItem` with no merchant uses the item), ...) and its goods (`WoW.goods`,
`BuyMerchantItem` into the bags, `WoW.buysAsync`, `WoW.buyShort`,
`WoW.buyRefuses`, `WoW.equipped`, `WoW.loadedAddOns`), and player auras with the client's aura sounds and per-spell secrecy (`WoW.auras`,
`WoW.spellAuraSecret`, `WoW.auraSounds`, `WoW.soundRefused` for a kit `PlaySound` refuses; `GetAuraDataBySpellName` throws, so no name lookup
survives a test), and the character panel's stats (`WoW.stats`, `CharacterStatsPaneScrollBox`,
`PaperDollFrame_UpdateStats`), and the raid mark wheel's: units and marks (`WoW.units`, `WoW.marks`,
`UnitIsUnit`, `SetRaidTarget` from the secure action only, else `WoW.forbidden`), a
`SecureActionButtonTemplate` dispatch modelled on Blizzard's (`WoW.click`, `WoW.secureActions`,
both edges and the CVars), protected frames refusing to show, hide or move in combat (`WoW.blocked`),
the cursor (`WoW.mouse`, `WoW.uiScale`), `Menu.ModifyMenu` with its synchronous call on a cached
menu (`WoW.openMenu`, `WoW.menuButton`), Blizzard's gossip frame for auto gossip (`WoW.openGossip`,
`WoW.playerPicks`, `WoW.closeGossip`, its own lone pick in either order, pooled option buttons,
`WoW.gossipOnSelect` for events inside a select), faster loot's loot window (`WoW.openLoot(rows, { autoloot,
noReady, emptyReady, noOpened })`, locked, quality and money rows, `WoW.lootMethod`, `WoW.lootThreshold`,
`WoW.modified`, unreadable bag families and locks), low-rank buffs' casters and chat (`WoW.unitLevels`,
`WoW.unitClasses`, `WoW.players`, `WoW.fullNames`, `WoW.partyMembers`, `WoW.raidIndex`, `WoW.guildMembers`,
`WoW.friends`, `WoW.sentChat`, `WoW.chatLockdown`, `WoW.chatRestriction`, `WoW.auraReads` per ID), instance gear's instance, standing and counts (`WoW.instance`, `WoW.factions`,
`WoW.itemCounts` with what `WoW.equipped` wears, `WoW.itemCountThrows`), pet care's pet, pet bar and food (`WoW.pet`,
`WoW.petExistsSecret`, `WoW.petBar`, `WoW.edible`, `WoW.onTaxi`, `WoW.mounted`, `WoW.feign`, `WoW.fullControl`,
`WoW.spellUsable`), Feed Pet's item targeting through the secure `spell` action and its `target-bag` /
`target-slot` block (`WoW.spellTargeting`, `WoW.fed`), Blizzard's bag frames (`WoW.containerFrames`,
`ContainerFrameCombinedBags`, `WoW.showBag`; `WoW.hooked` counts each secure hook), easy fishing's channel, temp
CVars and key (`WoW.channel`, `WoW.tempCVars` read first by `GetCVar`, `WoW.cvarInfo`, `WoW.tempRefused` for a
silent no-op, `WoW.tempThrows` / `WoW.tempRemoveThrows`, `WoW.tempReadAs`, `WoW.tempCalls` / `WoW.tempCount`,
`WoW.inputStyle`, override bindings in `WoW.overrides` refused in combat, `WoW.bindingEventsInside`,
`WoW.pressKey(key, down)` reaching a hidden button as a key press, `WoW.commands`), and atlases with sizes
(`WoW.atlases`; `SetAtlas` returns nothing, as on the client)), `tests\harness.lua` (`loadAddon` with an `opts.before` hook for
registering test pearls, `opts.pearls = false` to leave the shipped pearls out of a framework
test, `newChat`, `chatHas`). Bags, items, the cursor and the loot window are modelled too
(`WoW.bags`, `WoW.items`, `WoW.openLoot`, `WoW.deleteForbidden`, ...; the block's header lists them). A stub is added only for something in the pinned
build's dump (documented functions or the `_G` walk; the stubs' "70532 dump" comments predate #132) or Blizzard's
source, and its comment says which. Kit.API 2 (#132): a widget method the build lacks reads nil, so a Blizzard
mixin method the addon calls (GameTooltip's setters) is allowed in the stub with `Kit.allowMethods`, and a stub
returns a secret it is handed without touching it (`done()` fails on a swallowed secret touch).
`tests\test_methods.lua` (and `_glass`) exercises the addon, then `Kit.checkMethods` fails on any
widget method the pinned build lacks on that type: a new pearl's window or command goes in its exercise.
