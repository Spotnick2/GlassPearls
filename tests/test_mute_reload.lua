-- Mute noisy sounds (#200) across a load, the pearl off. A mute outlives /reload
-- (measured), so the saved `held` is the cleanup evidence: Start unmutes what a
-- reload, crash or logout left held, and drops corrupt entries. An unmute that
-- fails there is retried at the next loading screen, though no Enable ran (Codex
-- on #201). The re-mute cases (`always`) are test_mute_always.lua's.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local function heldDB(on, when)
    return { pearls = { mute = on }, settings = { mute = { when = when } },
             mute = { held = { [564211] = true, [569815] = true, ["x"] = true, [-3] = true, [1.5] = true,
                               [569793] = "yes" } } }
end

-- 1. Pearl off, files left held and still muted in the client (a reload with a window open);
--    one unmute fails once.
WoW.muted = { [564211] = true, [569815] = true }
WoW.unmuteThrows[564211] = 1
local GP = loadAddon({ db = heldDB(false) })
check(not WoW.muted[569815], "off at login: a held file is unmuted")
check(WoW.muted[564211] == true, "  the one whose unmute failed is still muted")
check(GlassPearlsDB.mute.held[564211] == true and GlassPearlsDB.mute.held[569815] == nil,
      "  only it stays held")
local n = 0
for _ in pairs(GlassPearlsDB.mute.held) do n = n + 1 end
eq(n, 1, "  corrupt entries dropped")

-- 2. The next loading screen puts it right.
WoW.fire("PLAYER_LEAVING_WORLD")
check(next(WoW.muted) == nil, "a loading screen retries the failed unmute")
check(next(GlassPearlsDB.mute.held) == nil, "  the ledger emptied")
for _, c in ipairs(WoW.muteCalls) do check(c:find("^unmute ") ~= nil, "  only unmutes: " .. c) end
eq(#WoW.muteCalls, 3, "  the two valid held files, one twice")
done("test_mute_reload (off)")
