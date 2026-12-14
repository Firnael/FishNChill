-- Fish 'n' Chill: what the bonus on the Fishing skill is made of, for the log's skill bar.
--
-- The game gives one total (Session.lua, ns.ProfessionSkill), the pole, the lure and buffs all in
-- it. Each part is read apart: the pole and other gear from their Fishing stat, the lure from the
-- pole's temporary enchant (Lure.lua), the buffs from their aura. The total stays the game's word:
-- what the known parts leave over is a part of its own (an enchant on the gloves, say), and parts
-- that add up to more than it, as for a moment after a swap, aren't shown at all.
--
-- A camp's fishing rack and hut give a buff of another kind: no skill, but extra catches for an
-- hour. It has a line of its own in the log with its time left, and so has fishing food
-- (ns.FishingBuffs).

local _, ns = ...

local MAIN_HAND = INVSLOT_MAINHAND or 16
local LAST_SLOT = 19
local STAT = "ITEM_MOD_FISHING_SHORT"
local OTHER_ICON = "Interface\\Icons\\Trade_Fishing"
-- The buffs that add to Fishing in the client's spell tables (1.60.1).
local BUFFS = {
    1249521,   -- Well Fed, from fishing food (+3 to +25)
    1225468,   -- Master Forager
    1321323,   -- Shiny Silver Coin
}

local function GearBonus(slot)
    local link = GetInventoryItemLink("player", slot)
    local stats = link and C_Item.GetItemStats and C_Item.GetItemStats(link)
    local value = type(stats) == "table" and stats[STAT]
    if not value or ns.IsSecretV(value) then return 0 end
    return tonumber(value) or 0
end

-- The buff as a part, its value nil when the game doesn't say; nil when it isn't on.
local function Buff(spellID)
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get then return nil end
    local ok, aura = pcall(get, spellID)
    if not ok or ns.IsSecretV(aura) or type(aura) ~= "table" then return nil end
    local value = not ns.IsSecretV(aura.points) and type(aura.points) == "table" and aura.points[1]
    if ns.IsSecretV(value) then value = nil end
    local icon = aura.icon
    if not icon or ns.IsSecretV(icon) then icon = OTHER_ICON end
    return { icon = icon, value = tonumber(value) }
end

-- The buffs with a line of their own in the log, in its order; of several on one line, the first
-- that's on.
local TIMED = {
    { 1280342, 1280341 },   -- extra catches: Rare Fishing (a hut), Uncommon Fishing (a rack)
    { 1249521 },            -- Well Fed from fishing food; other food's has another ID, and no place here
}
local seen = {}   -- by line, the last one seen: in combat the game may keep auras to itself

local function TimedBuff(line, spells)
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get then return nil end
    if not InCombatLockdown() then seen[line] = nil end
    for _, spellID in ipairs(spells) do
        local ok, aura = pcall(get, spellID)
        if ok and not ns.IsSecretV(aura) and type(aura) == "table"
            and not (ns.IsSecretV(aura.name) or ns.IsSecretV(aura.icon) or ns.IsSecretV(aura.expirationTime)) then
            seen[line] = { name = aura.name, icon = aura.icon, ends = tonumber(aura.expirationTime) or 0, auraID = aura.auraInstanceID }
            break
        end
    end
    local buff = seen[line]
    if not buff then return nil end
    local left = buff.ends > 0 and buff.ends - GetTime() or nil
    if left and left <= 0 then return nil end
    return { name = buff.name, icon = buff.icon, left = left, auraID = buff.auraID }
end

-- Those that are on, { { name, icon, left = seconds, auraID }, ... }.
function ns.FishingBuffs()
    local list = {}
    for line, spells in ipairs(TIMED) do list[#list + 1] = TimedBuff(line, spells) end
    return list
end

-- The parts of the bonus `total`, { { icon, value }, ... }, or nil when they can't be told.
function ns.FishingBonusParts(total)
    if not total or total <= 0 then return nil end
    local parts, left, unsaid = {}, total, nil
    local function Add(part)
        if not part then return end
        if not part.value then
            unsaid = unsaid or part
        elseif part.value > 0 then
            left = left - part.value
        else
            return
        end
        parts[#parts + 1] = part
    end
    local function Gear(slot)
        Add({ icon = GetInventoryItemTexture("player", slot) or OTHER_ICON, value = GearBonus(slot) })
    end
    Gear(MAIN_HAND)
    for slot = 1, LAST_SLOT do
        if slot ~= MAIN_HAND then Gear(slot) end
    end
    Add(ns.LureBonus and ns.LureBonus())
    for _, spellID in ipairs(BUFFS) do Add(Buff(spellID)) end

    if left < 0 then return nil end
    if unsaid then
        unsaid.value = left   -- the one the game gave no number for is the rest
    elseif left > 0 then
        parts[#parts + 1] = { icon = OTHER_ICON, value = left }
    end
    for i = #parts, 1, -1 do
        if not parts[i].value or parts[i].value <= 0 then table.remove(parts, i) end
    end
    return parts
end
