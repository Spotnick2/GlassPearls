-- Data/Landmarks.lua (#10): the generated map landmarks are well formed and
-- match their sources (Tools/landmarks/*.csv): every entrance in the CSV is
-- in the data, shared doors are one icon, transports have a kind, a side and
-- destinations, zone levels are sane, and the data names its client build.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local GP = loadAddon({ pearls = false })
local D = GP.LandmarkData
check(type(D) == "table", "the data loads")
eq(D.build, "1.60.1.71427", "built from the client build's tables")

local function isNum(v) return type(v) == "number" and v == v end
local CONTINENTS = { [0] = true, [1] = true }

-- Entrances.
local seenLfg, doors = {}, {}
for _, e in ipairs(D.entrances) do
    check(type(e.key) == "string" and not doors[e.key], "a door key, once: " .. tostring(e.key))
    doors[e.key] = e
    check(e.kind == "dungeon" or e.kind == "raid", e.key .. ": kind")
    check(CONTINENTS[e.c] and isNum(e.x) and isNum(e.y), e.key .. ": world position on Azeroth")
    check(isNum(e.zone), e.key .. ": its zone map")
    check(e.confidence == "client" or e.confidence == "near" or e.confidence == "hand", e.key .. ": a confidence")
    check(#e.list >= 1, e.key .. ": at least one dungeon")
    local allRaid = true
    for _, d in ipairs(e.list) do
        -- No LFG ID for an instance LFGDungeons doesn't list (Forever's raids, #210).
        if d.lfg ~= nil then
            check(isNum(d.lfg) and not seenLfg[d.lfg], e.key .. ": LFG ID once: " .. tostring(d.lfg))
            seenLfg[d.lfg] = true
        end
        check(type(d.name) == "string" and d.name ~= "", e.key .. ": a name")
        -- The group finder's range (#160): every dungeon has both ends.
        check(isNum(d.min) and d.min >= 1 and d.min <= 60, d.name .. ": min level")
        check(isNum(d.max) and d.max >= d.min and d.max <= 60, d.name .. ": max level")
        if not d.raid then allRaid = false end
    end
    eq(e.kind, allRaid and "raid" or "dungeon", e.key .. ": raid only when every one is a raid")
end
-- Every row of the source is there, and shared doors are one icon.
local csv, csvDoors = 0, 0
for line in io.lines("Tools/landmarks/entrances.csv") do
    local lfg = tonumber(line:match("^(%d+),"))
    if lfg then
        csv = csv + 1
        check(seenLfg[lfg], "entrances.csv's LFG " .. lfg .. " is in the data")
    elseif line:match("^,") then
        local door = line:match("^,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,([^,]*),")
        csvDoors = csvDoors + 1
        check(door ~= "" and doors[door] ~= nil, "entrances.csv's door " .. tostring(door) .. " is in the data")
    end
end
local n = 0
for _ in pairs(seenLfg) do n = n + 1 end
eq(n, csv, "as many dungeons as the CSV has rows")
eq(csvDoors, 3, "three rows without an LFG ID: Hyjal Summit and The Barrow Deeps' two doors")
eq(#doors.brm.list, 3, "Blackrock Mountain: one door for its three")
eq(#doors.dm.list, 3, "Dire Maul: one door for its three wings")
eq(doors.lfg45.kind, "raid", "Onyxia's Lair is a raid door")
-- Raids Forever hasn't opened aren't pinned (#210, the generator's CLOSED).
for _, e in ipairs(D.entrances) do
    for _, d in ipairs(e.list) do
        check(d.name ~= "Molten Core" and d.name ~= "Blackwing Lair" and d.name ~= "Zul'Gurub",
            e.key .. ": no closed raid (" .. d.name .. ")")
    end
end
-- Forever's raids (#210): Wowhead's raid guides' spots, the finder's levels, no LFG ID.
for _, t in ipairs({
    { "hyjal", 2482, 5563.5, -4013.8, "Hyjal Summit" },             -- Mount Hyjal 89, 32
    { "barrow-hyjal", 2482, 4869.1, -3354.0, "The Barrow Deeps" },  -- Mount Hyjal 70, 62
    { "barrow-ws", 1452, 6621.1, -4065.5, "The Barrow Deeps" },     -- Winterspring 52.8, 40.4
}) do
    local e = doors[t[1]]
    check(e ~= nil, t[1] .. ": placed")
    if e then
        eq(e.kind, "raid", t[1] .. ": a raid door")
        eq(e.zone, t[2], t[1] .. ": its zone")
        check(e.c == 1 and math.abs(e.x - t[3]) < 0.1 and math.abs(e.y - t[4]) < 0.1, t[1] .. ": its spot")
        eq(#e.list, 1, t[1] .. ": one instance")
        eq(e.list[1].name, t[5], t[1] .. ": its name")
        eq(e.list[1].lfg, nil, t[1] .. ": no LFG ID")
        eq(e.list[1].min .. "-" .. e.list[1].max, "60-60", t[1] .. ": level 60")
        eq(e.confidence, "hand", t[1] .. ": no client trigger near it")
    end
end
-- Levels from GroupFinderActivity (#160): one activity, several (the widest), and a filled maximum.
local function levels(key, i) local d = doors[key].list[i or 1]; return d.min .. "-" .. d.max end
eq(levels("lfg1"), "15-24", "Wailing Caverns: activity 796")
eq(levels("lfg17"), "30-46", "Scarlet Monastery: its four wings' widest range")
eq(levels("dm", 1) .. " " .. levels("dm", 2), "54-60 56-60", "Dire Maul: each wing its own")
eq(levels("lfg3273"), "13-20", "Hall of Thanes: a maximum now")
-- The five Forever dungeons new since 70532 (#158): their zone, Wowhead's guides' spot, the finder's levels.
for _, t in ipairs({
    { "lfg3267", 1449, 1, -6139.3, -1427.7, "58-60" },   -- The Shaper's Terrace, Un'Goro Crater 53, 7
    { "lfg3268", 1447, 1, 4225.9, -5254.7, "55-60" },    -- Blackmaw Hold, Azshara 39, 33
    { "lfg3269", 1445, 1, -2558.3, -4912.5, "48-55" },   -- Alcaz Prison, Dustwallow Marsh 75, 15
    { "lfg3270", 1434, 0, -12359.9, 880.8, "35-42" },    -- The Drowned City, Stranglethorn Vale 21, 28
    { "lfg3275", 2548, 0, -7727.7, -3783.2, "40-47" },   -- Krol'dok Stronghold, Riverglades 39, 39
}) do
    local e = doors[t[1]]
    check(e ~= nil, t[1] .. ": placed")
    if e then
        eq(e.zone, t[2], t[1] .. ": its zone")
        check(e.c == t[3] and math.abs(e.x - t[4]) < 0.1 and math.abs(e.y - t[5]) < 0.1, t[1] .. ": its spot")
        eq(levels(t[1]), t[6], t[1] .. ": its levels")
        eq(e.confidence, "hand", t[1] .. ": no client trigger near it")
    end
end

-- Transports: kinds, sides, destinations, and Auberdine's three piers.
local KINDS, SIDES = { ship = true, zeppelin = true, skyboat = true, tram = true }, { A = true, H = true, AH = true }
local names, auberdine = {}, 0
for _, t in ipairs(D.transports) do
    check(KINDS[t.kind], t.name .. ": kind")
    check(SIDES[t.sides], t.name .. ": side")
    check(isNum(t.c) and isNum(t.x) and isNum(t.y), t.name .. ": world position")
    check(#t.routes >= 1, t.name .. ": somewhere to go")
    names[t.name] = true
    if t.name == "Auberdine" then auberdine = auberdine + 1 end
end
for _, t in ipairs(D.transports) do
    for _, to in ipairs(t.routes) do check(names[to], t.name .. " -> " .. to .. ": a dock that exists") end
end
eq(auberdine, 3, "Auberdine's three piers stay three icons")
for _, z in ipairs({ "Orgrimmar", "Undercity", "Grom'gol Base Camp" }) do
    local found = false
    for _, t in ipairs(D.transports) do if t.name == z and t.kind == "zeppelin" and t.sides == "H" then found = true end end
    check(found, z .. ": a Horde zeppelin tower")
end
-- Zephras Isle's skyboats (#180): two routes, each Valanaar dock on the isle's own continent (2991), both sides.
local skyboats = {}
for _, t in ipairs(D.transports) do
    if t.kind == "skyboat" then skyboats[#skyboats + 1] = t.name .. "/" .. t.c .. "/" .. t.sides .. ">" .. table.concat(t.routes, ",") end
end
table.sort(skyboats)
eq(table.concat(skyboats, " "), "Dalaran/0/AH>Valanaar Thunder Bluff/1/AH>Valanaar Valanaar/2991/AH>Dalaran "
    .. "Valanaar/2991/AH>Thunder Bluff", "the skyboats: Dalaran and Thunder Bluff to Valanaar and back")

-- Zone levels and zone maps.
for uiMap, r in pairs(D.zones) do
    check(isNum(uiMap) and isNum(r[1]) and isNum(r[2]) and r[1] <= r[2] and r[2] <= 63, "zone " .. uiMap .. " levels")
end
eq(D.zones[1453], nil, "no level range for a city (Stormwind City)")
eq(D.zones[1411] and D.zones[1411][2], 10, "Durotar 1-10")
check(#D.zonemaps >= 40, "the zone maps for flight points (" .. #D.zonemaps .. ")")

-- Flight nodes hidden (#181): from TaxiNodes, by ID.
local H = D.taxiHidden or {}
for _, id in ipairs({ 84, 85, 86, 87 }) do eq(H[id], true, "the Eastern Plaguelands tower " .. id .. ": hidden") end
for _, id in ipairs({ 3206, 3207, 3208 }) do eq(H[id], true, "the retired node " .. id .. ": hidden") end
eq(H[62], "druid", "Nighthaven (Alliance): a druid's")
eq(H[63], "druid", "Nighthaven (Horde): a druid's")
for _, id in ipairs({ 2, 23, 67, 68, 69, 49 }) do eq(H[id], nil, "a flight master's node " .. id .. ": shown") end
-- Only nodes the API can return (a faction flag): Northshire Abbey's or a
-- transport's (Flags 1024) never are, so they aren't listed.
local ids = {}
for id in pairs(H) do ids[#ids + 1] = id end
table.sort(ids)
eq(table.concat(ids, ","), "59,60,62,63,84,85,86,87,3206,3207,3208", "  the whole list (71309)")

done("test_landmarks_data")
