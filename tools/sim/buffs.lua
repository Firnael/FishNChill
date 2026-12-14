-- The buffs with their own line (rack or hut, fishing food), kept in combat if the game hides auras.
TRACE_TEXT = true
local auras, now = {}, 1000
_G.C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end }
_G.GetTime = function() return now end
_G.InCombatLockdown = function() return InCombat end
FishNChillDB = { fishingKey = "F" }
Fire("PLAYER_LOGIN")
local RACK = { name = "Pêche peu commune", icon = 133899, expirationTime = 4600, auraInstanceID = 7 }
local HUT = { name = "Pêche rare", icon = 5976329, expirationTime = 4600, auraInstanceID = 8 }
local function Case(name)
  TRACE_TEXT = false
  local out = {}
  for _, b in ipairs(NS.FishingBuffs()) do out[#out + 1] = b.name .. " " .. NS.Clock(b.left) end
  log("CASE", name, #out > 0 and table.concat(out, " | ") or "none")
end
NS.FishingLogShow()
Case("nothing")
local FOOD = { name = "Bien nourri", icon = 133971, expirationTime = 1900, auraInstanceID = 9, points = { 18 } }
auras[1249521] = FOOD; Case("food alone")
auras[1280341] = RACK; Case("rack and food")
TRACE_TEXT = true; log("DRAWN"); NS.FishingLogRefresh()
auras[1280342] = HUT; Case("rack, hut and food")
auras = {}; InCombat = true; now = 1060; Case("hidden in combat")
InCombat = false; Case("gone after it")
auras[1280341] = RACK; now = 4601; Case("run out")
