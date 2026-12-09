-- The bags-full helper's one list (#194, replacing #101's white alternative):
-- greys and, with whiteAlt, white food, drink and items with a use, cheapest
-- first by whole-stack value (a grey first on a tie), the cheapest
-- preselected, the arrows for another. What may be offered (Bags.Eligible's
-- opts.uses under the grey scope), the white arm, the click acting only on the
-- stack a fresh decision picks, the arm bound to the whole stack, the resets
-- (a new loot window, a new make-room session, settings and sync), uncached
-- items asked for once per session, not worth it, the window, /gpearls cheapest.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local BF, Bags, Frame, SS, P = GP.BagsFull, GP.Bags, GP.BagsFullFrame, GP.SettingsSync, GP.Pearls
local function tick() WoW.flushTimers(0) end

local ITEMS = {
    [1] = { name = "Grey Junk", price = 50, quality = 0, maxStack = 1 },
    [2] = { name = "Cheap Grey", price = 6, quality = 0, maxStack = 1 },
    [10] = { name = "Ring", price = 620, quality = 2, maxStack = 1, classID = 4 },
    [13] = { name = "Tooth", price = 1, quality = 0, maxStack = 1 },
    [20] = { name = "Fresh Gustberry Bread", price = 2, quality = 1, maxStack = 20, classID = 0, subclassID = 5, spell = true },
    [21] = { name = "Tough Jerky", price = 1, quality = 1, maxStack = 20, classID = 0, subclassID = 5, spell = true },
    [24] = { name = "Linen Cloth", price = 13, quality = 1, maxStack = 20, classID = 7, subclassID = 5 },
    [30] = { name = "Green Filler", price = 500, quality = 2, maxStack = 1, classID = 4 },
    [41] = { name = "Ruined Pelt", price = 4, quality = 0, maxStack = 1, classID = 7 },
}

