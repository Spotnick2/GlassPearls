-- Mute noisy sounds (#200): off by default. While a mailbox, a merchant or the
-- auction house is open (or always), the files of the groups switched on are
-- muted, and unmuted once none is open, at a loading screen, a group or the
-- pearl switched off. `held` (saved) records what was muted; a record goes only
-- after a successful unmute, and a throw is retried at the next pass. A window
-- already open when switched on is adopted.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon()
local M, P = GP.Mute, GP.Pearls
local WOLVES = { 564211, 564217, 564224, 564222 }
local ALL = { 564211, 564217, 564224, 564222, 569793, 569802, 569812, 569815, 567944, 568424 }
local T = Enum.PlayerInteractionType

local function muted(id) return WoW.muted[id] == true end
local function allMuted()
    for _, id in ipairs(ALL) do if not muted(id) then return false end end
    return true
end
local function noneMuted() return next(WoW.muted) == nil end
local function held() return GlassPearlsDB.mute and GlassPearlsDB.mute.held or {} end
local function heldAll()
    for _, id in ipairs(ALL) do if not held()[id] then return false end end
    return true
end
local function count(verb)
    local n = 0
    for _, c in ipairs(WoW.muteCalls) do if c:find("^" .. verb .. " ") then n = n + 1 end end
    return n
end

check(not P.IsOn("mute"), "off by default")
eq(P.Setting("mute", "wolves"), true, "wolves: on by default")
eq(P.Setting("mute", "alchemy"), true, "alchemy: on by default")
eq(P.Setting("mute", "crafting"), true, "crafting: on by default")
eq(P.Setting("mute", "when"), "windows", "when: windows by default")
local files = {}
for _, g in ipairs(M.GROUPS) do for _, id in ipairs(g.files) do files[#files + 1] = id end end
eq(table.concat(files, ","), table.concat(ALL, ","), "the groups hold exactly the measured files")

-- Off: nothing at all.
WoW.fire("MAIL_SHOW")
WoW.fire("MAIL_CLOSED")
eq(#WoW.muteCalls, 0, "off: a mailbox calls nothing")

-- Each window kind mutes while open.
P.Set("mute", true)
check(noneMuted(), "on, no window open: nothing muted")
for _, k in ipairs({ { "MAIL_SHOW", "MAIL_CLOSED" }, { "MERCHANT_SHOW", "MERCHANT_CLOSED" },
                     { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" } }) do
    WoW.fire(k[1])
    check(allMuted(), k[1] .. ": every group's files muted")
    check(heldAll(), "  and recorded as held")
    WoW.fire(k[2])
    check(noneMuted(), k[2] .. ": unmuted")
    check(next(held()) == nil, "  and no longer held")
end

-- Two open, one closed: still muted; each file muted once, not per window.
WoW.muteCalls = {}
WoW.fire("MAIL_SHOW")
WoW.fire("AUCTION_HOUSE_SHOW")
eq(count("mute"), #ALL, "two windows: each file muted once")
WoW.fire("MAIL_CLOSED")
check(allMuted(), "the auction house still open: still muted")
eq(count("unmute"), 0, "  nothing unmuted")
WoW.fire("AUCTION_HOUSE_CLOSED")
WoW.fire("AUCTION_HOUSE_CLOSED")
check(noneMuted(), "the last close unmutes")
eq(count("unmute"), #ALL, "  each file once, a repeated close harmless")

-- A loading screen closes them all.
WoW.fire("MERCHANT_SHOW")
WoW.fire("PLAYER_LEAVING_WORLD")
check(noneMuted(), "a loading screen unmutes")
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
check(noneMuted(), "  and nothing comes back after it")

-- A group switched off mid-window: only its files.
WoW.fire("MAIL_SHOW")
P.SetSetting("mute", "wolves", false)
check(not muted(WOLVES[1]) and not muted(WOLVES[2]) and not muted(WOLVES[3]) and not muted(WOLVES[4]), "wolves off at the mailbox: the wolves unmuted")
check(muted(569815) and muted(569793), "  the other groups still muted")
check(not held()[WOLVES[1]], "  no longer held")
P.SetSetting("mute", "wolves", true)
check(allMuted(), "wolves on again: muted")

-- Switched off with a window open.
P.Set("mute", false)
check(noneMuted(), "switched off at the mailbox: unmuted")
WoW.fire("MAIL_CLOSED")

-- Always.
P.SetSetting("mute", "when", "always")
check(noneMuted(), "always, but off: nothing")
P.Set("mute", true)
check(allMuted(), "always: muted with no window open")
WoW.fire("MAIL_SHOW")
WoW.fire("MAIL_CLOSED")
check(allMuted(), "  a window's close changes nothing")
P.SetSetting("mute", "when", "windows")
check(noneMuted(), "back to windows, none open: unmuted")
P.SetSetting("mute", "when", "always")
P.Set("mute", false)
check(noneMuted(), "always, switched off: unmuted")
P.SetSetting("mute", "when", "windows")

-- A window already open when switched on (by hand, or by sync).
WoW.interacting[T.MailInfo] = true
P.Set("mute", true)
check(allMuted(), "switched on at an open mailbox: muted")
WoW.interacting = {}
WoW.fire("MAIL_CLOSED")
check(noneMuted(), "  its close unmutes")
P.Set("mute", false)
WoW.interacting[T.Auctioneer] = true
P.Set("mute", true)
check(allMuted(), "switched on at an open auction house: muted")
WoW.interacting = {}
WoW.fire("AUCTION_HOUSE_CLOSED")
P.Set("mute", false)
WoW.interacting[T.Merchant] = true
P.Set("mute", true)
check(allMuted(), "switched on at an open merchant: muted")
WoW.interacting = {}
WoW.fire("MERCHANT_CLOSED")
P.Set("mute", false)
WoW.interacting[T.Banker] = true
P.Set("mute", true)
check(noneMuted(), "switched on at a banker: nothing")
P.Set("mute", false)
WoW.interacting = { [T.MailInfo] = true }
WoW.interactingThrows = true
P.Set("mute", true)
check(noneMuted(), "an interaction read that throws: closed")
WoW.interactingThrows, WoW.interacting = nil, {}

-- A throwing unmute keeps its record and is retried.
WoW.fire("MAIL_SHOW")
WoW.unmuteThrows[WOLVES[1]] = 1
WoW.fire("MAIL_CLOSED")
check(muted(WOLVES[1]) and held()[WOLVES[1]], "a throwing unmute: still held")
check(not muted(WOLVES[2]), "  the others unmuted")
check(GP.failures["mute unmute " .. WOLVES[1]] ~= nil, "  recorded")
GP.failures["mute unmute " .. WOLVES[1]] = nil
WoW.fire("MERCHANT_SHOW")
WoW.unmuteThrows[WOLVES[1]] = 1
WoW.fire("MERCHANT_CLOSED")
check(GP.failures["mute unmute " .. WOLVES[1]] == nil, "  recorded once a session")
WoW.fire("PLAYER_LEAVING_WORLD")
check(not muted(WOLVES[1]) and not held()[WOLVES[1]], "  the next pass unmutes it")

-- A throwing mute isn't held, and the next pass retries it.
WoW.muteThrows[569815] = 1
WoW.fire("MAIL_SHOW")
check(not muted(569815) and not held()[569815], "a throwing mute: not held")
check(muted(569793), "  the others muted")
check(GP.failures["mute mute 569815"] ~= nil, "  recorded")
WoW.fire("MERCHANT_SHOW")
check(muted(569815) and held()[569815], "  the next pass mutes it")
WoW.fire("MAIL_CLOSED")
WoW.fire("MERCHANT_CLOSED")
check(noneMuted(), "all closed: unmuted")

-- The report.
WoW.fire("MAIL_SHOW")
newChat()
SlashCmdList.GLASSPEARLS("mute")
check(chatHas("Mute noisy sounds: on; while a mailbox, merchant or auction house is open; groups: Wolves; Alchemy "
    .. "crafting; Crafting: First Aid, Tailoring, Cooking, stones%. Windows open: mail%. Muted by this pearl: 564211, "
    .. "564217, 564222, 564224, 567944, 568424, 569793, 569802, 569812, 569815%."), "/gpearls mute: what is muted")
WoW.fire("MAIL_CLOSED")
WoW.unmuteThrows[569815] = 1
WoW.fire("MERCHANT_SHOW")
WoW.fire("MERCHANT_CLOSED")
newChat()
SlashCmdList.GLASSPEARLS("mute")
check(chatHas("Muted by this pearl: 569815%.") and not chatHas("Still to put right"),
    "  a file still muted after a failed unmute: listed as muted")
WoW.fire("PLAYER_LEAVING_WORLD")

-- The interaction manager: its HIDE closes a kind whose own close event never came.
WoW.fire("MAIL_SHOW")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", T.MailInfo)
check(noneMuted(), "the mailbox's interaction hidden, no MAIL_CLOSED: unmuted")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", T.Auctioneer)
check(allMuted(), "an auctioneer's interaction shown: muted")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", T.Banker)
check(allMuted(), "  a banker's hidden: nothing changes")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", WoW.Secret("type"))
check(allMuted(), "  a secret type: nothing changes")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", T.Auctioneer)
check(noneMuted(), "the auctioneer's hidden: unmuted")
WoW.fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", T.Merchant)
check(allMuted(), "a merchant's interaction shown: muted")
WoW.fire("MERCHANT_CLOSED")
check(noneMuted(), "  closed by its own event: unmuted")

-- Switched off with an unmute that throws: a loading screen retries it, while off.
WoW.fire("MAIL_SHOW")
WoW.unmuteThrows[WOLVES[3]] = 1
P.Set("mute", false)
check(muted(WOLVES[3]) and held()[WOLVES[3]], "switched off, an unmute throws: still held")
WoW.fire("MAIL_CLOSED")
WoW.fire("PLAYER_LEAVING_WORLD")
check(noneMuted() and next(held()) == nil, "  the next loading screen unmutes it, the pearl off")
newChat()
SlashCmdList.GLASSPEARLS("mute")
check(chatHas("Muted by this pearl: nothing%."), "  /gpearls mute: nothing muted")

done("test_mute")
