local t0 = 1700000000
_G.time = function() return t0 end
_G.hooksecurefunc = function(t, name, f) if type(t) == "string" then local o = _G[t]; _G[t] = function(...) o(...); f(...) end else local o = t[name]; t[name] = function(...) o(...); f(...) end end end
FishNChillDB = { fishingKey = "F", prices = { [2] = { price = 1, timestamp = 1 } } }
FishNChillCharDB = { fishingSession = { start = t0, last = t0, active = 0, items = { [1] = { c = 1 } }, order = { 1 }, casts = 1, catches = 1 } }
local AUCTIONS = {}
C_AuctionHouse.ReplicateItems = function() end
C_AuctionHouse.GetNumReplicateItems = function() return #AUCTIONS end
C_AuctionHouse.GetReplicateItemInfo = function(i) local a = AUCTIONS[i + 1]; return nil, nil, a[2], nil, nil, nil, nil, nil, nil, a[3], nil, nil, nil, nil, nil, nil, a[1] end
Fire("PLAYER_LOGIN")
Fire("AUCTION_HOUSE_SHOW")
C_AuctionHouse.ReplicateItems()
NOW = 0
for i = 1, 3 do RunTimers() end
AUCTIONS = { { 1, 5, 500 }, { 1, 1, 90 }, { 2, 2, 60 }, { 3, 1, 1 } }
for i = 1, 8 do NOW = i; RunTimers() end
log("p1", FishNChillDB.prices[1].price, tostring(FishNChillDB.prices[1].median), "p2", FishNChillDB.prices[2].price, "p3", tostring(FishNChillDB.prices[3]), "last", FishNChillDB.lastFullScan)
for _, e in ipairs(FishNChillDB.ahScanLog) do log("  ", e.w) end
