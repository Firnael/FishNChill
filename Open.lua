-- Fish 'n' Chill: the things fished up that open (a bloated fish, a trunk): opening them from the
-- log, and what they're worth.
--
-- Most are bound and never sell, so their value is what's inside. Every one opened while the log is
-- on is noted, from the log or from the bags, as a tally { n = opened, coin = copper, items =
-- { [itemID] = count } }: one per item in FishNChillDB.opened, for the average, and one in the
-- session (session.opened), for what this session's own held. Contents are priced when they're
-- shown, so the value follows the market: the Auction House, else what a vendor pays.
--
-- Which item a loot window comes from: the game gives the source's GUID (GetLootSourceInfo). Should
-- it not lead to an item, the last one used within PENDING_TIME is taken.
--
-- Using an item is protected, so "Open" is a SecureActionButton with the item: the player's own
-- click opens one. By item ID, not by bag slot, since using a slot would sell it at a vendor. As
-- with the lures (Lure.lua), protected buttons can't be the log's children: they sit on UIParent
-- over the places the rows keep for them (row.open), placed again after each draw, and a state
-- driver hides them in combat.

local _, ns = ...
local L = ns.L

local PENDING_TIME = 5
local MONEY_SLOT = (Enum and Enum.LootSlotType and Enum.LootSlotType.Money) or 2
local POOR = 0

local function ItemInfo(id) return ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id) end

-----------------------------
-- What one holds
-----------------------------
local pending          -- { id, at }: the last bag item used
local opening          -- the item's window now open: { id, key, slots, cleared }
local leftover = {}    -- [key] = true: closed with loot still in it, already noted

local function Tally(list, id)
    local t = list[id]
    if type(t) ~= "table" or type(t.items) ~= "table" then
        t = { n = 0, coin = 0, items = {} }
        list[id] = t
    end
    return t
end

-- "3 Silver\n20 Copper" in copper.
local function Copper(text)
    if type(text) ~= "string" or ns.IsSecretV(text) then return 0 end
    local sum = 0
    for format, worth in pairs({ [GOLD_AMOUNT or "%d Gold"] = 10000, [SILVER_AMOUNT or "%d Silver"] = 100, [COPPER_AMOUNT or "%d Copper"] = 1 }) do
        sum = sum + (tonumber(text:match((format:gsub("%%d", "(%%d+)")))) or 0) * worth
    end
    return sum
end

local function Coin()
    local sum = 0
    for slot = 1, GetNumLootItems() or 0 do
        local ok, kind = pcall(GetLootSlotType, slot)
        if ok and kind == MONEY_SLOT then sum = sum + Copper((select(2, GetLootSlotInfo(slot)))) end
    end
    return sum
end

-- The item the loot window comes from: its ID, and what tells it from another; nil for a corpse, a
-- chest in the world, a catch.
local function Source(fromItem)
    local used = pending and GetTime() - pending.at <= PENDING_TIME and pending.id or nil
    local ok, guid = pcall(GetLootSourceInfo or type, 1)
    if ok and type(guid) == "string" and not ns.IsSecretV(guid) and guid:find("^Item%-") then
        local byGUID = C_Item and C_Item.GetItemIDByGUID
        local found, id = pcall(byGUID or type, guid)
        return found and tonumber(id) or used, guid
    end
    if fromItem then return used, used end
end

-- A loot window opened. True when it's an item's, noted in the account's tally and in `session`'s
-- if the item was fished there. `fromItem`: the game said so (LOOT_OPENED only).
function ns.NoteOpened(session, fromItem)
    local slots = GetNumLootItems() or 0
    if slots == 0 then return false end
    local id, key = Source(fromItem)
    if not id then return false end
    opening = { key = key, slots = slots, cleared = 0 }
    if leftover[key] then return true end

    local found, coin = ns.ReadLootWindow(), Coin()
    local db = ns.DB()
    if type(db.opened) ~= "table" then db.opened = {} end
    local tallies = { Tally(db.opened, id) }
    if session and session.items[id] then
        session.opened = session.opened or {}
        tallies[2] = Tally(session.opened, id)
    end
    for _, t in ipairs(tallies) do
        t.n = t.n + 1
        t.coin = (t.coin or 0) + coin
        for _, f in ipairs(found) do t.items[f.item.id] = (t.items[f.item.id] or 0) + f.count end
    end
    return true
end

function ns.OpenedSlotCleared()
    if opening then opening.cleared = opening.cleared + 1 end
end

function ns.OpenedClosed()
    if not opening then return end
    leftover[opening.key] = opening.cleared < opening.slots or nil
    opening = nil
end

if hooksecurefunc and C_Container and C_Container.UseContainerItem then
    hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
        local id = C_Container.GetContainerItemID and C_Container.GetContainerItemID(bag, slot)
        if id and not ns.IsSecretV(id) then pending = { id = id, at = GetTime() } end
    end)
end

-----------------------------
-- What it's worth
-----------------------------
local function Price(id)
    local _, _, quality, _, _, _, _, _, _, _, vendor = ItemInfo(id)
    local auction = quality ~= POOR and ns.ItemPrice(id) or nil   -- junk goes to a vendor
    return auction or tonumber(vendor) or 0
end

local function Worth(t)
    local sum = tonumber(t.coin) or 0
    for id, count in pairs(t.items) do sum = sum + Price(id) * count end
    return sum
