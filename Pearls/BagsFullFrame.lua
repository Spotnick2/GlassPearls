-- Pearls/BagsFullFrame.lua: the bags-full helper's window and its
-- Configuration Panel (#6). The logic is Pearls/BagsFull.lua; this file only
-- draws what BF.Decide returns and forwards clicks.
--
-- The window: beside Blizzard's loot window when it's shown (anchored to it,
-- never touching it), else where the player last dragged it (per character),
-- else above the centre. "Bags full!", a line saying what's going on, the
-- Destroy card (the item, its value, < n/N > through the candidates, an X to
-- never suggest it), the You get card (click: the next row that doesn't fit),
-- under the cards the white alternative's row when there is one (#101: click
-- to pick it, or to go back), a net line, and one button. Blizzard's art in
-- both looks: the alert icon (UI-Dialog-Icon-AlertNew), the pass icon for the
-- X (UI-GroupLoot-Pass-Up), the next-page arrow (UI-SpellbookIcon-NextPage-Up).
--
-- Layout from the top (#101): cards 56-142, the row 146-166 when shown, the
-- net line 6 px under the row or the cards, the button 8 px under that, a
-- 12 px margin. The height is set, never added to, on every show.
--
-- Esc closes it (#155, UISpecialFrames), the same as the X: a hide that isn't
-- ours (Frame.Hide) and leaves it not shown dismisses this loot or make-room
-- session. A hidden parent (Alt-Z) leaves it shown, so it dismisses nothing.
-- Blizzard's CloseAllWindows hides it too (Esc's route, and also death, a
-- loading screen, loss of control, a top-level panel shown): that counts as
-- closed for this session as well; the next loot window or error brings it back.

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local Frame = {}
GP.BagsFullFrame = Frame

Frame.NAME = "GlassPearlsBagsFullFrame"
local W, CARD_W, CARD_H = 380, 170, 86
local CARD_TOP, ROW_TOP, ROW_H, NET_H, BUTTON_H, MARGIN = 56, 146, 20, 14, 22, 12
-- Where the net line and the button start, and the height, without and with the row.
local LAYOUT = {
    [false] = { net = CARD_TOP + CARD_H + 6 },
    [true] = { net = ROW_TOP + ROW_H + 6 },
}
for _, l in pairs(LAYOUT) do
    l.button = l.net + NET_H + 8
    l.height = l.button + BUTTON_H + MARGIN
end
Frame.LAYOUT = LAYOUT
local ALERT = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
local PASS = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local ARROW = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local f   -- built on first show
local hiding = false   -- inside Frame.Hide: our own hide, not the player's

local function BF() return GP.BagsFull end
local function money(v) return C_CurrencyInfo.GetCoinTextureString(v) end

local function qualityColor(q)
    local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q or 1)
    if ok and type(r) == "number" then return r, g, b end
    return 1, 1, 1
end

local function shortName(link, name)
    if type(name) == "string" and name ~= "" then return name end
    return type(link) == "string" and link:match("%[(.-)%]") or "?"
end

-- A card: a caption, an icon with a quality edge, the name, a value line, and
-- a message that replaces the item when there's none to show.
local function card(parent, caption)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(CARD_W, CARD_H)
    GP.Theme.Control(c)
    c.caption = GP.UI.Label(c, caption, "GameFontHighlightSmall")
    c.caption:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -7)
    c.edge = c:CreateTexture(nil, "BORDER")
    c.edge:SetSize(38, 38)
    c.edge:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -26)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT", c.edge, "TOPLEFT", 1, -1)
    c.icon:SetPoint("BOTTOMRIGHT", c.edge, "BOTTOMRIGHT", -1, 1)
    c.count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    c.count:SetPoint("BOTTOMRIGHT", c.edge, "BOTTOMRIGHT", -2, 2)
    c.name = GP.UI.Label(c, "", "GameFontHighlightSmall")
    c.name:SetPoint("TOPLEFT", c.edge, "TOPRIGHT", 7, -1)
    c.name:SetWidth(CARD_W - 64)
    c.name:SetWordWrap(true)
    c.value = GP.UI.Label(c, "", "GameFontHighlightSmall")
    c.value:SetPoint("BOTTOMLEFT", c.edge, "BOTTOMRIGHT", 7, 1)
    c.msg = GP.UI.Label(c, "", "GameFontHighlightSmall")
    c.msg:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -26)
    c.msg:SetWidth(CARD_W - 16)
    c.msg:SetWordWrap(true)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return c
