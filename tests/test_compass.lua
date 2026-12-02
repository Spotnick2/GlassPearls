-- The shared compass (#139, from #93's ring; drawn by LibCompass-1.0 since
-- #172): owners and their requests. The highest-priority owner with a request
-- is shown, even while it keeps itself hidden; Drop touches only its owner's
-- request and hands the ring over only if it was showing (or arriving);
-- Changed is applied at the owner's next Want, as a fresh target; an owner
-- with `near` arrives (per target), one without is drawn at any distance; the
-- label in the lens; the tint, the saved spot, the failures, the MINOR floor.
-- The drawing itself (bearing, tooltip, drag) is test_books_compass.lua's.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local C = GP.Compass

-- Two owners: "low" (priority 1, arrives within 10) and "high" (priority 2, no arrival).
local low = { n = 100, w = 0, hidden = false, arrived = 0, icon = 1001, dressed = 0 }
local high = { n = 0, w = 100, hidden = false, label = "3", dressed = 0, tip = "high" }
C.Register("low", {
    priority = 1, near = 10,
    Arrive = function() low.arrived = low.arrived + 1; C.Drop("low") end,
    Hidden = function() return low.hidden end,
    Point = function() return low.n, low.w end,
    Icon = function() low.dressed = low.dressed + 1; return low.icon end,
    Tooltip = function(t) t:SetText("low") end,
})
C.Register("high", {
    priority = 2,
    Hidden = function() if high.hidden == "throw" then error("no") end return high.hidden end,
    -- Only on HereBeDragons' continent 1: the raw instance case below proves which continent it is given.
    Point = function(c) if c ~= 1 then return nil end return high.n, high.w end,
    Label = function() high.dressed = high.dressed + 1; return high.label end,
    Tooltip = function(t) t:SetText(high.tip) end,
})
WoW.playerWorld = { 0, 0, 1 }   -- west, north, continent
WoW.facing = 0
local function W() return C._test.widgets() end
local function text() return W().text._text end

check(C._test.ring() == nil, "nothing made before a Want")
C.Want("low")
check(C._test.ring() ~= nil, "the first Want makes the ring")
check(C.IsShown() and C.Shown() == "low", "one owner: shown for it")
eq(text(), "100 yd", "  its distance")
eq(W().icon._file, 1001, "  its icon")
check(W().icon:IsShown() and W().label == nil, "  an icon, no label yet")

C.Want("high")
eq(C.Shown(), "high", "a higher owner takes the ring")
eq(W().label._text, "3", "  its label in the lens")
check(W().label:IsShown(), "  shown")
check(not W().icon:IsShown(), "  no icon")
check(C.Wants("low"), "  the lower one's request kept")

high.hidden = true
WoW.tick()
check(not C.IsShown(), "the higher owner hidden: the ring hides")
eq(C.Top(), "high", "  and stays reserved for it (no stale lower target)")
C.Want("low")
check(not C.IsShown(), "  a lower owner's Want doesn't show it meanwhile")
high.hidden = "throw"
C.Want("high")
check(not C.IsShown(), "Hidden() throwing: hidden")
check(GP.failures["compass policy"] ~= nil, "  recorded")
high.hidden = false
C.Want("high")
check(C.IsShown() and C.Shown() == "high", "  its own Want brings it back")

C.Drop("low")
check(C.IsShown() and C.Shown() == "high" and C.Wants("high"), "the lower owner drops: the higher one is untouched")
C.Want("low")
C.Drop("high")
check(C.IsShown() and C.Shown() == "low", "the higher one drops: the ring goes to the lower one")
eq(text(), "100 yd", "  drawn for it at once")
eq(W().icon._file, 1001, "  with its own icon")

-- The winner dropped while hidden: the ring stays hidden until a Want (as before #172).
C.Want("high")
high.hidden = true
WoW.tick()
check(not C.IsShown(), "the higher owner hidden")
C.Drop("high")
check(not C.IsShown(), "  dropped while hidden: the lower owner isn't shown at once")
eq(C.Top(), "low", "  though it now has the ring")
C.Want("low")
check(C.IsShown() and C.Shown() == "low", "  its next Want shows it")
high.hidden = false

-- Changed: applied at the owner's next Want, as a fresh target.
local n, before = low.dressed, C._test.targets.low
low.icon = 1002
C.Changed("low")
eq(low.dressed, n, "Changed: nothing at once")
WoW.tick()
eq(low.dressed, n, "  nor on the next frame")
C.Want("low")
eq(low.dressed, n + 1, "  read again at the next Want")
eq(W().icon._file, 1002, "  the new icon")
check(C._test.targets.low ~= before, "  a fresh target table")
local same = C._test.targets.low
C.Want("low")
check(C._test.targets.low == same, "an ordinary Want reuses it")

-- A route's tooltip under a still cursor: the label unchanged, the text changed (a step appended).
C.Want("high")
local disc = W().disc
disc:GetScript("OnEnter")(disc)
check(GameTooltip:IsShown() and GameTooltip._lines and GameTooltip._lines[1] == "high", "the tooltip over the ring")
high.tip = "high, step appended"
C.Changed("high")
C.Want("high")
eq(W().label._text, "3", "  the label unchanged")
eq(GameTooltip._lines and GameTooltip._lines[1], "high, step appended", "  the tooltip refreshed under the still cursor")
disc:GetScript("OnLeave")(disc)
high.tip = "high"
C.Drop("high")

-- Arrival: only an owner with `near`, per target.
low.n = 5
C.Want("low")
eq(low.arrived, 1, "an owner with near: arrives within it")
check(not C.IsShown() and not C.Wants("low"), "  dropping itself hides the ring")
high.n, high.w = 3, 0
C.Want("high")
check(C.IsShown() and text() == "3 yd", "an owner without near: drawn even 3 yards away")
high.n = 0
WoW.tick()
check(C.IsShown() and text() == "0 yd", "  and at 0 yards (no arrival)")
high.n = 3

-- An arriving higher owner hands the ring to a pending lower one inside its Arrive.
local top = { n = 2, w = 0, arrived = 0 }
C.Register("top", {
    priority = 3, near = 10,
    Arrive = function() top.arrived = top.arrived + 1; C.Drop("top") end,
    Hidden = function() return false end,
    Point = function() return top.n, top.w end,
    Icon = function() return 2002 end,
})
C.Want("high")
C.Want("top")
eq(top.arrived, 1, "a higher owner arrives at once")
check(C.IsShown() and C.Shown() == "high", "  the pending lower owner takes the ring inside its Drop")
eq(text(), "3 yd", "  drawn for it")

-- An owner's icon read again when the ring passes back to it (no Changed in between).
C.Want("low")
low.n = 100
C.Want("low")
check(C.Shown() == "high", "the route holds the ring over the book")
low.icon = 1003
C.Drop("high")
eq(C.Shown(), "low", "  dropped: the book takes it")
eq(W().icon._file, 1003, "  with its icon read again")
C.Drop("low")
C.Want("high")

-- Hidden must say exactly false: nil hides.
high.hidden = nil
C.Want("high")
check(not C.IsShown(), "Hidden() returning nil: hidden")
high.hidden = false
C.Want("high")

-- The tooltip: an explicit false hides it; an owner without Tooltip has none.
high.tip = false
local tipSpec = { priority = 5, Hidden = function() return false end, Point = function() return 30, 0 end,
    Tooltip = function(t) t:SetText("x"); return false end }
C.Register("tipless", tipSpec)
C.Want("tipless")
disc = W().disc
disc:GetScript("OnEnter")(disc)
check(not GameTooltip:IsShown(), "a Tooltip returning false: no tooltip")
disc:GetScript("OnLeave")(disc)
tipSpec.Tooltip = nil
C.Changed("tipless")
C.Want("tipless")
disc:GetScript("OnEnter")(disc)
check(not GameTooltip:IsShown(), "an owner without Tooltip: no tooltip")
disc:GetScript("OnLeave")(disc)
C.Drop("tipless")
high.tip = "high"

-- The target unreadable: hidden, the request kept.
high.n = WoW.Secret("n")
WoW.tick()
check(not C.IsShown() and C.Wants("high"), "a secret target: hidden, still wanted")
high.n = 3
C.Want("high")
check(C.IsShown(), "  back")

-- The raw instance differs from HereBeDragons' continent: the target names none, so it still draws.
WoW.playerWorld = { 0, 0, 1, raw = 9999 }
C.Want("high")
check(C.IsShown() and text() == "3 yd", "a raw instance unlike HBD's continent: still drawn")
WoW.playerWorld = { 0, 0, 1 }

-- The tint follows the look.
local rim = W().rim
check(rim._vertex and math.abs(rim._vertex[1] - 0.80) < 1e-6, "WoW Forever's look: the bronze rim")
local active = GP.Theme.Active
GP.Theme.Active = function() return "glass" end
C.Want("high")
check(math.abs(W().rim._vertex[1] - 0.97) < 1e-6, "Glass UI's look: the pearl rim at the next Want")
GP.Theme.Active = active
C.Want("high")
check(math.abs(W().rim._vertex[1] - 0.80) < 1e-6, "  and back")

C.Drop("high")
check(not C.IsShown() and C.Top() == nil, "no owner left: hidden")
C.Drop("high")
check(not C.IsShown(), "a second Drop: nothing")

-- The saved spot: the books' key, read and written through the library's store.
eq(C.HOME[1], -110, "home: GlassPearls' place in the library's table")
GP.charDB.booksCompass = { x = 40, y = -50 }
eq(select(1, C._test.store.get()), 40, "the store reads booksCompass")
C._test.store.set(nil, nil)
eq(GP.charDB.booksCompass, nil, "  and clears it")
C._test.store.set(12, -34)
check(GP.charDB.booksCompass.x == 12 and GP.charDB.booksCompass.y == -34, "  and writes it")
C.ResetPosition()
eq(GP.charDB.booksCompass, nil, "ResetPosition clears the saved spot")

-- An owner's Icon throwing: recorded, no icon.
C.Register("bad", {
    priority = 4, Hidden = function() return false end, Point = function() return 50, 0 end,
    Icon = function() error("icon refused") end,
})
C.Want("bad")
check(GP.failures["compass icon"] ~= nil, "an Icon that throws: recorded")
check(C.IsShown(), "  the ring still drawn")
C.Drop("bad")

-- The MINOR floor: LibCompass older than r2, or absent: no ring, recorded once.
C._test.reset()
C._test.unmake()
GP.failures["compass library"] = nil
local getLibrary = LibStub.GetLibrary
local asked = 0
LibStub.GetLibrary = function(self, major, silent)
    if major == "LibCompass-1.0" then
        asked = asked + 1
        return getLibrary(self, major, silent), 1
    end
    return getLibrary(self, major, silent)
end
C.Want("high")
check(C._test.ring() == nil and not C.IsShown(), "LibCompass r1: no ring")
check(GP.failures["compass library"] and GP.failures["compass library"]:find("2 needed", 1, true), "  recorded")
eq(asked, 1, "  the library asked once")
C.Want("high")
eq(asked, 1, "  and never again (recorded once)")
check(not C.Wants("high") and C.Top() == nil, "  no request recorded")
C.Drop("high")
C._test.unmake()
GP.failures["compass library"] = nil
LibStub.GetLibrary = function(self, major, silent)
    if major == "LibCompass-1.0" then return nil end
    return getLibrary(self, major, silent)
end
C.Want("high")
C.Want("low")
check(C._test.ring() == nil and GP.failures["compass library"] and
    GP.failures["compass library"]:find("not loaded", 1, true), "LibCompass absent: no ring, recorded")
check(not C.Wants("high") and not C.Wants("low") and C.Top() == nil, "  no request recorded")
C.Drop("high")
LibStub.GetLibrary = getLibrary
check(select(2, LibStub:GetLibrary("LibCompass-1.0")) >= C.MINOR, "the loaded copy meets the floor")

done("test_compass")
