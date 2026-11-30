-- Group finder locations' members setting (#168): an exact /who per click or
-- key press, one at a time, read from the who list (never the chat text), its
-- two chat lines hidden only when they're surely ours. The plan (Codex, 14
-- rounds) is on #168; the measurements in docs/FOREVER-PROBE.md.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local LL, W, P = GP.LFGLocations, GP.LFGWho, GP.Pearls
local S = W.state
local function box() return LL._test.box() end
local function shown() return box() ~= nil and box():IsShown() end
local function rows()
    local out = {}
    for _, r in ipairs(box().rows) do
        if r.name:IsShown() then out[#out + 1] = r.name:GetText() .. "=" .. r.area:GetText() end
    end
    return table.concat(out, ",")
end
local function foot() return box().footer:IsShown() and box().footer:GetText() or nil end
local function sent() return #WoW.whoSent end
local function filters() return #(WoW.chatFilters.CHAT_MSG_SYSTEM or {}) end
local TOTAL = "1 |4player:players; total"

-- A fresh lookup, the pacing aside (the filter's cases each need one).
local function fresh(name)
    S.lastSend, S.foreignAt, S.flight = nil, nil, nil
    S.cache[name], S.missed[name] = nil, nil
    local linked, filter = W.Exact(name)
    assert(W.Send({ name = name, linked = linked, filter = filter }), "fresh send for " .. name)
end
local function list(name, zone, n)
    WoW.who = { results = {}, total = n or 1 }
    if name then WoW.who.results[1] = { fullName = name, area = zone } end
    for i = 2, (n or 1) do WoW.who.results[i] = { fullName = "Other" .. i, area = "Elsewhere" } end
end

WoW.loadGroupFinder()
WoW.lfg[1] = { members = {
    { name = "Lead Er", classFilename = "MAGE", areaName = "Arathi Highlands", isLeader = true },
    { name = "Sweet Ly", classFilename = "PRIEST", isLeader = false },
    { name = "Disa Ra", classFilename = "MAGE", isLeader = false },
    { name = "Yuma Ko", classFilename = "MAGE", isLeader = false } } }
WoW.lfg[2] = { members = { { name = "Solo Ist", classFilename = "ROGUE", isLeader = true } } }
local row1 = WoW.addRow(1)
local row2 = WoW.addRow(2)
WoW.rowHeader = CreateFrame("Button", nil, LFGBrowseFrame)

--------------------------------------------------------------------------------
-- Off by default

check(P.IsOn("lfglocation") and P.Setting("lfglocation", "members") == false, "the pearl on, members off by default")
check(S.hooked and S.foreignSeen == false, "SendWho watched from the login Enable, nothing foreign seen")
eq(filters(), 0, "  no chat filter while members is off")
WoW.hoverListing(1)
eq(rows(), "Lead Er=Arathi Highlands", "members off: only the leader's zone (#167)")
check(foot() == nil, "  no footer")
WoW.clickRow(row1)
eq(sent(), 0, "  a click sends nothing")
check(LL.state.rows[row1] == nil, "  rows not hooked while off")
LL.OnKey()
eq(sent(), 0, "  the key sends nothing")
WoW.hoverListing(2)
check(not shown(), "a solo listing without a zone: no box (members off)")

-- Members on with the pointer still over that listing: the "?" row and the hint, no /who.
P.SetSetting("lfglocation", "members", true)
check(shown(), "members on, pointer still: the box appears")
eq(rows(), "Solo Ist=?", "  its player with ?")
eq(foot(), "Click the listing to look up the next", "  the hint (no key bound)")
eq(sent(), 0, "  no /who sent")
eq(filters(), 1, "  the chat filter registered")
check(LL.state.rows[row1] and LL.state.rows[row2], "rows already on screen hooked at activation")
check(LL.state.rows[WoW.rowHeader] == nil, "  a grouping header (no resultID) skipped")
local row3 = WoW.addRow(1)
check(LL.state.rows[row3], "  a row made later hooked through Blizzard's initializer")
WoW.bindings.GLASSPEARLS_LFGWHO = "CTRL-F"
WoW.hoverListing(1)
eq(rows(), "Lead Er=Arathi Highlands,Sweet Ly=?,Disa Ra=?,Yuma Ko=?", "a group: every member, ? where unknown")
eq(foot(), "Click the listing or press CTRL-F to look up the next", "  the hint names the key")
check(BINDING_NAME_GLASSPEARLS_LFGWHO ~= nil, "  the key's name in Key Bindings")

--------------------------------------------------------------------------------
-- A click looks up the next "?"

WoW.selectedRow = nil
WoW.clickRow(row1, "RightButton")
eq(sent(), 0, "a right click sends nothing")
WoW.clickRow(row1)
eq(sent(), 1, "a left click: one /who")
eq(WoW.whoSent[1].filter, "x-Sweet-Ly", "  exact: the tag and the linked name of the first ? member")
eq(WoW.whoSent[1].origin, 1, "  origin Social")
eq(WoW.selectedRow, row1, "  Blizzard's own click still selected the row")
eq(foot(), "Looking up Sweet Ly...", "  the footer says who")
WoW.clickRow(row1)
eq(sent(), 1, "  a click while one is in flight sends nothing")

-- The answer by chat, as measured: the list filled, then the two lines.
list("Sweet Ly", "Krol'dok Stronghold")
local s1 = WoW.systemLine(WoW.whoLine("Sweet Ly", "Krol'dok Stronghold", "Metal Horde"), 100)
check(s1.A == false and s1.B == false, "our player line hidden on both chat frames")
eq(rows(), "Lead Er=Arathi Highlands,Sweet Ly=Krol'dok Stronghold,Disa Ra=?,Yuma Ko=?", "  the zone shown")
check(S.flight == nil, "  the lookup over")
local s2 = WoW.systemLine(TOTAL, 101)
check(s2.A == false and s2.B == false, "  the total right after it hidden too")
eq(foot(), "Wait a few seconds", "  within 5 s: wait")
WoW.clickRow(row1)
eq(sent(), 1, "  a click within 5 s sends nothing")
WoW.advance(5)
WoW.tick(0.5)
eq(foot(), "Click the listing or press CTRL-F to look up the next", "after 5 s the hint comes back, pointer still")
WoW.advance(14 * 60)
WoW.tick(0.5)
eq(box().rows[2].area:GetText(), "Krol'dok Stronghold, 14 min ago", "an older answer says how old")
WoW.advance(60)
WoW.tick(0.5)
eq(box().rows[2].area:GetText(), "?", "  after 15 minutes it's forgotten")

-- The key acts only on a tooltip that's shown, for the listing it shows.
local tipF = LFGBrowseSearchEntryTooltip
tipF.IsVisible = function() return false end
LL.OnKey()
eq(sent(), 1, "the key with the tooltip no longer visible: nothing")
tipF.IsVisible = nil
WoW.leaveListing()
tipF:Show()
LL.OnKey()
eq(sent(), 1, "  the tooltip hidden then shown again without a listing: nothing (the hovered one forgotten)")
WoW.hoverListing(1)

-- The key, on the hovered listing.
LL.OnKey()
eq(sent(), 2, "the key: one /who for the hovered listing")
eq(WoW.whoSent[2].filter, "x-Sweet-Ly", "  the first ? again (forgotten)")

-- No answer: the lookup times out, "?" stays, the next click goes to the next member.
WoW.advance(3)
check(S.flight == nil, "no answer in 3 s: over")
WoW.tick(0.5)
eq(box().rows[2].area:GetText(), "?", "  ? stays")
WoW.advance(5)
WoW.clickRow(row1)
eq(WoW.whoSent[3].filter, "x-Disa-Ra", "  the next click: the next member, the silent one passed over")

-- Unrelated lines don't answer or hide: "has come online" with a stale list holding that name.
list("Disa Ra", "Old Zone")
local s3 = WoW.systemLine("|Hplayer:Disa-Ra|h[Disa Ra]|h has come online.", 110)
check(s3.A and s3.B, "a same-name notice: shown")
check(S.flight ~= nil and W.Known("Disa Ra") == nil, "  not read: the lookup still waits")
-- Two results with that name first: not an exact answer.
list("Disa Ra", "Zone", 2)
local s4 = WoW.systemLine(WoW.whoLine("Disa Ra", "Zone"), 111)
check(s4.A and s4.B, "a player line for a 2-of-2 list: shown")
check(S.flight ~= nil and W.Known("Disa Ra") == nil, "  not accepted")
list("Disa Ra", "Zone")
WoW.who.total = 20
WoW.systemLine(WoW.whoLine("Disa Ra", "Zone"), 112)
check(W.Known("Disa Ra") == nil, "  1 shown of 20 in all: not accepted")
-- An unrelated WHO_LIST_UPDATE leaves it pending; the matching one answers.
list("Someone Else", "Zone")
WoW.fire("WHO_LIST_UPDATE")
check(S.flight ~= nil, "an unrelated WHO_LIST_UPDATE: still waiting")
list("Disa Ra", "The Maker's Terrace")
WoW.fire("WHO_LIST_UPDATE")
eq(W.Known("Disa Ra"), "The Maker's Terrace", "the answer by WHO_LIST_UPDATE (the UI route): cached")
check(S.hideFor == nil, "  nothing of ours in chat on that route")
local s5 = WoW.systemLine(TOTAL, 113)
check(s5.A and s5.B, "  a 1 total after it shows")

--------------------------------------------------------------------------------
-- The answer arriving later than the hide window

WoW.advance(5)
fresh("Yuma Ko")
WoW.advance(2.5)
list("Yuma Ko", "Gadgetzan")
local s6 = WoW.systemLine(WoW.whoLine("Yuma Ko", "Gadgetzan"), 120)
local s7 = WoW.systemLine(TOTAL, 121)
eq(W.Known("Yuma Ko"), "Gadgetzan", "an answer at 2.5 s: cached")
check(S.flight == nil, "  the lookup over")
check(s6.A and s6.B and s7.A and s7.B, "  both its lines shown (past the 2 s window)")

--------------------------------------------------------------------------------
-- The chat filter, in every dispatch order

local ORDERS = {
    { "A", "B", "obs" }, { "A", "obs", "B" }, { "obs", "A", "B" },
    { "B", "A", "obs" }, { "B", "obs", "A" }, { "obs", "B", "A" },
}
local line = 1000
local function nextLine() line = line + 1; return line end
local function name(o) return table.concat(o, ",") end

for _, o in ipairs(ORDERS) do
    local tag = " [" .. name(o) .. "]"
    -- Genuine: both lines hidden on every frame.
    fresh("Alice Wy")
    list("Alice Wy", "Gadgetzan")
    local a = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o })
    local t = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(not a.A and not a.B and not t.A and not t.B, "genuine answer and total hidden" .. tag)
    eq(W.Known("Alice Wy"), "Gadgetzan", "  cached" .. tag)

    -- An unrelated notice rewritten into "1 total" on A right after the answer: B shows it,
    -- and the genuine total after it shows everywhere.
    fresh("Alice Wy")
    list("Alice Wy", "Gadgetzan")
    WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o })
    local n = WoW.systemLine("Bob Ba has come online.", nextLine(), { order = o, rewrite = { A = TOTAL } })
    check(n.B, "a notice rewritten on A only: B shows it" .. tag)
    local g = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(g.A and g.B, "  the genuine total after it shows on every frame" .. tag)

    -- A notice rewritten into Alice's who line on A before the genuine answer, the list stale:
    -- B shows it, no state from it, the genuine pair both hidden.
    fresh("Alice Wy")
    list("Alice Wy", "Stale Zone")
    local r = WoW.systemLine("Alice Wy has come online.", nextLine(),
        { order = o, rewrite = { A = WoW.whoLine("Alice Wy", "Stale Zone") } })
    check(r.B, "a notice rewritten into the answer on A: B shows it" .. tag)
    check(S.flight ~= nil, "  not an answer" .. tag)
    list("Alice Wy", "Gadgetzan")
    a = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o })
    t = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(not a.A and not a.B and not t.A and not t.B, "  the genuine answer and total still hidden" .. tag)

    -- The genuine answer discarded by an earlier filter everywhere: its total is still hidden.
    fresh("Alice Wy")
    list("Alice Wy", "Gadgetzan")
    WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o, discard = true })
    t = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(not t.A and not t.B, "the answer discarded by an earlier filter: its total hidden" .. tag)

    -- The genuine answer rewritten into "1 total" on A: A shows it, B hides the answer, both hide the total.
    fresh("Alice Wy")
    list("Alice Wy", "Gadgetzan")
    a = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o, rewrite = { A = TOTAL } })
    t = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(a.A and not a.B, "the answer rewritten into a total on A: A shows it, B hides the answer" .. tag)
    check(not t.A and not t.B, "  both hide the genuine total" .. tag)

    -- With the original text from GetChatLineText, the rewritten notice shows everywhere and
    -- the genuine total after it too (adjacency is the raw event's).
    fresh("Alice Wy")
    list("Alice Wy", "Gadgetzan")
    WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = o })
    local id = nextLine()
    WoW.chatLineText[id] = "Bob Ba has come online."
    n = WoW.systemLine("Bob Ba has come online.", id, { order = o, rewrite = { A = TOTAL } })
    check(n.A and n.B, "with the original text, the rewritten notice shows everywhere" .. tag)
    g = WoW.systemLine(TOTAL, nextLine(), { order = o })
    check(g.A and g.B, "  and the genuine total after it" .. tag)
