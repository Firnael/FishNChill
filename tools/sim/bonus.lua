-- The skill line with every mix of pole, lure and food, with the values a client gave in game.
TRACE_TEXT = true
local total, stat, enchant, food = 0, {}, nil, nil
_G.GetProfessions = function() return nil, nil, nil, 1 end
_G.GetProfessionInfo = function() return "Pêche", 136245, 260, 300, 2, 123, 356, total, -1, 0, "Pêche" end
C_Item.GetItemStats = function(link) return stat[link:match("item:(%d+)")] end
C_Item.GetItemCount = function() return 0 end
_G.GetWeaponEnchantInfo = function() if enchant then return true, 500000, 0, enchant end return false end
_G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if id == 1249521 and food then return food end end }
local t0 = 1700000000
_G.time = function() return t0 end
FishNChillDB = { fishingKey = "F" }
Fire("PLAYER_LOGIN")
local function Case(name, t, s, e, f)
  total, stat, enchant, food = t, { ["6256"] = { ITEM_MOD_FISHING_SHORT = s } }, e, f
  FishNChillCharDB.fishingLureTimer = nil
  log("CASE", name)
  NS.FishingLogShow()
end
Case("bare", 0, nil)
Case("pole", 20, 20)
Case("pole, lure", 95, 20, 265)
Case("pole, lure, food", 113, 20, 265, { icon = "cheese", points = { 18 } })
Case("food without its number", 113, 20, 265, { icon = "cheese" })
Case("gloves' enchant", 97, 20, 265)
Case("Camper's Lure", 80, 20, 8773)
Case("total not caught up yet", 0, 20)
Case("total behind its parts", 20, 20, 265)
