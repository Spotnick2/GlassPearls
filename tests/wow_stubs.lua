-- wow_stubs.lua: GlassPearls' WoW: Forever mock for Lua 5.1 unit tests.
-- dofile("tests/wow_stubs.lua") FIRST in every test; drive it via the WoW table.
--
-- The mechanics come from WowTestKit (tests/kit.lua loads the commit
-- tests/kit.pin names; its README is the reference): strict globals, secrets,
-- event names checked against the pinned build, widgets that record every
-- method called, protected frames, print (with the stray-"|" check done()
-- fails on), timers and the clock, fire / fireAllRegistered / tick. This file
-- adds GlassPearls' own client APIs, plus GlassChat's Battle.net stubs for the
-- embedded LibAccountSync-1.0, and replaces a WoW.Methods entry where it must.

dofile("tests/kit.lua")
local Methods = WoW.Methods
local newWidget = WoW.newWidget

-- GameTooltip's setters are Lua methods from Blizzard's tooltip mixin, which
-- the dump's widget walk can't see; under Kit.API 2 an unlisted method reads
-- nil, so each one the addon calls is allowed here, before it loads.
local TIP = "GameTooltipDataMixin's accessor (Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua)"
Kit.allowMethods({
    ["GameTooltip:SetBagItem"] = TIP, ["GameTooltip:SetLootItem"] = TIP, ["GameTooltip:SetHyperlink"] = TIP,
    ["GameTooltip:SetItemByID"] = TIP, ["GameTooltip:SetSpellByID"] = TIP,
})

-- A template named here is missing on the client: CreateFrame returns a bare
-- frame without its fields, as the client does.
local function resetTemplates() WoW.missingTemplates = WoW.missingTemplates or {} end
table.insert(WoW.onReset, resetTemplates)
resetTemplates()

--------------------------------------------------------------------------------
-- Templates (WoW.templates: what each adds to the frame CreateFrame makes)
--------------------------------------------------------------------------------

-- The template's bar, shown by default as on the client.
WoW.templates.UIPanelScrollFrameTemplate = function(w) w.ScrollBar = newWidget("Slider", w) end
-- The radio template's own label (CheckButtonTemplates.xml:8: parentKey "text",
-- inherits GameFontNormalSmall). Its font matters: a FontString without one
-- refuses SetText (WowTestKit #69).
WoW.templates.UIRadioButtonTemplate = function(w)
    w.text = Methods.CreateFontString(w, nil, "ARTWORK", "GameFontNormalSmall")
end
-- DialogTemplates.xml: the dark dialog border's background (parentKey Bg).
WoW.templates.DialogBorderDarkTemplate = function(w, t)
    if not WoW.missingTemplates[t] then w.Bg = Methods.CreateTexture(w) end
end
-- InputBoxTemplates.xml:209: the search box's instruction text (:189, from
-- InputBoxInstructionsTemplate: inherits GameFontDisableSmall, so SetText works).
WoW.templates.SearchBoxTemplate = function(w, t)
    if not WoW.missingTemplates[t] then
        w.Instructions = Methods.CreateFontString(w, nil, "ARTWORK", "GameFontDisableSmall")
    end
end
-- Blizzard_GamepadSmartNavigation/SmartNavigation.xml:3: its one KeyValue.
WoW.templates.SmartNavigationIgnoredTemplate = function(w) w.smartNavigationIgnored = true end
-- SecureTemplates.xml:4: protected, with Blizzard's OnClick (WoW.secureActionClick).
WoW.templates.SecureActionButtonTemplate = function(w)
    w._protected = true
    w._scripts.OnClick = function(...) return WoW.secureActionClick(...) end
end

--------------------------------------------------------------------------------
-- Widget methods the kit's core doesn't have
--------------------------------------------------------------------------------

-- The core's region list (GetRegions), for the regions only GlassPearls makes (CreateLine).
local addRegion = WoW.addRegion

-- A button's state textures: Set*Texture(file) makes one, Get*Texture reads it.
for _, state in ipairs({ "Normal", "Pushed", "Highlight", "Checked", "Disabled" }) do
    local key = "_" .. state:lower() .. "Texture"
    Methods["Set" .. state .. "Texture"] = function(b, file)
        b[key] = b[key] or newWidget("Texture", b)
        b[key]._file = file
    end
    Methods["Get" .. state .. "Texture"] = function(b) return b[key] end
end
function Methods.SetTextureSliceMargins(t, l, tp, r, b) t._slice = { l, tp, r, b } end
-- An EditBox's selection colour.
function Methods.SetHighlightColor(e, r, g, b, a) e._highlight = { r, g, b, a } end
function Methods.GetHighlightColor(e)
    local c = e._highlight or { 1, 1, 1, 1 }
    return c[1], c[2], c[3], c[4]
end
function Methods.GetFontString(b) return b._fontString end

--------------------------------------------------------------------------------
-- Globals
--------------------------------------------------------------------------------