end

-- A frame that ran after the observer shows a notice the observer rejected, even rewritten into the answer.
fresh("Alice Wy")
list("Alice Wy", "Stale Zone")
local rj = WoW.systemLine("Alice Wy has come online.", nextLine(),
    { order = { "obs", "A", "B" }, rewrite = { A = WoW.whoLine("Alice Wy", "Stale Zone") } })
check(rj.A and rj.B, "a notice the observer already rejected: shown on a later frame, rewritten or not")
-- With the original text, this frame's own text must still be ours.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local gid = nextLine()
WoW.chatLineText[gid] = WoW.whoLine("Alice Wy", "Gadgetzan")
local ot = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), gid, { rewrite = { A = "Something else." } })
check(ot.A and not ot.B, "the original is our answer, A's text isn't: A shows its text, B hides the answer")
local tid = nextLine()
WoW.chatLineText[tid] = TOTAL
local tt = WoW.systemLine(TOTAL, tid, { rewrite = { A = "Bob Ba has come online." } })
check(tt.A and not tt.B, "  the same for the total")
-- A zero total right after an accepted answer is no total of ours.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
local z0 = WoW.systemLine("0 |4player:players; total", nextLine())
check(z0.A and z0.B, "a zero total right after our answer shows")
-- Only the whole line: a who line inside a longer line isn't one.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local pre = WoW.systemLine("Note: " .. WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
check(pre.A and pre.B and S.flight ~= nil, "a who line inside a longer line: not ours")
-- A blank zone, or 2 shown of 1, isn't an answer.
list("Alice Wy", "  ")
WoW.systemLine(WoW.whoLine("Alice Wy", "  "), nextLine())
check(S.flight ~= nil and W.Known("Alice Wy") == nil, "a blank zone: not an answer")
list("Alice Wy", "Gadgetzan", 2)
WoW.who.total = 1
WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
check(S.flight ~= nil and W.Known("Alice Wy") == nil, "2 shown of 1: not an answer")
-- One lookup at a time, whatever the pacing says.
S.lastSend = nil
check(W.Blocked() == "busy", "a lookup in flight: no second one")

