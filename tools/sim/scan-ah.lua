local function dump(v, ind)
  ind = ind or ""
  if type(v) ~= "table" then return tostring(v) end
  local keys = {} for k in pairs(v) do keys[#keys+1] = k end
  table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out+1] = ind .. "  " .. tostring(k) .. " = " .. dump(v[k], ind .. "  ") end
  return "{\n" .. table.concat(out, "\n") .. "\n" .. ind .. "}"
end
local t0 = 1700000000
_G.time = function() return t0 end
local ids = {}
for i = 1, 35 do ids[i] = 1000 + i end
FishNChillDB = { fishingKey = "F" }
FishNChillCharDB = { fishingSession = { start = t0, last = t0, active = 0, items = {}, order = ids, casts = 1, catches = 1 } }
for _, id in ipairs(ids) do FishNChillCharDB.fishingSession.items[id] = { c = 1, n = "I" .. id, q = 1 } end
Fire("PLAYER_LOGIN")
_G.AuctionHouseFrame = { IsShown = function() return true end }
local sent = {}
C_AuctionHouse.SearchForItemKeys = function(keys) sent[#sent+1] = "list" .. #keys; LASTKEYS = keys end
C_AuctionHouse.SendSearchQuery = function(key) sent[#sent+1] = "single" .. key.itemID end
C_AuctionHouse.HasFullBrowseResults = function() return true end
C_AuctionHouse.GetNumCommoditySearchResults = function() return 3 end
C_AuctionHouse.GetCommoditySearchResultInfo = function(id, i) return ({ { unitPrice = 50, quantity = 10 }, { unitPrice = 50, quantity = 5 }, { unitPrice = 80, quantity = 30 } })[i] end
C_AuctionHouse.HasFullCommoditySearchResults = function() return true end
Fire("AUCTION_HOUSE_SHOW")
NS.ScanAH()
RunTimers()
-- answer first list of 30 with 20 items
local res = {}
for i = 1, 20 do res[i] = { itemKey = { itemID = LASTKEYS[i].itemID }, minPrice = 100 + i } end
Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", res)
RunTimers()
-- second look: answer with 2 more
res = { { itemKey = { itemID = LASTKEYS[1].itemID }, minPrice = 7 }, { itemKey = { itemID = LASTKEYS[2].itemID }, minPrice = 8 } }
Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", res)
RunTimers()
-- next list (5 items): fail twice -> singles
Fire("AUCTION_HOUSE_BROWSE_FAILURE"); RunTimers()
Fire("AUCTION_HOUSE_BROWSE_FAILURE"); RunTimers()
for k = 1, 5 do Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 1030 + k); RunTimers() end
log("sent", table.concat(sent, " "))
log("PRICES", dump(FishNChillDB.prices))
log("SCANLOG", #FishNChillDB.ahScanLog)
for _, e in ipairs(FishNChillDB.ahScanLog) do log("  ", e.w) end
log("MARKET", tostring(NS.AHMarketLine(1031)))
