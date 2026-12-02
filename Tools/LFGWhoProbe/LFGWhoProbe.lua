-- LFGWhoProbe: what Glass Pearls #168 (members' zones by /who) needs measured.
--   1. With the who route left alone (Browse shown, the Who tab hidden), does an
--      exact /who answer in chat, by WHO_LIST_UPDATE, or both, and does the
--      group finder leave Browse?
--   2. Is C_FriendList.SendWho (HasRestrictions) accepted from a HookScript on
--      a listing row's OnClick, and from a key press (an override binding that
--      clicks our button: a probe can't ship a Bindings.xml)?
--   3. What comes back for an exact lookup of a name nobody has?
--   And, as the control for Codex's finding: with SetWhoToUi(true), does the
--   finder jump to its Who tab (WhoList.lua:257-276)?
--
-- Nothing of another player's is saved: names are logged by shape and
-- separators only, a who line with the queried name replaced by <name> and
-- anything in <> by <guild>; zones are the game's own names.

local ADDON, NS = ...
local MAX_LOG = 3000
local KEY = "CTRL-SHIFT-F10"
local WINDOW = 8                          -- seconds an attempt listens
local NOBODY = "Qzxvwkprobe"              -- a name nobody has

local Probe = ForeverProbe:Module("LFGWhoProbe", { api = 1, cmd = "lfgwho" })
local function say(m) Probe:Say(m) end
local Show, Shape = Probe.Show, Probe.Shape

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f and f(v) and true or false
end

local function plain(v, kind)
    if secret(v) or type(v) ~= kind then return nil end
    return v
end

local function ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not secret(v) then return v end
end

local function visible(f)
    if type(f) ~= "table" or type(f.IsVisible) ~= "function" then return nil end
    return plain(ask(f.IsVisible, f), "boolean")
end

-- The finder's state, read only.
local function finder()
    local p = rawget(_G, "LFGParentFrame")
    return {
        tab = type(p) == "table" and plain(p.selectedTab, "number") or nil,
        parent = visible(p),
        browse = visible(rawget(_G, "LFGBrowseFrame")),
        who = visible(rawget(_G, "LFGWhoListFrame")),
    }
end

local function finderText(s)
    return ("tab=%s shown=%s browse=%s who=%s"):format(Show(s.tab), Show(s.parent), Show(s.browse), Show(s.who))
end