-- Full bags (one slot per entry: an id, or { id, count }), a loot row that
-- doesn't fit (the ring unless told), the settings at their defaults.
local function setup(slots, loot, lootOpts)
    BF._test.reset()
    WoW.resetBags()
    for id, it in pairs(ITEMS) do
        local c = {}
        for k, v in pairs(it) do c[k] = v end
        WoW.items[id] = c
    end
    local items = {}
    for i, s in ipairs(slots) do items[i] = type(s) == "table" and s or { id = s } end
    WoW.bags[0] = { size = #slots, items = items }
    P.ResetSettings("bagsfull")
    SS.SetClear(BF.KEEP)
    BF._test.reset()
    WoW.openLoot({ { id = loot or 10, qty = 1, isQuest = lootOpts and lootOpts.isQuest } })
    tick()
    return BF.view
end
local function f() return Frame._test.frame() end
local function ids(v)
    local t = {}
    for _, c in ipairs(v.candidates) do t[#t + 1] = c.id .. "=" .. c.value end
    return table.concat(t, ",")
end

--------------------------------------------------------------------------------
-- What may be offered: Bags.Eligible with opts.uses, under the grey scope.

local function elig(id, it, uses, before, extra)
    WoW.resetBags()
    WoW.items[id] = it
    WoW.bags[0] = { size = 1, items = { [1] = { id = id } } }
    if before then before(WoW.bags[0].items[1]) end
    local opts = { scope = "grey", uses = uses, setItems = {}, tools = GP.ToolItems,
                   keep = function(x) return SS.SetHas(BF.KEEP, x) end }
    for k, v in pairs(extra or {}) do opts[k] = v end
    return Bags.Eligible(Bags.Slot(0, 1), opts)
end
local function bread() return { name = "Bread", price = 2, quality = 1, classID = 0, subclassID = 5, spell = true } end

check(elig(99, bread(), true) ~= nil, "uses: a white consumable may be offered")
eq(select(2, elig(99, bread(), nil)), "quality", "  without uses, grey scope: refused")
eq(select(2, elig(99, bread(), nil, nil, { scope = "white" })), "a consumable", "  without uses, white scope: refused as a consumable")
local potion = { name = "Trinket Thing", price = 9, quality = 1, classID = 7, subclassID = 5, spell = true }
check(elig(99, potion, true) ~= nil, "uses: a white item with a use may be offered")
eq(select(2, elig(99, potion, nil, nil, { scope = "white" })), "it has a use", "  without uses, white scope: refused for its use")
eq(select(2, elig(99, { name = "Linen", price = 2, quality = 1, classID = 7, subclassID = 5 }, true)),
    "quality", "uses, grey scope: a plain white (no use) isn't offered")
check(elig(99, { name = "Linen", price = 2, quality = 1, classID = 7, subclassID = 5 }, true, nil, { scope = "white" }) ~= nil,
    "  the white scope offers it")
eq(select(2, elig(99, { name = "Egg", price = 2, quality = 1, classID = 15, subclassID = 2, spell = true }, true)),
    "a companion", "uses: never a companion")
eq(select(2, elig(99, { name = "Reins", price = 2, quality = 1, classID = 15, subclassID = 5, spell = true }, true)),
    "a mount", "uses: never a mount")
for _, class in ipairs({ 15, 2, 7 }) do
    eq(select(2, elig(99, { name = "X", price = 2, quality = 1, classID = class, subclassID = WoW.Secret("subclass"), spell = true }, true)),
        "unknown subclass", "uses: a secret subclass refuses (class " .. class .. ")")
end
eq(select(2, elig(99, { name = "Pole", price = 2, quality = 1, classID = 2, subclassID = 20, spell = true }, true)),
    "a fishing pole", "uses: never a fishing pole")
for class, why in pairs(Bags.NEVER_CLASSES) do
    eq(select(2, elig(99, { name = "X", price = 2, quality = 1, classID = class, subclassID = 0, spell = true }, true)),
        why, "uses: never " .. why)
end
eq(select(2, elig(2901, { name = "Mining Pick", price = 20, quality = 1, classID = 2, subclassID = 0, spell = true }, true)),
    "a tool", "uses: never a tool")
eq(select(2, elig(99, bread(), true, function() WoW.quest["0:1"] = { isQuestItem = true } end)),
    "a quest item", "uses: never a quest item")
eq(select(2, elig(99, bread(), true, nil, { setItems = { [99] = true } })), "in an equipment set", "uses: never a set item")
SS.SetAdd(BF.KEEP, 99)
eq(select(2, elig(99, bread(), true)), "kept", "uses: never the never-suggest list")
SS.SetClear(BF.KEEP)
eq(select(2, elig(99, bread(), true, function(s) s.refundable = true end)), "refundable", "uses: never a refundable purchase")
eq(select(2, elig(99, bread(), true, function(s) s.lockSecret = true end)), "unknown lock", "uses: never an unreadable lock")
eq(select(2, elig(99, bread(), true, function(s) s.quality = 1; WoW.items[99] = nil end)), "not cached",
    "uses: never an uncached item")

--------------------------------------------------------------------------------
-- One list, cheapest first.

local v = setup({ 1, { id = 20, count = 2 }, 30 })
eq(ids(v), "20=4,1=50", "the bread (2 x 2c) and the grey (50c), cheapest first")
eq(v.candidate.id, 20, "  the bread is preselected")
eq(f().out.name:GetText(), "Fresh Gustberry Bread", "  the card shows it")
eq(f().counter:GetText(), "1/2", "  the counter: 1 of 2")
check(f().prev:IsShown() and f().next:IsShown() and f().prev:IsEnabled(), "  the arrows browse")
BF.NextCandidate(1)
eq(BF.view.candidate.id, 1, "> : the grey")
eq(f().counter:GetText(), "2/2", "  2 of 2")
BF.NextCandidate(1)
eq(BF.view.candidate.id, 20, "  > again: back to the bread")

v = setup({ 1, { id = 20, count = 25 }, 30 })
eq(ids(v), "1=50,20=50", "a tie (50c of bread, 50c of grey): the grey first")
v = setup({ 1, { id = 20, count = 30 }, 30 })
eq(ids(v), "1=50,20=60", "dearer bread (60c): after the grey")

setup({ 1, { id = 20, count = 2 }, 30 })
P.SetSetting("bagsfull", "whiteAlt", false)
eq(ids(BF.view), "1=50", "whiteAlt off: no bread")
P.SetSetting("bagsfull", "whiteAlt", true)
eq(ids(BF.view), "20=4,1=50", "  on again: back, first")
v = setup({ 30, { id = 24, count = 1 }, 30 })
eq(#v.candidates, 0, "grey scope: plain white cloth isn't offered")
P.SetSetting("bagsfull", "scope", "white")
eq(ids(BF.view), "24=13", "  the white scope offers it")

--------------------------------------------------------------------------------
-- The white arm: a white needs a second click, a grey doesn't.

setup({ 1, { id = 20, count = 2 }, 30 })
eq(BF.Destroy(), "armed", "the bread: the first click arms")
eq(f().button:GetText(), "Click again to destroy", "  the button says so")
eq(WoW.calledCount("DeleteCursorItem"), 0, "  nothing deleted")
eq(BF.Destroy(), "destroyed", "  the second destroys")
eq(WoW.bags[0].items[2], nil, "  the bread's slot")
check(WoW.bags[0].items[1] ~= nil, "  the grey stays")
setup({ 1, 2, 30 })
eq(BF.Destroy(), "destroyed", "a grey: one click")
eq(WoW.bags[0].items[2], nil, "  the cheap grey")

--------------------------------------------------------------------------------
-- The click acts only on the stack a fresh decision picks (Codex on #194).

-- A cheaper stack appears unseen: the shown grey is still in the list, but
-- no longer the pick.
setup({ 1, 2, 30 })
eq(BF.view.candidate.id, 2, "the cheap grey (6c) shown")
WoW.bags[0].items[3] = { id = 21 }   -- Tough Jerky, 1c
eq(BF.Destroy(), "changed", "a cheaper jerky appeared before a refresh: refused")
eq(WoW.calledCount("PickupContainerItem"), 0, "  nothing picked up")
eq(BF.view.candidate.id, 21, "  the window now shows the jerky")
eq(BF.Destroy(), "armed", "  a click on it arms, never destroys at once")
-- The same item in another, cheaper stack.
setup({ 1, { id = 20, count = 2 }, 30 })
eq(BF.Destroy(), "armed", "the bread (2): armed")
WoW.bags[0].items[3] = { id = 20, count = 1 }
eq(BF.Destroy(), "changed", "  a cheaper stack of bread appeared unseen: refused")
eq(WoW.calledCount("PickupContainerItem"), 0, "  nothing picked up")
eq(BF.view.candidate.slot, 3, "  the window shows the new stack")
-- A dearer item appears unseen: the shown one is still the pick.
setup({ 2, 30, 30 })
WoW.bags[0].items[2] = { id = 1 }
eq(BF.Destroy(), "destroyed", "a dearer grey appeared unseen: the shown cheap grey goes")
eq(WoW.bags[0].items[1], nil, "  the cheap grey")
eq(WoW.bags[0].items[2].id, 1, "  the dearer one stays")
-- The browsed one stays the pick while nothing changes.
setup({ 1, 2, 30 })
BF.NextCandidate(1)
eq(BF.Destroy(), "destroyed", "browsed to the second: it goes")
eq(WoW.bags[0].items[1], nil, "  the grey junk")
-- A browsed-to stack stays shown when a re-sort moves it (review of #194).
setup({ 1, 2, 30 })
BF.NextCandidate(1)
eq(BF.view.candidate.id, 1, "browsed to the grey junk (2nd)")
WoW.bags[0].items[3] = { id = 21 }   -- Tough Jerky, 1c: now first in the list
BF.Evaluate()
eq(BF.view.candidate.id, 1, "  a cheaper jerky arrived: still the grey junk")
eq(BF.state.choice.index, 3, "  at its new place in the list")
eq(Frame._test.frame().counter:GetText(), "3/3", "  the counter follows")
eq(BF.Destroy(), "destroyed", "  a click destroys the grey junk")
eq(WoW.bags[0].items[1], nil, "  the grey junk")
check(WoW.bags[0].items[3] ~= nil, "  never the jerky")
setup({ 1, 2, 30 })
BF.NextCandidate(1)
WoW.bags[0].items[3] = { id = 21 }
eq(BF.Destroy(), "destroyed", "the same, with no redraw before the click: the browsed grey junk goes")
eq(WoW.bags[0].items[1], nil, "  the grey junk")
setup({ 1, 2, 30 })
BF.NextCandidate(1)
WoW.bags[0].items[1] = { id = 30 }   -- the browsed stack is gone
BF.Evaluate()
eq(BF.view.candidate.id, 2, "the browsed stack gone: back to the cheapest")
eq(BF.state.choice.pick, nil, "  the pick is dropped")
WoW.bags[0].items[3] = { id = 21 }
BF.Evaluate()
eq(BF.view.candidate.id, 21, "  and the card follows the cheapest again")
setup({ 1, 2, 30 })
BF.NextCandidate(1)
BF.NextCandidate(-1)
WoW.bags[0].items[3] = { id = 21 }
BF.Evaluate()
eq(BF.view.candidate.id, 2, "browsed back to the first: that stack is the pick, not the cheapest")
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 10, qty = 1 } }); tick()
eq(BF.view.candidate.id, 21, "a new loot window: the cheapest again")

-- The loot's value changes unseen.
setup({ 1, 2, 30 })
WoW.items[10].price = 700
eq(BF.Destroy(), "changed", "the loot's value changed before a refresh: refused")
eq(WoW.calledCount("PickupContainerItem"), 0, "  nothing picked up")

-- An armed stack whose value or link changes.
setup({ 1, { id = 24, count = 1 }, 30 })
P.SetSetting("bagsfull", "scope", "white")
P.SetSetting("bagsfull", "whiteAlt", false)
eq(BF.view.candidate.id, 24, "white scope, by value: the linen first")
eq(BF.Destroy(), "armed", "  armed")
WoW.items[24].price = 14
BF.Evaluate()
eq(BF.view.candidate.value, 14, "its value changed and the window redrew")
check(not BF.ArmedFor(BF.view), "  the old arm doesn't count")
eq(BF.Destroy(), "armed", "  a click arms again, never destroys")
eq(WoW.calledCount("DeleteCursorItem"), 0, "  nothing deleted")
WoW.items[24].price = 15
eq(BF.Destroy(), "changed", "its value changed before a redraw: refused")
eq(WoW.calledCount("PickupContainerItem"), 0, "  nothing picked up")
eq(BF.Destroy(), "armed", "  then a click arms")
WoW.items[24].name = "Linen Cloth of Renown"
BF.Evaluate()
eq(BF.Destroy(), "armed", "its link changed and the window redrew: a click arms again")
eq(WoW.calledCount("DeleteCursorItem"), 0, "  nothing deleted")

--------------------------------------------------------------------------------
-- The resets.

setup({ 1, 2, 30 })
BF.NextCandidate(1)
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 10, qty = 1 } }); tick()
eq(BF.state.choice.index, 1, "a new loot window: the cheapest again")

