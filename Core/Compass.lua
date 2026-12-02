-- Core/Compass.lua: the compass ring any pearl points with (#93, shared by
-- #139), drawn by LibCompass-1.0 (#172; r2+: a label in the lens, arrival per
-- target). This file is GlassPearls' side: the owners, which one the ring
-- shows, and the helpers the route list uses. The library draws the ring
-- (lens, icon or label, rim, arrow and arc, distance, tooltip, Alt-drag,
-- clamping) and evaluates it each frame while shown.
--
-- Owners: a pearl registers once (`Register(owner, spec)`) and asks for the
-- ring (`Want`) or stops asking (`Drop`, which touches only its own request).
-- The ring shows the highest-priority owner with a request, even while that
-- owner keeps it hidden (a hidden owner reserves the ring: never a lower
-- one's stale target flashing in). `Changed(owner)` is applied at that
-- owner's next `Want` (both owners call `Want` right after it): a fresh
-- target table, so the library also refreshes a tooltip under a still cursor.
--
-- spec = { priority, Point(continent, north, west) -> the target's north, west
-- | nil (given the player's), Icon() -> texture | nil, Label() -> text | nil,
-- Tooltip(tooltip) (sets its lines; false: no tooltip), Hidden() -> bool,
-- near?, Arrive()? }. Only an owner with `near` arrives: within it, the
-- library clears the target, hides the ring and `Arrive()` is called once. An
-- owner without (a route) is drawn at any distance and advances on its own.
--
-- The library hides the ring (the target kept) when the owner says hidden or
-- a read fails, and only a `Show` wakes it: the owners' tickers call `Want`
-- every tick, which is that `Show`.
--
-- Positions are HereBeDragons' world coordinates (continent, north, west), as
-- the owners' data is; the library measures from UnitPosition, the same north
-- and west (HBD reads UnitPosition; only the instance ID may differ, so the
-- target names no `instance` and `Point` picks by HBD's continent).
-- NodeRadar measured on 70450: GetPlayerFacing is counter-clockwise from
-- north, 0 to 2pi; a point's bearing from (north, west) is atan2(-east,
-- north); an arrow at bearing - facing points true.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local C = {}
GP.Compass = C

-- Our own copy of the arrow, for the route list's rows (Pearls/WayFrame.lua).
C.MEDIA = "Interface\\AddOns\\GlassPearls\\Media\\"
C.LIB = "LibCompass-1.0"
C.MINOR = 2             -- the label and per-target arrival
C.HOME = { -110, -160 } -- GlassPearls' home in the library's table, beside NodeRadar's ring
C.TINTS = { forever = { 0.80, 0.62, 0.38 }, glass = { 0.97, 0.97, 1 } }   -- bronze, pearl
-- The saved spot keeps the books' key (#93): renaming it would lose every placement.
C.SAVE_KEY = "booksCompass"

local TAU = 2 * math.pi

local specs, wanted = {}, {}
local targets, changed = {}, {}   -- [owner] = the table given to Show; [owner] = true: a fresh one next
local inst, failed                -- the ring; true once it can't be made (recorded once)
local shownOwner                  -- the owner whose target was last given to Show
local tinted                      -- the TINTS key applied
local arriving = false            -- inside onArrive: the ring counts as shown for a hand-over

local function num(v)
    if API.IsSecret(v) or type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end
C.Num = num
local function wrap(a) return (a + math.pi) % TAU - math.pi end
C.Wrap = wrap

local function facing()
    local ok, f = pcall(GetPlayerFacing)
    return ok and num(f) or nil
end
C.Facing = facing

local function lib(name)
    local stub = rawget(_G, "LibStub")
    return stub and stub(name, true)
end

-- The player's world position: continent, north, west; nil when unreadable.
function C.Position()
    local HBD = lib("HereBeDragons-2.0")
    if not (HBD and HBD.GetPlayerWorldPosition) then return nil end
    local ok, west, north, continent = pcall(HBD.GetPlayerWorldPosition, HBD)
    if not ok then return nil end
    west, north, continent = num(west), num(north), num(continent)
    if not (west and north and continent) then return nil end
    return continent, north, west
end

-- The angle of an arrow pointing from (north, west) to (tn, tw), counter-
-- clockwise from straight ahead for a facing f.
function C.Angle(north, west, tn, tw, f)
    local dn, east = tn - north, -(tw - west)
    return wrap(math.atan2(-east, dn) - f)
end

-- The saved spot, an offset from UIParent's centre (the library's store).
local store = {
    get = function()
        local c = GP.charDB
        local s = type(c) == "table" and c[C.SAVE_KEY]
        if type(s) ~= "table" then return nil end
        local x, y = num(s.x), num(s.y)
        if x and y then return x, y end
        return nil
    end,
    set = function(x, y)
        if type(GP.charDB) ~= "table" then return end
        GP.charDB[C.SAVE_KEY] = (num(x) and num(y)) and { x = x, y = y } or nil
    end,
}

--------------------------------------------------------------------------------
-- Owners

function C.Register(owner, spec)
    specs[owner] = spec
end

local function top()
    local best, bestP
    for owner in pairs(wanted) do
        local p = specs[owner] and specs[owner].priority or 0
        if not best or p > bestP then best, bestP = owner, p end
    end
    return best
end
C.Top = top

--------------------------------------------------------------------------------
-- The ring

local function tintKey()
    local key = GP.Theme and GP.Theme.Active and GP.Theme.Active() or "forever"
    return C.TINTS[key] and key or "forever"
end

local function options()
    tinted = tintKey()
    return {
        size = "medium",
        style = { tint = C.TINTS[tinted] },
        home = { C.HOME[1], C.HOME[2] },
        position = store,
        near = false,                                   -- arrival is per target
        onArrive = function(t)
            local spec = type(t) == "table" and specs[t.owner]
            if not (spec and spec.Arrive) then return end
            arriving = true
            local ok, err = pcall(spec.Arrive)
            arriving = false
            if not ok then error(err, 0) end            -- the library reports it ("arrive")
        end,
        policy = function(t)
            local spec = specs[t.owner]
            return spec ~= nil and spec.Hidden() == false
        end,
        tooltip = function(tooltip, t)
            local spec = specs[t.owner]
            if not (spec and spec.Tooltip) then return false end
            return spec.Tooltip(tooltip) ~= false
        end,
        report = function(text, kind) API.Fail("compass " .. tostring(kind), text) end,
    }
end

-- The ring, made on the first Want; nil (recorded once) without LibCompass r2+.
local function ring()
    if inst or failed then return inst end
    local stub = rawget(_G, "LibStub")
    local L, minor
    if type(stub) == "table" and type(stub.GetLibrary) == "function" then
        L, minor = stub:GetLibrary(C.LIB, true)
    end
    if not L or type(minor) ~= "number" or minor < C.MINOR then
        failed = true
        API.Fail("compass library", L and ("%s minor %s, %d needed"):format(C.LIB, tostring(minor), C.MINOR)
            or C.LIB .. " is not loaded")
        return nil
    end
    local ok, made = pcall(L.New, L, options())
    if not ok then
        failed = true
        API.Fail("compass library", made)
        return nil
    end
    inst = made
    return inst
end

-- An owner's Icon or Label, nil when absent or it throws (recorded).
local function read(spec, name)
    local fn = spec[name]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn)
    if not ok then
        API.Fail("compass " .. name:lower(), v)
        return nil
    end
    return v
