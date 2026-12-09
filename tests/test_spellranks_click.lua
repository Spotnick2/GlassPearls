-- Low spell ranks in Click Casting (#156): the rows read from
-- C_ClickBindings.GetProfileInfo (spell bindings only, known data only), the
-- update in one SetProfileByInfo of the whole profile as read with the low
-- entries raised, its readback, and the guards: Blizzard's own window open
-- (or unreadable; a plain nil is the frame never loaded), the cursor, a bar
-- pass that stopped, a refused bar change earlier (bars by hand, bindings
-- still), combat, a profile changed since the scan or not fully readable.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

-- A shaman who knows Earth Shock to rank 4 and Lightning Bolt to rank 2.
for _, id in ipairs({ 8042, 8044, 8045, 8046 }) do WoW.spells[id] = { name = "Earth Shock" } end
for _, id in ipairs({ 403, 529, 548 }) do WoW.spells[id] = { name = "Lightning Bolt" } end
for _, id in ipairs({ 8042, 8044, 8045, 8046, 403, 529 }) do WoW.known[id] = true end

local SHIFT = 3
local function profile()
    return {
        { type = 3, actionID = 1, button = "LeftButton", modifiers = 0 },         -- target (Interaction)
        { type = 1, actionID = 8042, button = "LeftButton", modifiers = SHIFT },  -- Earth Shock 1
        { type = 2, actionID = 8042, button = "MiddleButton", modifiers = 0 },    -- a macro whose index reads as a low rank
        { type = 1, actionID = 403, button = "RightButton", modifiers = SHIFT },  -- Lightning Bolt 1
        { type = 1, actionID = 8046, button = "Button4", modifiers = 0 },         -- Earth Shock 4: the best
        { type = 3, actionID = 2, button = "RightButton", modifiers = 0 },        -- menu (Interaction)
    }
end
WoW.actions = {}
WoW.clickProfile = profile()

local GP = loadAddon()
local SR, P, SS, F = GP.SpellRanks, GP.Pearls, GP.SettingsSync, GP.SpellRanksFrame
local function kinds(rows)
    local t = {}
    for _, r in ipairs(rows) do
        local b = {}
        for _, x in ipairs(r.bindings or {}) do b[#b + 1] = x.modifiers .. "+" .. x.button end
        t[#t + 1] = r.kind .. ":" .. r.id .. ">" .. r.best .. (#b > 0 and ("[" .. table.concat(b, ",") .. "]") or "")
    end
    return table.concat(t, " ")
end
local function calls(name)
    local n = 0
    for _, c in ipairs(WoW.calls) do if c[1] == name then n = n + 1 end end
    return n
end
local function said(pattern)
    for _, l in ipairs(newChat()) do if l:find(pattern, 1, true) then return true end end
    return false
end
local function ids()
    local t = {}
    for _, b in ipairs(WoW.clickProfile) do t[#t + 1] = b.type .. ":" .. b.actionID end
    return table.concat(t, " ")
end
local ORIGINAL = "3:1 1:8042 2:8042 1:403 1:8046 3:2"
local function fresh(p)
    WoW.actions = {}
    WoW.clickProfile = p or profile()
    WoW.clickMode, WoW.clickSet = nil, nil
    WoW.cursor, WoW.calls = nil, {}
    WoW.placeHook, WoW.placeForbidden, WoW.pickupSpellFails = nil, nil, nil
    SR.state.byHand, SR.state.forbidden = false, false
    SR.state.casts = {}
    newChat()
    return SR.Scan()
end

--------------------------------------------------------------------------------
-- The scan.

local rows = fresh()
eq(kinds(rows), "click:8042>8046[3+LeftButton] click:403>529[3+RightButton]",
    "two low spell bindings; interactions, the macro and the best rank aren't listed")
eq(F.RowNote(rows[1]), "in Click Casting", "the row says where")
WoW.clickProfile[#WoW.clickProfile + 1] = { type = 1, actionID = 8042, button = "LeftButton", modifiers = 2 }
eq(kinds(SR.Scan()), "click:8042>8046[3+LeftButton,2+LeftButton] click:403>529[3+RightButton]",
    "one spell on two combinations: one row, both")
fresh()
SS.SetAdd(SR.KEEP, 8042)
eq(kinds(SR.Scan()), "click:403>529[3+RightButton]", "a kept rank: not listed")
SS.SetRemove(SR.KEEP, 8042)
WoW.clickProfile[2].actionID = WoW.Secret("actionID")
eq(kinds(SR.Scan()), "click:403>529[3+RightButton]", "a secret field: that entry gives no row, the others do")
WoW.clickProfile[2] = WoW.Secret("entry")
eq(kinds(SR.Scan()), "click:403>529[3+RightButton]", "a secret entry: likewise")
fresh()
WoW.clickProfile = WoW.Secret("profile")
eq(kinds(SR.Scan()), "", "a secret profile: no row, nothing thrown")
WoW.clickProfile = "throw"
eq(kinds(SR.Scan()), "", "a profile read that throws: no row")
fresh()
local spellType = Enum.ClickBindingType.Spell
Enum.ClickBindingType.Spell = nil
eq(kinds(SR.Scan()), "", "no Enum.ClickBindingType.Spell: no row")
Enum.ClickBindingType.Spell = spellType
do
    local real = C_ClickBindings
    C_ClickBindings = nil
    eq(kinds(SR.Scan()), "", "no C_ClickBindings: no row")
    C_ClickBindings = real
end
-- A low rank cast through a binding: the binding's row, not a cast row.
fresh()
SR.state.casts[8042] = true
eq(kinds(SR.Scan()), "click:8042>8046[3+LeftButton] click:403>529[3+RightButton]",
    "a low rank cast from Click Casting: just its row")
SR.state.casts = {}

--------------------------------------------------------------------------------
-- The update.

rows = fresh()
eq(SR.Update(rows), 2, "both bindings updated")
eq(ids(), "3:1 1:8046 2:8042 1:529 1:8046 3:2", "the low spells raised; interactions, the macro and the best kept")
eq(calls("SetProfileByInfo"), 1, "  one write for both rows")
local sent = WoW.calls[#WoW.calls][2]
eq(#sent, 6, "  the whole profile sent")
eq(sent[1].button .. sent[1].modifiers .. sent[3].button .. sent[3].type, "LeftButton0MiddleButton2",
    "  every field kept as read")
check(said("2 Click Casting bindings updated to the highest rank."), "  and said")

rows = fresh()
eq(SR.Update({ rows[2] }), 1, "a row's own Update: that row alone")
eq(ids(), "3:1 1:8042 2:8042 1:529 1:8046 3:2", "  only Lightning Bolt raised")
check(said("1 Click Casting binding updated to the highest rank."), "  and said")

-- Blizzard's window (Codex on #156: a plain nil is the frame never loaded).
rows = fresh()
WoW.clickMode = true
eq(SR.Update(rows), 0, "Click Casting's window open: refused")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
check(said("Close Click Casting first"), "  and said")
rows = fresh()
WoW.clickMode = false
eq(SR.Update(rows), 2, "the window plainly closed: updated")
for i, mode in ipairs({ "throw", WoW.Secret("mode"), "yes" }) do
    rows = fresh()
    WoW.clickMode = mode
    eq(SR.Update(rows), 0, "the window can't be told (case " .. i .. "): refused")
    eq(calls("SetProfileByInfo"), 0, "  nothing written")
    check(said("Couldn't tell whether Click Casting is open"), "  and said")
end
do
    rows = fresh()
    local real = InClickBindingMode
    InClickBindingMode = nil
    eq(SR.Update(rows), 0, "no InClickBindingMode: refused")
    InClickBindingMode = real
end

-- The profile again at the click.
rows = fresh()
WoW.clickProfile[2].modifiers = 2   -- rebound to Ctrl + Left since the scan
eq(SR.Update({ rows[1] }), 0, "the binding moved to another combination since the scan: no write")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
check(said("Click Casting changed since the check"), "  and said (our review)")
rows = fresh()
WoW.clickProfile[2].type = 2        -- turned into a macro since the scan
eq(SR.Update({ rows[1] }), 0, "the binding became a macro: no write")
rows = fresh()
WoW.clickProfile[2].actionID = 8046
eq(SR.Update({ rows[1] }), 0, "already the best: no write")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
rows = fresh()
WoW.clickProfile[6].button = WoW.Secret("button")   -- an entry the row doesn't touch
eq(SR.Update(rows), 0, "any entry unreadable: the whole profile can't be copied, no write")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
check(said("Couldn't read your Click Casting bindings."), "  and said")
rows = fresh()
WoW.known[8046], WoW.known[8045] = nil, nil
eq(SR.Update({ rows[1] }), 1, "the best now read fresh: rank 2")
eq(ids(), "3:1 1:8044 2:8042 1:403 1:8046 3:2", "  rank 2 written")
WoW.known[8046], WoW.known[8045] = true, true

-- The readback.
rows = fresh()
WoW.clickSet = "ignore"
eq(SR.Update(rows), 0, "the client didn't take it: 0")
check(said("Click Casting didn't take the change: set Earth Shock (Rank 4) there by hand (/cc)."), "  and said")
rows = fresh()
WoW.clickSet = "throw"
eq(SR.Update(rows), 0, "a write that throws: 0")
check(said("Click Casting didn't take the change"), "  and said")
check(GP.failures["pearl spellranks clickcasting"] ~= nil, "  recorded")

do
    rows = fresh()
    local real = C_ClickBindings.SetProfileByInfo
    C_ClickBindings.SetProfileByInfo = function(info)
        real(info)
        WoW.clickProfile = "throw"   -- written, then the read back fails
    end
    eq(SR.Update(rows), 0, "a readback that can't be read: 0")
    check(said("Couldn't read Click Casting back after the change"), "  said as unchecked (our review)")
    C_ClickBindings.SetProfileByInfo = real
end

-- The row's key names its combinations: another binding of a spell seen is new.
rows = fresh()
local k1 = rows[1].key
WoW.clickProfile[#WoW.clickProfile + 1] = { type = 1, actionID = 8042, button = "Button5", modifiers = 0 }
local k2 = SR.Scan()[1].key
check(k1 ~= k2, "another combination of a listed spell: a new key (our review)")

-- Combat.
rows = fresh()
WoW.combat = true
eq(SR.Update(rows), 0, "in combat: refused")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
WoW.combat = false

--------------------------------------------------------------------------------
-- With bar rows (Codex on #156, F1 and F3).

local function withBar()
    local r = fresh()
    WoW.actions[1] = { kind = "spell", id = 8042 }
    return SR.Scan()
end
rows = withBar()
eq(kinds(rows), "bar:8042>8046 click:8042>8046[3+LeftButton] click:403>529[3+RightButton]", "a bar row and the bindings")
eq(SR.Update(rows), 3, "a clean bar pass, then the bindings")
eq(WoW.actions[1].id, 8046, "  the button")
eq(ids(), "3:1 1:8046 2:8042 1:529 1:8046 3:2", "  and the bindings")
local chat = newChat()
check(#chat >= 2, "  both counts said")

rows = withBar()
WoW.placeHook = function() return true end   -- the placement leaves the old rank: the pass stops
eq(SR.Update(rows), 0, "the bar pass stopped: no binding written")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
eq(WoW.cursor, nil, "  the cursor left empty")

rows = withBar()
WoW.placeHook = function(slot)
    WoW.actions[slot] = { kind = "spell", id = 8046 }
    WoW.cursor = { bag = 0, slot = 1, id = 6948 }   -- something else ends on the cursor
    return true
end
eq(SR.Update(rows), 1, "the button updated, something left on the cursor: the button counts")
eq(calls("SetProfileByInfo"), 0, "  no binding written")
eq(WoW.cursor and WoW.cursor.id, 6948, "  the cursor left alone")
local lines = newChat()
local put, some = 0, 0
for _, l in ipairs(lines) do
    if l:find("Put down what you are holding first.", 1, true) then put = put + 1 end
    if l:find("Something is on your cursor: put it down.", 1, true) then some = some + 1 end
end
eq(some, 1, "  the button's cursor line, once")
eq(put, 0, "  and not the bindings' as well")

rows = fresh()
WoW.cursor = { bag = 0, slot = 1, id = 6948 }
eq(SR.Update(rows), 0, "bindings only, something on the cursor: refused")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
check(said("Put down what you are holding first."), "  and said")

rows = withBar()
SR.state.byHand = true
eq(SR.Update(rows), 2, "a refused bar change earlier: the bindings still update")
eq(WoW.actions[1].id, 8042, "  the button left to the player")
check(said("The game refused a change earlier"), "  and said")
rows = fresh()
SR.state.byHand = true
eq(SR.Update(rows), 2, "bindings only, by hand for bars: updated")
check(not said("The game refused a change earlier"), "  and the bars' line not said")

rows = withBar()
WoW.placeForbidden = true
eq(SR.Update(rows), 0, "a bar refused in this click: no binding written")
eq(calls("SetProfileByInfo"), 0, "  nothing written")
check(SR.state.byHand, "  bars by hand from now on")

--------------------------------------------------------------------------------
-- The spellbook's button and the popup.

fresh()
eq(SR.UpdateNow(), 2, "Update ranks: the bindings updated")
eq(ids(), "3:1 1:8046 2:8042 1:529 1:8046 3:2", "  written")
check(not F.IsShown(), "  nothing left: no popup")
check(not said("No low spell ranks"), "  and not 'nothing low'")

rows = fresh()
F.Show(rows, { byHand = true })
local fr = _G[F.NAME]
check(fr.rows[1].update:IsShown() and fr.rows[1].update:IsEnabled(), "a binding row: Update, enabled even by hand")
check(fr.update:IsShown() and fr.update:IsEnabled(), "  Update all too")
check(fr.sub:GetText():find("Click Casting", 1, true) ~= nil, "  the line names Click Casting")
rows = withBar()
F.Show(rows, { byHand = true })
check(not fr.rows[1].update:IsEnabled(), "by hand: the bar row's Update disabled")
check(fr.rows[2].update:IsEnabled(), "  the binding's enabled")
check(fr.update:IsEnabled(), "  Update all enabled for the bindings")
check(fr.sub:GetText():find("Update still does Click Casting", 1, true) ~= nil, "  the line says so (our review)")
F.Show(rows, {})
check(fr.sub:GetText():find("action buttons and Click Casting", 1, true) ~= nil, "both kinds: both named")
F.Hide()

done("test_spellranks_click")
