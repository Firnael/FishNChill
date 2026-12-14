-- The log's price for an item, from Auctionator and from Scan AH: the fresher wins, ours on a tie.
local DAY = 86400
local t0 = 1700000000
_G.time = function() return t0 end
local theirs = { [13889] = { 250, 0 }, [6289] = { 90, 3 }, [13757] = { 500, 1 } }
_G.Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return theirs[id] and theirs[id][1] end,
  GetAuctionAgeByItemID = function(_, id) return theirs[id] and theirs[id][2] end,
} } }
FishNChillDB = { fishingKey = "F", prices = {
  [6289] = { price = 70, timestamp = t0 - DAY }, [13757] = { price = 400, timestamp = t0 - 5 * DAY } } }
Fire("PLAYER_LOGIN")
log("only Auctionator has it", NS.ItemPrice(13889))
log("ours is fresher", NS.ItemPrice(6289))
log("Auctionator is fresher", NS.ItemPrice(13757))
log("nobody has it", tostring(NS.ItemPrice(1)))
FishNChillDB.fishingAuctionator = false
log("option off", tostring(NS.ItemPrice(13889)), NS.ItemPrice(13757))
