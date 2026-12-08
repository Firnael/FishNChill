-- Fish 'n' Chill: the weapons a fishing pole pushed out of the hands, and putting them back.
--
-- The pole is a two-handed weapon in the main hand. Whenever the main hand holds something other
-- than a pole, the links of both hands are noted in FishNChillCharDB.fishingWeapons ({ main, off }),
-- so they're what was worn before the pole, across a reload or a relog too. An empty main hand, or
-- one the game can't read yet, leaves the note as it was.
--
-- Closing the Fishing Log puts them back (`fishingRearm`, on by default), if the pole is still in
-- hand: a click of the player's own, the addon only choosing what to equip. In combat that waits
-- for the end of it. The off hand goes on after the main hand has changed (at most OFF_HAND_WAIT
-- seconds later): at the same moment, the two would fight over the pole's two hands.

local _, ns = ...

local MAIN_HAND = INVSLOT_MAINHAND or 16
local OFF_HAND = INVSLOT_OFFHAND or 17
local OFF_HAND_WAIT = 3

local frame = CreateFrame("Frame")
local offHand, offHandTimer    -- the off hand's link while it waits for the main hand

local function Wear(link, slot)
    local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
    if equip and type(link) == "string" then pcall(equip, link, slot) end
end

local function Note()
    if offHand then return end   -- mid swap: the hands are half one thing, half the other
    if not GetInventoryItemID("player", MAIN_HAND) or ns.FishingPoleEquipped() then return end
    ns.CharDB().fishingWeapons = {
        main = GetInventoryItemLink("player", MAIN_HAND),
        off = GetInventoryItemLink("player", OFF_HAND),
    }
end

local function WearOffHand()
    if offHandTimer then offHandTimer:Cancel(); offHandTimer = nil end
    local link = offHand
    offHand = nil
    -- only once the pole is gone: otherwise the off hand would just knock it out again
    if link and not InCombatLockdown() and not ns.FishingPoleEquipped() then Wear(link, OFF_HAND) end
    Note()
end

function ns.FishingRearm()
    if ns.DB().fishingRearm == false or not ns.FishingPoleEquipped() then return end
    local saved = ns.CharDB().fishingWeapons
    if type(saved) ~= "table" or type(saved.main) ~= "string" then return end
    if InCombatLockdown() then
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if type(saved.off) == "string" then
        offHand = saved.off
        if offHandTimer then offHandTimer:Cancel() end
        offHandTimer = C_Timer.NewTimer(OFF_HAND_WAIT, WearOffHand)
    end
    Wear(saved.main, MAIN_HAND)
end

frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event, slot)
    if event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        ns.FishingRearm()
    elseif event == "PLAYER_ENTERING_WORLD" then
        Note()
    elseif slot == MAIN_HAND then
        if offHand and not ns.FishingPoleEquipped() then WearOffHand() end
        Note()
    elseif slot == OFF_HAND then
        Note()
    end
end)
