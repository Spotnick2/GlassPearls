-- "Sell junk & repair": an item still inside its loot trade window (#209).
-- The game asks before selling it (MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL; the
-- popup holds it on the cursor). The run pauses, never touching the popup or
-- the cursor, and goes on with the rest once the player answered either way;
-- that stack isn't sold again for TRADE_WINDOW this session. Also: a late
-- event after a bag update, another link, a close while paused, switched off.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

WoW.items[101] = { name = "Broken Fang", price = 5, quality = 0, classID = 15 }
WoW.items[102] = { name = "Torn Boots", price = 30, quality = 0, classID = 4 }
WoW.items[108] = { name = "Cracked Pot", price = 2, quality = 0, classID = 15 }
-- Sold cheapest first: 108 (2c), then 101 (15c, the tradeable one), then 102 (30c).
local function fill()
    WoW.bags = { [0] = { size = 16, items = {
        [1] = { id = 101, count = 3, tradeTimer = true },
        [2] = { id = 102, bound = true },
        [8] = { id = 108 },
    } } }
end
fill()
WoW.money = 1000

local GP = loadAddon()
local J, P, M = GP.Junk, GP.Pearls, GP.Merchant
P.Set("restock", false)   -- this file is about the junk seller

local function text(lines) return table.concat(lines, "\n") end
local function has(lines, s) return text(lines):find(s, 1, true) ~= nil end
local function uses()
    local t = {}
    for _, c in ipairs(WoW.calls) do if c[1] == "UseContainerItem" then t[#t + 1] = c[3] end end
    return t
end
local function called(name)
    for _, c in ipairs(WoW.calls) do if c[1] == name then return true end end
    return false
end
-- Let time pass (the pause polls every ASK_POLL).
local function run(seconds) WoW.advance(seconds) end
local outcome
local function open()
    WoW.calls, outcome = {}, nil
    newChat()
    WoW.openMerchant()
    M.Await("junk", M.Session(), 1000, function(o) outcome = o end)
end
local function reset()
    WoW.closeMerchant()
    WoW.cursor, WoW.tradeDelay = nil, nil
    J.state.tradeable = {}
    fill()
    WoW.buyback, WoW.money = {}, 1000
end

-- The game asks: the run pauses on it, the rest waits, nothing of ours answers.
open()
run(3)
eq(table.concat(uses(), ","), "8,1", "sold the cheapest, then tried the tradeable one, and paused")
eq(WoW.cursor and WoW.cursor.slot, 1, "  the item waits on the cursor for the player")
check(has(newChat(), "can still be traded, so the game asks before selling it"), "  and said")
check(not called("ClearCursor") and not called("SellCursorItem"), "  the popup and the cursor are left to the player")
eq(outcome, nil, "  nothing reported to restock while it waits")
run(5)
eq(#uses(), 2, "  still waiting after 8 s, no timeout")
-- The player cancels: the rest sells.
ClearCursor()
run(3)
eq(table.concat(uses(), ","), "8,1,2", "cancelled: the next stack sells")
eq(WoW.bags[0].items[1] and WoW.bags[0].items[1].id, 101, "  the asked stack stays in the bags")
local lines = newChat()
check(has(lines, "Sold 2 items (2 stacks)"), "  only our own sales counted")
check(not has(lines, "A sale wasn't confirmed"), "  not unconfirmed")
eq(outcome, "ready", "  and the visit is ready for restock")

-- The next visit this session: that stack isn't tried, and the preview says why.
local asked = WoW.bags[0].items[1]
WoW.bags[0].items[2], WoW.bags[0].items[8] = { id = 102, bound = true }, { id = 108 }
WoW.closeMerchant()
open()
run(3)
eq(table.concat(uses(), ","), "8,2", "the next visit: the asked stack isn't tried again")
eq(WoW.bags[0].items[1], asked, "  and stays")
newChat()
SlashCmdList.GLASSPEARLS("sell")
lines = newChat()
check(has(lines, "Nothing in your bags would be sold."), "the preview: nothing else to sell")
check(has(lines, "Skipped: the game asked about this one earlier this session"), "  the asked stack is named as skipped")
-- After the trade window, it's offered again.
WoW.closeMerchant()
WoW.advance(J.TRADE_WINDOW + 1)
check(not J.Asked(asked.guid), "after TRADE_WINDOW: no longer skipped")
asked.tradeTimer = nil   -- soulbound by then
open()
run(3)
eq(table.concat(uses(), ","), "1", "  and sold")

-- The player accepts: the game sells it (not counted as ours), then the rest.
reset()
open()
run(3)
SellCursorItem()
run(3)
eq(table.concat(uses(), ","), "8,1,2", "accepted: the next stack sells")
eq(#WoW.buyback, 3, "  three stacks on the buyback page")
check(has(newChat(), "Sold 2 items (2 stacks)"), "  the accepted one isn't counted as ours")
eq(outcome, "ready", "  ready")

-- A late event (after a bag update that left the slot as it was): the same pause.
reset()
WoW.tradeDelay = 0.3
open()
run(J.OPEN_DELAY)
run(0.1)
eq(table.concat(uses(), ","), "8,1", "late event: the sale in flight")
WoW.fire("BAG_UPDATE_DELAYED")
run(0.5)
eq(#uses(), 2, "  the bag update before it isn't a sale")
check(J.state.run and J.state.run.asked, "  paused once the event came")
run(2)
check(not has(newChat(), "A sale wasn't confirmed"), "  the confirm timeout doesn't end it")
ClearCursor()
run(3)
eq(table.concat(uses(), ","), "8,1,2", "  then the rest")

-- Another link while a sale is in flight: ignored (the timeout stands, as before).
reset()
WoW.bags[0].items[1].tradeTimer = nil
WoW.salesAsync = true
open()
run(J.OPEN_DELAY)
eq(table.concat(uses(), ","), "8", "a sale in flight")
WoW.fire("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", WoW.itemLink(102))
check(not (J.state.run and J.state.run.asked), "  another item's link: no pause")
check(not has(newChat(), "can still be traded"), "  nothing said")
run(2)
check(has(newChat(), "A sale wasn't confirmed: stopped selling."), "  the run ends unconfirmed, as before")
WoW.salesAsync, WoW.pendingSales = false, {}
-- No run at all: ignored.
reset()
WoW.fire("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", WoW.itemLink(101))
check(not has(newChat(), "can still be traded"), "no run: nothing said")

-- Closed while paused, then a new visit: the old pause never advances it.
reset()
open()
run(3)
WoW.closeMerchant()
ClearCursor()
run(1)
eq(#uses(), 2, "closed while paused: nothing more")
WoW.bags[0].items[8] = { id = 108 }
open()
run(3)
eq(table.concat(uses(), ","), "8,2", "  the new visit sells each stack once, the asked one skipped")

-- Switched off while paused: nothing more, even once the cursor clears.
reset()
open()
run(3)
P.Set("junk", false)
-- The poll stops with the run, even while the popup still holds the item.
local reads, realCursor = 0, GetCursorInfo
GetCursorInfo = function(...) reads = reads + 1; return realCursor(...) end
run(1)
GetCursorInfo = realCursor
eq(reads, 0, "switched off while paused: the cursor isn't read again")
ClearCursor()
run(3)
eq(#uses(), 2, "switched off while paused: nothing more")
P.Set("junk", true)

done("test_junk_tradetimer")