-- The first total of a fresh send (before any answer) shows.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local f1 = WoW.systemLine(TOTAL, nextLine())
check(f1.A and f1.B, "a total before any answer shows (nil == nil isn't adjacency)")
-- A second total after the hidden one shows.
WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
WoW.systemLine(TOTAL, nextLine())
local f2 = WoW.systemLine(TOTAL, nextLine())
check(f2.A and f2.B, "a second 1 total shows")
-- A zero total shows.
fresh("Nobody Here")
list(nil, nil, 0)
local z = WoW.systemLine("0 |4player:players; total", nextLine())
check(z.A and z.B, "a zero total shows (it names nobody)")
WoW.advance(3)
check(W.Missed("Nobody Here"), "  the lookup times out: passed over for a while")
-- The answer's lineID unreadable: cached, nothing hidden, a second line and its total shown.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local u = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine(), { order = { "obs", "A", "B" }, noLine = true })
eq(W.Known("Alice Wy"), "Gadgetzan", "an answer with an unreadable lineID: cached")
check(u.A and u.B and S.hideFor == nil, "  shown, and nothing more hidden for that send")
local u2 = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
local u3 = WoW.systemLine(TOTAL, nextLine())
check(u2.A and u2.B and u3.A and u3.B, "  a second answer line and its total show")
-- A second player line for the same name after a hidden one shows.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
local d = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
check(d.A and d.B, "a second answer line in the window shows")
-- After the 2 s window: nothing hidden, and no state kept.
fresh("Alice Wy")
WoW.advance(2)
list("Alice Wy", "Gadgetzan")
local late = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
check(late.A and late.B and S.hideFor == nil, "after 2 s: shown, the hide record dropped")
-- A secret message: neither read nor hidden.
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local sec = WoW.systemLine("x", nextLine(), { secret = true })
check(sec.A and sec.B and S.flight ~= nil, "a secret line: shown, not read")