-- Make room: a new session starts from the cheapest; another error within it keeps the pick.
setup({ 1, 2, 30 })
WoW.closeLoot(); tick()
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full."); tick()
eq(BF.view.mode, "room", "make room")
BF.NextCandidate(1)
eq(BF.state.choice.index, 2, "  browsed to the second")
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full."); tick()
eq(BF.state.choice.index, 2, "  another error in the same session keeps it")
BF.Dismiss()
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full."); tick()
eq(BF.state.choice.index, 1, "  dismissed, then a new error: the cheapest again (Codex on #194)")
BF.NextCandidate(1)
WoW.now = (WoW.now or 0) + BF.MAKE_ROOM_SECONDS + 1
WoW.fire("UI_ERROR_MESSAGE", 3, "Inventory is full."); tick()
eq(BF.state.choice.index, 1, "  an error after the session ran out: the cheapest again")
BF.Dismiss()

setup({ 1, { id = 20, count = 2 }, 30 })
eq(BF.Destroy(), "armed", "the bread armed")
P.SetSetting("bagsfull", "whiteAlt", false)
eq(BF.state.armed, nil, "whiteAlt off: the arm is dropped")
-- Through settings sync, with no evaluation in between.
setup({ 1, { id = 20, count = 2 }, 30 })
eq(BF.Destroy(), "armed", "armed again")
local AS, hi = GP.AccountSync, GetServerTime() + 1000
AS._test.dispatch("ST\n" .. table.concat({ "GPS1",
    "V\tbagsfull.whiteAlt\t" .. hi .. "\tPlayer-1-BBB\t1\tb0" }, "\n"),
    { name = "Alt", guid = "Player-1-BBB" }, 1)
