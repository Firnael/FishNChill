-- Opening a bloated fish: what it held is noted once, and gives its value in the log.
local FISH, RAW, JUNK, GEM = 13881, 13758, 555001, 7909
local bags = { [FISH] = 3 }
local LOOT, GUID, VENDOR = {}, nil, { [FISH] = 100, [JUNK] = 40 }
_G.ITEM_OPENABLE, _G.GOLD_AMOUNT, _G.SILVER_AMOUNT, _G.COPPER_AMOUNT = "<Ouvrir>", "%d Or", "%d Argent", "%d Cuivre"
_G.GetNumLootItems = function() return #LOOT end
_G.GetLootSlotType = function(i) return LOOT[i].money and 2 or 1 end
_G.GetLootSlotLink = function(i) return LOOT[i][1] and "|Hitem:" .. LOOT[i][1] .. "::|h[x]|h" end
_G.GetLootSlotInfo = function(i) local l = LOOT[i] if l.money then return 1, l.money end return 1, "Item" .. l[1], l[2], nil, l[1] == JUNK and 0 or 1 end
_G.GetLootSourceInfo = function() return GUID end
C_Item.GetItemIDByGUID = function(g) return tonumber(g:match("^Item%-(%d+)")) end
local TRUNK = 21150
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end
C_Container.GetContainerItemInfo = function(_, slot)
  if slot == 1 then return { itemID = RAW, hasLoot = false } end
  if slot == 2 then return { itemID = TRUNK, hasLoot = true } end
  if bags[FISH] > 0 then return { itemID = FISH, hasLoot = true } end
end
C_TooltipInfo.GetBagItem = function(_, slot) return { lines = { { leftText = "x" }, slot == 2 and { leftText = LOCKED } or nil } } end
C_Item.GetItemInfo = function(id) return "Item" .. id, nil, id == JUNK and 0 or 1, 1, 1, "", "", 1, "", 1, VENDOR[id] or 0 end
C_TooltipInfo.GetItemByID = function() return { lines = { { leftText = "x" } } } end   -- as in game: only a copy in the bags says it opens
local fishing = false
_G.IsFishingLoot = function() return fishing end
FishNChillDB = { fishingKey = "F", prices = { [RAW] = { price = 15, timestamp = os.time() }, [GEM] = { price = 9000, timestamp = os.time() } } }
Fire("PLAYER_LOGIN")
local function Loot(from, list, taken)
  LOOT, GUID = list, from
  Fire("LOOT_READY", true); Fire("LOOT_OPENED", true, from ~= nil and from:find("^Item") ~= nil)
  for i = 1, taken or #list do Fire("LOOT_SLOT_CLEARED", i) end
  Fire("LOOT_CLOSED")
end
local function Row(name)
  local rows, total = NS.Session.Rows(FishNChillCharDB.fishingSession, "count")
  for _, r in ipairs(rows) do
    if r.id == FISH then log("FISH", name, "x" .. r.count, tostring(r.value), r.guess and "guess" or "", "total", tostring(total), "can open", tostring(NS.OpenableInBags()[FISH])) end
  end
end
fishing = true
for _ = 1, 3 do Loot("GameObject-1", { { FISH, 1 } }) end
fishing = false
Row("none opened")
Loot("Item-" .. FISH .. "-A", { { RAW, 1 }, { JUNK, 1 } })
Row("one opened: 15 + 40, the others at that")
Loot("Item-" .. FISH .. "-B", { { GEM, 1 }, { JUNK, 1 }, { money = "1 Argent\n5 Cuivre" } }, 1)
Row("a gem, junk and 1s 5c")
Loot("Item-" .. FISH .. "-B", { { JUNK, 1 }, { money = "1 Argent\n5 Cuivre" } })
Row("its leftovers: nothing new")
Loot("Creature-9", { { RAW, 4 } })
Row("a corpse: nothing new")
Loot("Item-" .. FISH .. "-C", { { RAW, 1 } }); bags[FISH] = 0
Row("all opened")
log("AVERAGE", NS.OpenedAverage(FISH))
NS.FishingLogShow()
log("OPENABLE raw, locked trunk:", tostring(NS.OpenableInBags()[RAW]), tostring(NS.OpenableInBags()[TRUNK]))
FishNChillCharDB.fishingSession = nil
fishing = true; Loot("GameObject-2", { { FISH, 1 } }); fishing = false
Row("next session, at the average")
-- The fanfare: for a bloated fish, not for a raw one.
_G.PlaySound = function(kit, channel) log("FANFARE", kit, channel) end
fishing = true
log("CATCH raw"); Loot("GameObject-3", { { RAW, 1 } })
log("CATCH bloated"); Loot("GameObject-4", { { RAW, 1 }, { FISH, 1 } })
log("LATEST", FishNChillCharDB.fishingSession.latest.id)