--------------------------------------------------------------------------------
-- The who line formats

check(W.WhoTarget(WoW.whoLine("Sweet Ly", "Krol'dok Stronghold", "Metal Horde")) == "Sweet-Ly",
    "the guild form: the link target")
check(W.WhoTarget(WoW.whoLine("Sweet Ly", "Gadgetzan")) == "Sweet-Ly", "the form without a guild")
local realFmt, realGuild = WHO_LIST_FORMAT, WHO_LIST_GUILD_FORMAT
WHO_LIST_GUILD_FORMAT = "%2$s: |Hplayer:%1$s|h[%3$s]|h - %4$s (%5$d)"
WHO_LIST_FORMAT = "[%s] |Hplayer:%s|h[%s]|h - %s"
eq(W.WhoTarget("Gadgetzan: |Hplayer:Bob-Ba|h[Bob Ba]|h - Troll (45)"), "Bob-Ba", "positional specifiers")
eq(W.WhoTarget("[Alice-Wy] |Hplayer:Bob-Ba|h[Bob Ba]|h - Gadgetzan"), "Bob-Ba",
    "a reordered format: the link's target, never the first %s")
WHO_LIST_FORMAT, WHO_LIST_GUILD_FORMAT = nil, nil
check(W.WhoTarget(WoW.whoLine("Sweet Ly", "Gadgetzan")) == nil, "no format global: no line is a who line")
fresh("Alice Wy")
list("Alice Wy", "Gadgetzan")
local nf = WoW.systemLine(WoW.whoLine("Alice Wy", "Gadgetzan"), nextLine())
check(nf.A and nf.B and S.flight ~= nil, "  fail closed: shown, not read")
WHO_LIST_FORMAT, WHO_LIST_GUILD_FORMAT = realFmt, realGuild
local realNum = WHO_NUM_RESULTS
WHO_NUM_RESULTS = nil
check(not W.CountOne(TOTAL), "no WHO_NUM_RESULTS: no total is recognized")
WHO_NUM_RESULTS = realNum

