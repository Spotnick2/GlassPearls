-- Mute noisy sounds (#200) across a load. A mute outlives /reload (measured), and
-- a logout is unmeasured, so the saved `held` is the cleanup evidence and the
-- first pass re-mutes every wanted file whatever was kept: Start unmutes what a
-- reload, crash or logout left held when nothing is wanted (pearl on or off),
-- re-mutes a held file the client dropped (`always`), and a re-mute that throws
-- keeps its record and is retried. Corrupt entries are dropped.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local function heldDB(on, when)
    return { pearls = { mute = on }, settings = { mute = { when = when } },
             mute = { held = { [564211] = true, [569815] = true, ["x"] = true, [-3] = true, [1.5] = true,
                               [569793] = "yes" } } }
end

-- 1. Pearl off, files left held and still muted in the client (a reload with a window open).
WoW.muted = { [564211] = true, [569815] = true }
local GP = loadAddon({ db = heldDB(false) })
check(next(WoW.muted) == nil, "off at login: what was held is unmuted")
check(next(GlassPearlsDB.mute.held) == nil, "  the ledger emptied, corrupt entries dropped")
for _, c in ipairs(WoW.muteCalls) do check(c:find("^unmute ") ~= nil, "  only unmutes: " .. c) end
eq(#WoW.muteCalls, 2, "  the two valid held files")
done("test_mute_reload (off)")
