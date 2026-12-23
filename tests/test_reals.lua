-- Loot the boss's Real (#26): the gate, the reminders (8 s after the kill out
-- of combat, else at the fight's end, then each later fight's end, 3 at most),
-- credit (a cleared Real slot paired with a gain, either order, never a
-- fallback), a corpse opened without a Real, the daily stamp, the cap, leaving,
-- a /reload, secrets and the unlisted log. The cases are the plan's on #26 and
-- the regressions of Codex's five rounds (F1-F12).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local LBRS = { name = "Blackrock Spire", type = "party", id = 229 }
local ST = { name = "Sunken Temple", type = "party", id = 109 }
local BRD = { name = "Blackrock Depths", type = "party", id = 230 }
local OMOKK, VOSH, VOONE, ZIGRIS = 9196, 9236, 9237, 9736
local E_OMOKK, E_VOSH, E_VOONE, E_ZIGRIS = 267, 268, 269, 272
local REAL = 3469
local T0 = 1000000

local function guid(npc) return ("Creature-0-5250-229-12345-%d-0000ABCDEF"):format(npc) end

local GP = loadAddon({ before = function()
    WoW.inInstance = true
    WoW.instance = LBRS
    WoW.playerLevel = 60
    WoW.currencies[REAL] = { quantity = 10, maxQuantity = 165, name = "Tarnished Undermine Real" }
    WoW.serverNow = T0
    WoW.dailyReset = 36000
end })
local R, P = GP.Reals, GP.Pearls
local S = R.state
WoW.now = WoW.now or 0

local notices = {}
local show = GP.Notice.Show
GP.Notice.Show = function(text) notices[#notices + 1] = text; return show(text) end

local function kill(id, name, success)
    if success == nil then success = 1 end
    WoW.fire("ENCOUNTER_END", id, name, 1, 5, success)
end
local function combat()
    WoW.fire("PLAYER_REGEN_DISABLED")
    WoW.combat = true
end
local function calm()
    WoW.combat = false
    WoW.fire("PLAYER_REGEN_ENABLED")
end
local function realRow(npc, n)
    return { kind = Enum.LootSlotType.Currency, currencyID = REAL, qty = n or 1, sources = { guid(npc), n or 1 } }
end
local function itemRow(npc) return { id = 2589, kind = Enum.LootSlotType.Item, sources = { guid(npc), 1 } } end
local function gain(n)
    local c = WoW.currencies[REAL]
    c.quantity = c.quantity + (n or 1)
    WoW.fire("CURRENCY_DISPLAY_UPDATE", REAL, c.quantity, n or 1, 0, 0)
end
local function clear(slot)
    WoW.loot[slot].taken = true
    WoW.loot[slot].kind = Enum.LootSlotType.None   -- a cleared row reads type 0 (measured)
    WoW.fire("LOOT_SLOT_CLEARED", slot)
    WoW.fire("LOOT_SLOT_CLEARED", slot)            -- the client clears a slot twice (measured)
end
-- Take the Real in `slot` as the client does: the gain, then the slot's clears, one frame.
local function take(slot, n) gain(n) clear(slot) end
local function pending(key) return S.pending[key] ~= nil end
local function reset()
    if S.window then WoW.closeLoot() end
    WoW.combat = false
    WoW.fire("PLAYER_REGEN_ENABLED")
    for k in pairs(S.pending) do S.pending[k] = nil end
    S.map, S.cleared, S.gains, S.recent, S.window, S.lastEnd, S.lastQty = nil, {}, {}, {}, nil, nil, 10
    GlassPearlsCharDB.reals = nil
    WoW.inInstance, WoW.instance, WoW.playerLevel, WoW.dead = true, LBRS, 60, nil
    WoW.currencies[REAL] = { quantity = 10, maxQuantity = 165, name = "Tarnished Undermine Real" }
    WoW.serverNow, WoW.dailyReset, WoW.questReset = T0, 36000, nil
    WoW.soundsPlayed = {}
    WoW.advance(120)                               -- every timer and RECENT run out
    notices = {}
    newChat()
end

eq(P.IsOn("reals"), true, "on by default")
eq(P.Setting("reals", "sound"), true, "the sound: on by default")

-- The gate.
reset()
kill(E_OMOKK, "Highlord Omokk")
check(pending("omokk"), "a listed boss in a listed dungeon at 60: pending")
reset()
WoW.playerLevel = 51
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "level 51: nothing")
WoW.playerLevel = 52
kill(E_OMOKK, "Highlord Omokk")
check(pending("omokk"), "level 52: pending")
reset()
WoW.playerLevel = WoW.Secret("level")
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "an unreadable level: nothing (fails closed)")
reset()
WoW.inInstance = nil
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "not in an instance: nothing")
reset()
WoW.instance = { name = "Naxxramas", type = "raid", id = 533 }
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "another instance: nothing")
reset()
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "a secret instance ID: nothing")
reset()
WoW.instance = BRD
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "a boss of another listed dungeon: nothing")
reset()
kill(E_OMOKK, "Highlord Omokk", 0)
check(not pending("omokk"), "a wipe (success 0): nothing")
kill(E_ZIGRIS, "Quartermaster Zigris")
check(next(S.pending) == nil, "Zigris (no Real): nothing")
kill(WoW.Secret("id"), "Highlord Omokk")
kill(E_OMOKK, "Highlord Omokk", WoW.Secret("success"))
check(next(S.pending) == nil, "a secret ID or success: nothing")
kill(E_OMOKK, WoW.Secret("name"))
check(pending("omokk") and S.pending.omokk.name == nil, "a secret name: pending, without the name")

