-- Group finder locations' members setting (#168), the pearl switched on after
-- login: a /who sent before it watched is unseen, so the 10 s guard starts at
-- that Enable and nothing is hidden for the rest of the session.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon({ db = { pearls = { lfglocation = false }, settings = { lfglocation = { members = true } } } })
local LL, W, P = GP.LFGLocations, GP.LFGWho, GP.Pearls
local S = W.state

check(not P.IsOn("lfglocation"), "the pearl off at login")
check(not S.hooked, "  SendWho not watched while it has never been on")
WoW.loadGroupFinder()
WoW.lfg[1] = { members = { { name = "Solo Ist", classFilename = "ROGUE", isLeader = true } } }
local row = WoW.addRow(1)

WoW.advance(30)
P.Set("lfglocation", true)
check(S.hooked, "switched on mid-session: SendWho watched from now")
check(S.foreignSeen == true, "  what came before is unseen: nothing will be hidden this session")
WoW.hoverListing(1)
check(LL.Ready(1) == nil and select(2, LL.Ready(1)) == "wait", "  a trigger at once: refused (the 10 s guard)")
WoW.clickRow(row)
eq(#WoW.whoSent, 0, "  the click sends nothing")
WoW.advance(10.1)
check(LL.Ready(1) ~= nil, "10 s later: allowed")
WoW.clickRow(row)
eq(#WoW.whoSent, 1, "  sent")
check(S.hideFor and S.hideFor.hide == false, "  its lines won't be hidden")
WoW.who = { results = { { fullName = "Solo Ist", area = "Booty Bay" } }, total = 1 }
local a = WoW.systemLine(WoW.whoLine("Solo Ist", "Booty Bay"), 50)
local t = WoW.systemLine("1 |4player:players; total", 51)
eq(W.Known("Solo Ist"), "Booty Bay", "  the zone read")
check(a.A and a.B and t.A and t.B, "  both lines shown")

-- Off and on again keeps that: the guard's time and what was seen survive.
P.Set("lfglocation", false)
P.Set("lfglocation", true)
check(S.foreignSeen == true, "off and on: still nothing hidden this session")

done("test_lfgwho_late")
