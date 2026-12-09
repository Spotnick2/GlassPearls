-- The bags-full helper's decisions (#6): when it shows and what it offers.
-- Loot that fits, that doesn't, that can't be told; which row it targets;
-- not worth it and choose anyway; closing it; make-room after an error;
-- combat; the pearl switched off.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local BF, Frame = GP.BagsFull, GP.BagsFullFrame
local function tick() WoW.flushTimers(0) end   -- the one coalesced re-evaluation

check(GP.Pearls.IsLive("bagsfull"), "the helper is on by default")
eq(GP.Pearls.Get("bagsfull").category, "Loot & Bags", "on the Loot & Bags page")

for id, it in pairs({
    [1] = { name = "Grey Junk", price = 5, quality = 0, maxStack = 1 },
    [2] = { name = "Old Boot", price = 30, quality = 0, maxStack = 1 },
    [3] = { name = "Linen Cloth", price = 13, quality = 1, maxStack = 20, classID = 7 },
    [10] = { name = "Ring", price = 620, quality = 2, maxStack = 1, classID = 4 },
    [11] = { name = "Wolf Pelt", price = 25, quality = 1, maxStack = 10, classID = 7 },
    [12] = { name = "Quest Tusk", price = 0, quality = 1, maxStack = 1, classID = 12 },
    [13] = { name = "Cheap Tooth", price = 1, quality = 0, maxStack = 1 },
    [14] = { name = "Even Tooth", price = 30, quality = 0, maxStack = 1 },
    [15] = { name = "Better Tooth", price = 31, quality = 0, maxStack = 1 },
}) do WoW.items[id] = it end
local function fullBags()
    WoW.bags[0] = { size = 4, items = { [1] = { id = 1 }, [2] = { id = 2 }, [3] = { id = 3, count = 20 }, [4] = { id = 1 } } }
end
fullBags()

-- Loot that fits: nothing shows.
WoW.openLoot({ { id = 3, qty = 0 } })
tick()
check(not Frame.IsShown(), "loot that fits (nothing to take): hidden")
WoW.closeLoot(); tick()
WoW.bags[0].items[3].count = 15
WoW.openLoot({ { id = 3, qty = 5 } })
tick()
check(not Frame.IsShown(), "loot that fits on a partial stack: hidden (the full bags alone don't prompt)")
WoW.closeLoot(); tick()
fullBags()

-- Loot that doesn't fit: shown, the cheapest offered, that row targeted.
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(Frame.IsShown(), "loot that doesn't fit: shown")
local v = BF.view
eq(v.mode, "loot", "  in loot mode")
eq(v.target.id, 10, "  targeting the ring")
eq(v.candidate.id, 1, "  offering the cheapest grey (Grey Junk, 5c)")
eq(#v.candidates, 3, "  three greys: two Grey Junk and the Old Boot (the cloth is white)")
check(not v.notWorth, "  worth it")

-- Browsing the candidates.
BF.NextCandidate(1)
eq(BF.view.candidate.id, 1, "> : the second Grey Junk (same value, the next slot)")
eq(BF.view.candidate.slot, 4, "  from slot 4")
BF.NextCandidate(1)
eq(BF.view.candidate.id, 2, "> : the Old Boot")
BF.NextCandidate(1)
eq(BF.view.candidate.slot, 1, "> wraps around")
BF.NextCandidate(-1)
eq(BF.view.candidate.id, 2, "< goes back")
WoW.closeLoot(); tick()
check(not Frame.IsShown(), "LOOT_CLOSED hides it")

-- Several rows that don't fit: quest loot first, else the most valuable; click cycles.
WoW.openLoot({ { id = 11, qty = 1 }, { id = 10, qty = 1 }, { id = 12, qty = 1, isQuest = true } })
tick()
eq(BF.view.target.id, 12, "quest loot is targeted first")
eq(#BF.view.rows, 3, "  three rows don't fit")
BF.NextLoot()
eq(BF.view.target.id, 11, "clicking the card: the next row")
BF.NextLoot()
eq(BF.view.target.id, 10, "  and the next")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 11, qty = 1 }, { id = 10, qty = 1 } })
tick()
eq(BF.view.target.id, 10, "no quest loot: the most valuable (the ring)")
WoW.closeLoot(); tick()

-- Uncached loot never prompts; it shows once the item info arrives.
local ring = WoW.items[10]
WoW.items[10] = nil
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(not Frame.IsShown(), "uncached loot: no prompt")
WoW.items[10] = ring
WoW.fire("GET_ITEM_INFO_RECEIVED", 10, true)
tick()
check(Frame.IsShown(), "  shown once GET_ITEM_INFO_RECEIVED says it's cached")
WoW.closeLoot(); tick()

