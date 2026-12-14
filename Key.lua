-- Fish 'n' Chill: the fishing key. One key the player picks; what it does changes with the moment.
--
-- The player's own key bindings are never written. The addon puts an override binding on a frame
-- of its own, which wins over theirs while it exists, and changes it whenever the situation does.
-- Every action still needs the player's press: the addon only decides which action the next press
-- will be. First that applies, in this order:
--   loot   a fishing loot window is open (Auto Loot off): a button that takes every slot
--   reel   the soft-interact target is the bobber: the game's Interact Key action
--   point  the bobber is out of that reach but under the cursor: the right-click action. It turns
--          on mouselook as the key goes down and acts when it comes up, so while mouselook is on
--          the binding is left alone (checked again every RECHECK s) or the release would be lost
--   lure   not fishing, the pole bare, the skill too low to miss nothing in this zone without one
--          (Zones.lua; a zone of unknown level counts as such), and the lure ticked in the log's
--          lure row in the bags
--          (`fishingAutoLure`): a secure button that uses it on the pole. Once it's on, the key
--          casts; when it runs out (a timer set to its end, as the game may not say), lure again
--   cast   otherwise: a secure button whose macro casts Fishing, unless flying, stealthed,
--          swimming or in a vehicle
-- Without a key, or without a fishing pole in the main hand, the key is left to the player.
--
-- In combat an addon can't change bindings. The owner frame is a secure state handler: a state
-- driver tells it when a Fishing channel runs, and in combat only, its own restricted code binds
-- the key to reel during the channel and to cast otherwise, as long as the key is ours (an
-- attribute set before combat). The rest waits for combat to end, when everything is set again.

local _, ns = ...

local OWNER = "FishNChillKeyOwner"
local CAST, LURE, LOOT = "FishNChillCast", "FishNChillAutoLure", "FishNChillLoot"
local CONDITIONS = "[noflying,nostealth,noswimming,novehicleui]"
local MAIN_HAND = INVSLOT_MAINHAND or 16
local RECHECK = 0.2

local frame = CreateFrame("Frame")
local owner, castButton, lureButton, lootButton
local on = false                -- fishing is switched on (always, once logged in)
local lootOpen = false
local bound, boundKey           -- the action and key of our current binding
local driverSet, recheckQueued, lureTimer

-----------------------------
-- The frames
-----------------------------
-- The owner, with its combat rule: reel while the channel runs, cast otherwise.
local COMBAT_RULE = [[
    if not PlayerInCombat() or not self:GetAttribute("active") then return end
    local key = self:GetAttribute("fishkey")
    if not key or key == "" then return end
    self:ClearBindings()
    if newstate == "reel" then
        self:SetBinding(true, key, "INTERACTTARGET")
    else
        self:SetBindingClick(true, key, "FishNChillCast", "LeftButton")
    end
]]

local function Owner()
    if not owner then
        owner = CreateFrame("Frame", OWNER, UIParent, "SecureHandlerStateTemplate")
        owner:SetAttribute("_onstate-fishing", COMBAT_RULE)
    end
    return owner
end