-- A name's separators: every byte that isn't an ASCII letter, as codes.
local function seps(name)
    if type(name) ~= "string" or secret(name) then return Show(name) end
    local out = {}
    for c in name:gmatch("[^%a]") do out[#out + 1] = tostring(c:byte()) end
    return #out == 0 and "none" or table.concat(out, ",")
end

-- The exact filter, as Blizzard builds it (ItemRefHandlers.lua:38).
local function exact(name)
    local tag = rawget(_G, "WHO_TAG_EXACT")
    if type(tag) ~= "string" or secret(tag) then return nil, "no WHO_TAG_EXACT" end
    local nu = rawget(_G, "C_NameUtil")
    local linked = nu and ask(nu.ReplaceSurnameSeparatorWithLinkSeparator, name)
    if type(linked) ~= "string" then return nil, "name util failed" end
    return tag .. linked, linked
end

local function selfName()
    local n = ask(rawget(_G, "GetUnitName"), "player", false)
    if type(n) == "string" and n ~= "" then return n end
end

local function zoneNow()
    return plain(ask(rawget(_G, "GetZoneText")), "string")
end

--------------------------------------------------------------------------------
-- Attempts

local mode            -- the current step's kind: what a key press or a click does
local obs = {}        -- kind -> the attempt (memory only; the log keeps the lines)
local current         -- the attempt listening now

-- The who list as the API holds it now: whether its first entry is the queried
-- player, and the area. Read in the chat route too (round 2): no event says so.
local function readList(a, label)
    local fl = rawget(_G, "C_FriendList")
    local n, total
    if fl then
        local ok, x, y = pcall(fl.GetNumWhoResults)
        if ok then n, total = plain(x, "number"), plain(y, "number") end
    end
    local info = n and n >= 1 and fl and ask(fl.GetWhoInfo, 1)
    local match, area
    if type(info) == "table" then
        local full = plain(info.fullName, "string")
        match = full ~= nil and full == a.name
        area = plain(info.area, "string")
    end
    local line = ("%s: %s of %s match=%s area=%s"):format(label, Show(n), Show(total), Show(match), Show(area))
    a.lists[#a.lists + 1] = line
    say("LIST " .. a.kind .. " " .. line)
end

local function finish(a)
    if a.done then return end
    a.done = true
    readList(a, "at the end")
    a.after = finder()
    if a.setUi and visible(rawget(_G, "LFGWhoListFrame")) ~= true then
        local fl = rawget(_G, "C_FriendList")
        local ok = fl and pcall(fl.SetWhoToUi, false)
        a.restored = ok and true or false
    end
    a.summary = ("%s via %s: sent=%s blocked=%s whoUpdates=%d systemLines=%d match=%s whoArea=%s expected=%s areaMatch=%s lineHasName=%s lineHasZone=%s before[%s] atReply[%s] after[%s]%s"):format(
        a.kind, a.how, Show(a.sendOk), Show(a.blocked or false), a.whoUpdates, #a.system, Show(a.match),
        Show(a.whoArea), Show(a.expected), Show(a.areaMatch), Show(a.lineHasName), Show(a.lineHasZone),
        finderText(a.before), a.atReply and finderText(a.atReply) or "none", finderText(a.after),
        a.setUi and (" restoredRoute=" .. Show(a.restored)) or "")
        .. " lists[" .. table.concat(a.lists, "; ") .. "]"
    say("RESULT " .. a.summary)
    if current == a then current = nil end
end

local function begin(kind, how, name, expected, extra)
    if current and not current.done then
        say(("ATTEMPT %s refused: %s still listening"):format(kind, current.kind)); return
    end
    if type(name) ~= "string" then say("ATTEMPT " .. kind .. ": no name to look up"); return end
    local filter, linked = exact(name)
    local a = { kind = kind, how = how, at = GetTime(), name = name, linked = linked, expected = expected, before = finder(),
        whoUpdates = 0, system = {}, lists = {}, extra = extra }
    obs[kind] = a
    readList(a, "before")
    say(("ATTEMPT %s via %s: name %s seps[%s] linked seps[%s] tag=%s %s"):format(kind, how, Shape(name), seps(name),
        seps(linked), Show(rawget(_G, "WHO_TAG_EXACT")), extra or ""))
    if not filter then a.sendOk = false; a.sendErr = linked; finish(a); return end
    current = a
    local fl = rawget(_G, "C_FriendList")
    if kind == "ui" or kind == "ui2" then
        a.setUi = true
        local ok, err = pcall(fl.SetWhoToUi, true)
        say("SetWhoToUi(true): " .. Show(ok) .. " " .. Show(err))
    end
    local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social
    local ok, err = pcall(fl.SendWho, filter, origin)
    a.sendOk, a.sendErr = ok, err
    say(("SendWho(exact, origin %s): ok=%s %s"):format(Show(origin), Show(ok), ok and "" or Show(err)))
    C_Timer.After(WINDOW, function() finish(a) end)
end

Probe:OnBlocked(function(event, addon, func)
    if current and not current.done and GetTime() - current.at < 2 then
        current.blocked = tostring(event) .. " " .. Show(func)
    end
end)

local listen = CreateFrame("Frame")
Probe:RegisterEvents(listen, { "WHO_LIST_UPDATE", "CHAT_MSG_SYSTEM" })
-- Only a line that is exactly the client's who count is kept as text: any other line (another
-- player's who answer has a level in it) is logged by its shape only.
local function countLine(msg, text)
    local fmt, n = rawget(_G, "WHO_NUM_RESULTS"), tonumber(text:match("^(%d+)"))
    if type(fmt) ~= "string" or not n then return false end
    local ok, want = pcall(string.format, fmt, n)
    return ok and type(want) == "string" and (msg == want or text == want)
end

-- Our answer only when the raw line has exactly one player link and its target is the queried
-- name (plain or linked): the name elsewhere in a line (another player's guild) doesn't count.
local function ourLine(msg, a)
    local target, links = nil, 0
    for t in msg:gmatch("|Hplayer:([^|]*)|h") do target, links = t, links + 1 end
    return links == 1 and (target == a.name or (type(a.linked) == "string" and target == a.linked))
end

listen:SetScript("OnEvent", function(_, event, msg)
    local a = current
    if event == "WHO_LIST_UPDATE" then
        local fl = rawget(_G, "C_FriendList")
        local n, total = nil, nil
        if fl then
            local ok, x, y = pcall(fl.GetNumWhoResults)
            if ok then n, total = plain(x, "number"), plain(y, "number") end
        end
        if not a then say(("WHO_LIST_UPDATE outside an attempt: %s of %s"):format(Show(n), Show(total))); return end
        a.whoUpdates = a.whoUpdates + 1
        a.atReply = a.atReply or finder()
        a.numWhos = n
        local info = n and n >= 1 and fl and ask(fl.GetWhoInfo, 1)
        if type(info) == "table" then
            local full = plain(info.fullName, "string")
            a.match = full ~= nil and full == a.name
            a.whoArea = plain(info.area, "string")
            if a.expected and a.whoArea then a.areaMatch = a.whoArea == a.expected end
        end
        say(("WHO_LIST_UPDATE #%d for %s: %s of %s, first matches=%s area=%s fullName seps[%s]"):format(a.whoUpdates,
            a.kind, Show(n), Show(total), Show(a.match), Show(a.whoArea),
            type(info) == "table" and seps(info.fullName) or "none"))
    elseif event == "CHAT_MSG_SYSTEM" then
        if not a then return end
        if secret(msg) then a.system[#a.system + 1] = "<secret>"; say("CHAT_MSG_SYSTEM <secret>"); return end
        if type(msg) ~= "string" then return end
        local text = Probe.Plain(msg)
        local hasName = ourLine(msg, a)
        local key = hasName and (text:find(a.name, 1, true) and a.name
            or (type(a.linked) == "string" and text:find(a.linked, 1, true) and a.linked)) or nil
        local zone = a.expected or a.whoArea
        local hasZone = zone and text:find(zone, 1, true) ~= nil or nil
        local shown
        if hasName then
            a.lineHasName = true
            if hasZone then a.lineHasZone = true end
            shown = key and text:gsub(key:gsub("%p", "%%%0"), "<name>"):gsub("<[^>]*>", function(s)
                return s == "<name>" and s or "<guild>"
            end) or Shape(text)
        elseif countLine(msg, text) then
            shown = text                      -- the whole line is the client's count ("0 players total")
        else
            shown = Shape(text)
        end
        a.system[#a.system + 1] = shown
        readList(a, "at line " .. #a.system)
        say(("CHAT_MSG_SYSTEM for %s: hasName=%s hasZone=%s raw link=%s: %s"):format(a.kind, Show(hasName),
            Show(hasZone), Show(msg:find("|Hplayer:", 1, true) ~= nil), shown))
    end
end)

-- What a key press does in each step.
local function onKey()
    if mode == "self" or mode == "ui" or mode == "ui2" then
        begin(mode, "key", selfName(), zoneNow())
    elseif mode == "nobody" or mode == "nobody2" then
        begin(mode, "key", NOBODY, nil)
    else
        say("KEY pressed with no step armed for it (" .. Show(mode) .. ")")
    end
end

-- A listing row's left click: a member without a zone, else the leader.
local function onRow(frame, button)
    if (mode ~= "click" and mode ~= "click2") or button ~= "LeftButton" then return end
    local kind = mode
    local id = plain(frame.resultID, "number")
    local api = rawget(_G, "C_LFGList")
    if not id or not api then say("ROW click: no plain resultID"); return end
    if frame.hasSelf == true then say("ROW click on your own listing: pick another"); return end
    local info = ask(api.GetSearchResultInfo, id)
    local n = type(info) == "table" and plain(info.numMembers, "number") or nil
    local leader = ask(api.GetSearchResultLeaderInfo, id)
    local leaderArea = type(leader) == "table" and plain(leader.areaName, "string") or nil
    if n and n >= 2 and n <= 10 then
        for i = 1, n do
            local m = ask(api.GetSearchResultPlayerInfo, id, i)
            if type(m) == "table" and plain(m.isLeader, "boolean") == false then
                local name = plain(m.name, "string")
                if name and name ~= "" then
                    return begin(kind, "row click", name, plain(m.areaName, "string"),
                        ("member %d of %d, its areaName %s, leader's %s"):format(i, n,
                            Show(plain(m.areaName, "string") ~= nil), Show(leaderArea ~= nil)))
                end
            end
        end
    end
    local name = type(leader) == "table" and plain(leader.name, "string") or nil
    begin(kind, "row click", name, leaderArea, ("the leader of %s, its areaName %s"):format(Show(n),
        Show(leaderArea ~= nil)))
end

--------------------------------------------------------------------------------
-- Arming: the row hooks (once, for good), the key (an override, until disarmed)

local hookedRows = setmetatable({}, { __mode = "k" })
local initHooked = false
local owner = CreateFrame("Frame")
local keyButton = CreateFrame("Button", "LFGWhoProbeKey", UIParent)
keyButton:Hide()
keyButton:RegisterForClicks("AnyDown", "AnyUp")
local lastKey = 0
keyButton:SetScript("OnClick", function(_, _, down)
    if down == false and GetTime() - lastKey < 1 then return end  -- the release of a press already handled
    lastKey = GetTime()
    say("KEY " .. KEY .. " (down=" .. Show(down) .. ")")
    onKey()
end)

local function hookRow(frame)
    if type(frame) ~= "table" or hookedRows[frame] or type(frame.HookScript) ~= "function" then return end
    hookedRows[frame] = true
    frame:HookScript("OnClick", onRow)
end

local function armRows()
    if not initHooked and type(rawget(_G, "LFGBrowseSearchEntry_Init")) == "function" then
        initHooked = true
        hooksecurefunc("LFGBrowseSearchEntry_Init", hookRow)
    end
    local box = rawget(_G, "LFGBrowseFrame") and LFGBrowseFrame.ScrollBox
    if box and type(box.EnumerateFrames) == "function" then
        local ok, err = pcall(function() for _, f in box:EnumerateFrames() do hookRow(f) end end)
        if not ok then say("rows on screen: " .. Show(err)) end
    end
    return initHooked
end

local keyArmed = false
local function armKey()
    if keyArmed then return true end
    if InCombatLockdown() then return false end
    SetOverrideBindingClick(owner, true, KEY, "LFGWhoProbeKey", "LeftButton")
    keyArmed = true
    say("key " .. KEY .. " armed")
    return true
end

local function disarm()
    mode = nil
    if keyArmed and not InCombatLockdown() then
        ClearOverrideBindings(owner); keyArmed = false; say("key disarmed")
    end
end

Probe:Command("state", function()
    say("finder " .. finderText(finder()) .. ", WHO_TAG_EXACT=" .. Show(rawget(_G, "WHO_TAG_EXACT"))
        .. ", self seps[" .. seps(selfName()) .. "], zone " .. Show(zoneNow()) .. ", key armed " .. Show(keyArmed)
        .. ", row hook " .. Show(initHooked))
end, "the finder's tab and pages, the exact tag, the key")
Probe:Command("disarm", function() disarm() end, "drop the key binding")
Probe:Command("clear", function() Probe:ClearLog(); say("log cleared") end, "empty the saved log")

--------------------------------------------------------------------------------
-- The procedure

local function step(kind)
    return function()
        mode = kind
        local a = obs[kind]
        if a and a.done then return true, a.summary end
        if a then return false, "listening" end
        return false, "waiting for you"
    end
end

local function checked(kind)
    return function()
        local a = obs[kind]
        if not (a and a.done) then return false, "no attempt" end
        return a.sendOk == true and not a.blocked, a.summary
    end
end

local function leaving(kind)
    return function(outcome)
        mode = nil
        obs[kind] = nil
        if outcome == "stopped" then disarm() end
    end
end

Probe:Steps("who", {
    rev = 1,
    title = "Exact /who from the group finder (#168)",
    { text = "Open the group finder on its Browse page and search, so listings show.\n\nWhile this runs, the probe binds "
        .. KEY .. " (gone at the end or at a /reload). Out of combat.",
      timeout = 600,
      wait = function()
          for k in pairs(obs) do obs[k] = nil end
          current = nil
          if visible(rawget(_G, "LFGBrowseFrame")) ~= true then return false, "Browse not shown" end
          local rows, key = armRows(), armKey()
          if not rows then return false, "group finder not loaded" end
          if not key then return false, "in combat" end
          return true, finderText(finder())
      end,
      leave = function(outcome) if outcome == "stopped" then disarm() end end },
    { text = "Stay on Browse, the finder open. Press " .. KEY .. ".\n\nIt sends an exact /who for your own "
        .. "character and listens for 8 seconds.",
      timeout = 300, wait = step("self"), check = checked("self"), leave = leaving("self") },
    { text = "Did a /who line about your character show in chat?", ask = true,
      leave = function(outcome) if outcome == "stopped" then disarm() end end },
    { text = "Still on Browse: left-click a listing. Best a group of 2 or more, so it looks up a member who isn't "
        .. "the leader (else the leader).\n\nIt listens for 8 seconds.",
      timeout = 300, wait = step("click"), check = checked("click"), leave = leaving("click") },
    { text = "Did a /who line for that player show in chat?", ask = true,
      leave = function(outcome) if outcome == "stopped" then disarm() end end },
    { text = "Wait 5 seconds, then press " .. KEY .. " again: an exact /who for a name nobody has.",
      timeout = 300, wait = step("nobody"), check = checked("nobody"), leave = leaving("nobody") },
    { text = "Last, the control: press " .. KEY .. " once more, on Browse.\n\nThis time the probe sends the answer "
        .. "to the window, as the Who tab does. The finder may jump to its Who tab.",
      timeout = 300, wait = step("ui"), check = checked("ui"), leave = leaving("ui") },
    { text = "Did the group finder switch to its Who tab?", ask = true,
      leave = function() disarm() end },
    { text = "Type /reload (or press Reload now) to save the results.", reload = true },
})

-- Round 2 (after "who", 2026-11-29): does the API's who list hold a chat-routed
-- answer, and where does the finder reopen after a UI-routed one set its
-- selectedTab to 3 under Browse?
local reopen = {}   -- the reopen step's observation: hidden seen, then shown

local function armStep(outcome) if outcome == "stopped" then disarm() end end

Probe:Steps("who2", {
    rev = 1,
    title = "Exact /who, round 2 (#168)",
    { text = "Open the group finder on its Browse page and search, so listings show. Out of combat.\n\n"
        .. "The probe binds " .. KEY .. " while this runs.",
      timeout = 600,
      wait = function()
          for k in pairs(obs) do obs[k] = nil end
          current = nil
          if visible(rawget(_G, "LFGBrowseFrame")) ~= true then return false, "Browse not shown" end
          local rows, key = armRows(), armKey()
          if not rows then return false, "group finder not loaded" end
          if not key then return false, "in combat" end
          return true, finderText(finder())
      end,
      leave = armStep },
    { text = "On Browse: left-click a listing you didn't click last time, best a group of 2 or more.\n\n"
        .. "The answer goes to chat as before; the probe reads the game's who list too. 8 seconds.",
      timeout = 300, wait = step("click2"), check = checked("click2"), leave = leaving("click2") },
    { text = "Wait 5 seconds, then press " .. KEY .. ": a name nobody has. Does the who list empty?",
      timeout = 300, wait = step("nobody2"), check = checked("nobody2"), leave = leaving("nobody2") },
    { text = "Wait 5 seconds, then press " .. KEY .. " on Browse: the answer goes to the window, as last time.",
      timeout = 300, wait = step("ui2"), check = checked("ui2"), leave = leaving("ui2") },
    { text = "Look at the finder's tabs at the bottom: is the Who tab drawn as the selected one, while the "
        .. "Browse page still shows?", ask = true, screenshot = "tabs after a UI-routed who", leave = armStep },
    { text = "Close the group finder, then open it again (same key or button).",
      timeout = 300,
      wait = function()
          local p = rawget(_G, "LFGParentFrame")
          if not reopen.hooked and type(p) == "table" and p.HookScript then
              reopen.hooked = true
              p:HookScript("OnHide", function() if reopen.watching then reopen.hidden = true end end)
          end
          reopen.watching = true
          local shown = visible(p)
          if shown == false then reopen.hidden = true end
          if reopen.hidden and shown == true then
              reopen.at = reopen.at or finderText(finder())
              return true, "reopened: " .. reopen.at
          end
          return false, reopen.hidden and "closed; now open it" or "close it first"
      end,
      check = function()
          if not reopen.at then return false, "not reopened" end
          return true, reopen.at
      end,
      screenshot = "reopened",
      leave = function(outcome) reopen.hidden, reopen.at, reopen.watching = nil, nil, nil; armStep(outcome) end },
    { text = "Did it open on its Who tab?", ask = true, leave = function() disarm() end },
    { text = "Type /reload (or press Reload now) to save the results.", reload = true },
})

local boot = CreateFrame("Frame")
Probe:RegisterEvents(boot, { "ADDON_LOADED" })
boot:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    Probe:Ready()
    if type(LFGWhoProbeDB) ~= "table" then LFGWhoProbeDB = {} end
    if type(LFGWhoProbeDB.log) ~= "table" then LFGWhoProbeDB.log = {} end
    Probe:UseLog(LFGWhoProbeDB.log, MAX_LOG)
    LFGWhoProbeDB.loads = (LFGWhoProbeDB.loads or 0) + 1
    say("loaded (" .. LFGWhoProbeDB.loads .. " loads). /fp steps lfgwho who")
end)

NS._test = { Probe = Probe }