-- A loot row whose quantity can't be read is left out (known data only; Codex review of #9).
WoW.openLoot({ { id = 10, qty = WoW.Secret("qty") } })
tick()
check(not Frame.IsShown(), "a row with an unreadable quantity: no prompt")
WoW.closeLoot(); tick()

-- Not worth it: the loot is worth less than every candidate; "choose anyway".
WoW.bags[0].items = { [1] = { id = 2 }, [2] = { id = 2 }, [3] = { id = 2 }, [4] = { id = 2 } }   -- Old Boots, 30c each
WoW.openLoot({ { id = 13, qty = 1 } })   -- a 1c tooth
tick()
check(BF.view.notWorth, "loot worth less than everything: not worth it")
BF.ChooseAnyway()
check(not BF.view.notWorth, "'Choose anyway' offers the candidates again")
eq(BF.view.candidate.id, 2, "  the Old Boot")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 14, qty = 1 } })   -- 30c, as much as the cheapest boot
tick()
check(BF.view.notWorth, "loot worth exactly the cheapest: not worth it (#153)")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 15, qty = 1 } })   -- 31c
tick()
check(not BF.view.notWorth, "  one copper more: worth it")
WoW.closeLoot(); tick()
WoW.items[13] = { name = "Quest Tooth", price = 1, quality = 0, maxStack = 1 }
WoW.openLoot({ { id = 13, qty = 1, isQuest = true } })
tick()
check(not BF.view.notWorth, "quest loot is always worth it")
WoW.closeLoot(); tick()
fullBags()

