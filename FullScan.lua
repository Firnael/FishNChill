-- Fish 'n' Chill: reading a full Auction House scan another addon asked for.
--
-- Auctionator, TSM and the like ask for every auction at once (C_AuctionHouse.ReplicateItems, or
-- QueryAuctionItems with getAll on the older API). The server answers one such request per account
-- every 15 minutes, whoever sends it. Fish 'n' Chill never sends one, but it hooks both calls
-- (after them, so the other addon's call is untouched) and, while the Auction House is open and no
-- Scan AH runs, reads the answer too: every price the log cares about, with its ladder, for free.
-- FishNChillDB.lastFullScan keeps when the last request went out.
--
-- The answer arrives in parts, with its event at the first part, or on WoW: Forever not at all. So
-- the number of auctions is checked every second; once it has changed (or the event came) and
-- stays put for SETTLE seconds, it's all there. Nothing within GIVE_UP seconds means the server
-- didn't answer. The auctions are then read a slice per frame (SLICE_MS of work, or SLICE_COUNT
-- auctions without a profiler clock) so tens of thousands of them don't freeze the game.

local _, ns = ...
local L = ns.L

local COOLDOWN = 15 * 60
local GIVE_UP = 120
local SETTLE = 4
local SLICE_MS = 12
local SLICE_COUNT = 300

local reading                  -- { api = "modern" | "legacy", event, eventSeen } while reading
local generation = 0           -- bumped to drop the pending steps of a read that ended
local auctionHouseOpen = false
local frame = CreateFrame("Frame")

-- Seconds until the server would answer another full scan.
function ns.AHFullScanWait()
    local last = tonumber(ns.DB().lastFullScan)
    if not last then return 0 end
    return math.max(0, COOLDOWN - (time() - last))
end

function ns.FullScanReading() return reading ~= nil end

local function IsAuctionHouseOpen()
    if auctionHouseOpen then return true end
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return true end
    return AuctionFrame ~= nil and AuctionFrame:IsShown()
end

local function AuctionCount()
    local ok, n
    if reading.api == "legacy" then ok, n = pcall(GetNumAuctionItems, "list") else ok, n = pcall(C_AuctionHouse.GetNumReplicateItems) end
    return ok and tonumber(n) or 0
end

-- Both APIs list an auction's fields in the same order: count 3rd, buyout 10th, item id 17th.
local function Auction(index)
    if reading.api == "legacy" then return GetAuctionItemInfo("list", index) end
    return C_AuctionHouse.GetReplicateItemInfo(index)
end

local function Stop(why)
    if not reading then return end
    reading = nil
    generation = generation + 1
    frame:UnregisterAllEvents()
    ns.ScanLog("full scan read: " .. why)
end

-- The items worth pricing: what the log holds and anything priced before, so old prices freshen.
-- Not the whole market: the saved file would swell with things the log never shows.
local function Wanted()
    local wanted = {}
    for _, id in ipairs(ns.FishingLogItemIDs()) do wanted[id] = true end
    for id in pairs(type(ns.DB().prices) == "table" and ns.DB().prices or {}) do
        if type(id) == "number" then wanted[id] = true end
    end
    return wanted
end

local function Save(byItem, total)
    Stop(("read %d auctions"):format(total))
    if total == 0 then return end   -- an empty answer is the server failing, not an empty market
    local saved = 0
    for id, units in pairs(byItem) do
        local cheapest
        for price in pairs(units) do
            if not cheapest or price < cheapest then cheapest = price end
        end
        if cheapest then
            ns.SavePrice(id, cheapest, units, false)
            saved = saved + 1
        end
    end
    ns.FishingLogRefresh()
    if saved > 0 then
        ns.Print(ns.TAG .. " " .. (saved == 1 and L["Another addon's full Auction House scan gave 1 new price."]
            or L["Another addon's full Auction House scan gave %d new prices."]:format(saved)))
    end
end

