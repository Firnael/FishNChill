-- Fish 'n' Chill: the Fishing skill each place asks for, shown when the skill is pointed at in the
-- log (ns.FishingZoneTip), and used to spare the lures where the skill is enough without one.
--
-- The client doesn't have it, since the server rolls each catch. These are the original game's
-- base levels as the cMaNGOS project keeps them (classic-db, table skill_fishing_base_level, by
-- AreaTable ID), with zones turned into the map IDs of client 1.60.1.71346. A cast lands with a
-- (skill - base + 5)% chance, bonuses counted, so every one does from base + 95.
--
-- WoW Forever's own zones aren't there. Those in ESTIMATED are worked out from what players catch
-- (wowgoldscout.com, December 2026): each level of zone has its own mix of fish. Riverglades and
-- Shen'dralas have the trout and catfish of the 225 zones and none of the 300 ones' redgill;
-- Zephras Isle is a starting zone, fished from skill 1. The tooltip says it's an estimate. Mount
-- Hyjal is left unknown: it has the fish of a 425 zone, but is fished at skills far too low for one.

local _, ns = ...
local L = ns.L

local SURE = 95
local FISHING_SKILL = 356

-- [uiMapID] = base level.
local ZONES = {
    -- Eastern Kingdoms
    [1416] = 130, [1417] = 130,                 -- Alterac Mountains, Arathi Highlands
    [1420] = -70, [1421] = -20,                 -- Tirisfal Glades, Silverpine Forest
    [1422] = 205, [1423] = 330,                 -- Western and Eastern Plaguelands
    [1424] = 55, [1425] = 205,                  -- Hillsbrad Foothills, the Hinterlands
    [1426] = -70, [1428] = 330,                 -- Dun Morogh, Burning Steppes
    [1429] = -70, [1430] = 330,                 -- Elwynn Forest, Deadwind Pass
    [1431] = 55, [1432] = -20,                  -- Duskwood, Loch Modan
    [1433] = 55, [1434] = 130,                  -- Redridge Mountains, Stranglethorn Vale
    [1435] = 130, [1436] = -20, [1437] = 55,    -- Swamp of Sorrows, Westfall, Wetlands
    -- Kalimdor
    [1411] = -70, [1412] = -70, [1413] = -20,   -- Durotar, Mulgore, the Barrens
    [1438] = -70, [1439] = -20, [1440] = 55,    -- Teldrassil, Darkshore, Ashenvale
    [1441] = 130, [1442] = 55, [1443] = 130,    -- Thousand Needles, Stonetalon Mountains, Desolace
    [1444] = 205, [1445] = 130, [1446] = 205,   -- Feralas, Dustwallow Marsh, Tanaris
    [1447] = 205, [1448] = 205, [1449] = 205,   -- Azshara, Felwood, Un'Goro Crater
    [1450] = 205, [1451] = 330, [1452] = 330,   -- Moonglade, Silithus, Winterspring
    -- cities: Stormwind, Orgrimmar, Ironforge, Thunder Bluff, Darnassus, Undercity
    [1453] = -20, [1454] = -20, [1455] = -20, [1456] = -20, [1457] = -20, [1458] = -20,
}

-- [uiMapID] = base level, an estimate.
local ESTIMATED = {
    [2521] = -70, [2665] = -70,                 -- Zephras Isle (two maps)
    [2548] = 130, [2652] = 130,                 -- Riverglades, Shen'dralas
}

local function Level(map) return ZONES[map] or ESTIMATED[map] end

-- Waters with a level of their own in a zone: [uiMapID] = { [AreaTable ID] = base level }.
local WATERS = {
    [1434] = { [297] = 205 },                              -- Jaguero Isle
    [1444] = { [1112] = 330 },                             -- Jademir Lake
    [1447] = { [1222] = 330, [1227] = 330, [3140] = 330 }, -- Hetaera's Clutch, Bay of Storms, Scalebeard's Cave
}

-- [instance map ID] = base level.
local DUNGEONS = {
    [36] = -20, [43] = -20, [48] = -20,        -- the Deadmines, Wailing Caverns, Blackfathom Deeps
    [109] = 205, [189] = 130, [349] = 205,     -- Sunken Temple, Scarlet Monastery, Maraudon
    [289] = 330, [309] = 330, [329] = 330,     -- Scholomance, Zul'Gurub, Stratholme
}

local function Text(v) if type(v) == "string" and not ns.IsSecretV(v) and v ~= "" then return v end end

-- Where the player stands: the place's name, its base level (nil when unknown), and whether that's
-- an estimate.
function ns.FishingPlace()
    local zone = Text(GetRealZoneText and GetRealZoneText()) or Text(GetZoneText and GetZoneText())
    if IsInInstance and IsInInstance() then
        return zone, DUNGEONS[select(8, GetInstanceInfo()) or 0]
    end
    -- a cave or a building may have a map of its own, inside the zone's
    local map = C_Map and C_Map.GetBestMapForUnit("player")
    for _ = 1, 5 do
        if ns.IsSecretV(map) or not map or Level(map) then break end
        local info = C_Map.GetMapInfo(map)
        map = info and info.parentMapID
    end
    if ns.IsSecretV(map) or not map or not Level(map) then return zone, nil end
    local here = Text(GetSubZoneText and GetSubZoneText())
    for area, base in pairs(here and WATERS[map] or {}) do
        if C_Map.GetAreaInfo(area) == here then return here, base end
    end
    return zone, Level(map), ZONES[map] == nil
end

-- The chance in % that a cast lands, from `skill` (bonuses counted).
function ns.FishingChance(skill, base) return math.max(0, math.min(100, skill - base + 5)) end

-- The skill without any lure and the one that misses nothing here, when the first is enough: a lure
-- would be wasted. Nil when it isn't, or when the place's level isn't known.
function ns.FishingLureUnneeded()
    local _, base = ns.FishingPlace()
    local skill = base and ns.ProfessionSkill(FISHING_SKILL)
    if not skill then return nil end
    local lure = ns.LureBonus and ns.LureBonus()
    local own, needed = skill.cur + skill.bonus - (lure and lure.value or 0), base + SURE
    if own >= needed then return own, needed end
end

-- Fills the tooltip for `skill`, bonuses counted.
function ns.FishingZoneTip(skill)
    local place, base, estimate = ns.FishingPlace()
    GameTooltip:AddLine(place or L["Fishing"], 1, 1, 1)
    if not base then
        GameTooltip:AddLine(L["The skill this zone asks for isn't known."], 0.7, 0.7, 0.7, true)
        return
    end
    local needed, chance = base + SURE, ns.FishingChance(skill, base)
    local r, g, b = 1, 0.25, 0.25
    if chance >= 100 then r, g, b = 0.25, 1, 0.25 elseif chance >= 50 then r, g, b = 1, 0.82, 0 end
    GameTooltip:AddDoubleLine(L["Skill to miss nothing"], needed, 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["Your skill"], skill, 1, 0.82, 0, r, g, b)
    GameTooltip:AddDoubleLine(L["Casts that land"], ("%d%%"):format(chance), 1, 0.82, 0, r, g, b)
    if estimate then GameTooltip:AddLine(L["This zone's level is an estimate, from what players catch there."], 0.7, 0.7, 0.7, true) end
end
