-- Fish 'n' Chill: a fishing session as data, and what the game tells about a catch.
--
-- A session is { start, last, active, items, order } plus what the Fishing Log adds to it (casts,
-- catches, latest, skill0, skillName, gain, hidden, closeSaid). Times are time() seconds, so a
-- session lives through a reload or a relog. Only time spent at it counts: each activity adds the
-- seconds since the one before, at most `idle`, so a break doesn't drag the per-hour figures down.
-- Items: items[id] = { n = name, i = icon, q = quality, l = link, c = count }, and order lists the
-- ids as they first came.
--
-- The functions on ns.Session only work on the tables they're given (plus the price lookup), so
-- they can be checked outside the game.

local _, ns = ...

local Session = {}
ns.Session = Session

local HISTORY_ICONS = 8        -- the items a History entry keeps

function Session.New(now)
    return { start = now, last = now, active = 0, items = {}, order = {} }
end

-- Something happened at `now`: the gap since the last activity counts, up to `idle` seconds.
function Session.Touch(s, now, idle)
    local gap = now - (s.last or now)
    if gap > 0 then s.active = (s.active or 0) + math.min(gap, idle) end
    s.last = now
end

-- Seconds of the session so far, the current gap counted up to `idle`.
function Session.Elapsed(s, now, idle)
    local gap = math.max(0, math.min(now - (s.last or now), idle))
    return (s.active or 0) + gap
end

-- Over: nothing for more than `gap` seconds (or no session at all).
function Session.Stale(s, now, gap)
    return s == nil or now - (s.last or 0) > gap
end

