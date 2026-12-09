-- Pearls/SpellRanks.lua: low spell ranks (#12). Spells on your action bars, or
-- cast, in a lower rank than one you know; after combat, a popup lists them
-- (Update and Keep per row, Later, Update all; a row's Update is Update all
-- with that row alone, #75), and the spellbook's Update ranks button (#162)
-- does it on demand: a check, then Update all inside its click. The popup,
-- the spellbook button and the gear's panel are
-- Pearls/SpellRanksFrame.lua; the rank groups are Data/SpellRanks.lua
-- (generated from the client's tables): everything here compares spell IDs.
--
-- Low: a spell S of a group, when a higher rank R of that group is known
-- (C_SpellBook.IsSpellKnown, else IsPlayerSpell) and castable as itself: its
-- override (C_Spell.GetOverrideSpell) is R, or a rank of the group at or
-- above R. The highest such R is the one offered. Kept spells (the sync set
-- spellranks.keep) and spells outside the table are never judged; anything
-- unreadable or secret means "can't tell", never "low".
--
-- The scan reads the player's own pages only: the main bar's six, the multi
-- bars (MultiActionBar_GetBarForPage), stance and form bars
-- (C_ActionBar.GetBonusBarIndexForSlot), minus the vehicle, override,
-- temporary-shapeshift, extra and multicast pages, read at scan time
-- (SecureTemplates.lua:671-679). Macros are reported, never edited, and only
-- when their own text names a rank of the spell (#196: a "/cast Flamestrike"
-- casts the highest rank, whatever ID the slot reports).
--
-- Click Casting (#156; measured on 71309, QuirksProbe clickbind): a spell
-- binding keeps the rank it was bound with. Its rows (kind "click") are read
-- from C_ClickBindings.GetProfileInfo and updated, in our click and after the
-- bar rows, by one SetProfileByInfo of the whole profile as read with the low
-- entries' actionID raised, then read back. Never while Blizzard's Click
-- Casting window is open (its Save would write its own copy back), with
-- something on the cursor, or after a bar update stopped.
--
-- When: one debounced scheduler (a generation counter) for login, learning,
-- a spec swap (plus a second pass), slot changes while something is pending
-- or shown, and a low-rank cast. Never in combat (released at
-- PLAYER_REGEN_ENABLED) and never while a class trainer is open (released at
-- TRAINER_CLOSED).
--
-- Update all runs in our button's click, out of combat, with the cursor
-- empty. For each button: pick up the best rank, place it, then read the
-- slot and the cursor again and act only on what was read. A slot read as the
-- best rank counts; a spell of this group on the cursor is cleared (spells are
-- lossless); anything else on the cursor is left alone and said. A failed
-- placement is undone only into an empty slot, never over another action. The
-- first unclean result stops the run. Unmeasured until 2026-11-04 (day one).

local ADDON = ...
GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local SR = {}
GP.SpellRanks = SR

SR.KEY = "spellranks"
SR.KEEP = "spellranks.keep"         -- spells kept low on purpose, a sync set
SR.MAX_SLOT = 180
SR.SLOTS_PER_PAGE = 12
SR.DEBOUNCE = 1.5
SR.LOGIN_DELAY = 8
SR.SWAP_SECOND_PASS = 6
SR.AFTER_COMBAT = 1

local events = CreateFrame("Frame")
local state = {
    gen = 0,                -- the scheduler's generation: only the newest timer runs
    pending = false,        -- a scan is scheduled
    waitCombat = false,     -- one is due after combat
    waitTrainer = false,    -- one is due when the class trainer closes
    trainerOpen = false,
    seen = {},              -- this session: "S>R" pairs already shown
    casts = {},             -- this session: low spell IDs seen cast
    byHand = false,         -- the game refused a change this session
    forbidden = false,      -- ADDON_ACTION_FORBIDDEN during our update
    rows = {},              -- the last scan
}
SR.state = state

local function say(msg) API.Print(msg) end
local function setting(name) return GP.Pearls.Setting(SR.KEY, name) end
local function data() return GP.SpellRankData end
local function Frame() return GP.SpellRanksFrame end

local function plainNumber(v)
    if API.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

local function plainString(v)
    if API.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

--------------------------------------------------------------------------------
-- Judging

-- { group, rank, level } for a spell in the table, else nil.
function SR.Entry(id)
    local d = data()
    return d and type(id) == "number" and d.ranks[id] or nil
end

-- true / false / nil (can't tell).
local function known(id)
    local SB = rawget(_G, "C_SpellBook")
    if SB and SB.IsSpellKnown then
        local ok, v = pcall(SB.IsSpellKnown, id)
        if ok and not API.IsSecret(v) and v == true then return true end
    end
    local isPlayer = rawget(_G, "IsPlayerSpell")
    if isPlayer then
        local ok, v = pcall(isPlayer, id)
        if ok and not API.IsSecret(v) then return v == true end
    end
    return nil
end

-- R casts as itself, or as a rank of its group at or above R.
local function castsAsItself(id, entry)
    local S = rawget(_G, "C_Spell")
    if not (S and S.GetOverrideSpell) then return true end
    local ok, over = pcall(S.GetOverrideSpell, id)
    over = ok and plainNumber(over)
    if not over then return false end
    if over == id then return true end
    local e = SR.Entry(over)
    return e ~= nil and e[1] == entry[1] and e[2] >= entry[2]
end

-- The highest rank above `id`'s that is known and castable, or nil.
function SR.Best(id)
    local entry = SR.Entry(id)
    if not entry then return nil end
    local group = data().groups[entry[1]]
    for i = #group, 1, -1 do
        local r = group[i]
        local e = SR.Entry(r)
        if e[2] <= entry[2] then return nil end
        if known(r) and castsAsItself(r, e) then return r end
    end
    return nil
end

function SR.IsKept(id) return GP.SettingsSync.SetHas(SR.KEEP, id) end

-- The rank to offer instead of `id`, or nil (not low, kept, or can't tell).
function SR.Judge(id)
    if type(id) ~= "number" or SR.IsKept(id) then return nil end
    return SR.Best(id)
end

--------------------------------------------------------------------------------
-- The scan

-- Is this slot on one of the player's own pages? And is it a stance/form bar?
local function pageIndex(name)
    local AB = rawget(_G, "C_ActionBar")
    local fn = AB and AB[name]
    if not fn then return nil end
    local ok, v = pcall(fn)
    return ok and plainNumber(v) or nil
end

local function specialPages()
    local pages = {}
    for _, name in ipairs({ "GetVehicleBarIndex", "GetOverrideBarIndex", "GetTempShapeshiftBarIndex",
                            "GetExtraBarIndex", "GetMultiCastBarIndex" }) do
        local p = pageIndex(name)
        if p and p > 0 then pages[p] = true end
    end
    return pages
end

function SR.PlayerSlot(slot, special)
    local page = math.ceil(slot / SR.SLOTS_PER_PAGE)
    if (special or specialPages())[page] then return false end
    local AB = rawget(_G, "C_ActionBar")
    local bonus
    if AB and AB.GetBonusBarIndexForSlot then
        local ok, v = pcall(AB.GetBonusBarIndexForSlot, slot)
        bonus = ok and plainNumber(v) or nil
    end
    if bonus then return true, true end
    if page <= (rawget(_G, "NUM_ACTIONBAR_PAGES") or 6) then return true, false end
    local multi = rawget(_G, "MultiActionBar_GetBarForPage")
    if multi then
        local ok, bar = pcall(multi, page)
        if ok and bar ~= nil then return true, false end
    end
    return false
end

-- kind ("spell", "macro", other, or nil for empty), id, and the third value
-- (a macro's: "spell", "item", or nil); "unreadable" on a secret or an error.
local function readSlot(slot)
    local okH, has = pcall(HasAction, slot)
    if not okH or API.IsSecret(has) then return "unreadable" end
    if not has then return nil end
    local ok, kind, id, sub = pcall(GetActionInfo, slot)
    if not ok or API.IsSecret(kind) or API.IsSecret(id) then return "unreadable" end
    if API.IsSecret(sub) then sub = false end   -- unreadable: no macro path
    return kind, id, sub
end
SR.ReadSlot = readSlot

-- A client function's first value, or nil when absent or it threw.
local function ask(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end

-- A macro slot's spell, the macro's name and its index (the row's key), or
-- nil. Measured on 71309 (#159): GetActionInfo gives "macro", the macro's spell
-- ID itself and "spell", and GetMacroSpell of that ID is nil; the macro is
-- found by its name (GetActionText). A third value of "item" (or another, or
-- one that can't be read) is no spell. With no third value, the ID is read as
-- the macro's index, as the API documents it.
function SR.MacroSlot(slot, id, sub)
    if sub == "spell" then
        local name = plainString(ask("GetActionText", slot))
        local index = name and plainNumber(ask("GetMacroIndexByName", name)) or nil
        if index and index <= 0 then index = nil end   -- 0: no macro of that name
        return plainNumber(id), name, index
    elseif sub == nil then
        return plainNumber(ask("GetMacroSpell", id)), plainString(ask("GetMacroInfo", id)), id
    end
    return nil
end

-- The casting commands, lower-cased: the client's own words (SLASH_CAST1...,
-- localized; the secure commands CAST, USE, CASTSEQUENCE, CASTRANDOM, USERANDOM),
-- else the English ones. Any other command (/say) casts nothing (Codex on #197).
local CAST_COMMANDS = { "CAST", "USE", "CASTSEQUENCE", "CASTRANDOM", "USERANDOM" }
local function castCommands()
    local set, any = {}, false
    for _, w in ipairs(CAST_COMMANDS) do
        for i = 1, 20 do
            local s = plainString(rawget(_G, "SLASH_" .. w .. i))
            if not s then break end
            set[s:lower()], any = true, true
        end
    end
    if not any then
        for _, w in ipairs(CAST_COMMANDS) do set["/" .. w:lower()] = true end
    end
    return set
end

-- Every rank of spell `id` one macro's text casts, "Name(Rank 3)" as the client
-- writes it (RANK localized), in the arguments of a casting command (never a
-- "#showtooltip", which only shows, or a /say), the name a whole spell (Heal is
-- not Lesser Heal); nil when the text can't be read. With no rank named, a macro
-- casts the highest rank: never low (#196, the owner's "#showtooltip Flamestrike
-- / /cast [@cursor] Flamestrike" was listed).
local function namedRanks(index, id)
    if type(index) ~= "number" or index <= 0 then return nil end
    local body = ask("GetMacroBody", index)
    if API.IsSecret(body) or type(body) ~= "string" then return nil end
    local okN, name = pcall(C_Spell.GetSpellName, id)
    name = okN and plainString(name)
    if not name then return nil end
    local function esc(s) return (s:lower():gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
    local rank = plainString(rawget(_G, "RANK")) or "Rank"
    local pattern = esc(name) .. "%s*%(%s*" .. esc(rank) .. "%s*(%d+)%s*%)"
    local commands, out = castCommands(), {}
    for line in (body:lower() .. "\n"):gmatch("([^\n]*)\n") do
        local cmd, args = line:match("^%s*(/%S+)(.*)$")
        if cmd and commands[cmd] then
            local from = 1
            while true do
                local s, e, n = args:find(pattern, from)
                if not s then break end
                -- The whole spell name: first, or after an option's "]", a ";",
                -- a sequence's "," or "!", or a sequence's reset.
                local before = args:sub(1, s - 1):gsub("%s+$", "")
                if before == "" or before:match("[%];,!]$") or before:match("reset=%S+$") then
                    out[#out + 1] = tonumber(n)
                end
                from = e + 1
            end
        end
    end
    return out
end

-- Does another macro share this name? true / false / nil (can't tell). An
-- account and a character macro can, and GetMacroIndexByName gives the first,
-- so the slot's own macro can't be told (Codex on #197). Character macros follow
-- Constants.MacroConsts.MAX_ACCOUNT_MACROS (Blizzard_MacroUI.lua:173).
local function sharedName(index, name)
    local okC, nAcc, nChar = pcall(GetNumMacros)
    nAcc, nChar = okC and plainNumber(nAcc), okC and plainNumber(nChar)
    local C = rawget(_G, "Constants")
    local base = C and C.MacroConsts and plainNumber(C.MacroConsts.MAX_ACCOUNT_MACROS)
    if not (nAcc and nChar and base) then return nil end
    local function same(i) return i ~= index and plainString(ask("GetMacroInfo", i)) == name end
    for i = 1, nAcc do if same(i) then return true end end
    for i = base + 1, base + nChar do if same(i) then return true end end
    return false
end

-- The low rank the macro at `index` casts and the rank to offer, or nil. `exact`:
-- the slot gave the index itself; else it was found by `name`, and a name another
-- macro shares (or one that can't be told) gives nil. The ranks named are the
-- text's, whatever rank the slot shows (#showtooltip): the lowest one that
-- SR.Judge finds low (not kept) is the row's.
function SR.MacroCast(index, name, id, exact)
    if type(index) ~= "number" or index <= 0 then return nil end
    if not exact and (not name or sharedName(index, name) ~= false) then return nil end
    local entry = SR.Entry(id)
    if not entry then return nil end
    local ranks = namedRanks(index, id)
    if not ranks then return nil end
    table.sort(ranks)
    for _, n in ipairs(ranks) do
        for _, rid in ipairs(data().groups[entry[1]]) do
            if SR.Entry(rid)[2] == n then
                local best = SR.Judge(rid)
                if best then return rid, best end
                break
            end
        end
    end
    return nil
end

-- Click Casting's profile as plain copies of the four documented fields
-- (ClickBindingInfo: type, actionID, button, modifiers), and whether every
-- entry read plainly; nil when it can't be read at all.
local function readProfile()
    local CB = rawget(_G, "C_ClickBindings")
    if not (CB and type(CB.GetProfileInfo) == "function") then return nil end
    local ok, copy, complete = pcall(function()
        local info = CB.GetProfileInfo()
        if API.IsSecret(info) or type(info) ~= "table" then return nil end
        local out, all = {}, true
        for _, b in ipairs(info) do
            local e
            if not API.IsSecret(b) and type(b) == "table" then
                local t, a, btn, m = plainNumber(b.type), plainNumber(b.actionID), plainString(b.button), plainNumber(b.modifiers)
                if t and a and btn and m then e = { type = t, actionID = a, button = btn, modifiers = m } end
            end
            if e then out[#out + 1] = e else all = false end
        end
        return out, all
    end)
    if ok and copy then return copy, complete end
end
SR.ReadProfile = readProfile

-- Enum.ClickBindingType.Spell, read plainly, or nil.
local function spellBinding()
    local E = rawget(_G, "Enum")
    local T = E and E.ClickBindingType
    return T and plainNumber(T.Spell) or nil
end

local function sortRows(rows)
    local function name(id)
        local S = rawget(_G, "C_Spell")
        local ok, n = pcall(S.GetSpellName, id)
        return ok and plainString(n) or ("~" .. id)
    end
    table.sort(rows, function(a, b)
        local na, nb = name(a.id), name(b.id)
        if na ~= nb then return na < nb end
        if a.id ~= b.id then return a.id < b.id end
        if a.kind ~= b.kind then return a.kind < b.kind end
        return (a.slots[1] or 0) < (b.slots[1] or 0)   -- two macros of one spell: a steady order
    end)
    return rows
end

-- Rows: { kind = "bar" | "macro" | "click" | "cast", id, best, rank, bestRank,
-- slots = { ... }, stance = bool, macro = name, bindings = { { button, modifiers } } }.
function SR.Scan()
    local rows, byKey = {}, {}
    if not data() then return rows end
    local special = specialPages()
    local function row(kind, id, best, extra)
        local k = kind .. ":" .. id .. ">" .. best .. (extra or "")
        local r = byKey[k]
        if not r then
            r = { kind = kind, id = id, best = best, rank = SR.Entry(id)[2], bestRank = SR.Entry(best)[2], slots = {}, key = k }
            byKey[k] = r
            rows[#rows + 1] = r
        end
        return r
    end
    local onBars = {}
    for slot = 1, SR.MAX_SLOT do
        local mine, stance = SR.PlayerSlot(slot, special)
        if mine then
            local kind, id, sub = readSlot(slot)
            if kind == "spell" and type(id) == "number" then
                onBars[id] = true
                local best = SR.Judge(id)
                if best then
                    local r = row("bar", id, best)
                    r.slots[#r.slots + 1] = slot
                    if stance then r.stance = true end
                end
            elseif kind == "macro" and type(id) == "number" and setting("macros") then
                local sid, name, index = SR.MacroSlot(slot, id, sub)
                if sid then onBars[sid] = true end   -- its casts are this row's, not a cast row
                -- Only a macro whose own text can be read and casts a low rank
                -- (#196): that rank is the row's (and Keep's), whatever the slot shows.
                local cast, best
                if sid then cast, best = SR.MacroCast(index, name, sid, sub ~= "spell") end
                if cast then
                    onBars[cast] = true
                    -- One row per macro: by its index and name. The name too, so a
                    -- macro replaced by another at the same index is new (Codex on #188).
                    local r = row("macro", cast, best, "#i" .. index .. (name and ("#n" .. name) or ""))
                    r.macro = name
                    r.slots[#r.slots + 1] = slot
                end
            end
        end
    end
    -- Click Casting (#156): one row per low spell, with the combinations it's
    -- bound to. An unreadable entry gives no row.
    local SPELL = spellBinding()
    local profile = SPELL and readProfile()
    for _, e in ipairs(profile or {}) do
        if e.type == SPELL then
            onBars[e.actionID] = true   -- its casts are this row's, not a cast row
            local best = SR.Judge(e.actionID)
            if best then
                local r = row("click", e.actionID, best)
                r.bindings = r.bindings or {}
                r.bindings[#r.bindings + 1] = { button = e.button, modifiers = e.modifiers }
            end
        end
    end
    -- A click row's key names its combinations, so another one bound to a spell
    -- already seen is new.
    for _, r in ipairs(rows) do
        if r.kind == "click" then
            local b = {}
            for _, x in ipairs(r.bindings) do b[#b + 1] = x.modifiers .. "+" .. x.button end
            table.sort(b)
            r.key = r.key .. "#" .. table.concat(b, ",")
        end
    end
    if setting("warnCasts") then
        for id in pairs(state.casts) do
            local best = not onBars[id] and SR.Judge(id)
            if best then row("cast", id, best) end
        end
    end
    return sortRows(rows)
end

--------------------------------------------------------------------------------
-- Checking and scheduling

-- A row's own key: a macro row's names its macro, so a second macro of one
-- spell is new.
local function rowKey(r) return r.key or (r.kind .. ":" .. r.id .. ">" .. r.best) end

-- force: "button" (asked for: always show, or say there's nothing), "updated"
-- (the spellbook button after it updated: show what's left, quiet when
-- nothing is), "after" (after an update or Keep: refresh what's shown), nil
-- (only what's new).
function SR.Check(force)
    if not SR.enabled then return end   -- switched off: nothing checks, shows or changes
    if API.InCombat() then state.waitCombat = true; return end
    if state.trainerOpen and not force then state.waitTrainer = true; return end
    state.pending = false
    local rows = SR.Scan()
    state.rows = rows
    local shown = Frame().IsShown()
    if #rows == 0 then
        if shown then Frame().Hide() end
        if force == "button" then say("No low spell ranks on your action bars or in Click Casting.") end
        return rows
    end
    local new = state.reshow   -- hidden by combat: back after it
    state.reshow = false
    local focus                -- the first new finding: the popup shows its page
    for i, r in ipairs(rows) do
        if not state.seen[rowKey(r)] then
            new = true
            focus = focus or i
        end
    end
    if not new and not force and not shown then return rows end
    if force == "after" and not shown then return rows end
    for _, r in ipairs(rows) do state.seen[rowKey(r)] = true end
    Frame().Show(rows, { byHand = state.byHand, focus = focus })
    return rows
end

function SR.Schedule(delay)
    if not SR.enabled then return end
    state.gen = state.gen + 1
    state.pending = true
    local my = state.gen
    C_Timer.After(delay or SR.DEBOUNCE, function()
        if my == state.gen and SR.enabled then SR.Check() end
    end)
end

-- /gpearls ranks and the panel's Check now.
function SR.CheckNow()
    if not SR.enabled then
        say("Low spell ranks is off: switch it on in /gpearls (Combat).")
        return
    end
    if API.InCombat() then
        state.waitCombat, state.reshow = true, true   -- asked for: shown after, even if seen
        say("Spell ranks are checked after combat.")
        return
    end
    return SR.Check("button")
end

--------------------------------------------------------------------------------
-- Update all and Keep

-- The cursor: kind, spellID (for a spell), or "unreadable".
local function readCursor()
    local ok, kind, a, b, spellID = pcall(GetCursorInfo)
    if not ok or API.IsSecret(kind) then return "unreadable" end
    if kind == nil then return nil end
    if kind == "spell" then
        if API.IsSecret(spellID) then return "unreadable" end
        return "spell", plainNumber(spellID)
    end
    return kind
end

local function ofGroup(id, group)
    local e = SR.Entry(id)
    return e ~= nil and e[1] == group
end

local function spellLabel(id)
    local S = rawget(_G, "C_Spell")
    local ok, n = pcall(S.GetSpellName, id)
    local e = SR.Entry(id)
    local rank = rawget(_G, "RANK") or "Rank"
    return (ok and plainString(n) or ("spell " .. id)) .. (e and (" (" .. rank .. " " .. e[2] .. ")") or "")
end

-- Clear the cursor only when it holds a spell of this group (ours: lossless).
local function clearIfOurs(group)
    local kind, id = readCursor()
    if kind == "spell" and id and ofGroup(id, group) then
        ClearCursor()
        return true
    end
    return false
end

-- After a PlaceAction: read the slot and the cursor, act on what was read.
-- Returns "ok" (the slot holds `best`), or "stop".
local function settle(row, slot, best, group)
    local sk, sid = readSlot(slot)
    local slotBest = sk == "spell" and sid == best
    local slotOld = sk == "spell" and sid == row.id
    local slotEmpty = sk == nil
    if slotEmpty then
        -- Undo, only into an empty slot, only with the old rank on the cursor.
        local ck, cid = readCursor()
        if ck == "spell" and cid == row.id then
            pcall(PlaceAction, slot)
            sk, sid = readSlot(slot)
            slotOld = sk == "spell" and sid == row.id
            slotEmpty = sk == nil
        end
    end
    -- The cursor, after whatever happened. A spell of this group is ours and
    -- goes (lossless), except the old rank when its button lost it: then the
    -- player is told where it is. Anything else is left alone and said.
    local ck, cid = readCursor()
    local cursorLine
    local ours = ck == "spell" and cid ~= nil and ofGroup(cid, group)
    if ours and cid == row.id and not slotBest and not slotOld then
        cursorLine = spellLabel(row.id) .. " is on your cursor: put it back on its button."
    elseif ours then
        ClearCursor()
    elseif ck ~= nil then
        cursorLine = "Something is on your cursor: put it down."
    end
    if slotBest then
        if cursorLine then say(cursorLine) end
        return "ok"
    end
    if state.forbidden then
        state.byHand = true
        say("The game didn't let Glass Pearls change this button: drag " .. spellLabel(best)
            .. " from your spellbook onto it.")
    elseif not slotOld then
        say("Check this button: it changed while updating (action slot " .. slot .. ").")
    end
    if cursorLine then say(cursorLine) end
    return "stop"
end

local function updateSlot(row, slot)
    local kind, id = readSlot(slot)
    if kind ~= "spell" or id ~= row.id then return "skip" end   -- changed since the scan
    local best = SR.Judge(row.id)
    if not best then return "skip" end
    local group = SR.Entry(row.id)[1]
    if readCursor() ~= nil then
        say("Put down what you are holding first.")
        return "stop"
    end
    state.forbidden = false
    pcall(C_Spell.PickupSpell, best)
    local ck, cid = readCursor()
    if ck ~= "spell" or cid ~= best then
        clearIfOurs(group)
        if readCursor() ~= nil then say("Something is on your cursor: put it down.") end
        if state.forbidden then state.byHand = true end
        say("The game didn't let Glass Pearls pick up " .. spellLabel(best)
            .. ": drag it from your spellbook onto the button.")
        return "stop"
    end
    pcall(PlaceAction, slot)
    return settle(row, slot, best, group)
end

-- Is Blizzard's Click Casting window open? false when plainly not (a plain nil:
-- its frame was never loaded, Blizzard_ClickBindingUI_Bootstrap.lua:3), true
-- when open, nil when it can't be told.
local function clickWindowOpen()
    local fn = rawget(_G, "InClickBindingMode")
    if type(fn) ~= "function" then return nil end
    local ok, open = pcall(fn)
    if not ok or API.IsSecret(open) then return nil end
    if open == nil or open == false then return false end
    if open == true then return true end
    return nil
end

-- The click rows given, in one SetProfileByInfo: each entry still bound to a
-- row's spell on one of its combinations gets the best rank read now; the
-- whole profile as read goes back, then is read again. The verified count.
local function updateClicks(rows)
    local open = clickWindowOpen()
    if open == nil then say("Couldn't tell whether Click Casting is open: no binding changed."); return 0 end
    if open then say("Close Click Casting first: it would save its own copy over the change."); return 0 end
    local SPELL = spellBinding()
    local copy, complete = readProfile()
    if not (SPELL and copy and complete) then say("Couldn't read your Click Casting bindings."); return 0 end
    local changed = {}
    for _, row in ipairs(rows) do
        local best = SR.Judge(row.id)
        if best then
            for _, e in ipairs(copy) do
                if e.type == SPELL and e.actionID == row.id then
                    for _, b in ipairs(row.bindings or {}) do
                        if b.button == e.button and b.modifiers == e.modifiers then
                            e.actionID = best
                            changed[#changed + 1] = { button = e.button, modifiers = e.modifiers, to = best }
                            break
                        end
                    end
                end
            end
        end
    end
    if #changed == 0 then
        say("Click Casting changed since the check: nothing to update there.")
        return 0
    end
    local CB = rawget(_G, "C_ClickBindings")
    local ok, err = pcall(CB.SetProfileByInfo, copy)
    if not ok then API.Fail("pearl spellranks clickcasting", err) end
    local now = readProfile()
    if not now then
        say("Couldn't read Click Casting back after the change: check it with /cc.")
        return 0
    end
    local n, missed = 0, nil
    for _, c in ipairs(changed) do
        local found = false
        for _, e in ipairs(now) do
            if e.type == SPELL and e.button == c.button and e.modifiers == c.modifiers and e.actionID == c.to then
                found = true
                break
            end
        end
        if found then n = n + 1 else missed = missed or c.to end
    end
    if missed then
        say("Click Casting didn't take the change: set " .. spellLabel(missed) .. " there by hand (/cc).")
    end
    return n
end

-- Update all: the bar and Click Casting rows given (the popup's), in our
-- button's click. The bindings only after a clean bar pass with the cursor
-- empty (Codex on #156). quiet: the caller checks again itself (the spellbook
-- button). Returns the buttons and bindings verified.
function SR.Update(rows, quiet)
    if API.InCombat() then say("Spells can be updated after combat."); return 0 end
    rows = rows or state.rows
    local n, stop, skipped = 0, false, false
    for _, row in ipairs(rows) do
        if row.kind == "bar" then
            if state.byHand then
                skipped = true   -- the game refused a bar change this session: by hand
            else
                for _, slot in ipairs(row.slots) do
                    local res = updateSlot(row, slot)
                    if res == "ok" then n = n + 1 elseif res == "stop" then stop = true; break end
                end
            end
        end
        if stop then break end
    end
    if skipped then say("The game refused a change earlier: drag the higher ranks from your spellbook.") end
    local clicks = {}
    for _, row in ipairs(rows) do
        if row.kind == "click" then clicks[#clicks + 1] = row end
    end
    local b = 0
    if #clicks > 0 and not stop then
        if readCursor() ~= nil then
            -- A button updated has said what's on the cursor already.
            if n == 0 then say("Put down what you are holding first.") end
        else
            b = updateClicks(clicks)
        end
    end
    if n > 0 then
        say(n == 1 and "1 action button updated to the highest rank."
            or (n .. " action buttons updated to the highest rank."))
    end
    if b > 0 then
        say(b == 1 and "1 Click Casting binding updated to the highest rank."
            or (b .. " Click Casting bindings updated to the highest rank."))
    end
    if not quiet then SR.Check("after") end
    return n + b
end

function SR.Keep(row)
    if not row then return false end
    local ok, why = GP.SettingsSync.SetAdd(SR.KEEP, row.id)
    if not ok then
        say(why == "full" and "The kept list is full: remove some first (the gear on Glass Pearls' Combat page)."
            or "Couldn't keep that rank.")
        return false
    end
    SR.Check("after")
    return true
end

function SR.Later() Frame().Hide() end

-- The spellbook's Update ranks button (#162): check now and update the bar
-- rows inside this click, then show what's left (macros, casts, a refused
-- button), or say there was nothing.
function SR.UpdateNow()
    if not SR.enabled then
        say("Low spell ranks is off: switch it on in /gpearls (Combat).")
        return 0
    end
    if API.InCombat() then say("Spells can be updated after combat."); return 0 end
    local rows = SR.Scan()
    state.rows = rows
    local n = 0
    for _, r in ipairs(rows) do
        if r.kind == "bar" or r.kind == "click" then n = SR.Update(rows, true); break end
    end
    SR.Check(n > 0 and "updated" or "button")
    return n
end

--------------------------------------------------------------------------------
-- Events

local EVENTS = { "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP",
                 "ACTIVE_TALENT_GROUP_CHANGED", "ACTIONBAR_SLOT_CHANGED", "UPDATE_MACROS",
                 "TRAINER_SHOW", "TRAINER_CLOSED", "UNIT_SPELLCAST_SUCCEEDED",
                 "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_FORBIDDEN", "ADDON_LOADED" }

local function onEvent(_, event, ...)
    API.NoteCombat(event)
    if event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_SKILL_LINE" or event == "PLAYER_LEVEL_UP" then
        if setting("afterLearning") then SR.Schedule() end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        if setting("afterSpecSwap") then
            SR.Schedule()
            -- The bars may reload after the debounce: one more pass, whatever
            -- the slot events do.
            C_Timer.After(SR.SWAP_SECOND_PASS, function() if SR.enabled then SR.Check() end end)
        end
    elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_MACROS" then
        -- Only to settle a scan already due, or to keep an open list current.
        if state.pending or Frame().IsShown() then SR.Schedule() end
    elseif event == "TRAINER_SHOW" then
        local ok, trade = pcall(IsTradeskillTrainer)
        state.trainerOpen = not (ok and trade == true)
    elseif event == "TRAINER_CLOSED" then
        if state.trainerOpen then
            state.trainerOpen = false
            if state.waitTrainer then
                state.waitTrainer = false
                SR.Schedule(1)
            end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if API.IsSecret(unit) or unit ~= "player" or not setting("warnCasts") then return end
        local id = plainNumber(spellID)
        if id and not state.casts[id] and SR.Entry(id) and SR.Judge(id) then
            state.casts[id] = true
            SR.Schedule()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if Frame().IsShown() then
            Frame().Hide()
            state.waitCombat, state.reshow = true, true
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if state.waitCombat then
            state.waitCombat = false
            SR.Schedule(SR.AFTER_COMBAT)
        end
    elseif event == "ADDON_LOADED" then
        if ... == "Blizzard_PlayerSpells" then Frame().EnsureBookButton() end
    elseif event == "ADDON_ACTION_FORBIDDEN" then
        local addon, fn = ...
        if addon == ADDON then
            state.forbidden = true
            API.Fail("pearl spellranks update", "ADDON_ACTION_FORBIDDEN " .. tostring(fn))
        end
    end
end
events:SetScript("OnEvent", onEvent)

local function enable()
    SR.enabled = true
    API.RegisterEvents(events, EVENTS)
    if setting("atLogin") then SR.Schedule(SR.LOGIN_DELAY) end
    Frame().EnsureBookButton()   -- nothing until the spellbook exists; then ADDON_LOADED
    Frame().RefreshBookButton()
end

local function disable()
    SR.enabled = false
    events:UnregisterAllEvents()
    state.gen = state.gen + 1
    state.pending, state.waitCombat, state.waitTrainer = false, false, false
    Frame().Hide()
    Frame().RefreshBookButton()
end

GP.SettingsSync.RegisterSet(SR.KEEP)

GP.Pearls.Register({
    key = SR.KEY,
    name = "Low spell ranks",
    desc = "Tells you when a spell on your action bars, in Click Casting, or one you cast, is a lower rank than "
        .. "you know, and updates the buttons in one click.",
    help = "After combat, a list of the spells on your bars and in Click Casting that use a lower rank than one "
        .. "you know: Update all puts the highest rank on those buttons (same place, same key) and bindings (same "
        .. "click), and a row's Update does it for that spell alone. Close Click Casting's own window first. It "
        .. "checks at login, after you learn a "
        .. "spell (once the trainer window closes), and after a dual-spec swap. Spells in macros are listed, never "
        .. "edited, when the macro names a rank. A low rank you cast is listed too. Keep a rank you use low on purpose: it's never listed again, "
        .. "on any of your accounts. /gpearls ranks checks now, and so does the Update ranks button in your spellbook, "
        .. "which also updates the buttons at once.",
    default = true,
    category = "Combat",
    section = "Spells",
    defaults = { afterLearning = true, afterSpecSwap = true, atLogin = true, warnCasts = true, macros = true,
                 spellbook = true },
    Enable = enable,
    Disable = disable,
    configure = function(panel, refreshers) GP.SpellRanksFrame.Configure(panel, refreshers) end,
    onSettingChanged = function()
        Frame().RefreshBookButton()
        if SR.enabled and Frame().IsShown() then SR.Check("after") end
    end,
    commands = { ranks = { help = "check your action bars for low spell ranks now", run = SR.CheckNow } },
})

SR._test = { events = events, onEvent = onEvent, readCursor = readCursor, known = known }
