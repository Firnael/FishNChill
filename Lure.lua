-- Fish 'n' Chill: the Fishing Log's lure row (WoW: Forever)
-- Everything about the lure in one row of the log, under the skill: with a lure on the pole, its
-- icon at the left, its name, the time it has left and a bar running down; with none, an empty
-- slot, and at the right up to three of the lures in the bags, one click each to put it on.
-- The pole is in the main hand like any weapon and a lure is its temporary enchant. Shown while
-- the pole is equipped.
--
-- The lure the fishing key puts on (Key.lua) is the pick (FishNChillCharDB.fishingLure, an
-- item ID) while the bags have it, else the best lure they hold. A click on a lure in the row makes
-- it the pick too, and it's offered first, with the bags' best after it.
--
-- Which lure is on: the game gives the main hand's enchant and its time, and several lures put on
-- the same enchant, so the lure used through the addon (the row, the fishing key) is noted, and an enchant that appears within
-- PENDING_TIME of it is that lure (FishNChillCharDB.fishingLureTimer = { e = time() it ends,
-- d = full seconds, id }). One put on from the bags is told by its enchant when only
-- one lure gives it, else unknown: the row then shows the Fishing icon and "Lure".
--
-- Using an item is protected, so the lures offered are SecureActionButtons: the lure as their
-- item, the main hand as their target slot (the template uses the item, then, if that left the
-- cursor targeting an item, the slot). One click, one use, the player's own. A protected frame
-- can't be the log's child or anchored to it without making the log protected too (its height
-- changes every catch, and it opens and closes in combat), so they sit on UIParent at the screen
-- position of the row's spots (plain frames in the log), placed again after each draw of the log
-- and when it shows, moves or resizes, and hidden while it's dragged. Out of combat only: a state
-- driver hides them in combat (no lure goes on mid-fight anyway), and whatever changed meanwhile
-- is caught up when combat ends. Off with `fishingLureButton` (default on): the row then still
-- shows the lure on the pole, but offers none.

local _, ns = ...
local L = ns.L

local SIZE = 24
local MAIN_HAND = INVSLOT_MAINHAND or 16
local OFFERED = 3                -- the lures the row offers at most
local PENDING_TIME = 15          -- seconds a lure used through the addon waits for its enchant
local FALLBACK_ICON = "Interface\\Icons\\Trade_Fishing"
-- The lures, the best first: the one used when nothing is picked or the pick ran out.
local LURES = {
    6533,   -- Aquadynamic Fish Attractor: +100 for 5 min
    6532,   -- Bright Baubles: +75 for 10 min
    7307,   -- Flesh Eating Worm: +75 for 10 min
    291005, -- Camper's Lure: +60 for 5 min
    6811,   -- Aquadynamic Fish Lens: +50 for 10 min
    6530,   -- Nightcrawlers: +50 for 10 min
    6529,   -- Shiny Bauble: +25 for 10 min
}
-- What each lure enchant adds to Fishing, and the lure that gives it (`only`: no other does).
local ENCHANTS = {
    [263] = { value = 25, item = 6529 },
    [264] = { value = 50, item = 6530 },
    [265] = { value = 75, item = 6532 },
    [266] = { value = 100, item = 6533, only = true },
    [8773] = { value = 60, item = 291005, only = true },   -- Camper's Lure
}

local logFrame, row              -- the Fishing Log's frame and its lure row
local holder, ev
local buttons = {}
local dirty = false              -- something waits for combat to end
local dragging = false           -- the log is being moved
local pending                    -- { id, at }: the lure last used through the addon

local function On() return ns.DB().fishingLureButton ~= false end

