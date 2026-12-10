-- Pearls/Mute.lua: mute noisy sounds (#200). While a mailbox, a merchant or the
-- auction house is open (or always), the sound files of the groups switched on
-- are muted: the wolves' idle sounds (the shamans' Ghost Wolves standing around
-- the auction house), Alchemy's crafting, and the shared crafting loop.
--
-- Measured with MuteProbe on 71346 (docs/FOREVER-PROBE.md): the files are the
-- ones the owner heard; MuteSoundFile / UnmuteSoundFile return nothing; a mute
-- stops a sound already playing and survives /reload (a logout: unmeasured). No
-- API reads a mute, and a mute has no owner: unmuting a file also undoes another
-- add-on's mute of it (the help says so).
--
-- One reconciler. `held` (saved, GlassPearlsDB.mute.held) is the cleanup
-- evidence: files we may have muted. `applied` (memory) is the files muted in
-- this UI session. A pass mutes every wanted file not applied, and unmutes every
-- held or applied file no longer wanted. The first pass after a load re-mutes a
-- held file whatever the client kept, as an unmute then a mute: whether two mutes
-- stack is unmeasured, and this leaves one either way. A record goes only after a
-- successful call; a throw keeps it, recorded once per file and session, and the
-- next pass retries (a loading screen runs one, also while off). The registry's
-- Start runs a pass with the pearl on or off, so what a reload, crash or logout
-- left held is put right at the next login. Limit: `held` is per WoW account and
-- a mute is the client's, so switching accounts without exiting, with files
-- muted (a logout's effect is unmeasured), can leave them muted until the first
-- account logs in again or the client exits.
-- Windows: each kind's own show and close events, and the interaction manager's
-- PLAYER_INTERACTION_MANAGER_FRAME_SHOW / _HIDE for the same three types (Blizzard's
-- frames close on its HIDE, PlayerInteractionFrameManager.lua:174).
-- Codex: three rounds to consensus.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local M = {}
GP.Mute = M

M.KEY = "mute"
M.WHEN = { "windows", "always" }
-- Each file with its soundkit (SoundKitEntry, 71346); #200 has the trace.
M.GROUPS = {
    { key = "wolves", name = "Wolves",
      tip = "The shamans' Ghost Wolves standing around the auction house: every wolf's idle, alert and aggro "
          .. "sounds go quiet, hunter pets' included.",
      files = { 564211, 564217,                         -- soundkit 1018, CreatureSoundData 43's fidget (heard)
                564224,                                 -- soundkit 1108: alert
                564222 } },                             -- soundkit 390: aggro
    { key = "alchemy", name = "Alchemy crafting",
      tip = "Alchemy's crafting sound, and poisons' and a few others' that share it.",
      files = { 569793, 569802, 569812 } },             -- soundkit 1105
    { key = "crafting", name = "Crafting: First Aid, Tailoring, Cooking, stones",
      tip = "The crafting loop most professions share (First Aid, Tailoring, Cooking, sharpening stones and "
          .. "more), First Aid's bandage sound, and the stones' finish.",
      files = { 569815,                                 -- soundkits 6425 and 342529: the shared loop
                567944,                                 -- soundkit 48: First Aid
                568424 } },                             -- soundkit 6714: sharpening stones' finish
}
-- The windows: each kind's show and close events, and its interaction type's name.
M.WINDOWS = {
    mail = { show = "MAIL_SHOW", close = "MAIL_CLOSED", type = "MailInfo" },
    merchant = { show = "MERCHANT_SHOW", close = "MERCHANT_CLOSED", type = "Merchant" },
    auction = { show = "AUCTION_HOUSE_SHOW", close = "AUCTION_HOUSE_CLOSED", type = "Auctioneer" },
}

local events = CreateFrame("Frame")
local guard = CreateFrame("Frame")   -- PLAYER_LEAVING_WORLD from the first Enable (or a Start with files still held), also while off
local byEvent = {}
M.EVENTS = { "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }
for kind, w in pairs(M.WINDOWS) do
    byEvent[w.show], byEvent[w.close] = { kind, true }, { kind, nil }
    M.EVENTS[#M.EVENTS + 1] = w.show
    M.EVENTS[#M.EVENTS + 1] = w.close
end
table.sort(M.EVENTS)

-- The window kind of an interaction type, when the type is a plain number of ours.
local function kindOf(t)
    local types = Enum and Enum.PlayerInteractionType
    if type(t) ~= "number" or API.IsSecret(t) or type(types) ~= "table" then return nil end
    for kind, w in pairs(M.WINDOWS) do
        if types[w.type] == t then return kind end
    end
end

-- on: between Enable and Disable (the registry marks a pearl live only after its
-- callback returns); open: the window kinds open now; applied: muted this session;
-- failed: "mute <id>" / "unmute <id>" already recorded this session.
local state = { on = false, open = {}, applied = {}, failed = {} }
M.state = state

local function say(msg) API.Print(msg) end
local function setting(name) return GP.Pearls.Setting(M.KEY, name) end

-- The saved ledger, whole positive numbers only (a corrupt entry is dropped).
local function held()
    local d = GP.db
    if not d then return {} end
    if type(d.mute) ~= "table" then d.mute = {} end
    if type(d.mute.held) ~= "table" then d.mute.held = {} end
    local h = d.mute.held
    for id, v in pairs(h) do
        if type(id) ~= "number" or id < 1 or id % 1 ~= 0 or v ~= true then h[id] = nil end
    end
    return h
end

local function anyOpen() return next(state.open) ~= nil end

-- The files wanted now: every group switched on, while on and a window is open (or always).
function M.Wanted()
    local want = {}
    if not state.on or (setting("when") ~= "always" and not anyOpen()) then return want end
    for _, g in ipairs(M.GROUPS) do
        if setting(g.key) == true then
            for _, id in ipairs(g.files) do want[id] = true end
        end
    end
    return want
end

local function call(verb, fn, id)
    local ok, err = pcall(fn, id)
    if not ok then
        local key = verb .. " " .. id
        if not state.failed[key] then
            state.failed[key] = true
            API.Fail("mute " .. key, err)
        end
    end
    return ok
end

function M.Reconcile()
    local want, h = M.Wanted(), held()
    local ids = {}
    for id in pairs(want) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        if not state.applied[id] then
            -- Held from before this session: unmute first, so mutes never stack.
            local fresh = not h[id] or call("unmute", UnmuteSoundFile, id)
            if fresh and call("mute", MuteSoundFile, id) then
                state.applied[id], h[id] = true, true
            end
        end
    end
    local gone = {}
    for id in pairs(h) do if not want[id] then gone[id] = true end end
    for id in pairs(state.applied) do if not want[id] then gone[id] = true end end
    ids = {}
    for id in pairs(gone) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        if call("unmute", UnmuteSoundFile, id) then state.applied[id], h[id] = nil, nil end
    end
end

-- A window already open when switched on (by hand at the mailbox, or by sync):
-- its show event came before us. Read, never assumed.
local function adopt()
    local pim, types = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
    if type(pim) ~= "table" or type(pim.IsInteractingWithNpcOfType) ~= "function" or type(types) ~= "table" then
        return
    end
    for kind, w in pairs(M.WINDOWS) do
        local t = types[w.type]
        if type(t) == "number" and not API.IsSecret(t) then
            local ok, v = pcall(pim.IsInteractingWithNpcOfType, t)
            if ok and v == true then state.open[kind] = true end
        end
    end
end

events:SetScript("OnEvent", function(_, event, t)
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        local kind = kindOf(t)
        if not kind then return end
        state.open[kind] = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or nil
    else
        local e = byEvent[event]
        if not e then return end
        state.open[e[1]] = e[2]
    end
    M.Reconcile()
end)

guard:SetScript("OnEvent", function()
    state.open = {}
    M.Reconcile()
end)

function M.Report()
    local on = {}
    for _, g in ipairs(M.GROUPS) do if setting(g.key) == true then on[#on + 1] = g.name end end
    local open = {}
    for kind in pairs(state.open) do open[#open + 1] = kind end
    table.sort(open)
    local muted, pending = {}, {}
    for id in pairs(state.applied) do muted[#muted + 1] = id end
    for id in pairs(held()) do if not state.applied[id] then pending[#pending + 1] = id end end
    table.sort(muted)
    table.sort(pending)
    say(("Mute noisy sounds: %s; %s; groups: %s. Windows open: %s. Muted by this pearl: %s.%s"):format(
        state.on and "on" or "off",
        setting("when") == "always" and "always" or "while a mailbox, merchant or auction house is open",
        #on > 0 and table.concat(on, "; ") or "none",
        #open > 0 and table.concat(open, ", ") or "none",
        #muted > 0 and table.concat(muted, ", ") or "nothing",
        #pending > 0 and (" Still to put right (a call failed): " .. table.concat(pending, ", ") .. ".") or ""))
end

local function configure(panel, refreshers)
    local KEY, P = M.KEY, GP.Pearls
    local head = GP.UI.Header(panel, "Mute")
    head:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    local last = head
    for i, g in ipairs(M.GROUPS) do
        local cb, r = GP.UI.Check(panel, g.name,
            function() return P.Setting(KEY, g.key) end,
            function(on) P.SetSetting(KEY, g.key, on) end,
            { tip = g.tip })
        cb:SetPoint("TOPLEFT", last, "BOTTOMLEFT", i == 1 and -4 or 0, i == 1 and -8 or -4)
        refreshers[#refreshers + 1] = r
        last = cb
    end
    local when = GP.UI.Header(panel, "When", "GameFontNormal")
    when:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -12)
    local lastRadio, _, refresh = GP.UI.Radios(panel, when,
        { { "windows", "While a mailbox, a merchant or the auction house is open" }, { "always", "Always" } },
        function() return P.Setting(KEY, "when") end, function(v) P.SetSetting(KEY, "when", v) end)
    refreshers[#refreshers + 1] = refresh
    local note = GP.UI.Label(panel,
        "Muting is per sound file, for everyone: your own crafting goes quiet too. Another add-on that mutes the "
            .. "same sound is undone when this unmutes it; then choose Always.", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", lastRadio, "BOTTOMLEFT", 4, -10)
    note:SetWidth(380)
    note:SetWordWrap(true)
end

local function enable()
    state.open = {}
    adopt()
    API.RegisterEvents(guard, { "PLAYER_LEAVING_WORLD" })
    API.RegisterEvents(events, M.EVENTS)
    state.on = true
    M.Reconcile()
end

local function disable()
    state.on = false
    state.open = {}
    events:UnregisterAllEvents()
    M.Reconcile()
end

GP.Pearls.Register({
    key = M.KEY,
    name = "Mute noisy sounds",
    desc = "Mutes the Ghost Wolves and the crafting sounds while a mailbox, merchant or auction house is open.",
    help = "While a mailbox, a merchant or the auction house window is open (or always), mutes the sounds of the "
        .. "groups you tick: the wolves' idle, alert and aggro sounds (the shamans' Ghost Wolves around the auction "
        .. "house; every wolf, hunter pets too), Alchemy's crafting, and the crafting loop most professions share (First Aid, "
        .. "Tailoring, Cooking, sharpening stones). A mute is per sound file, so your own crafting goes quiet too. "
        .. "The game has no owner for a mute: when this unmutes a file, another add-on's mute of the same file goes "
        .. "too; with one, choose Always. /gpearls mute shows what is muted.",
    default = false,
    category = "System",
    section = "Sound",
    defaults = { wolves = true, alchemy = true, crafting = true, when = "windows" },
    choices = { when = M.WHEN },
    Enable = enable,
    Disable = disable,
    -- Off at login, a held file whose unmute failed is retried at the next loading
    -- screen: the guard is armed here, since no Enable will (Codex on #201).
    Start = function()
        M.Reconcile()
        if next(held()) then API.RegisterEvents(guard, { "PLAYER_LEAVING_WORLD" }) end
    end,
    configure = configure,
    onSettingChanged = function() M.Reconcile() end,
    commands = { mute = { help = "- what mute noisy sounds has muted", run = function() M.Report() end } },
})

M._test = { events = events, guard = guard }
