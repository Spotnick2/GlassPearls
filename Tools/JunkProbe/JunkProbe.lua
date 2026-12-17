-- JunkProbe: what Glass Pearls #209 (a tradeable item at the junk seller)
-- needs measured on Forever. Selling an item still inside its loot trade
-- window makes the client ask first (MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL,
-- Blizzard's popup holds the item on the cursor). The junk seller pauses on it
-- and must never read the pick-up as a sale, so this records, in order, around
-- one C_Container.UseContainerItem from addon code:
--   whether the event fires inside the call (it is documented synchronous) and
--   with which link; GetCursorInfo; the slot's item, GUID and lock; the
--   buyback count; BAG_UPDATE_DELAYED, ITEM_LOCK_CHANGED, CURSOR_CHANGED,
--   UI_ERROR_MESSAGE, PLAYER_MONEY; whether Blizzard's popup is shown.
-- Then the same after the player's Cancel and, optionally, after an Okay.
-- Never packaged (Tools/); its log is JunkProbeDB.

local ADDON, NS = ...
local MAX_LOG = 2000
local WATCH = 3          -- seconds recorded after the call

local Probe = ForeverProbe:Module("JunkProbe", { api = 1, cmd = "junk" })
local function say(m) Probe:Say(m) end
local Show = Probe.Show

local function db()
    if type(JunkProbeDB) ~= "table" then JunkProbeDB = {} end
    return JunkProbeDB
end

local target         -- { bag, slot, id, link, guid } of the marked item
local inside = false -- inside our UseContainerItem call
local watching = false
local merchantOpen = false   -- from MERCHANT_SHOW / MERCHANT_CLOSED, read always
local t0 = 0

local function slotState(bag, slot)
    local ok, info = Probe:Try("GetContainerItemInfo", C_Container.GetContainerItemInfo, bag, slot)
    local guid
    local okL, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if okL and loc then
        local okG, g = Probe:Try("GetItemGUID", C_Item.GetItemGUID, loc)
        if okG then guid = g end
    end
    if not ok then return "unreadable" end
    if not info then return "empty" end
    return ("id=%s count=%s locked=%s guid=%s sameGUID=%s"):format(Show(info.itemID), Show(info.stackCount),
        Show(info.isLocked), Show(guid), Show(target and guid == target.guid))
end

local function cursorState()
    local ok, kind, id, link = Probe:Try("GetCursorInfo", GetCursorInfo)
    if not ok then return "unreadable" end
    return ("%s %s %s"):format(Show(kind), Show(id), Show(link))
end

local function buyback()
    local ok, n = Probe:Try("GetNumBuybackItems", GetNumBuybackItems)
    return ok and Show(n) or "unreadable"
end

local function popup()
    local f = rawget(_G, "StaticPopup_Visible")
    if not f then return "no StaticPopup_Visible" end
    local ok, shown = pcall(f, "CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL")
    return ok and Show(shown) or "error"
end

local function snapshot(label)
    if not target then return "no item marked" end
    local line = ("%s +%.2fs inside=%s | cursor: %s | slot: %s | buyback: %s | popup: %s"):format(label,
        GetTime() - t0, Show(inside), cursorState(), slotState(target.bag, target.slot), buyback(), popup())
    say(line)
    return line
end

local events = CreateFrame("Frame")
Probe:RegisterEvents(events, { "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED",
    "CURSOR_CHANGED", "UI_ERROR_MESSAGE", "PLAYER_MONEY", "MERCHANT_SHOW", "MERCHANT_CLOSED" })
events:SetScript("OnEvent", function(_, event, ...)
    if event == "MERCHANT_SHOW" then merchantOpen = true elseif event == "MERCHANT_CLOSED" then merchantOpen = false end
    if not watching then return end
    local args = {}
    for i = 1, select("#", ...) do args[#args + 1] = Show((select(i, ...))) end
    local extra = ""
    if event == "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL" and target then
        local link = ...
        extra = " sameLink=" .. Show(link == target.link)
    end
    say(("EVENT %s(%s)%s"):format(event, table.concat(args, ", "), extra))
    snapshot("  at " .. event)
end)

-- The item the player holds on the cursor: its slot is the one that reads locked.
local function mark()
    local ok, kind, id, link = Probe:Try("GetCursorInfo", GetCursorInfo)
    if not (ok and kind == "item") then return false, "nothing on the cursor: pick the item up first" end
    for bag = 0, 4 do
        local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (okN and n or 0) do
            local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if okI and info and info.itemID == id and info.isLocked then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                local okG, guid = pcall(C_Item.GetItemGUID, loc)
                target = { bag = bag, slot = slot, id = id, link = link, guid = okG and guid or nil }
                ClearCursor()
                db().target = { bag = bag, slot = slot, id = id, link = link }
                return ("bag %d slot %d"):format(bag, slot), Show(link)
            end
        end
    end
    ClearCursor()
    return false, "its slot wasn't found (bags 0-4)"
end

-- Nothing is used unless all of this holds now: outside a merchant the call
-- would use the item, and another item in the marked slot would sell at once.
local function safeToSell()
    if not target then return false, "no item marked" end
    if not merchantOpen then return false, "no merchant open: open one (with Shift), then Sell" end
    local okC, kind = pcall(GetCursorInfo)
    if not okC or kind ~= nil then return false, "the cursor isn't empty: put the item down first" end
    if not target.guid or (issecretvalue and issecretvalue(target.guid)) then
        return false, "the marked item's GUID wasn't read: Mark it again"
    end
    local okL, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, target.bag, target.slot)
    local okG, guid = false, nil
    if okL and loc then okG, guid = pcall(C_Item.GetItemGUID, loc) end
    if not okG or (issecretvalue and issecretvalue(guid)) or guid ~= target.guid then
        return false, "the marked item isn't in its slot any more: Mark it again"
    end
    return true
end

local function sell()
    local safe, why = safeToSell()
    if not safe then
        say("Sell refused: " .. why)
        return false, why
    end
    t0, watching = GetTime(), true
    snapshot("BEFORE")
    inside = true
    local ok, err = pcall(C_Container.UseContainerItem, target.bag, target.slot)
    inside = false
    snapshot("RIGHT AFTER (ok=" .. Show(ok) .. (ok and "" or (" err=" .. tostring(err))) .. ")")
    C_Timer.After(0, function() snapshot("NEXT FRAME") end)
    C_Timer.After(1, function() snapshot("AT 1 s") end)
    C_Timer.After(WATCH, function() snapshot("AT " .. WATCH .. " s"); watching = false end)
    return "called", "recording for " .. WATCH .. " s"
end

local function read()
    t0, watching = GetTime(), false
    return snapshot("READ")
end

Probe:Command("state", function() read() end, "the marked item's slot, the cursor, the buyback count")
Probe:Command("clear", function() Probe:ClearLog(); say("log cleared") end, "empty the saved log")

local steps = {
    rev = 2,
    title = "Selling a tradeable item (#209)",
    { text = "You need an item you can still trade: one looted in a group in the last two hours whose tooltip "
        .. "says you may trade it. If the game asks, nothing is sold unless you press Okay in its window; "
        .. "if it doesn't, the item is sold at once (the Buyback tab gets it back).\n\n"
        .. "Hold Shift while you open a merchant (so Glass Pearls' junk seller does nothing this visit), then Next." },
    { text = "Pick the tradeable item up with the cursor (click it once), then press Mark. It goes back to its slot.",
      button = "Mark", run = mark },
    { text = "Press Sell: the probe sells it the way the junk seller does and records 3 seconds. It refuses "
        .. "unless the merchant is open, the cursor is empty and the marked item is still in its slot.\n\n"
        .. "If the game asks (a window naming the item), leave it open until the 3 seconds are up. If no window "
        .. "comes, the item is sold at once: the Buyback tab gets it back.",
      button = "Sell", run = sell },
    { text = "Did the game show a window asking about the item?", ask = true },
    { text = "Press Cancel in the game's window (if there is one), then press Read.", button = "Read", run = read },
    { text = "Optional, only if you don't mind selling it (the Buyback tab gets it back): press Sell again, and "
        .. "this time press Okay in the game's window within 3 seconds. Then Next.\n\nOtherwise Skip.",
      button = "Sell", run = sell },
    { text = "Press Read.", button = "Read", run = read },
    { text = "Type /reload (or press Reload now) to save the results.", reload = true },
}
Probe:Steps("tradeable", steps)

local boot = CreateFrame("Frame")
Probe:RegisterEvents(boot, { "ADDON_LOADED" })
boot:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    Probe:Ready()
    local d = db()
    if type(d.log) ~= "table" then d.log = {} end
    Probe:UseLog(d.log, MAX_LOG)
    say("loaded. /fp steps junk tradeable")
end)

NS._test = { Probe = Probe }
