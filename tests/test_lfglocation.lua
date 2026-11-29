-- Group finder locations (#165): the hooks once the load-on-demand group finder
-- exists (before or after Enable); the people as Blizzard's tooltip lists them
-- (the leader at any size, then members plainly not the leader, up to 10);
-- every return and field plain or unread; "|" escaped; no box without a known
-- area; below the tooltip, above when only above fits; hidden with the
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
} }
WoW.hoverListing(2)
eq(rows(), "Lead=Stormwind City,Bob=Duskwood,Cid=Unknown", "a group: leader, then plainly-not-leader members")
local grey = { box().rows[3].area:GetTextColor() }
eq(grey[1], LL.GREY[1], "  an unknown zone in grey")
local white = { box().rows[3].name:GetTextColor() }
eq(white[1], 1, "  a class the client has no colour for: white")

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
WoW.hoverListing(WoW.Secret("id"))
check(not shown(), "a secret result ID: no box")
local realInfo = C_LFGList.GetSearchResultInfo
C_LFGList.GetSearchResultInfo = function() return WoW.Secret("info") end
WoW.hoverListing(1)
check(not shown(), "a whole secret listing return: no box")
C_LFGList.GetSearchResultInfo = realInfo
local realLeader = C_LFGList.GetSearchResultLeaderInfo
C_LFGList.GetSearchResultLeaderInfo = function() return WoW.Secret("leader") end
WoW.hoverListing(1)
check(not shown(), "a secret leader return on a solo listing: no box")
WoW.hoverListing(2)
eq(rows(), "Bob=Duskwood,Cid=Unknown", "  a group keeps its readable members")
C_LFGList.GetSearchResultLeaderInfo = realLeader
WoW.lfg[7] = { leader = { name = WoW.Secret("n"), areaName = "Duskwood" }, members = {} , numMembers = 1 }
WoW.hoverListing(7)
check(not shown(), "a secret name: the person skipped")
WoW.lfg[8] = { numMembers = WoW.Secret("n"), members = WoW.lfg[2].members }
WoW.hoverListing(8)
eq(rows(), "Lead=Stormwind City", "a secret member count: the leader alone")
WoW.lfg[9] = { leader = false, members = WoW.lfg[2].members }
WoW.hoverListing(9)
eq(rows(), "Bob=Duskwood,Cid=Unknown", "no leader info: the members, the flagged leader skipped")
WoW.lfg[10] = { members = WoW.lfg[2].members, playerThrows = { [1] = true } }
WoW.hoverListing(10)
eq(rows(), "Lead=Stormwind City,Cid=Unknown", "one member's read throwing: that row skipped")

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
check(p[1] == "TOPLEFT", "room nowhere: below")
tip._top, tip._bottom = 90, WoW.Secret("bottom")
WoW.tick(0.1)
p = box()._points[1]
check(p[1] == "TOPLEFT", "a secret edge: below")
tip._top, tip._bottom, UIParent._top = nil, nil, nil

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
