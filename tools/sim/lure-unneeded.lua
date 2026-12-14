-- No lure where the skill is enough without one; lured again as soon as it isn't.
local cur, bonus, zone, enchant = 273, 38, 1450, nil
_G.GetProfessionInfo = function() return "Pêche", 136245, cur, 300, 2, 123, 356, bonus end
_G.C_Map = { GetBestMapForUnit = function() return zone end, GetMapInfo = function() return { parentMapID = 0 } end, GetAreaInfo = function() end }
_G.GetRealZoneText = function() return "Zone" end
_G.GetSubZoneText = function() return "" end
_G.IsInInstance = function() return false end
_G.GetWeaponEnchantInfo = function() if enchant then return true, 500000, 0, enchant end return false end
C_Item.GetItemCount = function(id) return id == 6532 and 11 or 0 end
C_Item.GetItemNameByID = function() return "Verroterie" end
FishNChillDB = { fishingKey = "F" }
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD")
local function Case(name)
  log("CASE", name)
  local r = NS.LureRow()
  log("   row:", r and r.name, r and r.right or "", "unneeded:", NS.FishingLureUnneeded())
end
Case("311 of 300, no lure")
bonus = 20; Fire("UNIT_AURA", "player"); Case("the food ran out: 293")
bonus, enchant = 95, 265; Fire("UNIT_INVENTORY_CHANGED", "player"); Case("lure on: 293 without it")
bonus, enchant = 38, nil; Fire("UNIT_INVENTORY_CHANGED", "player"); Case("lure gone, food back: 311")
zone = 1452; Fire("ZONE_CHANGED_NEW_AREA"); Case("Winterspring, 425")
zone = 1418; Fire("ZONE_CHANGED_NEW_AREA"); Case("a zone of unknown level")