-- `count` more of an item ({ id, link, name, icon, quality }); the newest details win.
function Session.Add(s, item, count)
    local e = s.items[item.id]
    if not e then
        e = { c = 0 }
        s.items[item.id] = e
        s.order[#s.order + 1] = item.id
    end
    e.c = e.c + count
    e.l = item.link or e.l
    e.n = item.name or e.n
    e.i = item.icon or e.i
    e.q = item.quality or e.q
end

-- The items as rows for the window, with their value, and the total (nil until something has a
-- price). Most first, then by name; "value" puts the most valuable first.
function Session.Rows(s, sortBy)
    local rows, total = {}, nil
    for _, id in ipairs(s.order) do
        local e = s.items[id]
        if e then
            local price = ns.ItemPrice(id, e.l)
            local value = price and price * e.c or nil
            if value then total = (total or 0) + value end
            rows[#rows + 1] = { id = id, link = e.l, name = e.n, icon = e.i, quality = e.q, count = e.c, value = value }
        end
    end
    table.sort(rows, function(a, b)
        if sortBy == "value" and (a.value or 0) ~= (b.value or 0) then return (a.value or 0) > (b.value or 0) end
        if a.count ~= b.count then return a.count > b.count end
        return (a.name or "") < (b.name or "")
    end)
    return rows, total
end

-- What one loot window brought, as the session keeps it: { id, c, at, also = { { id, c } } }, the
-- `best` item first and each other item once beside it, best quality first, then in loot order.
function Session.Latest(found, best, now)
    local merged, list = {}, {}
    for _, f in ipairs(found) do
        local id = f.item.id
        if merged[id] then
            merged[id].c = merged[id].c + f.count
        else
            merged[id] = { id = id, c = f.count, q = f.item.quality or 1, seq = #list }
            list[#list + 1] = merged[id]
        end
    end
    local lead = merged[best.item.id]
    local others = {}
    for _, e in ipairs(list) do
        if e ~= lead then others[#others + 1] = e end
    end
    table.sort(others, function(a, b)
        if a.q ~= b.q then return a.q > b.q end
        return a.seq < b.seq
    end)
    local also = {}
    for i, e in ipairs(others) do also[i] = { id = e.id, c = e.c } end
    return { id = lead.id, c = lead.c, at = now, also = also }
end

-- The window's card for the latest find, its names and icons taken from the session's items. Its
-- label is `byQuality[quality]` when there's one ("Rare catch"), else `default`.
function Session.Card(s, default, byQuality)
    local latest = s and s.latest
    if type(latest) ~= "table" or type(s.items) ~= "table" then return nil end
    local function Row(id, c)
        local e = s.items[id]
        if type(e) ~= "table" then return nil end
        return { id = id, link = e.l, name = e.n, icon = e.i, quality = tonumber(e.q) or 1, count = tonumber(c) or 1 }
    end
    local card = Row(latest.id, latest.c)
    if not card then return nil end
    card.at = latest.at
    card.label = (byQuality and byQuality[card.quality]) or default
    card.also = {}
    for _, o in ipairs(type(latest.also) == "table" and latest.also or {}) do
        local r = type(o) == "table" and Row(o.id, o.c)
        if r then card.also[#card.also + 1] = r end
    end
    return card
end

-- The player closed the window: it stays closed for the rest of the session (it would come back at
-- every catch otherwise). The first time, `message` tells how to open it again.
function Session.Closed(s, message)
    if type(s) ~= "table" then return end
    s.hidden = true
    if s.closeSaid then return end
    s.closeSaid = true
    ns.Print(ns.TAG .. " " .. message)
end

-- A finished session as a History entry: when, how long, its value, its top items, plus `extra`.
function Session.Archive(s, now, idle, extra)
    local rows, total = Session.Rows(s, "count")
    local items = {}
    for i = 1, math.min(#rows, HISTORY_ICONS) do
        local r = rows[i]
        items[i] = { n = r.name, i = r.icon, q = r.quality, c = r.count }
    end
    local entry = { date = s.start, elapsed = Session.Elapsed(s, s.last or now, idle), value = total, items = items }
    for k, v in pairs(extra or {}) do entry[k] = v end
    return entry
end

-----------------------------
-- The loot window
-----------------------------
local ITEM_SLOT = (Enum and Enum.LootSlotType and Enum.LootSlotType.Item) or 1

local function Plain(v) if ns.IsSecretV(v) then return nil end return v end

-- The items in the open loot window, each { item = { id, link, name, icon, quality }, count }, and
-- the best of them (highest quality, the earliest on a tie). Money, currencies and hidden links
-- are left out.
function ns.ReadLootWindow()
    local found, best = {}, nil
    for slot = 1, GetNumLootItems() or 0 do
        local ok, kind = pcall(GetLootSlotType, slot)
        local link = ok and kind == ITEM_SLOT and GetLootSlotLink(slot)
        local id = type(link) == "string" and not ns.IsSecretV(link) and tonumber(link:match("|Hitem:(%d+)"))
        if id then
            local icon, name, quantity, _, quality = GetLootSlotInfo(slot)
            local entry = {
                item = { id = id, link = link, name = Plain(name), icon = Plain(icon), quality = tonumber(Plain(quality)) or 1 },
                count = math.max(1, tonumber(Plain(quantity)) or 1),
            }
            found[#found + 1] = entry
            if not best or entry.item.quality > best.item.quality then best = entry end
        end
    end
    return found, best
end

-- Something to open (a crate, a chest, a footlocker): nothing in its item class says so, but its
-- tooltip does, with the game's own "<Right Click to Open>" or "Locked" line. The lines come from
-- C_TooltipInfo where the client has it, else from a hidden tooltip of our own.
local hiddenTip

-- The tooltip's lines and how many: a line can be empty, which would stop ipairs.
local function TipLines(itemID)
    local lines, n = {}, 0
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                n = n + 1
                lines[n] = line.leftText
            end
        end
        return lines, n
    end
    if not hiddenTip then
        hiddenTip = CreateFrame("GameTooltip", "FishNChillScanTip", nil, "GameTooltipTemplate")
    end
    hiddenTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    hiddenTip:ClearLines()
    if not pcall(hiddenTip.SetHyperlink, hiddenTip, "item:" .. itemID) then return lines, 0 end
    for i = 1, hiddenTip:NumLines() do
        n = n + 1
        local left = _G["FishNChillScanTipTextLeft" .. i]
        lines[n] = left and left:GetText() or nil
    end
    hiddenTip:Hide()
    return lines, n
end

function ns.IsOpenable(itemID)
    if not itemID or not (ITEM_OPENABLE or LOCKED) then return false end
    local lines, n = TipLines(itemID)
    for i = 1, n do
        local text = lines[i]
        if text ~= nil and not ns.IsSecretV(text) and (text == ITEM_OPENABLE or text == LOCKED) then return true end
    end
    return false
end

-----------------------------
-- A profession's skill
-----------------------------
local function Bonus(v)
    if ns.IsSecretV(v) then return 0 end
    return tonumber(v) or 0
end

-- What the old skill window adds to a skill (a lure, the pole, gear, buffs), where it exists: the
-- "(+100)" in "225 (+100)".
local function SkillWindowBonus(name)
    if not (GetNumSkillLines and GetSkillLineInfo) then return nil end
    local ok, count = pcall(GetNumSkillLines)
    if not ok or type(count) ~= "number" then return nil end
    for i = 1, count do
        local ok2, skillName, header, _, _, _, modifier = pcall(GetSkillLineInfo, i)
        if ok2 and not header and skillName == name then return tonumber(modifier) end
    end
end

-- The profession on skill line `line` as { name, cur, max, bonus }, or nil if it isn't learned.
-- `bonus` is the larger of the profession's own modifier and the skill window's (a client may
-- leave one of them at 0).
function ns.ProfessionSkill(line)
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local list = { pcall(GetProfessions) }
    if not list[1] then return nil end
    -- the list keeps a nil for each profession not learned, so ipairs would stop early
    for i = 2, 11 do
        local index = list[i]
        if index then
            local ok, name, _, rank, maxRank, _, _, skillLine, modifier = pcall(GetProfessionInfo, index)
            if ok and skillLine == line and tonumber(rank) then
                return { name = name or "", cur = rank, max = tonumber(maxRank) or rank,
                    bonus = math.max(Bonus(modifier), Bonus(SkillWindowBonus(name))) }
            end
        end
    end
end