-- A secure button that acts as the key goes down, never on its way up: one action per press.
local function PressButton(name, kind)
    local b = CreateFrame("Button", name, nil, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyDown")
    b:SetAttribute("useOnKeyDown", true)
    b:SetAttribute("type", kind)
    return b
end

local function CastButton()
    if not castButton then
        castButton = PressButton(CAST, "macro")
        -- The CVars change as the key goes down, before the bobber lands; the channel starting does
        -- it too. A press the macro won't cast on changes nothing.
        castButton:SetScript("PreClick", function()
            local castable = not SecureCmdOptionParse or SecureCmdOptionParse(CONDITIONS .. " 1")
            if not (on and castable) then return end
            ns.Sound.Start()
            if not ns.Cast.IsChanneling() then ns.Sound.StopUnlessCasting() end
        end)
    end
    local spell = ns.FishingSpellName()
    local macro = spell and ("/cast " .. CONDITIONS .. " " .. spell)
    if macro and castButton:GetAttribute("macrotext") ~= macro then castButton:SetAttribute("macrotext", macro) end
    return castButton
end

local function LureButton(itemID)
    if not lureButton then
        lureButton = PressButton(LURE, "item")
        lureButton:SetAttribute("target-slot", MAIN_HAND)
        -- putting a lure on is the start of fishing: the log opens as it would for a cast
        lureButton:SetScript("PostClick", function(self)
            if ns.LureUsed then ns.LureUsed(self.itemID) end
            if ns.FishingLogLure then ns.FishingLogLure() end
        end)
    end
    lureButton.itemID = itemID
    local item = "item:" .. itemID
    if lureButton:GetAttribute("item") ~= item then lureButton:SetAttribute("item", item) end
end

-- Looting isn't protected: a plain button will do.
local function LootButton()
    if not lootButton then
        lootButton = CreateFrame("Button", LOOT)
        lootButton:RegisterForClicks("AnyDown")
        lootButton:SetScript("OnClick", function()
            for slot = (GetNumLootItems() or 0), 1, -1 do LootSlot(slot) end
        end)
    end
end

-----------------------------
-- What the key does
-----------------------------
local function PoleIsBare()
    local has = GetWeaponEnchantInfo()
    return not ns.IsSecretV(has) and not has
end

-- The lure the key should put on now, or nil (a hidden enchant counts as a lure: the key casts).
local function LureDue()
    if not (ns.Setting("fishingAutoLure", true) and ns.LureCurrent and ns.LureCount) then return nil end
    if not (ns.FishingPoleEquipped() and PoleIsBare()) or ns.FishingLureUnneeded() then return nil end
    local itemID = ns.LureCurrent()
    if itemID and ns.LureCount(itemID) > 0 then return itemID end
end

-- The action for the next press, the key, and the lure for "lure"; nil when the key isn't ours.
local function Decide()
    local key = ns.DB().fishingKey
    if not on or type(key) ~= "string" or key == "" then return nil end
    if not ns.FishingPoleEquipped() then return nil end
    local Cast = ns.Cast
    if lootOpen then return "loot", key end
    if Cast.IsChanneling() then
        if Cast.InReach() then return "reel", key end
        if Cast.PointedAt() then return "point", key end
        return "cast", key
    end
    local lure = LureDue()
    if lure then return "lure", key, lure end
    return "cast", key
end

-- The key, while it's ours.
function ns.FishingKeyInUse()
    local action, key = Decide()
    if action then return key end
end

-- The combat rule's inputs, set while it's allowed. Also starts the state driver, once.
local function Prime(action, key)
    local o = Owner()
    if not driverSet then
        local spell = ns.FishingSpellName()
        if spell then
            CastButton()
            RegisterStateDriver(o, "fishing", "[channeling:" .. spell .. "] reel; idle")
            driverSet = true
        end
    end
    local k, active = action and key or "", action ~= nil
    if o:GetAttribute("fishkey") ~= k then o:SetAttribute("fishkey", k) end
    if o:GetAttribute("active") ~= active then o:SetAttribute("active", active) end
end

local function Bind(action, key)
    local o = Owner()
    if action == "reel" then
        SetOverrideBinding(o, true, key, "INTERACTTARGET")
    elseif action == "point" then
        SetOverrideBinding(o, true, key, "TURNORACTION")
    elseif action == "lure" then
        SetOverrideBindingClick(o, true, key, LURE, "LeftButton")
    elseif action == "loot" then
        LootButton()
        SetOverrideBindingClick(o, true, key, LOOT, "LeftButton")
    else
        CastButton()
        SetOverrideBindingClick(o, true, key, CAST, "LeftButton")
    end
end

local function Recheck()
    recheckQueued = false
    ns.KeyRefresh()
end

-- Brings the binding in line with Decide().
function ns.KeyRefresh()
    local action, key, lure = Decide()
    local combat = InCombatLockdown()
    if not combat then
        if action == "lure" then LureButton(lure) end   -- a new pick under the same binding
        Prime(action, key)
    end
    if action == bound and key == boundKey then return end
    if bound == "point" and IsMouselooking and IsMouselooking() then
        if not recheckQueued then
            recheckQueued = true
            C_Timer.After(RECHECK, Recheck)
        end
        return
    end
    if combat then frame:RegisterEvent("PLAYER_REGEN_ENABLED") return end
    ClearOverrideBindings(Owner())
    if action then Bind(action, key) end
    bound, boundKey = action, action and key or nil
end
ns.FishingApply = ns.KeyRefresh   -- Lure.lua, after another lure was picked

-- The lure on the pole wears off without a word from the game: look again when it should be gone.
local function WatchLure()
    if lureTimer then lureTimer:Cancel(); lureTimer = nil end
    if not (on and ns.FishingPoleEquipped()) then return end
    local has, ms = GetWeaponEnchantInfo()
    if ns.IsSecretV(has) or ns.IsSecretV(ms) or not has or type(ms) ~= "number" or ms <= 0 then return end
    lureTimer = C_Timer.NewTimer(ms / 1000 + 0.5, function()
        lureTimer = nil
        ns.KeyRefresh()
    end)
end

-----------------------------
-- Events
-----------------------------
local EVENTS = { "LOOT_OPENED", "LOOT_CLOSED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
    -- whether a lure is needed: the zone, the skill and its buffs
    "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "SKILL_LINES_CHANGED" }

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "LOOT_OPENED" then
        if ... == true then return end          -- Auto Loot takes it and closes the window
        local ok, fishing = pcall(IsFishingLoot)
        if not (ok and fishing) then return end -- not ours to take: a corpse, a chest
        lootOpen = true
    elseif event == "LOOT_CLOSED" then
        lootOpen = false
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if ... ~= MAIN_HAND then return end
        WatchLure()
    elseif event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        WatchLure()                              -- a lure went on or ran out; or the pole is readable now
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        bound = nil                              -- the combat rule may have rebound the key
    end
    ns.KeyRefresh()
end)

-- Switched on at login, for good (Bootstrap.lua).
function ns.SetFishing(enable)
    on = enable and true or false
    if on then
        for _, event in ipairs(EVENTS) do frame:RegisterEvent(event) end
        frame:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
        frame:RegisterUnitEvent("UNIT_AURA", "player")
    else
        for _, event in ipairs(EVENTS) do frame:UnregisterEvent(event) end
        frame:UnregisterEvent("UNIT_INVENTORY_CHANGED")
        frame:UnregisterEvent("UNIT_AURA")
        lootOpen = false
    end
    ns.Cast.Enable(on)
    WatchLure()                                  -- switched off, this only stops the timer
    ns.KeyRefresh()
    ns.Sound.Settle(on)
end

function ns.SetFishingKey(key)
    if type(key) ~= "string" or key == "" then key = nil end
    ns.DB().fishingKey = key
    ns.KeyRefresh()
    if ns.RefreshKeyRow then ns.RefreshKeyRow() end
end

function ns.SetFishingAutoLure(enable)
    ns.DB().fishingAutoLure = enable and true or false
    ns.KeyRefresh()
end