local function ReadAll()
    local mine = generation
    local first = reading.api == "legacy" and 1 or 0
    local total = AuctionCount()
    local last = first + total - 1
    local index = first
    local wanted, byItem = Wanted(), {}
    ns.ScanLog(("full scan: reading %d auctions (%s)"):format(total, reading.eventSeen and "event came" or "no event"))

    local function Slice()
        if generation ~= mine or not reading then return end
        local clock = debugprofilestop
        local began = clock and clock()
        local stop = clock and last or math.min(index + SLICE_COUNT - 1, last)
        local i = index
        while i <= stop do
            if began and (i - index) % 100 == 99 and clock() - began > SLICE_MS then stop = i end
            local ok, _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = pcall(Auction, i)
            count, buyout = tonumber(count), tonumber(buyout)
            if ok and not ns.IsSecretV(itemID) and wanted[itemID] and count and count > 0 and buyout and buyout > 0 then
                local unit = math.floor(buyout / count + 0.5)
                local units = byItem[itemID] or {}
                byItem[itemID] = units
                units[unit] = (units[unit] or 0) + count
            end
            i = i + 1
        end
        index = stop + 1
        if index > last then   -- more may have come in while reading
            local now = AuctionCount()
            if now > total then total, last = now, first + now - 1 end
        end
        if index <= last then C_Timer.After(0, Slice) else Save(byItem, total) end
    end
    Slice()
end

local function Begin(api)
    generation = generation + 1
    local mine = generation
    reading = { api = api, event = api == "legacy" and "AUCTION_ITEM_LIST_UPDATE" or "REPLICATE_ITEM_LIST_UPDATE" }
    pcall(frame.RegisterEvent, frame, reading.event)   -- a client without it: the polling still sees the data
    pcall(frame.RegisterEvent, frame, "AUCTION_HOUSE_CLOSED")
    ns.ScanLog("full scan: reading another addon's (" .. api .. " API)")
    local started, before = GetTime(), AuctionCount()
    local previous, still, moved = before, 0, false
    local function Poll()
        if generation ~= mine or not reading then return end
        local count = AuctionCount()
        moved = moved or count ~= before   -- once moved, always: the new answer may end on the old count
        if not (count > 0 and (moved or reading.eventSeen)) then
            if GetTime() - started >= GIVE_UP then Stop("no answer") return end
        elseif count == previous then
            still = still + 1
            if still >= SETTLE then ReadAll() return end
        else
            ns.ScanLog(("full scan: %d auctions so far"):format(count))
            still = 0
        end
        previous = count
        C_Timer.After(1, Poll)
    end
    Poll()
end

frame:SetScript("OnEvent", function(_, event)
    if not reading then return end
    if event == "AUCTION_HOUSE_CLOSED" then
        Stop("the Auction House closed")
    elseif event == reading.event then
        reading.eventSeen = true   -- may come with the first part only; the polling waits for the rest
    end
end)

-- Another addon asked: the account's cooldown starts, and the answer is read when we can.
local function Requested(api)
    ns.DB().lastFullScan = time()
    local busy = ns.ScanRunning() and "Scan AH running" or reading and "already reading one"
        or not IsAuctionHouseOpen() and "Auction House closed"
    if busy then
        ns.ScanLog("another addon asked for a full scan (" .. api .. " API), not read: " .. busy)
        return
    end
    Begin(api)
end

-- The hooks go on the functions in place: if something swaps one for another, it's hooked again.
local hookedModern, hookedLegacy
local function Hook()
    if not hooksecurefunc then return end
    if C_AuctionHouse and C_AuctionHouse.ReplicateItems and C_AuctionHouse.ReplicateItems ~= hookedModern then
        hooksecurefunc(C_AuctionHouse, "ReplicateItems", function() Requested("modern") end)
        hookedModern = C_AuctionHouse.ReplicateItems
    end
    if QueryAuctionItems and QueryAuctionItems ~= hookedLegacy then
        hooksecurefunc("QueryAuctionItems", function(_, _, _, _, _, _, getAll)
            if getAll then Requested("legacy") end
        end)
        hookedLegacy = QueryAuctionItems
    end
end
pcall(Hook)

-- Whether the Auction House is open, from its own events (the frames are checked too, for a hook
-- that fires before the first of them); the hooks are checked again at each opening.
local watch = CreateFrame("Frame")
watch:RegisterEvent("AUCTION_HOUSE_SHOW")
watch:RegisterEvent("AUCTION_HOUSE_CLOSED")
watch:SetScript("OnEvent", function(_, event)
    auctionHouseOpen = event == "AUCTION_HOUSE_SHOW"
    if auctionHouseOpen then pcall(Hook) end
end)
