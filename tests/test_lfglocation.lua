-- Group finder locations (#165): the hooks once the load-on-demand group finder
-- exists (before or after Enable); the people as Blizzard's tooltip lists them
-- (the leader at any size, then members plainly not the leader, up to 10);
-- every return and field plain or unread; only people with a zone (#167: the
-- client gives a group's leader's only); "|" escaped; no box without one; below the tooltip, above when only above fits; hidden with the
-- tooltip, the group finder closing, or the pearl off; nothing written on
-- Blizzard's tooltip.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local LL, P = GP.LFGLocations, GP.Pearls
local function box() return LL._test.box() end
local function shown() return box() ~= nil and box():IsShown() end
local function rows()
    local out = {}
    for _, r in ipairs(box().rows) do
        if r.name:IsShown() then out[#out + 1] = r.name:GetText() .. "=" .. r.area:GetText() end
    end
    return table.concat(out, ",")
end

check(P.IsOn("lfglocation"), "on by default")
check(not LL.state.hooked, "the group finder not loaded: no hook yet")

-- The group finder loads later: hooked at its ADDON_LOADED, once.
WoW.loadGroupFinder()
check(LL.state.hooked, "hooked when the group finder loads")
eq(WoW.hooked[_G]["LFGBrowseSearchEntryTooltip_UpdateAndShow"], 1, "  one secure hook on UpdateAndShow")
WoW.fire("ADDON_LOADED", "SomethingElse")
eq(WoW.hooked[_G]["LFGBrowseSearchEntryTooltip_UpdateAndShow"], 1, "  never a second")
local tip = LFGBrowseSearchEntryTooltip
local before = {}
for k in pairs(tip) do before[k] = true end

-- A solo listing.
WoW.lfg[1] = { members = { { name = "Arthas", classFilename = "WARRIOR", areaName = "Elwynn Forest", isLeader = true } } }
WoW.hoverListing(1)
check(shown(), "a solo listing with a zone: the box")
eq(rows(), "Arthas=Elwynn Forest", "  its player and zone")
eq(box():GetParent(), UIParent, "  our own UIParent child")
eq(box()._strata, "TOOLTIP", "  tooltip strata")
check(box()._mouse == false, "  click-through")
local p = box()._points[1]
check(p and p[1] == "TOPLEFT" and p[2] == tip and p[3] == "BOTTOMLEFT", "  below Blizzard's tooltip")
check(box():GetWidth() >= tip:GetWidth(), "  at least the tooltip's width")
local r1 = box().rows[1]
local cr = { r1.name:GetTextColor() }
eq(cr[1], 0.78, "  the name in its class colour")

-- Hidden with the tooltip.
WoW.leaveListing()
check(not shown(), "the tooltip hidden: the box too")

-- A group: the leader first, then members not flagged, in index order.
WoW.lfg[2] = { members = {
    { name = "Bob", classFilename = "PRIEST", areaName = "Duskwood", isLeader = false },
    { name = "Lead", classFilename = "MAGE", areaName = "Stormwind City", isLeader = true },
    { name = "Cid", classFilename = "ROGUE", isLeader = false },
    { name = "Dee", classFilename = "MAGE", areaName = "Ironforge", isLeader = WoW.Secret("lead") },
    { name = "Eve", classFilename = "MAGE", areaName = "Darnassus" },
    { name = "Gil", classFilename = "DRUID", areaName = "Teldrassil", isLeader = false },
} }
local deeLead = WoW.lfg[2].members[4].isLeader
local realIsSecret, deeChecked = GP.API.IsSecret, 0
GP.API.IsSecret = function(v)
    if rawequal(v, deeLead) then deeChecked = deeChecked + 1 end
    return realIsSecret(v)
end
WoW.hoverListing(2)
GP.API.IsSecret = realIsSecret
eq(rows(), "Lead=Stormwind City,Bob=Duskwood,Gil=Teldrassil",
    "a group: leader, then plainly-not-leader members, only those with a zone")
check(deeChecked > 0, "  a secret isLeader checked for secrecy before any comparison")
local white = { box().rows[3].name:GetTextColor() }
eq(white[2], 1, "  a class the client has no colour for: white")

-- As measured (#167): a group's members come with no zone, so the leader's alone.
WoW.lfg[15] = { members = {
    { name = "Shae", classFilename = "MAGE", areaName = "Arathi Highlands", isLeader = true },
    { name = "Sweet", classFilename = "PRIEST", isLeader = false },
    { name = "Disa", classFilename = "MAGE", isLeader = false },
    { name = "Yuma", classFilename = "MAGE", isLeader = false },
    { name = "Vento", classFilename = "MAGE", isLeader = false } } }
WoW.hoverListing(15)
eq(rows(), "Shae=Arathi Highlands", "a measured group: the leader's zone alone, no Unknown rows")

-- Row A to row B without a leave: redrawn.
WoW.hoverListing(1)
eq(rows(), "Arthas=Elwynn Forest", "row to row with no leave: redrawn, extra rows hidden")

-- No known area anywhere: no box.
WoW.lfg[3] = { members = { { name = "Fay", classFilename = "MAGE", isLeader = true } } }
WoW.hoverListing(3)
check(not shown(), "no zone known: no box")
WoW.lfg[3].members[1].areaName = "   "
WoW.hoverListing(3)
check(not shown(), "a blank zone is unknown")
WoW.lfg[3].members[1].areaName = WoW.Secret("area")
WoW.hoverListing(3)
check(not shown(), "a secret zone is unknown")

-- "|" escaped.
WoW.lfg[4] = { members = { { name = "Gus", classFilename = "MAGE", areaName = "A|cffff0000B", isLeader = true } } }
WoW.hoverListing(4)
eq(rows(), "Gus=A||cffff0000B", "a zone's | escaped")

-- Unreadable listings: nothing, and the previous box gone.
WoW.hoverListing(1)
check(shown(), "(shown again)")
WoW.lfg[5] = { throws = true, members = WoW.lfg[1].members }
WoW.hoverListing(5)
check(not shown(), "the getters throwing: no box, the previous one hidden")
WoW.lfg[6] = { info = false, members = WoW.lfg[1].members }
WoW.hoverListing(6)
check(not shown(), "no listing info: no box")
local realInfo = C_LFGList.GetSearchResultInfo
local secretArgs = 0
for _, fn in ipairs({ "GetSearchResultInfo", "GetSearchResultLeaderInfo", "GetSearchResultPlayerInfo" }) do
    local real = C_LFGList[fn]
    C_LFGList[fn] = function(id, ...)
        if issecretvalue(id) then secretArgs = secretArgs + 1 end
        return real(id, ...)
    end
end
local wrappedInfo = C_LFGList.GetSearchResultInfo
WoW.hoverListing(WoW.Secret("id"))
check(not shown(), "a secret result ID: no box")
eq(secretArgs, 1, "  never handed to a getter (only Blizzard's own read in the fake)")
secretArgs = 0
check(LL.People(WoW.MarkSecret(4242, "resultID")) == nil, "a secret numeric result ID: no people")
eq(secretArgs, 0, "  never handed to a getter")
realInfo = wrappedInfo
C_LFGList.GetSearchResultInfo = function() return WoW.Secret("info") end
WoW.hoverListing(1)
check(not shown(), "a whole secret listing return: no box")
C_LFGList.GetSearchResultInfo = function(id)
    return WoW.MarkSecret({ searchResultID = id, numMembers = 1 }, "info")   -- a secret table reads as a table
end
WoW.hoverListing(1)
check(not shown(), "  a secret table: no box (never indexed)")
C_LFGList.GetSearchResultInfo = realInfo
local realLeader = C_LFGList.GetSearchResultLeaderInfo
C_LFGList.GetSearchResultLeaderInfo = function() return WoW.Secret("leader") end
WoW.hoverListing(1)
check(not shown(), "a secret leader return on a solo listing: no box")
WoW.hoverListing(2)
eq(rows(), "Bob=Duskwood,Gil=Teldrassil", "  a group keeps its readable members")
C_LFGList.GetSearchResultLeaderInfo = realLeader
WoW.lfg[7] = { leader = { name = WoW.Secret("n"), areaName = "Duskwood" }, members = {} , numMembers = 1 }
WoW.hoverListing(7)
check(not shown(), "a secret name: the person skipped")
WoW.lfg[8] = { numMembers = WoW.Secret("n"), members = WoW.lfg[2].members }
WoW.hoverListing(8)
eq(rows(), "Lead=Stormwind City", "a secret member count: the leader alone")
WoW.lfg[9] = { leader = false, members = WoW.lfg[2].members }
WoW.hoverListing(9)
eq(rows(), "Bob=Duskwood,Gil=Teldrassil", "no leader info: the members, the flagged leader skipped")
WoW.lfg[10] = { members = WoW.lfg[2].members, playerThrows = { [1] = true } }
WoW.hoverListing(10)
eq(rows(), "Lead=Stormwind City,Gil=Teldrassil", "one member's read throwing: that row skipped")

-- The 10-member rule: 10 listed, 11 the leader alone.
local function group(n)
    local m = { { name = "Leader", classFilename = "MAGE", areaName = "Orgrimmar", isLeader = true } }
    for i = 2, n do m[i] = { name = "M" .. i, classFilename = "MAGE", areaName = "Zone", isLeader = false } end
    return { members = m }
end
WoW.lfg[11] = group(10)
WoW.hoverListing(11)
eq(#box().rows, 10, "10 people: all listed")
WoW.lfg[12] = group(11)
WoW.hoverListing(12)
eq(rows(), "Leader=Orgrimmar", "11 people: the leader alone, as Blizzard's tooltip")

-- Above when below doesn't fit, below otherwise; unreadable geometry: below.
UIParent._top = 1000
WoW.hoverListing(1)
p = box()._points[1]
check(p[1] == "TOPLEFT", "its edges not laid out yet: below")
tip._top, tip._bottom = 90, 10                        -- Blizzard's SetPoint, laid out by the next frame
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "BOTTOMLEFT" and p[2] == tip and p[3] == "TOPLEFT", "no room below: above the tooltip, on its update")
tip._top, tip._bottom = 900, 600
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT", "room below again: back below, on its update")
tip._top, tip._bottom = 995, 10
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPLEFT" and box():GetAlpha() == 0, "room nowhere, the sides unreadable: invisible, never over it")
check(shown(), "  still shown, so its update can place it later")
tip._top, tip._bottom = 90, WoW.Secret("bottom")
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPLEFT", "a secret edge: below")
eq(p[5], -LL.GAP, "  below with the gap")
local h = box():GetHeight()
tip._top, tip._bottom = 300, LL.GAP + h                  -- an exact fit below
WoW.tick(0.1)
eq(box()._points[1][1], "TOPLEFT", "an exact fit below, the gap included: below")
tip._bottom = LL.GAP + h - 1
WoW.tick(0.1)
p = box()._points[1]
eq(p[1], "BOTTOMLEFT", "one pixel short: above")
eq(p[5], LL.GAP, "  above with the gap")
tip._top = 1000 - LL.GAP - h                              -- an exact fit above
WoW.tick(0.1)
eq(box()._points[1][1], "BOTTOMLEFT", "  an exact fit above: above")
tip._top = 1000 - LL.GAP - h + 1
WoW.tick(0.1)
eq(box()._points[1][1], "TOPLEFT", "  one pixel short above too, the sides unreadable: none")
eq(box():GetAlpha(), 0, "  invisible")

-- Neither below nor above (Codex on #166: 10 rows, a 600-tall screen, the tooltip from 140 to 460): beside it,
-- right first, then left; no room anywhere: invisible.
UIParent._top, UIParent._right = 600, 1000
WoW.lfg[14] = group(10)
WoW.hoverListing(14)
tip._top, tip._bottom, tip._left, tip._right = 460, 140, 300, 520
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPLEFT" and p[2] == tip and p[3] == "TOPRIGHT" and p[4] == LL.GAP, "neither fits: right of the tooltip")
eq(box():GetAlpha(), 1, "  visible")
tip._left, tip._right = LL.GAP + box():GetWidth(), 1000 - box():GetWidth()
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPRIGHT" and p[3] == "TOPLEFT" and p[4] == -LL.GAP, "  no room right: left of it, an exact fit")
tip._left = LL.GAP + box():GetWidth() - 1
WoW.tick(0.1)
check(box():GetAlpha() == 0 and shown(), "  no room on any side: invisible, still shown")
tip._top = 900
UIParent._top = 1000
tip._bottom = LL.GAP + box():GetHeight()
WoW.tick(0.1)
check(box()._points[1][1] == "TOPLEFT" and box()._points[1][3] == "BOTTOMLEFT" and box():GetAlpha() == 1,
    "  room below again: below and visible")
tip._top, tip._bottom, tip._left, tip._right, UIParent._top, UIParent._right = nil, nil, nil, nil, nil, nil

-- Wider than the tooltip: the zone column after the widest name, the box around the widest zone.
WoW.lfg[13] = { members = {
    { name = "Averyveryverylongname", classFilename = "MAGE", areaName = "Ash", isLeader = true },
    { name = "Al", classFilename = "MAGE", areaName = "The Eastern Plaguelands, far to the north", isLeader = false } } }
WoW.hoverListing(13)
local r = box().rows
local nameW = math.max(r[1].name:GetStringWidth(), r[2].name:GetStringWidth())
eq(r[2].area._points[1][2], LL.PAD + nameW + LL.COLUMN, "the zone column after the widest name")
eq(box():GetWidth(), LL.PAD + nameW + LL.COLUMN + r[2].area:GetStringWidth() + LL.PAD,
    "the box around the widest zone")
check(box():GetWidth() > tip:GetWidth(), "  wider than the tooltip")

-- The group finder closing with the tooltip still shown: our box goes.
WoW.hoverListing(1)
check(shown(), "(shown)")
local realVisible = tip.IsVisible
tip.IsVisible = function() return false end
WoW.tick(0.1)
check(not shown(), "the tooltip no longer visible (a hidden parent): the box hidden on its update")
tip.IsVisible = function() return WoW.Secret("vis") end
WoW.hoverListing(1)
check(not shown(), "visibility unreadable: no box")
rawset(tip, "IsVisible", nil)
check(tip.IsVisible == realVisible, "(restored)")

-- The finder closing (or a tab switch) without the row's OnLeave: the tooltip stays shown, the box doesn't,
-- and reopening before an update doesn't bring the old listing back.
WoW.hoverListing(1)
check(shown(), "(shown)")
LFGParentFrame:Hide()
check(tip:IsShown(), "  (Blizzard's tooltip left shown)")
check(not shown(), "the finder closed: hidden at once (the browse page's OnHide)")
LFGParentFrame:Show()
WoW.tick(0.1)
check(not shown(), "  reopened before an update: still hidden until a fresh hover")
WoW.hoverListing(1)
check(shown(), "  a fresh hover: shown")
LFGBrowseFrame:Hide()
check(not shown(), "the browse page hidden (a tab switch): hidden")
WoW.hoverListing(1)
check(not shown(), "  the browse page hidden: UpdateAndShow draws nothing")
LFGBrowseFrame:Show()
WoW.hoverListing(1)
check(shown(), "(shown)")
LFGBrowseFrame.IsVisible = function() return false end   -- no longer visible, no OnHide seen
WoW.tick(0.1)
check(not shown(), "the browse page no longer visible without an OnHide: hidden on the box's update")
LFGBrowseFrame.IsVisible = nil

-- Off and on between updates: hidden until a fresh hover. A to B with nothing known: hidden.
WoW.hoverListing(1)
P.Set("lfglocation", false)
P.Set("lfglocation", true)
WoW.tick(0.1)
check(not shown(), "off and on between updates: hidden until a fresh hover")
WoW.hoverListing(1)
check(shown(), "(shown)")
WoW.hoverListing(3)
check(not shown(), "row A to row B with no known zone: hidden")

-- Off: no box, nothing drawn; on again works.
WoW.hoverListing(1)
check(shown(), "(shown)")
P.Set("lfglocation", false)
check(not shown(), "switched off: hidden at once")
WoW.hoverListing(1)
check(not shown(), "  off: the hook draws nothing")
P.Set("lfglocation", true)
WoW.hoverListing(1)
check(shown(), "on again: drawn")
eq(WoW.hooked[_G]["LFGBrowseSearchEntryTooltip_UpdateAndShow"], 1, "  still one hook")

-- Nothing written on Blizzard's tooltip (our hooks aside).
local added = {}
for k in pairs(tip) do if not before[k] then added[#added + 1] = tostring(k) end end
table.sort(added)
eq(table.concat(added, ","), "", "no field written on Blizzard's tooltip")

done("test_lfglocation")
