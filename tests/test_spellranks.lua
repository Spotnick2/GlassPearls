-- The low spell ranks pearl (#12): judging (known, castable as itself, kept,
-- outside the table, unreadable), the scan (the player's own pages only,
-- stance bars, macros, cast-only rows), the scheduler (login, learning and the
-- class trainer, the spec swap's two passes, combat, the debounce, slot
-- events), the cast warning, Update all (every slot x cursor outcome, the
-- restore only into an empty slot, refusals), Keep and the shared set cap,
-- settings, /gpearls ranks, and switching off.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

-- A shaman who knows Earth Shock to rank 4 and Lightning Bolt to rank 2.
for _, id in ipairs({ 8042, 8044, 8045, 8046 }) do WoW.spells[id] = { name = "Earth Shock" } end
for _, id in ipairs({ 403, 529, 548 }) do WoW.spells[id] = { name = "Lightning Bolt" } end
for _, id in ipairs({ 8042, 8044, 8045, 8046, 403, 529 }) do WoW.known[id] = true end
local function setBars()
    WoW.actions = {
        [1] = { kind = "spell", id = 8042 }, [2] = { kind = "spell", id = 8042 },
        -- A macro slot as measured on 71309 (#159): its spell's ID, "spell", the macro's name.
        [3] = { kind = "macro", id = 8044, sub = "spell", text = "Shock" }, [4] = { kind = "item", id = 6948 },
        [5] = { kind = "spell", id = 403 }, [13] = { kind = "spell", id = 8046 },
    }
end
setBars()
WoW.macros[7] = { name = "Shock", spell = 8044, body = "/cast Earth Shock(Rank 2)" }

local GP = loadAddon()
local SR, P, SS, F = GP.SpellRanks, GP.Pearls, GP.SettingsSync, GP.SpellRanksFrame
local function flush() WoW.flushTimers() end
local function kinds(rows)
    local t = {}
    for _, r in ipairs(rows) do t[#t + 1] = r.kind .. ":" .. r.id .. ">" .. r.best .. "#" .. #r.slots end
    return table.concat(t, " ")
end
local function calls(name)
    local n = 0
    for _, c in ipairs(WoW.calls) do if c[1] == name then n = n + 1 end end
    return n
end

check(P.IsLive("spellranks"), "on by default")
eq(P.Get("spellranks").category, "Combat", "on the Combat page")

-- Login: one check after the delay, the popup with what's low.
check(not F.IsShown(), "nothing before the login delay")
flush()
check(F.IsShown(), "after the login delay: the popup")
eq(kinds(SR.state.rows), "bar:8042>8046#2 macro:8044>8046#1 bar:403>529#1",
    "Earth Shock on two buttons, the macro's, Lightning Bolt; the item and the best rank aren't listed")

-- Judging.
eq(SR.Judge(8042), 8046, "rank 1 with rank 4 known: rank 4")
eq(SR.Judge(8046), nil, "the best already: not low")
eq(SR.Judge(529), nil, "Lightning Bolt 2 with 3 unknown: not low")
eq(SR.Judge(12345), nil, "a spell outside the table: never judged")
eq(SR.Judge("8042"), nil, "not a number: can't tell")
WoW.overrides[8046] = 8045
eq(SR.Judge(8042), 8045, "rank 4 casts as rank 3: rank 3 is offered")
WoW.overrides[8046] = 10414
eq(SR.Judge(8042), 8046, "rank 4 casts as a higher rank: still rank 4")
WoW.overrides[8046] = 99999
eq(SR.Judge(8042), 8045, "rank 4 casts as another spell: the next rank down")
WoW.overrides[8046] = WoW.Secret("override")
eq(SR.Judge(8042), 8045, "an unreadable override: not offered")
WoW.overrides[8046] = nil
local realKnown = C_SpellBook.IsSpellKnown
C_SpellBook.IsSpellKnown = function() error("boom") end
eq(SR.Judge(8042), 8046, "IsSpellKnown failing: IsPlayerSpell answers")
C_SpellBook.IsSpellKnown = function() return WoW.Secret("known") end
eq(SR.Judge(8042), 8046, "  a secret answer: IsPlayerSpell answers")
C_SpellBook.IsSpellKnown = realKnown

-- Pages: only the player's own.
local special = { [11] = true, [16] = true, [17] = true, [18] = true, [19] = true }
check(SR.PlayerSlot(1, special), "the main bar's first page")
check(SR.PlayerSlot(72, special), "  its sixth (bottom left)")
local mine, stance = SR.PlayerSlot(80, special)
check(mine and stance, "a stance or form bar (73-120): scanned, labelled")
check(not SR.PlayerSlot(125, special), "the multicast page (11): never")
check(not SR.PlayerSlot(140, special), "page 12, no bar: never (allowlist)")
check(SR.PlayerSlot(150, special), "a multi bar (page 13)")
check(not SR.PlayerSlot(195, special), "the vehicle page (16): never")
WoW.pages.multicast = 13
check(not SR.PlayerSlot(150), "a special page read at scan time wins over a multi bar")
WoW.pages.multicast = 11
WoW.actions[80] = { kind = "spell", id = 8042 }
WoW.actions[125] = { kind = "spell", id = 8042 }
WoW.actions[150] = { kind = "spell", id = 403 }
local rows = SR.Scan()
eq(kinds(rows), "bar:8042>8046#3 macro:8044>8046#1 bar:403>529#2", "stance and multi bars counted, the multicast page not")
check(rows[1].stance, "  the stance slot labels its row")
WoW.actions[80], WoW.actions[125], WoW.actions[150] = nil, nil, nil
-- Unreadable slots are skipped.
WoW.actions[6] = { kind = WoW.Secret("kind"), id = 8042 }
WoW.actions[7] = { kind = "spell", id = WoW.Secret("id") }
eq(kinds(SR.Scan()), "bar:8042>8046#2 macro:8044>8046#1 bar:403>529#1", "secret slots: skipped, nothing thrown")
WoW.actions[6], WoW.actions[7] = nil, nil
P.SetSetting("spellranks", "macros", false)
eq(kinds(SR.Scan()), "bar:8042>8046#2 bar:403>529#1", "macros off: not listed")
P.ResetSettings("spellranks")

-- Macro slots (#159, measured 71309): the ID is the macro's spell, the name is
-- GetActionText's. GetMacroSpell of that ID is nil on the client: never asked.
local function macroRows()
    local t = {}
    for _, r in ipairs(SR.Scan()) do if r.kind == "macro" then t[#t + 1] = r end end
    return t
end
local mr = macroRows()
eq(#mr, 1, "a macro slot (measured shape): one row")
eq(mr[1].id, 8044, "  its spell, from the slot's own ID")
eq(mr[1].macro, "Shock", "  the macro's name, from GetActionText")
WoW.macros[8044] = { name = "Decoy", spell = 403 }   -- an index that happens to equal the spell ID
mr = macroRows()
eq(mr[1] and mr[1].id, 8044, "  the ID never read as a macro index")
WoW.macros[8044] = nil
-- Two macros with the same spell: one row each, by the macro's index.
WoW.macros[9] = { name = "Shock2", spell = 8044, body = "/cast Earth Shock(Rank 2)" }
WoW.actions[8] = { kind = "macro", id = 8044, sub = "spell", text = "Shock2" }
mr = macroRows()
eq(#mr, 2, "two macros of one spell: two rows")
eq(mr[1] and mr[1].slots[1], 3, "  in slot order")
-- A macro named "7" that finds no index, beside two slots of the macro of index
-- 7 ("Shock", one measured, one documented): the name is never taken for an
-- index (its text can't be read, so it isn't listed, #196), one macro one row.
WoW.actions[8] = { kind = "macro", id = 8044, sub = "spell", text = "7" }
WoW.actions[9] = { kind = "macro", id = 7 }
mr = macroRows()
eq(#mr, 1, "a name never taken for an index, one macro one row")
eq(mr[1] and #mr[1].slots, 2, "  the macro of index 7's two slots")
WoW.actions[8], WoW.actions[9], WoW.macros[9] = nil, nil, nil
-- Its name unreadable: no index, its text can't be read: not listed (#196).
WoW.actions[3].text = WoW.Secret("text")
eq(#macroRows(), 0, "a secret macro name: its text can't be read, not listed")
WoW.actions[3].text = "Shock"

-- #196: a macro is listed only when its text names a rank of the spell; with
-- none, it casts the highest rank.
WoW.macros[7].body = "#showtooltip Earth Shock\n/cast [@mouseover,harm] Earth Shock"
eq(#macroRows(), 0, "a macro with no rank in its text: not listed (#196)")
WoW.macros[7].body = "#showtooltip\n/cast [@mouseover,harm] earth shock( rank 2 )"
eq(#macroRows(), 1, "  any case and spacing of 'Name(Rank n)': listed")
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
eq(#macroRows(), 1, "  Earth Shock(Rank 2): listed")
WoW.macros[7].body = "/cast Lightning Bolt(Rank 1)\n/cast Earth Shock"
eq(#macroRows(), 0, "  another spell's rank: not this spell's, not listed")
WoW.macros[7].body = "/cast Earth Shock(Rank)"
eq(#macroRows(), 0, "  a rank with no number: not listed")
WoW.macros[7].body = WoW.Secret("body")
eq(#macroRows(), 0, "  a secret text: not listed")
WoW.macros[7].body = nil
eq(#macroRows(), 0, "  no text: not listed")
RANK = "Rang"
WoW.macros[7].body = "/cast Earth Shock(Rang 2)"
eq(#macroRows(), 1, "  the client's own RANK word (a localized client)")
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
eq(#macroRows(), 0, "  the English word on that client: not listed")
RANK = "Rank"
WoW.spells[8044].name = "Earth (Shock)."
WoW.macros[7].body = "/cast Earth (Shock).(Rank 2)"
eq(#macroRows(), 1, "  a name with pattern characters: matched as text")
WoW.macros[7].body = "/cast Earth XShockX.(Rank 2)"
eq(#macroRows(), 0, "  and never as a pattern")
WoW.spells[8044].name = "Earth Shock"
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
eq(#macroRows(), 1, "back to a ranked macro: listed")
-- Our review of #196: only a rank it casts, below the best, of the whole name.
WoW.macros[7].body = "#showtooltip Earth Shock(Rank 2)\n/cast Earth Shock"
eq(#macroRows(), 0, "a rank only in #showtooltip: not listed")
WoW.macros[7].body = "#showtooltip [mod] Earth Shock(Rank 2)\n/cast Earth Shock"
eq(#macroRows(), 0, "  even after an option there")
WoW.macros[7].body = "/cast Earth Shock(Rank 4)"
eq(#macroRows(), 0, "the best rank named: not listed")
WoW.macros[7].body = "/cast [mod:shift] Earth Shock(Rank 4); Earth Shock"
eq(#macroRows(), 0, "the best rank and no rank: not listed")
WoW.macros[7].body = "/cast [mod:shift] Earth Shock(Rank 3); Earth Shock(Rank 1)"
mr = macroRows()
eq(#mr, 1, "two low ranks named: listed")
eq(mr[1] and mr[1].rank, 1, "  as the lowest, whatever the slot's ID (rank 2)")
WoW.spells[8044].name = "Shock"
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
eq(#macroRows(), 0, "a longer spell's name ending in this one's: not listed")
WoW.macros[7].body = "/cast [@focus] Shock(Rank 2)"
eq(#macroRows(), 1, "  after an option: listed")
WoW.macros[7].body = "/castsequence reset=5 Other, Shock(Rank 2)"
eq(#macroRows(), 1, "  in a sequence: listed")
WoW.macros[7].body = "/castsequence reset=5 Shock(Rank 2), Other"
eq(#macroRows(), 1, "  first in a sequence with a reset: listed")
WoW.macros[7].body = "/cast !Shock(Rank 2)"
eq(#macroRows(), 1, "  after '!': listed")
WoW.macros[7].body = "/cast Shock(Rank 2)"
eq(#macroRows(), 1, "  after the command: listed")
WoW.spells[8044].name = "Earth Shock"
-- Codex on #197: the rank cast, whatever the slot shows; casting commands only;
-- only the macro on the slot.
WoW.actions[3].id = 8046   -- the slot shows the best rank (#showtooltip)
WoW.macros[7].body = "#showtooltip Earth Shock(Rank 4)\n/cast Earth Shock(Rank 2)"
mr = macroRows()
eq(#mr, 1, "shows the best rank, casts rank 2: listed")
eq(mr[1] and mr[1].id, 8044, "  as rank 2's spell, the one Keep keeps")
eq(mr[1] and mr[1].rank, 2, "  at rank 2")
WoW.actions[3].id = 8042   -- the slot shows rank 1, the macro casts rank 3
WoW.macros[7].body = "#showtooltip Earth Shock(Rank 1)\n/cast Earth Shock(Rank 3)"
mr = macroRows()
eq(mr[1] and mr[1].id, 8045, "shows rank 1, casts rank 3: rank 3's row")
SS.SetAdd(SR.KEEP, 8045)
eq(#macroRows(), 0, "  rank 3 kept: not listed")
WoW.macros[7].body = "/cast [mod] Earth Shock(Rank 3); Earth Shock(Rank 1)"
mr = macroRows()
eq(mr[1] and mr[1].id, 8042, "  rank 3 kept, rank 1 cast too: rank 1's row")
SS.SetRemove(SR.KEEP, 8045)
SS.SetAdd(SR.KEEP, 8042)
mr = macroRows()
eq(mr[1] and mr[1].id, 8045, "  rank 1 kept: rank 3's row, the next one cast")
SS.SetRemove(SR.KEEP, 8042)
WoW.actions[3].id = 8044
WoW.macros[7].body = "/say Earth Shock(Rank 2)\n/cast Earth Shock"
eq(#macroRows(), 0, "a rank only in a /say: not listed")
WoW.macros[7].body = "/use Earth Shock(Rank 2)"
eq(#macroRows(), 1, "  /use: listed")
WoW.macros[7].body = "/castrandom Other, Earth Shock(Rank 2)"
eq(#macroRows(), 1, "  /castrandom: listed")
rawset(_G, "SLASH_CAST1", "/zauber")
WoW.macros[7].body = "/zauber Earth Shock(Rank 2)"
eq(#macroRows(), 1, "the client's own cast command (a localized client): listed")
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
eq(#macroRows(), 0, "  a word the client hasn't: not listed")
rawset(_G, "SLASH_CAST1", nil)
-- An account and a character macro of one name: GetMacroIndexByName gives the
-- first, so the slot's own can't be told: not listed.
WoW.macros[7].body = "/cast Earth Shock"
WoW.macros[121] = { name = "Shock", spell = 8044, body = "/cast Earth Shock(Rank 1)" }
eq(#macroRows(), 0, "a rankless macro and a ranked one of its name: not listed")
WoW.macros[7].body = "/cast Earth Shock(Rank 1)"
eq(#macroRows(), 0, "  even both ranked: which one is on the slot can't be told")
WoW.macros[121] = nil
WoW.macros[7].body = "/cast Earth Shock(Rank 1)"
eq(#macroRows(), 1, "  the other gone: listed")
do
    local real = GetNumMacros
    GetNumMacros = function() error("boom") end
    eq(#macroRows(), 0, "  the macro count can't be read: not listed")
    GetNumMacros = real
end
-- A slot that gives the index itself: only that macro is read.
WoW.macros[121] = { name = "Shock", spell = 8044, body = "/cast Earth Shock(Rank 1)" }
WoW.macros[7].body = "/cast Earth Shock"
WoW.actions[3] = { kind = "macro", id = 7 }
eq(#macroRows(), 0, "the index given, its text rankless: not listed, whatever its namesake says")
WoW.actions[3] = { kind = "macro", id = 121 }
eq(#macroRows(), 1, "  the namesake's own index: listed")
WoW.macros[121] = nil
WoW.actions[3] = { kind = "macro", id = 8044, sub = "spell", text = "Shock" }
WoW.macros[7].body = "/cast Earth Shock(Rank 2)"
WoW.actions[3].text = "Shock"
eq(select(3, SR.MacroSlot(3, 8044, "spell")), 7, "a name of a macro: its index")
WoW.actions[3].text = "Gone"
eq(select(3, SR.MacroSlot(3, 8044, "spell")), nil, "a name no macro has (GetMacroIndexByName's 0): no index")
WoW.actions[3].text = "Shock"
-- A macro of an item, or a third value that can't be read: no spell, even when
-- its ID would read as a low rank (8042) or as a macro's index (decoys).
WoW.macros[8042] = { name = "Decoy", spell = 8044 }
WoW.actions[3] = { kind = "macro", id = 8042, sub = "item", text = "Food" }
eq(#macroRows(), 0, "a macro of an item: not listed")
WoW.actions[3] = { kind = "macro", id = 8042, sub = WoW.Secret("sub"), text = "Shock" }
eq(#macroRows(), 0, "an unreadable third value: not listed")
WoW.macros[8042] = nil
-- Two macros whose names find no index (GetMacroIndexByName's 0): 0 is never an
-- index, so neither text can be read: not listed (#196).
WoW.actions[3] = { kind = "macro", id = 8044, sub = "spell", text = "Gone1" }
WoW.actions[8] = { kind = "macro", id = 8044, sub = "spell", text = "Gone2" }
eq(#macroRows(), 0, "no index for either name: not listed, 0 never an index")
WoW.actions[8] = nil
-- No third value: the documented shape, the ID is the macro's index.
WoW.actions[3] = { kind = "macro", id = 7 }
mr = macroRows()
eq(mr[1] and mr[1].id, 8044, "no third value: the macro's index, its spell")
eq(mr[1] and mr[1].macro, "Shock", "  its name")
setBars()

-- Later: quiet until something new.
SR.Later()
check(not F.IsShown(), "Later closes it")
WoW.fire("SPELLS_CHANGED")
flush()
check(not F.IsShown(), "the same findings don't pop up again")
WoW.actions[14] = { kind = "spell", id = 8044 }
WoW.fire("SPELLS_CHANGED")
flush()
check(F.IsShown(), "a new one does")
WoW.actions[14] = nil
SR.Later()
WoW.macros[9] = { name = "Shock2", spell = 8044, body = "/cast Earth Shock(Rank 2)" }
WoW.actions[8] = { kind = "macro", id = 8044, sub = "spell", text = "Shock2" }
WoW.fire("SPELLS_CHANGED")
flush()
check(F.IsShown(), "a second macro of a spell already seen: new (#159)")
WoW.actions[8], WoW.macros[9] = nil, nil
SR.Later()
-- A macro replaced by another with the same index and spell: new (Codex on #188).
WoW.macros[7] = { name = "Bolt", spell = 8044, body = "/cast Earth Shock(Rank 2)" }
WoW.actions[3] = { kind = "macro", id = 8044, sub = "spell", text = "Bolt" }
WoW.fire("SPELLS_CHANGED")
flush()
check(F.IsShown(), "a macro replaced at the same index, same spell: new")
WoW.macros[7] = { name = "Shock", spell = 8044, body = "/cast Earth Shock(Rank 2)" }
WoW.actions[3] = { kind = "macro", id = 8044, sub = "spell", text = "Shock" }
SR.Later()

-- The debounce: a burst of events, one check.
local gen = SR.state.gen
for _ = 1, 5 do WoW.fire("LEARNED_SPELL_IN_SKILL_LINE", 8046, 1, false) end
eq(SR.state.gen, gen + 5, "each event bumps the generation")
local checks = 0
local realCheck = SR.Check
SR.Check = function(...) checks = checks + 1; return realCheck(...) end
flush()
eq(checks, 1, "  only the newest timer checks")
-- Slot events: only to settle a pending scan or refresh an open list.
checks = 0
WoW.fire("ACTIONBAR_SLOT_CHANGED", 1)
flush()
eq(checks, 0, "a slot change with nothing pending or shown: no check")
WoW.fire("SPELLS_CHANGED")
WoW.fire("ACTIONBAR_SLOT_CHANGED", 1)
WoW.fire("UPDATE_MACROS")
flush()
eq(checks, 1, "with a check pending, slot events push it back: still one")
-- The spec swap: the debounce and a second pass at 6 s.
checks = 0
WoW.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
WoW.flushTimers(SR.DEBOUNCE)
eq(checks, 1, "a spec swap: a check after the debounce")
WoW.flushTimers(SR.SWAP_SECOND_PASS)
eq(checks, 2, "  and a second pass, whatever the slot events do")
P.SetSetting("spellranks", "afterSpecSwap", false)
checks = 0
WoW.fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
flush()
eq(checks, 0, "  the option off: no check")
P.SetSetting("spellranks", "afterLearning", false)
WoW.fire("SPELLS_CHANGED")
flush()
eq(checks, 0, "learning with the option off: no check")
P.ResetSettings("spellranks")
SR.Check = realCheck

-- The class trainer: held until it closes; a profession trainer doesn't hold.
SR.state.seen = {}
WoW.fire("TRAINER_SHOW")
WoW.fire("SPELLS_CHANGED")
flush()
check(not F.IsShown(), "a class trainer open: held")
check(SR.state.waitTrainer, "  and remembered")
WoW.fire("TRAINER_CLOSED")
flush()
check(F.IsShown(), "it closes: the check runs")
SR.Later()
SR.state.seen = {}
WoW.tradeTrainer = true
WoW.fire("TRAINER_SHOW")
WoW.fire("SPELLS_CHANGED")
flush()
check(F.IsShown(), "a profession trainer doesn't hold it")
WoW.fire("TRAINER_CLOSED")
WoW.tradeTrainer = false
SR.Later()

-- Combat: held, then after.
SR.state.seen = {}
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED")
WoW.fire("SPELLS_CHANGED")
flush()
check(not F.IsShown(), "in combat: nothing shows")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
flush()
check(F.IsShown(), "after combat: it shows")
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED")
check(not F.IsShown(), "entering combat hides it")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
flush()
check(F.IsShown(), "  and it comes back after")
SR.Later()

-- The cast warning.
SR.state.seen = {}
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8045)
flush()
check(F.IsShown(), "a low rank cast that's on no bar: shown")
check(kinds(SR.state.rows):find("cast:8045>8046#0", 1, true), "  as a cast row")
SR.Later()
gen = SR.state.gen
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 8045)
eq(SR.state.gen, gen, "the same spell again: once per session")
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", 8044)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", WoW.Secret("spell"))
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", WoW.Secret("unit"), "Cast-5", 8044)
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-6", 8046)
eq(SR.state.gen, gen, "another unit, a secret ID or unit, the best rank: ignored")
eq(SR.state.casts[8044], nil, "  nothing queued")
check(not kinds(SR.Scan()):find("cast:8042", 1, true), "a low rank cast that is on a bar: just the bar row")
SR.state.casts[8042] = true
check(not kinds(SR.Scan()):find("cast:8042", 1, true), "  even when queued")
SR.state.casts[8042] = nil
SR.state.casts[8044] = true
check(not kinds(SR.Scan()):find("cast:8044", 1, true), "a low rank cast from a macro on a bar: just the macro row (#159)")
SR.state.casts[8044] = nil
P.SetSetting("spellranks", "warnCasts", false)
check(not kinds(SR.Scan()):find("cast:", 1, true), "casts off: no cast rows")
WoW.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", 8044)
eq(SR.state.casts[8044], nil, "  and nothing queued")
P.ResetSettings("spellranks")
SR.state.casts = {}

--------------------------------------------------------------------------------
-- Update all.
local function fresh()
    setBars()
    WoW.cursor, WoW.calls = nil, {}
    WoW.placeHook, WoW.placeForbidden, WoW.pickupSpellFails = nil, nil, nil
    SR.state.byHand, SR.state.forbidden = false, false
    newChat()
    return SR.Scan()
end
local function said(pattern)
    for _, l in ipairs(newChat()) do if l:find(pattern, 1, true) then return true end end
    return false
end

-- The clean run.
rows = fresh()
eq(SR.Update(rows), 3, "three buttons updated")
eq(WoW.actions[1].id, 8046, "slot 1: rank 4")
eq(WoW.actions[2].id, 8046, "slot 2: rank 4")
eq(WoW.actions[5].id, 529, "slot 5: Lightning Bolt 2")
eq(WoW.actions[3].kind, "macro", "the macro untouched")
eq(WoW.cursor, nil, "the cursor ends empty")
eq(calls("ClearCursor"), 3, "  each displaced old rank cleared (ours)")
check(said("3 action buttons updated to the highest rank."), "  and said")

-- Refusals before anything moves.
rows = fresh()
WoW.cursor = { bag = 0, slot = 1, id = 6948 }
eq(SR.Update(rows), 0, "something on the cursor: refused")
eq(WoW.actions[1].id, 8042, "  nothing changed")
eq(calls("ClearCursor"), 0, "  the player's cursor never cleared")
check(said("Put down what you are holding first."), "  and said")
rows = fresh()
WoW.combat = true
eq(SR.Update(rows), 0, "in combat: refused")
check(said("after combat"), "  and said")
WoW.combat = false
-- A slot changed since the scan: skipped.
rows = fresh()
WoW.actions[1] = { kind = "spell", id = 8045 }
eq(SR.Update(rows), 2, "a slot changed since the scan is skipped, the others updated")
eq(WoW.actions[1].id, 8045, "  that slot untouched")

-- The pickup fails.
rows = fresh()
WoW.pickupSpellFails = true
eq(SR.Update(rows), 0, "the pickup failing: nothing updated")
eq(calls("PlaceAction"), 0, "  nothing placed")
check(said("didn't let Glass Pearls pick up"), "  and said")

-- The client picks up another rank than asked (an automatic upgrade, say):
-- never placed, our spell cleared.
rows = fresh()
local realPickup = C_Spell.PickupSpell
C_Spell.PickupSpell = function(id) WoW.cursor = { kind = "spell", id = 8045 } end
eq(SR.Update(rows), 0, "the cursor holding another rank than asked: nothing updated")
eq(calls("PlaceAction"), 0, "  never placed")
eq(WoW.cursor, nil, "  that rank (ours) cleared")
C_Spell.PickupSpell = realPickup

-- PlaceAction forbidden: by hand for the session.
rows = fresh()
WoW.placeForbidden = true
eq(SR.Update(rows), 0, "PlaceAction forbidden: nothing updated")
eq(WoW.cursor, nil, "  our pickup cleared (a spell of the group)")
eq(WoW.actions[1].id, 8042, "  the slot as it was")
check(SR.state.byHand, "  by hand for the session")
check(said("drag Earth Shock (Rank 4) from your spellbook"), "  says how")
check(GP.failures["pearl spellranks update"] ~= nil, "  recorded")
WoW.placeForbidden = nil
eq(SR.Update(rows), 0, "by hand: Update all refuses after")
SR.state.byHand, SR.state.forbidden = false, false
WoW.fire("ADDON_ACTION_FORBIDDEN", "OtherAddon", "PlaceAction()")
check(not SR.state.forbidden, "another addon's forbidden action isn't ours")

-- Slot right, cursor holding something not ours: counted, cursor left, said.
rows = fresh()
WoW.placeHook = function(slot)
    WoW.actions[slot] = { kind = "spell", id = WoW.cursor.id }
    WoW.cursor = { kind = "macro", id = 9 }
    return true
end
eq(SR.Update({ rows[1] }), 1, "the slot reads as the best rank: counted, whatever the cursor holds")
eq(WoW.actions[1].id, 8046, "  slot 1 updated")
eq(WoW.cursor and WoW.cursor.kind, "macro", "  the macro on the cursor left alone")
eq(WoW.actions[2].id, 8042, "  the next button refused: the cursor isn't empty (the run stops)")
local text = table.concat(newChat(), "\n")
check(text:find("Something is on your cursor: put it down.", 1, true), "  and said")

-- The slot emptied, the old rank on the cursor: put back into the empty slot.
rows = fresh()
local first = true
WoW.placeHook = function(slot)
    if not first then return false end
    first = false
    WoW.actions[slot] = nil
    WoW.cursor = { kind = "spell", id = 8042 }
    return true
end
eq(SR.Update({ rows[1] }), 0, "the slot came back empty: not counted")
eq(WoW.actions[1] and WoW.actions[1].id, 8042, "  the old rank put back into the empty slot")
eq(WoW.cursor, nil, "  the cursor ends empty")
eq(WoW.actions[2].id, 8042, "  the run stopped: slot 2 untouched")
-- The slot emptied, something else on the cursor: nothing is put back.
rows = fresh()
WoW.placeHook = function(slot)
    WoW.actions[slot] = nil
    WoW.cursor = { bag = 0, slot = 1, id = 6948 }
    return true
end
eq(SR.Update({ rows[1] }), 0, "the slot emptied with an item on the cursor: not counted")
eq(calls("PlaceAction"), 1, "  only the old rank is ever put back: no second placement")
eq(WoW.cursor and WoW.cursor.id, 6948, "  the item left on the cursor")
check(said("Something is on your cursor: put it down."), "  and said")
-- The restore fails too: the old rank stays on the cursor, and it's said.
rows = fresh()
WoW.placeHook = function(slot)
    WoW.actions[slot] = nil
    WoW.cursor = { kind = "spell", id = 8042 }
    return true
end
eq(SR.Update({ rows[1] }), 0, "the restore failing: not counted")
eq(WoW.cursor and WoW.cursor.id, 8042, "  the old rank left on the cursor (never cleared)")
check(said("Earth Shock (Rank 1) is on your cursor: put it back on its button."), "  and the player told")
eq(calls("PlaceAction"), 2, "  one placement, one restore: no more")
-- Another action in the slot: never placed into.
rows = fresh()
WoW.placeHook = function(slot)
    WoW.actions[slot] = { kind = "item", id = 5 }
    WoW.cursor = { kind = "spell", id = 8042 }
    return true
end
eq(SR.Update({ rows[1] }), 0, "another action in the slot: not counted")
eq(calls("PlaceAction"), 1, "  never placed into (no restore over it)")
eq(WoW.actions[1].kind, "item", "  that action stays")
local lines = newChat()
local joined = table.concat(lines, "\n")
check(joined:find("Check this button", 1, true), "  the button flagged")
check(joined:find("is on your cursor", 1, true), "  and the old rank on the cursor said")
-- The slot unchanged (the client did nothing): our pickup cleared, stopped.
rows = fresh()
WoW.placeHook = function() return true end
eq(SR.Update({ rows[1] }), 0, "PlaceAction doing nothing: not counted")
eq(WoW.cursor, nil, "  our pickup cleared")
eq(WoW.actions[1].id, 8042, "  the slot as it was")
-- An unreadable cursor afterwards: left alone.
rows = fresh()
local realCursor = GetCursorInfo
WoW.placeHook = function(slot)
    WoW.actions[slot] = { kind = "spell", id = 8046 }
    WoW.cursor = { kind = "spell", id = 8042 }
    GetCursorInfo = function() return WoW.Secret("cursor") end
    return true
end
eq(SR.Update({ rows[1] }), 1, "the slot right, the cursor unreadable: counted once")
GetCursorInfo = realCursor
check(WoW.cursor ~= nil, "  the unreadable cursor never cleared")
WoW.cursor = nil
fresh()

--------------------------------------------------------------------------------
-- Keep, and the shared set cap.
rows = SR.Scan()
check(SR.Keep(rows[1]), "Keep")
check(SS.SetHas(SR.KEEP, 8042), "  the rank is on the kept list")
eq(SR.Judge(8042), nil, "  never judged low again")
check(not kinds(SR.Scan()):find("8042", 1, true), "  gone from the scan")
SS.SetRemove(SR.KEEP, 8042)
eq(SR.Judge(8042), 8046, "removed: listed again")
-- Fill the sets (with tombstones) to the shared cap: both features refuse cleanly.
local i = 0
while SS.Core.SetEntries(GP.db.sync) < SS.SET_MAX do
    i = i + 1
    SS.SetAdd(GP.BagsFull.KEEP, 100000 + i)
    if i % 2 == 0 then SS.SetRemove(GP.BagsFull.KEEP, 100000 + i) end
end
newChat()
local lightning
for _, r in ipairs(SR.Scan()) do if r.id == 403 then lightning = r end end
check(not SR.Keep(lightning), "the shared cap reached: Keep of a new rank refused")
check(said("The kept list is full"), "  and said")
eq(SR.Judge(403), 529, "  the rank still listed")
check(SR.Keep({ id = 8042 }), "a rank kept before (its entry kept as a tombstone) can be kept again")
SS.SetRemove(SR.KEEP, 8042)
local ok, why = SS.SetAdd(GP.BagsFull.KEEP, 999999)
check(not ok and why == "full", "the bags-full list refuses too")
local body = SS.Encode()
check(#body <= SS.BUDGET, "the full snapshot still fits its budget (" .. #body .. " B)")
SS.SetClear(GP.BagsFull.KEEP)

-- /gpearls ranks.
SR.Later()
WoW.actions = { [1] = { kind = "spell", id = 8046 } }
newChat()
SlashCmdList.GLASSPEARLS("ranks")
check(said("No low spell ranks on your action bars or in Click Casting."), "/gpearls ranks with nothing low: says so")
setBars()
SlashCmdList.GLASSPEARLS("ranks")
check(F.IsShown(), "  with something low: the popup, even if seen before")
SR.Later()
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED")
SlashCmdList.GLASSPEARLS("ranks")
check(said("checked after combat"), "  in combat: after combat")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
flush()
check(F.IsShown(), "  and it runs then")
SR.Later()

-- Closed on page 2, a new finding on page 1: it opens on page 1 (Codex follow-up on #13).
local realMax = F.MAX_ROWS
F.MAX_ROWS = 2
SR.state.seen = {}
SlashCmdList.GLASSPEARLS("ranks")
local pf = F._test.frame()
eq(pf.pageText:GetText(), "1/2", "three findings at two a page: page 1 of 2")
pf.next:GetScript("OnClick")(pf.next)
eq(pf.rows[1].entry.id, 403, "  page 2: Lightning Bolt")
SR.Later()
WoW.actions[14] = { kind = "spell", id = 8044 }
WoW.fire("SPELLS_CHANGED")
flush()
check(F.IsShown(), "a new finding pops up")
eq(pf.pageText:GetText(), "1/2", "  on page 1, where it sorts (four findings, two pages)")
eq(pf.rows[2].entry.id, 8044, "  and it is shown")
eq(pf.rows[2].entry.kind, "bar", "  (the new bar row)")
SR.Later()
-- A new finding that sorts onto page 2: it opens there, not on page 1.
WoW.macros[8] = { name = "Bolt", spell = 403, body = "/cast Lightning Bolt(Rank 1)" }
WoW.actions[15] = { kind = "macro", id = 8 }
WoW.fire("SPELLS_CHANGED")
flush()
eq(pf.pageText:GetText(), "3/3", "a new finding fifth: the popup opens on its page")
eq(pf.rows[1].entry.kind .. ":" .. pf.rows[1].entry.id, "macro:403", "  showing it")
WoW.actions[14], WoW.actions[15], WoW.macros[8] = nil, nil, nil
F.MAX_ROWS = realMax
SR.Later()

-- Switched off, the manual checks refuse too (Codex review of #13).
P.Set("spellranks", false)
newChat()
SlashCmdList.GLASSPEARLS("ranks")
check(not F.IsShown(), "off: /gpearls ranks shows nothing")
check(said("Low spell ranks is off"), "  and says it's off")
SR.CheckNow()
check(not F.IsShown(), "  nor the panel's Check now")
SR.Check("button")
check(not F.IsShown(), "  nor a direct check")
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED")
SlashCmdList.GLASSPEARLS("ranks")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
flush()
check(not F.IsShown(), "  nor after combat")
P.Set("spellranks", true)
flush()
SR.Later()

-- Switched off: hidden, nothing scheduled, events ignored.
SlashCmdList.GLASSPEARLS("ranks")
check(F.IsShown(), "shown before switching off")
P.Set("spellranks", false)
check(not F.IsShown(), "off: hidden")
SR.state.seen = {}
WoW.fire("SPELLS_CHANGED")
WoW.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
flush()
check(not F.IsShown(), "  and events do nothing")
P.Set("spellranks", true)
flush()
check(F.IsShown(), "back on: it checks again")

done("test_spellranks")
