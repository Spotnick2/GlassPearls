-- The bags-full helper's values with Glass House (#194): an item is worth the
-- higher of its vendor price and Glass House's auction price (API v1, each
-- function checked on its own: the market value, else the lowest buyout of the
-- link, each fresh within AUCTION_MAX_AGE), for the bags (only a stack plainly
-- unbound; an unreadable binding is skipped when the auction price is higher)
-- and the loot (only when its bind type plainly allows an auction); the order,
-- not worth it, the window's "(auction)", the price callback, /gpearls cheapest.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

-- A fake Glass House: prices[id] = { market, marketAt, price, priceAt }; links[link] = { price, at }
-- (a variant's own price). As Glass House's API.lua: `exact` is true for an itemID, an ordinary
-- link and a variant's own price; false only for a variant's link answered with its item's price.
local GH = { prices = {}, links = {}, callbacks = {}, calls = {} }
local function fakeVariant(link)
    local fields = {}
    for v in ((link:match("item:([%-%d:]*)") or "") .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = v end
    return fields[13] == "1" and (fields[14] or "") ~= ""
end
GH.API = {
    version = 1,
    GetMarket = function(item)
        table.insert(GH.calls, { "GetMarket", item })
        local p = GH.prices[item]
        if p and p.market then return p.market, 10, 2, p.marketAt end
    end,
    GetPrice = function(item)
        table.insert(GH.calls, { "GetPrice", item })
        local l = type(item) == "string" and GH.links[item]
        if l then return l.price, l.at, l.exact ~= false, "me" end
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
        local p = GH.prices[id]
        if p and p.price then return p.price, p.priceAt, type(item) == "number" or not fakeVariant(item), "me" end
    end,
    RegisterCallback = function(owner, fn) GH.callbacks[owner] = fn end,
    UnregisterCallback = function(owner) GH.callbacks[owner] = nil end,
}
rawset(_G, "GlassHouse", GH)

local GP = loadAddon()
local BF, Bags, Frame, SS, P = GP.BagsFull, GP.Bags, GP.BagsFullFrame, GP.SettingsSync, GP.Pearls
local function tick() WoW.flushTimers(0) end
local NOW = GetServerTime()
local DAY = 24 * 3600

check(type(GH.callbacks[BF.GH_OWNER]) == "function", "enabled: a price callback registered with Glass House")

--------------------------------------------------------------------------------
-- Bags.AuctionUnit: the figure, its age, the API's shape.

local function unit(prices, id, link)
    GH.prices, GH.links = prices, {}
    return Bags.AuctionUnit(id or 5, link)
end
eq(unit({ [5] = { market = 120, marketAt = NOW - DAY, price = 90, priceAt = NOW } }), 120, "the market value first")
eq(unit({ [5] = { market = 120, marketAt = NOW - 8 * DAY, price = 90, priceAt = NOW } }), 90,
    "a stale market value (8 days): the lowest buyout")
eq(unit({ [5] = { market = 120, marketAt = NOW - 8 * DAY, price = 90, priceAt = NOW - 8 * DAY } }), nil,
    "both stale: no auction price")
eq(unit({ [5] = { price = 90, priceAt = NOW - 7 * DAY } }), 90, "exactly 7 days: still fresh")
eq(unit({ [5] = { market = 120, marketAt = NOW + 60 } }), nil, "seen in the future: not fresh")
for i, bad in ipairs({ 0, -5, 1.5, "120", WoW.Secret("price") }) do
    eq(unit({ [5] = { market = bad, marketAt = NOW } }), nil, "an unusable market value (case " .. i .. "): none")
end
eq(unit({ [5] = { market = 120, marketAt = "now" } }), nil, "an odd timestamp: none")
eq(unit({ [5] = { market = 120, marketAt = NOW } }, nil), 120, "no Glass House problem: 120")
-- Item strings as the client writes them: the 13th field after "item:" counts the bonus IDs.
local VARIANT = "|cff1eff00|Hitem:5::::::::16::::1:12720:::|h[Ring of the Eagle]|h|r"
local OTHER = "|cff1eff00|Hitem:5::::::::16::::1:12721:::|h[Ring of the Bear]|h|r"
local ORDINARY = "|cffffffff|Hitem:5::::::::16:::::|h[Ring]|h|r"

check(Bags.LinkVariant(VARIANT), "LinkVariant: one bonus ID names a variant")
check(not Bags.LinkVariant(ORDINARY), "  no bonus ID: an ordinary link")
check(not Bags.LinkVariant("|Hitem:5::::::::16::::2:12720:12721|h"), "  two bonus IDs: not one variant (Glass House asks for the base)")
check(not Bags.LinkVariant("|Hitem:5::::::::16::::1|h"), "  a count of one with no ID: not a variant")
check(not Bags.LinkVariant("item:2589"), "  a bare item string: ordinary")
check(not Bags.LinkVariant(nil) and not Bags.LinkVariant(5), "  not a string: not a variant")

GH.links = {}
GH.prices = { [5] = { price = 90, priceAt = NOW } }
GH.links[VARIANT] = { price = 400, at = NOW }
eq(Bags.AuctionUnit(5, VARIANT), 400, "the lowest buyout is asked by link: the variant's price")
GH.prices[5].market, GH.prices[5].marketAt = 120, NOW
eq(Bags.AuctionUnit(5, VARIANT), 400, "  a variant's own price beats the item's market value (review of #194)")
GH.links[VARIANT].exact = false
eq(Bags.AuctionUnit(5, VARIANT), 120, "  a price that isn't exact doesn't: the market value")
GH.links[VARIANT] = nil
eq(Bags.AuctionUnit(5, OTHER), 120, "  a variant with no price of its own: the market value")
GH.prices[5].market = nil
eq(Bags.AuctionUnit(5, OTHER), 90, "  and no market: the item's lowest buyout")
GH.links[VARIANT] = { price = 400, at = NOW - 8 * DAY }
GH.prices[5] = { market = 120, marketAt = NOW }
eq(Bags.AuctionUnit(5, VARIANT), 120, "  a stale exact price: the market value")
-- Codex on #195: Glass House answers an ordinary link `exact = true` with the item's lowest buyout.
GH.links = {}
GH.prices = { [5] = { market = 100, marketAt = NOW, price = 5, priceAt = NOW } }
eq(select(3, GH.API.GetPrice(ORDINARY)), true, "an ordinary link: Glass House says exact")
eq(Bags.AuctionUnit(5, ORDINARY), 100, "  still the market value first, not one cheap auction (Codex on #195)")
GH.prices[5].market = nil
eq(Bags.AuctionUnit(5, ORDINARY), 5, "  no market: its lowest buyout")
do
    local real = GH.API.GetMarket
    GH.API.GetMarket = nil
    eq(unit({ [5] = { market = 120, marketAt = NOW, price = 90, priceAt = NOW } }), 90, "no GetMarket (an older v1): GetPrice")
    GH.API.GetMarket = function() error("boom") end
    eq(unit({ [5] = { price = 90, priceAt = NOW } }), 90, "GetMarket throws: GetPrice")
    GH.API.GetMarket = real
    local realP = GH.API.GetPrice
    GH.API.GetPrice = function() error("boom") end
    eq(unit({ [5] = { price = 90, priceAt = NOW } }), nil, "GetPrice throws too: none")
    GH.API.GetPrice = realP
end
GH.API.version = 0
eq(unit({ [5] = { market = 120, marketAt = NOW } }), nil, "API version 0: none")
GH.API.version = 1
rawset(_G, "GlassHouse", nil)
eq(unit({ [5] = { market = 120, marketAt = NOW } }), nil, "no Glass House: none")
rawset(_G, "GlassHouse", { API = "nope" })
eq(unit({ [5] = { market = 120, marketAt = NOW } }), nil, "an odd GlassHouse: none")
rawset(_G, "GlassHouse", GH)

--------------------------------------------------------------------------------
-- The bags: the higher of the two, plainly unbound only.

local ITEMS = {
    [1] = { name = "Grey Junk", price = 50, quality = 0, maxStack = 1 },
    [2] = { name = "Grey Gem", price = 5, quality = 0, maxStack = 1 },
    [10] = { name = "Ring", price = 620, quality = 2, maxStack = 1, classID = 4, bindType = 2 },
    [20] = { name = "Fresh Gustberry Bread", price = 2, quality = 1, maxStack = 20, classID = 0, subclassID = 5, spell = true },
    [30] = { name = "Green Filler", price = 500, quality = 2, maxStack = 1, classID = 4 },
}
local function setup(slots, prices, loot)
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
    GH.prices, GH.links = prices or {}, {}
    P.ResetSettings("bagsfull")
    SS.SetClear(BF.KEEP)
    BF._test.reset()
    WoW.openLoot({ { id = loot or 10, qty = 1 } })
    tick()
    return BF.view
end
local function ids(v)
    local t = {}
    for _, c in ipairs(v.candidates) do t[#t + 1] = c.id .. "=" .. c.value .. (c.source == "auction" and "a" or "") end
    return table.concat(t, ",")
end
local function f() return Frame._test.frame() end

local v = setup({ 1, 2, { id = 20, count = 2 }, 30 })
eq(ids(v), "20=4,2=5,1=50", "no prices: vendor values")
v = setup({ 1, 2, { id = 20, count = 2 }, 30 }, { [2] = { market = 100, marketAt = NOW } })
eq(ids(v), "20=4,1=50,2=100a", "the grey gem sells for 100c at auction: worth that, now last")
v = setup({ 1, 2, { id = 20, count = 2 }, 30 }, { [20] = { market = 30, marketAt = NOW } })
eq(ids(v), "2=5,1=50,20=60a", "bread at 30c each at auction: the stack of 2 is worth 60c")
v = setup({ 1, 2, { id = 20, count = 2 }, 30 },
    { [20] = { market = 100, marketAt = NOW, price = 1, priceAt = NOW } })
eq(ids(v), "2=5,1=50,20=200a",
    "bread listed once at 1c, its market 100c: the market value, not the one cheap auction (Codex on #195)")
v = setup({ 1, 2, 30 }, { [1] = { market = 10, marketAt = NOW } })
eq(ids(v), "2=5,1=50", "an auction price below vendor: vendor")
v = setup({ 1, { id = 2, bound = true }, 30 }, { [2] = { market = 100, marketAt = NOW } })
eq(ids(v), "2=5,1=50", "a bound stack can't be auctioned: vendor")
do
    local real = C_Item.IsBound
    C_Item.IsBound = function() return WoW.Secret("bound") end
    v = setup({ 1, 2, 30 }, { [2] = { market = 100, marketAt = NOW } })
    eq(ids(v), "1=50", "binding unreadable, the auction price higher: skipped")
    v = setup({ 1, 2, 30 }, { [2] = { market = 3, marketAt = NOW } })
    eq(ids(v), "2=5,1=50", "  the auction price lower: vendor, kept")
    C_Item.IsBound = real
end
v = setup({ 1, 2, 30 }, { [2] = { market = 100, marketAt = NOW - 8 * DAY } })
eq(ids(v), "2=5,1=50", "a stale auction price: vendor")

-- The window and /gpearls cheapest name the auction price.
setup({ 1, 2, 30 }, { [2] = { market = 100, marketAt = NOW }, [1] = { market = 80, marketAt = NOW } })
eq(BF.view.candidate.id, 1, "the grey junk (80c at auction) before the gem (100c)")
eq(f().out.value:GetText(), "80c |cff9d9d9d(AH)|r", "  its value says (AH), in grey")
eq(f().out.value:GetWidth(), 170 - 61, "  on one line inside the card")
check(f().out.value:CanWordWrap() == false, "  never wrapped")
setup({ 1, 2, 30 })
eq(f().out.value:GetText(), "5c", "a vendor value says nothing more")
setup({ 1, 2, 30 }, { [1] = { market = 80, marketAt = NOW } })
newChat()
SlashCmdList.GLASSPEARLS("cheapest")
local lines = table.concat(newChat(), "\n")
check(lines:find("2. ", 1, true) and lines:find(", auction)", 1, true), "/gpearls cheapest marks an auction value")

--------------------------------------------------------------------------------
-- The loot: the higher of the two when its bind type allows an auction.

for _, b in ipairs({ 0, 3 }) do
    ITEMS[10].bindType = b
    eq(setup({ 1, 2, 30 }, { [10] = { market = 5000, marketAt = NOW } }).target.value, 5000, "bind type " .. b .. ": the auction price too")
end
ITEMS[10].bindType = 2
v = setup({ 1, 2, 30 }, { [10] = { market = 5000, marketAt = NOW } })
eq(v.target.value, 5000, "a bind-on-equip ring at 5000c at auction: worth that")
eq(v.target.source, "auction", "  from the auction")
eq(f().inc.value:GetText(), "5000c |cff9d9d9d(AH)|r", "  the You get card says so")
eq(f().net:GetText(), "You lose 5c, you get 5000c.", "  and the net line uses it")
for _, case in ipairs({ { 1, "binds on pickup" }, { 4, "a quest item" }, { 7, "bound to the account" }, { 8, "bound to the Battle.net account" },
                        { 9, "bound to the Battle.net account until equipped" }, { WoW.Secret("bind"), "an unreadable bind type" } }) do
    WoW.items[10] = { name = "Ring", price = 620, quality = 2, maxStack = 1, classID = 4, bindType = case[1] }
    ITEMS[10].bindType = case[1]
    v = setup({ 1, 2, 30 }, { [10] = { market = 5000, marketAt = NOW } })
    eq(v.target.value, 620, case[2] .. ": vendor")
end
ITEMS[10].bindType = 2
-- Not worth it compares auction values on both sides.
ITEMS[13] = { name = "Tooth", price = 1, quality = 0, maxStack = 1, bindType = 0 }
v = setup({ 1, 2, 30 }, nil, 13)
check(v.notWorth, "a 1c tooth against a 5c gem: not worth it")
v = setup({ 1, 2, 30 }, { [13] = { market = 40, marketAt = NOW } }, 13)
check(not v.notWorth, "  the tooth at 40c at auction: worth it")
v = setup({ 1, 2, 30 }, { [13] = { market = 40, marketAt = NOW }, [2] = { market = 45, marketAt = NOW } }, 13)
check(v.notWorth, "  and the gem at 45c at auction: not worth it again")

--------------------------------------------------------------------------------
-- Prices change: the callback decides again, the click checks it.

setup({ 1, 2, 30 })
eq(BF.view.candidate.id, 2, "the gem (5c) shown")
GH.prices = { [2] = { market = 100, marketAt = NOW } }
eq(BF.Destroy(), "changed", "its auction price arrived before a redraw: refused")
eq(WoW.calledCount("PickupContainerItem"), 0, "  nothing picked up")
eq(BF.view.candidate.id, 1, "  the window shows the grey junk now")
setup({ 1, 2, 30 })
GH.prices = { [2] = { market = 100, marketAt = NOW } }
GH.callbacks[BF.GH_OWNER]("PRICES_UPDATED")
eq(BF.view.candidate.id, 2, "the callback queues the decision (one per frame)")
tick()
eq(BF.view.candidate.id, 1, "  then it's made: the grey junk")
WoW.closeLoot(); tick()
GH.prices = {}
local before = #WoW.timers
GH.callbacks[BF.GH_OWNER]("PRICES_UPDATED")
eq(#WoW.timers, before, "no loot window or make-room: the callback queues nothing")
P.Set("bagsfull", false)
eq(GH.callbacks[BF.GH_OWNER], nil, "switched off: the callback unregistered")
P.Set("bagsfull", true)
check(GH.callbacks[BF.GH_OWNER] ~= nil, "  on again: registered again")
do
    local real = GH.API.RegisterCallback
    GH.API.RegisterCallback = function() error("boom") end
    P.Set("bagsfull", false)
    P.Set("bagsfull", true)
    check(P.IsOn("bagsfull"), "a throwing RegisterCallback: the pearl still runs")
    GH.API.RegisterCallback = real
end

done("test_bagsfull_prices")