end

local function showItem(c, e)
    for _, w in ipairs({ c.edge, c.icon, c.count, c.name, c.value }) do w:Show() end
    c.msg:Hide()
    local r, g, b = qualityColor(e.quality)
    c.edge:SetColorTexture(r * 0.8, g * 0.8, b * 0.8, 1)
    c.icon:SetTexture(e.icon or QUESTION)
    local n = e.count or e.qty or 1
    c.count:SetText(n > 1 and tostring(n) or "")
    c.name:SetText(shortName(e.link, e.name))
    c.name:SetTextColor(r, g, b)
    c.value:SetText(e.value and money(e.value) or "|cff9d9d9d…|r")
end

local function showMessage(c, text)
    for _, w in ipairs({ c.edge, c.icon, c.count, c.name, c.value }) do w:Hide() end
    c.msg:SetText(text)
    c.msg:Show()
end

-- Which side of the loot window has room for us (#129): with "loot window at
-- cursor" Blizzard puts it where the player clicked (LootFrame.lua:254), and
-- near the right edge the clamp would push us back over its rows. Screen
-- units (each frame's coordinates times its own effective scale). The right
-- when it fits, else the left when it fits, else the side with more room
-- (ties: right); any read that throws, is secret or isn't a number: right.
local GAP = 6
local function lootSide()
    local ok, side = pcall(function()
        local v = {
            LootFrame:GetLeft(), LootFrame:GetRight(), LootFrame:GetEffectiveScale(),
            UIParent:GetLeft(), UIParent:GetRight(), UIParent:GetEffectiveScale(), f:GetEffectiveScale(),
        }
        for i = 1, 7 do
            if API.IsSecret(v[i]) or type(v[i]) ~= "number" then return "right" end
        end
        local lootLeft, lootRight, parentLeft, parentRight = v[1] * v[3], v[2] * v[3], v[4] * v[6], v[5] * v[6]
        local need = (W + GAP) * v[7]
        local right, left = parentRight - lootRight, lootLeft - parentLeft
        if right >= need then return "right" end
        if left >= need then return "left" end
        return left > right and "left" or "right"
    end)
    return ok and side or "right"
end
Frame.LootSide = lootSide

local function place()
    f:ClearAllPoints()
    local db = GP.charDB and GP.charDB.bagsfull
    if LootFrame and LootFrame:IsShown() and not (db and db.moved) then
        if lootSide() == "left" then
            f:SetPoint("TOPRIGHT", LootFrame, "TOPLEFT", -GAP, 0)
        else
            f:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", GAP, 0)
        end
    elseif db and type(db.x) == "number" and type(db.y) == "number" then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x, db.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
end

local function build()
    f = CreateFrame("Frame", Frame.NAME, UIParent)
    f:SetSize(W, LAYOUT[false].height)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Remember where the player put it (per character), as a TOPLEFT offset.
        local left, top = self:GetLeft(), self:GetTop()
        if GP.charDB and type(left) == "number" and type(top) == "number" then
            GP.charDB.bagsfull = { moved = true, x = left, y = top }
        end
    end)
    f:Hide()
    f:SetScript("OnHide", function(self)
        if not hiding and not self:IsShown() then BF().Dismiss() end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, Frame.NAME) end
    GP.Theme.Window(f, { header = 44 })

    f.alert = f:CreateTexture(nil, "ARTWORK")
    f.alert:SetSize(34, 34)
    f.alert:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
    f.alert:SetTexture(ALERT)
    f.title = GP.UI.Header(f, "Bags full!")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 54, -14)
    f.sub = GP.UI.Label(f, "", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetWidth(W - 100)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    f.close:SetScript("OnClick", function() BF().Dismiss() end)

    -- Left: what goes.
    f.out = card(f, "Destroy:")
    f.out:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -56)
    f.out:SetScript("OnEnter", function(self)
        local c = self.entry
        if not c then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetBagItem, GameTooltip, c.bag, c.slot) then pcall(GameTooltip.SetHyperlink, GameTooltip, c.link) end
        GameTooltip:Show()
    end)
    f.prev = GP.UI.Button(f.out, "<", 22, function() BF().NextCandidate(-1) end)
    f.next = GP.UI.Button(f.out, ">", 22, function() BF().NextCandidate(1) end)
    f.next:SetPoint("TOPRIGHT", f.out, "TOPRIGHT", -5, -4)
    f.counter = GP.UI.Label(f.out, "", "GameFontDisableSmall")
    f.counter:SetPoint("RIGHT", f.next, "LEFT", -3, 0)
    f.prev:SetPoint("RIGHT", f.counter, "LEFT", -3, 0)
    f.never = CreateFrame("Button", nil, f.out)
    f.never:SetSize(18, 18)
    f.never:SetPoint("BOTTOMRIGHT", f.out, "BOTTOMRIGHT", -6, 6)
    f.never:SetNormalTexture(PASS)
    f.never:SetHighlightTexture(PASS)
    f.never:GetHighlightTexture():SetBlendMode("ADD")
    f.never:SetScript("OnClick", function() BF().Never(f.out.entry) end)
    GP.UI.Tooltip(f.never, "Never suggest this item",
        "It won't be suggested again, on any of your characters. Undo it in the helper's options (the gear).")

    f.arrow = f:CreateTexture(nil, "ARTWORK")
    f.arrow:SetSize(24, 24)
    f.arrow:SetPoint("CENTER", f, "TOP", 0, -56 - CARD_H / 2)
    f.arrow:SetTexture(ARROW)

    -- Right: what comes.
    f.inc = card(f, "You get:")
    f.inc:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -56)
    f.inc.caption:SetTextColor(1, 0.82, 0)
    f.inc:SetScript("OnClick", function() BF().NextLoot() end)
    f.inc:SetScript("OnEnter", function(self)
        local r = self.entry
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetLootItem, GameTooltip, r.slot) then pcall(GameTooltip.SetHyperlink, GameTooltip, r.link) end
        if self.more then GameTooltip:AddLine(self.more, 0.6, 0.8, 1) end
        GameTooltip:Show()
    end)

    -- Under the cards: the white alternative, or the way back to the usual one (#101).
    f.alt = CreateFrame("Button", nil, f)
    f.alt:SetSize(W - 20, ROW_H)
    f.alt:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -ROW_TOP)
    GP.Theme.Control(f.alt)
    f.alt.caption = GP.UI.Label(f.alt, "", "GameFontHighlightSmall")
    f.alt.caption:SetPoint("LEFT", f.alt, "LEFT", 6, 0)
    f.alt.icon = f.alt:CreateTexture(nil, "ARTWORK")
    f.alt.icon:SetSize(16, 16)
    f.alt.icon:SetPoint("LEFT", f.alt.caption, "RIGHT", 5, 0)
    f.alt.value = GP.UI.Label(f.alt, "", "GameFontHighlightSmall")
    f.alt.value:SetPoint("RIGHT", f.alt, "RIGHT", -6, 0)
    f.alt.name = GP.UI.Label(f.alt, "", "GameFontHighlightSmall")
    f.alt.name:SetPoint("LEFT", f.alt.icon, "RIGHT", 4, 0)
    f.alt.name:SetPoint("RIGHT", f.alt.value, "LEFT", -6, 0)
    f.alt.name:SetWordWrap(false)
    f.alt:SetScript("OnClick", function() BF().ToggleAlternative() end)
    f.alt:SetScript("OnEnter", function(self)
        local c = self.entry
        if not c then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetBagItem, GameTooltip, c.bag, c.slot) then pcall(GameTooltip.SetHyperlink, GameTooltip, c.link) end
        GameTooltip:AddLine(self.tip, 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    f.alt:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.alt:Hide()

    f.net = GP.UI.Label(f, "", "GameFontHighlightSmall")
    f.button = GP.UI.Button(f, "Destroy & loot", 170, function()
        -- The destroy runs inside this click, a hardware event (BagsFull.lua).
        BF().Destroy()
    end)
    f.anyway = GP.UI.Button(f, "Choose anyway", 170, function() BF().ChooseAnyway() end)
    f.anyway:Hide()
end

-- The net line, the buttons and the height, with or without the row.
local function layout(row)
    local l = LAYOUT[row == true]
    f.net:ClearAllPoints()
    f.net:SetPoint("TOP", f, "TOP", 0, -l.net)
    for _, b in ipairs({ f.button, f.anyway }) do
        b:ClearAllPoints()
        b:SetPoint("TOP", f, "TOP", 0, -l.button)
    end
    f:SetHeight(l.height)
end

local function showRow(view)
    local alt, entry = view.alternative, nil
    if view.usingAlt then
        entry = view.back
        f.alt.caption:SetText("Back to:")
        f.alt.tip = "Click to go back to the usual suggestion."
    else
        entry = alt
        f.alt.caption:SetText("|cffffd27fCheaper (white):|r")
        f.alt.tip = "Click to destroy this instead (food and items with a use included)."
    end
    f.alt.entry = entry
    f.alt.icon:SetTexture(entry.icon or QUESTION)
    local n = entry.count or 1
    f.alt.name:SetText((n > 1 and (n .. "x ") or "") .. shortName(entry.link, entry.name))
    f.alt.name:SetTextColor(qualityColor(entry.quality))
    f.alt.value:SetText(money(entry.value))
end

function Frame.Show(view)
    if not f then build() end
    local bf = BF()
    local c, t = view.candidate, view.target
    -- The line under the title.
    if view.byHand then
        f.sub:SetText("Drag the item out of your bag to destroy it (Blizzard asks to confirm).")
    elseif view.mode == "room" then
        f.sub:SetText("Destroy a low-value item, then loot again.")
    elseif view.notWorth then
        f.sub:SetText("This loot isn't worth more than anything in your bags.")
    else
        f.sub:SetText("Destroy a low-value item to loot.")
    end
    -- The Destroy card.
    f.out.entry = (not view.notWorth) and c or nil
    local browse = c ~= nil and not view.notWorth
    for _, w in ipairs({ f.counter, f.never }) do w:SetShown(browse) end
    -- The arrows browse the usual list: the alternative's row goes back instead.
    for _, w in ipairs({ f.prev, f.next }) do w:SetShown(browse and not view.usingAlt) end
    if view.notWorth then
        showMessage(f.out, "|cffffd27fNot worth picking up.|r Everything in your bags is worth as much or more.")
    elseif c then
        showItem(f.out, c)
        f.counter:SetText(view.usingAlt and "white" or (bf.state.choice.index .. "/" .. #view.candidates))
        local many = #view.candidates > 1
        f.prev:SetEnabled(many)
        f.next:SetEnabled(many)
    else
        showMessage(f.out, "Nothing in your bags can be suggested: quest items, tools and kept items stay.")
    end
    -- The You get card.
    f.inc.entry = t
    if t then
        showItem(f.inc, t)
        local n = view.rows and #view.rows or 1
        f.inc.caption:SetText(n > 1 and ("You get (" .. view.targetIndex .. "/" .. n .. "):") or "You get:")
        f.inc.more = n > 1 and (n .. " items don't fit: click for the next one") or nil
    else
        showMessage(f.inc, "Loot it again after making room.")
        f.inc.caption:SetText("You get:")
        f.inc.more = nil
    end
    -- The net line, when both values are known.
    if c and t and t.value and not view.notWorth then
        f.net:SetText("You lose " .. money(c.value) .. ", you get " .. money(t.value) .. ".")
    else
        f.net:SetText("")
    end
    -- The alternative's row: with a usual list to go back to, and not while
    -- the loot isn't worth it (it's worth less than the alternative too).
    local row = view.alternative ~= nil and #view.candidates > 0 and not view.notWorth
        and (view.usingAlt and view.back or view.alternative) ~= nil
    if row then showRow(view) else f.alt.entry = nil end
    f.alt:SetShown(row)
    layout(row)
    -- The button.
    local armed = bf.ArmedFor(view)
    f.anyway:SetShown(view.notWorth and not view.byHand)
    f.button:SetShown(browse and not view.byHand)
    if armed then
        f.button:SetText("Click again to destroy")
    else
        f.button:SetText(view.mode == "room" and "Destroy" or "Destroy & loot")
    end
    place()
    f:Show()
end

function Frame.Hide()
    if not f then return end
    hiding = true
    f:Hide()
    hiding = false
end

function Frame.IsShown() return f ~= nil and f:IsShown() end

--------------------------------------------------------------------------------
-- The Configuration Panel: which items it may offer, and the never-suggest list.

local PAGE = 8

function Frame.Configure(panel, refreshers)
    local KEY, P, SS = "bagsfull", GP.Pearls, GP.SettingsSync
    local scope = GP.UI.Header(panel, "Which items it may offer")
    scope:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    local last, _, refreshScope = GP.UI.Radios(panel, scope, {
        { "grey", "Grey items only" },
        { "white", "Grey and white items (white needs a second click)" },
    }, function() return P.Setting(KEY, "scope") end, function(v) P.SetSetting(KEY, "scope", v) end)
    refreshers[#refreshers + 1] = refreshScope
    local greys, refreshGreys = GP.UI.Check(panel, "Greys first",
        function() return P.Setting(KEY, "greysFirst") end, function(on) P.SetSetting(KEY, "greysFirst", on) end,
        { tip = "With white items allowed: offer every grey item before any white one, whatever the values." })
    greys:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -4, -10)
    refreshers[#refreshers + 1] = refreshGreys
    local whiteAlt, refreshWhiteAlt = GP.UI.Check(panel, "Also offer the cheapest white item",
        function() return P.Setting(KEY, "whiteAlt") end, function(on) P.SetSetting(KEY, "whiteAlt", on) end,
        { tip = "When a white stack is cheaper than the suggestion, show it under it so you can pick it instead: "
            .. "food and items with a use included, never quest items, tools, set items, companions or mounts, "
            .. "nor anything never suggested. It needs a second click." })
    whiteAlt:SetPoint("TOPLEFT", greys, "BOTTOMLEFT", 0, -4)
    refreshers[#refreshers + 1] = refreshWhiteAlt
    panel.whiteAlt = whiteAlt

    local listHead = GP.UI.Header(panel, "Never suggested")
    listHead:SetPoint("TOPLEFT", whiteAlt, "BOTTOMLEFT", 4, -18)
    local count = GP.UI.Label(panel, "", "GameFontDisableSmall")
    count:SetPoint("LEFT", listHead, "RIGHT", 10, 0)
    local rows, page = {}, 1
    local function refreshList()
        local ids = SS.SetMembers(GP.BagsFull.KEEP)
        local pages = math.max(1, math.ceil(#ids / PAGE))
        if page > pages then page = pages end
        count:SetText(#ids == 0 and "the X in the helper adds an item here" or (#ids .. " item(s)"))
        for i = 1, PAGE do
            local row = rows[i]
            local id = ids[(page - 1) * PAGE + i]
            row.id = id
            if id then
                local name = C_Item.GetItemNameByID(id)
                if not name then pcall(C_Item.RequestLoadItemDataByID, id) end
                row.label:SetText(name or ("item " .. id))
                row.label:Show()
                row.remove:Show()
            else
                row.label:Hide()
                row.remove:Hide()
            end
        end
        panel.pageText:SetText(pages > 1 and (page .. "/" .. pages) or "")
        panel.prevPage:SetShown(pages > 1)
        panel.nextPage:SetShown(pages > 1)
        panel.clear:SetEnabled(#ids > 0)
    end
    for i = 1, PAGE do
        local row = {}
        row.remove = GP.UI.Button(panel, "Remove", 70, function()
            if row.id then SS.SetRemove(GP.BagsFull.KEEP, row.id) end
            refreshList()
        end)
        row.remove:SetPoint("TOPLEFT", listHead, "BOTTOMLEFT", 0, -6 - (i - 1) * 24)
        row.label = GP.UI.Label(panel, "")
        row.label:SetPoint("LEFT", row.remove, "RIGHT", 8, 0)
        rows[i] = row
    end
    panel.rows = rows
    panel.prevPage = GP.UI.Button(panel, "<", 24, function() page = math.max(1, page - 1); refreshList() end)
    panel.prevPage:SetPoint("TOPLEFT", rows[PAGE].remove, "BOTTOMLEFT", 0, -8)
    panel.pageText = GP.UI.Label(panel, "", "GameFontHighlightSmall")
    panel.pageText:SetPoint("LEFT", panel.prevPage, "RIGHT", 6, 0)
    panel.nextPage = GP.UI.Button(panel, ">", 24, function() page = page + 1; refreshList() end)
    panel.nextPage:SetPoint("LEFT", panel.pageText, "RIGHT", 6, 0)
    panel.clear = GP.UI.Button(panel, "Clear all", 90, function()
        SS.SetClear(GP.BagsFull.KEEP)
        refreshList()
    end)
    panel.clear:SetPoint("LEFT", panel.nextPage, "RIGHT", 16, 0)
    refreshers[#refreshers + 1] = refreshList
    panel.refreshList = refreshList
end

Frame._test = { frame = function() return f end, reset = function() Frame.Hide() end }