end

local function Of(list, id)
    local t = type(list) == "table" and list[id]
    if type(t) == "table" and type(t.items) == "table" and (tonumber(t.n) or 0) > 0 then return t end
end

-- What one holds on average, in copper, and from how many opened; nil while none was.
function ns.OpenedAverage(id)
    local t = Of(ns.DB().opened, id)
    if not t then return nil end
    return math.floor(Worth(t) / t.n + 0.5), t.n
end

-- The value of `count` of an item in `session`, and whether it's a guess: what those opened held,
-- plus the others at their own `price`, or else at the average. Nil when nothing is known.
function ns.OpenedValue(session, id, count, price)
    local mine = Of(session.opened, id)
    if not mine then
        if price then return price * count end
        local average = ns.OpenedAverage(id)
        return average and average * count, average ~= nil
    end
    local known = math.min(mine.n, count)
    local value = Worth(mine) * known / mine.n   -- more opened than caught: some came from before
    local rest = count - known
    if rest > 0 then value = value + rest * (price or ns.OpenedAverage(id) or 0) end
    return math.floor(value + 0.5), rest > 0 and not price
end

-----------------------------
-- The buttons
-----------------------------
local logFrame, rows
local holder
local buttons = {}
local dirty, dragging = false, false

-- Still locked: the copy's own tooltip says so.
local function Locked(bag, slot)
    local ok, data = pcall(C_TooltipInfo and C_TooltipInfo.GetBagItem or type, bag, slot)
    if not ok or type(data) ~= "table" then return false end
    for _, line in ipairs(data.lines or {}) do
        local text = line.leftText
        if not ns.IsSecretV(text) and text ~= nil and text == LOCKED then return true end
    end
    return false
end

-- What a click opens now, as { [itemID] = true }. Asked of each bag slot (hasLoot): the game says
-- nothing of it for an item outside the bags, not even in its tooltip.
function ns.OpenableInBags()
    local openable = {}
    if not (C_Container and C_Container.GetContainerItemInfo) then return openable end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.hasLoot and info.itemID
            if id and not openable[id] and not Locked(bag, slot) then openable[id] = true end
        end
    end
    return openable
end

local function Tip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetItemByID(self.id)
    ns.AddOpenedLine(self.id)
    GameTooltip:Show()
end

-- Under an item's tooltip in the log: what one holds on average.
function ns.AddOpenedLine(id)
    local average, n = ns.OpenedAverage(id)
    if not average then return end
    GameTooltip:AddLine(L[n == 1 and "Holds %s, from %d opened." or "Holds %s on average, from %d opened."]:format(ns.Money(average), n),
        0.7, 0.7, 0.7, true)
end

local function Button(i)
    if buttons[i] then return buttons[i] end
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetAllPoints()
        holder:SetFrameStrata("HIGH")   -- over the log, which raises itself when clicked
        RegisterStateDriver(holder, "visibility", "[combat] hide; show")
    end
    local b = CreateFrame("Button", "FishNChillOpen" .. i, holder, "SecureActionButtonTemplate")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(L["Open"])
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "item")
    b:SetScript("PostClick", function(self) pending = { id = self.id, at = GetTime() } end)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    buttons[i] = b
    return b
end

local function HideAll()
    for _, b in pairs(buttons) do
        b:Hide()
        b.at = nil
    end
end

-- Over the rows that keep a place for it; hidden otherwise.
local function Sync()
    if not logFrame then return end
    if InCombatLockdown() then dirty = true return end
    dirty = false
    if dragging or not logFrame:IsShown() then HideAll() return end
    local scale = logFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    for i, row in ipairs(rows) do
        local spot, id = row.open, row.item and row.item.id
        if id and row:IsShown() and spot:IsShown() then
            local left, bottom = spot:GetLeft(), spot:GetBottom()
            if not (left and bottom) then C_Timer.After(0, Sync) return end   -- not laid out yet
            local b = Button(i)
            if b.id ~= id then
                b.id = id
                b:SetAttribute("item", "item:" .. id)
            end
            local at = ("%.1f:%.1f:%.3f"):format(left, bottom, scale)
            if b.at ~= at then
                b.at = at
                b:SetSize(spot:GetWidth() * scale, spot:GetHeight() * scale)
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
            end
            b:Show()
        elseif buttons[i] then
            buttons[i]:Hide()
            buttons[i].at = nil
        end
    end
end
ns.OpenSync = Sync

-- The Fishing Log (FishingLog.lua, once, when it's made).
function ns.AttachOpen(log)
    if logFrame then return end
    logFrame, rows = log:Frame(), log:ItemRows()
    logFrame:HookScript("OnShow", Sync)
    logFrame:HookScript("OnHide", Sync)
    logFrame:HookScript("OnSizeChanged", Sync)
    logFrame:HookScript("OnDragStart", function()
        dragging = true
        if not InCombatLockdown() then HideAll() end
    end)
    logFrame:HookScript("OnDragStop", function()
        dragging = false
        Sync()
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("UI_SCALE_CHANGED")
    ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
    ev:SetScript("OnEvent", function(_, event)
        if event ~= "PLAYER_REGEN_ENABLED" then
            if not InCombatLockdown() then HideAll() end
            Sync()
        elseif dirty then
            Sync()
        end
    end)
end