-- Closed by the player: quiet for the rest of that loot window, back at the next.
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
BF.Dismiss()
check(not Frame.IsShown(), "the close button hides it")
WoW.fire("LOOT_SLOT_CHANGED", 1); tick()
check(not Frame.IsShown(), "  and it stays quiet in that loot window")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(Frame.IsShown(), "  the next loot window prompts again")
-- Esc (#155): in UISpecialFrames; its hide is the X.
local win = Frame._test.frame()
local listed = false
for _, name in ipairs(UISpecialFrames) do if name == Frame.NAME then listed = true end end
check(listed, "Esc closes it: listed in UISpecialFrames")
win:Hide()   -- what Esc does (CloseSpecialWindows)
eq(BF.state.dismissed, BF.state.session, "  Esc dismisses this loot window")
WoW.fire("LOOT_SLOT_CHANGED", 1); tick()
check(not Frame.IsShown(), "  and it stays quiet in it")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(Frame.IsShown(), "  the next loot window prompts again")
WoW.fire("LOOT_SLOT_CHANGED", 1); tick()
check(Frame.IsShown() and BF.state.dismissed ~= BF.state.session, "  our own hides and re-shows dismiss nothing")
UIParent:Hide()   -- Alt-Z: the window is no longer visible, but still shown
UIParent:Show()
check(BF.state.dismissed ~= BF.state.session and win:IsShown(), "  hiding the whole UI dismisses nothing")
local session = BF.state.session
WoW.closeLoot(); tick()
check(BF.state.dismissed ~= session, "  nor does the loot window closing (our own hide)")

-- Make room: a full-bags error with no loot window (a node, a quest object).
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
tick()
check(Frame.IsShown(), "a full-bags error (its name, ERR_INV_FULL): make-room mode")
eq(BF.view.mode, "room", "  mode room")
eq(BF.view.target, nil, "  nothing to loot")
BF.Dismiss(); tick()
WoW.fire("UI_ERROR_MESSAGE", 999, ERR_INV_FULL)
tick()
check(Frame.IsShown(), "  an unnamed error with the client's ERR_INV_FULL text: make-room too")
WoW.fire("UI_ERROR_MESSAGE", 50, "Spell is not ready yet.")
tick()
eq(BF.view.mode, "room", "  another error changes nothing")
WoW.bags[0].items[4] = nil
WoW.fire("BAG_UPDATE_DELAYED"); tick()
check(not Frame.IsShown(), "room appears: make-room ends")
fullBags()
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
tick()
WoW.now = (WoW.now or 0) + BF.MAKE_ROOM_SECONDS + 1
WoW.fire("BAG_UPDATE_DELAYED"); tick()
check(not Frame.IsShown(), "  and it ends after " .. BF.MAKE_ROOM_SECONDS .. " s")

-- Drain Soul (#154): its shard on a kill raises the same error, with no loot.
-- Quiet while the player channels it and SHARD_GRACE s after the channel stops.
local function channel(unit, spellID) WoW.fire("UNIT_SPELLCAST_CHANNEL_START", unit, "Cast-1", spellID) end
local function stop() WoW.fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-1", nil) end   -- the stop's ID unneeded
local function errorShows(wait)
    WoW.now = WoW.now + (wait or 0)
    WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    tick()
    local shown = Frame.IsShown()
    BF.Dismiss(); tick()
    return shown
end
BF.Dismiss(); tick()
channel("player", 1120)
check(not errorShows(3), "during a Drain Soul channel: no make-room")
stop()
check(not errorShows(BF.SHARD_GRACE), "  " .. BF.SHARD_GRACE .. " s after its stop: still none")
check(errorShows(1), "  a second more: make-room again")
channel("player", 11675)
check(not errorShows(1), "  rank 4 too")
stop()
WoW.now = WoW.now + 10
channel("player", 1326042)
check(not errorShows(1), "  the client's other Drain Soul too")
stop()
WoW.now = WoW.now + 10
channel("player", 689)
check(errorShows(1), "  another channel (Drain Life): make-room")
stop()
check(errorShows(1), "  and its stop opens no grace")
channel("party1", 1120)
check(errorShows(1), "  someone else's Drain Soul: make-room")
channel("player", WoW.Secret("spell"))
check(errorShows(1), "  an unreadable spell: make-room")
channel("player", 1120)
check(not errorShows(BF.CHANNEL_MAX), "  a channel whose stop never comes: quiet up to " .. BF.CHANNEL_MAX .. " s")
check(errorShows(1), "  then make-room again")
stop()
WoW.now = WoW.now + 10
-- With a loot window open the error may be the player's own loot attempt
-- (nothing tells a shard's apart; Codex on #191): it brings a dismissed helper
-- back, as before #154, during the channel and its grace too.
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
BF.Dismiss(); tick()
channel("player", 1120)
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
tick()
check(Frame.IsShown() and BF.view.mode == "loot", "  loot open, during the channel: a full-bags error brings it back")
BF.Dismiss(); tick()
stop()
WoW.now = WoW.now + 1
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
tick()
check(Frame.IsShown() and BF.view.mode == "loot", "  and within the grace (a loot attempt after the kill)")
WoW.closeLoot(); tick()
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
tick()
check(not Frame.IsShown(), "  the loot window closed, still within the grace: no make-room")
WoW.now = WoW.now + 10

-- Combat: hidden, and back after it if still relevant.
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(Frame.IsShown(), "shown before combat")
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED"); tick()
check(not Frame.IsShown(), "combat hides it")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED"); tick()
check(Frame.IsShown(), "  and it's back after combat")
WoW.closeLoot(); tick()

-- Settings: white allowed; no greys first any more (#194).
GP.Pearls.SetSetting("bagsfull", "scope", "white")
WoW.bags[0].items = { [1] = { id = 3, count = 1 }, [2] = { id = 2 }, [3] = { id = 3, count = 20 }, [4] = { id = 10 } }
WoW.items[3].maxStack = 1   -- so the cloth doesn't count as room
WoW.openLoot({ { id = 11, qty = 1 } })
tick()
eq(BF.view.candidate.id, 3, "white allowed: the cheapest first (1 cloth, 13c), whatever its quality")
GP.Pearls.SetSetting("bagsfull", "scope", "grey")
BF.Evaluate()
eq(BF.view.candidate.id, 2, "  grey scope: plain white cloth isn't offered, the grey Old Boot is")
GP.Pearls.ResetSettings("bagsfull")
WoW.closeLoot(); tick()
WoW.items[3].maxStack = 20
fullBags()

-- The never-suggest list (the X): kept items aren't offered, on any character.
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(BF.Never(BF.view.candidate), "the X adds the item to the list")
check(GP.SettingsSync.SetHas(BF.KEEP, 1), "  in the synced set")
eq(BF.view.candidate.id, 2, "  and it's no longer offered")
WoW.closeLoot(); tick()
GP.SettingsSync.SetRemove(BF.KEEP, 1)

-- /gpearls cheapest
newChat()
SlashCmdList.GLASSPEARLS("cheapest")
check(chatHas("1%. .*Grey Junk"), "/gpearls cheapest names the first candidate: Grey Junk")
check(chatHas("3%. "), "  and the next two")
check(not chatHas("4%. "), "  three at most")
SlashCmdList.GLASSPEARLS("help")
check(chatHas("/gpearls cheapest %- the first three items"), "  and /gpearls help lists it")
-- FINDING: the help lines of /gpearls gossip (Pearls/AutoGossip.lua:723) and
-- /gpearls petcare (Pearls/PetCare.lua:588) hold a bare "|" ("[list | trace
-- ...]"), which the client reads as an escape; cleared until they're fixed.
eq(#WoW.strays, 2, "the two known stray lines (gossip, petcare help)")
WoW.strays = {}

-- Switched off: no events, never shown; back on, it works again.
GP.Pearls.Set("bagsfull", false)
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(not Frame.IsShown(), "switched off: nothing")
WoW.closeLoot(); tick()
GP.Pearls.Set("bagsfull", true)
WoW.openLoot({ { id = 10, qty = 1 } })
tick()
check(Frame.IsShown(), "switched back on (live, no reload): it works")
WoW.closeLoot(); tick()

done("test_bagsfull_flow")
