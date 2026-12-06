-- Bags for trades (#177): on by default. A trade you start (InitiateTrade, less
-- than ASK_WINDOW old, the same partner when both GUIDs read) opens the bags a
-- frame after TRADE_SHOW, with OpenAllBags and no frame argument, only when none
-- is open, out of combat and outside the gamepad UI; the trade window's close
-- closes them bag by bag (never the keyring), only when this pearl opened them.
-- Someone else's trade only with `received`; their TRADE_REQUEST forgets your ask.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local TB, P = GP.TradeBags, GP.Pearls
local function frame() WoW.advance(0) end
local A, B = "Player-1-0000000A", "Player-1-0000000B"
local KEYRING = Enum.BagIndex.Keyring

local function reset()
    WoW.openBags, WoW.bagCalls, WoW.initiated = {}, {}, {}
    WoW.combat, WoW.gamepad, WoW.bagsUnreadable, WoW.openBagsThrows, WoW.tradeRefused = false, nil, nil, nil, nil
    WoW.closeBagThrows = nil
end
local function ask(guid)
    WoW.units.target = { id = "target", guid = guid }
    InitiateTrade("target")
end
local function anyOpen() return next(WoW.openBags) ~= nil end
local function allOpen()
    for i = 0, NUM_TOTAL_BAG_FRAMES do if not WoW.openBags[i] then return false end end
    return true
end
local function closes()
    local n = 0
    for _, c in ipairs(WoW.bagCalls) do if c:find("^close:") then n = n + 1 end end
    return n
end
-- A whole trade: the ask (unless false), the show, a frame, then `between`, then the close.
local function trade(opts)
    opts = opts or {}
    reset()
    if opts.ask ~= false then ask(opts.askGUID or A) end
    if opts.before then opts.before() end
    WoW.tradeShow(opts.partner == nil and A or opts.partner)
    if opts.beforeFrame then opts.beforeFrame() end
    frame()
    local opened = allOpen()
    if opts.between then opts.between() end
    WoW.tradeClose()
    return opened
end

check(P.IsOn("tradebags"), "on by default")
eq(P.Setting("tradebags", "received"), false, "received: off by default")
eq(P.Setting("tradebags", "close"), true, "close: on by default")
eq(WoW.hooked[_G] and WoW.hooked[_G].InitiateTrade, 1, "InitiateTrade hooked once")

-- Yours: opened a frame later, without a frame argument, closed with the window.
reset()
ask(A)
eq(WoW.initiated[1], "target", "InitiateTrade itself still runs")
WoW.tradeShow(A)
check(not anyOpen(), "  nothing before the frame after TRADE_SHOW")
frame()
check(allOpen(), "your trade: the bags open")
eq(WoW.bagCalls[1], "open", "  OpenAllBags with no frame argument")
WoW.openBags[KEYRING] = true                      -- the player opens the keyring meanwhile
WoW.tradeClose()
check(not WoW.openBags[0] and not WoW.openBags[1] and not WoW.openBags[NUM_TOTAL_BAG_FRAMES], "  closed with the window")
check(WoW.openBags[KEYRING], "  the keyring left open")
eq(closes(), NUM_TOTAL_BAG_FRAMES + 1, "  closed once, though TRADE_CLOSED came twice")

-- The ask is consumed: the next trade with the same player is received.
check(not trade({ ask = false }), "no ask: received, left closed")
check(not trade({ partner = B }), "an ask to A, a trade with B: received")
check(trade({ partner = WoW.Secret("partner GUID") }), "the partner's GUID unreadable: the ask alone")
check(trade({ askGUID = WoW.Secret("asked GUID"), partner = B }), "the ask's GUID unreadable: the ask alone")
check(trade({ partner = false }), "no partner GUID at all: the ask alone")
check(not trade({ before = function() WoW.fire("TRADE_REQUEST", "Bob") end }),
    "someone asked you after your ask: received")
check(not trade({ before = function() WoW.advance(TB.ASK_WINDOW) end }), "an ask ASK_WINDOW old: expired")
check(trade({ before = function() WoW.advance(TB.ASK_WINDOW - 1) end }), "an ask just inside the window: yours")

-- A second ask from the same session: the first trade consumed the ask.
reset()
ask(A)
WoW.tradeShow(A)
frame()
WoW.tradeClose()
reset()
WoW.tradeShow(A)
frame()
check(not anyOpen(), "one ask, one trade")
WoW.tradeClose()

-- received on: someone else's trade too.
P.SetSetting("tradebags", "received", true)
check(trade({ ask = false }), "received on: their trade opens the bags")
check(closes() > 0, "  and closes them")
P.SetSetting("tradebags", "received", false)

