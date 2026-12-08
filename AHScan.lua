-- Fish 'n' Chill: Scan AH, the log's button that prices its items at the Auction House.
--
-- The items go out in lists of LIST_SIZE (C_AuctionHouse.SearchForItemKeys, the browse search the
-- Buy tab uses: the tab then shows them). The answer gives each listed item's lowest price; an item
-- missing from it is asked again in a second list, and only one missing twice counts as not for
-- sale. That second look matters: a browse answer doesn't say which request it answers, and one
-- cut short or meant for someone else would otherwise mark nearly everything unsold (Oct 2026: a
-- first scan priced 7 of 56 that way). A list refused or unanswered twice ends the lists: what's
-- left is searched one item at a time (SendSearchQuery), which also gives the item's ladder.
--
-- The Auction House runs one search at a time, a new one replacing the one still waiting, and one
-- sent while it's throttled never answers. So: one request of ours at a time, sent only when the
-- throttle is ready and nobody else's search (the Buy tab's, another addon's) is waiting, each wait
-- capped at WAIT_CAP seconds. Other searches are spotted by hooks put after the search functions
-- as this file loads, so even the favourites search the Buy tab sends on opening is seen. An answer
-- naming an item we didn't ask for is someone else's, and our list goes again once it's done
-- (SWAPS_MAX times per scan). A request unanswered after ANSWER_WAIT seconds is sent once more.
--
-- Prices are saved as they arrive, so a scan cut short keeps what it found, and an item nobody sells
-- keeps its old price. Progress shows on the button (LogWindow.lua); clicking it again stops the
-- scan. FishNChillDB.ahScanLog keeps the last LOG_MAX steps, to read after a scan that went wrong
-- (debug mode prints them live).

local _, ns = ...
local L = ns.L

local LIST_SIZE = 30
local WAIT_CAP = 3
local OTHERS_WAIT = 3
local ANSWER_WAIT = 3
local POLL = 0.5
local SWAPS_MAX = 5
local ROWS_MAX = 500           -- listings read for one item's ladder
local LOG_MAX = 40

local AH = C_AuctionHouse
local scan                     -- the scan under way (see ns.ScanAH)
local othersSince = 0          -- GetTime() of someone else's unanswered search, 0 for none
local ourCall = false          -- one of our own search calls is running (the hooks see it too)
local hookedTable
local polling = false
local frame = CreateFrame("Frame")
local Pump

function ns.ScanRunning() return scan ~= nil end

