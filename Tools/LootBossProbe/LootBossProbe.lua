-- LootBossProbe: what Glass Pearls #26 (loot the boss: a currency reminder)
-- needs measured, passively, while the owner runs a dungeon. Nothing to click.
--   1. Do ENCOUNTER_START / ENCOUNTER_END / BOSS_KILL fire for a Forever
--      dungeon boss, and are their values plain (the encounter ID that the
--      client's DungeonEncounter table lists)? Which addon restrictions are on
--      around a pull (#203: AddAuraSound was blocked in a dungeon)?
--   2. On the boss corpse: is the Real a loot-window row, of which type
--      (currency 3469, or the item 226404), and with what quantity? The loot
--      source's NPC ID ties the window to the corpse.
--   3. How it arrives: CURRENCY_DISPLAY_UPDATE's payload, the quantity read
--      from C_CurrencyInfo, CHAT_MSG_CURRENCY, the item count; all readable
--      inside the instance?
--   4. The once-a-day rule: a boss killed again (or a mini-boss) shows no row.
--
-- Nothing of another player's is saved: a loot or currency chat line is logged
-- only as whether it is ours and whether it names the Real; NPC and item names
-- are the game's own.

local ADDON, NS = ...
local MAX_LOG = 4000
local REAL_CURRENCY = 3469
local REAL_ITEM = 226404

local Probe = ForeverProbe:Module("LootBossProbe", { api = 1, cmd = "lootboss" })
local function say(m) Probe:Say(m) end
local Show = Probe.Show

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f and f(v) and true or false
end

-- A function's whole return, as text, every value guarded.
local function tuple(label, fn, ...)
    if type(fn) ~= "function" then return label .. " ABSENT" end
    local r = Probe.Pack(pcall(fn, ...))
    if not r[1] then return label .. " ERROR " .. Show(r[2], true) end
    local out = {}
    for i = 2, r.n do out[#out + 1] = Show(r[i]) end
    return label .. " " .. table.concat(out, " ")
end

-- "Creature-0-a-b-c-<npc>-<spawn>": the NPC ID, or the GUID's kind.
local function npcOf(guid)
    if secret(guid) then return "<secret>" end
    if type(guid) ~= "string" then return Show(guid) end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind then return kind .. ":" .. id end
    return (guid:match("^(%a+)") or "?")
end

local function realQuantity()
    local ci = rawget(_G, "C_CurrencyInfo")
    if not (ci and ci.GetCurrencyInfo) then return "ABSENT" end
    local ok, info = pcall(ci.GetCurrencyInfo, REAL_CURRENCY)
    if not ok then return "ERROR" end
    if secret(info) then return "<secret>" end
    if type(info) ~= "table" then return Show(info) end
    return Show(info.quantity)
end

local function realItems()
    local item = rawget(_G, "C_Item")
    if not (item and item.GetItemCount) then return "ABSENT" end
    local ok, n = pcall(item.GetItemCount, REAL_ITEM)
    return ok and Show(n) or "ERROR"
end

local RNAMES = { [0] = "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map", "Chat" }
local function restrictions()
    local ra = rawget(_G, "C_RestrictedActions")
    local get = ra and ra.GetAddOnRestrictionState
    if type(get) ~= "function" then return "restrictions ABSENT" end
    local out = {}
    for t = 0, 5 do
        local ok, s = pcall(get, t)
        out[#out + 1] = RNAMES[t] .. "=" .. (ok and Show(s) or "ERR")
    end
    return "restrictions " .. table.concat(out, " ")
end

local function context(label)
    say(label .. ": " .. tuple("instance", rawget(_G, "GetInstanceInfo")))
    say(label .. ": level " .. Show((select(2, pcall(UnitLevel, "player")))) .. ", reals " .. realQuantity() ..
        ", real items " .. realItems() .. ", " .. restrictions())
end

--------------------------------------------------------------------------------
-- The loot window

local function lootWindow(event, ...)
    say(event .. " payload " .. tuple("", function(...) return ... end, ...))
    local okN, n = pcall(GetNumLootItems)
    say("  rows " .. (okN and Show(n) or "ERROR") .. ", reals now " .. realQuantity())
    if not okN or secret(n) or type(n) ~= "number" then return end
    for i = 1, n do
        local r = Probe.Pack(pcall(GetLootSlotInfo, i))
        local info
        if r[1] then
            -- texture, item, quantity, currencyID, quality, locked, isQuestItem, questID, isActive, isCoin
            info = ("name=%s qty=%s currencyID=%s quality=%s locked=%s quest=%s coin=%s"):format(
                Show(r[3]), Show(r[4]), Show(r[5]), Show(r[6]), Show(r[7]), Show(r[8]), Show(r[11]))
        else
            info = "info ERROR " .. Show(r[2], true)
        end
        local okT, slotType = pcall(GetLootSlotType, i)
        local okL, link = pcall(GetLootSlotLink, i)
        local linkInfo = "nil"
        if okL and type(link) == "string" and not secret(link) then
            linkInfo = link:match("|H(%a+:%d+)") or "link?"
        elseif okL then linkInfo = Show(link) end
        local sources = {}
        local s = Probe.Pack(pcall(GetLootSourceInfo, i))
        if s[1] then
            for k = 2, s.n, 2 do sources[#sources + 1] = npcOf(s[k]) .. " x" .. Show(s[k + 1]) end
        end
        say(("  row %d: type=%s %s link=%s source=%s"):format(i, okT and Show(slotType) or "ERR", info, linkInfo,
            #sources > 0 and table.concat(sources, ", ") or "none"))
    end
end

--------------------------------------------------------------------------------
-- Events

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL",
    "ADDON_RESTRICTION_STATE_CHANGED", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED",
    "CURRENCY_DISPLAY_UPDATE", "CHAT_MSG_CURRENCY", "CHAT_MSG_LOOT", "BAG_UPDATE_DELAYED",
}

local lastItems
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        context("PEW")
    elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" or event == "BOSS_KILL" then
        -- encounterID, encounterName, difficultyID, groupSize, success (END)
        local a = Probe.Pack(...)
        local parts = {}
        for i = 1, math.min(a.n, 5) do parts[#parts + 1] = Show(a[i]) end
        say(event .. " " .. table.concat(parts, " "))
        context("  " .. event)
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        local t, s = ...
        say(("RESTRICTION type=%s (%s) state=%s"):format(Show(t), (not secret(t) and RNAMES[t]) or "?", Show(s)))
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        lootWindow(event, ...)
    elseif event == "LOOT_SLOT_CLEARED" then
        say("LOOT_SLOT_CLEARED " .. Show((...)) .. ", reals now " .. realQuantity())
    elseif event == "LOOT_CLOSED" then
        say("LOOT_CLOSED, reals now " .. realQuantity())
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        local id = ...
        if secret(id) or id == nil or id == REAL_CURRENCY then
            say("CURRENCY_DISPLAY_UPDATE " .. tuple("", function(...) return ... end, ...) ..
                " -> reals " .. realQuantity())
        end
    elseif event == "CHAT_MSG_CURRENCY" or event == "CHAT_MSG_LOOT" then
        local text = ...
        local guid = select(12, ...)
        local ours
        if not secret(guid) and type(guid) == "string" then
            local okG, me = pcall(UnitGUID, "player")
            ours = okG and not secret(me) and guid == me
        end
        local names
        if secret(text) then names = "<secret>"
        elseif type(text) == "string" then
            names = (text:find("currency:" .. REAL_CURRENCY, 1, true) or text:find("item:" .. REAL_ITEM .. ":", 1, true))
                and "names the Real" or "other"
        end
        if event == "CHAT_MSG_CURRENCY" or names == "names the Real" or names == "<secret>" then
            say(("%s ours=%s text=%s guid=%s"):format(event, Show(ours), Show(names, true), Probe.Shape(guid)))
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        local n = realItems()
        if n ~= lastItems then
            say("real items in bags " .. Show(lastItems, true) .. " -> " .. n)
            lastItems = n
        end
    end
end)

Probe:Command("state", function() context("state") end, "the instance, level, reals and restrictions now")
Probe:Command("clear", function() Probe:ClearLog(); say("log cleared") end, "empty the saved log")

local boot = CreateFrame("Frame")
Probe:RegisterEvents(boot, { "ADDON_LOADED" })
boot:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    Probe:Ready()
    if type(LootBossProbeDB) ~= "table" then LootBossProbeDB = {} end
    if type(LootBossProbeDB.log) ~= "table" then LootBossProbeDB.log = {} end
    Probe:UseLog(LootBossProbeDB.log, MAX_LOG)
    LootBossProbeDB.loads = (LootBossProbeDB.loads or 0) + 1
    Probe:RegisterEvents(frame, EVENTS)
    lastItems = realItems()
    say("loaded (" .. LootBossProbeDB.loads .. " loads). Recording boss kills and loot; /fp lootboss state")
end)

NS._test = { Probe = Probe }
