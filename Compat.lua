-- Compat.lua: the one place this addon touches client APIs that moved, may be
-- absent, or behave differently on WoW: Forever. Everything else calls through
-- GlassPearls.API. Nothing is injected into _G.
--
-- A subset of GlassMail's Compat.lua (itself GlassChat's, same measured
-- rules); lift more from those, or from GlassRaidFrames', when a pearl needs
-- it rather than rewriting.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = {}
GP.API = API

function API.Print(msg)
    print("|cff7fd4ffGlassPearls|r " .. msg)
end

-- True for a Retail secret value. Such a value may be handed back to the
-- client (SetText) but never compared, concatenated, tostring'd,
-- pattern-matched or truth-tested in Lua.
function API.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end

-- InCombatLockdown() is still false inside the PLAYER_REGEN_DISABLED handler
-- (porting guide). A handler of the combat events passes them here first,
-- then asks InCombat(). Every handler does, since the order frames get an
-- event in isn't promised.
local combat = false
function API.NoteCombat(event)
    if event == "PLAYER_REGEN_DISABLED" then combat = true
    elseif event == "PLAYER_REGEN_ENABLED" then combat = false end
end
function API.InCombat() return combat or InCombatLockdown() end

-- The client's addon restrictions (#203). A function Blizzard's docs flag
-- HasRestrictions (C_UnitAuras.AddAuraSound) is blocked while one is enforced,
-- out of combat too: every aura sound registered at a reload inside a party
-- dungeon raised ADDON_ACTION_BLOCKED (71346). True while any type reads a
-- state other than Inactive (Activating included: it is enforced once its
-- ADDON_RESTRICTION_STATE_CHANGED dispatch ends), and the types' names, sorted.
-- A type that can't be read (a throw, a secret, not a number) doesn't count:
-- recorded once (`restriction <name>`), since one that never reads would
-- otherwise hold everywhere, all session, with no event to end it. No
-- C_RestrictedActions at all: never restricted. Which type blocks what is
-- unmeasured, so every readable type counts.
local RESTRICTION_NAMES = { [0] = "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map", "Chat" }
function API.Restricted()
    local get = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
    if not get then return false end
    local inactive = Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive or 0
    local held = {}
    local function check(name, value)
        local ok, s = pcall(get, value)
        if not ok then API.Fail("restriction " .. name, s)
        elseif API.IsSecret(s) then API.Fail("restriction " .. name, "secret")
        elseif type(s) ~= "number" then API.Fail("restriction " .. name, "not a number")
        elseif s ~= inactive then held[#held + 1] = name end
    end
    local types = Enum.AddOnRestrictionType
    if type(types) == "table" then
        for name, value in pairs(types) do check(tostring(name), value) end
    else
        for value = 0, #RESTRICTION_NAMES do check(RESTRICTION_NAMES[value], value) end
    end
    if #held == 0 then return false end
    table.sort(held)
    return true, table.concat(held, ", ")
end

function API.ClientBuild()
    local version, build = GetBuildInfo()
    return tostring(version) .. "." .. tostring(build)
end

-- RegisterEvent throws on an unknown name and returns false on a refusal.
-- Both count as failure, and every failure is reported: a silently missing
-- handler is the bug this exists to prevent.
GP.eventFailures = {}

local function report(name, why)
    table.insert(GP.eventFailures, name .. ": " .. why)
    API.Print("|cffff6060could not register|r " .. name .. " (" .. why .. ")")
end

function API.RegisterEvents(frame, events)
    for _, name in ipairs(events) do
        local ok, registered = pcall(frame.RegisterEvent, frame, name)
        if not ok then report(name, tostring(registered))
        elseif registered == false then report(name, "refused") end
    end
end

-- The one place failures are recorded (first error per key), read by
-- /gpearls failures and the tests.
GP.failures = GP.failures or {}
function API.Fail(key, err)
    if GP.failures[key] == nil then GP.failures[key] = tostring(err) end
end

-- A frame from a template, and whether the template really applied: a missing
-- template doesn't throw, it returns a bare frame, so `proof` names a field
-- the template makes (GlassMail's and GlassUnitFrames' API.SafeFrame). Read
-- raw: a parentKey field lives in the frame's own table, while a method name
-- (capitalised, like most parentKeys) would answer through the metatable.
function API.SafeFrame(ftype, parent, template, proof, name)
    local ok, f = pcall(CreateFrame, ftype, name, parent, template)
    if ok and f then return f, (proof == nil) or rawget(f, proof) ~= nil end
    return CreateFrame(ftype, name, parent), false
end

-- UIPanelScrollFrameTemplate shows its bar even with nothing to scroll
-- (GlassChat's API.AutoHideScrollBar, seen in GlassPanel #36): show it only
-- while the content is taller than the view, the range floored like the
-- template's own handler (SecureScrollTemplates.lua).
function API.AutoHideScrollBar(scroll)
    local bar = scroll.ScrollBar
    if not bar then return end
    local function sync(self, _, yrange)
        bar:SetShown(math.floor(yrange or self:GetVerticalScrollRange() or 0) > 0)
    end
    scroll:HookScript("OnScrollRangeChanged", sync)
    sync(scroll)
end

-- An addon's TOC Version, or nil (absent API, error, secret, not a string).
function API.AddOnVersion(addon)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, addon, "Version")
    if not ok or API.IsSecret(v) or type(v) ~= "string" then return nil end
    return v
end
