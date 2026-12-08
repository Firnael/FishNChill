local function dump(v, ind)
  ind = ind or ""
  if type(v) ~= "table" then return tostring(v) end
  local keys = {} for k in pairs(v) do keys[#keys+1] = k end
  table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out+1] = ind .. "  " .. tostring(k) .. " = " .. dump(v[k], ind .. "  ") end
  return "{\n" .. table.concat(out, "\n") .. "\n" .. ind .. "}"
end
_G.PlaySound = function(k, ch) log("SOUND", k, ch) end
LOOT = {}
_G.GetNumLootItems = function() return #LOOT end
_G.GetLootSlotType = function() return 1 end
_G.GetLootSlotLink = function(i) return "|cff|Hitem:" .. LOOT[i][1] .. "::|h[x]|h|r" end
_G.GetLootSlotInfo = function(i) local l = LOOT[i] return "icon" .. l[1], "Item" .. l[1], l[2], nil, l[3] end
_G.C_TooltipInfo.GetItemByID = function(id) if id == 999 then return { lines = { { leftText = "Caisse" }, { leftText = ITEM_OPENABLE } } } end return { lines = {} } end
local t0 = 1700000000
_G.time = function() return T or t0 end
FishNChillDB = { fishingKey = "F", prices = { [6289] = { price = 150, timestamp = t0 } } }
Fire("PLAYER_LOGIN")
T = t0 + 10
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 7620)
T = t0 + 25
LOOT = { { 6289, 2, 1 }, { 6291, 1, 1 } }
Fire("LOOT_READY"); Fire("LOOT_OPENED", true); Fire("LOOT_CLOSED")
T = t0 + 40
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 7620)
T = t0 + 300
LOOT = { { 999, 1, 1 }, { 6289, 1, 1 } }
Fire("LOOT_OPENED", false); Fire("LOOT_CLOSED")
T = t0 + 320
LOOT = { { 13757, 1, 4 } }
Fire("LOOT_OPENED", false); Fire("LOOT_CLOSED")
log("ids", table.concat(NS.FishingLogItemIDs(), ","))
-- close via toggle, closing message via the close path isn't reachable; toggle twice
SlashCmdList.FISHNCHILLLOG()
SlashCmdList.FISHNCHILLLOG()
T = t0 + 2000
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "x", 7620)
FishNChillCharDB.fishingSession.skill0 = nil
log("CHAR", dump(FishNChillCharDB))