--------------------------------------------------------------------------------
-- The listing's own flags, lockdown, the hover

local realInfo = C_LFGList.GetSearchResultInfo
S.lastSend, S.foreignAt, S.flight = nil, nil, nil
S.missed["Sweet Ly"], S.cache["Sweet Ly"] = nil, nil      -- (it timed out above)
WoW.hoverListing(1)
WoW.chatLockdown = true
WoW.tick(0.5)
eq(rows(), "Lead Er=Arathi Highlands,Sweet Ly=?,Disa Ra=The Maker's Terrace,Yuma Ko=Gadgetzan",
    "(listing 1: one ? left)")
check(foot() == nil, "a ? row with no lookup possible (lockdown): no hint")
WoW.chatLockdown = false
WoW.lfg[3] = { isDelisted = true, members = WoW.lfg[1].members }
check(LL.Ready(3) == nil and select(2, LL.Ready(3)) == "listing", "a delisted listing: no lookup")
WoW.lfg[3] = { hasSelf = true, members = WoW.lfg[1].members }
check(LL.Ready(3) == nil, "your own listing: no lookup")
C_LFGList.GetSearchResultInfo = function(id)
    local i = realInfo(id); if i then i.hasSelf = WoW.Secret("self") end; return i
end
check(LL.Ready(1) == nil, "an unreadable hasSelf: no lookup")
C_LFGList.GetSearchResultInfo = realInfo
WoW.chatLockdown = true
WoW.hoverListing(1)
check(LL.Ready(1) == nil and select(2, LL.Ready(1)) == "lockdown", "chat lockdown: no lookup")
check(foot() == nil, "  and no hint")
WoW.chatLockdown = false
WoW.tick(0.5)
check(foot() ~= nil and foot():find("Click the listing"), "lockdown over: the hint back, pointer still")