-- Left alone.
check(not trade({ before = function() WoW.openBags[0] = true end }), "a bag already open: nothing opened")
eq(#WoW.bagCalls, 0, "  OpenAllBags not called")
check(WoW.openBags[0], "  and it stays open after the trade")
check(not trade({ before = function() WoW.combat = true end }), "in combat: nothing")
check(not trade({ before = function() WoW.gamepad = true end }), "the gamepad UI: left to Blizzard")
check(not trade({ before = function() WoW.bagsUnreadable = true end }), "bags unreadable: nothing")
check(not trade({ before = function() WoW.tradeRefused = true end }), "the trade window not shown: nothing")
GP.failures["pearl tradebags open"] = nil
check(not trade({ before = function() WoW.openBagsThrows = true end }), "OpenAllBags throws: nothing")
check(GP.failures["pearl tradebags open"], "  recorded")
eq(closes(), 0, "  and nothing closed")

-- A bag add-on that replaces Blizzard's bags: it hooks OpenAllBags, hides Blizzard's
-- and shows its own window, which only CloseAllBags closes. Blizzard's read closed, so
-- its window is left as it is, opened by the trade or already open.
do
    local blizzard, addonShown = OpenAllBags, false
    OpenAllBags = function(...)
        blizzard(...)
        WoW.openBags = {}
        addonShown = true
    end
    check(not trade(), "a bag add-on: Blizzard's bags read closed")
    eq(WoW.bagCalls[1], "open", "  OpenAllBags called (the add-on shows its window)")
    eq(closes(), 0, "  nothing closed with the window")
    check(addonShown, "  its window left open")
    check(TB.state.last:find("bag add%-on"), "  and the report says so")
    check(not trade({ before = function() addonShown = true end }), "the add-on's window already open")
    eq(closes(), 0, "  still nothing closed")
    OpenAllBags = blizzard
end

-- A bag that won't close: the others still close, and the report says it failed.
GP.failures["pearl tradebags close"] = nil
check(trade({ between = function() WoW.closeBagThrows = 2 end }), "CloseBag(2) throws: opened")
check(not WoW.openBags[0] and not WoW.openBags[1] and not WoW.openBags[NUM_TOTAL_BAG_FRAMES], "  the others closed")
check(WoW.openBags[2], "  bag 2 left open")
check(GP.failures["pearl tradebags close"], "  recorded")
eq(TB.state.last, ("opened; closing failed for 1 of %d bags"):format(NUM_TOTAL_BAG_FRAMES + 1), "  the report says so")

-- A frame never comes: the trade closed first.
reset()
ask(A)
WoW.tradeShow(A)
WoW.tradeClose()
frame()
check(not anyOpen(), "closed before the frame: nothing opened")

-- A second TRADE_SHOW in one trade decides nothing new.
reset()
WoW.tradeShow(A)                                  -- received, left closed
ask(A)
WoW.fire("TRADE_SHOW")
frame()
check(not anyOpen(), "a TRADE_SHOW inside a trade: no second decision")
WoW.tradeClose()

-- The close.
P.SetSetting("tradebags", "close", false)
check(trade(), "close off: opened")
check(allOpen() and closes() == 0, "  and left open")
P.SetSetting("tradebags", "close", true)
check(trade({ between = function() WoW.combat = true end }), "combat at the close: opened")
check(allOpen() and closes() == 0, "  left open")
check(trade({ between = function() WoW.gamepad = true end }), "the gamepad UI at the close: opened")
check(allOpen() and closes() == 0, "  left open")
check(trade({ between = function() WoW.fire("PLAYER_LEAVING_WORLD") end }), "a loading screen mid-trade: opened")
check(allOpen() and closes() == 0, "  never closed afterwards")
check(trade({ between = function() P.Set("tradebags", false) end }), "switched off mid-trade: opened")
check(allOpen() and closes() == 0, "  never closed")
P.Set("tradebags", true)

-- Off: no ask recorded, nothing opened; the ask from while off doesn't count once on.
P.Set("tradebags", false)
check(not trade(), "off: nothing")
reset()
ask(A)
P.Set("tradebags", true)
WoW.tradeShow(A)
frame()
check(not anyOpen(), "an ask made while off doesn't count")
WoW.tradeClose()
eq(WoW.hooked[_G].InitiateTrade, 1, "  switching on again hooks nothing more")

-- Switched off between TRADE_SHOW and the frame.
reset()
ask(A)
WoW.tradeShow(A)
P.Set("tradebags", false)
frame()
check(not anyOpen(), "off before the frame: nothing opened")
P.Set("tradebags", true)
WoW.tradeClose()

-- The report.
newChat()
trade()
SlashCmdList.GLASSPEARLS("tradebags")
check(chatHas("Bags for trades: on; when the other player opens it: no; close after: yes%. Last: opened, then closed%."),
    "/gpearls tradebags: the last decision")

done("test_tradebags")
