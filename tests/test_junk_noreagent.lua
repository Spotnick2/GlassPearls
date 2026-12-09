-- Sell junk & repair (#157) on a client whose Enum.BagIndex names no reagent
-- bag: Bags.REAGENT is nil, the seller reads bags 0-4 only, and a stack in
-- container 5 is neither sold nor marked.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

Enum.BagIndex.ReagentBag = nil
WoW.items[101] = { name = "Broken Fang", price = 5, quality = 0, classID = 15 }
WoW.bags = { [0] = { size = 16, items = { [1] = { id = 101 } } },
             [5] = { size = 4, items = { [1] = { id = 101, count = 2 } } } }

local GP = loadAddon()
local J = GP.Junk
eq(GP.Bags.REAGENT, nil, "no reagent bag in the client's enum: Bags.REAGENT nil")
eq(table.concat(J.BAGS, ","), "0,1,2,3,4", "  the seller reads bags 0-4")
check(not J.SellsFrom(5), "  container 5 isn't one of its bags")
local ids = {}
for _, e in ipairs(J.Candidates()) do ids[#ids + 1] = e.bag .. ":" .. e.slot end
eq(table.concat(ids, ","), "0:1", "  only the backpack's grey is a candidate")
done("test_junk_noreagent")