-- An answer for A while B is hovered: cached under A's member, B drawn as B.
S.cache["Sweet Ly"] = nil
WoW.clickRow(row1)
eq(WoW.whoSent[#WoW.whoSent].filter, "x-Sweet-Ly", "(a lookup from listing 1)")
WoW.hoverListing(2)
list("Sweet Ly", "Tanaris")
WoW.systemLine(WoW.whoLine("Sweet Ly", "Tanaris"), nextLine())
eq(W.Known("Sweet Ly"), "Tanaris", "an answer while another listing is hovered: cached under its name")
eq(rows(), "Solo Ist=?", "  the hovered listing drawn as itself")
-- The group finder closed before the answer: the box stays hidden.
WoW.advance(5)
WoW.hoverListing(2)
WoW.clickRow(row2)
LFGParentFrame:Hide()
list("Solo Ist", "Booty Bay")
WoW.systemLine(WoW.whoLine("Solo Ist", "Booty Bay"), nextLine())
check(not shown(), "the finder closed before the answer: no box")
LFGParentFrame:Show()

--------------------------------------------------------------------------------
-- The empty box stays awake with members on

WoW.advance(5)
WoW.hoverListing(1)
WoW.lfg[1].throws = true
WoW.tick(0.5)
check(shown() and box():GetAlpha() == 0, "every getter unreadable: kept shown, invisible")
local tip = LFGBrowseSearchEntryTooltip
UIParent._top = 1000
tip._top, tip._bottom = 900, 600
WoW.tick(0.1)
eq(box():GetAlpha(), 0, "  the tooltip moving to a usable side: still invisible")
WoW.lfg[1].throws = nil
WoW.tick(0.5)
check(box():GetAlpha() == 1 and rows():find("Lead Er", 1, true), "readable again: the rows back, pointer still")
WoW.lfg[1].throws = true
WoW.tick(0.5)
P.SetSetting("lfglocation", "members", false)
check(not shown(), "members off on an empty listing: hidden")
WoW.lfg[1].throws = nil
tip._top, tip._bottom, UIParent._top = nil, nil, nil
WoW.hoverListing(2)
check(not shown(), "members off: a listing without a zone has no box again")
eq(filters(), 0, "  the filter removed")
eq(S.active, false, "  the lookups stopped")

-- Off and on keeps the pacing; a late timer can't end a newer lookup.
P.SetSetting("lfglocation", "members", true)
WoW.advance(5)
WoW.hoverListing(2)
WoW.clickRow(row2)
local n0 = sent()
P.SetSetting("lfglocation", "members", false)
P.SetSetting("lfglocation", "members", true)
WoW.clickRow(row2)
eq(sent(), n0, "off and on: still within 5 s of the last send")
WoW.advance(5)
WoW.clickRow(row2)
eq(sent(), n0 + 1, "  5 s later: sent")
local tok = S.flight and S.flight.token
WoW.advance(2.9)
P.SetSetting("lfglocation", "members", false)
P.SetSetting("lfglocation", "members", true)
WoW.advance(0.2)
check(not W.Missed("Solo Ist"), "  the old timer after off/on doesn't mark a miss")
check(tok ~= nil, "(the lookup had a token)")

--------------------------------------------------------------------------------
-- Someone else's /who, and our own send failing

-- A throw (a secret): recorded as a plain text, nothing left in flight.
WoW.advance(10)
GP.failures["pearl lfglocation who"] = nil
WoW.whoThrows = WoW.Secret("refused")
WoW.hoverListing(2)
WoW.clickRow(row2)
eq(GP.failures["pearl lfglocation who"], "SendWho threw", "a secret throw: recorded as a plain text")
check(S.flight == nil and S.hideFor == nil and S.ownPending == 0, "  nothing left in flight")
C_FriendList.SendWho("x-Bob-Ba")
check(S.foreignSeen == true, "  the next foreign send is still recognized")

-- From now on someone else has sent a /who this session: our lookups still read, hide nothing.
S.foreignAt = WoW.now
check(LL.Ready(2) == nil and select(2, LL.Ready(2)) == "wait", "a trigger within 10 s of a foreign /who: refused")
eq(foot(), "Wait a few seconds", "  the footer says to wait")
WoW.advance(10)
WoW.tick(0.5)
check(LL.Ready(2) ~= nil, "  10 s later: allowed")
S.cache["Solo Ist"], S.missed["Solo Ist"] = nil, nil
WoW.clickRow(row2)
check(S.hideFor and S.hideFor.hide == false, "a lookup after a foreign /who: nothing will be hidden")
list("Solo Ist", "Booty Bay")
local v1 = WoW.systemLine(WoW.whoLine("Solo Ist", "Booty Bay"), nextLine())
local v2 = WoW.systemLine(TOTAL, nextLine())
eq(W.Known("Solo Ist"), "Booty Bay", "  the zone cached")
check(v1.A and v1.B and v2.A and v2.B, "  both lines visible (the reply may be theirs)")
-- A foreign send while ours is in flight abandons it.
WoW.advance(10)
S.cache["Solo Ist"] = nil
WoW.clickRow(row2)
check(S.flight ~= nil, "(in flight)")
C_FriendList.SendWho("x-Solo-Ist")
check(S.flight == nil and S.hideFor == nil, "someone else's /who abandons ours")
-- A nested send inside ours is someone else's.
WoW.advance(10)
WoW.whoInside = function() C_FriendList.SendWho("x-Other-One") end
WoW.clickRow(row2)
check(S.flight == nil and S.hideFor == nil, "a /who sent inside ours (another addon's hook): ours abandoned")
eq(S.ownPending, 0, "  the exemption used once")

-- Disable: one cleanup.
P.Set("lfglocation", false)
check(S.active == false and S.flight == nil and filters() == 0, "the pearl off: stopped, the filter removed")
P.Set("lfglocation", true)
eq(filters(), 1, "  on again with members on: the filter back")

done("test_lfgwho")