-- The reminders: 8 s after the kill, out of combat; then each fight's end; 3 at most.
reset()
combat()
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(1)
calm()
eq(#notices, 0, "the fight ends 1 s after the kill: nothing yet")
WoW.advance(6.9)
eq(#notices, 0, "nothing before 8 s")
WoW.advance(0.2)
eq(notices[1], "Check Highlord Omokk for your Tarnished Undermine Real", "8 s: the centre text")
local lines = newChat()
eq(#lines, 1, "  one chat line")
check(lines[1] and lines[1]:find("Check Highlord Omokk for your Tarnished Undermine Real.", 1, true), "  naming it")
eq(#WoW.soundsPlayed, 1, "  one sound")
eq(WoW.soundsPlayed[1] and WoW.soundsPlayed[1][1], SOUNDKIT.RAID_WARNING, "  the raid warning")
eq(S.pending.omokk.alerts, 1, "  alerts 1")
combat() WoW.advance(5) calm()
eq(#notices, 2, "the next fight's end: the second")
combat() WoW.advance(5) calm()
eq(#notices, 3, "the third")
combat() WoW.advance(5) calm()
eq(#notices, 3, "never a fourth")
check(pending("omokk"), "  still pending")
reset()
combat()
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(20)
eq(#notices, 0, "still in combat at 8 s: nothing")
calm()
eq(#notices, 1, "  the fight's end says it")
WoW.advance(10)
eq(#notices, 1, "  and the timer adds nothing")
reset()
P.SetSetting("reals", "sound", false)
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(8)
eq(#notices, 1, "sound off: the reminder")
eq(#WoW.soundsPlayed, 0, "  silent")
P.ResetSettings("reals")
reset()
WoW.soundRefused[SOUNDKIT.RAID_WARNING] = true
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(8)
eq(#notices, 1, "a refused sound: the reminder still")
check(GP.failures["reals sound"] ~= nil, "  the refusal recorded")
WoW.soundRefused[SOUNDKIT.RAID_WARNING] = nil
-- One delivery for several due.
reset()
combat()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
WoW.advance(10)
calm()
eq(#notices, 1, "two bosses due at once: one centre text")
eq(notices[1], "Check 2 bosses for your Tarnished Undermine Real", "  counting them")
lines = newChat()
eq(#lines, 1, "  one chat line")
check(lines[1] and lines[1]:find("Highlord Omokk, Shadow Hunter Vosh'gajin", 1, true), "  naming both")
eq(#WoW.soundsPlayed, 1, "  one sound")

-- Credit by the Real taken from the boss's corpse.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ itemRow(OMOKK), realRow(OMOKK) })
take(2)
WoW.closeLoot()
check(not pending("omokk"), "its Real taken: no longer pending")
check(R.IsDone("omokk"), "  done today")
eq(GlassPearlsCharDB.reals.done.omokk, T0 + 36000, "  stamped at the daily reset")
WoW.advance(10)
eq(#notices, 0, "  no reminder")
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "  killed again today: nothing")
-- A Real taken before the kill event.
reset()
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "a Real looted before ENCOUNTER_END: no pending")
reset()
WoW.dailyReset, WoW.questReset = 0, 0
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
eq(GlassPearlsCharDB.reals.done.omokk, nil, "no reset time: no stamp (F5)")
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "  but the kill event after it makes no pending entry (F8)")
WoW.advance(10)
eq(#notices, 0, "  and no reminder")
reset()
WoW.dailyReset, WoW.questReset = 0, 7200
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
eq(GlassPearlsCharDB.reals.done.omokk, T0 + 7200, "GetQuestResetTime when the daily reset reads 0")
reset()
WoW.dailyReset = WoW.Secret("reset")
WoW.questReset = 90000
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
eq(GlassPearlsCharDB.reals.done.omokk, nil, "a secret reset and one past a day: no stamp")
-- B's Real never clears A (F2: no fallback).
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOONE, "War Master Voone")
WoW.openLoot({ realRow(VOONE) })
take(1)
WoW.closeLoot()
check(R.IsDone("voone") and not pending("voone"), "Voone's Real: Voone done")
check(pending("omokk") and not R.IsDone("omokk"), "  Omokk still pending")
reset()
kill(E_VOONE, "War Master Voone")
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
check(R.IsDone("omokk"), "Omokk's Real taken before his kill: Omokk done")
check(pending("voone"), "  the pending Voone untouched")
-- A gain without a cleared Real slot (a quest, mail): nothing.
reset()
kill(E_OMOKK, "Highlord Omokk")
gain()
WoW.advance(1)
check(pending("omokk") and not R.IsDone("omokk"), "a gain with no Real slot cleared: still pending")

-- A corpse opened without a Real (F1: retired, never done).
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ itemRow(OMOKK), { kind = Enum.LootSlotType.Money, qty = 100, sources = { guid(OMOKK), 1 } } })
WoW.closeLoot()
check(not pending("omokk"), "his corpse read whole, no Real: retired")
check(not R.IsDone("omokk"), "  not done")
WoW.advance(10)
eq(#notices, 0, "  no reminder")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ itemRow(VOONE) })
WoW.closeLoot()
check(pending("omokk"), "another corpse without a Real: still pending")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ itemRow(OMOKK), { kind = WoW.Secret("type"), sources = { guid(OMOKK), 1 } } })
WoW.closeLoot()
check(pending("omokk"), "a row whose type can't be read: still pending")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.Currency, currencyID = WoW.Secret("c"), sources = { guid(OMOKK), 1 } } })
WoW.closeLoot()
check(pending("omokk"), "a currency row whose ID can't be read: still pending")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.Currency, currencyID = 1234, sources = { guid(OMOKK), 1 } } })
WoW.closeLoot()
check(not pending("omokk"), "another currency only: retired")
-- Dreamscythe and Weaver: one Real, two corpses (shared).
reset()
WoW.instance = ST
kill(3588, "Dreamscythe")
kill(3587, "Weaver")
local n = 0
for _ in pairs(S.pending) do n = n + 1 end
eq(n, 1, "Dreamscythe and Weaver: one pending entry")
WoW.openLoot({ itemRow(5720) })
WoW.closeLoot()
check(pending("dreamscythe"), "  Weaver's corpse without the Real: still pending (shared)")
WoW.openLoot({ itemRow(5721), realRow(5721) })
take(2)
WoW.closeLoot()
check(R.IsDone("dreamscythe") and not pending("dreamscythe"), "  Dreamscythe's Real: done")
reset()
WoW.instance = ST
kill(3588, "Dreamscythe")
WoW.advance(8)
eq(#notices, 1, "Dreamscythe's reminder")
kill(3587, "Weaver")
WoW.advance(8)
eq(#notices, 1, "  Weaver's kill joins the entry: no second first reminder")
eq(S.pending.dreamscythe.alerts, 1, "  its alerts kept")
reset()
WoW.instance = ST
kill(3587, "Weaver")
WoW.openLoot({ realRow(5720) })
take(1)
WoW.closeLoot()
check(R.IsDone("dreamscythe"), "  the Real on Weaver's corpse counts too")
reset()
WoW.instance = ST
WoW.playerLevel = 55
kill(486, "Dreamscythe")
check(pending("dreamscythe"), "  the old encounter ID (difficulty 201) too")

-- A second LOOT_READY keeps the window's evidence.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK), itemRow(OMOKK) })
clear(1)
WoW.fire("LOOT_READY", false)                      -- slot 1 now reads type 0
check(pending("omokk"), "the Real's slot cleared, read again as type 0: not retired")
gain()
check(R.IsDone("omokk") and not pending("omokk"), "  its gain then credits it")
WoW.closeLoot()

-- Pairing (F7, F11, F12).
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
WoW.closeLoot()
gain()
check(pending("omokk") and not R.IsDone("omokk"), "a window closed with its Real untouched, then a gain: no credit (F7)")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
clear(1)
WoW.advance(1)
gain()
WoW.closeLoot()
check(R.IsDone("omokk"), "the clear, then the gain 1 s later: credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
clear(1)
WoW.advance(16)
gain()
WoW.closeLoot()
check(not R.IsDone("omokk"), "a gain 16 s after the clear: no credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
gain()
WoW.advance(3)
clear(1)
WoW.closeLoot()
check(not R.IsDone("omokk"), "a clear 3 s after the gain: no credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOONE, "War Master Voone")
WoW.openLoot({ realRow(OMOKK) })
gain()
clear(1)
WoW.fire("LOOT_SLOT_CLEARED", 1)                  -- one more duplicate
WoW.closeLoot()
WoW.openLoot({ realRow(VOONE) })
gain()
clear(1)
WoW.closeLoot()
check(R.IsDone("omokk") and R.IsDone("voone"), "gain A, clear A twice, a new window, gain B, clear B: both (F12)")
eq(#S.cleared + #S.gains, 0, "  both queues empty")
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOONE, "War Master Voone")
WoW.openLoot({ realRow(OMOKK) })
clear(1)
WoW.closeLoot()
WoW.openLoot({ realRow(VOONE) })
gain()                                             -- Omokk's, late
WoW.closeLoot()
check(R.IsDone("omokk"), "A's slot cleared, B opened, A's gain: A credited (F11)")
check(pending("voone") and not R.IsDone("voone"), "  B, closed untouched, still pending")
-- A Real slot whose source can't be told: no credit at all.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.Currency, currencyID = REAL, sources = { WoW.Secret("guid"), 1 } } })
take(1)
WoW.closeLoot()
check(pending("omokk") and not R.IsDone("omokk"), "a secret source GUID: no credit, still pending")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.Currency, currencyID = REAL, sources = { guid(OMOKK), 1, guid(VOONE), 1 } } })
take(1)
WoW.closeLoot()
check(not R.IsDone("omokk") and not R.IsDone("voone"), "two bosses' sources on one Real: no credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.sourcesThrow = true
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
WoW.sourcesThrow = nil
check(pending("omokk") and not R.IsDone("omokk"), "a throwing source read: no credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.Currency, currencyID = REAL,
    sources = { "Pet-0-5250-229-12345-9196-0000ABCDEF", 1 } } })
take(1)
WoW.closeLoot()
check(pending("omokk") and not R.IsDone("omokk"), "a source that isn't a creature: no credit")
-- The gain's own forms.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
WoW.currencies[REAL].quantity = 11
WoW.fire("CURRENCY_DISPLAY_UPDATE", REAL, 11, WoW.Secret("change"), 0, 0)
clear(1)
WoW.closeLoot()
check(R.IsDone("omokk"), "a secret change, the quantity up: a gain")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
WoW.fire("CURRENCY_DISPLAY_UPDATE", REAL, 9, -1, 0, 0)
WoW.fire("CURRENCY_DISPLAY_UPDATE", 1234, 5, 1, 0, 0)
WoW.fire("CURRENCY_DISPLAY_UPDATE", WoW.Secret("t"), 5, 1, 0, 0)
WoW.fire("CURRENCY_DISPLAY_UPDATE")
clear(1)
WoW.closeLoot()
check(not R.IsDone("omokk"), "a loss, another currency, a secret type or no payload: no gain")
-- A loading screen empties the queues.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
clear(1)
WoW.closeLoot()
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
gain()
check(not R.IsDone("omokk"), "a loading screen between the clear and the gain: no credit")

-- The daily stamp.
reset()
GlassPearlsCharDB.reals = { done = { omokk = T0 + 10 }, pending = {}, log = {} }
check(R.IsDone("omokk"), "a stamp ahead: done")
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "  a kill of a boss stamped earlier today: nothing")
GlassPearlsCharDB.reals.done.voone = T0 + 86401
check(not R.IsDone("voone"), "  a stamp more than a day ahead: not done")
WoW.serverNow = T0 + 11
check(not R.IsDone("omokk"), "  past the reset: not done")
kill(E_OMOKK, "Highlord Omokk")
check(pending("omokk"), "  so a kill is pending again")
GlassPearlsCharDB.reals.done = { a = T0, voone = T0 + 50000, beast = T0 + 200000, [5] = T0 + 10, rend = "x" }
R.Clean()
local d = GlassPearlsCharDB.reals.done
check(d.voone and not d.a and not d.beast and not d[5] and not d.rend, "Clean keeps only a stamp within a day ahead")

-- The cap (F3).
reset()
WoW.currencies[REAL].quantity = 165
kill(E_OMOKK, "Highlord Omokk")
check(not pending("omokk"), "at the cap: no pending")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.currencies[REAL].quantity = 165
WoW.advance(8)
eq(#notices, 0, "the cap reached before the reminder: silent")
check(next(S.pending) == nil, "  every pending boss dropped")
reset()
WoW.currencies[REAL] = { quantity = 165, maxQuantity = 0, name = "x" }
kill(E_OMOKK, "Highlord Omokk")
check(pending("omokk"), "a maximum of 0: no cap")
reset()
WoW.currencies[REAL] = { quantity = WoW.Secret("q"), maxQuantity = 165, name = WoW.Secret("n") }
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(8)
check(pending("omokk"), "a secret quantity: not at the cap")
eq(notices[1], "Check Highlord Omokk for your Tarnished Undermine Real", "  the Real's name falls back")

-- Leaving.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(8)
newChat()
WoW.inInstance, WoW.instance = nil, nil
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
lines = newChat()
eq(#lines, 1, "leaving with a boss pending: one line")
check(lines[1] and lines[1]:find("Highlord Omokk's Tarnished Undermine Real wasn't seen looted", 1, true), "  naming it")
check(next(S.pending) == nil, "  then cleared")
eq(#GlassPearlsCharDB.reals.pending, 0, "  saved cleared too")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = BRD
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
eq(#newChat(), 1, "into another dungeon: the line")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
eq(#newChat(), 0, "a loading screen inside the same dungeon: nothing")
check(pending("omokk"), "  kept")
WoW.dead = true
WoW.inInstance, WoW.instance = nil, nil
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(pending("omokk"), "a ghost outside after a wipe: kept")
eq(#newChat(), 0, "  silent")
WoW.dead = nil
WoW.deadSecret = true
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(pending("omokk"), "an unreadable death state: kept")
WoW.deadSecret = nil
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(not pending("omokk"), "alive outside: cleared")
reset()
combat()
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(9)
for _ = 1, 3 do calm() combat() WoW.advance(1) end
calm()
eq(S.pending.omokk.alerts, 3, "three reminders")
newChat()
WoW.inInstance, WoW.instance = nil, nil
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
eq(#newChat(), 0, "  then leaving says no fourth (F9)")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.currencies[REAL].quantity = 165
WoW.inInstance, WoW.instance = nil, nil
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
eq(#newChat(), 0, "leaving at the cap: silent")

-- A /reload inside.
local function reload()
    for k in pairs(S.pending) do S.pending[k] = nil end
    S.map, S.restored = nil, false
    WoW.fire("PLAYER_ENTERING_WORLD", false, true)
end
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.advance(8)
local saved = GlassPearlsCharDB.reals.pending[1]
check(saved and saved.key == "omokk" and saved.map == 229 and saved.server == T0 and saved.alerts == 1,
    "saved: key, map, server time, alerts")
eq(saved and saved.name, nil, "  never the name (F4)")
WoW.serverNow = T0 + 600
reload()
check(pending("omokk"), "a /reload inside: restored")
eq(S.pending.omokk.alerts, 1, "  with its alerts")
WoW.advance(30)
eq(#notices, 1, "  no reminder until a fight ends")
combat() calm()
eq(#notices, 2, "  then one, ")
eq(notices[2], "Check Highlord Omokk for your Tarnished Undermine Real", "  named from the data")
reset()
kill(E_OMOKK, "Highlord Omokk")
S.pending.omokk.alerts = 3
GlassPearlsCharDB.reals.pending[1].alerts = 3
reload()
combat() calm()
eq(#notices, 0, "restored with alerts 3: no more")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.serverNow = T0 + 1800
reload()
check(not pending("omokk"), "restored after 30 min: no")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = BRD
reload()
check(not pending("omokk"), "in another instance: no")
reset()
kill(E_OMOKK, "Highlord Omokk")
GlassPearlsCharDB.reals.done.omokk = T0 + 100
reload()
check(not pending("omokk"), "done meanwhile: no")
reset()
GlassPearlsCharDB.reals = { done = {}, pending = { { key = "nope", map = 229, server = T0, alerts = 0 }, "x",
    { key = "voone", map = 229, server = T0, alerts = 0 } }, log = {} }
R.Clean()
eq(#GlassPearlsCharDB.reals.pending, 1, "Clean drops an unknown key and a malformed entry")
reload()
check(pending("voone") and not pending("nope"), "  and restores the rest")

-- Our own review's findings.
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
reload()
check(not pending("omokk"), "a /reload whose instance can't be read: nothing restored yet")
eq(#GlassPearlsCharDB.reals.pending, 1, "  the saved entry kept")
WoW.instance = LBRS
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(pending("omokk"), "  restored at the next loading screen that reads")
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
WoW.openLoot({ itemRow(OMOKK), realRow(OMOKK) })   -- never closed
WoW.openLoot({ itemRow(VOSH), realRow(VOSH) })
take(2)
WoW.closeLoot()
check(R.IsDone("voshgajin") and not R.IsDone("omokk"), "a window with no close, then another corpse: its own Real")
check(pending("omokk"), "  the first boss still pending")
reset()
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
WoW.openLoot({ realRow(OMOKK), itemRow(OMOKK) })   -- never closed, a Real
WoW.openLoot({ itemRow(VOSH), itemRow(VOSH) })
WoW.closeLoot()
check(not pending("voshgajin"), "  the next corpse read whole with no Real: retired (no stale Real)")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
gain()
WoW.closeLoot()
WoW.fire("LOOT_SLOT_CLEARED", 1)
check(R.IsDone("omokk"), "the Real's clear just after the close: credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ realRow(OMOKK) })
WoW.closeLoot()
WoW.advance(3)
gain()
WoW.fire("LOOT_SLOT_CLEARED", 1)
check(not R.IsDone("omokk"), "  3 s after the close: no credit")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.openLoot({ { kind = Enum.LootSlotType.None }, itemRow(OMOKK) })
WoW.closeLoot()
check(pending("omokk"), "a row already cleared when first read (another handler looted it): not retired")
reset()
kill(E_OMOKK, "Highlord Omokk")
S.lastQty = nil
WoW.openLoot({ realRow(OMOKK) })
WoW.currencies[REAL].quantity = 11
WoW.fire("CURRENCY_DISPLAY_UPDATE", REAL, 11, WoW.Secret("change"), 0, 0)
clear(1)
WoW.closeLoot()
check(R.IsDone("omokk"), "no quantity known before: the window's own read is the baseline")

-- Codex on #206.
reset()
kill(E_OMOKK, "Highlord Omokk")
local lootSlot = LootSlot
LootSlot = function(i)                             -- the Real clears inside faster loot's call
    lootSlot(i)
    if WoW.loot[i] and WoW.loot[i].currencyID == REAL then take(i) end
end
WoW.openLoot({ realRow(OMOKK) }, { autoloot = true })
LootSlot = lootSlot
WoW.closeLoot()
check(R.IsDone("omokk") and not pending("omokk"), "faster loot takes the Real inside its LootSlot: credited")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
reload()
WoW.instance = LBRS
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
check(pending("omokk") and pending("voshgajin"), "a kill before the next loading screen: the waiting restore first")
eq(#GlassPearlsCharDB.reals.pending, 2, "  both saved")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.serverNow = WoW.Secret("time")
reload()
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
check(pending("voshgajin") and not pending("omokk"), "the server time unreadable: the restore still waits")
local keys = {}
for _, e in ipairs(GlassPearlsCharDB.reals.pending) do keys[e.key] = true end
check(keys.omokk and keys.voshgajin, "  the waiting entry saved beside the new one")
WoW.serverNow = T0
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(pending("omokk") and pending("voshgajin"), "  restored once it reads")
reset()
WoW.openLoot({ realRow(OMOKK) })                   -- never closed
WoW.openLoot({ itemRow(100) })                     -- unlisted trash
WoW.closeLoot()
eq(GlassPearlsCharDB.reals and #GlassPearlsCharDB.reals.log or 0, 0,
    "a stale Real slot, then unlisted trash's item in it: nothing logged")

-- Codex's follow-up on #206: loot while a restore waits.
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
reload()
WoW.instance = LBRS
WoW.openLoot({ itemRow(OMOKK) })
WoW.closeLoot()
check(not pending("omokk"), "the instance reads again, then his corpse with no Real: retired")
check(pending("voshgajin"), "  the restore ran first: the other boss is back")
eq(#GlassPearlsCharDB.reals.pending, 1, "  only the other boss saved")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.serverNow = WoW.Secret("time")
reload()
WoW.openLoot({ itemRow(OMOKK) })
WoW.closeLoot()
eq(#GlassPearlsCharDB.reals.pending, 0, "the time still unreadable, his corpse with no Real: the waiting entry goes")
WoW.serverNow = T0
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
check(not pending("omokk") and pending("voshgajin"), "  the restore, when it runs, can't bring him back")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.serverNow = WoW.Secret("time")
reload()
WoW.openLoot({ realRow(OMOKK) })
take(1)
WoW.closeLoot()
eq(#GlassPearlsCharDB.reals.pending, 0, "the time unreadable (no stamp), his Real taken: the waiting entry goes")
WoW.serverNow = T0
WoW.advance(61)
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(not pending("omokk"), "  not restored later")

-- Switched off.
reset()
kill(E_OMOKK, "Highlord Omokk")
P.Set("reals", false)
check(next(S.pending) == nil, "switched off: nothing pending")
eq(#GlassPearlsCharDB.reals.pending, 0, "  nothing saved")
reset()
P.Set("reals", true)
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
reload()
P.Set("reals", false)
eq(#GlassPearlsCharDB.reals.pending, 0, "  switched off while a restore waits: nothing saved either")
WoW.advance(10)
eq(#notices, 0, "  no reminder")
kill(E_OMOKK, "Highlord Omokk")
check(next(S.pending) == nil, "  no kill heard")
P.Set("reals", true)

-- An unlisted Real row.
reset()
kill(E_ZIGRIS, "Quartermaster Zigris")
WoW.openLoot({ realRow(ZIGRIS) })
WoW.fire("LOOT_READY", false)
WoW.closeLoot()
local log = GlassPearlsCharDB.reals.log
eq(#log, 1, "a Real from an unlisted NPC: logged once a window")
check(log[1] and log[1].npc == ZIGRIS and log[1].encounter == E_ZIGRIS and log[1].map == 229, "  NPC, encounter, map")
reset()
kill(E_ZIGRIS, "Quartermaster Zigris")
WoW.advance(61)
WoW.openLoot({ realRow(ZIGRIS) })
WoW.closeLoot()
log = GlassPearlsCharDB.reals.log
eq(log[1] and log[1].encounter, nil, "  no encounter named past 60 s")
reset()
WoW.instance = { name = "Naxxramas", type = "raid", id = 533 }
WoW.openLoot({ realRow(ZIGRIS) })
WoW.closeLoot()
eq(GlassPearlsCharDB.reals and #GlassPearlsCharDB.reals.log or 0, 0, "  outside a listed dungeon: not logged")
reset()
GlassPearlsCharDB.reals = { done = {}, pending = {}, log = {} }
for i = 1, 25 do
    WoW.openLoot({ realRow(100000 + i) })
    WoW.closeLoot()
end
eq(#GlassPearlsCharDB.reals.log, 20, "  the last 20 kept")
eq(GlassPearlsCharDB.reals.log[20].npc, 100025, "  the newest last")

-- The command.
reset()
GlassPearlsCharDB.reals = { done = { omokk = T0 + 100, incendius = T0 + 100 }, pending = {}, log = {} }
kill(E_VOONE, "War Master Voone")
newChat()
SlashCmdList.GLASSPEARLS("reals")
local out = table.concat(newChat(), "\n")
check(out:find("Highlord Omokk", 1, true) and not out:find("Lord Incendius", 1, true), "the command: done here only")
check(out:find("Waiting: War Master Voone", 1, true), "  and what's waiting")
WoW.inInstance, WoW.instance = nil, nil
SlashCmdList.GLASSPEARLS("reals")
out = table.concat(newChat(), "\n")
check(out:find("Blackrock Depths: Lord Incendius", 1, true), "  outside: every dungeon")
SlashCmdList.GLASSPEARLS("reals test")
eq(notices[#notices], "Check Highlord Omokk for your Tarnished Undermine Real", "  test: the centre text")


-- Balnazzar's corpse keeps Dathrohan's ID (#218): the same single corpse.
local STRAT = { name = "Stratholme", type = "party", id = 329 }
local E_BALNAZZAR, DATHROHAN = 478, 10812
reset()
WoW.instance = STRAT
kill(E_BALNAZZAR, "Balnazzar")
check(pending("balnazzar"), "Balnazzar: pending")
WoW.openLoot({ realRow(DATHROHAN) })
take(1)
WoW.closeLoot()
check(not pending("balnazzar") and R.IsDone("balnazzar"), "  his Real on Dathrohan's ID: done")
eq(#GlassPearlsCharDB.reals.log, 0, "  not logged as unlisted")
reset()
WoW.instance = STRAT
kill(E_BALNAZZAR, "Balnazzar")
WoW.openLoot({ itemRow(DATHROHAN) })
WoW.closeLoot()
check(not pending("balnazzar") and not R.IsDone("balnazzar"), "  that corpse with no Real: retired, not done")

-- Dismissing (#218).
reset()
kill(E_OMOKK, "Highlord Omokk")
kill(E_VOSH, "Shadow Hunter Vosh'gajin")
newChat()
SlashCmdList.GLASSPEARLS("reals")
check(table.concat(newChat(), "\n"):find("reals dismiss", 1, true), "the command names the way to dismiss")
SlashCmdList.GLASSPEARLS("reals dismiss")
out = table.concat(newChat(), "\n")
check(out:find("Highlord Omokk, Shadow Hunter Vosh'gajin", 1, true), "dismiss: says which")
check(next(S.pending) == nil and #GlassPearlsCharDB.reals.pending == 0, "  nothing pending or saved")
check(not R.IsDone("omokk"), "  not counted as done")
WoW.advance(10)
combat()
calm()
eq(#notices, 0, "  no reminder")
kill(E_OMOKK, "Highlord Omokk")
check(pending("omokk"), "  a later kill is pending again")
reset()
SlashCmdList.GLASSPEARLS("reals dismiss")
check(table.concat(newChat(), "\n"):find("no reminder was waiting", 1, true), "  with none waiting: says so")
reset()
kill(E_OMOKK, "Highlord Omokk")
WoW.instance = { name = "Blackrock Spire", type = "party", id = WoW.Secret("id") }
reload()
newChat()
R.Dismiss()
check(table.concat(newChat(), "\n"):find("Highlord Omokk", 1, true), "dismissed while a restore waits: named")
WoW.instance = LBRS
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(not pending("omokk") and #GlassPearlsCharDB.reals.pending == 0, "  never restored")

-- A logged NPC the list has since gained leaves the log.
reset()
GlassPearlsCharDB.reals = { done = {}, pending = {}, log = { { npc = DATHROHAN, map = 329 }, { npc = 100001, map = 329 } } }
R.Clean()
log = GlassPearlsCharDB.reals.log
check(#log == 1 and log[1].npc == 100001, "the log keeps only NPCs still unlisted")

done("test_reals")
