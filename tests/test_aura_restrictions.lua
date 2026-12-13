-- Aura sounds under the client's addon restrictions (#203). Measured on 71346:
-- at a reload inside a party dungeon, out of combat, every AddAuraSound call of
-- the fixate alert (4) and the buff alerts (10) raised ADDON_ACTION_BLOCKED,
-- and the sounds stayed off for the session. Here: a login under a restriction
-- calls nothing, says "held (<type>)", records no refusal, and registers every
-- sound once ADDON_RESTRICTION_STATE_CHANGED says it lifted; an Activating
-- dispatch keeps holding; a restriction lifting in combat waits for its end;
-- a Buffs setting changed while held.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

WoW.restrictions[4] = 2      -- Map: logged in inside the dungeon
local GP = loadAddon()
local F, B, P = GP.Fixate, GP.Buffs, GP.Pearls
local BUFF_IDS = { 29166, 456195, 10060, 1022, 5599, 10278, 442948, 6940, 20729, 1044 }

local function count()
    local n = 0
    for _ in pairs(WoW.auraSounds) do n = n + 1 end
    return n
end
local function soundsFor(id)
    for _, x in pairs(WoW.auraSounds) do if x.info.spellID == id then return true end end
    return false
end

check(P.IsLive("fixate") and P.IsLive("buffs"), "both pearls on")
eq(WoW.auraSoundBlocked, 0, "a login under a restriction: AddAuraSound never called (no ADDON_ACTION_BLOCKED)")
eq(count(), 0, "  no sound registered yet")
eq(F.state.soundStatus[12021], "held", "  the fixate sound reads held")
check(F.state.pendingSounds, "  and is pending")
check(GP.failures["pearl fixate sound"] == nil and GP.failures["pearl buffs sound"] == nil,
    "  nothing recorded as refused")

newChat()
SlashCmdList.GLASSPEARLS("fixate")
local chat = table.concat(newChat(), "\n")
check(chat:find("sound held (Map)", 1, true), "/gpearls fixate: held, and by which restriction")
SlashCmdList.GLASSPEARLS("buffs")
chat = table.concat(newChat(), "\n")
check(chat:find("sound held (Map)", 1, true), "/gpearls buffs: held, by which restriction")

-- Another restriction activating: inside its event the state reads Activating, still held.
WoW.setRestriction(1, 2)
eq(WoW.auraSoundBlocked, 0, "another restriction activating: still nothing called")
eq(count(), 0, "  nothing registered")
WoW.setRestriction(1, 0)
eq(count(), 0, "Encounter lifted, Map still on: still held")
check(F.state.pendingSounds, "  still pending")

-- A Buffs setting changed while held: the new one is held too, the removed one off.
P.SetSetting("buffs", "clearcastingSound", true)
P.SetSetting("buffs", "innervateSound", false)
eq(WoW.auraSoundBlocked, 0, "a setting changed while restricted: nothing called")

-- The restriction lifts in combat: held for combat now, registered at its end.
WoW.combat = true
WoW.fire("PLAYER_REGEN_DISABLED")
WoW.setRestriction(4, 0)
eq(count(), 0, "lifted in combat: still held")
eq(F.state.soundStatus[12021], "held", "  held")
newChat()
SlashCmdList.GLASSPEARLS("fixate")
chat = table.concat(newChat(), "\n")
check(chat:find("sound held (combat)", 1, true), "  now by combat")
SlashCmdList.GLASSPEARLS("buffs")
chat = table.concat(newChat(), "\n")
check(chat:find("sound held (combat)", 1, true) and not chat:find("held (Map)", 1, true),
    "  the buffs' too, nothing stale")
WoW.combat = false
WoW.fire("PLAYER_REGEN_ENABLED")
for _, id in ipairs(F.SPELLS) do check(soundsFor(id), "after combat: the fixate sound for " .. id) end
for _, id in ipairs({ 10060, 1022, 5599, 10278, 442948, 6940, 20729, 1044, 12536, 16246, 16870, 457342, 467735 }) do
    check(soundsFor(id), "  the buff sound for " .. id)
end
check(not soundsFor(29166) and not soundsFor(456195), "  Innervate's, switched off while held, stays off")
eq(WoW.auraSoundBlocked, 0, "  and never one blocked call")
eq(F.state.soundStatus[12021], "registered", "  status registered")
check(not F.state.pendingSounds, "  nothing pending")
P.ResetSettings("buffs")

-- Lifted out of combat: registered inside the event itself.
P.Set("fixate", false)
P.Set("buffs", false)
WoW.setRestriction(4, 2)
P.Set("fixate", true)
P.Set("buffs", true)
eq(F.state.soundStatus[12021], "held", "switched on under a restriction: held")
check(not soundsFor(10060), "  the buffs' held too")
WoW.setRestriction(4, 0)
for _, id in ipairs(F.SPELLS) do check(soundsFor(id), "lifted out of combat: registered at once, " .. id) end
for _, id in ipairs(BUFF_IDS) do check(soundsFor(id), "  the buff sound for " .. id) end
eq(WoW.auraSoundBlocked, 0, "  never a blocked call")

-- Switched off while held: nothing pending, nothing registered later.
P.Set("fixate", false)
WoW.setRestriction(4, 2)
P.Set("fixate", true)
P.Set("fixate", false)
check(not F.state.pendingSounds, "switched off while held: nothing pending")
WoW.setRestriction(4, 0)
for _, id in ipairs(F.SPELLS) do check(not soundsFor(id), "  and nothing registered when it lifts, " .. id) end
for _, id in ipairs(BUFF_IDS) do check(soundsFor(id), "  the buffs' untouched, " .. id) end

done("test_aura_restrictions")
