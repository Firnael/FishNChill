-- Fish 'n' Chill: what an item is worth to the log.
--
-- Two sources: the prices Scan AH (AHScan.lua) and the full-scan reader (FullScan.lua) save
-- through ns.SavePrice (their shape is below), and Auctionator's own when it's installed and the
-- `fishingAuctionator` option is on (the default). The log takes the fresher of the two.

local _, ns = ...
local L = ns.L

-- Auctionator's public API (Auctionator.API.v1) answers from its scans and from every Auction House
-- page it has seen. It raises on arguments it doesn't like and older versions lack some functions,
-- so every call is guarded. The link goes first (it tells quality ranks apart), then the id.
local CALLER = "FishNChill"

local function Ask(api, byLink, byID, itemID, link)
    local ok, answer
    if link and type(api[byLink]) == "function" then ok, answer = pcall(api[byLink], CALLER, link) end
    if not (ok and tonumber(answer)) and type(api[byID]) == "function" then
        ok, answer = pcall(api[byID], CALLER, itemID)
    end
    return ok and tonumber(answer) or nil
end

-- Auctionator's unit price and its age in days (nil when it doesn't say), or nil. (Not named after
-- the addon: that would hide its global from this very function.)
local function AuctionatorPrice(itemID, link)
    local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
    if type(api) ~= "table" then return nil end
    local price = Ask(api, "GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", itemID, link)
    if not price or price <= 0 then return nil end
    return price, Ask(api, "GetAuctionAgeByItemLink", "GetAuctionAgeByItemID", itemID, link)
end

-- The unit price of an item, or nil. Auctionator only dates its prices to the day, so both are
-- compared in whole days: ours wins a tie (exact, and taken on purpose), Auctionator wins when it
-- is strictly fresher, and an Auctionator price of unknown age never beats ours.
function ns.ItemPrice(itemID, link)
    local db = type(FishNChillDB) == "table" and FishNChillDB or {}
    local entry = type(db.prices) == "table" and db.prices[itemID] or nil
    local ours = type(entry) == "table" and tonumber(entry.price) or nil
    if db.fishingAuctionator == false then return ours end
    local theirs, theirDays = AuctionatorPrice(itemID, link)
    if not theirs then return ours end
    if not ours then return theirs end
    local ourDays = math.floor((time() - (tonumber(entry.timestamp) or 0)) / 86400)
    if theirDays and theirDays < ourDays then return theirs end
    return ours
end

-----------------------------
-- Saved prices and ladders
-----------------------------
-- FishNChillDB.prices[itemID] = { price, timestamp [, ladder, median, partial] }. `price` is the
-- cheapest unit price in copper, what the log values items at; `timestamp` is when it was read.
--
-- When an answer lists the auctions one by one (a full scan, or an item searched on its own), the
-- entry also gets the ladder: how many units sell at each price, flat as { p1, q1, p2, q2, ... },
-- cheapest first. At most LADDER_STEPS steps are kept to keep the saved file small; the dearer
-- rest is folded into the last step at its average price, so the supply stays whole. `median` is
-- the price of the middle unit across all steps, before folding (one stray cheap or absurd auction
-- doesn't move it). `partial`: the answer only held the cheapest auctions, so the ladder is a
-- floor of the supply and there's no median. A search over many items only gives the cheapest,
-- so its entries have `price` alone, as do entries saved before ladders existed.
local LADDER_STEPS = 40

-- From { [unit price] = units } to the flat ladder and the median; nil for nothing.
local function Ladder(units)
    if type(units) ~= "table" then return nil end
    local prices, supply = {}, 0
    for price, n in pairs(units) do
        prices[#prices + 1] = price
        supply = supply + n
    end
    if #prices == 0 then return nil end
    table.sort(prices)

    local median, counted = nil, 0
    for _, price in ipairs(prices) do
        counted = counted + units[price]
        if counted >= supply / 2 then
            median = price
            break
        end
    end

    local flat = {}
    local kept = math.min(#prices, LADDER_STEPS - 1)
    for i = 1, kept do
        flat[#flat + 1] = prices[i]
        flat[#flat + 1] = units[prices[i]]
    end
    if #prices > kept then
        local n, copper = 0, 0
        for i = kept + 1, #prices do
            n = n + units[prices[i]]
            copper = copper + units[prices[i]] * prices[i]
        end
        flat[#flat + 1] = math.floor(copper / n + 0.5)
        flat[#flat + 1] = n
    end
    return flat, median
end

-- An entry's ladder if it has a sound one: saved data is never trusted to have the right shape.
local function SavedLadder(entry)
    local ladder = type(entry) == "table" and entry.ladder
    if type(ladder) ~= "table" or #ladder < 2 or #ladder % 2 ~= 0 then return nil end
    for _, v in ipairs(ladder) do
        if type(v) ~= "number" or v < 0 then return nil end
    end
    return ladder
end

local function Supply(ladder)
    local n = 0
    for i = 2, #ladder, 2 do n = n + ladder[i] end
    return n
end

-- The middle unit's price read off a folded ladder, for an entry without its own median.
local function LadderMedian(ladder)
    local half, counted = Supply(ladder) / 2, 0
    for i = 1, #ladder, 2 do
        counted = counted + ladder[i + 1]
        if counted >= half then return ladder[i] end
    end
    return ladder[#ladder - 1]
end

-- Saves an item's cheapest unit price, with its ladder when `units` ({ [unit price] = units }) came
-- with the answer. The entry is replaced whole, so a ladder never outlives the price it went with.
function ns.SavePrice(itemID, price, units, partial)
    local db = ns.DB()
    if type(db.prices) ~= "table" then db.prices = {} end
    local entry = { price = price, timestamp = time() }
    local ladder, median = Ladder(units)
    if ladder then
        entry.ladder = ladder
        if partial then entry.partial = true else entry.median = median end
    end
    db.prices[itemID] = entry
end

-- The market under an item's tooltip in the log, when its price came with a ladder: how many are
-- for sale, and the median.
function ns.AHMarketLine(itemID)
    local db = type(FishNChillDB) == "table" and FishNChillDB or {}
    local entry = type(db.prices) == "table" and db.prices[itemID] or nil
    local ladder = SavedLadder(entry)
    if not ladder then return nil end
    local supply = Supply(ladder)
    if entry.partial then return L["At least %d on sale at the Auction House."]:format(supply) end
    return L["%d on sale at the Auction House, median %s."]:format(supply, ns.Money(tonumber(entry.median) or LadderMedian(ladder)))
end