eq(P.Setting("bagsfull", "whiteAlt"), false, "a received whiteAlt off is applied")
eq(BF.state.armed, nil, "  the arm is dropped")
eq(ids(BF.view), "1=50", "  and the bread is offered no more")

setup({ 1, { id = 20, count = 2 }, 30 })
check(BF.Never(BF.view.candidate), "the X on the bread")
check(SS.SetHas(BF.KEEP, 20), "  puts it on the never-suggest list")
eq(ids(BF.view), "1=50", "  and it's offered no more")

--------------------------------------------------------------------------------
-- Uncached items: asked for once per item and session, then decided again.

local function requests(id)
    local n = 0
    for _, c in ipairs(WoW.calls) do if c[1] == "RequestLoadItemDataByID" and c[2] == id then n = n + 1 end end
    return n
end
WoW.calls = {}
setup({ 1, { id = 21, count = 1, quality = 1 }, 30 })
WoW.items[21] = nil
WoW.calls = {}
BF.Evaluate()
eq(ids(BF.view), "1=50", "an uncached jerky: not offered")
eq(requests(21), 1, "  its info is asked for")
BF.Evaluate(); BF.Evaluate()
eq(requests(21), 1, "  once a session")
WoW.items[21] = { name = "Tough Jerky", price = 1, quality = 1, maxStack = 20, classID = 0, subclassID = 5, spell = true }
WoW.fire("GET_ITEM_INFO_RECEIVED", 21, true); tick()
eq(ids(BF.view), "21=1,1=50", "  the info arrives: decided again, the jerky first")
WoW.items[21] = nil
WoW.closeLoot(); tick()
WoW.openLoot({ { id = 10, qty = 1 } }); tick()
eq(requests(21), 2, "  a new loot window asks again")