local function Count(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    return get and tonumber(get(id)) or 0
end

local function Icon(id)
    local _, _, _, _, icon = C_Item.GetItemInfoInstant(id)
    return icon
end

local function ItemName(id)
    local get = C_Item and C_Item.GetItemNameByID
    local name = get and get(id)
    return type(name) == "string" and name ~= "" and name or nil
end

-- The lures in the bags, best first.
local function Owned()
    local list = {}
    for _, id in ipairs(LURES) do
        if Count(id) > 0 then list[#list + 1] = id end
    end
    return list
end

-- The lure the fishing key uses: the pick while the bags have it, else the best they have, else
-- the pick (or the best lure of all), which the bags lack.
local function Current()
    local picked = tonumber(ns.CharDB().fishingLure)
    if picked and Count(picked) > 0 then return picked end
    return Owned()[1] or picked or LURES[1]
end

-- The lures the row offers: the pick first while the bags have it, then the bags' best.
local function Choices()
    local list = {}
    local picked = tonumber(ns.CharDB().fishingLure)
    if picked and Count(picked) > 0 then list[1] = picked end
    for _, id in ipairs(Owned()) do
        if #list >= OFFERED then break end
        if id ~= picked then list[#list + 1] = id end
    end
    return list
end

-- A lure used through the addon (the row's buttons, the fishing key's): the next enchant is it.
function ns.LureUsed(id)
    if tonumber(id) then pending = { id = tonumber(id), at = GetTime() } end
end

-- The lure on the pole: its seconds left, its full time, its item ID (nil when unknown) and its
-- enchant (an entry of ENCHANTS, nil for another), or nil. Only a lure goes on a pole, so the main hand's temporary enchant while the pole is in it is
-- one. The game gives only the time left, so the full time is the time left when it was first
-- seen, kept with when it ends: the same lure after a /reload ends at the same time and keeps its
-- bar where it was; a new one ends later.
local function LureTime()
    if not (ns.FishingPoleEquipped and ns.FishingPoleEquipped()) then return nil end
    local has, ms, _, enchantID = GetWeaponEnchantInfo()
    if ns.IsSecretV(has) or ns.IsSecretV(ms) then return nil end
    if not has or type(ms) ~= "number" or ms <= 0 then return nil end
    local enchant = not ns.IsSecretV(enchantID) and enchantID and ENCHANTS[enchantID] or nil
    local left = ms / 1000
    local ends = time() + left
    local db = ns.CharDB()
    local t = db.fishingLureTimer
    if type(t) ~= "table" or type(t.e) ~= "number" or type(t.d) ~= "number" or math.abs(t.e - ends) > 3 then
        local id
        if pending and GetTime() - pending.at <= PENDING_TIME then
            id = pending.id
        elseif enchant and enchant.only then
            id = enchant.item
        end
        pending = nil
        t = { e = ends, d = left, id = id }
        db.fishingLureTimer = t
    end
    return left, math.max(t.d, left), tonumber(t.id), enchant
end

-- The lure's part of the Fishing bonus (Bonus.lua), { icon, value }, or nil.
function ns.LureBonus()
    local left, _, id, enchant = LureTime()
    if not (left and enchant) then return nil end
    return { icon = Icon(id or enchant.item) or FALLBACK_ICON, value = enchant.value }
end

-- The tooltip over the row's slot: the lure on the pole and its time, or what to do without one.
local function SlotTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local left, _, id = LureTime()
    if left then
        if id then
            GameTooltip:SetItemByID(id)
            GameTooltip:AddLine(" ")
        end
        GameTooltip:AddLine(L["Lure on your pole: %s left."]:format(ns.Duration(left)), 1, 1, 1, true)
    else
        GameTooltip:AddLine(L["No lure on your fishing pole"], 1, 1, 1)
        local own, needed = ns.FishingLureUnneeded()
        if own then
            GameTooltip:AddLine(L["Your skill of %d is enough to miss nothing here (%d): your fishing key casts without one."]:format(own, needed),
                0.25, 1, 0.25, true)
        end
        if On() and #Owned() > 0 then
            GameTooltip:AddLine(L["Click a lure at the right of this row to put it on."], 0.7, 0.7, 0.7, true)
        elseif #Owned() == 0 and not own then
            GameTooltip:AddLine(L["You have no lures in your bags."], 1, 0.1, 0.1, true)
        end
    end
    GameTooltip:Show()
end

-- The log's lure row (FishingLog.lua's model), or nil without the pole in hand.
function ns.LureRow()
    if not (ns.FishingPoleEquipped and ns.FishingPoleEquipped()) then return nil end
    local left, full, id = LureTime()
    if left then
        return {
            name = id and ItemName(id) or L["Lure"],
            right = L["%s left"]:format(ns.Clock(left)),
            value = left, max = full,
            icon = id and Icon(id) or FALLBACK_ICON,
            tip = SlotTip,
        }
    end
    local offered = On() and #Choices() or 0
    local unneeded = ns.FishingLureUnneeded() ~= nil
    return {
        name = unneeded and L["No lure: not needed here"] or L["No lure on your fishing pole"], none = true, value = 0, max = 1,
        right = #Owned() == 0 and not unneeded and L["None in your bags"] or nil,
        slots = offered, tip = SlotTip,
    }
end

-----------------------------
-- The lures offered
-----------------------------
local function ButtonTip(self)
    local id = self.id
    if not id then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetItemByID(id)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Click to put it on your fishing pole."], 0.7, 0.7, 0.7, true)
    if id == Current() and not ns.FishingLureUnneeded() then
        GameTooltip:AddLine(L["Your fishing key puts this one on."], 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
end

local function PostClick(self)
    if not self.id then return end
    ns.CharDB().fishingLure = self.id   -- the pick: the fishing key's lure from now on
    ns.LureUsed(self.id)
    if ns.FishingApply then ns.FishingApply() end
end

local function Button(k)
    if buttons[k] then return buttons[k] end
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetAllPoints()
        holder:SetFrameStrata("HIGH")   -- over the log, which raises itself when clicked
        RegisterStateDriver(holder, "visibility", "[combat] hide; show")
    end
    local b = CreateFrame("Button", "FishNChillLure" .. k, holder, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", 3, -1)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    -- the fishing key's lure: the checked look of the action bars
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetAllPoints()
    b.check:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.check:SetBlendMode("ADD")
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "item")
    b:SetAttribute("target-slot1", MAIN_HAND)
    b:SetScript("PostClick", PostClick)
    b:SetScript("OnEnter", ButtonTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    buttons[k] = b
    return b
end

local function HideAll()
    for _, b in ipairs(buttons) do b:Hide(); b.at = nil end
end

-- Over the row's spots while the log shows them (the row draws as many as there are lures to
-- offer); hidden otherwise. Called after every draw of the log, so it only moves what moved.
local function Sync()
    if not row then return end
    if InCombatLockdown() then dirty = true; return end
    dirty = false
    if dragging or not (On() and logFrame:IsShown() and row:IsShown()) then HideAll(); return end
    local list = Choices()
    local n = math.min(#list, OFFERED)
    local current = Current()
    local scale = logFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    for k = 1, OFFERED do
        -- the best first, reading left to right: spot 1 is the rightmost
        local id = list[k]
        local spot = row.spots[n - k + 1]
        if id and spot and spot:IsShown() then
            local left, bottom = spot:GetLeft(), spot:GetBottom()
            if not (left and bottom) then C_Timer.After(0, Sync); return end   -- not laid out yet
            local b = Button(k)
            b.id = id
            b.icon:SetTexture(Icon(id) or 134400)   -- the question-mark icon
            b.count:SetText(Count(id))
            b.check:SetShown(id == current)
            local item = "item:" .. id
            if b:GetAttribute("item") ~= item then b:SetAttribute("item", item) end
            local at = ("%.1f:%.1f:%.3f"):format(left, bottom, scale)
            if b.at ~= at then
                b.at = at
                b:SetSize(SIZE * scale, SIZE * scale)
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
            end
            b:Show()
            if GameTooltip:IsOwned(b) then ButtonTip(b) end
        elseif buttons[k] then
            buttons[k]:Hide()
            buttons[k].at = nil
        end
    end
end
ns.LureSync = function() Sync() end

local function OnEvent(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if dirty then Sync() end
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        HideAll()   -- the log's spots moved under the buttons: placed again
        Sync()
    elseif ns.FishingLogRefresh then
        -- the bags, a lure going on or wearing off, the pole coming off: the row draws again, and
        -- the buttons follow it (onLayout)
        ns.FishingLogRefresh()
    end
end

-- The Fishing Log (FishingLog.lua, once, when it's made).
function ns.AttachLure(log)
    if logFrame then return end
    logFrame = log:Frame()
    row = log:LureRow()
    logFrame:HookScript("OnShow", Sync)
    logFrame:HookScript("OnHide", Sync)
    logFrame:HookScript("OnSizeChanged", Sync)
    logFrame:HookScript("OnDragStart", function()
        dragging = true   -- the log's clock would put them back every second as it moves
        if not InCombatLockdown() then HideAll() end
    end)
    logFrame:HookScript("OnDragStop", function()
        dragging = false
        Sync()
    end)
    ev = CreateFrame("Frame")
    ev:SetScript("OnEvent", OnEvent)
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterEvent("UI_SCALE_CHANGED")
    ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
    Sync()
end

-- For the fishing key's "lure" step (Key.lua).
ns.LureCurrent = Current
ns.LureCount = Count