end

local function dressTarget(t, spec)
    t.icon = read(spec, "Icon")
    t.label = read(spec, "Label")
end

-- The owner's target: reused, or fresh after Changed (a new table: the library
-- re-dresses the tooltip only for one). Its spot is the owner's Point at
-- HereBeDragons' position.
local function targetFor(owner)
    local spec = specs[owner]
    local t = targets[owner]
    if t and not changed[owner] then
        if owner ~= shownOwner then dressTarget(t, spec) end
        return t
    end
    changed[owner] = nil
    t = {
        owner = owner,
        arrive = spec.near or false,
        position = function()
            local continent, north, west = C.Position()
            if not continent then return nil end
            return spec.Point(continent, north, west)
        end,
    }
    dressTarget(t, spec)
    targets[owner] = t
    return t
end

-- Show `owner`'s target: the bookkeeping first (Show can arrive at once and
-- run another Drop), then the tint, then the Show.
local function show(owner)
    local r = ring()
    if not r then return end
    local t = targetFor(owner)
    shownOwner = owner
    local key = tintKey()
    if key ~= tinted then
        tinted = key
        r.SetStyle({ tint = C.TINTS[key] })
    end
    r.Show(t)
end

-- An owner asks for the ring: the top owner's target shown (the ring made on
-- the first). Without the library, nothing is recorded.
function C.Want(owner)
    if not specs[owner] or not ring() then return end
    wanted[owner] = true
    show(top())
end

-- An owner stops asking: only its own request. When it was the ring's owner,
-- the next one takes the ring if the ring was showing (or arriving), else the
-- ring stays hidden until a Want.
function C.Drop(owner)
    if not wanted[owner] then return end
    local prev = top()
    local wasShown = arriving or (inst ~= nil and inst.IsShown())
    wanted[owner] = nil
    if prev ~= owner or not inst then return end
    local nextOwner = top()
    if nextOwner and wasShown then
        show(nextOwner)
    else
        shownOwner = nil
        inst.Hide()
    end
end

function C.Changed(owner) changed[owner] = true end

function C.Wants(owner) return wanted[owner] == true end
function C.IsShown() return inst ~= nil and inst.IsShown() end
function C.Shown() return C.IsShown() and shownOwner or nil end

-- Back to its home (/gpearls books compass reset), shown or not, any owner.
function C.ResetPosition()
    if inst then
        inst.ResetPosition()
    else
        store.set(nil, nil)
    end
end

C._test = {
    ring = function() return inst end,
    widgets = function() return inst and inst._test end,
    targets = targets, wanted = wanted, store = store,
    reset = function()
        for k in pairs(wanted) do wanted[k] = nil end
        for k in pairs(targets) do targets[k] = nil end
        for k in pairs(changed) do changed[k] = nil end
        shownOwner = nil
        if inst then inst.Hide() end
    end,
    unmake = function() inst, failed, tinted = nil, nil, nil end,
}
