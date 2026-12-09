-- Core/Bags.lua: what's in the bags, what fits, and what could go (#6).
-- Reusable by any pearl; the bags-full helper is the first.
--
-- Room follows GlassMail's measured rules (GlassMail/Core/Loot.lua, its
-- FOREVER-PROBE sessions): a partial stack of the item is room; a specialty
-- bag of a matching family takes its items, even when the general bags are
-- full; bags 0-4 only. Fits answers true, false, or nil when it can't be told
-- (the item's facts aren't cached): nil never prompts anyone.
--
-- What may be offered to destroy is decided on full, known data only:
-- anything unknown (uncached item info, unread quest info, a secret value)
-- makes the stack ineligible, never "probably fine".

GlassPearls = GlassPearls or {}
local GP = GlassPearls
local API = GP.API
local Bags = {}
GP.Bags = Bags

Bags.FIRST, Bags.LAST = 0, 4   -- the backpack and the four bag slots
-- The carried reagent bag's container, read from the client's enum (bag IDs
-- moved once: the porting guide; 5 on 1.60.1), nil when it has none. Outside
-- FIRST..LAST on purpose: the room rules and the helpers read the five
-- general bags; the junk seller adds it (#157).
local bagIndex = Enum and Enum.BagIndex
Bags.REAGENT = bagIndex and type(bagIndex.ReagentBag) == "number" and bagIndex.ReagentBag or nil

-- Item classes never offered (ItemConstantsDocumentation.lua:269). Consumable
-- only when it isn't grey (a grey consumable is junk).
Bags.NEVER_CLASSES = { [1] = "a container", [5] = "a reagent", [6] = "ammunition", [9] = "a recipe",
                       [11] = "a quiver", [12] = "a quest item", [13] = "a key" }
Bags.CONSUMABLE = 0
Bags.WEAPON, Bags.FISHING_POLE = 2, 20   -- ItemWeaponSubclass.Fishingpole
-- With opts.uses (the bags-full helper's white food, #101, #194) a white
-- consumable or item with a use may be offered, but never these
-- (ItemMiscellaneousSubclass: CompanionPet 2, Mount 5).
Bags.MISC = 15
Bags.NEVER_USES = { [2] = "a companion", [5] = "a mount" }

local function plain(v)
    if API.IsSecret(v) then return nil end
    return v
end

-- The facts of one bag slot, or nil and why: "empty" only when the client
-- says the slot holds nothing (GetContainerItemInfo returns nil), else
-- "unreadable" (an error, a secret, a field missing). The difference matters:
-- only a confirmed empty slot proves a delete happened (Codex review of #9).
function Bags.Slot(bag, slot)
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok then return nil, "unreadable" end
    if info == nil then return nil, "empty" end
    if type(info) ~= "table" then return nil, "unreadable" end
    local id, count, link = plain(info.itemID), plain(info.stackCount), plain(info.hyperlink)
    if type(id) ~= "number" or type(count) ~= "number" or type(link) ~= "string" then return nil, "unreadable" end
    return {
        bag = bag, slot = slot, id = id, count = count, link = link,
        quality = plain(info.quality), locked = plain(info.isLocked) == true,
        lockKnown = type(plain(info.isLocked)) == "boolean",
        noValue = plain(info.hasNoValue) == true, icon = plain(info.iconFileID),
        name = plain(info.itemName),
    }
end

-- Free slots of a bag and its family (0 = general), both plain numbers, and
-- whether the family could be read (an unreadable one counts as 0 here).
local function freeSlots(bag)
    local ok, free, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if not ok then return 0, 0, false end
    free, family = plain(free), plain(family)
    return type(free) == "number" and free or 0, type(family) == "number" and family or 0, type(family) == "number"
end

local function numSlots(bag)
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and plain(n)
    return type(n) == "number" and n or 0
end

-- { general = free general slots, specialty = { { free, family }, ... },
--   stacks = { [itemID] = { count, ... } } } over the unlocked stacks.
-- `strict` (an automatic action relies on it): uncertain room is no room. A
-- bag whose family can't be read offers no free slots (else: general), a
-- stack whose lock can't be read no room (else: unlocked).
function Bags.Snapshot(strict)
    local snap = { general = 0, specialty = {}, stacks = {} }
    for bag = Bags.FIRST, Bags.LAST do
        local free, family, known = freeSlots(bag)
        if strict and not known then free = 0 end
        if family == 0 then snap.general = snap.general + free
        elseif free > 0 then snap.specialty[#snap.specialty + 1] = { free = free, family = family } end
        for slot = 1, numSlots(bag) do
            local s = Bags.Slot(bag, slot)
            -- A locked stack (on the cursor, mid-move) offers no room.
            if s and not s.locked and (s.lockKnown or not strict) then
                local list = snap.stacks[s.id] or {}
                list[#list + 1] = s.count
                snap.stacks[s.id] = list
            end
        end
    end
    return snap
end

-- Would `qty` of `itemID` fit? true, false, or nil when it can't be told.
function Bags.Fits(itemID, qty, snap)
    if type(itemID) ~= "number" then return nil end
    qty = qty or 1
    if qty <= 0 then return true end
    local okS, maxStack = pcall(C_Item.GetItemMaxStackSizeByID, itemID)
    maxStack = okS and plain(maxStack)
    if type(maxStack) ~= "number" or maxStack < 1 then return nil end
    local room = 0
    for _, count in ipairs(snap.stacks[itemID] or {}) do
        if count < maxStack then room = room + (maxStack - count) end
    end
    if room >= qty then return true end
    local slots = snap.general
    if #snap.specialty > 0 then
        local okF, family = pcall(C_Item.GetItemFamily, itemID)
        family = okF and plain(family)
        if type(family) ~= "number" then return nil end
        for _, b in ipairs(snap.specialty) do
            if family ~= 0 and bit.band(family, b.family) ~= 0 then slots = slots + b.free end
        end
    end
    return room + slots * maxStack >= qty
end

-- Like Fits, and when it fits, the room is reserved in `snap` (so the next
-- row sees what's left): this item's partial stacks first, then free slots,
-- a matching specialty bag first (GlassMail's measured rule, Core\Loot.lua:4),
-- then general. False or nil leaves `snap` as it was. Bookkeeping to avoid
-- predictable failures, not a model of the client's placement.
function Bags.Take(itemID, qty, snap)
    local fits = Bags.Fits(itemID, qty, snap)
    if fits ~= true then return fits end
    qty = qty or 1
    local maxStack = plain(C_Item.GetItemMaxStackSizeByID(itemID))
    local stacks = snap.stacks[itemID] or {}
    snap.stacks[itemID] = stacks
    local rest = qty
    for i, count in ipairs(stacks) do
        if rest <= 0 then break end
        local room = maxStack - count
        if room > 0 then
            local put = math.min(room, rest)
            stacks[i] = count + put
            rest = rest - put
        end
    end
    local family = 0
    if rest > 0 and #snap.specialty > 0 then
        local okF, f = pcall(C_Item.GetItemFamily, itemID)
        family = okF and plain(f) or 0
    end
    while rest > 0 do
        local put = math.min(maxStack, rest)
        local bagged = false
        if type(family) == "number" and family ~= 0 then
            for _, b in ipairs(snap.specialty) do
                if b.free > 0 and bit.band(family, b.family) ~= 0 then
                    b.free = b.free - 1
                    bagged = true
                    break
                end
            end
        end
        if not bagged then snap.general = snap.general - 1 end
        stacks[#stacks + 1] = put
        rest = rest - put
    end
    return true
end

-- Free general slots, for "has room appeared?".
function Bags.FreeGeneral()
    local n = 0
    for bag = Bags.FIRST, Bags.LAST do
        local free, family = freeSlots(bag)
        if family == 0 then n = n + free end
    end
    return n
end

-- Item IDs in any equipment set, or nil when they can't be read.
function Bags.SetItems()
    if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return {} end
    local ok, ids = pcall(C_EquipmentSet.GetEquipmentSetIDs)
    if not ok or type(ids) ~= "table" then return nil end
    local out = {}
    for _, setID in ipairs(ids) do
        local ok2, items = pcall(C_EquipmentSet.GetItemIDs, setID)
        if not ok2 or type(items) ~= "table" then return nil end
        for _, id in pairs(items) do
            if type(id) == "number" and not API.IsSecret(id) then out[id] = true end
        end
    end
    return out
end

-- An item's sell price, quality, class, subclass and item level from the
-- cache, or nil on a miss (GetItemInfo returns nothing then: porting guide).
-- The level and the bind type are nil when they aren't plain numbers.
function Bags.ItemFacts(itemID)
    local ok, name, _, quality, level, _, _, _, _, _, _, price, classID, subclassID, bindType = pcall(C_Item.GetItemInfo, itemID)
    if not ok or name == nil then return nil end
    price, quality, classID, subclassID = plain(price), plain(quality), plain(classID), plain(subclassID)
    if type(price) ~= "number" or type(quality) ~= "number" or type(classID) ~= "number" then return nil end
    level, bindType = plain(level), plain(bindType)
    return { price = price, quality = quality, classID = classID, subclassID = subclassID,
             level = type(level) == "number" and level or nil,
             bindType = type(bindType) == "number" and bindType or nil }
end

-- Does a link name one variant of its item ("of the Eagle")? Glass House's own
-- rule (its Store.KeysFor): the item string's bonus count (the 13th field
-- after "item:") is exactly 1 and that bonus ID is there. Anything else,
-- an ordinary link included: false (Codex on #195).
function Bags.LinkVariant(link)
    if type(link) ~= "string" then return false end
    local s = link:match("item:([%-%d:]*)")
    if not s then return false end
    local f, i = {}, 0
    for v in (s .. ":"):gmatch("([^:]*):") do i = i + 1; f[i] = v end
    return tonumber(f[13] or "") == 1 and tonumber(f[14] or "") ~= nil
end

-- Glass House's auction price for one item (#194), or nil: its API v1
-- (GlassHouse\docs\API.md), each function checked on its own: a variant
-- link's own price (Bags.LinkVariant and GetPrice's `exact`: an ordinary link
-- is exact too, Codex on #195), else the market value (one cheap auction
-- can't skew it), else the lowest buyout of `link or itemID`, each seen within
-- AUCTION_MAX_AGE.
-- Each a whole number above 0 with its own plain timestamp, never ahead of
-- now. Anything else, an error included: nil (vendor only).
Bags.AUCTION_MAX_AGE = 7 * 24 * 3600
function Bags.AuctionUnit(itemID, link)
    local ok, unit = pcall(function()
        local GH = rawget(_G, "GlassHouse")
        local api = type(GH) == "table" and GH.API
        if type(api) ~= "table" or type(api.version) ~= "number" or api.version < 1 then return nil end
        local now = GetServerTime()
        if API.IsSecret(now) or type(now) ~= "number" then return nil end
        local function fresh(copper, seenAt)
            if API.IsSecret(copper) or API.IsSecret(seenAt) then return false end
            return type(copper) == "number" and copper > 0 and copper % 1 == 0
                and type(seenAt) == "number" and now - seenAt >= 0 and now - seenAt <= Bags.AUCTION_MAX_AGE
        end
        -- A variant link's own price first, when Glass House has it (a random
        -- suffix's price is not the base item's; review of #194). An ordinary
        -- link's is only the lowest buyout: the market value comes first.
        local okP, copper, seenAt, exact
        if type(api.GetPrice) == "function" then
            okP, copper, seenAt, exact = pcall(api.GetPrice, link or itemID)
            if okP and Bags.LinkVariant(link) and exact == true and fresh(copper, seenAt) then return copper end
        end
        if type(api.GetMarket) == "function" then
            local okM, market, _, _, mSeen = pcall(api.GetMarket, itemID)
            if okM and fresh(market, mSeen) then return market end
        end
        if okP and fresh(copper, seenAt) then return copper end
    end)
    if ok then return unit end
end

-- A C_Item answer about the stack in a bag slot (IsBound, CanBeRefunded):
-- true / false / nil when it can't be told.
local function askItem(fnName, bag, slot)
    local fn = C_Item and C_Item[fnName]
    local IL = rawget(_G, "ItemLocation")
    if not (fn and IL and IL.CreateFromBagAndSlot) then return nil end
    local okL, loc = pcall(IL.CreateFromBagAndSlot, IL, bag, slot)
    if not okL or not loc then return nil end
    local ok, v = pcall(fn, loc)
    if not ok or API.IsSecret(v) or type(v) ~= "boolean" then return nil end
    return v
end

-- The sell price an item's tooltip data shows (#161: a damaged item sells for
-- less than its item-info price; measured 71309, the sale paid the tooltip's;
-- Blizzard's TooltipDataRules.SellPrice shows `price`), or nil when there is no
-- such line or any part of it can't be read plainly as a whole number above 0
-- (a 0 is left to the item-info price: a broken item's sale is unmeasured).
function Bags.SellPriceLine(data)
    local kinds = Enum and Enum.TooltipDataLineType
    local kind = kinds and kinds.SellPrice
    if type(kind) ~= "number" then return nil end
    local ok, price = pcall(function()
        if API.IsSecret(data) or type(data) ~= "table" then return nil end
        local lines = data.lines
        if API.IsSecret(lines) or type(lines) ~= "table" then return nil end
        for _, line in ipairs(lines) do
            if API.IsSecret(line) or type(line) ~= "table" then return nil end
            local t = line.type
            if API.IsSecret(t) then return nil end
            if t == kind then
                local p = line.price
                if API.IsSecret(p) or type(p) ~= "number" or p <= 0 or p ~= math.floor(p) then return nil end
                return p
            end
        end
    end)
    if ok then return price end
end

-- The same, for a bag slot: its bag tooltip's data (C_TooltipInfo.GetBagItem).
function Bags.TooltipPrice(bag, slot)
    local TI = rawget(_G, "C_TooltipInfo")
    if not (TI and type(TI.GetBagItem) == "function") then return nil end
    local ok, data = pcall(TI.GetBagItem, bag, slot)
    if ok then return Bags.SellPriceLine(data) end
end

-- Does the item have a use spell? true, false, or nil when it can't be told.
local function hasUse(itemID)
    local ok, spellName, spellID = pcall(C_Item.GetItemSpell, itemID)
    if not ok then return nil end
    if API.IsSecret(spellName) or API.IsSecret(spellID) then return nil end
    return spellName ~= nil or spellID ~= nil
end
Bags.HasUse = hasUse

-- Is the stack in this slot a quest item (or starts one)? true, false, or nil
-- when it can't be told.
function Bags.IsQuestItem(bag, slot)
    local ok, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
    if not ok or type(q) ~= "table" then return nil end
    if API.IsSecret(q.isQuestItem) or API.IsSecret(q.questID) then return nil end
    return (q.isQuestItem or q.questID) and true or false
end

-- One stack as a destroy candidate, or nil and why not.
-- opts: scope ("grey" | "white": plain white items too), keep(itemID) -> bool,
--       tools ({ [id] = true }), setItems ({ [id] = true } or nil when
--       unreadable), uses (true: a white consumable or item with a use may be
--       offered, under either scope; its subclass must then read plainly, and
--       companions and mounts never are, #101, #194), auction (true: its value
--       is the higher of vendor and Glass House's auction price, #194).
-- The value: a single item's bag tooltip price when it reads (#161: damaged
-- gear sells for less), else the item info price; with `auction`, the higher
-- of that and a fresh auction price, which a stack plainly unbound only may
-- claim (one that can't be read is refused when the auction price is higher).
-- `source` is "auction" when the auction price won, else "vendor".
function Bags.Eligible(s, opts)
    if not s then return nil, "empty" end
    if not s.lockKnown then return nil, "unknown lock" end
    if s.locked then return nil, "locked" end
    if s.noValue then return nil, "no value" end
    -- The slot's quality is optional (ContainerItemInfo): without it, the item
    -- info's, and an uncached item is "not cached", so it gets requested
    -- (Codex on #195).
    local quality = s.quality
    if type(quality) ~= "number" then
        local f = Bags.ItemFacts(s.id)
        if not f then return nil, "not cached" end
        quality = f.quality
    end
    if quality > 1 or (quality == 1 and opts.scope ~= "white" and not opts.uses) then return nil, "quality" end
    if opts.keep and opts.keep(s.id) then return nil, "kept" end
    if opts.tools and opts.tools[s.id] then return nil, "a tool" end
    if opts.setItems == nil then return nil, "equipment sets unreadable" end
    if opts.setItems[s.id] then return nil, "in an equipment set" end
    local quest = Bags.IsQuestItem(s.bag, s.slot)
    if quest == nil then return nil, "unknown quest info" end
    if quest then return nil, "a quest item" end
    local f = Bags.ItemFacts(s.id)
    if not f then return nil, "not cached" end
    if f.price <= 0 then return nil, "no value" end
    if f.quality ~= quality then return nil, "quality changed" end
    local never = Bags.NEVER_CLASSES[f.classID]
    if never then return nil, never end
    if f.classID == Bags.WEAPON and f.subclassID == Bags.FISHING_POLE then return nil, "a fishing pole" end
    if quality > 0 then
        -- A white with a use (a consumable, or a use spell) needs `uses`; a
        -- plain one needs the white scope.
        local usable = f.classID == Bags.CONSUMABLE
        if not usable then
            local use = hasUse(s.id)
            if use == nil then return nil, "unknown use" end
            usable = use
        end
        if usable and not opts.uses then
            return nil, f.classID == Bags.CONSUMABLE and "a consumable" or "it has a use"
        end
        if not usable and opts.scope ~= "white" then return nil, "quality" end
        if usable then
            -- The fishing-pole and companion checks need the subclass: unread, refused.
            if type(f.subclassID) ~= "number" then return nil, "unknown subclass" end
            local no = f.classID == Bags.MISC and Bags.NEVER_USES[f.subclassID]
            if no then return nil, no end
        end
    end
    local refundable = askItem("CanBeRefunded", s.bag, s.slot)
    if refundable == nil then return nil, "unknown refund" end
    if refundable then return nil, "refundable" end
    local unit = s.count == 1 and Bags.TooltipPrice(s.bag, s.slot) or f.price
    local source = "vendor"
    if opts.auction then
        local auction = Bags.AuctionUnit(s.id, s.link)
        if auction and auction > unit then
            local bound = askItem("IsBound", s.bag, s.slot)
            if bound == nil then return nil, "unknown binding" end
            if not bound then unit, source = auction, "auction" end
        end
    end
    return {
        bag = s.bag, slot = s.slot, id = s.id, link = s.link, count = s.count, quality = quality,
        icon = s.icon, name = s.name, price = unit, value = unit * s.count, source = source,
    }
end

-- Every candidate in the general bags (a family read plainly 0), cheapest
-- first: by value, a grey before a white on a tie, then item ID, bag and slot
-- (#194: one list, greysFirst gone). opts as Eligible, and onUncached(itemID)
-- for a stack whose item info isn't cached.
function Bags.Candidates(opts)
    local list = {}
    opts.setItems = opts.setItems == nil and Bags.SetItems() or opts.setItems
    for bag = Bags.FIRST, Bags.LAST do
        local _, family, known = freeSlots(bag)
        if known and family == 0 then
            for slot = 1, numSlots(bag) do
                local s = Bags.Slot(bag, slot)
                local c, why = Bags.Eligible(s, opts)
                if c then
                    list[#list + 1] = c
                elseif why == "not cached" and opts.onUncached then
                    opts.onUncached(s.id)
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        if a.quality ~= b.quality then return a.quality < b.quality end
        if a.id ~= b.id then return a.id < b.id end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return list
end
