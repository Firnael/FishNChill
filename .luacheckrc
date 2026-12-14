-- luacheck: WoW runs Lua 5.1 and hands addons its API as globals, so every one the addon reads is
-- listed below; a name that isn't (a typo, an API that doesn't exist) is reported. Add a global
-- here when the code starts using a new one.
std = "lua51"
max_line_length = false   -- descriptions and translations are kept whole, one string a line
ignore = { "212/self" }
exclude_files = { "tools/" }   -- the out-of-game simulator stubs the API on purpose   -- callbacks take `self` whether they use it or not

-- Globals the addon writes: its saved data and its slash commands.
globals = {
    "FishNChillDB", "FishNChillCharDB",
    "SlashCmdList", "SLASH_FISHNCHILL1", "SLASH_FISHNCHILL2",
}

-- The game's API and UI, read only.
read_globals = {
    -- Lua extensions in the client
    "date", "time", "strsplit", "hooksecurefunc", "issecretvalue",
    -- Namespaces and enums
    "C_AuctionHouse", "C_Container", "C_Item", "C_Map", "C_Spell", "C_Timer", "C_TooltipInfo", "C_UnitAuras", "Enum",
    "NineSliceUtil", "Settings",
    -- Other addons, read when they're installed
    "Auctionator",
    -- Functions
    "BreakUpLargeNumbers", "debugprofilestop", "GetAuctionItemInfo", "GetNumAuctionItems", "QueryAuctionItems", "ClearOverrideBindings", "CreateFrame", "EquipItemByName", "GameTooltip_Hide",
    "GetBindingAction", "GetBindingText", "GetBuildInfo", "GetCVar", "GetItemCount", "GetItemInfo", "GetLootSourceInfo", "GetInstanceInfo", "GetRealZoneText", "GetSubZoneText", "GetZoneText", "IsInInstance", "GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture",
    "GetLocale", "GetLootSlotInfo", "GetNumSkillLines", "GetSkillLineInfo", "GetLootSlotLink", "GetLootSlotType", "GetNumLootItems",
    "GetProfessionInfo", "GetProfessions", "GetTime", "GetWeaponEnchantInfo", "HandleModifiedItemClick", "InCombatLockdown",
    "IsAltKeyDown", "IsControlKeyDown", "IsFishingLoot", "IsMetaKeyDown", "IsMouselooking",
    "IsShiftKeyDown", "LootSlot", "PlaySound", "RegisterStateDriver", "SecureCmdOptionParse", "SetCVar", "SetOverrideBinding",
    "SetOverrideBindingClick", "UnitGUID", "UnitName",
    -- Frames
    "AuctionFrame", "AuctionHouseFrame", "ChatFrame1", "DEFAULT_CHAT_FRAME", "GameTooltip", "WorldFrame",
    "GameFontDisableSmall", "GameFontHighlightSmall", "GameFontNormalSmall", "UIErrorsFrame", "UIParent",
    -- Strings and constants
    "ADDONS", "NUM_BAG_SLOTS", "PixelUtil", "COPPER_AMOUNT", "GOLD_AMOUNT", "SILVER_AMOUNT", "INVSLOT_MAINHAND", "INVSLOT_OFFHAND", "ITEM_QUALITY_COLORS",
    "LOCKED", "SETTINGS", "SOUNDKIT",
}
