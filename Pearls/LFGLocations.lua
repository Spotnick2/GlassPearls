-- Pearls/LFGLocations.lua: group finder locations (#165). Hovering a listing in
-- the group finder shows, under Blizzard's tooltip, where its people are.
--
-- Forever's group finder is Blizzard_GroupFinder_VanillaStyle (load on demand).
-- A listing's row calls the global LFGBrowseSearchEntryTooltip_UpdateAndShow
-- (Blizzard_LFGVanilla_Browse.lua:534-546, 578-875), then anchors its tooltip.
-- That tooltip is Blizzard's own frame, sized in script: nothing is written on
-- it (no field, size, point or child). The zone is LfgSearchResultPlayerInfo's
-- optional areaName, which Blizzard's UI never shows.
--
-- Our box is a UIParent child anchored to the tooltip, below it, or above it
-- when below doesn't fit, beside it when neither does, and invisible when
-- nothing clear is left (never over the tooltip). It shows only while the pearl is on and both the
-- tooltip and the browse page (LFGBrowseFrame) read plainly visible: the
-- tooltip is a UIParent child, so a tab switch or the finder closing may leave
-- it shown. Hidden at once by either frame's OnHide and by Disable, and by its
-- own OnUpdate (only while shown) when that stops being true; only a fresh
-- UpdateAndShow shows it again.
--
-- The people are Blizzard's tooltip's, in its order: the leader at any size,
-- then, only up to 10 members, each member whose isLeader is plainly false.
-- The getters are SecretInChatMessagingLockdown and MayReturnNothing: every
-- return and field is read plain or not at all. Unmeasured until checked in
-- game: which areaName fields the client fills.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local LL = {}
GP.LFGLocations = LL

LL.KEY = "lfglocation"
LL.MAX_MEMBERS = 10          -- Blizzard's tooltip lists members only up to 10 (:646)
LL.PAD, LL.ROW, LL.GAP, LL.COLUMN = 10, 14, 2, 10
LL.GREY = { 0.6, 0.6, 0.6 }

local state = { hooked = false }
LL.state = state
local events = CreateFrame("Frame")
local box

local function plain(v, kind)
    if API.IsSecret(v) or type(v) ~= kind then return nil end
    return v
end

-- One call in a pcall; nil when it throws or its first return isn't plain.
local function ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or API.IsSecret(v) then return nil end
    return v
end

local function text(v)
    v = plain(v, "string")
    if not v or not v:find("%S") then return nil end
    return (v:gsub("|", "||"))
end

local function classColor(classFile)
    classFile = plain(classFile, "string")
    local lists = rawget(_G, "C_ClassColor")
    local c = classFile and lists and ask(lists.GetClassColor, classFile)
    if type(c) ~= "table" then return nil end
    local r, g, b = plain(c.r, "number"), plain(c.g, "number"), plain(c.b, "number")
    if r and g and b then return { r, g, b } end
end

-- One person: { name, area (nil: unknown), color } or nil.
local function person(info)
    if type(info) ~= "table" then return nil end
    local name = text(info.name)
    if not name then return nil end
    return { name = name, area = text(info.areaName), color = classColor(info.classFilename) }
end

-- The listing's people, as Blizzard's tooltip lists them, or nil when none has
-- a known area (or the listing can't be read).
function LL.People(resultID)
    resultID = plain(resultID, "number")
    local api = rawget(_G, "C_LFGList")
    if not resultID or type(api) ~= "table" then return nil end
    local info = ask(api.GetSearchResultInfo, resultID)
    if type(info) ~= "table" then return nil end
    local list, known = {}, false
    local leader = person(ask(api.GetSearchResultLeaderInfo, resultID))
    if leader then list[1] = leader end
    local n = plain(info.numMembers, "number")
    if n and n % 1 == 0 and n >= 1 and n <= LL.MAX_MEMBERS then
        for i = 1, n do
            local m = ask(api.GetSearchResultPlayerInfo, resultID, i)
            if type(m) == "table" and plain(m.isLeader, "boolean") == false then   -- a secret is never compared
                list[#list + 1] = person(m)
            end
        end
    end
    for _, p in ipairs(list) do if p.area then known = true end end
    if not known then return nil end
    return list
end

--------------------------------------------------------------------------------
-- The box

local function tooltip() return rawget(_G, "LFGBrowseSearchEntryTooltip") end
local function browse() return rawget(_G, "LFGBrowseFrame") end

local function visible(f)
    if type(f) ~= "table" or not f.IsVisible then return false end
    local v = ask(f.IsVisible, f)
    return v == true
end

-- A frame's edge in screen pixels, or nil.
local function edge(f, method)
    local e = ask(f[method], f)
    local s = ask(f.GetEffectiveScale, f)
    e, s = plain(e, "number"), plain(s, "number")
    if e and s then return e * s end
end

-- Where the box goes without covering the tooltip: "below", else "above", else
-- beside it ("right", else "left"), else "none" (kept shown but invisible, so
-- its update can place it once the tooltip moves; clamping would otherwise
-- push it over the tooltip). "below" when the vertical edges can't be read.
function LL.Side(tip)
    local h, w = edge(box, "GetHeight"), edge(box, "GetWidth")
    local bottom, top = edge(tip, "GetBottom"), edge(tip, "GetTop")
    local screenTop = edge(UIParent, "GetTop")
    local s = plain(ask(box.GetEffectiveScale, box), "number")
    if not (h and bottom and top and screenTop and s) then return "below" end
    local gap = LL.GAP * s
    if bottom - gap - h >= 0 then return "below" end
    if top + gap + h <= screenTop then return "above" end
    local left, right, screenRight = edge(tip, "GetLeft"), edge(tip, "GetRight"), edge(UIParent, "GetRight")
    if not (w and left and right and screenRight) then return "none" end
    if right + gap + w <= screenRight then return "right" end
    if left - gap - w >= 0 then return "left" end
    return "none"
end

local function place(tip, side)
    if state.side == side then return end
    state.side = side
    box:ClearAllPoints()
    if side == "above" then
        box:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 0, LL.GAP)
    elseif side == "right" then
        box:SetPoint("TOPLEFT", tip, "TOPRIGHT", LL.GAP, 0)
    elseif side == "left" then
        box:SetPoint("TOPRIGHT", tip, "TOPLEFT", -LL.GAP, 0)
    else                                               -- below, and none's anchor
        box:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, -LL.GAP)
    end
    box:SetAlpha(side == "none" and 0 or 1)
end

local function hide()
    if box then box:Hide() end
    state.side = nil
end

local function onUpdate()
    local tip = tooltip()
    if not (LL.enabled and visible(tip) and visible(browse())) then return hide() end
    place(tip, LL.Side(tip))
end

local function build()
    if box then return box end
    box = API.SafeFrame("Frame", UIParent, "TooltipBackdropTemplate", nil, "GlassPearlsLFGLocations")
    box:SetFrameStrata("TOOLTIP")
    box:SetClampedToScreen(true)
    box:EnableMouse(false)
    box:Hide()
    box.header = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    box.header:SetPoint("TOPLEFT", LL.PAD, -LL.PAD)
    box.header:SetText("Location")
    box.rows = {}
    box:SetScript("OnUpdate", onUpdate)
    return box
end

local function row(i)
    local r = box.rows[i]
    if r then return r end
    r = {
        name = box:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall"),
        area = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall"),
    }
    r.name:SetJustifyH("LEFT")
    r.area:SetJustifyH("LEFT")
    box.rows[i] = r
    return r
end

local function width(fs)
    return plain(ask(fs.GetStringWidth, fs), "number") or 0
end

-- Draw a listing's people under the tooltip, or hide the box.
function LL.Draw(resultID)
    local tip = tooltip()
    local people = LL.enabled and visible(tip) and visible(browse()) and LL.People(resultID)
    if not people then return hide() end
    build()
    local nameW, areaW = 0, 0
    for i, p in ipairs(people) do
        local r = row(i)
        r.name:SetText(p.name)
        local c = p.color or { 1, 1, 1 }
        r.name:SetTextColor(c[1], c[2], c[3])
        r.area:SetText(p.area or "Unknown")
        local a = p.area and { 1, 1, 1 } or LL.GREY
        r.area:SetTextColor(a[1], a[2], a[3])
        r.name:Show(); r.area:Show()
        nameW, areaW = math.max(nameW, width(r.name)), math.max(areaW, width(r.area))
    end
    for i = #people + 1, #box.rows do box.rows[i].name:Hide(); box.rows[i].area:Hide() end
    local y = -LL.PAD - LL.ROW - 2
    for i = 1, #people do
        local r = box.rows[i]
        r.name:ClearAllPoints(); r.area:ClearAllPoints()
        r.name:SetPoint("TOPLEFT", LL.PAD, y)
        r.area:SetPoint("TOPLEFT", LL.PAD + nameW + LL.COLUMN, y)
        y = y - LL.ROW
    end
    local w = math.max(LL.PAD + nameW + LL.COLUMN + areaW + LL.PAD, width(box.header) + 2 * LL.PAD,
        plain(ask(tip.GetWidth, tip), "number") or 0)
    box:SetSize(w, -y + LL.PAD)
    state.side = nil
    place(tip, LL.Side(tip))
    box:Show()
end

--------------------------------------------------------------------------------
-- Hooks: once, when the group finder's tooltip, its function and the browse
-- page exist.

local function tryHook()
    if state.hooked then return true end
    local tip, page = tooltip(), browse()
    if type(rawget(_G, "LFGBrowseSearchEntryTooltip_UpdateAndShow")) ~= "function" or type(tip) ~= "table"
        or type(page) ~= "table" then
        return false
    end
    state.hooked = true
    hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", function(_, resultID)
        local ok, err = pcall(LL.Draw, resultID)
        if not ok then API.Fail("pearl lfglocation", err); hide() end
    end)
    tip:HookScript("OnHide", hide)
    page:HookScript("OnHide", hide)
    return true
end

events:SetScript("OnEvent", function()
    if tryHook() then events:UnregisterAllEvents() end
end)

local function enable()
    LL.enabled = true
    if not tryHook() then API.RegisterEvents(events, { "ADDON_LOADED" }) end
end

local function disable()
    LL.enabled = false
    events:UnregisterAllEvents()
    hide()
end

GP.Pearls.Register({
    key = LL.KEY,
    name = "Group finder locations",
    desc = "Hovering a listing in the group finder shows where its people are, under the game's tooltip.",
    help = "When you hover a listing in the group finder, a small box under the game's tooltip names the zone "
        .. "of the player, or of each person in the group (up to 10, as the tooltip lists them), as the game "
        .. "reports it. Someone the game gives no zone for reads Unknown, and when it gives none at all the box "
        .. "doesn't show.",
    default = true,
    category = "Social",
    section = "Group",
    Enable = enable,
    Disable = disable,
})

LL._test = { box = function() return box end, events = events }
