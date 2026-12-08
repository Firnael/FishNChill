FishNChillDB = { fishingKey = "F", fishingMute = true }
FishNChillCharDB = { fishingLure = 6530 }
NS.LureCurrent = function() return 6530 end
NS.LureCount = function() return 2 end
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD")
log("---- lure due? enchant", tostring(ENCHANT))
ENCHANT = true
Fire("UNIT_INVENTORY_CHANGED", "player")
log("---- channel, out of reach, cue")
NOW = 1
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 7620)
log("music", CVARS.Sound_MusicVolume, "pet", CVARS.Sound_EnablePetSounds, "SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume, "Dialog", CVARS.Sound_DialogVolume)
RunTimers()
CURSOR = { type = 1, id = 35591, lines = { { leftText = "Flotteur" } } }
Fire("WORLD_CURSOR_TOOLTIP_UPDATE")
log("---- toggle mute off mid cast, then boost change")
NS.SetFishingMute(false)
log("music", CVARS.Sound_MusicVolume, "pet", CVARS.Sound_EnablePetSounds, "SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume)
FishNChillDB.fishingLoudBoost = 1.5
NS.FishingLoudBoostChanged()
log("SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume, "Music", CVARS.Sound_MusicVolume)
log("---- combat, then stop in combat")
InCombat = true
CURSOR = nil
Fire("WORLD_CURSOR_TOOLTIP_UPDATE")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "x", 7620)
log("in combat SFX", CVARS.Sound_SFXVolume)
InCombat = false
Fire("PLAYER_REGEN_ENABLED")
log("after combat SFX", CVARS.Sound_SFXVolume, "Master", CVARS.Sound_MasterVolume, "restore", tostring(FishNChillDB.fishingRestore))
log("stats", FishNChillDB.fishingStats.casts, tostring(FishNChillDB.fishingStats.cues), tostring(FishNChillDB.fishingStats.pointed))
log("---- lure wears off")
ENCHANT = nil
Fire("UNIT_INVENTORY_CHANGED", "player")
log("---- crash leftover at next login")
FishNChillDB.fishingRestore = { Sound_SFXVolume = { o = "0.5", s = "1" } }
CVARS.Sound_SFXVolume = "1"
NS.SetFishing(true)
log("SFX", CVARS.Sound_SFXVolume, tostring(FishNChillDB.fishingRestore))