SlashCmdList = {}
Enum = { UITextureSliceMode = { Stretched = 0, Tiled = 1 },
         LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 } }   -- LootConstantsDocumentation.lua:41
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
date = os.date
time = os.time
function GetServerTime() return time() end
function GetBuildInfo() return "1.60.1", "70959", "Nov 12 2026", 16001 end
-- The player: GUID, and the name split across UnitName's two returns, one of
-- the two shapes the client has used (AltStable #56).
WoW.playerGUID = "Player-1-AAA"
function UnitGUID(unit) if unit == "player" then return WoW.playerGUID end end
function UnitName(unit) if unit == "player" then return WoW.playerName or "Karuzo", "Morphisto" end end
function GetRealmName() return "Doomhowl" end

WoW.addonVersion = "dev"
C_AddOns = {
    GetAddOnMetadata = function(name, field) if field == "Version" then return WoW.addonVersion end end,
}

-- The Settings framework (Blizzard_Settings): canvas categories, recorded.
WoW.categories = {}
Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
        local c = { frame = frame, name = name, id = #WoW.categories + 1 }
        function c:GetID() return self.id end
        table.insert(WoW.categories, c)
        return c
    end,
    RegisterAddOnCategory = function(c) c.registered = true end,
    OpenToCategory = function(id) WoW.openedCategory = id end,
}

-- UIParentPanelManager.lua:21: the frames Esc closes (a table; addons insert).
UISpecialFrames = { "SettingsPanel" }
WoW.uiSpecialFrames = UISpecialFrames   -- the original table, to prove it was never replaced

-- ReloadUI (dump _G walk): recorded; WoW.reloadForbidden makes it behave as a
-- protected call from addon code does: nothing happens and
-- ADDON_ACTION_FORBIDDEN fires (porting guide section 3).
WoW.reloads = 0
function ReloadUI()
    if WoW.reloadForbidden then
        WoW.fire("ADDON_ACTION_FORBIDDEN", "GlassPearls", "ReloadUI()")
        return
    end
    WoW.reloads = WoW.reloads + 1
end

-- The player's class (UnitClass, documented) and its colour (C_ClassColor).
WoW.class = "MAGE"
function UnitClass(unit) if unit == "player" then return "Mage", WoW.class, 8 end end
-- WoW.classColors[classFile] = a secret, or nil (an unknown class): a test's other classes (#165).
WoW.classColors = {}
C_ClassColor = { GetClassColor = function(class)
    if class == "MAGE" then return { r = 0.25, g = 0.78, b = 0.92 } end
    if class == "WARRIOR" then return { r = 0.78, g = 0.61, b = 0.43 } end
    if class == "PRIEST" then return { r = 1, g = 1, b = 1 } end
    return WoW.classColors[class]
end }

-- GameTooltip: its owner and lines, as text. SetOwner starts it over.
GameTooltip = newWidget("GameTooltip", UIParent, "GameTooltip")

-- Minimap (Blizzard_Minimap's frame): 198 px on Forever (AltStable's measure,
-- 69913), centred at (1000, 500) so GetCenter reads; the minimap button's
-- parent (#121).
Minimap = newWidget("Frame", UIParent, "Minimap")
Minimap:SetSize(198, 198)
Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 1000, 500)
GameTooltip._lines = {}
function Methods.SetOwner(t, owner) t._owner, t._lines = owner, {} end
function Methods.GetOwner(t) return t._owner end
function Methods.AddLine(t, text) table.insert(t._lines, text) end
local plainSetText = Methods.SetText
function Methods.SetText(w, text, ...)
    if w._type == "GameTooltip" then w._lines = { text } else plainSetText(w, text, ...) end
end

-- Glass UI's suite (GlassUI\docs\SUITE.md), scriptable per test:
-- WoW.installGlassUI({ theme = answer or function, look = {...}, body = {...} })
-- puts a GlassUI global with Suite API 1; WoW.suiteReports records Report calls.
-- look, body and accent may be functions (Body(name) and Accent(name) answer
-- per name, #117).
WoW.suiteReports = {}
function WoW.installGlassUI(opts)
    opts = opts or {}
    local S = { API = opts.api or 1 }
    S.Theme = function(addon)
        WoW.suiteAsked = addon
        if type(opts.theme) == "function" then return opts.theme(addon) end
        if opts.theme == nil then return { name = "pearl", preset = "pearl" } end
        return opts.theme
    end
    S.Report = function(addon, state) table.insert(WoW.suiteReports, { addon = addon, state = state }) end
    local function answer(v) return type(v) == "function" and v or function() return v end end
    if opts.look then S.Look = answer(opts.look) end
    if opts.body then S.Body = answer(opts.body) end
    if opts.accent then S.Accent = answer(opts.accent) end
    rawset(_G, "GlassUI", { Suite = S })
    return S
end

-- EventRegistry (Blizzard_SharedXMLBase\CallbackRegistry.lua): one callback per
-- owner and event (registering again replaces it), each called with its owner
-- first. WoW.eventCallbacks[event][owner] = fn; WoW.resetEventRegistry().
WoW.eventCallbacks = {}
function WoW.resetEventRegistry() WoW.eventCallbacks = {} end
rawset(_G, "EventRegistry", {
    RegisterCallback = function(self, event, fn, owner)
        assert(type(event) == "string" and type(fn) == "function", "RegisterCallback(event, fn, owner)")
        WoW.eventCallbacks[event] = WoW.eventCallbacks[event] or {}
        WoW.eventCallbacks[event][owner or fn] = fn
    end,
    TriggerEvent = function(self, event, ...)
        for owner, fn in pairs(WoW.eventCallbacks[event] or {}) do fn(owner, ...) end
    end,
})

--------------------------------------------------------------------------------
-- Battle.net, for the embedded LibAccountSync-1.0 (GlassChat's stubs, ported
-- from the library's own tests/wow_stubs.lua: game account ids are local
-- handles, an unknown id is TargetRequired (6), an offline one TargetOffline
-- (12), BN_CHAT_MSG_ADDON delivers (prefix, text, "WHISPER", senderID)).
-- WoW.bn.accounts[id] = { characterName, playerGuid, isOnline, clientProgram,
--   wowProjectID, regionID, isInCurrentRegion, factionName, realmName,
--   bnetAccountID } declares an account this client can see.
--------------------------------------------------------------------------------

WoW.bn = { me = 1, myId = 2, project = 18, region = 90, tag = "Owner#1", connected = true,
           accounts = {}, friends = {} }
WoW.prefixes, WoW.bnSent, WoW.sendResults = {}, {}, {}
WoW.player = { faction = "Alliance" }

local function bnSelf()
    return { gameAccountID = WoW.bn.myId, characterName = (UnitName("player")), playerGuid = UnitGUID("player"),
             isOnline = true, clientProgram = "WoW", wowProjectID = WoW.bn.project, regionID = WoW.bn.region,
             isInCurrentRegion = true, factionName = WoW.player.faction, realmName = GetRealmName() }
end
local function bnCopy(t, id)
    if not t then return nil end
    local c = {}
    for k, v in pairs(t) do if k ~= "bnetAccountID" and k ~= "battleTag" then c[k] = v end end
    c.gameAccountID = id
    return c
end
C_BattleNet = {}
function C_BattleNet.GetGameAccountInfoByID(id)
    if id == WoW.bn.myId then return bnSelf() end
    return bnCopy(WoW.bn.accounts[id], id)
end
function C_BattleNet.GetGameAccountInfoByGUID(guid)
    if guid == UnitGUID("player") then return bnSelf() end
    for id, a in pairs(WoW.bn.accounts) do
        if a.playerGuid == guid then return bnCopy(a, id) end
    end
end
function C_BattleNet.GetAccountInfoByGUID(guid)
    if guid == UnitGUID("player") then
        return { bnetAccountID = WoW.bn.me, battleTag = WoW.bn.tag, gameAccountInfo = bnSelf() }
    end
    for id, a in pairs(WoW.bn.accounts) do
        if a.playerGuid == guid then
            local tag = (a.bnetAccountID == WoW.bn.me) and WoW.bn.tag or ("Other#" .. tostring(a.bnetAccountID))
            return { bnetAccountID = a.bnetAccountID, battleTag = tag, gameAccountInfo = bnCopy(a, id) }
        end
    end
end
function C_BattleNet.SendGameData(id, prefix, text)
    local result = table.remove(WoW.sendResults, 1)
    if result == nil then
        local a = (id == WoW.bn.myId) and bnSelf() or WoW.bn.accounts[id]
        result = (a == nil) and 6 or (a.isOnline and 0 or 12)
    end
    if result ~= 0 then return result end
    table.insert(WoW.bnSent, { prefix = prefix, text = text, target = id })
    return 0
end
function C_BattleNet.GetFriendNumGameAccounts(i) return #(WoW.bn.friends[i] or {}) end
function C_BattleNet.GetFriendGameAccountInfo(i, j)
    local id = (WoW.bn.friends[i] or {})[j]
    if not id then return nil end
    return C_BattleNet.GetGameAccountInfoByID(id) or { gameAccountID = id }
end
function BNFeaturesEnabledAndConnected() return WoW.bn.connected ~= false end
function BNGetNumFriends() return #WoW.bn.friends, #WoW.bn.friends end
function BNGetInfo() return WoW.bn.me, WoW.bn.tag end

C_ChatInfo = {}
function C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    WoW.prefixes[prefix] = true
    return 0
end
-- The tag, then the localized label: distinct here, as on a non-English client (Alliance, Allianz).
function UnitFactionGroup(unit)
    if unit ~= "player" then return end
    local f = WoW.player.faction
    -- A secret faction comes back as it is, with no error, as on the client.
    if issecretvalue(f) then return f, f end
    return f, f .. " (localized)"
end
function IsLoggedIn() return WoW.loggedIn == true end
function debugprofilestop() return (GetTime() or 0) * 1000 end
function fastrandom(a, b) return math.random(a, b) end
WoW.errors = {}
function geterrorhandler() return function(err) table.insert(WoW.errors, err) end end
function securecallfunction(fn, ...)
    local r = { pcall(fn, ...) }
    if not r[1] then geterrorhandler()(r[2]); return end
    return unpack(r, 2, table.maxn(r))
end

-- ChatThrottleLib as a stub (version 10000, so the library's vendored v32
-- steps aside), with v32's checks: a known priority, WHISPER, at most 255
-- bytes, and the callback (arg, didSend, result).
local CTL_PRIORITIES = { BULK = true, NORMAL = true, ALERT = true }
ChatThrottleLib = {
    version = 10000,
    BNSendGameData = function(self, prio, prefix, text, chattype, gameAccountID, q, callbackFn, callbackArg)
        if not CTL_PRIORITIES[prio] or not gameAccountID or chattype ~= "WHISPER" then
            error("ChatThrottleLib:BNSendGameData(): bad arguments", 2)
        end
        if #text > 255 then error("ChatThrottleLib:BNSendGameData(): message length cannot exceed 255 bytes", 2) end
        local ok, r = pcall(C_BattleNet.SendGameData, gameAccountID, prefix, text)
        if not ok then geterrorhandler()(r); r = 9 end
        if callbackFn then securecallfunction(callbackFn, callbackArg, r == 0, r) end
    end,
}

--------------------------------------------------------------------------------
-- Bags, items, the cursor and the loot window, for the bags-full helper (#6).
-- Every function below is in the 70532 dump (documented, or its _G walk:
-- LootSlot, GetLootSlotInfo, DeleteCursorItem, ...); shapes follow the dump's
-- structures (ContainerItemInfo, ItemQuestInfo) and Blizzard's callers
-- (LootFrame.lua:228 for GetLootSlotInfo's returns).
--
--   WoW.bags[bag] = { size = n, family = 0, items = { [slot] = { id, count } } }
--   WoW.items[id] = { name, price, quality, classID, subclassID, maxStack,
--                     family, spell, icon, level, bindType }    -- nil: not in the item cache
--   WoW.quest["bag:slot"] = { isQuestItem, questID }   (WoW.questUnreadable)
--   WoW.loot = { { id, qty, isQuest, questID } }        WoW.openLoot / closeLoot
--   WoW.sets[setID] = { itemIDs }
-- Calls are recorded in WoW.calls (PickupContainerItem, DeleteCursorItem,
-- ClearCursor, LootSlot). WoW.deleteForbidden: DeleteCursorItem raises
-- ADDON_ACTION_FORBIDDEN at once and deletes nothing; WoW.deleteSilent:
-- nothing happens (the item stays on the cursor); WoW.pickupFails: the pickup
-- does nothing.
--------------------------------------------------------------------------------

function WoW.resetBags()
    WoW.bags, WoW.items, WoW.quest, WoW.loot, WoW.sets = {}, {}, {}, {}, {}
    WoW.cursor, WoW.calls, WoW.lootOpen = nil, {}, false
    WoW.deleteForbidden, WoW.deleteSilent, WoW.pickupFails, WoW.questUnreadable = false, false, false, false
end
WoW.resetBags()

local function itemLink(id)
    -- A secret item ID gives a secret link, with no error, as on the client.
    if issecretvalue(id) then return id end
    local it = WoW.items[id]
    return "|cffffffff|Hitem:" .. id .. "::::::::16:::::|h[" .. (it and it.name or ("item " .. id)) .. "]|h|r"
end
WoW.itemLink = itemLink
local function idOf(x)
    if type(x) == "number" then return x end
    if type(x) == "string" then return tonumber(x:match("item:(%d+)")) end
end
local function call(name, ...) table.insert(WoW.calls, { name, ... }) end

C_Container = {}
function C_Container.GetContainerNumSlots(bag) return WoW.bags[bag] and WoW.bags[bag].size or 0 end
function C_Container.GetContainerNumFreeSlots(bag)
    local b = WoW.bags[bag]
    if not b then return 0, 0 end
    local used = 0
    for _ in pairs(b.items) do used = used + 1 end
    if b.familySecret then return b.size - used, WoW.Secret("family") end
    return b.size - used, b.family or 0
end
function C_Container.GetContainerItemInfo(bag, slot)
    local b = WoW.bags[bag]
    local s = b and b.items[slot]
    if not s then return nil end
    local it = WoW.items[s.id]
    local onCursor = WoW.cursor and WoW.cursor.bag == bag and WoW.cursor.slot == slot
    local locked = onCursor or s.locked == true or s.pendingSale == true
    if s.lockSecret then locked = WoW.Secret("isLocked") end
    return { iconFileID = it and it.icon or 134400, stackCount = s.count or 1, isLocked = locked,
             -- quality is optional in ContainerItemInfo (71346 dump): `noQuality` leaves it out.
             quality = not s.noQuality and (s.quality or (it and it.quality)) or nil, isReadable = false, hasLoot = false,
             hyperlink = s.link or itemLink(s.id), isFiltered = false, hasNoValue = s.noValue == true or (it and it.price == 0) or false,
             itemID = s.id, isBound = false, itemName = it and it.name or "" }
end
-- A bag slot's tooltip data (#161), with its sell price line (dump:
-- C_TooltipInfo.GetBagItem; Enum.TooltipDataLineType.SellPrice = 11,
-- TooltipInfoSharedDocumentation.lua:45; `price` as TooltipDataRules.SellPrice
-- reads it). The line holds the item-info price x count, unless the slot says
-- `tip` = a number (a damaged item), "none" (no line), "secret" (the price),
-- "secretData" (the whole answer) or "throw".
Enum.TooltipDataLineType = { None = 0, SellPrice = 11 }
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetBagItem = function(bag, slot)
    local b = WoW.bags[bag]
    local s = b and b.items[slot]
    if not s then return nil end
    if s.tip == "throw" then error("GetBagItem: unreadable") end
    if s.tip == "secretData" then return WoW.Secret("tooltip") end
    local it = WoW.items[s.id]
    local lines = { { type = Enum.TooltipDataLineType.None, leftText = it and it.name or "" } }
    local price = s.tip
    if price == nil then price = it and it.price and it.price > 0 and it.price * (s.count or 1) or "none" end
    if price == "secret" then price = WoW.Secret("price") end
    if price ~= "none" then lines[#lines + 1] = { type = Enum.TooltipDataLineType.SellPrice, price = price } end
    return { type = Enum.TooltipDataType and Enum.TooltipDataType.Item or 0, id = s.id, lines = lines }
end
function C_Container.GetContainerItemQuestInfo(bag, slot)
    if WoW.questUnreadable then return nil end
    local q = WoW.quest[bag .. ":" .. slot] or {}
    return { isQuestItem = q.isQuestItem == true, questID = q.questID, isActive = false }
end
function C_Container.PickupContainerItem(bag, slot)
    call("PickupContainerItem", bag, slot)
    if WoW.pickupFails then return end
    local s = WoW.bags[bag] and WoW.bags[bag].items[slot]
    if s and not WoW.cursor then WoW.cursor = { bag = bag, slot = slot, id = s.id } end
end
-- The cursor holds an item ({ bag, slot, id }), or a spell / macro / other
-- ({ kind = "spell", id }): a spell's ID is GetCursorInfo's 4th return, as
-- Blizzard reads it (SharedUIPanelTemplates.lua:1955).
function GetCursorInfo()
    local c = WoW.cursor
    if not c then return end
    if c.kind == "spell" then return "spell", 1, "spell", c.id end
    if c.kind then return c.kind, c.id end
    return "item", c.id, itemLink(c.id)
end
function CursorHasItem() return WoW.cursor ~= nil and WoW.cursor.kind == nil end
function ClearCursor() call("ClearCursor"); WoW.cursor = nil end
function DeleteCursorItem()
    call("DeleteCursorItem")
    if WoW.deleteForbidden then
        WoW.fire("ADDON_ACTION_FORBIDDEN", "GlassPearls", "DeleteCursorItem()")
        return
    end
    if WoW.deleteSilent or not WoW.cursor then return end
    WoW.bags[WoW.cursor.bag].items[WoW.cursor.slot] = nil
    WoW.cursor = nil
end

C_Item = {}
function C_Item.GetItemInfo(x)
    local id = idOf(x)
    local it = id and WoW.items[id]
    if not it then return end   -- a cache miss returns nothing (porting guide)
    return it.name, itemLink(id), it.quality, it.level or 10, 1, "Type", "Subtype", it.maxStack or 20, "", it.icon or 134400,
        it.price or 0, it.classID or 15, it.subclassID or 0, it.bindType or 0, 0, nil, false, ""   -- bindType: #194
end
function C_Item.GetItemInfoInstant(x)
    local id = idOf(x)
    if not id then return end
    local it = WoW.items[id] or {}
    return id, "Type", "Subtype", it.equipLoc or "", it.icon or 134400, it.classID or 15, it.subclassID or 0
end
function C_Item.GetItemSpell(x)
    local it = WoW.items[idOf(x)]
    if it and it.spell then return "Use", 1234 end
end
function C_Item.GetItemMaxStackSizeByID(x)
    local it = WoW.items[idOf(x)]
    return it and (it.maxStack or 20)
end
function C_Item.GetItemFamily(x)
    local it = WoW.items[idOf(x)]
    return it and (it.family or 0)
end
function C_Item.GetItemQualityColor(q) return 1, 1, 1, "ffffffff" end
function C_Item.GetItemNameByID(x)
    local it = WoW.items[idOf(x)]
    return it and it.name
end
function C_Item.RequestLoadItemDataByID(x) call("RequestLoadItemDataByID", idOf(x)) end

C_EquipmentSet = {
    GetEquipmentSetIDs = function()
        local ids = {}
        for id in pairs(WoW.sets) do ids[#ids + 1] = id end
        return ids
    end,
    GetItemIDs = function(setID) return WoW.sets[setID] or {} end,
}
C_CurrencyInfo = { GetCoinTextureString = function(c) return tostring(c) .. "c" end }
-- The client's bit library (Lua 5.1 has none): band over non-negative ints.
bit = { band = function(a, b)
    local r, p = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end }

-- GlobalStrings: the client's own text for a full inventory.
ERR_INV_FULL = "Inventory is full."
-- GetGameMessageInfo(errorType) -> errorName (GameErrorDocumentation.lua:10).
WoW.errorNames = { [3] = "ERR_INV_FULL", [50] = "ERR_SPELL_COOLDOWN" }
function GetGameMessageInfo(errorType) return WoW.errorNames[errorType] end

-- Blizzard's loot window (Blizzard_UIPanels_Game, LootFrame.xml:116).
LootFrame = newWidget("Frame", UIParent, "LootFrame")
LootFrame._shown = false
-- opts (faster loot, #36): autoloot = the events' payload (default false;
-- WoW.NIL for nil), noReady (only LOOT_OPENED), emptyReady (no slots yet at
-- LOOT_READY, LootDocumentation.lua:229), noOpened.
WoW.NIL = {}
function WoW.openLoot(rows, opts)
    opts = opts or {}
    WoW.loot = rows or WoW.loot
    WoW.lootOpen = true
    LootFrame._shown = true
    local auto = opts.autoloot
    if auto == nil then auto = false elseif auto == WoW.NIL then auto = nil end
    if not opts.noReady then
        WoW.lootEmpty = opts.emptyReady
        WoW.fire("LOOT_READY", auto)
        WoW.lootEmpty = nil
    end
    if not opts.noOpened then WoW.fire("LOOT_OPENED", auto, false) end
end
function WoW.closeLoot()
    WoW.lootOpen = false
    LootFrame._shown = false
    WoW.fire("LOOT_CLOSED")
end
function GetNumLootItems()
    if WoW.lootEmpty then return 0 end
    return WoW.lootOpen and #WoW.loot or 0
end
function GetLootSlotType(i)
    local r = WoW.lootOpen and WoW.loot[i]
    if not r then return Enum.LootSlotType.None end
    return r.kind or Enum.LootSlotType.Item
end
function LootSlotHasItem(i)
    local r = WoW.lootOpen and WoW.loot[i]
    return r ~= nil and not r.taken
end
-- A row: { id, qty, kind (Enum.LootSlotType), quality, locked, isQuest, questID }.
function GetLootSlotInfo(i)
    local r = WoW.lootOpen and WoW.loot[i]
    if not r or r.taken then return end
    local it = WoW.items[r.id] or {}
    local quality = r.quality
    if quality == nil then quality = it.quality or 1 end
    local locked = r.locked
    if locked == nil then locked = false end
    return it.icon or 134400, it.name or "", r.qty or 1, r.currencyID, quality, locked, r.isQuest == true, r.questID,
        false, r.kind == Enum.LootSlotType.Money
end
function GetLootSlotLink(i)
    local r = WoW.lootOpen and WoW.loot[i]
    if r and not r.taken then return itemLink(r.id) end
end
-- Recorded; WoW.takeLoot(i) applies it (the row empties: LOOT_SLOT_CLEARED).
function LootSlot(i) call("LootSlot", i) end
function WoW.takeLoot(i)
    WoW.loot[i].taken = true
    WoW.fire("LOOT_SLOT_CLEARED", i)
end
--------------------------------------------------------------------------------
-- Maps, for the map landmarks (#10). C_Map / C_TaxiMap / C_Texture /
-- GetLFGDungeonInfo / UnitLevel are in the 70532 dump; WorldMapFrame, its
-- dataProviders and the area label provider's Label are Blizzard's
-- (Blizzard_MapCanvas.lua:191, AreaLabelDataProvider.lua:8);
-- GetQuestDifficultyColor (DifficultyUtil.lua:68) and QuestDifficultyColors
-- (Constants.lua:195) are FrameXML's.
--   WoW.cursorMap = { mapID, x, y, focus } where the world map's cursor is
--   WoW.mapAt[mapID] = { mapID, name }  (C_Map.GetMapInfoAtPosition, any x/y)
--   WoW.mapLevels[mapID] = { lo, hi }   (C_Map.GetMapLevels; absent = 0, 0)
--   WoW.taxi[uiMapID] = { nodes }; WoW.taxiShown[uiMapID] = true (Blizzard draws them)
--   WoW.atlases[name] = true            (C_Texture.GetAtlasInfo)
--   WoW.lfgNames[id] = "name"           (GetLFGDungeonInfo)
--------------------------------------------------------------------------------

WoW.cursorMap = { mapID = 1414, x = 0.5, y = 0.5, focus = true }
WoW.mapAt, WoW.mapLevels, WoW.taxi, WoW.taxiShown, WoW.atlases, WoW.lfgNames = {}, {}, {}, {}, {}, {}
WoW.playerLevel = 30
WorldMapFrame = newWidget("Frame", UIParent, "WorldMapFrame")
WorldMapFrame._shown = false
-- AreaLabelFrameTemplate (AreaLabelDataProvider.xml:5): a 400x128 frame, Name
-- at TOP -20, Description under Name ("" when the label has none). Another
-- provider with a Label of a different shape must not be taken for it.
local areaLabelProvider = { Label = newWidget("Frame", WorldMapFrame) }
local areaLabel = areaLabelProvider.Label
areaLabel:SetSize(400, 128)
areaLabel.Name = areaLabel:CreateFontString(nil, "OVERLAY", "WorldMapTextFont")
areaLabel.Name:SetPoint("TOP", 0, -20)
areaLabel.Description = areaLabel:CreateFontString(nil, "OVERLAY", "SubZoneTextFont")
areaLabel.Description:SetPoint("TOP", areaLabel.Name, "BOTTOM", 0, -10)
areaLabel.Description:SetText("")
WorldMapFrame.dataProviders = { [{ Label = newWidget("Frame", WorldMapFrame) }] = true, [areaLabelProvider] = true }
WoW.areaLabel = areaLabel
function Methods.IsCanvasMouseFocus(w) return WoW.cursorMap.focus == true end
function Methods.GetMapID(w) return WoW.cursorMap.mapID end
function Methods.GetNormalizedCursorPosition(w) return WoW.cursorMap.x, WoW.cursorMap.y end
C_Map = C_Map or {}
function C_Map.GetMapInfoAtPosition(mapID, x, y) return WoW.mapAt[mapID] end
function C_Map.GetMapLevels(mapID)
    local l = WoW.mapLevels[mapID]
    if l then return l[1], l[2], 0, 0 end
    return 0, 0, 0, 0
end
C_TaxiMap = {
    GetTaxiNodesForMap = function(uiMapID) return WoW.taxi[uiMapID] or {} end,
    ShouldMapShowTaxiNodes = function(uiMapID) return WoW.taxiShown[uiMapID] == true end,
}
-- WoW.atlases[name] = true (16x16) or { width = w, height = h }.
C_Texture = { GetAtlasInfo = function(name)
    local a = WoW.atlases[name]
    if type(a) == "table" then return { width = a.width, height = a.height } end
    if a then return { width = 16, height = 16 } end
end }
function GetLFGDungeonInfo(id) return WoW.lfgNames[id] end
function UnitLevel(unit) if unit == "player" then return WoW.playerLevel end end
QuestDifficultyColors = { difficult = { r = 1, g = 0.5, b = 0.25 }, standard = { r = 1, g = 0.82, b = 0 } }
function GetQuestDifficultyColor(level)
    if level > WoW.playerLevel + 4 then return { r = 1, g = 0.1, b = 0.1 } end
    if level < WoW.playerLevel - 4 then return { r = 0.5, g = 0.5, b = 0.5 } end
    return QuestDifficultyColors.standard
end

-- HereBeDragons-2.0 + Pins as a recording fake (the vendored copy needs the
-- client's whole map system). It keeps the API our code calls:
-- Add{WorldMap,Minimap}Icon{World,Map}, RemoveAll{WorldMap,Minimap}Icons.
-- WoW.hbd.calls records each; WoW.hbdFail makes the adds return false.
-- GetPlayerWorldPosition returns (west, north, instance) as the vendored copy
-- does (HereBeDragons-2.0.lua:661), from WoW.playerWorld = { west, north,
-- instance } | "throw" | nil (no position).
function WoW.installFakeHBD()
    local stub = rawget(_G, "LibStub")
    if not stub or stub("HereBeDragons-Pins-2.0", true) then return end
    local H = stub:NewLibrary("HereBeDragons-2.0", 35)
    function H:GetPlayerWorldPosition()
        local p = WoW.playerWorld
        if p == "throw" then error("position refused") end
        if type(p) ~= "table" then return nil, nil, nil end
        return p[1], p[2], p[3]
    end
    -- Waypoint routes (#139): the vendored copy's GetPlayerZone (uiMapID, mapType: HereBeDragons-2.0.lua:673)
    -- from WoW.playerZone = { id, type } | "throw", and GetWorldCoordinatesFromZone's formula (:430) over
    -- WoW.zoneRects[uiMapID] = { width, height, left, top, instance } (x west = left - width * x, y north =
    -- top - height * y), "throw" refusing, { secret = <a secret> } answering it as west.
    function H:GetPlayerZone()
        local z = WoW.playerZone
        if z == "throw" then error("zone refused") end
        if type(z) ~= "table" then return nil, nil end
        return z[1], z[2]
    end
    function H:GetWorldCoordinatesFromZone(x, y, zone)
        local d = WoW.zoneRects[zone]
        if d == "throw" then error("map refused") end
        if type(d) == "table" and d.secret then return d.secret, 0, 0 end   -- a secret west, untouched
        if type(d) ~= "table" or d[1] == 0 or d[2] == 0 or not x or not y then return nil, nil, nil end
        return d[3] - d[1] * x, d[4] - d[2] * y, d[5]
    end
    local P = stub:NewLibrary("HereBeDragons-Pins-2.0", 17)
    WoW.hbd = { calls = {}, world = {}, mini = {} }
    -- WoW.hbdNoMap[uiMapID]: a zone HereBeDragons can't convert; its Map adds return false and store
    -- nothing, as the vendored copy's do (HereBeDragons-Pins-2.0.lua:613-614, :748-749).
    WoW.hbdNoMap = {}
    local function add(display, kind)
        return function(self, ref, icon, ...)
            if kind == "Map" and WoW.hbdNoMap[(...)] then return false end
            table.insert(WoW.hbd.calls, { display = display, kind = kind, ref = ref, icon = icon, args = { ... } })
            WoW.hbd[display][icon] = { ref = ref, kind = kind, args = { ... } }
            return not WoW.hbdFail
        end
    end
    P.AddWorldMapIconWorld, P.AddWorldMapIconMap = add("world", "World"), add("world", "Map")
    P.AddMinimapIconWorld, P.AddMinimapIconMap = add("mini", "World"), add("mini", "Map")
    function P:RemoveAllWorldMapIcons(ref)
        for icon, r in pairs(WoW.hbd.world) do if r.ref == ref then WoW.hbd.world[icon] = nil end end
    end
    function P:RemoveAllMinimapIcons(ref)
        for icon, r in pairs(WoW.hbd.mini) do if r.ref == ref then WoW.hbd.mini[icon] = nil end end
    end
end
-- The pins on one display; only one pearl's (its HereBeDragons ref) when given.
function WoW.hbdCount(display, ref)
    local n = 0
    for _, r in pairs(WoW.hbd[display]) do if ref == nil or r.ref == ref then n = n + 1 end end
    return n
end

--------------------------------------------------------------------------------
-- Spells and action slots, for the low spell ranks pearl (#12). In the 70532
-- dump: C_Spell.* / C_SpellBook.IsSpellKnown / C_ActionBar.* documented;
-- GetActionInfo, HasAction, PlaceAction, GetMacroSpell, GetMacroInfo, GetActionText,
-- GetMacroIndexByName (both in the 70959 and 71309 dumps),
-- IsPlayerSpell, IsTradeskillTrainer in its _G walk. NUM_ACTIONBAR_PAGES,
-- MultiActionBar_GetBarForPage and RANK are Blizzard's (ActionButtonUtil.lua:2,
-- MultiActionBars.lua:131, GlobalStrings).
--   WoW.actions[slot] = { kind = "spell" | "macro" | "item", id, sub, text }
--     a macro slot as measured on 71309 (#159): { kind = "macro", id = <its spell ID>,
--     sub = "spell", text = <the macro's name> } (GetActionText); with no `sub`, the
--     API's documented shape, id = the macro's index
--   WoW.macros[id] = { name, spell }      WoW.known[spellID] = true
--     (GetMacroIndexByName finds an index by name)
--   WoW.overrides[id] = otherID           WoW.spells[id] = { name, icon }
--   WoW.pages = { vehicle, override, temp, extra, multicast }  (pages)
--   WoW.multiBars[page] = true            stance bars: slots 73-120
-- Calls are recorded (PickupSpell, PlaceAction). WoW.pickupSpellFails: the
-- pickup does nothing; WoW.placeForbidden: PlaceAction raises
-- ADDON_ACTION_FORBIDDEN and does nothing; WoW.placeHook(slot): runs instead
-- of the swap when it returns true (a test's own outcome).
--------------------------------------------------------------------------------

WoW.actions, WoW.macros, WoW.known, WoW.overrides, WoW.spells = {}, {}, {}, {}, {}
WoW.pages = { vehicle = 16, temp = 17, override = 18, extra = 19, multicast = 11 }
WoW.multiBars = { [13] = true, [14] = true, [15] = true }
NUM_ACTIONBAR_PAGES = 6
RANK = "Rank"
function HasAction(slot) return WoW.actions[slot] ~= nil end
function GetActionInfo(slot)
    local a = WoW.actions[slot]
    if a then return a.kind, a.id, a.sub end
end
function GetActionText(slot)
    local a = WoW.actions[slot]
    if a then return a.text end
end
function GetMacroIndexByName(name)
    -- The first of that name, account macros before character ones.
    local first
    for id, m in pairs(WoW.macros) do if m.name == name and (not first or id < first) then first = id end end
    return first or 0
end
function GetMacroSpell(id) return WoW.macros[id] and WoW.macros[id].spell end
function GetMacroInfo(id)
    local m = WoW.macros[id]
    if m then return m.name, 134400, m.body or "" end
end
-- GetMacroBody and GetNumMacros (the 70959 dump's functions and _G walk):
-- WoW.macros[id].body; the counts from WoW.macros, account indices up to
-- Constants.MacroConsts.MAX_ACCOUNT_MACROS (120, MacroConstantsDocumentation.lua:10),
-- character ones after it.
function GetMacroBody(id) return WoW.macros[id] and WoW.macros[id].body end
function GetNumMacros()
    local acc, char = 0, 0
    for id in pairs(WoW.macros) do
        if id <= 120 then acc = math.max(acc, id) else char = math.max(char, id - 120) end
    end
    return acc, char
end
Constants = Constants or {}
Constants.MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 18 }

-- Click Casting (#156; the 70959 dump's C_ClickBindings and InClickBindingMode, Enum.ClickBindingType from
-- ClickBindingsConstantsDocumentation.lua, InClickBindingMode from
-- Blizzard_ClickBindingUI_Bootstrap.lua). WoW.clickProfile: the profile, a list of
-- { type, actionID, button, modifiers }; GetProfileInfo returns a fresh copy (fields as
-- set, secrets included). WoW.clickMode: InClickBindingMode's answer (nil by default, as
-- before the frame loads; "throw" raises). WoW.clickSet: "throw" raises, "ignore" keeps the
-- old profile; SetProfileByInfo records { "SetProfileByInfo", copy }.
Enum.ClickBindingType = { None = 0, Spell = 1, Macro = 2, Interaction = 3, PetAction = 4 }
WoW.clickProfile = {}
C_ClickBindings = {
    GetProfileInfo = function()
        if WoW.clickProfile == "throw" then error("profile") end
        if issecretvalue(WoW.clickProfile) then return WoW.clickProfile end
        local out = {}
        for i, b in ipairs(WoW.clickProfile) do
            if type(b) == "table" then
                out[i] = { type = b.type, actionID = b.actionID, button = b.button, modifiers = b.modifiers }
            else
                out[i] = b
            end
        end
        return out
    end,
    SetProfileByInfo = function(info)
        local copy = {}
        for i, b in ipairs(info) do
            copy[i] = { type = b.type, actionID = b.actionID, button = b.button, modifiers = b.modifiers }
        end
        call("SetProfileByInfo", copy)
        if WoW.clickSet == "throw" then error("set") end
        if WoW.clickSet ~= "ignore" then WoW.clickProfile = copy end
    end,
}
function InClickBindingMode()
    if WoW.clickMode == "throw" then error("mode") end
    return WoW.clickMode
end
function IsPlayerSpell(id) return WoW.known[id] == true end
function IsTradeskillTrainer() return WoW.tradeTrainer == true end
function MultiActionBar_GetBarForPage(page) return WoW.multiBars[page] and {} or nil end
C_SpellBook = { IsSpellKnown = function(id) return WoW.known[id] == true end }
C_Spell = {
    GetSpellName = function(id) return (WoW.spells[id] and WoW.spells[id].name) or ("Spell" .. id) end,
    GetSpellTexture = function(id) return (WoW.spells[id] and WoW.spells[id].icon) or 136000 end,
    GetOverrideSpell = function(id) return WoW.overrides[id] or id end,
    PickupSpell = function(id)
        call("PickupSpell", id)
        if WoW.pickupSpellFails then return end
        WoW.cursor = { kind = "spell", id = id }
    end,
}
function PlaceAction(slot)
    call("PlaceAction", slot)
    if WoW.placeForbidden then
        WoW.fire("ADDON_ACTION_FORBIDDEN", "GlassPearls", "PlaceAction()")
        return
    end
    if WoW.placeHook and WoW.placeHook(slot) then return end
    local c = WoW.cursor
    if not c then return end
    local old = WoW.actions[slot]
    WoW.actions[slot] = { kind = c.kind or "item", id = c.id }
    WoW.cursor = old and { kind = old.kind, id = old.id } or nil
end
C_ActionBar = {
    GetVehicleBarIndex = function() return WoW.pages.vehicle end,
    GetOverrideBarIndex = function() return WoW.pages.override end,
    GetTempShapeshiftBarIndex = function() return WoW.pages.temp end,
    GetExtraBarIndex = function() return WoW.pages.extra end,
    GetMultiCastBarIndex = function() return WoW.pages.multicast end,
    GetBonusBarIndex = function() return WoW.bonusBar or 0 end,
    GetBonusBarIndexForSlot = function(slot)
        if slot >= 73 and slot <= 120 then return math.ceil((slot - 72) / 12) end
    end,
}
function Methods.SetSpellByID(t, id) t._lines = { "spell:" .. tostring(id) } end

--------------------------------------------------------------------------------
-- A merchant, for "Sell junk & repair" (#15). In the 70532 dump: GetMoney,
-- IsShiftKeyDown, IsInGuild, C_Item.CanBeRefunded / IsBound / GetItemGUID,
-- C_Container.UseContainerItem documented; GetNumBuybackItems,
-- GetBuybackItemLink, GetBuybackItemInfo, CanMerchantRepair, GetRepairAllCost,
-- RepairAllItems, CanGuildBankRepair, GetGuildInfoText in its _G walk.
-- ItemLocation:CreateFromBagAndSlot is Blizzard_ObjectAPI's; the buyback page
-- holds 12 (MerchantFrame.lua:2); GetBuybackItemInfo's 4th return is the
-- quantity (MerchantFrame.lua:556).
--   WoW.openMerchant({ repairs = true }) / WoW.closeMerchant();
--     WoW.merchantGone(): the merchant gone with no MERCHANT_CLOSED (audit #61)
--   WoW.money (copper); WoW.buyback = { { link, count } } (oldest first; the
--     newest is the highest index, as Blizzard's buyback button reads it)
--   a bag stack's own fields: refundable, bound, guid
--   WoW.repairCost; WoW.guild = { member, mayRepair, info, allowance }
--   WoW.merchantRefuses = errorType: UseContainerItem raises that UI error
--     and sells nothing; WoW.salesAsync: a sale waits for WoW.applySales(),
--     and its slot reads locked meanwhile (the client locks a stack with a
--     pending action); WoW.repairSilent: RepairAllItems does nothing
--   UseContainerItem with no merchant open USES the item on the client (eats,
--     equips, opens it): recorded in WoW.usedItems as { bag, slot, id }
--   a stack's `tradeTimer = true` (#209): UseContainerItem at a merchant puts
--     it on the cursor and fires MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL(link)
--     (SynchronousEvent in ItemDocumentation.lua) at once, or WoW.tradeDelay
--     seconds later; nothing sells. Blizzard's popup answers with
--     SellCursorItem() (sells the cursor's stack) or ClearCursor()
--     (GameDialogDefs.lua:2213); both are in the 70959 _G walk.
-- RepairAllItems(true) pays from the guild allowance and takes the rest from
-- the player when it can (Blizzard's guild repair tooltip, MerchantFrame.xml:345).
--------------------------------------------------------------------------------

WoW.money, WoW.buyback, WoW.repairCost, WoW.merchant = 0, {}, 0, nil
WoW.guild = { member = false, mayRepair = false, info = "", allowance = 0 }
WoW.pendingSales, WoW.usedItems = {}, {}
ERR_VENDOR_DOESNT_BUY = "The merchant doesn't want that item."
ERR_TOO_MUCH_GOLD = "You have too much gold."
WoW.errorNames[51] = "ERR_VENDOR_DOESNT_BUY"
WoW.errorNames[52] = "ERR_TOO_MUCH_GOLD"
function GetMoney() return WoW.money end
function IsShiftKeyDown() return WoW.shift == true end
function IsInGuild() return WoW.guild.member == true end
function CanGuildBankRepair() return WoW.guild.mayRepair == true end
function GetGuildInfoText() return WoW.guild.info end
ItemLocation = { CreateFromBagAndSlot = function(self, bag, slot) return { bag = bag, slot = slot } end }
local function stackAt(loc)
    local b = loc and WoW.bags[loc.bag]
    return b and b.items[loc.slot]
end
local guidCounter = 0
function C_Item.GetItemGUID(loc)
    local s = stackAt(loc)
    if not s then return nil end
    if not s.guid then guidCounter = guidCounter + 1; s.guid = "Item-0-" .. guidCounter end
    return s.guid
end
function C_Item.CanBeRefunded(loc) local s = stackAt(loc); return s ~= nil and s.refundable == true end
function C_Item.IsBound(loc) local s = stackAt(loc); return s ~= nil and s.bound == true end
function GetNumBuybackItems() return #WoW.buyback end
function GetBuybackItemLink(i) return WoW.buyback[i] and WoW.buyback[i].link end
function GetBuybackItemInfo(i)
    local e = WoW.buyback[i]
    if e then return "name", 134400, 1, e.count, -1, true, false end
end
function WoW.openMerchant(m)
    WoW.merchant = m or { repairs = true }
    WoW.fire("MERCHANT_SHOW")
end
function WoW.closeMerchant()
    WoW.merchant = nil
    WoW.fire("MERCHANT_CLOSED")
end
function WoW.merchantGone() WoW.merchant = nil end
local function sell(bag, slot)
    local b = WoW.bags[bag]
    local s = b and b.items[slot]
    if not s then return end
    local it = WoW.items[s.id] or {}
    b.items[slot] = nil
    table.insert(WoW.buyback, { link = itemLink(s.id), count = s.count or 1 })
    if #WoW.buyback > 12 then table.remove(WoW.buyback, 1) end
    WoW.money = WoW.money + (it.price or 0) * (s.count or 1)
    WoW.fire("PLAYER_MONEY")
    WoW.fire("BAG_UPDATE_DELAYED")
end
function C_Container.UseContainerItem(bag, slot)
    call("UseContainerItem", bag, slot)
    local s = WoW.bags[bag] and WoW.bags[bag].items[slot]
    if not WoW.merchant then
        -- No merchant: the client uses the item instead.
        table.insert(WoW.usedItems, { bag = bag, slot = slot, id = s and s.id })
        return
    end
    if WoW.merchantRefuses then
        WoW.fire("UI_ERROR_MESSAGE", WoW.merchantRefuses, rawget(_G, WoW.errorNames[WoW.merchantRefuses]) or "?")
        return
    end
    if s and s.tradeTimer then
        WoW.cursor = { bag = bag, slot = slot, id = s.id }
        local link = itemLink(s.id)
        if WoW.tradeDelay then
            C_Timer.After(WoW.tradeDelay, function() WoW.fire("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", link) end)
        else
            WoW.fire("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", link)
        end
        return
    end
    if WoW.salesAsync then
        if s then s.pendingSale = true end
        table.insert(WoW.pendingSales, { bag, slot })
    else
        sell(bag, slot)
    end
end
-- The popup's Accept: sells the stack on the cursor.
function SellCursorItem()
    call("SellCursorItem")
    local c = WoW.cursor
    if not (c and c.bag and WoW.merchant) then return end
    WoW.cursor = nil
    sell(c.bag, c.slot)
end
function WoW.applySales()
    local pending = WoW.pendingSales
    WoW.pendingSales = {}
    for _, p in ipairs(pending) do sell(p[1], p[2]) end
end
function CanMerchantRepair() return WoW.merchant ~= nil and WoW.merchant.repairs == true end
function GetRepairAllCost() return WoW.repairCost, WoW.repairCost > 0 end
function RepairAllItems(guild)
    call("RepairAllItems", guild == true)
    if WoW.repairSilent or WoW.repairCost <= 0 then return end
    local cost = WoW.repairCost
    if guild then
        local paid = math.min(cost, WoW.guild.allowance)
        WoW.guild.allowance = WoW.guild.allowance - paid
        cost = cost - paid
    end
    if cost > 0 and WoW.money >= cost then
        WoW.money = WoW.money - cost
        cost = 0
        WoW.fire("PLAYER_MONEY")
    end
    WoW.repairCost = cost
    WoW.fire("UPDATE_INVENTORY_DURABILITY")
end

--------------------------------------------------------------------------------
-- The merchant's goods, for the restock pearl (#14). In the 70532 dump:
-- C_MerchantFrame.GetItemInfo (MerchantItemInfo, MerchantFrameDocumentation.lua:126)
-- and C_AddOns.IsAddOnLoaded documented; GetMerchantNumItems,
-- GetMerchantItemID, GetMerchantItemMaxStack, BuyMerchantItem and
-- GetInventoryItemID in its _G walk. ERR_NOT_ENOUGH_MONEY is Blizzard's
-- global string. Blizzard's "buy multiple" reads price per pack of
-- stackCount and buys in items (MerchantFrame.lua:713).
--   WoW.goods = { { id, price, pack, stock = -1, maxStack, purchasable,
--                   usable, extended, currencyID } }  (a field may be a WoW.Secret)
--   BuyMerchantItem(i, n): n items into the bags (partial stacks first, then
--     empty slots of a matching family, then general ones), price * n / pack
--     taken, PLAYER_MONEY and BAG_UPDATE_DELAYED. WoW.buysAsync: waits for
--     WoW.applyBuys(); WoW.buyRefuses = errorType: that UI error, nothing
--     bought; WoW.buyShort = k: k fewer items arrive. Calls in WoW.calls.
--   WoW.equipped[slot] = itemID; WoW.loadedAddOns[name] = true
--------------------------------------------------------------------------------

WoW.goods, WoW.equipped, WoW.loadedAddOns, WoW.pendingBuys = {}, {}, {}, {}
ERR_NOT_ENOUGH_MONEY = "You don't have enough money."
WoW.errorNames[53] = "ERR_NOT_ENOUGH_MONEY"
C_AddOns.IsAddOnLoaded = function(name)
    local loaded = WoW.loadedAddOns[name] == true
    return loaded, loaded
end
function GetInventoryItemID(unit, slot) if unit == "player" then return WoW.equipped[slot] end end
function GetMerchantNumItems() return WoW.merchant and #WoW.goods or 0 end
function GetMerchantItemID(i) local g = WoW.merchant and WoW.goods[i]; return g and g.id end
function GetMerchantItemMaxStack(i) local g = WoW.goods[i]; return g and (g.maxStack or 20) end
C_MerchantFrame = {}
function C_MerchantFrame.GetItemInfo(i)
    local g = WoW.merchant and WoW.goods[i]
    if not g then return nil end
    local function default(v, d) if v == nil then return d end return v end
    return { name = "item " .. g.id, texture = 134400, price = g.price, stackCount = g.pack or 1,
             numAvailable = g.stock or -1, isPurchasable = default(g.purchasable, true),
             isUsable = default(g.usable, true), hasExtendedCost = g.extended == true,
             currencyID = g.currencyID, isQuestStartItem = false }
end
local function receive(id, n)
    local it = WoW.items[id] or {}
    local max = it.maxStack or 20
    for bag = 0, 4 do
        local b = WoW.bags[bag]
        for _, st in pairs(b and b.items or {}) do
            if n > 0 and st.id == id and st.count < max then
                local k = math.min(n, max - st.count)
                st.count, n = st.count + k, n - k
            end
        end
    end
    for pass = 1, 2 do
        for bag = 0, 4 do
            local b = WoW.bags[bag]
            local fam = b and (b.family or 0) or 0
            local fits = b and ((pass == 1 and fam ~= 0 and it.family and bit.band(fam, it.family) ~= 0)
                or (pass == 2 and fam == 0))
            for slot = 1, fits and b.size or 0 do
                if n > 0 and not b.items[slot] then
                    local k = math.min(n, max)
                    b.items[slot], n = { id = id, count = k }, n - k
                end
            end
        end
    end
end
local function buy(i, n)
    local g = WoW.goods[i]
    receive(g.id, n - (WoW.buyShort or 0))
    WoW.money = WoW.money - g.price * n / (g.pack or 1)
    WoW.fire("PLAYER_MONEY")
    WoW.fire("BAG_UPDATE_DELAYED")
end
function BuyMerchantItem(i, n)
    n = n or ((WoW.goods[i] or {}).pack or 1)
    call("BuyMerchantItem", i, n)
    if not (WoW.merchant and WoW.goods[i]) then return end
    if WoW.buyRefuses then
        WoW.fire("UI_ERROR_MESSAGE", WoW.buyRefuses, rawget(_G, WoW.errorNames[WoW.buyRefuses]) or "?")
        return
    end
    if WoW.buysAsync then table.insert(WoW.pendingBuys, { i, n }) else buy(i, n) end
end
function WoW.applyBuys()
    local pending = WoW.pendingBuys
    WoW.pendingBuys = {}
    for _, b in ipairs(pending) do buy(b[1], b[2]) end
end

--------------------------------------------------------------------------------
-- Player auras and the client's aura sounds, for the fixate alert (#17). In
-- the 70532 dump: C_UnitAuras.GetPlayerAuraBySpellID / AddAuraSound /
-- RemoveAuraSound, C_Secrets.ShouldSpellAuraBeSecret / ShouldAurasBeSecret /
-- GetSpellAuraSecrecy, Frame:RegisterUnitEvent, PlaySound;
-- Enum.UnitAuraSoundTrigger (UnitAuraConstantsDocumentation.lua:6) and
-- UnitAuraSoundInfo (UnitConstantsDocumentation.lua:43) from Blizzard's docs.
--   WoW.auras[spellID] = { expirationTime, duration, icon } (or a WoW.Secret)
--   WoW.spellAuraSecret[spellID] = true | WoW.Secret(...)  (default plain false)
--   WoW.aurasRestricted: ShouldAurasBeSecret() is true
--   WoW.auraSoundBlocked: AddAuraSound calls made under an addon restriction
--   (WoW.restrictions, below; the client raises ADDON_ACTION_BLOCKED)
--   WoW.auraSoundRefused: AddAuraSound returns nothing; WoW.auraSounds lists
--   the registered ones { trigger, info }; WoW.soundsPlayed what PlaySound got
-- GetAuraDataBySpellName throws: a name lookup is never what these pearls use.
--------------------------------------------------------------------------------

WoW.auras, WoW.spellAuraSecret, WoW.auraSounds, WoW.soundsPlayed = {}, {}, {}, {}
Enum.UnitAuraSoundTrigger = { Added = 0, ApplicationsIncreased = 1, Removed = 2 }
SOUNDKIT = { RAID_WARNING = 8959 }
-- WoW.soundRefused[kit] = true: willPlay false, nothing played (a newer kit the
-- client lacks: the porting guide's "Not every Retail sound kit exists"; #149).
WoW.soundRefused = {}
function PlaySound(kit, channel)
    if WoW.soundRefused[kit] then return false end
    table.insert(WoW.soundsPlayed, { kit, channel })
    return true
end
-- PlaySoundFile (70532 dump), for the world buff sounds (#104): recorded in
-- WoW.soundsPlayed as { path, channel }, like PlaySound.
function PlaySoundFile(path, channel) table.insert(WoW.soundsPlayed, { path, channel }) return true end
local auraSoundID = 0
C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id) return WoW.auras[id] end,
    GetAuraDataBySpellName = function() error("looked up by name", 2) end,
    AddAuraSound = function(trigger, info)
        -- HasRestrictions (#203): blocked while an addon restriction is on, as
        -- measured at a reload inside a dungeon (71346): counted, nothing back.
        for _, s in pairs(WoW.restrictions) do
            if s ~= 0 then WoW.auraSoundBlocked = WoW.auraSoundBlocked + 1; return nil end
        end
        if WoW.auraSoundRefused then return nil end
        auraSoundID = auraSoundID + 1
        WoW.auraSounds[auraSoundID] = { trigger = trigger, info = info }
        return auraSoundID
    end,
    RemoveAuraSound = function(id) WoW.auraSounds[id] = nil end,
}
C_Secrets = {
    ShouldAurasBeSecret = function() return WoW.aurasRestricted == true end,
    ShouldSpellAuraBeSecret = function(id)
        local v = WoW.spellAuraSecret[id]
        if v == nil then return false end
        return v
    end,
    GetSpellAuraSecrecy = function(id) return WoW.spellAuraSecret[id] == true and 2 or 0 end,
}
-- The client's addon restrictions (#203), read through the
-- C_RestrictedActions stub of low-rank buffs' block (below), with the
-- ADDON_RESTRICTION_STATE_CHANGED event (the 71346 dump).
--   WoW.restrictions[type] = a state (default 0, Inactive), WoW.Secret(...),
--   or "throw" for a read that raises.
--   WoW.setRestriction(type, state): sets it and fires the event, as the client
--   does: before a restriction becomes active (it reads Activating inside the
--   event), after it is deactivated (it reads Inactive inside it).
WoW.restrictions, WoW.auraSoundBlocked = {}, 0
function WoW.setRestriction(t, s)
    if s == 2 then
        WoW.restrictions[t] = 1
        WoW.fire("ADDON_RESTRICTION_STATE_CHANGED", t, 1)
        WoW.restrictions[t] = 2
    else
        WoW.restrictions[t] = s
        WoW.fire("ADDON_RESTRICTION_STATE_CHANGED", t, s)
    end
end
function Methods.RegisterUnitEvent(w, e, ...)
    if not WoW.KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. e .. "\"", 2) end
    w._events[e] = true
    w._units = w._units or {}
    w._units[e] = { ... }
    return true
end

--------------------------------------------------------------------------------
-- The character panel's stats, for "Uncrushable" (#19). In the 70532 dump:
-- UnitDefenseSkill, GetDodgeChance, GetParryChance, GetBlockChance,
-- GetCombatRatingBonus, C_PaperDollInfo.OffhandHasShield. Blizzard's Camelot
-- paper doll: CharacterStatsPaneScrollBox (CharacterFrame.xml:463),
-- PaperDollFrame_UpdateStats (PaperDollFrame.lua:2403), CR_DEFENSE_SKILL = 2
-- (PaperDollFrame.lua:5); MISS / STAT_DODGE / ... are GlobalStrings.
--   WoW.stats = { defense = { base, mod }, dodge, parry, block, shield, rating }
--------------------------------------------------------------------------------

WoW.stats = { defense = { 300, 0 }, dodge = 5, parry = 5, block = 5, shield = false, rating = 0 }
CR_DEFENSE_SKILL = 2
MISS, STAT_DODGE, STAT_PARRY, STAT_BLOCK, DEFENSE = "Miss", "Dodge", "Parry", "Block", "Defense"
function UnitDefenseSkill(unit) return WoW.stats.defense[1], WoW.stats.defense[2] end
function GetDodgeChance() return WoW.stats.dodge end
function GetParryChance() return WoW.stats.parry end
function GetBlockChance() return WoW.stats.block end
function GetCombatRatingBonus() return WoW.stats.rating end
C_PaperDollInfo = { OffhandHasShield = function() return WoW.stats.shield end }
CharacterStatsPaneScrollBox = newWidget("Frame", UIParent, "CharacterStatsPaneScrollBox")
CharacterStatsPaneScrollBox._shown = false
WoW.statsUpdates = 0
function PaperDollFrame_UpdateStats() WoW.statsUpdates = WoW.statsUpdates + 1 end
function Methods.AddDoubleLine(t, l, r) table.insert(t._lines, tostring(l) .. "|" .. tostring(r)) end

--------------------------------------------------------------------------------
-- Buff alerts (#21): Blizzard's proc overlay and other units' names. In the
-- 70532 dump: C_SpellActivationOverlay.IsSpellOverlayed,
-- SPELL_ACTIVATION_OVERLAY_SHOW(spellID, ...) / _HIDE(optional spellID).
--   WoW.overlayed[spellID] = true; WoW.unitNames[unit] = "name" (or a secret)
--------------------------------------------------------------------------------

WoW.overlayed, WoW.unitNames = {}, {}
C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return WoW.overlayed[id] == true end }
local playerUnitName = UnitName
function UnitName(unit)
    if WoW.unitNames[unit] ~= nil then return WoW.unitNames[unit] end
    return playerUnitName(unit)
end

--------------------------------------------------------------------------------
-- Training, for the training reminder (#27). In the 70532 dump: UnitRace,
-- C_SpellBook.IsSpellInSpellBook, C_ClassTalents.GetActiveConfigID,
-- C_Traits.GetConfigInfo / GetTreeCurrencyInfo,
-- C_SpecializationInfo.GetActiveSpecGroup documented; TooltipDataProcessor in
-- its _G walk (Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua:199).
-- Enum.TooltipDataType.Spell = 1 and Enum.SpellBookSpellBank.Player = 0 are
-- Blizzard's (TooltipInfoSharedDocumentation.lua:97,
-- SpellBookConstantsDocumentation.lua:42).
--   WoW.player.raceID; WoW.knownSecret[id] = true: every known-spell read of
--   id answers a secret; WoW.talentPoints = n | nil (unreadable) | a secret;
--   WoW.specGroup = 1; WoW.tooltipPostCalls[type] = { fn, ... }
--------------------------------------------------------------------------------

WoW.player.raceID = 1
WoW.knownSecret, WoW.specGroup, WoW.tooltipPostCalls = {}, 1, {}
function UnitRace(unit) if unit == "player" then return "Human", "Human", WoW.player.raceID end end
local function knownRead(id, v)
    if WoW.knownSecret[id] then return WoW.Secret("known") end
    return v
end
local plainIsPlayerSpell = IsPlayerSpell
function IsPlayerSpell(id) return knownRead(id, plainIsPlayerSpell(id)) end
local plainIsSpellKnown = C_SpellBook.IsSpellKnown
C_SpellBook.IsSpellKnown = function(id) return knownRead(id, plainIsSpellKnown(id)) end
C_SpellBook.IsSpellInSpellBook = function(id) return knownRead(id, WoW.known[id] == true) end
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2 }
C_ClassTalents = { GetActiveConfigID = function() return 88388 end }
C_Traits = {
    GetConfigInfo = function(cfg) return { ID = cfg, type = 1, name = "Talents", treeIDs = { 1114 } } end,
    GetTreeCurrencyInfo = function(cfg, tree)
        if WoW.talentPoints == nil then return {} end
        return { { traitCurrencyID = 3820, quantity = WoW.talentPoints, spent = 0 } }
    end,
}
C_SpecializationInfo = { GetActiveSpecGroup = function() return WoW.specGroup end }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn)
    WoW.tooltipPostCalls[kind] = WoW.tooltipPostCalls[kind] or {}
    table.insert(WoW.tooltipPostCalls[kind], fn)
end }
-- A spell tooltip as the client builds it: SetSpellByID, then the post calls.
function WoW.spellTooltip(id)
    GameTooltip:SetOwner(UIParent)
    GameTooltip:SetSpellByID(id)
    for _, fn in ipairs(WoW.tooltipPostCalls[Enum.TooltipDataType.Spell] or {}) do
        fn(GameTooltip, { type = Enum.TooltipDataType.Spell, id = id, lines = {} })
    end
    return table.concat(GameTooltip._lines, "\n")
end

--------------------------------------------------------------------------------
-- The raid mark wheel (#34). In the 70532 dump: UnitExists, UnitIsUnit,
-- CanBeRaidTarget, GetRaidTargetIndex, SetRaidTarget, IsInRaid,
-- UnitIsGroupLeader, UnitIsGroupAssistant, GetCursorPosition documented;
-- GetCVarBool, GetBindingKey in its _G walk; Menu (7 functions) in its
-- namespace list; Line:SetStartPoint / SetEndPoint / SetThickness,
-- Texture:SetRotation, Region:GetEffectiveScale / GetCenter,
-- Button:RegisterForClicks in its widget methods.
-- Blizzard's code, modelled: SecureActionButton_OnClick
-- (Blizzard_FrameXML/SecureTemplates.lua:802) and its raidtarget action
-- (:582); Menu.ModifyMenu (Blizzard_Menu/Menu.lua:2723), which calls a new
-- modifier at once, synchronously, with the description last generated for
-- the tag, open or not.
--   WoW.units[token] = { id = "A", guid = "Creature-1" | a secret, markable = false | a secret }
--     ("player" exists by default); WoW.unitIsUnitSecret: every UnitIsUnit answers a secret
--   WoW.marks[id] = 1..8; WoW.marksSecret: GetRaidTargetIndex answers a secret for a marked unit
--   WoW.raidCalls = { { token, index } } (from the secure action only);
--   WoW.forbidden: SetRaidTarget called from anything else (ADDON_ACTION_FORBIDDEN)
--   WoW.mouse = { x, y } (GetCursorPosition, pixels); WoW.uiScale (effective scale)
--   WoW.cvars[name] = true; WoW.group = { raid, leader, assistant }; WoW.bindings[action] = key
--   WoW.click(button, mouseButton, down, isKeyPress): PreClick, OnClick, PostClick
--   WoW.openMenu(which, contextData) -> the description; WoW.menuButton(d, text) -> its responder
--------------------------------------------------------------------------------

WoW.units, WoW.marks, WoW.raidCalls, WoW.forbidden = {}, {}, {}, {}
WoW.mouse, WoW.cvars, WoW.bindings = { x = 0, y = 0 }, {}, {}
WoW.group = { raid = false, leader = false, assistant = false }
WoW.menuModifiers, WoW.menuCache = {}, {}

local function unitOf(token)
    if WoW.units[token] then return WoW.units[token] end
    if token == "player" then return { id = "me", guid = WoW.playerGUID } end
end
function UnitExists(token) return unitOf(token) ~= nil end
function UnitIsUnit(a, b)
    if WoW.unitIsUnitSecret then return WoW.Secret("UnitIsUnit") end
    local ua, ub = unitOf(a), unitOf(b)
    return ua ~= nil and ub ~= nil and ua.id == ub.id
end
local playerOnlyGUID = UnitGUID
function UnitGUID(token)
    if WoW.units[token] then return WoW.units[token].guid end
    return playerOnlyGUID(token)
end
function CanBeRaidTarget(token)
    local u = unitOf(token)
    if not u then return false end
    if u.markable == nil then return true end
    return u.markable
end
function GetRaidTargetIndex(token)
    local u = unitOf(token)
    local m = u and WoW.marks[u.id]
    if m and WoW.marksSecret then return WoW.Secret("GetRaidTargetIndex") end
    return m
end
-- Protected (porting guide): only Blizzard's secure action may call it.
function SetRaidTarget(token, index)
    if not WoW.inSecureAction then
        table.insert(WoW.forbidden, "SetRaidTarget")
        WoW.fire("ADDON_ACTION_FORBIDDEN", "GlassPearls", "SetRaidTarget()")
        return
    end
    table.insert(WoW.raidCalls, { token, index })
    local u = unitOf(token)
    if u then WoW.marks[u.id] = (index ~= 0) and index or nil end
end
function IsInRaid() return WoW.group.raid == true end
function UnitIsGroupLeader(u) return u == "player" and WoW.group.leader == true end
function UnitIsGroupAssistant(u) return u == "player" and WoW.group.assistant == true end
function GetCursorPosition() return WoW.mouse.x, WoW.mouse.y end
function GetCVarBool(name) return WoW.cvars[name] == true end
function GetBindingKey(action) return WoW.bindings[action] end
function Methods.GetEffectiveScale(w) return WoW.uiScale or 1 end
function Methods.RegisterForClicks(b, ...) b._registeredClicks = { ... } end
function Methods.SetRotation(t, r) t._rotation = r end
function Methods.CreateLine(w) return addRegion(w, newWidget("Line", w)) end
function Methods.SetStartPoint(l, ...) l._start = { ... } end
function Methods.SetEndPoint(l, ...) l._end = { ... } end
-- A frame placed by SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y) is centred there.
function Methods.GetCenter(w)
    local p = w._points[#w._points]
    if p and p[1] == "CENTER" and p[2] == UIParent and p[3] == "BOTTOMLEFT" then return p[4], p[5] end
end

-- SecureActionButton_OnClick: exactly one edge acts. A real mouse press
-- (isKeyPress false, isSecureAction true) always acts on the release.
WoW.secureActions = {}
function WoW.secureActionClick(self, inputButton, down, isKeyPress, isSecureAction)
    local isSecureMousePress = not isKeyPress and isSecureAction
    local pressAndHold = self:GetAttribute("pressAndHoldAction")
    local useOnKeyDown = self:GetAttribute("useOnKeyDown")
    if useOnKeyDown == nil then useOnKeyDown = GetCVarBool("ActionButtonUseKeyDown") end
    useOnKeyDown = not isSecureMousePress and (useOnKeyDown or pressAndHold)
    local clickAction = (down and useOnKeyDown) or (not down and not useOnKeyDown)
    local release = (not down) and (pressAndHold or GetCVarBool("ActionButtonUseKeyHeldSpell"))
    local kind
    if clickAction then kind = self:GetAttribute("type")
    elseif release then kind = self:GetAttribute("typerelease") end
    if kind ~= nil then
        table.insert(WoW.secureActions, { kind = kind, down = down })
        WoW.secureAction(self, kind)
    end
    -- OnActionButtonClick (SecureTemplates.lua:772): after the action, on the
    -- acting edge, whatever the action was (none included), a spell awaiting
    -- an item takes the button's target-bag / target-slot.
    if clickAction and (SpellCanTargetItem() or SpellCanTargetItemID()) then
        local bag, slot = self:GetAttribute("target-bag"), self:GetAttribute("target-slot")
        if slot and bag then C_Container.UseContainerItem(bag, slot) end
    end
end

-- The secure actions modelled: raidtarget (SecureTemplates.lua:582) and
-- spell (:396, by ID).
function WoW.secureAction(self, kind)
    if kind == "spell" then
        WoW.inSecureAction = true
        CastSpellByID(tonumber(self:GetAttribute("spell")), self:GetAttribute("unit"))
        WoW.inSecureAction = false
        return
    end
    if kind ~= "raidtarget" then return end
    local unit = self:GetAttribute("unit") or "target"
    local marker = tonumber(self:GetAttribute("marker")) or 1
    local action = self:GetAttribute("action") or "toggle"
    WoW.inSecureAction = true
    if action == "clear" then
        SetRaidTarget(unit, 0)
    elseif action == "toggle" then
        if GetRaidTargetIndex(unit) == marker then SetRaidTarget(unit, 0) else SetRaidTarget(unit, marker) end
    elseif action == "set" then
        if GetRaidTargetIndex(unit) ~= marker then SetRaidTarget(unit, marker) end
    end
    WoW.inSecureAction = false
end

-- One edge of a click on a shown button: PreClick, OnClick, PostClick. A
-- mouse press by default; isKeyPress for a key bound to it.
function WoW.click(b, mouseButton, down, isKeyPress)
    if not Methods.IsVisible(b) then return false end
    local s = b._scripts
    if s.PreClick then s.PreClick(b, mouseButton, down) end
    if s.OnClick then s.OnClick(b, mouseButton, down, isKeyPress == true, isKeyPress ~= true) end
    if s.PostClick then s.PostClick(b, mouseButton, down) end
    return true
end

local function newDescription(owner, contextData)
    local d = { owner = owner, contextData = contextData, elements = {} }
    function d:CreateTitle(text) table.insert(self.elements, { kind = "title", text = text }) end
    function d:CreateDivider() table.insert(self.elements, { kind = "divider" }) end
    function d:CreateButton(text, fn)
        local e = { kind = "button", text = text, fn = fn }
        table.insert(self.elements, e)
        return e
    end
    return d
end
Menu = {
    ModifyMenu = function(tag, fn)
        local cached = WoW.menuCache[tag]
        if cached then fn(cached.owner, cached, cached.contextData) end
        WoW.menuModifiers[tag] = WoW.menuModifiers[tag] or {}
        local entry = { fn = fn }
        table.insert(WoW.menuModifiers[tag], entry)
        return { Unregister = function() entry.dead = true end }
    end,
}
-- Blizzard building a unit's menu (UnitPopupShared.lua:110): its title, then the modifiers.
function WoW.openMenu(which, contextData)
    local tag = "MENU_UNIT_" .. which
    local d = newDescription(UIParent, contextData)
    d:CreateTitle(which)
    WoW.menuCache[tag] = d
    for _, e in ipairs(WoW.menuModifiers[tag] or {}) do
        if not e.dead then e.fn(d.owner, d, contextData) end
    end
    return d
end
function WoW.menuButton(d, text)
    for _, e in ipairs(d.elements) do
        if e.kind == "button" and e.text == text then return e.fn end
    end
end

--------------------------------------------------------------------------------
-- Auto gossip (#47). In the 70532 dump: C_GossipInfo.GetOptions,
-- GetNumAvailableQuests, GetNumActiveQuests, ForceGossip, SelectOption,
-- SelectOptionByIndex documented; GetFileIDFromPath documented; GossipFrame
-- and ScrollUtil in its namespace list; the GOSSIP_* events. Blizzard's code,
-- modelled: GossipFrameSharedMixin:HandleShow's own lone pick
-- (Blizzard_UIPanels_Game/Shared/GossipFrameShared.lua:191), its option
-- buttons (GossipOptionButtonMixin: SetID(orderIndex), OnClick ->
-- SelectOptionByIndex(self:GetID()), :67-99) pooled in
-- GossipFrame.GreetingPanel.ScrollBox (Mainline/GossipFrame.xml:62), whose
-- frames carry GetElementData (ScrollBoxListView.lua:90) and which tells
-- ScrollUtil.AddInitializedFrameCallback's callbacks of each initialized
-- frame (ScrollUtil.lua:21); Enum.GossipOptionStatus and
-- Enum.PlayerInteractionType from Blizzard's generated docs.
--   WoW.openGossip{ options = { { id, index, status, icon, override, only, name, flags } },
--                   available, active, force, textureKit, npc = false, blizzardFirst, visible }
--     -> Blizzard's lone pick and frame, and GOSSIP_SHOW, in either order
--   WoW.refreshGossip(options), WoW.closeGossip(continuing), WoW.scrollGossip() (frames made later)
--   WoW.playerPicks(orderIndex): a click on that option's button (PreClick, OnClick, the select)
--   WoW.gossipSelects = { { fn, arg, text, confirmed } }; WoW.gossipOnSelect(fn, arg): runs inside a
--     select (synchronous events); WoW.gossipSelectThrows; WoW.fileIDs[path] = id
--------------------------------------------------------------------------------

WoW.gossip, WoW.gossipSelects, WoW.fileIDs = nil, {}, {}
Enum.GossipOptionStatus = { Available = 0, Unavailable = 1, Locked = 2, AlreadyComplete = 3 }
Enum.PlayerInteractionType = { None = 0, TradePartner = 1, Item = 2, Gossip = 3, QuestGiver = 4, Merchant = 5,
    TaxiNode = 6, Trainer = 7, Banker = 8, AlliedRaceDetailsGiver = 9, GuildBanker = 10, Registrar = 11, Vendor = 12,
    PetitionVendor = 13, GuildTabardVendor = 14, TalentMaster = 15, SpecializationMaster = 16, MailInfo = 17,
    SpiritHealer = 18, AreaSpiritHealer = 19, Binder = 20, Auctioneer = 21, StableMaster = 22, BattleMaster = 23 }
GOSSIP_BUTTON_TYPE_OPTION = 3
function GetFileIDFromPath(path) return WoW.fileIDs[path] end
function Methods.SetID(w, id) w._id = id end
function Methods.GetID(w) return w._id or 0 end
function Methods.GetLeft(w) return w._left end
function Methods.GetRight(w) return w._right end   -- SimpleScriptRegionAPI (the bags-full side, #129)
function Methods.GetTop(w) return w._top end
function Methods.GetBottom(w) return w._bottom end   -- SimpleScriptRegionAPI (group finder locations' side, #165)
-- WowTestKit #96: FontString:GetStringWidth (in the 70959 dump) is in the kit after our pin, as 6 px per
-- character of the widest line; the same here until the pin moves (group finder locations' columns, #165).
if not Methods.GetStringWidth then
    function Methods.GetStringWidth(fs)
        local widest = 0
        for line in (tostring(fs._text or "") .. "\n"):gmatch("([^\n]*)\n") do widest = math.max(widest, #line) end
        return widest * 6
    end
end

local function gossipOptions()
    local g = WoW.gossip
    local out = {}
    for _, o in ipairs(g and g.options or {}) do
        out[#out + 1] = { gossipOptionID = o.id, orderIndex = o.index, status = o.status or 0, icon = o.icon,
            overrideIconID = o.override, selectOptionWhenOnlyOption = o.only == true, name = o.name, flags = o.flags or 0,
            rewards = {} }
    end
    return out
end
local function gossipSelect(fn, arg, text, confirmed)
    if WoW.gossipSelectThrows then error("select refused") end
    table.insert(WoW.gossipSelects, { fn = fn, arg = arg, text = text, confirmed = confirmed })
    if WoW.gossipOnSelect then WoW.gossipOnSelect(fn, arg) end
end
C_GossipInfo = {
    GetOptions = function() return WoW.gossipOptionsSecret and WoW.Secret("GetOptions") or gossipOptions() end,
    GetNumAvailableQuests = function() return WoW.gossip and WoW.gossip.available or 0 end,
    GetNumActiveQuests = function() return WoW.gossip and WoW.gossip.active or 0 end,
    ForceGossip = function() return WoW.gossip ~= nil and WoW.gossip.force == true end,
    SelectOption = function(id, text, confirmed) gossipSelect("SelectOption", id, text, confirmed) end,
    SelectOptionByIndex = function(index, text, confirmed) gossipSelect("SelectOptionByIndex", index, text, confirmed) end,
}

-- GossipFrame.GreetingPanel.ScrollBox: a pool of option buttons.
local scrollBox = newWidget("Frame", UIParent)
scrollBox._frames, scrollBox._callbacks = {}, {}
GossipFrame = newWidget("Frame", UIParent, "GossipFrame")
GossipFrame.GreetingPanel = newWidget("Frame", GossipFrame)
GossipFrame.GreetingPanel.ScrollBox = scrollBox
WoW.gossipScrollBox = scrollBox
function scrollBox:ForEachFrame(fn)
    for _, frame in ipairs(self._frames) do
        if frame._shown then
            local r = fn(frame, frame:GetElementData())
            if r then return r end
        end
    end
end
ScrollUtil = { AddInitializedFrameCallback = function(sb, callback, owner, iterateExisting)
    if iterateExisting then sb:ForEachFrame(callback) end
    table.insert(sb._callbacks, { fn = callback, owner = owner })
end }
-- Blizzard laying out a page's buttons: `count` of its options get a frame
-- (pooled), each initialized and told to the callbacks.
local function layout(count)
    local opts = WoW.gossip and WoW.gossip.options or {}
    for _, frame in ipairs(scrollBox._frames) do frame._shown = false end
    for i = 1, math.min(count, #opts) do
        local frame = scrollBox._frames[i]
        if not frame then
            frame = newWidget("Button", scrollBox)
            frame._scripts.OnClick = function(self) C_GossipInfo.SelectOptionByIndex(self:GetID()) end
            scrollBox._frames[i] = frame
        end
        local data = { buttonType = GOSSIP_BUTTON_TYPE_OPTION, info = opts[i] }
        frame.GetElementData = function() return data end
        frame:SetID(opts[i].index or 0)
        frame._shown = true
        for _, cb in ipairs(scrollBox._callbacks) do cb.fn(cb.owner, frame, data) end
    end
end
-- HandleShow: Blizzard's own lone pick, else the frame.
local function blizzardShow()
    local g = WoW.gossip
    local opts = g.options
    if (g.available or 0) == 0 and (g.active or 0) == 0 and #opts == 1 and not g.force and opts[1].only then
        C_GossipInfo.SelectOptionByIndex(opts[1].index)
        return
    end
    GossipFrame._shown = true
    layout(g.visible or #opts)
end
function WoW.openGossip(spec)
    WoW.gossip = spec
    spec.options = spec.options or {}
    if spec.npc ~= false then
        WoW.units.npc = WoW.units.npc or { id = "NPC", guid = "Creature-0-1-2-3-4567-0000ABCD" }
    else
        WoW.units.npc = nil
    end
    if spec.blizzardFirst then
        blizzardShow()
        WoW.fire("GOSSIP_SHOW", spec.textureKit)
    else
        WoW.fire("GOSSIP_SHOW", spec.textureKit)
        blizzardShow()
    end
end
function WoW.refreshGossip(options)
    WoW.gossip.options = options
    layout(#options)
    WoW.fire("GOSSIP_OPTIONS_REFRESHED")
end
function WoW.scrollGossip() layout(#(WoW.gossip and WoW.gossip.options or {})) end
function WoW.closeGossip(continuing)
    WoW.gossip = nil
    GossipFrame._shown = false
    for _, frame in ipairs(scrollBox._frames) do frame._shown = false end
    WoW.fire("GOSSIP_CLOSED", continuing)
end
-- A click on the shown button of option `orderIndex`.
function WoW.playerPicks(orderIndex)
    for _, frame in ipairs(scrollBox._frames) do
        if frame._shown and frame:GetID() == orderIndex then
            local s = frame._scripts
            if s.PreClick then s.PreClick(frame, "LeftButton", false) end
            s.OnClick(frame, "LeftButton", false)
            return true
        end
    end
    return false
end


--------------------------------------------------------------------------------
-- Faster loot (#36). In the 70532 dump: GetLootThreshold, IsInGroup,
-- IsModifiedClick (its _G walk), C_PartyInfo.GetLootMethod (documented,
-- three returns); Enum.LootMethod from LootConstantsDocumentation.lua:7.
--   WoW.group.party = true (IsInGroup); WoW.lootMethod (an Enum.LootMethod value, or a secret);
--   WoW.lootThreshold; WoW.modified[action] = true (IsModifiedClick)
--------------------------------------------------------------------------------

Enum.LootMethod = { Freeforall = 0, Roundrobin = 1, Masterlooter = 2, Group = 3, Needbeforegreed = 4, Personal = 5 }
WoW.lootMethod, WoW.lootThreshold, WoW.modified = 0, 2, {}
function IsInGroup() return WoW.group.party == true or WoW.group.raid == true end
function GetLootThreshold() return WoW.lootThreshold end
function IsModifiedClick(action) return WoW.modified[action] == true end
C_PartyInfo = C_PartyInfo or {}
function C_PartyInfo.GetLootMethod() return WoW.lootMethod, nil, nil end

--------------------------------------------------------------------------------
-- Low-rank buffs (#42). In the 70532 dump: UnitLevel, UnitClass,
-- UnitIsPlayer, UnitIsDeadOrGhost, IsInInstance, UnitInParty, UnitInRaid
-- (an index), UnitIsInMyGuild, C_FriendList.IsFriend(guid),
-- C_ChatInfo.SendChatMessage / InChatMessagingLockdown,
-- C_RestrictedActions.GetAddOnRestrictionState documented; GetUnitName in its
-- _G walk (UnitFrame.lua:1094: on Camelot the first name and the surname,
-- NameUtil.lua:4); Enum.AddOnRestrictionType / State from
-- RestrictedActionsConstantsDocumentation.lua:6-31.
--   WoW.unitLevels[unit], WoW.unitClasses[unit] = classFile, WoW.players[unit] = true
--   WoW.fullNames[unit] (GetUnitName); WoW.dead; WoW.inInstance
--   WoW.partyMembers[unit] = true, WoW.raidIndex[unit] = n, WoW.guildMembers[unit] = true,
--   WoW.friends[guid] = true
--   WoW.sentChat = { { msg, chatType, lang, target } }; WoW.chatSendThrows; WoW.chatLockdown;
--   WoW.chatRestriction (an Enum.AddOnRestrictionState value; default Inactive)
--   WoW.auraReads[spellID]: GetPlayerAuraBySpellID calls, counted per ID
-- Each value may be set to a WoW.Secret(...) to model a secret answer.
--------------------------------------------------------------------------------

WoW.unitLevels, WoW.unitClasses, WoW.players, WoW.fullNames = {}, {}, {}, {}
WoW.partyMembers, WoW.raidIndex, WoW.guildMembers, WoW.friends, WoW.sentChat = {}, {}, {}, {}, {}
WoW.auraReads = {}
Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 }
Enum.AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 }

local playerAuraRead = C_UnitAuras.GetPlayerAuraBySpellID
C_UnitAuras.GetPlayerAuraBySpellID = function(id)
    WoW.auraReads[id] = (WoW.auraReads[id] or 0) + 1
    return playerAuraRead(id)
end
local playerLevel = UnitLevel
function UnitLevel(unit)
    if WoW.unitLevels[unit] ~= nil then return WoW.unitLevels[unit] end
    return playerLevel(unit)
end
local playerClass = UnitClass
function UnitClass(unit)
    local c = WoW.unitClasses[unit]
    if c ~= nil then return "Class", c, 1 end
    return playerClass(unit)
end
function UnitIsPlayer(unit)
    if unit == "player" then return true end
    local v = WoW.players[unit]
    if v == nil then return false end
    return v
end
function GetUnitName(unit, showServer)
    local v = WoW.fullNames[unit]
    if v ~= nil then return v end
    return (UnitName(unit))
end
function UnitIsDeadOrGhost(unit) return unit == "player" and WoW.dead == true end
function IsInInstance()
    if WoW.inInstance == nil then return false, "none" end
    return WoW.inInstance, "party"
end
function UnitInParty(unit)
    local v = WoW.partyMembers[unit]
    if v == nil then return false end
    return v
end
function UnitInRaid(unit) return WoW.raidIndex[unit] end
function UnitIsInMyGuild(unit)
    local v = WoW.guildMembers[unit]
    if v == nil then return false end
    return v
end
C_FriendList = { IsFriend = function(guid)
    local v = WoW.friends[guid]
    if v == nil then return false end
    return v
end }
C_ChatInfo.SendChatMessage = function(msg, chatType, lang, target)
    if WoW.chatSendThrows then error("chat refused") end
    table.insert(WoW.sentChat, { msg = msg, chatType = chatType, lang = lang, target = target })
end
C_ChatInfo.InChatMessagingLockdown = function()
    if WoW.chatLockdown == nil then return false end
    return WoW.chatLockdown
end
-- Also any type's state from WoW.restrictions (#203, the aura sounds' block).
C_RestrictedActions = { GetAddOnRestrictionState = function(kind)
    local s = WoW.restrictions[kind]
    if s == "throw" then error("restriction state unreadable", 2) end
    if s ~= nil then return s end
    if kind ~= Enum.AddOnRestrictionType.Chat then return Enum.AddOnRestrictionState.Inactive end
    if WoW.chatRestriction == nil then return Enum.AddOnRestrictionState.Inactive end
    return WoW.chatRestriction
end }

--------------------------------------------------------------------------------
-- Instance gear reminders (#43). In the 70532 dump: GetInstanceInfo,
-- C_Reputation.GetFactionDataByID (a FactionData struct,
-- ReputationInfoDocumentation.lua:341: reaction 1-8), C_Item.GetItemCount
-- (carried and worn; includeBank adds the character bank,
-- ItemDocumentation.lua:451).
--   WoW.instance = { name, type, id }  (default: the continent outdoors, as
--     the client answers: "none", porting guide)
--   WoW.factions[id] = { name, reaction } (or a WoW.Secret)
--   WoW.itemCounts[id] = { bags = n, bank = n } (either may be a WoW.Secret;
--     the item worn in WoW.equipped counts too); WoW.itemCountThrows[id]
-- Each may be set to a WoW.Secret(...) to model a secret answer.
--------------------------------------------------------------------------------

WoW.factions, WoW.itemCounts, WoW.itemCountThrows = {}, {}, {}
function GetInstanceInfo()
    local i = WoW.instance or { name = "Eastern Kingdoms", type = "none", id = 0 }
    return i.name, i.type, 0, "", 5, 0, false, i.id, 5, nil, false
end
C_Reputation = { GetFactionDataByID = function(id)
    local f = WoW.factions[id]
    if type(f) ~= "table" then return f end
    return { factionID = id, name = f.name, description = "", reaction = f.reaction, currentStanding = 0,
        atWarWith = false, isHeader = false }
end }
function C_Item.GetItemCount(x, includeBank)
    local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
    if WoW.itemCountThrows[id] then error("item count refused") end
    local c = WoW.itemCounts[id] or {}
    local bags, bank = c.bags or 0, c.bank or 0
    if issecretvalue(bags) then return bags end
    if includeBank and issecretvalue(bank) then return bank end
    local n = bags
    for _, worn in pairs(WoW.equipped) do if worn == id then n = n + 1 end end
    if includeBank then n = n + bank end
    return n
end

--------------------------------------------------------------------------------
-- Hunter pet care (#38). In the 70532 dump: C_PetInfo.GetPetHappiness /
-- CanPetEatItem, UnitIsDead, UnitOnTaxi, IsMounted, UnitIsFeignDeath,
-- UnitIsPossessed, HasFullControl, C_Spell.IsSpellUsable,
-- C_Container.GetContainerItemID / UseContainerItem documented; HasPetUI,
-- GetPetActionInfo, SpellIsTargeting, SpellCanTargetItem(ID), CastSpellByID,
-- ContainerFrameCombinedBags in its _G walk. Blizzard's: PET_HAPPINESS1-3
-- (GlobalStrings, PetHappiness.lua:12), NUM_PET_ACTION_SLOTS
-- (PetActionBar.lua:1), ContainerFrameContainer and its ContainerFrames
-- (Mainline/ContainerFrame.xml:229-231), ContainerFrameMixin:UpdateItems
-- (:1191) over EnumerateValidItems (:575), ContainerFrameItemButtonMixin
-- :GetBagID (:1830).
--   WoW.pet = { dead, hunter (default true), happiness, level, guid, possessed } or nil
--     (no pet); any field may be a WoW.Secret; WoW.petExistsSecret
--   WoW.petBar[i] = { name, texture, isToken, isActive } (GetPetActionInfo);
--     WoW.petBarThrows
--   WoW.edible[itemID] = true | false | a secret (CanPetEatItem)
--   WoW.onTaxi, WoW.mounted, WoW.feign, WoW.fullControl (default true)
--   WoW.spellUsable[id] = false (C_Spell.IsSpellUsable; default usable)
--   WoW.spellTargeting = "item" | "unit" | nil: a spell awaiting its target
--   WoW.feedNoTarget: CastSpellByID(6991) doesn't enter item targeting
--   WoW.fed = { { bag, slot, id } }: UseContainerItem while targeting an item
--   WoW.containerFrames[i], ContainerFrameCombinedBags: Blizzard's bag frames;
--     WoW.showBag(frame, bag, size) fills and shows one and runs its UpdateItems
--------------------------------------------------------------------------------

WoW.petBar, WoW.edible, WoW.spellUsable, WoW.fed = {}, {}, {}, {}
PET_HAPPINESS1, PET_HAPPINESS2, PET_HAPPINESS3 = "Unhappy", "Content", "Happy"
NUM_PET_ACTION_SLOTS = 10

local unitExistsBefore = UnitExists
function UnitExists(token)
    if token == "pet" then
        if WoW.petExistsSecret then return WoW.Secret("UnitExists pet") end
        if WoW.pet then return true end
    end
    return unitExistsBefore(token)
end
function UnitIsDead(unit)
    if unit == "pet" then
        if not WoW.pet or WoW.pet.dead == nil then return false end
        return WoW.pet.dead
    end
    return unit == "player" and WoW.dead == true
end
local unitGUIDBefore = UnitGUID
function UnitGUID(token)
    if token == "pet" then return WoW.pet and WoW.pet.guid end
    return unitGUIDBefore(token)
end
local unitLevelBefore = UnitLevel
function UnitLevel(unit)
    if unit == "pet" then return WoW.pet and WoW.pet.level end
    return unitLevelBefore(unit)
end
function HasPetUI()
    if not WoW.pet then return false, false end
    if WoW.pet.hunter == nil then return true, true end
    return true, WoW.pet.hunter
end
C_PetInfo = {
    GetPetHappiness = function()
        if WoW.pet then return WoW.pet.happiness, 0, 0 end
    end,
    CanPetEatItem = function(id)
        local v = WoW.edible[id]
        if v == nil then return false end
        return v
    end,
}
function GetPetActionInfo(i)
    if WoW.petBarThrows then error("pet bar refused") end
    local s = WoW.petBar[i]
    if s then return s.name, s.texture, s.isToken, s.isActive, false, false, nil end
end
function UnitOnTaxi(unit) if unit ~= "player" or WoW.onTaxi == nil then return false end return WoW.onTaxi end
function IsMounted() if WoW.mounted == nil then return false end return WoW.mounted end
function UnitIsFeignDeath(unit) if unit ~= "player" or WoW.feign == nil then return false end return WoW.feign end
function UnitIsPossessed(unit)
    if unit == "pet" and WoW.pet and WoW.pet.possessed ~= nil then return WoW.pet.possessed end
    return false
end
function HasFullControl() if WoW.fullControl == nil then return true end return WoW.fullControl end
C_Spell.IsSpellUsable = function(id)
    local v = WoW.spellUsable[id]
    if v == nil then return true, false end
    return v, false
end
function SpellIsTargeting() return WoW.spellTargeting ~= nil end
function SpellCanTargetItem() return WoW.spellTargeting == "item" end
function SpellCanTargetItemID() return false end
-- Protected: only from a secure action. Feed Pet (6991) waits for an item.
function CastSpellByID(id, unit)
    call("CastSpellByID", id, unit)
    if not WoW.inSecureAction then
        table.insert(WoW.forbidden, "CastSpellByID")
        WoW.fire("ADDON_ACTION_FORBIDDEN", "GlassPearls", "CastSpellByID()")
        return
    end
    if WoW.spellUsable[id] == false then return end   -- the cast fails
    if id == 6991 and not WoW.feedNoTarget then WoW.spellTargeting = "item" end
end
function C_Container.GetContainerItemID(bag, slot)
    local b = WoW.bags[bag]
    local s = b and b.items[slot]
    return s and s.id
end
-- Using an item while a spell awaits one targets it; otherwise the
-- merchant's use (selling) above.
local useAtMerchant = C_Container.UseContainerItem
function C_Container.UseContainerItem(bag, slot)
    if WoW.spellTargeting ~= "item" then return useAtMerchant(bag, slot) end
    local b = WoW.bags[bag]
    local s = b and b.items[slot]
    call("UseContainerItem", bag, slot)
    table.insert(WoW.fed, { bag = bag, slot = slot, id = s and s.id })
    WoW.spellTargeting = nil
end

-- Blizzard's bag frames: buttons with GetBagID / GetID, a frame whose
-- UpdateItems walks its valid buttons (reading them, as Blizzard's does).
local function newBagButton(frame)
    local b = CreateFrame("Button", nil, frame)
    b.GetBagID = function(self) return self._bag end   -- the mixin's method
    return b
end
local function newBagFrame(name)
    local f = CreateFrame("Frame", name, UIParent)
    f._shown = false
    f.Items, f._size = {}, 0
    f.GetBagSize = function(self) return self._size end
    f.EnumerateValidItems = function(self)
        local i = 0
        return function()
            i = i + 1
            if i <= self._size then return i, self.Items[i] end
        end
    end
    f.UpdateItems = function(self)
        for _, b in self:EnumerateValidItems() do C_Container.GetContainerItemInfo(b:GetBagID(), b:GetID()) end
    end
    return f
end
ContainerFrameContainer = CreateFrame("Frame", "ContainerFrameContainer", UIParent)
ContainerFrameContainer.ContainerFrames = {}
for i = 1, 6 do ContainerFrameContainer.ContainerFrames[i] = newBagFrame("ContainerFrame" .. i) end
WoW.containerFrames = ContainerFrameContainer.ContainerFrames
ContainerFrameCombinedBags = newBagFrame("ContainerFrameCombinedBags")
-- Show `frame` holding `slots` ({ { bag, slot }, ... }, pooled buttons reused
-- in order), then run its UpdateItems as Blizzard does on open.
function WoW.showBag(frame, slots)
    for i, s in ipairs(slots) do
        local b = frame.Items[i] or newBagButton(frame)
        frame.Items[i] = b
        b._bag = s[1]
        b:SetID(s[2])
    end
    frame._size = #slots
    frame:Show()
    frame:UpdateItems()
end

--------------------------------------------------------------------------------
-- Social automation (#37). In the 70532 dump: C_SummonInfo.ConfirmSummon /
-- GetSummonConfirmTimeLeft / GetSummonConfirmAreaName, PlayerCanTeleport,
-- UnitAffectingCombat, AcceptResurrect, ResurrectGetOfferer,
-- ResurrectHasSickness, GetCorpseRecoveryDelay, C_GameRules.IsHardcoreActive,
-- C_BattleNet.GetAccountInfoByGUID documented; CancelDuel, AcceptGroup,
-- WillAcceptInviteRemoveQueues, IsGuildMember (SocialQueue.lua:204, with a
-- GUID) in its _G walk; StaticPopup_Visible is Blizzard's (StaticPopup.lua:179:
-- the dialog's name, or nil).
--   WoW.popups[which] = true: Blizzard's popup `which` is shown (WoW.popupThrows)
--   WoW.summon = { left, area }; WoW.canTeleport (default true); WoW.unitCombat[unit] = true
--   WoW.resOffer = { offerer, sickness, delay }; WoW.hardcore
--   WoW.bnetFriends[guid], WoW.guildGUIDs[guid] = true; WoW.queueRemoval
--   WoW.socialCalls = { "ConfirmSummon" | "HideSummonPopup" | "AcceptResurrect" | "CancelDuel" | "AcceptGroup", ... }
-- Each value may be set to a WoW.Secret(...) to model a secret answer.
--------------------------------------------------------------------------------

WoW.popups, WoW.unitCombat, WoW.bnetFriends, WoW.guildGUIDs, WoW.socialCalls = {}, {}, {}, {}, {}
local function social(name) table.insert(WoW.socialCalls, name) end
function StaticPopup_Visible(which)
    if WoW.popupThrows then error("popup read refused") end
    local v = WoW.popups[which]
    if v == true then return "StaticPopup1", {} end
    if v ~= nil and v ~= false then return v end          -- a secret
    return nil
end
-- The summon popup's close (#171): StaticPopup_Hide (StaticPopup.lua:450) and
-- StaticPopup_ForEachShownDialog (:187, fn(dialog) per shown dialog, `which` its
-- field) are Blizzard's. Only CONFIRM_SUMMON and PARTY_INVITE (#186) may ever be
-- hidden: any other `which` fails the test with check() before raising, so a
-- pcall that swallows the error still leaves the failure counted. PARTY_INVITE's
-- OnHide runs DeclineGroup() when its own Accept wasn't clicked
-- (GameDialogDefs.lua:1325); after the join that keeps the group (measured 71309),
-- before it the stub refuses the invite (the pending join dropped).
--   WoW.popupHides = { which, ... }; WoW.popupHideThrows
--   WoW.joinDelay: AcceptGroup joins the group (WoW.group.party) that many seconds
--     later (default 0.2: measured 0.07-0.27 s), false never; WoW.joinGen, bumped by
--     a test's reset, keeps an earlier test's join from landing in a later one
--   WoW.shownDialogs = { which | WoW.Secret(...), ... }: the enumeration, apart
--     from StaticPopup_Visible (default: every true entry of WoW.popups);
--     WoW.shownDialogsThrow
--   WoW.onConfirmSummon: run inside ConfirmSummon (state changed during the call)
WoW.popupHides = {}
function StaticPopup_Hide(which)
    if which ~= "CONFIRM_SUMMON" and which ~= "PARTY_INVITE" then
        check(false, "StaticPopup_Hide(" .. tostring(which) .. "): only the summon and invite popups may be hidden")
        error("forbidden hide")
    end
    table.insert(WoW.popupHides, which)
    social(which == "CONFIRM_SUMMON" and "HideSummonPopup" or "HideInvitePopup")
    if WoW.popupHideThrows then error("hide refused") end
    local was = WoW.popups[which]
    WoW.popups[which] = nil
    if which == "PARTY_INVITE" and was then                  -- its OnHide's DeclineGroup()
        social("DeclineGroup")
        -- Before the join it refuses the invite: the pending join never lands.
        if WoW.group.party ~= true then WoW.joinGen = WoW.joinGen + 1 end
    end
end
function StaticPopup_ForEachShownDialog(fn)
    if WoW.shownDialogsThrow then error("popup list refused") end
    local list = WoW.shownDialogs
    if not list then
        list = {}
        for which, v in pairs(WoW.popups) do if v == true then list[#list + 1] = which end end
    end
    for _, which in ipairs(list) do fn({ which = which }) end
end
C_SummonInfo = {
    GetSummonConfirmTimeLeft = function() return WoW.summon and WoW.summon.left or 0 end,
    GetSummonConfirmAreaName = function() return WoW.summon and WoW.summon.area or "" end,
    ConfirmSummon = function()
        social("ConfirmSummon")
        if WoW.onConfirmSummon then WoW.onConfirmSummon() end
    end,
    CancelSummon = function() social("CancelSummon") end,
}
function PlayerCanTeleport()
    if WoW.canTeleport == nil then return true end
    return WoW.canTeleport
end
function UnitAffectingCombat(unit)
    local v = WoW.unitCombat[unit]
    if v == nil then return false end
    return v
end
function AcceptResurrect() social("AcceptResurrect") end
function ResurrectGetOfferer() return WoW.resOffer and WoW.resOffer.offerer or nil end
function ResurrectHasSickness()
    if not WoW.resOffer or WoW.resOffer.sickness == nil then return false end
    return WoW.resOffer.sickness
end
function GetCorpseRecoveryDelay() return WoW.resOffer and WoW.resOffer.delay or 0 end
C_GameRules = { IsHardcoreActive = function()
    if WoW.hardcore == nil then return false end
    return WoW.hardcore
end }
C_BattleNet.GetAccountInfoByGUID = function(guid)
    local v = WoW.bnetFriends[guid]
    if v == true then return { accountName = "Friend#1234", bnetAccountID = 1, isFriend = true } end
    return v
end
function IsGuildMember(guid)
    local v = WoW.guildGUIDs[guid]
    if v == nil then return false end
    return v
end
function CancelDuel() social("CancelDuel") end
WoW.joinGen = 0
function AcceptGroup()
    social("AcceptGroup")
    if WoW.joinDelay == false then return end
    local gen = WoW.joinGen
    C_Timer.After(WoW.joinDelay or 0.2, function()
        if WoW.joinGen == gen then WoW.group.party = true end
    end)
end
function WillAcceptInviteRemoveQueues()
    if WoW.queueRemoval == nil then return false end
    return WoW.queueRemoval
end

--------------------------------------------------------------------------------
-- Easy delete (#40). In the 70532 dump: DELETE_ITEM_CONFIRM(itemName,
-- qualityID, bonding, questWarn, itemGUID), C_Cursor.GetCursorItem,
-- C_Item.GetItemLinkByGUID documented. Blizzard's: StaticPopup_FindVisible
-- (StaticPopup.lua:156), the DELETE_GOOD_ITEM dialog's edit box and its
-- EditBoxOnTextChanged -> StaticPopup_StandardConfirmationTextHandler
-- (GameDialogDefs.lua:572, StaticPopup.lua:140), DELETE_ITEM_CONFIRM_STRING
-- (GlobalStrings), InputUtil.IsGamepadUIEnabled.
--   WoW.showDeleteDialog(which, guid) -> the dialog (its data and fields read-only: a
--     write is an error); dialog.editBox:GetText(); dialog.yes (Button1 enabled);
--     dialog:IsShown() until WoW.hideDialog(which)
--   WoW.gamepad; WoW.itemLinks[guid] = "|cff...|h[...]|h|r" (GetItemLinkByGUID)
--------------------------------------------------------------------------------

DELETE_ITEM_CONFIRM_STRING = "DELETE"
WoW.dialogs, WoW.itemLinks = {}, {}
InputUtil = { IsGamepadUIEnabled = function()
    if WoW.gamepad == nil then return false end
    return WoW.gamepad
end }
C_Cursor = { GetCursorItem = function()
    local c = WoW.cursor
    if c and c.kind == nil and c.bag then return { bag = c.bag, slot = c.slot } end
    return nil
end }
C_Item.GetItemLinkByGUID = function(guid) return WoW.itemLinks[guid] end
local function readOnly(t, label)
    return setmetatable({}, { __index = t, __newindex = function(_, k) error(label .. ": wrote " .. tostring(k)) end })
end
function WoW.showDeleteDialog(which, guid)
    local state = { text = "", yes = false, shown = true }
    local box = { GetText = function() return state.text end }
    function box:SetText(text)
        state.text = text
        state.yes = text == DELETE_ITEM_CONFIRM_STRING      -- Blizzard's confirmation handler
    end
    local d = { which = which, data = readOnly({ itemGUID = guid }, "dialog data") }
    function d:GetEditBox() return box end
    function d:GetButton1() return { IsEnabled = function() return state.yes end } end
    function d:IsShown() return state.shown end
    d.state = state
    WoW.dialogs[which] = readOnly(d, "dialog")
    return WoW.dialogs[which]
end
-- The popup closed (Yes, No, Esc): no longer shown or found.
function WoW.hideDialog(which)
    local d = WoW.dialogs[which]
    if d then d.state.shown = false end
    WoW.dialogs[which] = nil
end
function StaticPopup_FindVisible(which)
    if WoW.popupThrows then error("popup read refused") end
    return WoW.dialogs[which]
end

--------------------------------------------------------------------------------
-- Quest loot sparkle (#44). In the 70532 dump: C_CVar.GetCVar(name) -> optional
-- string, C_CVar.SetCVar(name, value) -> success (nil on a failed precondition,
-- CVarDocumentation.lua), CVAR_UPDATE(eventName, value), GX_RESTARTED.
--   WoW.cvarValues[name] = "2" (nil: unknown to the client; a WoW.Secret)
--   WoW.cvarRefuse[name] = false | "nil" | "throw" | "throwRead"; WoW.cvarSets = { { name, value } };
--   WoW.cvarReads counts GetCVar calls
--   WoW.cvarEventsLater: CVAR_UPDATE queued in WoW.cvarQueue instead of fired inside SetCVar
--------------------------------------------------------------------------------

WoW.cvarValues, WoW.cvarRefuse, WoW.cvarSets, WoW.cvarQueue = {}, {}, {}, {}
C_CVar = C_CVar or {}
WoW.cvarReads = 0
C_CVar.GetCVar = function(name)
    WoW.cvarReads = WoW.cvarReads + 1
    if WoW.cvarRefuse[name] == "throwRead" then error("read refused") end
    return WoW.cvarValues[name]
end
C_CVar.SetCVar = function(name, value)
    local r = WoW.cvarRefuse[name]
    if r == "throw" then error("set refused") end
    if r == false then return false end
    if r == "nil" then return nil end
    WoW.cvarValues[name] = value
    table.insert(WoW.cvarSets, { name, value })
    if WoW.cvarEventsLater then
        table.insert(WoW.cvarQueue, { name, value })
    else
        WoW.fire("CVAR_UPDATE", name, value)
    end
    return true
end

--------------------------------------------------------------------------------
-- Trade summary (#45). In the 70532 dump: TRADE_SHOW / _UPDATE / _MONEY_CHANGED /
-- _PLAYER_ITEM_CHANGED / _TARGET_ITEM_CHANGED / _ACCEPT_UPDATE / _CLOSED,
-- UI_INFO_MESSAGE(errorType, message), PLAYER_MONEY; GetPlayerTradeMoney,
-- GetTargetTradeMoney, GetTradePlayerItemInfo / Link, GetTradeTargetItemInfo /
-- Link in its _G walk (TradeFrame.lua:100: name, texture, numItems, ...).
-- ERR_TRADE_COMPLETE is GlobalStrings'; its message index is ours (WoW.TRADE_COMPLETE).
--   WoW.trade = { mine = { money, items = { [slot] = { link, count } | "secret" } }, theirs = { ... } };
--   the partner is GetUnitName("NPC") (WoW.fullNames.NPC)
--------------------------------------------------------------------------------

ERR_TRADE_COMPLETE = "Trade complete."
WoW.TRADE_COMPLETE = 230
WoW.errorNames[WoW.TRADE_COMPLETE] = "ERR_TRADE_COMPLETE"
local function tradeSide(which) return WoW.trade and WoW.trade[which] or { items = {} } end
local function tradeItem(which, i)
    local it = tradeSide(which).items[i]
    if it == "secret" then return WoW.Secret("trade item"), nil, WoW.Secret("count") end
    if it then return "Item", 134400, it.count == "secret" and WoW.Secret("count") or it.count end
    return nil
end
local function tradeLink(which, i)
    local it = tradeSide(which).items[i]
    return type(it) == "table" and it.link or nil
end
function GetTradePlayerItemInfo(i) return tradeItem("mine", i) end
function GetTradeTargetItemInfo(i) return tradeItem("theirs", i) end
function GetTradePlayerItemLink(i) return tradeLink("mine", i) end
function GetTradeTargetItemLink(i) return tradeLink("theirs", i) end
function GetPlayerTradeMoney() return tradeSide("mine").money or 0 end
function GetTargetTradeMoney() return tradeSide("theirs").money or 0 end

--------------------------------------------------------------------------------
-- Train all (#39). In the 70532 dump: C_Trainer.GetTrainerType (Enum.TrainerType:
-- General 0, TalentsObsolete 1, Tradeskills 2, Pet 3, TrainerConstantsDocumentation.lua),
-- C_TooltipInfo.GetTrainerService, TRAINER_SHOW / _UPDATE / _CLOSED, SPELLS_CHANGED
-- documented; GetNumTrainerServices, GetTrainerServiceInfo (name, serviceType, ...,
-- Blizzard_TrainerUI.lua:484), GetTrainerServiceCost (moneyCost, isProfession, :708),
-- BuyTrainerService in its _G walk (IsTradeskillTrainer is the spell ranks block's: WoW.tradeTrainer).
-- ClassTrainerFrame and
-- ClassTrainerTrainButton are Blizzard_TrainerUI's (load on demand: WoW.loadTrainerUI()).
--   WoW.trainer = { type = 0, services = { { id, kind = "available", cost,
--     profession = false, tipType = 1, name } } } (any field may be a WoW.Secret)
--   WoW.trainSettle = "sync" (default: money, known spell, row and events inside the buy) |
--     "manual" (WoW.trainPending = the bought service; the test settles it: WoW.settleTrain(what)) |
--     "silent" (settled inside the buy, no event)
--   WoW.trainRefuses = true: BuyTrainerService throws; WoW.bought = { id, ... }
--------------------------------------------------------------------------------

WoW.bought = {}
Enum.TrainerType = { General = 0, TalentsObsolete = 1, Tradeskills = 2, Pet = 3 }
local function services() return WoW.trainer and WoW.trainer.services or {} end
C_Trainer = { GetTrainerType = function() return WoW.trainer and WoW.trainer.type end }
function GetNumTrainerServices() return #services() end
function GetTrainerServiceInfo(i)
    local s = services()[i]
    if s then return s.name or "Spell", s.kind or "available", 136243, 1, "", "Class" end
end
function GetTrainerServiceCost(i)
    local s = services()[i]
    if s then
        local prof = s.profession
        if prof == nil then prof = false end
        return s.cost, prof
    end
end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetTrainerService = function(i)
    local s = services()[i]
    if not s then return nil end
    if s.tip == "secret" then return WoW.Secret("tooltip") end
    return { type = s.tipType == nil and Enum.TooltipDataType.Spell or s.tipType, id = s.id, lines = {} }
end
-- What a purchase changes; each part on its own so tests can order them.
function WoW.settleTrain(what, s)
    s = s or WoW.trainPending
    if what == "money" then
        WoW.money = WoW.money - s.cost
        WoW.fire("PLAYER_MONEY")
    elseif what == "known" then
        WoW.known[s.id] = true
        WoW.fire("SPELLS_CHANGED")
    elseif what == "row" then
        s.kind = "used"
        WoW.fire("TRAINER_UPDATE")
    end
end
function BuyTrainerService(i)
    if WoW.trainRefuses then error("not now") end
    local s = services()[i]
    if not s then return end
    table.insert(WoW.bought, s.id)
    WoW.trainPending = s
    if WoW.trainSettle == "silent" then              -- settled, but no event says so
        WoW.money, WoW.known[s.id], s.kind = WoW.money - s.cost, true, "used"
    elseif WoW.trainSettle ~= "manual" then
        WoW.settleTrain("money", s)
        WoW.settleTrain("known", s)
        WoW.settleTrain("row", s)
    end
end
function WoW.loadTrainerUI()
    ClassTrainerFrame = CreateFrame("Frame", "ClassTrainerFrame", UIParent)
    ClassTrainerTrainButton = CreateFrame("Button", "ClassTrainerTrainButton", ClassTrainerFrame,
        "MagicButtonTemplate")
    WoW.fire("ADDON_LOADED", "Blizzard_TrainerUI")
end

-- Blizzard_PlayerSpells (load on demand): PlayerSpellsFrame and its spellbook
-- child (Camelot/Blizzard_PlayerSpellsFrame.xml:52, parentKey SpellBookFrame,
-- frameLevel 100), for the low spell ranks' button (#162). Loaded once a session.
function WoW.loadPlayerSpells()
    if WoW.loadedAddOns.Blizzard_PlayerSpells then return end
    PlayerSpellsFrame = CreateFrame("Frame", "PlayerSpellsFrame", UIParent)
    PlayerSpellsFrame.SpellBookFrame = CreateFrame("Frame", nil, PlayerSpellsFrame)
    PlayerSpellsFrame.SpellBookFrame:SetFrameLevel(100)
    WoW.loadedAddOns.Blizzard_PlayerSpells = true
    WoW.fire("ADDON_LOADED", "Blizzard_PlayerSpells")
end

function WoW.calledCount(name)
    local n = 0
    for _, c in ipairs(WoW.calls) do if c[1] == name then n = n + 1 end end
    return n
end

--------------------------------------------------------------------------------
-- Easy fishing (#64). In the 70532 dump: UnitChannelInfo (8th return the
-- spellID), C_CVar.GetCVarInfo (value, defaultValue, isStoredServerAccount,
-- isStoredServerCharacter, isLockedFromUser, isSecure, isReadOnly),
-- C_CVar.SetTempCVar / RemoveTempCVar (no return; their preconditions fail
-- silently, FailureMode "ReturnNothing", CVarDocumentation.lua:211-226),
-- C_InputInterfaceStyle.GetCurrentStyle (Enum.InputDeviceInterfaceType Mkb 0,
-- Gamepad 1), SetOverrideBinding / SetOverrideBindingClick /
-- ClearOverrideBindings and GetBindingKey in its _G walk (protected in
-- combat), the events UNIT_SPELLCAST_CHANNEL_START / _STOP (unit, castGUID,
-- spellID), INPUT_DEVICE_INTERFACE_TRANSITION, UPDATE_BINDINGS.
--   WoW.channel = { id = 7620 } | "secret" | "throw" | nil (no channel)
--   WoW.tempCVars[name] = value (the temp layer: GetCVar reads it first)
--   WoW.cvarInfo[name] = { secure = true, readOnly = true } | "throw" (GetCVarInfo; nil value: unknown name)
--   WoW.tempRefused[name]: SetTempCVar does nothing, silently; WoW.tempThrows[name] / WoW.tempRemoveThrows[name]
--   WoW.tempCalls = { { "set" | "remove", name, value } } (also silent ones)
--   WoW.tempReadAs[name]: GetCVar reads a temp back as this text (the client's own formatting)
--   override calls out of combat are recorded in WoW.calls (WoW.calledCount); in combat in WoW.blocked
--   WoW.inputStyle = 0 | 1 | "secret" | "throw" (default 0, Mkb)
--   WoW.bindings[action] = key or { key1, key2 }
--   WoW.overrides[key] = { owner, kind = "click" | "command", target } (priority overrides)
--   WoW.bindingEventsInside: UPDATE_BINDINGS fired inside each override call
--   WoW.pressKey(key, down): the override's click (any button, shown or not, as a key press)
--     or its command (WoW.commands); no override returns "body"
--------------------------------------------------------------------------------

Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
WoW.tempCVars, WoW.cvarInfo, WoW.tempRefused, WoW.tempThrows, WoW.tempRemoveThrows = {}, {}, {}, {}, {}
WoW.tempCalls, WoW.overrides, WoW.commands, WoW.tempReadAs = {}, {}, {}, {}
WoW.inputStyle = 0

function UnitChannelInfo(unit)
    local c = WoW.channel
    if unit ~= "player" or c == nil then return end
    if c == "throw" then error("UnitChannelInfo refused") end
    if c == "secret" then
        return WoW.Secret("channel name"), nil, nil, nil, nil, false, nil, WoW.Secret("channel spellID")
    end
    return "Fishing", "Fishing", 136245, 0, 30000, false, nil, c.id
end

local cvarRead = C_CVar.GetCVar
C_CVar.GetCVar = function(name)
    if WoW.tempCVars[name] ~= nil and WoW.cvarRefuse[name] ~= "throwRead" then
        WoW.cvarReads = WoW.cvarReads + 1
        return WoW.tempReadAs[name] or WoW.tempCVars[name]
    end
    return cvarRead(name)
end
C_CVar.GetCVarInfo = function(name)
    local info = WoW.cvarInfo[name]
    if info == "throw" then error("GetCVarInfo refused") end
    local v = WoW.cvarValues[name]
    if v == nil then return nil end
    info = info or {}
    return v, v, false, false, false, info.secure == true, info.readOnly == true
end
local function tempEligible(name)
    local info = WoW.cvarInfo[name]
    return WoW.cvarValues[name] ~= nil and not (type(info) == "table" and (info.secure or info.readOnly))
end
C_CVar.SetTempCVar = function(name, value)
    table.insert(WoW.tempCalls, { "set", name, value })
    if WoW.tempThrows[name] then error("SetTempCVar refused") end
    if WoW.tempRefused[name] or not tempEligible(name) then return end
    WoW.tempCVars[name] = value
end
C_CVar.RemoveTempCVar = function(name)
    table.insert(WoW.tempCalls, { "remove", name })
    if WoW.tempRemoveThrows[name] then error("RemoveTempCVar refused") end
    if not tempEligible(name) then return end
    WoW.tempCVars[name] = nil
end
function WoW.tempCount(op, name)
    local n = 0
    for _, c in ipairs(WoW.tempCalls) do if c[1] == op and (name == nil or c[2] == name) then n = n + 1 end end
    return n
end

C_InputInterfaceStyle = { GetCurrentStyle = function()
    if WoW.inputStyle == "throw" then error("style refused") end
    if WoW.inputStyle == "secret" then return WoW.Secret("style") end
    return WoW.inputStyle
end }

function GetBindingKey(action)
    local k = WoW.bindings[action]
    if type(k) == "table" then return unpack(k) end
    return k
end

local function overrideCall(name, fn)
    if WoW.combat then table.insert(WoW.blocked, name) return end
    table.insert(WoW.calls, { name })
    fn()
    if WoW.bindingEventsInside then WoW.fire("UPDATE_BINDINGS") end
end
function SetOverrideBinding(owner, priority, key, command)
    overrideCall("SetOverrideBinding", function()
        WoW.overrides[key] = { owner = owner, kind = "command", target = command, priority = priority }
    end)
end
function SetOverrideBindingClick(owner, priority, key, buttonName, mouseButton)
    overrideCall("SetOverrideBindingClick", function()
        WoW.overrides[key] = { owner = owner, kind = "click", target = buttonName, mouseButton = mouseButton,
            priority = priority }
    end)
end
function ClearOverrideBindings(owner)
    overrideCall("ClearOverrideBindings", function()
        for key, o in pairs(WoW.overrides) do if o.owner == owner then WoW.overrides[key] = nil end end
    end)
end

-- One edge of a key press. A click override reaches its button as a key
-- press, shown or not (the binding clicks it by name).
function WoW.pressKey(key, down)
    local o = WoW.overrides[key]
    if not o then return "body" end
    if o.kind == "command" then
        if down then table.insert(WoW.commands, o.target) end
        return "command"
    end
    local b = rawget(_G, o.target)
    if not b then return "nothing" end
    local s = b._scripts
    if s.PreClick then s.PreClick(b, o.mouseButton or "LeftButton", down) end
    if s.OnClick then s.OnClick(b, o.mouseButton or "LeftButton", down, true, false) end
    if s.PostClick then s.PostClick(b, o.mouseButton or "LeftButton", down) end
    return "click"
end

--------------------------------------------------------------------------------
-- Library books' compass (#93). In the 70532 dump (the _G walk): GetPlayerFacing, IsAltKeyDown.
--   WoW.facing = radians | "throw" | a WoW.Secret | nil; WoW.altDown
function GetPlayerFacing()
    if WoW.facing == "throw" then error("facing refused") end
    return WoW.facing
end
function IsAltKeyDown() return WoW.altDown == true end
-- LibCompass-1.0 (#172) reads the player from UnitPosition (documented): north, west, z, the raw
-- instance ID, the same place as the fake HereBeDragons' WoW.playerWorld = { west, north, continent,
-- raw = <a raw instance ID, when it differs from HBD's continent> } | "throw" | nil.
function UnitPosition(unit)
    local p = WoW.playerWorld
    if p == "throw" then error("position refused") end
    if type(p) ~= "table" then return nil, nil, nil, nil end
    return p[2], p[1], 0, p.raw or p[3]
end

-- Library books (#72). In the 70532 dump: C_QuestLog.IsQuestFlaggedCompleted,
-- C_Item.GetItemIconByID, C_Map.GetMapInfo (documented). The position is the
-- fake HereBeDragons' (WoW.playerWorld, above).
--   WoW.questsDone[questID] = true | false | "throw" | a secret (absent: false)
--   WoW.mapInfo[uiMapID] = { name, mapType?, parentMapID? } | "throw"   WoW.items[id].icon (GetItemIconByID)
--   (mapType defaults to 3, a zone; parentMapID to 0; any field may be a secret)
--------------------------------------------------------------------------------

WoW.questsDone, WoW.mapInfo, WoW.zoneRects = {}, {}, {}
C_QuestLog = C_QuestLog or {}
function C_QuestLog.IsQuestFlaggedCompleted(id)
    local v = WoW.questsDone[id]
    if v == "throw" then error("quest refused") end
    if v == nil then return false end
    return v
end
function C_Item.GetItemIconByID(x)
    local it = WoW.items[type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))]
    return it and it.icon
end
function C_Map.GetMapInfo(id)
    local m = WoW.mapInfo[id]
    if m == "throw" then error("map info refused") end
    if m then
        local t = m.mapType
        if t == nil then t = 3 end
        return { mapID = id, name = m.name, mapType = t, parentMapID = m.parentMapID or 0 }
    end
end

--------------------------------------------------------------------------------
-- Invite from whispers (#77). In the 70532 dump: C_PartyInfo.InviteUnit /
-- CanInvite / IsPartyFull, C_BattleNet.GetAccountInfoByID / InviteFriend,
-- C_RecentAllies.IsRecentAllyByGUID (documented); BNGetFriendIndex,
-- GetNumGroupMembers, GetMaxBattlefieldID, GetBattlefieldStatus, GetLFGMode
-- (its _G walk); CHAT_MSG_WHISPER / CHAT_MSG_BN_WHISPER (guid 12th,
-- bnSenderID 13th). WOW_PROJECT_ID, BNET_CLIENT_WOW and NUM_LE_LFG_CATEGORYS
-- are Blizzard's constants (ProjectConstants.lua, QueueStatusFrame.lua:362):
-- a test sets them itself, since LibAccountSync reads WOW_PROJECT_ID too.
--   WoW.invites = { { kind = "unit", target = name } | { kind = "bn", target = gameAccountID } }
--   WoW.inviteThrows; WoW.canInvite (default true); WoW.partyFull (default false);
--   WoW.groupSize (GetNumGroupMembers, default 0); WoW.battlefields = { status, ... } (GetMaxBattlefieldID
--   is its length; WoW.battlefieldMax overrides it); WoW.lfgModes[category]; WoW.recentAllies[guid];
--   WoW.bnAccounts[bnetAccountID] = { isFriend } (GetAccountInfoByID); BNGetFriendIndex finds the
--   WoW.bn.friends index holding an account of that bnetAccountID; WoW.bnIndexThrows.
-- Each value may be a WoW.Secret(...) or "throw".
--------------------------------------------------------------------------------

WoW.invites, WoW.battlefields, WoW.lfgModes, WoW.recentAllies, WoW.bnAccounts = {}, {}, {}, {}, {}
local function answer(v, default)
    if v == "throw" then error("refused") end
    if v == nil then return default end
    return v
end
function C_PartyInfo.InviteUnit(name)
    if WoW.inviteThrows then error("invite refused") end
    table.insert(WoW.invites, { kind = "unit", target = name })
end
function C_PartyInfo.CanInvite() return answer(WoW.canInvite, true) end
function C_PartyInfo.IsPartyFull() return answer(WoW.partyFull, false) end
function GetNumGroupMembers() return answer(WoW.groupSize, 0) end
function GetMaxBattlefieldID() return answer(WoW.battlefieldMax, #WoW.battlefields) end
function GetBattlefieldStatus(i) return answer(WoW.battlefields[i], "none") end
function GetLFGMode(category) return answer(WoW.lfgModes[category], nil) end
C_RecentAllies = { IsRecentAllyByGUID = function(guid) return answer(WoW.recentAllies[guid], false) end }
function C_BattleNet.GetAccountInfoByID(id)
    local v = WoW.bnAccounts[id]
    if v == "throw" then error("account refused") end
    return v
end
function C_BattleNet.InviteFriend(id)
    if WoW.inviteThrows then error("invite refused") end
    table.insert(WoW.invites, { kind = "bn", target = id })
end
function BNGetFriendIndex(bnID)
    if WoW.bnIndexThrows then error("index refused") end
    for i, list in ipairs(WoW.bn.friends) do
        for _, gid in ipairs(list) do
            local a = WoW.bn.accounts[gid]
            if a and a.bnetAccountID == bnID then return i end
        end
    end
end

--------------------------------------------------------------------------------
-- Restock's food below the level cap (#84). In the 70532 dump: GetMaxPlayerLevel.
--   WoW.maxLevel (default 60) | a secret | "throw"
--------------------------------------------------------------------------------

function GetMaxPlayerLevel()
    if WoW.maxLevel == "throw" then error("max level refused") end
    if WoW.maxLevel == nil then return 60 end
    return WoW.maxLevel
end

--------------------------------------------------------------------------------
-- The quest sparkle's stars (#79). In the 70532 dump: C_NamePlate.GetNamePlates,
-- UnitIsGameObject, UnitIsQuestBoss, C_QuestLog.UnitIsRelatedToActiveQuest
-- (documented); the events NAME_PLATE_UNIT_ADDED / _REMOVED (unitToken). A
-- plate's namePlateUnitToken is Blizzard's field (Blizzard_NamePlates.lua).
--   WoW.plates = { plate, ... } | "throw" (GetNamePlates); WoW.newPlate(token) -> a shown plate frame
--   WoW.units[token].object / .quest / .questBoss = true | false | a secret | "throw"
--   WoW.units.softinteract = { id } (the soft-interact target: UnitIsUnit compares ids);
--   WoW.unitIsUnitThrows: every UnitIsUnit throws
--------------------------------------------------------------------------------

WoW.plates = {}
function WoW.newPlate(token)
    local p = CreateFrame("Frame", nil, UIParent)
    p.namePlateUnitToken = token
    return p
end
C_NamePlate = { GetNamePlates = function()
    if WoW.plates == "throw" then error("plates refused") end
    return WoW.plates
end }
local function unitField(unit, field)
    local u = WoW.units[unit]
    local v = u and u[field]
    if v == "throw" then error(field .. " refused") end
    if v == nil then return false end
    return v
end
function UnitIsGameObject(unit) return unitField(unit, "object") end
function UnitIsQuestBoss(unit) return unitField(unit, "questBoss") end
C_QuestLog.UnitIsRelatedToActiveQuest = function(unit) return unitField(unit, "quest") end
local unitIsUnitBefore = UnitIsUnit
function UnitIsUnit(a, b)
    if WoW.unitIsUnitThrows then error("UnitIsUnit refused") end
    return unitIsUnitBefore(a, b)
end

--------------------------------------------------------------------------------
-- Untrained gear (#86). In the 70532 dump: C_Item.GetItemSubClassInfo. The
-- slot names are Blizzard's GlobalStrings (INVTYPE_*). WoW.items[id].equipLoc
-- feeds GetItemInfoInstant's fourth return.
--   WoW.subclassNames[classID][subclassID] = the client's (long) subclass name
--------------------------------------------------------------------------------

WoW.subclassNames = { [2] = { [0] = "One-Handed Axes", [5] = "Two-Handed Maces", [6] = "Polearms",
    [7] = "One-Handed Swords", [8] = "Two-Handed Swords", [10] = "Staves" }, [4] = { [4] = "Plate" } }
function C_Item.GetItemSubClassInfo(classID, subclassID)
    local t = WoW.subclassNames[classID]
    return t and t[subclassID], false
end
INVTYPE_WEAPON, INVTYPE_2HWEAPON, INVTYPE_CHEST = "One-Hand", "Two-Hand", "Chest"

--------------------------------------------------------------------------------
-- Gathering tracking (#110). In the 70532 dump: C_Minimap.GetNumTrackingTypes,
-- GetTrackingInfo, SetTracking (which casts the tracking spell and turns the
-- entry on, measured by NodeRadar's probe), C_Spell.GetSpellCooldown
-- (isActive), IsStealthed, UnitCastingInfo, UnitInVehicle, UnitHasVehicleUI.
--   WoW.tracking = { { name, spellID, active }, ... }  the minimap's list
--   WoW.trackingCount = a number, WoW.Secret(...) or "throw" in place of #WoW.tracking
--   WoW.trackingThrows[i] / WoW.trackingSecret[i] / WoW.trackingSecretID[i] / WoW.trackingSecretActive[i]
--   WoW.trackingCalls = { { index, on }, ... }; WoW.trackingRefuses (throws), WoW.trackingNoEffect
--   WoW.trackingEventInside: MINIMAP_UPDATE_TRACKING fired inside SetTracking (else not at all)
--   WoW.cooldowns[spellID] = true (active) | "secret" | "throw"; WoW.stealthed; WoW.casting (a name,
--   "secret" or "throw"); WoW.vehicle; WoW.deadSecret
--------------------------------------------------------------------------------

WoW.tracking, WoW.trackingCalls, WoW.cooldowns = {}, {}, {}
WoW.trackingThrows, WoW.trackingSecret, WoW.trackingSecretID, WoW.trackingSecretActive = {}, {}, {}, {}
C_Minimap = C_Minimap or {}
function C_Minimap.GetNumTrackingTypes()
    local c = WoW.trackingCount
    if c == "throw" then error("GetNumTrackingTypes refused") end
    if c ~= nil then return c end
    return #WoW.tracking
end
function C_Minimap.GetTrackingInfo(i)
    if WoW.trackingThrows[i] then error("GetTrackingInfo refused") end
    if WoW.trackingSecret[i] then return WoW.Secret("tracking info") end
    local t = WoW.tracking[i]
    if not t then return nil end
    return { name = t.name or "", texture = 136000, active = WoW.trackingSecretActive[i] and WoW.Secret("active") or t.active,
        type = "spell", subType = 0, spellID = WoW.trackingSecretID[i] and WoW.Secret("id") or t.spellID }
end
function C_Minimap.SetTracking(i, on)
    WoW.trackingCalls[#WoW.trackingCalls + 1] = { i, on }
    if WoW.trackingRefuses then error("SetTracking refused") end
    local t = WoW.tracking[i]
    if t and not WoW.trackingNoEffect then t.active = on end
    if WoW.trackingEventInside then WoW.fire("MINIMAP_UPDATE_TRACKING") end
end
function C_Spell.GetSpellCooldown(id)
    local c = WoW.cooldowns[id]
    if c == "throw" then error("GetSpellCooldown refused") end
    if c == "secret" then return WoW.Secret("cooldown") end
    return { startTime = c and 1 or 0, duration = c and 1.5 or 0, isEnabled = true, modRate = 1, isActive = c == true }
end
function IsStealthed() return WoW.stealthed == true end
function UnitCastingInfo(unit)
    if unit ~= "player" or WoW.casting == nil then return nil end
    if WoW.casting == "throw" then error("UnitCastingInfo refused") end
    if WoW.casting == "secret" then return WoW.Secret("cast") end
    return WoW.casting
end
function UnitInVehicle(unit) return unit == "player" and WoW.vehicle == true end
-- WoW.deadSecret: UnitIsDeadOrGhost("player") answers a secret.
local unitIsDeadOrGhostBefore = UnitIsDeadOrGhost
function UnitIsDeadOrGhost(unit)
    if unit == "player" and WoW.deadSecret then return WoW.Secret("dead") end
    return unitIsDeadOrGhostBefore(unit)
end
function UnitHasVehicleUI(unit) return unit == "player" and WoW.vehicle == true end

--------------------------------------------------------------------------------
-- Equipment sets by location, for the equipment set guard (#142). In the 70959
-- dump: C_Item.GetItemLocation(itemGUID) -> optional ItemLocation,
-- C_Container.GetContainerItemEquipmentSetInfo(bag, slot) -> inSet, setList,
-- C_EquipmentSet.GetEquipmentSetInfo(id) -> name, icon, setID, ... and
-- GetItemLocations(id) -> table, C_Container.GetContainerItemLink, C_Item.GetItemID. Blizzard's:
-- ItemLocationMixin (Blizzard_ObjectAPI/Mainline/ItemLocation.lua: IsBagAndSlot,
-- GetBagAndSlot, IsEquipmentSlot, GetEquipmentSlot), the location constants
-- (Blizzard_FrameXMLBase/Constants.lua:129) and the packing that
-- EquipmentManager_GetLocationData undoes (Shared/EquipmentManager.lua:1).
--   WoW.addSet(setID, name, { [invSlot] = WoW.packWorn(slot) | WoW.packBag(bag, slot) })
--     (also fills WoW.sets with the item IDs found there); WoW.resetSets()
--   WoW.wornGUIDs[invSlot] = guid (WoW.equipped[invSlot] holds the item ID)
--   WoW.setInfoThrows: GetContainerItemEquipmentSetInfo throws;
--   WoW.setListSecret: its list is a secret; WoW.locationThrows: GetItemLocation throws
-- The client's separator in setList is unmeasured; the stub joins with ", ".
--------------------------------------------------------------------------------

ITEM_INVENTORY_LOCATION_PLAYER = 0x00100000
ITEM_INVENTORY_LOCATION_BAGS = 0x00200000
ITEM_INVENTORY_LOCATION_BANK = 0x00400000
function WoW.resetSets()
    WoW.setInfo, WoW.wornGUIDs, WoW.sets = {}, {}, {}
    WoW.setInfoThrows, WoW.setListSecret, WoW.locationThrows = false, false, false
end
WoW.resetSets()
function WoW.packWorn(slot) return ITEM_INVENTORY_LOCATION_PLAYER + slot end
function WoW.packBag(bag, slot)
    return ITEM_INVENTORY_LOCATION_PLAYER + ITEM_INVENTORY_LOCATION_BAGS + bag * 256 + slot
end
function WoW.addSet(setID, name, locations)
    WoW.setInfo[setID] = { name = name, locations = locations }
    local ids = {}
    for _, v in pairs(locations) do
        local id
        if v >= ITEM_INVENTORY_LOCATION_PLAYER + ITEM_INVENTORY_LOCATION_BAGS then
            local rest = v - ITEM_INVENTORY_LOCATION_PLAYER - ITEM_INVENTORY_LOCATION_BAGS
            local b = WoW.bags[math.floor(rest / 256)]
            local s = b and b.items[rest % 256]
            id = s and s.id
        elseif v > ITEM_INVENTORY_LOCATION_PLAYER then
            id = WoW.equipped[v - ITEM_INVENTORY_LOCATION_PLAYER]
        end
        if id then ids[#ids + 1] = id end
    end
    WoW.sets[setID] = ids
end
local function sortedSetIDs()
    local ids = {}
    for id in pairs(WoW.setInfo) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end
local LocationMixin = {}
function LocationMixin:IsBagAndSlot() return self.bag ~= nil end
function LocationMixin:GetBagAndSlot() return self.bag, self.slot end
function LocationMixin:IsEquipmentSlot() return self.equipmentSlot ~= nil end
function LocationMixin:GetEquipmentSlot() return self.equipmentSlot end
LocationMixin.__index = LocationMixin
WoW.LocationMixin = LocationMixin
-- The client's ItemLocation objects carry the mixin (C_Cursor.GetCursorItem and
-- ItemLocation:CreateFromBagAndSlot included); the earlier stubs' plain tables gain it here.
ItemLocation.CreateFromBagAndSlot = function(self, bag, slot)
    return setmetatable({ bag = bag, slot = slot }, LocationMixin)
end
do
    local cursorItem = C_Cursor.GetCursorItem
    C_Cursor.GetCursorItem = function()
        local loc = cursorItem()
        if loc then return setmetatable(loc, LocationMixin) end
    end
end
function C_Item.GetItemLocation(guid)
    if WoW.locationThrows then error("GetItemLocation refused") end
    for bag, b in pairs(WoW.bags) do
        for slot, s in pairs(b.items) do
            if s.guid ~= nil and s.guid == guid then return setmetatable({ bag = bag, slot = slot }, LocationMixin) end
        end
    end
    for slot, g in pairs(WoW.wornGUIDs) do
        if g == guid and WoW.equipped[slot] then return setmetatable({ equipmentSlot = slot }, LocationMixin) end
    end
    return nil
end
function C_Item.GetItemID(loc)
    if loc and loc.bag then local s = WoW.bags[loc.bag] and WoW.bags[loc.bag].items[loc.slot]; return s and s.id end
    if loc and loc.equipmentSlot then return WoW.equipped[loc.equipmentSlot] end
end
function C_Container.GetContainerItemEquipmentSetInfo(bag, slot)
    if WoW.setInfoThrows then error("set info refused") end
    local packed, names = WoW.packBag(bag, slot), {}
    for _, id in ipairs(sortedSetIDs()) do
        for _, v in pairs(WoW.setInfo[id].locations) do
            if v == packed then names[#names + 1] = WoW.setInfo[id].name; break end
        end
    end
    if WoW.setListSecret then return true, WoW.Secret("setList") end
    return #names > 0, table.concat(names, ", ")
end
C_EquipmentSet.GetEquipmentSetIDs = function()
    if next(WoW.setInfo) then return sortedSetIDs() end
    local ids = {}
    for id in pairs(WoW.sets) do ids[#ids + 1] = id end
    return ids
end
C_EquipmentSet.GetEquipmentSetInfo = function(id)
    local s = WoW.setInfo[id]
    if s then return s.name, 134400, id, false, 0, 0, 0, 0, 0 end
end
C_EquipmentSet.GetItemLocations = function(id)
    local s = WoW.setInfo[id]
    return s and s.locations or {}
end
function C_Container.GetContainerItemLink(bag, slot)
    local s = WoW.bags[bag] and WoW.bags[bag].items[slot]
    return s and WoW.itemLink(s.id)
end

--------------------------------------------------------------------------------
-- Blizzard_GroupFinder_VanillaStyle (load on demand; Forever's group finder,
-- AllowLoadGameType classic, camelot), for group finder locations (#165).
-- C_LFGList.GetSearchResultInfo / GetSearchResultLeaderInfo /
-- GetSearchResultPlayerInfo are documented in the 70959 dump
-- (LfgSearchResultPlayerInfo: optional name, level, areaName; classFilename,
-- isLeader); LFGBrowseSearchEntryTooltip_UpdateAndShow is in its _G walk.
--   WoW.lfg[resultID] = { numMembers = n (default #members), members = { { name, classFilename,
--     areaName, isLeader, level }, ... }, leader = { ... } | false (default: the member with
--     isLeader, else members[1]; false: nil), throws = true (every read throws),
--     info = false (GetSearchResultInfo nil), playerThrows = { [i] = true } }; any field may be a WoW.Secret
--   WoW.loadGroupFinder(): LFGParentFrame, its LFGBrowseFrame, the tooltip frame and its UpdateAndShow (Blizzard_LFGVanilla_Browse.lua:578-875:
--     sized in script from what it shows, then Show), then ADDON_LOADED. Once a session.
--   WoW.hoverListing(resultID, row): LFGBrowseSearchEntry_OnEnter (:534-541): UpdateAndShow, then the
--     tooltip's point, TOPLEFT to the row's TOPRIGHT (8, 38).
--   WoW.leaveListing(): its OnLeave (:543-546): the tooltip hidden.
--------------------------------------------------------------------------------

WoW.lfg = {}
local function lfgResult(id)
    local r = WoW.lfg[id]
    if r and r.throws then error("C_LFGList: refused") end
    return r
end
local function lfgCopy(m)
    if type(m) ~= "table" then return nil end
    local c = {}
    for k, v in pairs(m) do c[k] = v end
    return c
end
C_LFGList = C_LFGList or {}
C_LFGList.GetSearchResultInfo = function(id)
    local r = lfgResult(id)
    if not r or r.info == false then return nil end
    local n = r.numMembers
    if n == nil then n = #(r.members or {}) end
    return { searchResultID = id, numMembers = n, isDelisted = r.isDelisted == true, hasSelf = r.hasSelf == true,
        comment = "", activityIDs = {} }
end
C_LFGList.GetSearchResultLeaderInfo = function(id)
    local r = lfgResult(id)
    if not r or r.leader == false then return nil end
    if r.leader ~= nil then return lfgCopy(r.leader) end
    for _, m in ipairs(r.members or {}) do
        if m.isLeader == true then return lfgCopy(m) end
    end
    return lfgCopy((r.members or {})[1])
end
C_LFGList.GetSearchResultPlayerInfo = function(id, i)
    local r = lfgResult(id)
    if r and r.playerThrows and r.playerThrows[i] then error("C_LFGList: refused") end
    return r and lfgCopy((r.members or {})[i])
end

function WoW.loadGroupFinder()
    if WoW.loadedAddOns.Blizzard_GroupFinder_VanillaStyle then return end
    -- The browse page, a child of the finder's window (Classic/Blizzard_LFGVanilla_Browse.xml:364); the
    -- tooltip is UIParent's (:304), so hiding the window leaves it shown.
    LFGParentFrame = CreateFrame("Frame", "LFGParentFrame", UIParent)
    LFGBrowseFrame = CreateFrame("Frame", "LFGBrowseFrame", LFGParentFrame)
    local tip = CreateFrame("Frame", "LFGBrowseSearchEntryTooltip", UIParent, "TooltipBackdropTemplate")
    LFGBrowseSearchEntryTooltip = tip
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip:SetSize(200, 1)
    tip:Hide()
    function LFGBrowseSearchEntryTooltip_UpdateAndShow(self, resultID)
        -- Only its shape: a read the test makes throw or secret still shows it, so the hook runs.
        local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
        local n = ok and not issecretvalue(info) and type(info) == "table" and info.numMembers
        if type(n) ~= "number" or issecretvalue(n) then n = 1 end
        self:SetWidth(220)
        self:SetHeight(100 + 14 * math.min(n, 10))
        self:Show()
        WoW.lfgUpdates = (WoW.lfgUpdates or 0) + 1
    end
    function LFGBrowseSearchEntry_Init(self, elementData)
        self.resultID = elementData.resultID
    end
    -- The rows on screen (a ScrollBox); a grouping header among them has no resultID.
    LFGBrowseFrame.ScrollBox = { EnumerateFrames = function()
        local i = 0
        return function()
            i = i + 1
            local f = WoW.rows[i] or (i == #WoW.rows + 1 and WoW.rowHeader) or nil
            if f then return i, f end
        end
    end }
    WoW.loadedAddOns.Blizzard_GroupFinder_VanillaStyle = true
    WoW.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
end
function WoW.hoverListing(id, row)
    LFGBrowseSearchEntryTooltip_UpdateAndShow(LFGBrowseSearchEntryTooltip, id)
    LFGBrowseSearchEntryTooltip:SetPoint("TOPLEFT", row or UIParent, "TOPRIGHT", 8, 38)
end
function WoW.leaveListing() LFGBrowseSearchEntryTooltip:Hide() end

--------------------------------------------------------------------------------
-- The browse page's rows and an exact /who, for the members setting (#168).
-- Blizzard_LFGVanilla_Browse.lua:357 (LFGBrowseSearchEntry_Init sets
-- self.resultID) and :521-532 (the row's OnClick: nothing for isDelisted or
-- hasSelf; a left click toggles the selection). C_FriendList.SendWho /
-- GetNumWhoResults / GetWhoInfo (WhoInfo: fullName, area, ...),
-- C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator, C_ChatInfo.GetChatLineText
-- and ChatFrameUtil.Add/RemoveMessageEventFilter are in the 70959 dump;
-- WHO_TAG_EXACT ("x-") and Enum.SocialWhoOrigin.Social (1) were measured in
-- game (LFGWhoProbe, 71139); the who line formats are the client's global
-- strings (used by Forever addons; their exact text is a day-one check, these
-- are the shape measured: a player link, then "Level n race class <guild> - zone").
--   WoW.addRow(resultID) -> a row on the browse page (initialized by Blizzard's _Init).
--   WoW.clickRow(row, button): Blizzard's OnClick, then the hooks.
--   WoW.who = { results = { { fullName, area }, ... }, total = n } (GetNumWhoResults: #results, total)
--   WoW.whoSent: each SendWho (filter, origin); WoW.whoThrows: the next SendWho throws that value;
--   WoW.whoInside(fn): run inside the next SendWho (a nested send).
--   WoW.chatFrames: the frames the filters run on ("A", "B"); WoW.chatLineText[lineID]: GetChatLineText.
--   WoW.systemLine(msg, lineID, opts) -> { A = shown?, B = shown? }: one CHAT_MSG_SYSTEM.
--     opts.order: the frames and "obs" (our observer, through WoW.fire) in dispatch order
--     (default { "A", "B", "obs" }); opts.rewrite[frame]: an earlier filter's text on that
--     frame; opts.discard: an earlier filter discards it everywhere (ours isn't called);
--     opts.secret: the message is a secret; opts.noLine: the lineID is unreadable.
--------------------------------------------------------------------------------

WoW.who = { results = {}, total = 0 }
WoW.whoSent = {}
WoW.chatFilters = {}
WoW.chatFrames = { "A", "B" }
WoW.chatLineText = {}
WHO_TAG_EXACT = "x-"
WHO_LIST_FORMAT = "|Hplayer:%s|h[%s]|h: Level %d %s %s - %s"
WHO_LIST_GUILD_FORMAT = "|Hplayer:%s|h[%s]|h: Level %d %s %s <%s> - %s"
WHO_NUM_RESULTS = "%d |4player:players; total"
Enum.SocialWhoOrigin = { Social = 1 }
C_NameUtil = { ReplaceSurnameSeparatorWithLinkSeparator = function(name) return (name:gsub(" ", "-")) end }
C_FriendList.SendWho = function(filter, origin)
    local inside = WoW.whoInside
    WoW.whoInside = nil
    if WoW.whoThrows ~= nil then
        local e = WoW.whoThrows
        WoW.whoThrows = nil
        error(e)
    end
    table.insert(WoW.whoSent, { filter = filter, origin = origin })
    if inside then inside() end
end
C_FriendList.GetNumWhoResults = function() return #WoW.who.results, WoW.who.total end
C_FriendList.GetWhoInfo = function(i)
    local r = WoW.who.results[i]
    if not r then return nil end
    return { fullName = r.fullName, area = r.area, level = 1, raceStr = "", classStr = "", fullGuildName = "", gender = 0 }
end
C_ChatInfo.GetChatLineText = function(lineID) return WoW.chatLineText[lineID] end
ChatFrameUtil = {
    AddMessageEventFilter = function(event, fn)
        WoW.chatFilters[event] = WoW.chatFilters[event] or {}
        for _, f in ipairs(WoW.chatFilters[event]) do if f == fn then return end end
        table.insert(WoW.chatFilters[event], fn)
    end,
    RemoveMessageEventFilter = function(event, fn)
        for i, f in ipairs(WoW.chatFilters[event] or {}) do
            if f == fn then table.remove(WoW.chatFilters[event], i); return end
        end
    end,
}
-- One frame's filters, as ChatFrameFilters.lua:138-171 runs them: true discards.
local function runFilters(frame, event, ...)
    local args = { n = select("#", ...), ... }
    for _, f in ipairs(WoW.chatFilters[event] or {}) do
        local res = { f(frame, event, unpack(args, 1, args.n)) }
        if res[1] then return true end
        if res[2] then args = { n = #res - 1, select(2, unpack(res)) } end
    end
    return false
end
function WoW.systemLine(msg, lineID, opts)
    opts = opts or {}
    local shown = {}
    local m = opts.secret and WoW.Secret("system line") or msg
    local id = opts.noLine and WoW.Secret("lineID") or lineID
    for _, step in ipairs(opts.order or { "A", "B", "obs" }) do
        if step == "obs" then
            WoW.fire("CHAT_MSG_SYSTEM", m, "", "", "", "", "", 0, 0, "", 0, id, nil)
        elseif opts.discard then
            shown[step] = false
        else
            local text = (opts.rewrite and opts.rewrite[step]) or m
            shown[step] = not runFilters(step, "CHAT_MSG_SYSTEM", text, "", "", "", "", "", 0, 0, "", 0, id, nil)
        end
    end
    return shown
end
-- The measured answer: the list filled, then the player's line and the total.
function WoW.whoLine(name, zone, guild)
    local link = name:gsub(" ", "-")
    if guild then
        return ("|Hplayer:%s|h[%s]|h: Level 45 Troll Hunter <%s> - %s"):format(link, name, guild, zone)
    end
    return ("|Hplayer:%s|h[%s]|h: Level 45 Troll Hunter - %s"):format(link, name, zone)
end
WoW.rows = {}
function WoW.addRow(id)
    local row = CreateFrame("Button", nil, LFGBrowseFrame)
    row:SetScript("OnClick", function(self, button)
        if self.isDelisted or self.hasSelf then return end
        if button == "LeftButton" then WoW.selectedRow = (WoW.selectedRow ~= self) and self or nil end
    end)
    LFGBrowseSearchEntry_Init(row, { resultID = id }, LFGBrowseFrame)
    table.insert(WoW.rows, row)
    return row
end
function WoW.clickRow(row, button) WoW.click(row, button or "LeftButton") end

--------------------------------------------------------------------------------
-- Bags for trades (#177). In the 70959 dump (functions): InitiateTrade (the unit
-- menu's Trade, UnitPopupSharedButtonMixins.lua:262), IsAnyBagOpen, OpenAllBags,
-- CloseBackpack, CloseBag; TRADE_REQUEST / TRADE_SHOW / TRADE_CLOSED events.
-- NUM_TOTAL_BAG_FRAMES (Mainline/ContainerFrame.lua:3: 4 bags + 1 reagent bag) and
-- TradeFrame (TradeFrame.xml) are Blizzard's Lua. OpenAllBags as :2153: nothing when a
-- bag is open, else the backpack and bags 1..NUM_TOTAL_BAG_FRAMES (no keyring).
-- Enum.BagIndex: the client's (TradeBags only needs the keyring); measured on 1.60.1,
-- Keyring is -1, -2 a bank pseudo-ID (References PORTING-TBC-TO-FOREVER.md, "Bag IDs").
--   WoW.openBags[id] = true (0 the backpack, Enum.BagIndex.Keyring the keyring);
--     WoW.bagCalls = { "open" | "open:<frame name>" | "close:<id>", ... };
--     WoW.bagsUnreadable: IsAnyBagOpen answers a secret; WoW.openBagsThrows: OpenAllBags
--     throws; WoW.closeBagThrows = id: CloseBag(id) throws (and leaves it open)
--   WoW.tradeShow(partnerGUID) shows TradeFrame (unless WoW.tradeRefused) and fires
--     TRADE_SHOW; WoW.tradeClose() hides it and fires TRADE_CLOSED twice, as the client can
--   WoW.initiated = { unit, ... } (InitiateTrade's calls)
--------------------------------------------------------------------------------

NUM_TOTAL_BAG_FRAMES = 5
Enum.BagIndex = { Keyring = -1, Characterbanktab = -2, Accountbanktab = -3, Backpack = 0, ReagentBag = 5 }
WoW.openBags, WoW.bagCalls, WoW.initiated = {}, {}, {}
function IsAnyBagOpen()
    if WoW.bagsUnreadable then return WoW.Secret("IsAnyBagOpen") end
    return next(WoW.openBags) ~= nil
end
function OpenAllBags(frame)
    if WoW.openBagsThrows then error("OpenAllBags refused") end
    table.insert(WoW.bagCalls, frame and ("open:" .. tostring(frame:GetName())) or "open")
    if next(WoW.openBags) ~= nil then return end
    for i = 0, NUM_TOTAL_BAG_FRAMES do WoW.openBags[i] = true end
end
function CloseBackpack()
    table.insert(WoW.bagCalls, "close:0")
    local was = WoW.openBags[0] == true
    WoW.openBags[0] = nil
    return was
end
function CloseBag(id)
    table.insert(WoW.bagCalls, "close:" .. id)
    if WoW.closeBagThrows == id then error("CloseBag refused") end
    local was = WoW.openBags[id] == true
    WoW.openBags[id] = nil
    return was
end
function InitiateTrade(unit) table.insert(WoW.initiated, unit) end
TradeFrame = CreateFrame("Frame", "TradeFrame", UIParent)
TradeFrame:Hide()
function WoW.tradeShow(partnerGUID)
    WoW.units.NPC = partnerGUID ~= false and { id = "partner", guid = partnerGUID } or nil
    if not WoW.tradeRefused then TradeFrame:Show() end
    WoW.fire("TRADE_SHOW")
end
function WoW.tradeClose()
    TradeFrame:Hide()
    WoW.fire("TRADE_CLOSED")
    WoW.fire("TRADE_CLOSED")
    WoW.units.NPC = nil
end

-- Mute noisy sounds (#200). MuteSoundFile / UnmuteSoundFile (the 71346 dump's _G walk; MuteProbe measured
-- that they return nothing, and that a mute outlives /reload: WoW.muted is the client's, kept across a load)
-- and C_PlayerInteractionManager.IsInteractingWithNpcOfType (71346 dump).
--   WoW.muted[id]: muted in the client; WoW.muteCalls: "mute <id>" / "unmute <id>" in order;
--   WoW.muteThrows[id] / WoW.unmuteThrows[id]: that call throws (true: every time; a number: that many times);
--   WoW.interacting[type]: IsInteractingWithNpcOfType answers it (WoW.interactingThrows: it throws)
WoW.muted, WoW.muteCalls, WoW.muteThrows, WoW.unmuteThrows, WoW.interacting = {}, {}, {}, {}, {}
local function muteThrow(t, id)
    local v = t[id]
    if v == true then error("refused") end
    if type(v) == "number" and v > 0 then t[id] = v - 1; error("refused") end
end
function MuteSoundFile(id)
    table.insert(WoW.muteCalls, "mute " .. tostring(id))
    muteThrow(WoW.muteThrows, id)
    WoW.muted[id] = true
end
function UnmuteSoundFile(id)
    table.insert(WoW.muteCalls, "unmute " .. tostring(id))
    muteThrow(WoW.unmuteThrows, id)
    WoW.muted[id] = nil
end
C_PlayerInteractionManager = {
    IsInteractingWithNpcOfType = function(t)
        if WoW.interactingThrows then error("refused") end
        return WoW.interacting[t] == true
    end,
}

--------------------------------------------------------------------------------
-- Loot the boss's Real (#26). In the 70959 dump: GetLootSourceInfo (measured by
-- LootBossProbe on 71346: GUID, count pairs), C_CurrencyInfo.GetCurrencyInfo
-- (a CurrencyInfo, CurrencyInfoDocumentation.lua:681), GetQuestResetTime,
-- C_DateAndTime.GetSecondsUntilDailyReset (DateAndTimeDocumentation.lua:99).
--   a loot row's currencyID (GetLootSlotInfo's 4th value) and sources
--     = { guid, count, ... } (any may be a WoW.Secret; WoW.sourcesThrow)
--   WoW.currencies[id] = { quantity, maxQuantity, name } (or a WoW.Secret)
--   WoW.dailyReset, WoW.questReset: seconds until the reset (nil: 0)
--   WoW.serverNow: GetServerTime() (nil: the wall clock)
--------------------------------------------------------------------------------

WoW.currencies = {}
function GetLootSourceInfo(i)
    if WoW.sourcesThrow then error("no") end
    local r = WoW.lootOpen and WoW.loot[i]
    if not r or not r.sources then return end
    return unpack(r.sources)
end
function C_CurrencyInfo.GetCurrencyInfo(id)
    local c = WoW.currencies[id]
    if type(c) ~= "table" then return c end
    return { name = c.name, currencyID = id, quantity = c.quantity, maxQuantity = c.maxQuantity, isHeader = false }
end
C_DateAndTime = { GetSecondsUntilDailyReset = function() return WoW.dailyReset or 0 end }
function GetQuestResetTime() return WoW.questReset or 0 end
function GetServerTime() return WoW.serverNow or time() end

-- Strict globals: any read of an undefined global is an error, except the
-- addon's own globals that are legitimately nil before first assignment.
-- LibStub: the embedded libraries' loaders read _G.LibStub before creating it.
Kit.strict({ GlassPearls = true, GlassPearlsDB = true, GlassPearlsCharDB = true, GlassPearlsSyncDB = true, GlassUI = true,
    LibStub = true })
