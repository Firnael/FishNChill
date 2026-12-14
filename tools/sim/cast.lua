FishNChillDB = { fishingKey = "F" }
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD")
log("---- press cast")
FishNChillCast.__scripts.PreClick(FishNChillCast)
log("restore after press:", FishNChillDB.fishingRestore and "yes" or "no", "SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume, "Music", CVARS.Sound_MusicVolume)
log("---- channel start")
NOW = 1
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 7620)
SOFT = "GameObject-0-1-2-3-35591-0000AB"
NOW = 2.5
Fire("PLAYER_SOFT_INTERACT_CHANGED", nil, SOFT)
log("---- channel stop")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", 7620)
log("after stop: SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume, "Music", CVARS.Sound_MusicVolume, "range", CVARS.SoftTargetInteractRange, "restore", tostring(FishNChillDB.fishingRestore))
log("stats", FishNChillDB.fishingStats.casts, FishNChillDB.fishingStats.reached, table.concat(FishNChillDB.fishingStats.reachTimes, ","))
log("---- loot")
Fire("LOOT_OPENED", false)
Fire("LOOT_CLOSED")
log("---- unequip pole -> weapons noted, rearm")
EQUIP[16] = 12345; EQUIP[17] = 555
Fire("PLAYER_EQUIPMENT_CHANGED", 16)
log("weapons", FishNChillCharDB.fishingWeapons.main, FishNChillCharDB.fishingWeapons.off)
EQUIP[16] = 6256; EQUIP[17] = nil
Fire("PLAYER_EQUIPMENT_CHANGED", 16)
NS.FishingRearm()
EQUIP[16] = 12345
Fire("PLAYER_EQUIPMENT_CHANGED", 16)
log("---- options + slash")
SlashCmdList.FISHNCHILL()
SlashCmdList.FISHNCHILL("log")