function ns.ScanLog(text)
    local db = ns.DB()
    local log = type(db.ahScanLog) == "table" and db.ahScanLog or {}
    log[#log + 1] = { t = time(), w = text }
    while #log > LOG_MAX do table.remove(log, 1) end
    db.ahScanLog = log
    ns.DevPrint("Scan AH: " .. text)
end

local function Say(text) ns.Print(ns.TAG .. " " .. text) end

local function ShowProgress()
    ns.ScanProgress(scan and scan.done, scan and scan.total)
end

-----------------------------
-- Ending
-----------------------------
local function Outcome(s)
    local parts = { s.priced == 1 and L["1 price updated."] or L["%d prices updated."]:format(s.priced) }
    if s.none > 0 then
        parts[#parts + 1] = s.none == 1 and L["1 isn't on sale at the moment."]
            or L["%d aren't on sale at the moment."]:format(s.none)
    end
    if s.missed > 0 then
        parts[#parts + 1] = s.missed == 1 and L["1 item got no answer; scan again to retry it."]
            or L["%d items got no answer; scan again to retry them."]:format(s.missed)
    end
    return table.concat(parts, " ")
end

local function Finish(how)
    local s = scan
    if not s then return end
    scan = nil
    frame:UnregisterAllEvents()
    ShowProgress()
    ns.FishingLogRefresh()   -- the log reads prices as it draws
    ns.ScanLog(("%s: %d priced, %d not for sale, %d no answer"):format(how, s.priced, s.none, s.missed))
    local opening
    if how == "closed" then
        opening = L["Scan stopped: the Auction House closed."]
    elseif how == "stopped" then
        opening = L["Scan stopped."]
    else
        opening = L["Scan finished."]
    end
    Say(opening .. " " .. Outcome(s))
end

-----------------------------
-- Requests
-----------------------------
local function ByPrice()
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    return { { sortOrder = order, reverseSort = false } }
end

local function KeyFor(itemID)
    if AH.MakeItemKey then
        local ok, key = pcall(AH.MakeItemKey, itemID)
        if ok and type(key) == "table" then return key end
    end
    return { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

-- Calls the Auction House as ourselves, so the hooks know it isn't someone else's search.
local function Send(fn, ...)
    ourCall = true
    local ok = pcall(fn, ...)
    ourCall = false
    return ok
end

local function Next()
    ShowProgress()
    C_Timer.After(0, Pump)
end

-- One item searched on its own is settled (`result`: priced, none or missed): on to the next.
local function SingleDone(result)
    local s = scan
    s[result] = s[result] + 1
    s.done = s.done + 1
    s.single, s.tries, s.out = s.single + 1, 1, nil
    Next()
end

-- A list to send again: pushed aside by another search (up to SWAPS_MAX per scan), or refused or
-- unanswered (once). After that, lists don't work here: all that's left goes one item at a time.
local function Resend(list, pushedAside)
    local s = scan
    s.out = nil
    local n = #list.ids
    if pushedAside and s.swaps < SWAPS_MAX then
        s.swaps = s.swaps + 1
        table.insert(s.lists, 1, list)
        ns.ScanLog("list of " .. n .. ": another search took its place, asked again")
    elseif list.tries < 2 then
        list.tries = list.tries + 1
        table.insert(s.lists, 1, list)
        ns.ScanLog("list of " .. n .. ": no answer or refused, asked again")
    else
        ns.ScanLog("list of " .. n .. ": no answer twice, the rest one item at a time")
        table.insert(s.lists, 1, list)
        for _, rest in ipairs(s.lists) do
            for _, id in ipairs(rest.ids) do s.singles[#s.singles + 1] = id end
        end
        s.lists = {}
    end
    C_Timer.After(0, Pump)
end

local function NewList(ids, second)
    local list = { kind = "list", ids = ids, asked = {}, tries = 1, second = second }
    for _, id in ipairs(ids) do list.asked[id] = true end
    return list
end

-- A whole answer to a list: each item's lowest price. The missing ones get a second look; missing
-- from that too, they're not for sale.
local function ListDone(list)
    local s = scan
    local priced = {}
    for _, r in ipairs(list.results) do
        local id, price = r.itemKey.itemID, tonumber(r.minPrice)
        if price and price > 0 and not priced[id] then
            ns.SavePrice(id, price)
            priced[id] = true
            s.priced = s.priced + 1
        end
    end
    local missing = {}
    for _, id in ipairs(list.ids) do
        if not priced[id] then missing[#missing + 1] = id end
    end
    local found = #list.ids - #missing
    s.out = nil
    if #missing > 0 and not list.second then
        table.insert(s.lists, 1, NewList(missing, true))
        s.done = s.done + found
        ns.ScanLog(("list of %d: %d priced, %d asked again"):format(#list.ids, found, #missing))
    else
        s.none = s.none + #missing
        s.done = s.done + #list.ids
        ns.ScanLog(("%s of %d: %d priced, %d not for sale"):format(list.second and "second look" or "list", #list.ids, found, #missing))
    end
    Next()
end

-- Sends the next request, if none of ours is out and the Auction House is free for it.
Pump = function()
    local s = scan
    if not s or s.out then return end
    local list = s.lists[1]
    if not list and s.single > #s.singles then Finish("done") return end
    local now = GetTime()
    local othersBusy = othersSince > 0 and now - othersSince < OTHERS_WAIT
    local throttled = AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady()
    if othersBusy or throttled then   -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY or the poll comes back
        s.waitingSince = s.waitingSince or now
        if now - s.waitingSince < WAIT_CAP then return end
    end
    s.waitingSince = nil
    if list then
        table.remove(s.lists, 1)
        local keys = {}
        for i, id in ipairs(list.ids) do keys[i] = KeyFor(id) end
        list.sentAt, list.results, list.pushedAside = now, {}, false
        s.out = list
        ns.ScanLog((list.second and "second look at %d sent" or "list of %d sent"):format(#list.ids))
        if not Send(AH.SearchForItemKeys, keys, ByPrice()) then Resend(list) end
    else
        local id = s.singles[s.single]
        s.out = { kind = "single", id = id, sentAt = now }
        Send(AH.SendSearchQuery, KeyFor(id), ByPrice(), false)
    end
end

-- Every POLL seconds while scanning: a request silent for ANSWER_WAIT goes again (a list, through
-- Resend; a single item once, then it's missed), and a capped wait can end.
local function Poll()
    polling = false
    local s = scan
    if not s then return end
    local out = s.out
    if out and GetTime() - out.sentAt >= ANSWER_WAIT then
        if out.kind == "list" then
            Resend(out)
        elseif s.tries < 2 then
            s.tries, s.out = s.tries + 1, nil
        else
            ns.ScanLog("item " .. tostring(out.id) .. ": no answer twice")
            SingleDone("missed")
        end
    end
    Pump()
    if scan and not polling then
        polling = true
        C_Timer.After(POLL, Poll)
    end
end

-----------------------------
-- Answers
-----------------------------
local function OthersAnswered()
    othersSince = 0
    C_Timer.After(0, Pump)
end

-- Browse results: our list's answer (or a page of it), or someone else's.
local function BrowseAnswer(added)
    othersSince = 0                -- whoever asked, the browse search out there has answered
    local s = scan
    local list = s and s.out and s.out.kind == "list" and s.out or nil
    if not list then C_Timer.After(0, Pump) return end
    if list.pushedAside then       -- this answers the search that replaced ours
        ns.ScanLog("the answer to a search sent after ours")
        Resend(list, true)
        return
    end
    local rows = added
    if type(rows) ~= "table" then
        local ok, all = pcall(AH.GetBrowseResults)
        rows = ok and type(all) == "table" and all or {}
        list.results = {}
    end
    for _, r in ipairs(rows) do
        local id = type(r) == "table" and type(r.itemKey) == "table" and r.itemKey.itemID
        if ns.IsSecretV(id) or not list.asked[id] then
            ns.ScanLog("an answer naming an item not asked: someone else's")
            Resend(list, true)
            return
        end
        list.results[#list.results + 1] = r
    end
    if not AH.HasFullBrowseResults or AH.HasFullBrowseResults() then
        ListDone(list)
    else
        list.sentAt = GetTime()
        if not Send(AH.RequestMoreBrowseResults) then Resend(list) end
    end
end

-- One item's listings, cheapest first, as (unit price, units) from row(i): the cheapest is its
-- price and everything loaded (up to ROWS_MAX) builds its ladder, partial when more rows exist.
local function SingleAnswer(count, row, complete)
    local s = scan
    local cheapest, units, partial
    pcall(function()
        local n = tonumber(count()) or 0
        for i = 1, math.min(n, ROWS_MAX) do
            local unit, qty = row(i)
            if unit and unit > 0 and qty and qty > 0 then
                if not cheapest or unit < cheapest then cheapest = unit end
                units = units or {}
                units[unit] = (units[unit] or 0) + qty
            end
        end
        partial = n > ROWS_MAX or (complete ~= nil and not complete()) or false
    end)
    if cheapest then
        ns.SavePrice(s.out.id, cheapest, units, partial)
        SingleDone("priced")
    else
        SingleDone("none")
    end
end

local function Awaited(itemID)
    local out = scan and scan.out
    return out and out.kind == "single" and not ns.IsSecretV(itemID) and itemID == out.id
end

-- A commodity: each listing has a unit price and a quantity.
local function CommodityAnswer(itemID)
    if not Awaited(itemID) then
        if othersSince > 0 then OthersAnswered() end
        return
    end
    SingleAnswer(
        function() return AH.GetNumCommoditySearchResults(itemID) end,
        function(i)
            local r = AH.GetCommoditySearchResultInfo(itemID, i)
            if type(r) ~= "table" then return nil end
            return tonumber(r.unitPrice), tonumber(r.quantity) or 0
        end,
        AH.HasFullCommoditySearchResults and function() return AH.HasFullCommoditySearchResults(itemID) end)
end

-- An item: listings may be stacks, priced per item from their buyout (those without one skipped).
local function ItemAnswer(itemKey)
    if type(itemKey) ~= "table" or not Awaited(itemKey.itemID) then
        if othersSince > 0 then OthersAnswered() end
        return
    end
    SingleAnswer(
        function() return AH.GetNumItemSearchResults(itemKey) end,
        function(i)
            local r = AH.GetItemSearchResultInfo(itemKey, i)
            local buyout = r and tonumber(r.buyoutAmount)
            if not buyout or buyout <= 0 then return nil end
            local qty = math.max(1, tonumber(r.quantity) or 1)
            return math.floor(buyout / qty + 0.5), qty
        end,
        AH.HasFullItemSearchResults and function() return AH.HasFullItemSearchResults(itemKey) end)
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "AUCTION_HOUSE_CLOSED" then
        Finish("closed")
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
        CommodityAnswer((...))
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        ItemAnswer((...))
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        BrowseAnswer(nil)
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        BrowseAnswer((...))
    elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        local out = scan and scan.out
        othersSince = 0
        if out and out.kind == "list" then
            ns.ScanLog("a list refused")
            Resend(out, out.pushedAside)
        else
            C_Timer.After(0, Pump)
        end
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        C_Timer.After(0, Pump)   -- after whatever the Auction House had queued
    end
end)

-----------------------------
-- Other people's searches
-----------------------------
-- A search that isn't ours: ours waits for its answer, and a list of ours it replaced goes again.
local function OthersSearch()
    if ourCall then return end
    othersSince = GetTime()
    local out = scan and scan.out
    if out and out.kind == "list" then out.pushedAside = true end
end

-- The next page of a browse search isn't a new search: nothing of ours was replaced.
local function OthersNextPage()
    if ourCall then return end
    othersSince = GetTime()
end

local function HookSearches()
    if hookedTable == AH or not (AH and hooksecurefunc) then return end
    hookedTable = AH
    for _, name in ipairs({ "SearchForFavorites", "SendBrowseQuery", "SearchForItemKeys", "SendSearchQuery" }) do
        if AH[name] then hooksecurefunc(AH, name, OthersSearch) end
    end
    if AH.RequestMoreBrowseResults then hooksecurefunc(AH, "RequestMoreBrowseResults", OthersNextPage) end
end
HookSearches()

-----------------------------
-- The button
-----------------------------
local EVENTS = { "AUCTION_HOUSE_CLOSED", "COMMODITY_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE" }

-- Starts a scan of the log's items, or stops the one running.
function ns.ScanAH()
    if scan then Finish("stopped") return end
    if ns.FullScanReading() then
        Say(L["Another addon's full Auction House scan is being read; try again in a moment."])
        return
    end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        Say(L["The Auction House needs to be open."])
        return
    end
    local items, seen = {}, {}
    for _, id in ipairs(ns.FishingLogItemIDs()) do
        if id and not seen[id] then
            items[#items + 1] = id
            seen[id] = true
        end
    end
    if #items == 0 then
        Say(L["Your log is empty, so there's nothing to price."])
        return
    end

    HookSearches()
    scan = { total = #items, lists = {}, singles = {}, single = 1, tries = 1, swaps = 0,
        done = 0, priced = 0, none = 0, missed = 0 }
    if AH.SearchForItemKeys then
        for first = 1, #items, LIST_SIZE do
            local ids = {}
            for i = first, math.min(#items, first + LIST_SIZE - 1) do ids[#ids + 1] = items[i] end
            scan.lists[#scan.lists + 1] = NewList(ids)
        end
    else
        scan.singles = items
    end
    for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end   -- one a client lacks is skipped
    ns.ScanLog(("start: %d items, %d lists"):format(#items, #scan.lists))
    Say(L["Looking up %d items at the Auction House..."]:format(#items))
    ShowProgress()
    Pump()
    if not polling then
        polling = true
        C_Timer.After(POLL, Poll)
    end
end
