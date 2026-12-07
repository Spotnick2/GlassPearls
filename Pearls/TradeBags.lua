-- Pearls/TradeBags.lua: bags for trades (#177). When you open a trade, your
-- bags open with it, and close again when the trade window closes. With
-- `received` on, also when the other player opens the trade.
--
-- Forever's trade window opens the bags only in the gamepad UI
-- (Mainline/TradeFrame.lua:29-32, closed at :243-245); with a mouse nothing
-- opens. So a frame after TRADE_SHOW (Blizzard's handler shows the window
-- first), when no bag is open, this calls OpenAllBags() with no frame: a frame
-- argument would write Blizzard's FRAME_THAT_OPENED_BAGS (ContainerFrame.lua:30,
-- :2166) from addon code. The close is CloseAllBags' own body without its write
-- of that variable (:2282-2306): the backpack and bags 1 to NUM_TOTAL_BAG_FRAMES,
-- never the keyring, which OpenAllBags never opens. Only bags this pearl opened
-- for this trade are closed; never in combat or in the gamepad UI. A bag add-on
-- that replaces Blizzard's bags (hooks OpenAllBags, hides them, closes on
-- CloseAllBags) shows its window, which stays open: Blizzard's bags read closed,
-- so it can't be told from one already open, and CloseAllBags isn't called.
--
-- Yours: an InitiateTrade (the unit menu's Trade, /trade; hooked once) less than
-- ASK_WINDOW old, consumed by the next TRADE_SHOW; when its GUID and the
-- partner's ("NPC") both read plainly, they must be equal. A trade request from
-- someone else (TRADE_REQUEST, Blizzard's "Trade with ...?" popup) forgets it.
-- A trade started by dropping an item on a player in the world isn't seen: the
-- bags are open then anyway. Codex: one round to consensus.
-- Unmeasured until checked in game.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local TB = {}
GP.TradeBags = TB

TB.KEY = "tradebags"
TB.ASK_WINDOW = 65        -- the request popup's 60 s timeout (StaticPopup.lua:22), plus slack
TB.EVENTS = { "TRADE_REQUEST", "TRADE_SHOW", "TRADE_CLOSED", "PLAYER_LEAVING_WORLD" }

local events = CreateFrame("Frame")
-- ask = { at, guid } (your last InitiateTrade); session = { token, yours, opened } (TRADE_SHOW
-- to the first TRADE_CLOSED); last = the last decision, for the report.
local state = { token = 0, ask = nil, session = nil, last = "nothing yet" }
TB.state = state

local function say(msg) API.Print(msg) end
local function setting(name) return GP.Pearls.Setting(TB.KEY, name) end

-- A call's first return when it doesn't throw and isn't secret, else nil.
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or API.IsSecret(v) then return nil end
    return v
end

local function guidOf(unit)
    local g = read(UnitGUID, unit)
    if type(g) ~= "string" or g == "" then return nil end
    return g
end

local function gamepadOff() return read(InputUtil and InputUtil.IsGamepadUIEnabled) == false end

local function call(key, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then API.Fail("pearl tradebags " .. key, err) end
    return ok
end

-- Yours: a recent ask, to this partner when both GUIDs can be told.
function TB.Yours(ask, now, partner)
    if not ask or now - ask.at >= TB.ASK_WINDOW or now < ask.at then return false end
    if ask.guid and partner and ask.guid ~= partner then return false end
    return true
end

local function open(token)
    local s = state.session
    if not s or s.token ~= token then return end  -- closed, a loading screen or Disable since
    local function skip(why) state.last = why end
    if not s.yours and not setting("received") then return skip("received, left closed") end
    local frame = TradeFrame
    if type(frame) ~= "table" or read(frame.IsShown, frame) ~= true then return skip("the trade window isn't shown") end
    if API.InCombat() then return skip("in combat") end
    if not gamepadOff() then return skip("the gamepad UI (Blizzard opens them)") end
    local any = read(IsAnyBagOpen)
    if any ~= false then return skip(any and "bags already open" or "bags unreadable") end
    if not call("open", OpenAllBags) then return skip("opening failed") end
    local now = read(IsAnyBagOpen)
    s.opened = now == true
    if s.opened then return skip("opened (" .. (s.yours and "your trade" or "received") .. ")") end
    -- Blizzard's bags still closed: a bag addon that hooks OpenAllBags and hides them
    -- may have shown its own window, or it was already open; it closes on CloseAllBags,
    -- which this never calls (it writes FRAME_THAT_OPENED_BAGS). Left to the player.
    skip(now == false and "Blizzard's bags didn't open (a bag add-on's window is left as it is)"
        or "bags unreadable after opening: left as they are")
end

local function close(s)
    if not s.opened or not setting("close") then return end
    if API.InCombat() then state.last = "left open: in combat"; return end
    if not gamepadOff() then state.last = "left open: the gamepad UI"; return end
    local n, failed = (NUM_TOTAL_BAG_FRAMES or 0) + 1, 0
    if not call("close", CloseBackpack) then failed = failed + 1 end
    for i = 1, n - 1 do
        if not call("close", CloseBag, i) then failed = failed + 1 end
    end
    state.last = failed == 0 and "opened, then closed"
        or ("opened; closing failed for %d of %d bags"):format(failed, n)
end

local function finish()
    state.session = nil
    state.token = state.token + 1
end

events:SetScript("OnEvent", function(_, event)
    if event == "TRADE_REQUEST" then
        state.ask = nil                               -- someone else asked: theirs
    elseif event == "TRADE_SHOW" then
        if state.session then return end              -- one decision a trade
        local ask, now = state.ask, GetTime()
        state.ask = nil
        state.token = state.token + 1
        local s = { token = state.token, yours = TB.Yours(ask, now, guidOf("NPC")), opened = false }
        state.session = s
        C_Timer.After(0, function() open(s.token) end)
    elseif event == "TRADE_CLOSED" then
        local s = state.session
        if not s then return end                      -- it can fire twice
        finish()
        close(s)
    elseif event == "PLAYER_LEAVING_WORLD" then
        finish()
    end
end)

local hooked = false
local function hook()
    if hooked or type(InitiateTrade) ~= "function" then return end
    hooked = true
    hooksecurefunc("InitiateTrade", function(unit)
        if not TB.enabled then return end
        state.ask = { at = GetTime(), guid = guidOf(unit) }
    end)
end

function TB.Report()
    say(("Bags for trades: %s; when the other player opens it: %s; close after: %s. Last: %s."):format(
        TB.enabled and "on" or "off", setting("received") and "yes" or "no",
        setting("close") and "yes" or "no", state.last))
end

local function configure(panel, refreshers)
    local KEY, P = TB.KEY, GP.Pearls
    local head = GP.UI.Header(panel, "Your bags open with a trade you start")
    head:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    local received, r1 = GP.UI.Check(panel, "Also when the other player starts it",
        function() return P.Setting(KEY, "received") end,
        function(on) P.SetSetting(KEY, "received", on) end)
    received:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, -8)
    local closeAfter, r2 = GP.UI.Check(panel, "Close them when the trade window closes",
        function() return P.Setting(KEY, "close") end,
        function(on) P.SetSetting(KEY, "close", on) end,
        { tip = "Only the bags this opened for the trade. Bags you had open before stay open, "
            .. "and so does a bag add-on's own window." })
    closeAfter:SetPoint("TOPLEFT", received, "BOTTOMLEFT", 0, -4)
    refreshers[#refreshers + 1] = r1
    refreshers[#refreshers + 1] = r2
    local note = GP.UI.Label(panel,
        "A trade you start from a player's menu or with /trade counts as yours. Nothing opens in combat. "
            .. "Unverified until checked in game.", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", closeAfter, "BOTTOMLEFT", 4, -10)
    note:SetWidth(380)
    note:SetWordWrap(true)
end

local function enable()
    TB.enabled = true
    hook()
    API.RegisterEvents(events, TB.EVENTS)
end

local function disable()
    TB.enabled = false
    state.ask = nil
    finish()
    events:UnregisterAllEvents()
end

GP.Pearls.Register({
    key = TB.KEY,
    name = "Bags for trades",
    desc = "Opens your bags when you start a trade, and closes them after.",
    help = "When you start a trade (from a player's menu or with /trade), your bags open with the trade window, "
        .. "and close again when it closes. Bags you already had open are left as they are. Optionally also when "
        .. "the other player starts the trade. Nothing opens or closes in combat. With an add-on that replaces "
        .. "Blizzard's bags, its window opens but isn't closed after. /gpearls tradebags shows the "
        .. "last decision. Unverified until checked in game.",
    default = true,
    category = "Social",
    section = "Trade",
    defaults = { received = false, close = true },
    Enable = enable,
    Disable = disable,
    configure = configure,
    commands = { tradebags = { help = "- what bags for trades last did", run = function() TB.Report() end } },
})

TB._test = { events = events }
