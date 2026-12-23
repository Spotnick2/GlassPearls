-- Pearls/Reals.lua: loot the boss's Real (#26). Each listed dungeon boss gives
-- every character a Tarnished Undermine Real (currency 3469) once a day, as a
-- loot row on its corpse. After a kill whose Real isn't taken today, this
-- reminds you to check the corpse: a centre text (Core/Notice.lua), a chat line
-- and a sound. It reads only: events, the loot window and the currency; it
-- loots, clicks and sends nothing.
--
-- Measured (LootBossProbe, 71346, Lower Blackrock Spire, docs/FOREVER-PROBE.md):
-- ENCOUNTER_START / _END are plain and fire in combat (no BOSS_KILL); the Real is
-- a Currency row (type 3, currencyID 3469) readable at LOOT_READY, whose
-- GetLootSourceInfo gives the boss's plain Creature GUID; taking it fires
-- CURRENCY_DISPLAY_UPDATE(3469, total, change) then LOOT_SLOT_CLEARED twice for
-- the slot, in one frame; a second LOOT_READY follows LOOT_OPENED, cleared rows
-- reading type 0. The plan and Codex's five rounds are on #26.
--
-- A kill (ENCOUNTER_END, a listed ID, success 1, inside a listed dungeon, level
-- 52 or more, plainly) makes its key pending unless it is done today, was
-- credited in the last RECENT s, or the character is at the cap. A pending boss
-- ends when its Real is credited, when its own corpse is opened complete with no
-- Real (a boss with one corpse only), on leaving the dungeon, when the player
-- dismisses it (/gpearls reals dismiss), or when the pearl is switched off.
-- Credit pairs a cleared Real slot (whose source NPCs all name one key) with a
-- currency gain, oldest with oldest, in either order: no gain
-- without its own cleared slot is ever credited, and nothing falls back to a
-- pending boss. Reminders: at most ALERTS per boss, the first WAIT s after the
-- kill out of combat (else at the fight's end), then at each later fight's end.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local D = GP.RealsData
local R = {}
GP.Reals = R

R.KEY = "reals"
R.CURRENCY = 3469
R.WAIT = 8              -- s after a kill before the first reminder
R.ALERTS = 3            -- reminders per boss, the leaving line included
R.CLEARED_KEEP = 15     -- s a cleared Real slot waits for its gain
R.GAIN_KEEP = 2         -- s a gain waits for its cleared slot
R.RECENT = 60           -- s a credited key makes no pending entry (a Real looted before its kill event)
R.RESTORE_AGE = 1800    -- s a pending boss survives a /reload
R.MIN_LEVEL = 52        -- the guide's "level 52 and over"
R.LOG_MAX = 20
R.LOG_WINDOW = 60       -- s an ENCOUNTER_END is named in the log
R.DAY = 86400
R.REAL_FALLBACK = "Tarnished Undermine Real"

local events = CreateFrame("Frame")
local state = {
    pending = {},       -- [key] = { key, name, at, server, map, alerts, id }
    recent = {},        -- [key] = GetTime() of its credit
    cleared = {},       -- { key, at }, oldest first
    gains = {},         -- { at }, oldest first
    window = nil,       -- the open loot window's evidence
    map = nil,          -- the instance the pending bosses are in
    lastQty = nil,
    lastEnd = nil,      -- { id, at } of the last plain ENCOUNTER_END
    restored = false,   -- the first PLAYER_ENTERING_WORLD after Enable was handled
    seq = 0,
}
R.state = state

local function setting(name) return GP.Pearls.Setting(R.KEY, name) end

-- v when it is a plain value of type t, else nil. Secrecy first: a secret is never compared.
local function plain(v, t)
    if API.IsSecret(v) or type(v) ~= t then return nil end
    return v
end

-- One client call's first value, plain; nil when it threw or is secret.
local function ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or API.IsSecret(v) then return nil end
    return v
end

local function pack(...) return { n = select("#", ...), ... } end

local function now() return GetTime() end

local function server()
    local t = plain(ask(GetServerTime), "number")
    return t
end

local function escape(s) return (s:gsub("|", "||")) end

local function db()
    local c = GP.charDB
    if type(c) ~= "table" then return nil end
    local r = c.reals
    if type(r) ~= "table" then r = {}; c.reals = r end
    if type(r.done) ~= "table" then r.done = {} end
    if type(r.pending) ~= "table" then r.pending = {} end
    if type(r.log) ~= "table" then r.log = {} end
    return r
end

-- What was saved: stale or malformed stamps, pending entries and log rows go, and
-- the rows of an NPC the list has since gained.
function R.Clean()
    local r = db()
    if not r then return end
    local t = server()
    for k, v in pairs(r.done) do
        if type(k) ~= "string" or type(v) ~= "number" or (t and (v <= t or v > t + R.DAY)) then r.done[k] = nil end
    end
    local keep = {}
    for _, e in ipairs(r.pending) do
        if type(e) == "table" and type(e.key) == "string" and D.mapByKey[e.key] and type(e.map) == "number"
            and type(e.server) == "number" and type(e.alerts) == "number" then
            keep[#keep + 1] = { key = e.key, map = e.map, server = e.server, alerts = e.alerts }
        end
    end
    r.pending = keep
    local log = {}
    for _, e in ipairs(r.log) do if type(e) == "table" and not D.byNpc[e.npc or 0] then log[#log + 1] = e end end
    while #log > R.LOG_MAX do table.remove(log, 1) end
    r.log = log
end

--------------------------------------------------------------------------------
-- Reads

-- The listed dungeon the player is in (its instance ID), or nil.
function R.Dungeon()
    local inside = ask(IsInInstance)
    if inside ~= true then return nil end
    local ok, r = pcall(function() return pack(GetInstanceInfo()) end)
    if not ok then return nil end
    local id = plain(r[8], "number")
    if id and D.dungeons[id] then return id end
    return nil
end

-- Where the player is, for leaving: an instance ID (0 outdoors), or nil when it
-- can't be read.
function R.Where()
    local inside = ask(IsInInstance)
    if inside == false then return 0 end
    if inside ~= true then return nil end
    local ok, r = pcall(function() return pack(GetInstanceInfo()) end)
    if not ok then return nil end
    return plain(r[8], "number")
end

-- Level 52 or more, plainly; anything else fails closed.
function R.LevelOK()
    local lvl = plain(ask(UnitLevel, "player"), "number")
    return lvl ~= nil and lvl >= R.MIN_LEVEL
end

-- The Real's currency info: quantity, maxQuantity, name (each plain or nil).
function R.Currency()
    local info = ask(C_CurrencyInfo.GetCurrencyInfo, R.CURRENCY)
    if type(info) ~= "table" then return nil end
    local ok, q, m, name = pcall(function() return info.quantity, info.maxQuantity, info.name end)
    if not ok then return nil end
    return plain(q, "number"), plain(m, "number"), plain(name, "string")
end

-- At the cap: a plain quantity at or above a plain maximum above 0.
function R.AtCap()
    local q, m = R.Currency()
    return q ~= nil and m ~= nil and m > 0 and q >= m
end

function R.RealName()
    local _, _, name = R.Currency()
    if name and name ~= "" then return name end
    return R.REAL_FALLBACK
end

-- When today's Reals come back (a server time), or nil when no reset time can
-- be read plainly.
function R.ResetAt()
    local t = server()
    if not t then return nil end
    local left = plain(C_DateAndTime and ask(C_DateAndTime.GetSecondsUntilDailyReset), "number")
    if not left or left <= 0 or left > R.DAY then left = plain(ask(GetQuestResetTime), "number") end
    if not left or left <= 0 or left > R.DAY then return nil end
    return t + left
end

function R.IsDone(key)
    local r, t = db(), server()
    local v = r and r.done[key]
    return type(v) == "number" and t ~= nil and v > t and v <= t + R.DAY
end

-- An NPC ID from a plain Creature or Vehicle GUID.
function R.NpcID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

--------------------------------------------------------------------------------
-- Pending bosses

local function savePending()
    local r = db()
    if not r then return end
    local list = {}
    for _, key in ipairs(D.keys) do
        local e = state.pending[key]
        if e then list[#list + 1] = { key = key, map = e.map, server = e.server, alerts = e.alerts } end
    end
    -- A restore still waiting for a readable place and time keeps what it will judge.
    if not state.restored then
        for _, e in ipairs(r.pending) do
            if type(e) == "table" and not state.pending[e.key] then list[#list + 1] = e end
        end
    end
    r.pending = list
end

-- After a /reload: once the place and the server time read plainly, what was saved comes
-- back (the same instance, under RESTORE_AGE, not done), due at the next fight's end. Until
-- then the saved list waits: savePending keeps it. Tried at each loading screen and kill.
function R.TryRestore()
    if state.restored then return end
    local where, t = R.Where(), server()
    if where == nil or t == nil then return end
    state.restored = true
    local r = db()
    if not r then return end
    for _, e in ipairs(r.pending) do
        if type(e) == "table" and type(e.key) == "string" and type(e.map) == "number" and type(e.server) == "number"
            and type(e.alerts) == "number" and D.mapByKey[e.key] and e.map == where and t - e.server >= 0
            and t - e.server < R.RESTORE_AGE and not R.IsDone(e.key) and not state.pending[e.key] then
            state.seq = state.seq + 1
            state.pending[e.key] = { key = e.key, at = now() - R.WAIT, server = e.server, map = e.map,
                alerts = math.min(e.alerts, R.ALERTS), id = state.seq }
            state.map = where
        end
    end
    savePending()
end

local function nameOf(e) return e.name or D.names[e.key] or "a boss" end

local function anyPending() return next(state.pending) ~= nil end

local function dropAll()
    state.pending = {}
    state.map = nil
    savePending()
end

-- The player's own end to the reminders (#218): every pending boss goes, one a restore
-- still waits for too. None is counted as done: a later kill reminds again.
function R.Dismiss()
    R.TryRestore()
    local names, r = {}, db()
    for _, key in ipairs(D.keys) do
        local e = state.pending[key]
        for _, s in ipairs(not e and not state.restored and r and r.pending or {}) do
            if type(s) == "table" and s.key == key then e = s end
        end
        if e then names[#names + 1] = escape(nameOf(e)) end
    end
    state.restored = true
    dropAll()
    if #names == 0 then
        API.Print("Reals: no reminder was waiting.")
    else
        API.Print(("Reals: no more reminders for %s, until you kill them again."):format(table.concat(names, ", ")))
    end
end

-- A boss settled while a restore still waits: its saved entry goes too, so the
-- restore can't bring it back (Codex on #206).
local function forgetWaiting(key)
    local r = db()
    if state.restored or not r then return false end
    local keep, gone = {}, false
    for _, e in ipairs(r.pending) do
        if type(e) == "table" and e.key == key then gone = true else keep[#keep + 1] = e end
    end
    r.pending = keep
    return gone
end

-- The boss is no longer pending, here or in a restore still waiting.
local function settle(key)
    local waiting = forgetWaiting(key)
    if state.pending[key] then
        state.pending[key] = nil
        savePending()
        return true
    end
    return waiting
end

function R.Credit(key)
    local at = R.ResetAt()
    local r = db()
    if at and r then r.done[key] = at end
    state.recent[key] = now()
    settle(key)
end

-- Remind for every pending boss `due` says is due: one centre text, one chat
-- line, one sound. The cap is read first: at it, every pending boss goes.
local function deliver(due)
    if R.AtCap() then dropAll() return end
    local list = {}
    for _, key in ipairs(D.keys) do
        local e = state.pending[key]
        if e and e.alerts < R.ALERTS and due(e) then list[#list + 1] = e end
    end
    if #list == 0 then return end
    local names = {}
    for _, e in ipairs(list) do
        e.alerts = e.alerts + 1
        names[#names + 1] = escape(nameOf(e))
    end
    savePending()
    local real = escape(R.RealName())
    if #list == 1 then
        GP.Notice.Show(("Check %s for your %s"):format(names[1], real))
    else
        GP.Notice.Show(("Check %d bosses for your %s"):format(#list, real))
    end
    API.Print(("Check %s for your %s."):format(table.concat(names, ", "), real))
    if setting("sound") then
        local ok, willPlay = pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
        if not ok then API.Fail("reals sound", willPlay)
        elseif willPlay == false then API.Fail("reals sound", "refused") end
    end
end

local function ripe(e) return now() - e.at >= R.WAIT end

-- The first reminder, WAIT s after a kill, out of combat only.
local function firstDue(key, id)
    local e = state.pending[key]
    if not e or e.id ~= id or e.alerts > 0 then return end
    if API.InCombat() then return end            -- the fight's end will say it
    deliver(function(x) return x.alerts == 0 and ripe(x) end)
end

function R.Kill(encounterID, name, success)
    R.TryRestore()                                -- a restore still waiting goes first
    local id = plain(encounterID, "number")
    if not id then return end
    state.lastEnd = { id = id, at = now() }
    local key = D.byEncounter[id]
    if not key or plain(success, "number") ~= 1 then return end
    local map = R.Dungeon()
    if not map or D.mapByKey[key] ~= map or not R.LevelOK() then return end
    if state.pending[key] then return end         -- its other encounter ID: the same boss
    if R.IsDone(key) then return end
    local r = state.recent[key]
    if r and now() - r < R.RECENT then return end
    if R.AtCap() then return end
    state.seq = state.seq + 1
    local e = { key = key, name = plain(name, "string"), at = now(), server = server() or 0, map = map, alerts = 0,
        id = state.seq }
    if e.name == "" then e.name = nil end
    state.pending[key] = e
    state.map = map
    savePending()
    C_Timer.After(R.WAIT, function() firstDue(key, e.id) end)
end

--------------------------------------------------------------------------------
-- Credit: a cleared Real slot paired with a gain

local function prune()
    local t = now()
    while state.cleared[1] and t - state.cleared[1].at > R.CLEARED_KEEP do table.remove(state.cleared, 1) end
    while state.gains[1] and t - state.gains[1].at > R.GAIN_KEEP do table.remove(state.gains, 1) end
end

local function pair()
    prune()
    while state.cleared[1] and state.gains[1] do
        local c = table.remove(state.cleared, 1)
        table.remove(state.gains, 1)
        R.Credit(c.key)
    end
end

function R.Gain(currencyType, quantity, change)
    if plain(currencyType, "number") ~= R.CURRENCY then return end
    local q, d = plain(quantity, "number"), plain(change, "number")
    local gained
    if d then
        gained = d > 0
    elseif q and state.lastQty then
        gained = q > state.lastQty
    end
    if q then state.lastQty = q end
    if not gained then return end
    state.gains[#state.gains + 1] = { at = now() }
    pair()
end

--------------------------------------------------------------------------------
-- The loot window's evidence

local function logUnlisted(npc)
    local r = db()
    local map = R.Dungeon()
    if not r or not map then return end
    local e = state.lastEnd
    r.log[#r.log + 1] = { npc = npc, encounter = (e and now() - e.at <= R.LOG_WINDOW) and e.id or nil, map = map,
        t = server() }
    while #r.log > R.LOG_MAX do table.remove(r.log, 1) end
end

-- One row's source NPCs' keys, whether every source resolved, its plain GUIDs and
-- the NPCs no key names.
local function sources(slot)
    local ok, s = pcall(function() return pack(GetLootSourceInfo(slot)) end)
    if not ok then return {}, false, {}, {} end
    local keys, all, any, guids, unlisted = {}, true, false, {}, {}
    for i = 1, s.n, 2 do
        local guid = s[i]
        local secret = API.IsSecret(guid)              -- before any comparison
        if secret or guid ~= nil then
            any = true
            local isPlain = not secret and type(guid) == "string"
            if isPlain then guids[guid] = true end
            local npc = isPlain and R.NpcID(guid) or nil
            local key = npc and D.byNpc[npc]
            if key then
                keys[key] = true
            else
                all = false
                if npc then unlisted[#unlisted + 1] = npc end
            end
        end
    end
    return keys, all and any, guids, unlisted
end

local function overlap(a, b)
    for g in pairs(a) do if b[g] then return true end end
    return false
end

local function newWindow()
    state.window = { slots = {}, corpseKeys = {}, complete = true }
    local q = R.Currency()                         -- the baseline for a gain whose change can't be read
    if q then state.lastQty = q end
end

-- Read the open window's rows into its evidence; later reads add, never erase.
function R.ReadLoot()
    local w = state.window
    if not w then return end
    local n = plain(ask(GetNumLootItems), "number")
    if not n then w.complete = false return end
    if n <= 0 then return end
    w.read = true
    local CURRENCY_TYPE = Enum.LootSlotType and Enum.LootSlotType.Currency or 3
    for slot = 1, n do
        local rec = w.slots[slot]
        if not rec then rec = {}; w.slots[slot] = rec end
        local typ = plain(ask(GetLootSlotType, slot), "number")
        if not typ then
            w.complete = false
        elseif typ == 0 then
            -- Cleared before this window first saw it (another handler looted first): unknown.
            if not rec.typed then w.complete = false end
        elseif typ == CURRENCY_TYPE then
            local ok, info = pcall(function() return pack(GetLootSlotInfo(slot)) end)
            local cid = ok and plain(info[4], "number")
            if not cid then
                w.complete = false
            elseif cid == R.CURRENCY then
                rec.real = true
                w.hasReal = true
            end
        end
        if typ and typ ~= 0 then rec.typed = true end
        local keys, resolved, guids, unlisted = sources(slot)
        if next(guids) then
            -- Another corpse's row in a slot this window saw: its close never came. A new window,
            -- before anything of this read is kept or logged.
            if rec.guids and not overlap(rec.guids, guids) then
                newWindow()
                return R.ReadLoot()
            end
            rec.guids = rec.guids or guids
        end
        if rec.real then
            for _, npc in ipairs(unlisted) do
                if not (rec.logged and rec.logged[npc]) then
                    rec.logged = rec.logged or {}
                    rec.logged[npc] = true
                    logUnlisted(npc)
                end
            end
        end
        for key in pairs(keys) do w.corpseKeys[key] = true end
        if rec.real and rec.realKey == nil then
            local only, count = nil, 0
            for key in pairs(keys) do only, count = key, count + 1 end
            if resolved and count == 1 then rec.realKey = only end
        end
    end
    -- Its own corpse opened, read whole, with no Real: that boss is retired, not done.
    if w.read and w.complete and not w.hasReal then
        for key in pairs(w.corpseKeys) do
            if not D.shared[key] then settle(key) end
        end
    end
end

local function lootOpened()
    R.TryRestore()                                -- a restore still waiting goes first
    if not state.window then newWindow() end
    R.ReadLoot()
end

-- Faster loot calls this just before its first LootSlot: a row it takes may clear inside the
-- call, and its handler may run before ours (#206).
function R.BeforeLoot()
    if R.enabled then lootOpened() end
end

local function slotCleared(slot)
    local s = plain(slot, "number")
    local w = state.window
    if not w and state.closed and now() - state.closed.at <= R.GAIN_KEEP then w = state.closed.w end
    local rec = s and w and w.slots[s]
    if not rec or not rec.real or not rec.realKey or rec.handled then return end
    rec.handled = true                            -- the client clears a slot twice
    state.cleared[#state.cleared + 1] = { key = rec.realKey, at = now() }
    pair()
end

--------------------------------------------------------------------------------
-- Entering the world: restore after a /reload, or leave

local function entering()
    state.cleared, state.gains, state.window, state.closed = {}, {}, nil, nil
    R.TryRestore()
    local where = R.Where()
    if not anyPending() or where == nil or where == state.map then return end
    -- Dead or a ghost (released after a wipe: the corpses wait inside), or unreadable: kept.
    if ask(UnitIsDeadOrGhost, "player") ~= false then return end
    if not R.AtCap() then
        local real = escape(R.RealName())
        for _, key in ipairs(D.keys) do
            local e = state.pending[key]
            if e and e.alerts < R.ALERTS then
                API.Print(("%s's %s wasn't seen looted before you left."):format(escape(nameOf(e)), real))
            end
        end
    end
    dropAll()
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        API.NoteCombat(event)
        if event == "PLAYER_REGEN_ENABLED" then deliver(ripe) end
    elseif event == "ENCOUNTER_END" then
        local id, name, _, _, success = ...
        R.Kill(id, name, success)
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        lootOpened()
    elseif event == "LOOT_SLOT_CLEARED" then
        slotCleared(...)
    elseif event == "LOOT_CLOSED" then
        -- A clear just after the close still belongs to it (the client sends LOOT_CLOSED twice).
        if state.window then state.closed = { w = state.window, at = now() } end
        state.window = nil
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        R.Gain(...)
    elseif event == "PLAYER_ENTERING_WORLD" then
        entering()
    end
end)

--------------------------------------------------------------------------------
-- The report

local function age(e)
    local s = math.floor(now() - e.at + 0.5)
    if s < 60 then return s .. " s" end
    return math.floor(s / 60) .. " min"
end

local function report(arg)
    if arg == "dismiss" then R.Dismiss() return end
    if arg == "test" then
        local real = escape(R.RealName())
        local name = D.names.omokk or "Highlord Omokk"
        GP.Notice.Show(("Check %s for your %s"):format(escape(name), real))
        API.Print(("Reals: a test. Check %s for your %s."):format(escape(name), real))
        if setting("sound") then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
        return
    end
    local q, m = R.Currency()
    local here = R.Dungeon()
    local lvl = plain(ask(UnitLevel, "player"), "number")
    API.Print(("Reals: %s; %s %s of %s; level %s%s."):format(R.enabled and "on" or "off", escape(R.RealName()),
        tostring(q), tostring(m), tostring(lvl), here and (", in " .. D.dungeonNames[here]) or ""))
    local byMap, order = {}, {}
    for _, key in ipairs(D.keys) do
        if R.IsDone(key) then
            local map = D.mapByKey[key]
            if not here or map == here then
                if not byMap[map] then byMap[map] = {}; order[#order + 1] = map end
                table.insert(byMap[map], D.names[key])
            end
        end
    end
    if #order == 0 then
        API.Print(here and "  Done today here: none." or "  Done today: none.")
    end
    for _, map in ipairs(order) do
        API.Print(("  Done today in %s: %s."):format(D.dungeonNames[map], escape(table.concat(byMap[map], ", "))))
    end
    local any = false
    for _, key in ipairs(D.keys) do
        local e = state.pending[key]
        if e then
            any = true
            API.Print(("  Waiting: %s, %d of %d reminders, killed %s ago."):format(escape(nameOf(e)), e.alerts,
                R.ALERTS, age(e)))
        end
    end
    API.Print(any and "  /gpearls reals dismiss stops these reminders." or "  Waiting: none.")
    local r = db()
    if r and #r.log > 0 then
        API.Print("  A Real from an unlisted NPC (for the boss list):")
        for _, e in ipairs(r.log) do
            API.Print(("    NPC %s, encounter %s, instance %s."):format(tostring(e.npc), tostring(e.encounter),
                tostring(e.map)))
        end
    end
end

--------------------------------------------------------------------------------
-- The pearl

local function configure(panel, refreshers)
    local P = GP.Pearls
    local sound, refreshSound = GP.UI.Check(panel, "Play a sound", function() return P.Setting(R.KEY, "sound") end,
        function(on) P.SetSetting(R.KEY, "sound", on) end, { tip = "The raid warning sound, with each reminder." })
    sound:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, 0)
    refreshers[#refreshers + 1] = refreshSound
    local test = GP.UI.Button(panel, "Test", 80, function() report("test") end)
    test:SetPoint("TOPLEFT", sound, "BOTTOMLEFT", 4, -10)
    local dismiss = GP.UI.Button(panel, "Dismiss waiting", 140, R.Dismiss)
    dismiss:SetPoint("LEFT", test, "RIGHT", 8, 0)
    local note = GP.UI.Label(panel,
        "Blackrock Depths, Blackrock Spire, Dire Maul, Scholomance, Stratholme, Sunken Temple, Blackmaw Hold and "
            .. "the Shaper's Terrace, from level 52. A Real is seen taken only from the loot window: one taken while "
            .. "this was off, or by another add-on's window, isn't known, so the reminder says \"check\".",
        "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", test, "BOTTOMLEFT", 0, -12)
    note:SetWidth(380)
    note:SetWordWrap(true)
end

local function enable()
    R.enabled = true
    R.Clean()
    state.restored = false
    state.lastQty = (R.Currency())
    API.RegisterEvents(events, { "ENCOUNTER_END", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED",
        "CURRENCY_DISPLAY_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" })
end

local function disable()
    R.enabled = false
    events:UnregisterAllEvents()
    state.cleared, state.gains, state.window, state.closed, state.recent = {}, {}, nil, nil, {}
    state.restored = true                         -- switched off: nothing saved waits
    dropAll()
end

GP.Pearls.Register({
    key = R.KEY,
    name = "Loot the boss's Real",
    desc = "After a dungeon boss whose Tarnished Undermine Real you haven't taken today, reminds you to loot it.",
    help = "In the dungeons whose bosses each give a Tarnished Undermine Real once a day (Blackrock Depths and Spire, "
        .. "Dire Maul, Scholomance, Stratholme, Sunken Temple, Blackmaw Hold, the Shaper's Terrace), from level 52: "
        .. "after you kill one whose Real you haven't taken today, \"Check <boss> for your Real\" in the middle of the "
        .. "screen and in your chat, with a sound. The first comes 8 seconds after the kill (or when the fight ends), "
        .. "then one after each later fight, three at most; leaving the dungeon says the ones still waiting. Taking "
        .. "the Real from the loot window ends it and counts the boss as done until the daily reset. Opening that "
        .. "boss's corpse with no Real on it ends it too, and so does /gpearls reals dismiss, for every "
        .. "boss waiting. Nothing at the cap. Bosses are recognized by their IDs, never their names. /gpearls reals shows what's done today and what's waiting. Verified in "
        .. "Lower Blackrock Spire and Stratholme only.",
    default = true,
    category = "Loot & Bags",
    section = "Loot",
    defaults = { sound = true },
    Enable = enable,
    Disable = disable,
    configure = configure,
    commands = { reals = { run = report,
        help = "[dismiss or test] - the bosses done today and waiting; end the reminders; a test reminder" } },
})

R._test = { events = events, state = state }
