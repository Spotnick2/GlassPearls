-- Pearls/LFGWho.lua: the exact /who behind group finder locations' members
-- setting (#168). It looks up one player at a time and reads the answer from the
-- game's who list, never from the chat text. It hides its own two chat lines
-- when it can be sure they are its own. The pearl itself (LFGLocations.lua)
-- decides who to look up and draws.
--
-- Measured 2026-11-29, 71139 (LFGWhoProbe, docs/FOREVER-PROBE.md):
--   * SendWho(WHO_TAG_EXACT .. linked name, Enum.SocialWhoOrigin.Social) runs
--     from a key press and from a listing row's click.
--   * With the who route left alone, the answer is two CHAT_MSG_SYSTEM lines
--     about 0.3 s later, the player's line then "1 |4player:players; total",
--     and no WHO_LIST_UPDATE. GetNumWhoResults / GetWhoInfo already hold the
--     answer by the first line. A name nobody has: "0 ... total", list 0 of 0.
--   * The area is the sub-zone.
-- We never set the route (SetWhoToUi). If it is already the UI's, the answer
-- is a WHO_LIST_UPDATE, and Blizzard's Who handler then selects the finder's
-- Who tab and shows the finder (WhoList.lua:257-276), even when the player
-- closed it before the answer. We leave that handler alone.
--
-- Reading (the observer): only on our player line, or on a WHO_LIST_UPDATE,
-- while a lookup is open; only an exact 1 of 1 result with our name and a zone.
-- A zero total names nobody, so there is no "not found": the lookup times out.
--
-- Hiding (the chat filter), only while nobody else has sent a /who this
-- session, within 2 s of our send:
--   * our player line, when the list holds our answer, at most one per send;
--   * the "1 total" that is the very next system event after the answer the
--     observer accepted.
-- The observer may run before, between or after the chat frames, so the filter
-- never waits for it and writes no state. Documented limits: without
-- C_ChatInfo.GetChatLineText's original text, a frame judges what earlier
-- filters made of a line. That assumes they keep the event's lineID. An earlier
-- filter that rewrites an unrelated line into our exact lines can make us hide
-- it on the frames that got the rewrite.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local W = {}
GP.LFGWho = W

W.INTERVAL = 5          -- seconds between two lookups of ours
W.FOREIGN_GUARD = 10    -- seconds after someone else's /who before ours
W.FLIGHT = 3            -- seconds a lookup waits for its answer
W.HIDE = 2              -- seconds after our send its lines may be hidden
W.CACHE = 15 * 60       -- seconds an answer is kept
W.MISS = 60             -- seconds a name that didn't answer is passed over

local s = { cache = {}, missed = {}, token = 0, ownPending = 0, foreignSeen = false, active = false }
W.state = s

local function plain(v, kind)
    if API.IsSecret(v) or type(v) ~= kind then return nil end
    return v
end

local function now() return GetTime() end

local function changed()
    if W.onChange then
        local ok, err = pcall(W.onChange)
        if not ok then API.Fail("pearl lfglocation redraw", err) end
    end
end

--------------------------------------------------------------------------------
-- The client's who lines

-- A client format string ("|Hplayer:%s|h[%s]|h: Level %d ...") as an anchored
-- pattern: `%s` becomes (.-), `%d` (%d+), positional specifiers (%3$s) are
-- honoured. `target` is the capture of the %s right after "|Hplayer:", the
-- player link's target. Nil for anything it can't read.
local patterns = {}
function W.Pattern(fmt)
    if type(fmt) ~= "string" or API.IsSecret(fmt) then return nil end
    if patterns[fmt] ~= nil then return patterns[fmt] or nil end
    local out, literal, i, n, k, target = {}, "", 1, #fmt, 0, nil
    while i <= n do
        local c = fmt:sub(i, i)
        if c == "%" then
            local pos, kind = fmt:match("^%%(%d+)%$([sd])", i)
            local len
            if pos then
                len = #pos + 3
            else
                kind = fmt:match("^%%([sd])", i)
                len = 2
            end
            if kind then
                k = k + 1
                if literal:sub(-9) == "|Hplayer:" and kind == "s" then target = k end
                out[#out + 1] = kind == "s" and "(.-)" or "(%d+)"
                literal = ""
                i = i + len
            elseif fmt:sub(i + 1, i + 1) == "%" then
                out[#out + 1] = "%%"
                literal = literal .. "%"
                i = i + 2
            else
                patterns[fmt] = false
                return nil
            end
        else
            out[#out + 1] = c:find("[%^%$%(%)%.%[%]%*%+%-%?]") and ("%" .. c) or c
            literal = literal .. c
            i = i + 1
        end
    end
    if not target then patterns[fmt] = false; return nil end
    local p = { pattern = "^" .. table.concat(out) .. "$", target = target }
    patterns[fmt] = p
    return p
end

-- The player link's target of a who line, or nil: the message must match a
-- whole client format (with a guild, else without).
function W.WhoTarget(msg)
    if type(msg) ~= "string" or API.IsSecret(msg) then return nil end
    for _, g in ipairs({ "WHO_LIST_GUILD_FORMAT", "WHO_LIST_FORMAT" }) do
        local p = W.Pattern(rawget(_G, g))
        if p then
            local caps = { msg:match(p.pattern) }
            local t = caps[p.target]
            if type(t) == "string" then return t end
        end
    end
    return nil
end

-- The count line for exactly one result, as the client writes it.
function W.CountOne(msg)
    if type(msg) ~= "string" or API.IsSecret(msg) then return false end
    local fmt = rawget(_G, "WHO_NUM_RESULTS")
    if type(fmt) ~= "string" or API.IsSecret(fmt) then return false end
    local ok, one = pcall(string.format, fmt, 1)
    return ok and one == msg
end

local function ours(msg, name, linked)
    local t = W.WhoTarget(msg)
    return t ~= nil and (t == name or t == linked)
end

-- The who list holding exactly our answer: 1 shown, 1 in all, the exact name,
-- a zone. Returns that zone or nil.
function W.Accepted(name)
    local fl = rawget(_G, "C_FriendList")
    if type(name) ~= "string" or type(fl) ~= "table" or type(fl.GetNumWhoResults) ~= "function"
        or type(fl.GetWhoInfo) ~= "function" then
        return nil
    end
    local ok, shown, total = pcall(fl.GetNumWhoResults)
    if not ok or plain(shown, "number") ~= 1 or plain(total, "number") ~= 1 then return nil end
    local ok2, info = pcall(fl.GetWhoInfo, 1)
    if not ok2 or API.IsSecret(info) or type(info) ~= "table" then return nil end
    local full, area = plain(info.fullName, "string"), plain(info.area, "string")
    if full ~= name or not area or not area:find("%S") then return nil end
    return area
end

--------------------------------------------------------------------------------
-- What is known

-- A looked-up zone and its age in seconds, or nil.
function W.Known(name)
    local c = s.cache[name]
    if not c then return nil end
    local age = now() - c.at
    if age >= W.CACHE then s.cache[name] = nil; return nil end
    return c.area, age
end

-- True while a name that didn't answer is passed over.
function W.Missed(name)
    local at = s.missed[name]
    if not at then return false end
    if now() - at >= W.MISS then s.missed[name] = nil; return false end
    return true
end

-- The name being looked up, or nil.
function W.Busy() return s.flight and s.flight.name or nil end

--------------------------------------------------------------------------------
-- Sending

-- Why a lookup can't be sent now ("off", "busy", "wait", "lockdown",
-- "unavailable"), or nil when it can.
function W.Blocked()
    if not s.active then return "off" end
    if s.flight then return "busy" end
    local t = now()
    if s.lastSend and t - s.lastSend < W.INTERVAL then return "wait" end
    if s.foreignAt and t - s.foreignAt < W.FOREIGN_GUARD then return "wait" end
    local chat = rawget(_G, "C_ChatInfo")
    local lockdown = chat and type(chat.InChatMessagingLockdown) == "function"
    if lockdown then
        local ok, v = pcall(chat.InChatMessagingLockdown)
        lockdown = not ok or plain(v, "boolean") ~= false
    else
        lockdown = true
    end
    if lockdown then return "lockdown" end
    local fl, nu = rawget(_G, "C_FriendList"), rawget(_G, "C_NameUtil")
    if type(fl) ~= "table" or type(fl.SendWho) ~= "function" or type(fl.GetNumWhoResults) ~= "function"
        or type(fl.GetWhoInfo) ~= "function" or not plain(rawget(_G, "WHO_TAG_EXACT"), "string")
        or type(nu) ~= "table" or type(nu.ReplaceSurnameSeparatorWithLinkSeparator) ~= "function" then
        return "unavailable"
    end
    return nil
end

-- The linked form of a name and the exact filter for it, or nil.
function W.Exact(name)
    if type(name) ~= "string" then return nil end
    local nu, tag = rawget(_G, "C_NameUtil"), plain(rawget(_G, "WHO_TAG_EXACT"), "string")
    if type(nu) ~= "table" or not tag then return nil end
    local ok, linked = pcall(nu.ReplaceSurnameSeparatorWithLinkSeparator, name)
    linked = ok and plain(linked, "string")
    if not linked or not linked:find("%S") then return nil end
    return linked, tag .. linked
end

local function abandon()
    s.flight = nil
    s.token = s.token + 1
end

-- Send one lookup: t = { name, linked, filter } from the pearl's Ready.
function W.Send(t)
    if W.Blocked() or type(t) ~= "table" then return false end
    abandon()
    local token, name = s.token, t.name
    s.flight = { name = name, linked = t.linked, token = token }
    s.lastSend = now()
    s.hideFor = { name = name, linked = t.linked, expiresAt = s.lastSend + W.HIDE, hide = not s.foreignSeen }
    local enum = rawget(_G, "Enum")
    local origin = type(enum) == "table" and type(enum.SocialWhoOrigin) == "table" and enum.SocialWhoOrigin.Social or nil
    s.ownPending = 1
    local ok, err = pcall(C_FriendList.SendWho, t.filter, origin)
    s.ownPending = 0
    if not ok then
        abandon()
        s.hideFor = nil
        API.Fail("pearl lfglocation who", plain(err, "string") or "SendWho threw")
        changed()
        return false
    end
    C_Timer.After(W.FLIGHT, function()
        if s.flight and s.flight.token == token then
            s.missed[name] = now()
            abandon()
            changed()
        end
    end)
    changed()
    return true
end

--------------------------------------------------------------------------------
-- Someone else's /who

local function onSendWho()
    if s.ownPending > 0 then s.ownPending = 0; return end
    s.foreignAt, s.foreignSeen = now(), true
    s.hideFor = nil
    if s.flight then abandon() end
    changed()
end

-- Once, at the pearl's first Enable. At login nothing can have been sent yet;
-- later, what came before is unseen.
function W.Install(atLogin)
    if s.hooked then return end
    local fl = rawget(_G, "C_FriendList")
    if type(fl) ~= "table" or type(fl.SendWho) ~= "function" then return end
    hooksecurefunc(fl, "SendWho", onSendWho)
    s.hooked = true
    if not atLogin then s.foreignSeen, s.foreignAt = true, now() end
end

--------------------------------------------------------------------------------
-- The observer and the filter

local function expire()
    if s.hideFor and now() >= s.hideFor.expiresAt then s.hideFor = nil end
end

local function succeed(area)
    local f = s.flight
    s.cache[f.name] = { area = area, at = now() }
    s.missed[f.name] = nil
    abandon()
    changed()
end

local observer = CreateFrame("Frame")
observer:SetScript("OnEvent", function(_, event, msg, ...)
    expire()
    if event == "WHO_LIST_UPDATE" then
        local area = s.flight and W.Accepted(s.flight.name)
        if area then succeed(area); s.hideFor = nil end
        return
    end
    local lineID = plain((select(10, ...)), "number")
    local text = plain(msg, "string")
    local h = s.hideFor
    if h and type(h.acceptedLine) == "number" and h.lastRaw == h.acceptedLine and h.countLine == nil
        and lineID and W.CountOne(text) then
        h.countLine = lineID
    end
    local f = s.flight
    if f and text and ours(text, f.name, f.linked) then
        local area = W.Accepted(f.name)
        if area then
            succeed(area)
            if s.hideFor then
                if lineID then s.hideFor.acceptedLine = lineID else s.hideFor = nil end
            end
        end
    end
    if s.hideFor then s.hideFor.lastRaw = lineID or false end
end)

-- The line's original text, when the client gives it.
local function original(lineID)
    local chat = rawget(_G, "C_ChatInfo")
    if type(chat) ~= "table" or type(chat.GetChatLineText) ~= "function" then return nil end
    local ok, t = pcall(chat.GetChatLineText, lineID)
    t = ok and plain(t, "string")
    if t and t:find("%S") then return t end
    return nil
end

-- Blizzard's message filter: true hides the line on this chat frame.
function W.ChatFilter(_, _, msg, ...)
    expire()
    local h = s.hideFor
    if not h or not h.hide then return false end
    local lineID = plain((select(10, ...)), "number")
    local own = plain(msg, "string")
    if not lineID or not own then return false end
    local orig = original(lineID) or own
    if ours(orig, h.name, h.linked) and ours(own, h.name, h.linked) then
        if h.acceptedLine ~= nil and h.acceptedLine ~= lineID then return false end
        if h.lastRaw == lineID and h.acceptedLine ~= lineID then return false end
        return W.Accepted(h.name) ~= nil
    end
    if W.CountOne(orig) and W.CountOne(own) then
        if h.countLine == lineID then return true end
        return h.countLine == nil and type(h.acceptedLine) == "number" and h.lastRaw == h.acceptedLine
            and lineID ~= h.acceptedLine
    end
    return false
end
local filter = W.ChatFilter

--------------------------------------------------------------------------------
-- Lifecycle

local function chatUtil()
    local u = rawget(_G, "ChatFrameUtil")
    if type(u) == "table" and type(u.AddMessageEventFilter) == "function"
        and type(u.RemoveMessageEventFilter) == "function" then
        return u
    end
end

-- On: the observer and the filter.
function W.Start()
    if s.active then return end
    s.active = true
    API.RegisterEvents(observer, { "CHAT_MSG_SYSTEM", "WHO_LIST_UPDATE" })
    local u = chatUtil()
    if u then
        local ok, err = pcall(u.AddMessageEventFilter, "CHAT_MSG_SYSTEM", filter)
        if ok then s.filtered = true else API.Fail("pearl lfglocation filter", err) end
    end
end

-- Off (the setting, or the pearl): one cleanup, safe to repeat. The pacing
-- (last send, someone else's /who) survives it.
function W.Stop()
    abandon()
    s.active = false
    s.hideFor = nil
    observer:UnregisterAllEvents()
    if s.filtered then
        local u = chatUtil()
        if u then pcall(u.RemoveMessageEventFilter, "CHAT_MSG_SYSTEM", filter) end
        s.filtered = nil
    end
    for k in pairs(s.cache) do s.cache[k] = nil end
    for k in pairs(s.missed) do s.missed[k] = nil end
end

W._test = { observer = observer, filter = filter }
