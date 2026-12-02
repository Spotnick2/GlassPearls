-- Pearls/LFGLocations.lua: group finder locations (#165). Hovering a listing in
-- the group finder shows, under Blizzard's tooltip, where its people are.
--
-- Forever's group finder is Blizzard_GroupFinder_VanillaStyle (load on demand).
-- A listing's row calls the global LFGBrowseSearchEntryTooltip_UpdateAndShow
-- (Blizzard_LFGVanilla_Browse.lua:534-546, 578-875), then anchors its tooltip.
-- That tooltip is Blizzard's own frame, sized in script: nothing is written on
-- it (no field, size, point or child). The zone is LfgSearchResultPlayerInfo's
-- optional areaName, which Blizzard's UI never shows.
--
-- Our box is a UIParent child anchored to the tooltip, below it, or above it
-- when below doesn't fit, beside it when neither does, and invisible when
-- nothing clear is left (never over the tooltip). It shows only while the pearl is on and both the
-- tooltip and the browse page (LFGBrowseFrame) read plainly visible: the
-- tooltip is a UIParent child, so a tab switch or the finder closing may leave
-- it shown. Hidden at once by either frame's OnHide and by Disable, and by its
-- own OnUpdate (only while shown) when that stops being true; only a fresh
-- UpdateAndShow shows it again.
--
-- The people are Blizzard's tooltip's, in its order: the leader at any size,
-- then, only up to 10 members, each member whose isLeader is plainly false.
-- Measured 2026-11-29 (71139): the client fills areaName for a solo player and
-- a group's leader, never the other members (#167). The getters are
-- SecretInChatMessagingLockdown and MayReturnNothing: every return and field
-- is read plain or not at all.
--
-- The setting `members` (off; #168) adds the other members: each with its
-- areaName, else a zone looked up by /who (LFGWho.lua), else "?". A click on a
-- listing, or the key GLASSPEARLS_LFGWHO over it, looks up the next "?", one
-- at a time. With it off, only the people with an areaName are listed (#167).

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local W = GP.LFGWho
local LL = {}
GP.LFGLocations = LL

LL.KEY = "lfglocation"
LL.BINDING = "GLASSPEARLS_LFGWHO"
LL.MAX_MEMBERS = 10          -- Blizzard's tooltip lists members only up to 10 (:646)
LL.PAD, LL.ROW, LL.GAP, LL.COLUMN = 10, 14, 2, 10
LL.REFRESH = 0.5             -- seconds between rereads of the hovered listing, members on

BINDING_NAME_GLASSPEARLS_LFGWHO = "Look up a group finder member's zone"

local state = { hooked = false, rows = setmetatable({}, { __mode = "k" }) }
LL.state = state
local events = CreateFrame("Frame")
local box

local function plain(v, kind)
    if API.IsSecret(v) or type(v) ~= kind then return nil end
    return v
end

-- One call in a pcall; nil when it throws or its first return isn't plain.
local function ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or API.IsSecret(v) then return nil end
    return v
end

local function text(v)
    v = plain(v, "string")
    if not v or not v:find("%S") then return nil end
    return (v:gsub("|", "||"))
end

local function classColor(classFile)
    classFile = plain(classFile, "string")
    local lists = rawget(_G, "C_ClassColor")
    local c = classFile and lists and ask(lists.GetClassColor, classFile)
    if type(c) ~= "table" then return nil end
    local r, g, b = plain(c.r, "number"), plain(c.g, "number"), plain(c.b, "number")
    if r and g and b then return { r, g, b } end
end

local function members()
    return LL.enabled == true and GP.Pearls.Setting(LL.KEY, "members") == true
end
LL.Members = members

-- One person: { name (shown), raw (looked up), area (areaName), color }, or nil.
-- Without `all`, only someone with a plain name and zone; with it, anyone
-- with a plain name.
local function person(info, all)
    if type(info) ~= "table" then return nil end
    local raw = plain(info.name, "string")
    local name, area = text(raw), text(info.areaName)
    if not name or not (area or all) then return nil end
    return { name = name, raw = raw, area = area, color = classColor(info.classFilename) }
end

-- The listing's people, as Blizzard's tooltip orders them, or nil when there
-- are none (or the listing can't be read). `all`: those without a zone too.
function LL.People(resultID, all)
    resultID = plain(resultID, "number")
    local api = rawget(_G, "C_LFGList")
    if not resultID or type(api) ~= "table" then return nil end
    local info = ask(api.GetSearchResultInfo, resultID)
    if type(info) ~= "table" then return nil end
    local list = {}
    local leader = person(ask(api.GetSearchResultLeaderInfo, resultID), all)
    if leader then list[1] = leader end
    local n = plain(info.numMembers, "number")
    if n and n % 1 == 0 and n >= 1 and n <= LL.MAX_MEMBERS then
        for i = 1, n do
            local m = ask(api.GetSearchResultPlayerInfo, resultID, i)
            if type(m) == "table" and plain(m.isLeader, "boolean") == false then   -- a secret is never compared
                list[#list + 1] = person(m, all)
            end
        end
    end
    if #list == 0 then return nil end
    return list
end

-- The next person to look up: no areaName, no fresh answer, not passed over.
function LL.Next(people)
    for _, p in ipairs(people or {}) do
        if not p.area and not W.Known(p.raw) and not W.Missed(p.raw) then return p end
    end
    return nil
end

-- The only send decision (the hint, the click and the key): the target and
-- its filter, ready to send, or nil and why.
function LL.Ready(resultID)
    if not members() then return nil, "off" end
    local blocked = W.Blocked()
    if blocked then return nil, blocked end
    resultID = plain(resultID, "number")
    local api = rawget(_G, "C_LFGList")
    local info = resultID and type(api) == "table" and ask(api.GetSearchResultInfo, resultID)
    if type(info) ~= "table" or plain(info.isDelisted, "boolean") ~= false or plain(info.hasSelf, "boolean") ~= false then
        return nil, "listing"
    end
    local p = LL.Next(LL.People(resultID, true))
    if not p then return nil, "none" end
    local linked, filter = W.Exact(p.raw)
    if not linked then return nil, "name" end
    return { name = p.raw, linked = linked, filter = filter }
end

--------------------------------------------------------------------------------
-- The box

local function tooltip() return rawget(_G, "LFGBrowseSearchEntryTooltip") end
local function browse() return rawget(_G, "LFGBrowseFrame") end

local function visible(f)
    if type(f) ~= "table" or not f.IsVisible then return false end
    local v = ask(f.IsVisible, f)
    return v == true
end

-- A frame's edge in screen pixels, or nil.
local function edge(f, method)
    local e = ask(f[method], f)
    local s = ask(f.GetEffectiveScale, f)
    e, s = plain(e, "number"), plain(s, "number")
    if e and s then return e * s end
end

-- Where the box goes without covering the tooltip: "below", else "above", else
-- beside it ("right", else "left"), else "none" (kept shown but invisible, so
-- its update can place it once the tooltip moves; clamping would otherwise
-- push it over the tooltip). "below" when the vertical edges can't be read.
function LL.Side(tip)
    local h, w = edge(box, "GetHeight"), edge(box, "GetWidth")
    local bottom, top = edge(tip, "GetBottom"), edge(tip, "GetTop")
    local screenTop = edge(UIParent, "GetTop")
    local s = plain(ask(box.GetEffectiveScale, box), "number")
    if not (h and bottom and top and screenTop and s) then return "below" end
    local gap = LL.GAP * s
    if bottom - gap - h >= 0 then return "below" end
    if top + gap + h <= screenTop then return "above" end
    local left, right, screenRight = edge(tip, "GetLeft"), edge(tip, "GetRight"), edge(UIParent, "GetRight")
    if not (w and left and right and screenRight) then return "none" end
    if right + gap + w <= screenRight then return "right" end
    if left - gap - w >= 0 then return "left" end
    return "none"
end

local function place(tip, side)
    if state.side == side then return end
    state.side = side
    box:ClearAllPoints()
    if side == "above" then
        box:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 0, LL.GAP)
    elseif side == "right" then
        box:SetPoint("TOPLEFT", tip, "TOPRIGHT", LL.GAP, 0)
    elseif side == "left" then
        box:SetPoint("TOPRIGHT", tip, "TOPLEFT", -LL.GAP, 0)
    else                                               -- below, and none's anchor
        box:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, -LL.GAP)
    end
    box:SetAlpha(side == "none" and 0 or 1)
end

local function hide()
    if box then box:Hide() end
    state.side, state.empty = nil, nil
end

-- The hovered listing, redrawn: after an answer, a setting change, a refresh.
function LL.Redraw()
    if state.hovered and visible(tooltip()) and visible(browse()) then
        LL.Draw(state.hovered)
    end
end

local function onUpdate(_, elapsed)
    local tip = tooltip()
    if not (LL.enabled and visible(tip) and visible(browse())) then return hide() end
    if members() then
        state.since = (state.since or 0) + (plain(elapsed, "number") or 0)
        if state.since >= LL.REFRESH then
            state.since = 0
            local ok, err = pcall(LL.Redraw)
            if not ok then API.Fail("pearl lfglocation", err); return hide() end
            if not (box and box:IsShown()) then return end
        end
    end
    if state.empty then return end                     -- kept awake, invisible: no placement
    place(tip, LL.Side(tip))
end

local function build()
    if box then return box end
    box = API.SafeFrame("Frame", UIParent, "TooltipBackdropTemplate", nil, "GlassPearlsLFGLocations")
    box:SetFrameStrata("TOOLTIP")
    box:SetClampedToScreen(true)
    box:EnableMouse(false)
    box:Hide()
    box.header = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    box.header:SetPoint("TOPLEFT", LL.PAD, -LL.PAD)
    box.header:SetText("Location")
    box.footer = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    box.footer:SetJustifyH("LEFT")
    box.footer:Hide()
    box.rows = {}
    box:SetScript("OnUpdate", onUpdate)
    return box
end

local function row(i)
    local r = box.rows[i]
    if r then return r end
    r = {
        name = box:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall"),
        area = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"),
    }
    r.name:SetJustifyH("LEFT")
    r.area:SetJustifyH("LEFT")
    box.rows[i] = r
    return r
end

local function width(fs)
    return plain(ask(fs.GetStringWidth, fs), "number") or 0
end

-- A zone looked up a while ago says how long ago.
local function ago(area, age)
    local m = math.floor(age / 60)
    if m < 1 then return area end
    return ("%s, %d min ago"):format(area, m)
end

-- The footer, with members on: what is happening, or what a click would do.
local function footer(resultID, people)
    local busy = W.Busy()
    if busy then return ("Looking up %s..."):format((busy:gsub("|", "||"))) end
    local unknown = false
    for _, p in ipairs(people) do
        if not p.area and not W.Known(p.raw) then unknown = true; break end
    end
    if not unknown then return nil end
    local t, why = LL.Ready(resultID)
    if t then
        local key = plain(ask(rawget(_G, "GetBindingKey"), LL.BINDING), "string")
        if key then return ("Click the listing or press %s to look up the next"):format(key) end
        return "Click the listing to look up the next"
    end
    if why == "wait" or why == "busy" then return "Wait a few seconds" end
    return nil
end

-- Draw a listing's people under the tooltip, or hide the box. With members on
-- and nobody readable (chat lockdown can make every getter secret), the box
-- stays shown but invisible, so its update keeps re-reading the listing.
function LL.Draw(resultID)
    local tip = tooltip()
    if not (LL.enabled and visible(tip) and visible(browse())) then return hide() end
    local all = members()
    local people = LL.People(resultID, all)
    if not people then
        if not (all and plain(resultID, "number")) then return hide() end
        build()
        for _, r in ipairs(box.rows) do r.name:Hide(); r.area:Hide() end
        box.footer:Hide()
        state.empty, state.side = true, nil
        box:SetAlpha(0)
        box:Show()
        return
    end
    state.empty = nil
    build()
    local nameW, areaW = 0, 0
    for i, p in ipairs(people) do
        local r = row(i)
        r.name:SetText(p.name)
        local c = p.color or { 1, 1, 1 }
        r.name:SetTextColor(c[1], c[2], c[3])
        local area, age = p.area, nil
        if not area then area, age = W.Known(p.raw) end
        if area then
            r.area:SetText(age and ago(text(area), age) or area)
            r.area:SetTextColor(1, 1, 1)
        else
            r.area:SetText("?")
            r.area:SetTextColor(0.5, 0.5, 0.5)
        end
        r.name:Show(); r.area:Show()
        nameW, areaW = math.max(nameW, width(r.name)), math.max(areaW, width(r.area))
    end
    for i = #people + 1, #box.rows do box.rows[i].name:Hide(); box.rows[i].area:Hide() end
    local y = -LL.PAD - LL.ROW - 2
    for i = 1, #people do
        local r = box.rows[i]
        r.name:ClearAllPoints(); r.area:ClearAllPoints()
        r.name:SetPoint("TOPLEFT", LL.PAD, y)
        r.area:SetPoint("TOPLEFT", LL.PAD + nameW + LL.COLUMN, y)
        y = y - LL.ROW
    end
    local foot = all and footer(resultID, people)
    local footW = 0
    if foot then
        box.footer:SetText(foot)
        box.footer:ClearAllPoints()
        box.footer:SetPoint("TOPLEFT", LL.PAD, y - 2)
        box.footer:Show()
        footW = width(box.footer)
        y = y - LL.ROW - 2
    else
        box.footer:Hide()
    end
    local w = math.max(LL.PAD + nameW + LL.COLUMN + areaW + LL.PAD, width(box.header) + 2 * LL.PAD,
        footW + 2 * LL.PAD, plain(ask(tip.GetWidth, tip), "number") or 0)
    box:SetSize(w, -y + LL.PAD)
    state.side = nil
    place(tip, LL.Side(tip))
    box:Show()
end

--------------------------------------------------------------------------------
-- The lookups' triggers

-- Look up the next "?" of a listing, if it can be now; redraws either way.
function LL.LookUp(resultID)
    if not members() then return false end
    local t = LL.Ready(resultID)
    local sent = t and W.Send(t) or false
    LL.Redraw()
    return sent
end

-- The key (Bindings.xml): the listing whose tooltip is shown.
function LL.OnKey()
    if not members() or not state.hovered then return end
    if not (visible(tooltip()) and visible(browse())) then return end
    LL.LookUp(state.hovered)
end

-- A left click on a listing row, after Blizzard's own (its selection).
local function onRow(frame, button)
    if not members() or plain(button, "string") ~= "LeftButton" then return end
    local id = plain(frame.resultID, "number")
    if not id then return end
    local ok, err = pcall(LL.LookUp, id)
    if not ok then API.Fail("pearl lfglocation who", err) end
end

local function hookRow(frame)
    if type(frame) ~= "table" or state.rows[frame] or type(frame.HookScript) ~= "function" then return end
    state.rows[frame] = true
    frame:HookScript("OnClick", onRow)
end

-- The rows: each new one through Blizzard's initializer, and once each those
-- already on screen (only rows: a grouping header has no resultID).
local function tryHookRows()
    if not state.initHooked and type(rawget(_G, "LFGBrowseSearchEntry_Init")) == "function" then
        state.initHooked = true
        hooksecurefunc("LFGBrowseSearchEntry_Init", function(frame) hookRow(frame) end)
    end
    local page = browse()
    local scroll = type(page) == "table" and page.ScrollBox
    if type(scroll) == "table" and type(scroll.EnumerateFrames) == "function" then
        local ok, err = pcall(function()
            for _, f in scroll:EnumerateFrames() do
                if type(f) == "table" and plain(f.resultID, "number") then hookRow(f) end
            end
        end)
        if not ok then API.Fail("pearl lfglocation rows", err) end
    end
    return state.initHooked == true
end

--------------------------------------------------------------------------------
-- Hooks: once, when the group finder's tooltip, its function and the browse
-- page exist.

local function forget()
    state.hovered = nil
    hide()
end

local function tryHook()
    if not state.hooked then
        local tip, page = tooltip(), browse()
        if type(rawget(_G, "LFGBrowseSearchEntryTooltip_UpdateAndShow")) ~= "function" or type(tip) ~= "table"
            or type(page) ~= "table" then
            return false
        end
        state.hooked = true
        hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", function(_, resultID)
            state.hovered = plain(resultID, "number")
            local ok, err = pcall(LL.Draw, resultID)
            if not ok then API.Fail("pearl lfglocation", err); hide() end
        end)
        tip:HookScript("OnHide", forget)
        page:HookScript("OnHide", forget)
    end
    if members() then return tryHookRows() end
    return true
end

events:SetScript("OnEvent", function()
    if tryHook() then events:UnregisterAllEvents() end
end)

local function arm()
    if not tryHook() then API.RegisterEvents(events, { "ADDON_LOADED" }) end
end

-- Members on (at Enable, or switched on): the lookups, the rows, and the
-- hovered listing redrawn so its "?" rows show with the pointer still.
local function activate()
    W.Start()
    arm()
    LL.Redraw()
end

local function enable()
    LL.enabled = true
    W.Install(not state.started)
    if members() then activate() else arm() end
end

local function disable()
    LL.enabled = false
    W.Stop()
    events:UnregisterAllEvents()
    hide()
end

local function onSettingChanged(name)
    if name ~= "members" or not LL.enabled then return end
    if members() then
        activate()
    else
        W.Stop()
        LL.Redraw()
    end
end

W.onChange = function() LL.Redraw() end

local function configure(panel, refreshers)
    local P = GP.Pearls
    local cb, refresh = GP.UI.Check(panel, "Look up the other members' zones",
        function() return P.Setting(LL.KEY, "members") end,
        function(on) P.SetSetting(LL.KEY, "members", on) end,
        { tip = "Click a listing, or press its key over one, to look up its next member with /who." })
    cb:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, 0)
    refreshers[#refreshers + 1] = refresh
    local keyLine = GP.UI.Label(panel, "", "GameFontHighlightSmall")
    keyLine:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 4, -10)
    refreshers[#refreshers + 1] = function()
        local key = plain(ask(rawget(_G, "GetBindingKey"), LL.BINDING), "string")
        keyLine:SetText("Key: " .. (key or "not bound (Key Bindings > Glass Pearls)"))
    end
    local note = GP.UI.Label(panel,
        "The game gives the zone of a solo player or a group's leader only. With this on, the other members show "
            .. "\"?\": each click on the listing sends one /who for the next one, at most one every 5 seconds. The "
            .. "answer is the sub-zone, kept 15 minutes; its two chat lines are hidden while you haven't sent a /who of "
            .. "your own this session.",
        "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", keyLine, "BOTTOMLEFT", 0, -12)
    note:SetWidth(380)
    note:SetWordWrap(true)
end

GP.Pearls.Register({
    key = LL.KEY,
    name = "Group finder locations",
    desc = "Hovering a listing in the group finder shows the zone of its player or group leader, under the game's "
        .. "tooltip; optionally the other members' too, by /who.",
    help = "When you hover a listing in the group finder, a small box under the game's tooltip names the zone "
        .. "the player is in, or for a group, its leader's: the game gives no zone for the other members. When it "
        .. "gives none at all, the box doesn't show.\n\n"
        .. "\"Look up the other members' zones\" (off by default) lists the other members too, with \"?\" until "
        .. "you look them up: a left click on the listing, or the key under Key Bindings > Glass Pearls while you "
        .. "hover it, sends one /who for the next one. One at a time, at most one every 5 seconds; an answer is kept "
        .. "15 minutes. The pearl hides its own two chat lines, except after you've sent a /who yourself this "
        .. "session.",
    default = true,
    category = "Social",
    section = "Group",
    defaults = { members = false },
    configure = configure,
    onSettingChanged = onSettingChanged,
    Enable = enable,
    Disable = disable,
    Start = function() state.started = true end,
})

LL._test = { box = function() return box end, events = events, onRow = onRow }
