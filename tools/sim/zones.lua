-- The skill's tooltip: the zone's level, its special waters, a dungeon, an unknown zone.
local map, sub, inst, zone = 1450, "", nil, "Reflet-de-Lune"
local PARENT, AREA = { [9999] = 1450, [1450] = 1414, [1444] = 1414, [1418] = 1415 }, { [1112] = "Lac Jademir" }
_G.C_Map = { GetBestMapForUnit = function() return map end, GetMapInfo = function(m) return { parentMapID = PARENT[m] or 0 } end, GetAreaInfo = function(a) return AREA[a] end }
_G.GetRealZoneText = function() return zone end
_G.GetSubZoneText = function() return sub end
_G.IsInInstance = function() return inst ~= nil end
_G.GetInstanceInfo = function() return zone, "party", 1, "", 5, 0, false, inst end
GameTooltip.AddLine = function(_, t) log("   ", t) end
GameTooltip.AddDoubleLine = function(_, a, b, _, _, _, r, g) log("   ", a, b, ("%.2f %.2f"):format(r, g)) end
Fire("PLAYER_LOGIN")
local function Case(name, skill) log("CASE", name, skill); NS.FishingZoneTip(skill) end
Case("Moonglade", 341)
Case("Moonglade, no bonus", 261)
Case("Moonglade, too low", 150)
map = 9999; Case("a cave inside it", 300)
map, zone, sub = 1444, "Feralas", "Lac Jademir"; Case("Jademir Lake", 341)
sub = "Camp Mojache"; Case("the rest of Feralas", 341)
map, zone, sub = 1418, "Terres ingrates", ""; Case("no level known", 341)
map = nil; Case("no map", 341)
map, inst, zone = nil, 329, "Stratholme"; Case("a dungeon", 425)
inst, map, zone, sub = nil, 2548, "Rives Claires", ""; Case("Riverglades, an estimate", 220)
map, zone = 2482, "Mont Hyjal"; PARENT[2482] = 1414; Case("Hyjal, unknown", 341)
