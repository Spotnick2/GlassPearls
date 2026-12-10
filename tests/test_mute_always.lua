-- Mute noisy sounds (#200) across a load, `always`: whether a mute outlives a
-- logout is unmeasured, so the first pass of a session re-mutes every wanted
-- file even when the ledger says held. A re-mute that throws keeps its record and
-- is retried by the next pass; held files no longer wanted are unmuted.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

WoW.muted = {}                                     -- the client dropped them (a logout)
WoW.muteThrows[569815] = 2                         -- its re-mutes at Enable and at Start throw
local GP = loadAddon({ db = { pearls = { mute = true },
    settings = { mute = { when = "always", wolves = false } },
    mute = { held = { [564211] = true, [569815] = true, [569793] = true } } } })
local held = GlassPearlsDB.mute.held

check(WoW.muted[569793] == true, "a held, wanted file the client dropped: muted again")
check(WoW.muted[568424] == true, "a wanted file never held: muted")
check(WoW.muted[564211] == nil and held[564211] == nil, "a held file no longer wanted (wolves off): unmuted")
check(WoW.muted[569815] == nil, "a re-mute that throws: not muted")
check(held[569815] == true, "  its record kept")
check(GP.failures["mute mute 569815"] ~= nil, "  recorded")
SlashCmdList.GLASSPEARLS("mute")
check(chatHas("Muted by this pearl: 567944, 568424, 569793, 569802, 569812%. Still to put right %(a call failed%): 569815%."),
    "  /gpearls mute lists it as still to put right, not as muted")
local order = table.concat(WoW.muteCalls, ",")
check(order:find("unmute 569793,mute 569793", 1, true) ~= nil, "a held file is unmuted before its re-mute (no stacking)")
check(not order:find("unmute 568424", 1, true), "  a file never held is only muted")
local P = GP.Pearls
P.SetSetting("mute", "alchemy", false)            -- any later pass
check(WoW.muted[569815] == true, "  the next pass mutes it")
check(WoW.muted[569793] == nil and held[569793] == nil, "alchemy off: unmuted")

done("test_mute_always")