-- Codex on #195: the slot's quality is optional; an uncached stack without one
-- is asked for too, and offered once its data loads.
local JERKY = { name = "Tough Jerky", price = 1, quality = 1, maxStack = 20, classID = 0, subclassID = 5, spell = true }
WoW.closeLoot(); tick()
setup({ 1, { id = 21, count = 1, noQuality = true }, 30 })
WoW.items[21] = nil
WoW.calls = {}
BF.Evaluate()
eq(ids(BF.view), "1=50", "no slot quality, uncached: not offered")
eq(requests(21), 1, "  its info is asked for")
WoW.items[21] = JERKY
WoW.fire("ITEM_DATA_LOAD_RESULT", 21, true); tick()
eq(ids(BF.view), "21=1,1=50", "  ITEM_DATA_LOAD_RESULT: decided again, the item info's quality, the jerky first")
eq(BF.view.candidates[1].quality, 1, "  its quality is the item info's")
WoW.items[21] = { name = "Shiny Jerky", price = 1, quality = 2, maxStack = 20, classID = 0, subclassID = 5, spell = true }
BF.Evaluate()
eq(ids(BF.view), "1=50", "  the item info says green: not offered")

--------------------------------------------------------------------------------
-- Not worth it: against the cheapest of the one list.

v = setup({ 1, { id = 20, count = 2 }, 30 }, 13)
check(v.notWorth, "loot (1c) below the bread (4c): not worth it")
v = setup({ 1, { id = 20, count = 2 }, 30 }, 2)
check(not v.notWorth, "loot (6c) above the bread (4c): worth it")
eq(v.candidate.id, 20, "  the bread offered")
v = setup({ 1, { id = 20, count = 2 }, 30 }, 41)
check(v.notWorth, "loot equal to the bread (4c): not worth it, a tie gains nothing (#153)")
v = setup({ 1, { id = 20, count = 2 }, 30 }, 13, { isQuest = true })
check(not v.notWorth, "quest loot below everything: always worth it")
setup({ 1, { id = 20, count = 2 }, 30 }, 13)
BF.ChooseAnyway()
check(not BF.view.notWorth and BF.view.candidate.id == 20, "Choose anyway: the cheapest offered")
eq(BF.Destroy(), "armed", "  still two clicks for a white")

--------------------------------------------------------------------------------
-- The window: one layout.

local L = Frame.LAYOUT
check(L.net >= 56 + 86, "the net line under the cards")
check(L.button >= L.net + 14, "  the button under the net line")
eq(L.height, L.button + 22 + 12, "  the height holds the button and its margin")
setup({ 1, { id = 20, count = 2 }, 30 })
eq(f():GetHeight(), L.height, "the window's height")
BF.Evaluate(); BF.Evaluate()
eq(f():GetHeight(), L.height, "  shown again and again: the same")
eq(f().net:GetText(), "You lose 4c, you get 620c.", "the net line: the bread against the ring")
eq(f().alt, nil, "no alternative row")

--------------------------------------------------------------------------------
-- /gpearls cheapest: the first three.

setup({ 1, { id = 20, count = 2 }, 2, 13, 30 })
newChat()
SlashCmdList.GLASSPEARLS("cheapest")
local lines = table.concat(newChat(), "\n")
check(lines:find("1. ", 1, true) and lines:find("Tooth", 1, true), "/gpearls cheapest: 1. the tooth (1c)")
check(lines:find("2. 2x ", 1, true) and lines:find("Fresh Gustberry Bread", 1, true), "  2. the bread (4c)")
check(lines:find("3. ", 1, true) and lines:find("Cheap Grey", 1, true), "  3. the cheap grey (6c)")
check(not lines:find("4. ", 1, true) and not lines:find("Grey Junk", 1, true), "  never a fourth")
setup({ 30, 30 })
newChat()
SlashCmdList.GLASSPEARLS("cheapest")
check(table.concat(newChat(), "\n"):find("Nothing in your bags can be suggested.", 1, true), "nothing: said")

done("test_bagsfull_list")
