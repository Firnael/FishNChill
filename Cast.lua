-- Fish 'n' Chill: following a cast, from the moment the Fishing channel starts to its end.
--
-- While the channel runs, two things matter to the key (Key.lua):
--   * in reach: the soft-interact target is the bobber, so the Interact Key can reel it in. The
--     target's GUID comes with PLAYER_SOFT_INTERACT_CHANGED; the bobber is GameObject 35591.
--   * pointed at: the bobber is under the mouse cursor, read from C_TooltipInfo.GetWorldCursor()
--     at WORLD_CURSOR_TOOLTIP_UPDATE, by id or GUID, or failing both by the tooltip's first line
--     against the bobber's name (learned from the soft target; English until then).
-- Both events are listened to only during the channel.
--
-- If the bobber hasn't come into reach after a while, a line in the error area says so and how to
-- deal with it. The wait follows how long the bobber has taken lately: the slowest of the last ten
-- casts plus a second, kept between 3 and 6 seconds (a flat 1.5 s spoke up on casts that came into
-- reach afterwards).
--
-- FishNChillDB.fishingStats keeps counts and samples that can be read after playing: casts,
-- reached, pointed, cues, cuesEarly (a cue shown on a cast that came into reach later), reachTimes
-- (seconds to reach, last ten) and cursor (the last five distinct cursor readings).

local _, ns = ...
local L = ns.L

local Cast = {}
ns.Cast = Cast

local FISHING = 7620           -- Fishing; the game casts the highest rank known by its name
local RANKS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true }
local BOBBER = 35591
local MAIN_HAND = INVSLOT_MAINHAND or 16
local WEAPON = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local POLE = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
local CUE_FLOOR, CUE_CEILING, CUE_SPARE = 3, 6, 1
local REACH_KEPT, CURSOR_KEPT = 10, 5

-----------------------------
-- Fishing, the pole, the bobber
-----------------------------
function ns.FishingSpellName()
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(FISHING) or nil
end

-- Whether a channel's spell is Fishing: one of its ranks, or anything bearing its name.
function ns.IsFishingChannel(spellID)
    if ns.IsSecretV(spellID) or type(spellID) ~= "number" then return false end
    if RANKS[spellID] then return true end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    return name ~= nil and name == ns.FishingSpellName()
end

function ns.FishingPoleEquipped()
    local id = GetInventoryItemID("player", MAIN_HAND)
    if not id then return false end
    local classID, subclassID = select(6, C_Item.GetItemInfoInstant(id))
    return classID == WEAPON and subclassID == POLE
end

local function IsBobberGUID(guid)
    if ns.IsSecretV(guid) or type(guid) ~= "string" then return false end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    return kind == "GameObject" and tonumber(id) == BOBBER
end

local function BobberName()
    local learned = ns.DB().fishingBobberName
    if type(learned) == "string" and learned ~= "" then return learned end
    local locale = GetLocale and GetLocale()
    if type(locale) == "string" and locale:find("^en") then return "Fishing Bobber" end
end

local function LearnBobberName()
    local ok, name = pcall(UnitName, "softinteract")
    if ok and not ns.IsSecretV(name) and type(name) == "string" and name ~= "" then
        ns.DB().fishingBobberName = name
    end
end

-----------------------------
-- Stats
-----------------------------
local function Stats()
    local db = ns.DB()
    if type(db.fishingStats) ~= "table" then db.fishingStats = {} end
    return db.fishingStats
end

local function Tally(field)
    local stats = Stats()
    stats[field] = (tonumber(stats[field]) or 0) + 1
end

-- Appends to a list in the stats, keeping its last `keep` entries.
local function Remember(field, value, keep)
    local stats = Stats()
    local list = type(stats[field]) == "table" and stats[field] or {}
    list[#list + 1] = value
    while #list > keep do table.remove(list, 1) end
    stats[field] = list
end

local function CueWait()
    local slowest = 0
    local times = Stats().reachTimes
    for _, t in ipairs(type(times) == "table" and times or {}) do
        if type(t) == "number" then slowest = math.max(slowest, t) end
    end
    return math.min(CUE_CEILING, math.max(CUE_FLOOR, slowest + CUE_SPARE))
end

-----------------------------
-- The cursor
-----------------------------
local function Plain(v) if ns.IsSecretV(v) then return nil end return v end

local function SameReading(a, b)
    return a and b and a.t == b.t and a.i == b.i and a.g == b.g and a.x == b.x
end

-- Whether the thing under the cursor is the bobber. Each new kind of reading is kept in the stats
-- (and printed in debug mode), to check which fields the client fills.
local function CursorOnBobber()
    if not (C_TooltipInfo and C_TooltipInfo.GetWorldCursor) then return false end
    local ok, info = pcall(C_TooltipInfo.GetWorldCursor)
    if not ok or type(info) ~= "table" then return false end
    local id, guid = Plain(info.id), Plain(info.guid)
    local first = type(info.lines) == "table" and info.lines[1]
    local text = type(first) == "table" and Plain(first.leftText) or nil
    local reading = { t = Plain(info.type), i = id, x = text,
        g = type(guid) == "string" and (guid:match("^(%a+)") or "?") or nil }
    local seen = Stats().cursor
    if not SameReading(type(seen) == "table" and seen[#seen], reading) then
        Remember("cursor", reading, CURSOR_KEPT)
        ns.DevPrint(("Cast: cursor reading type %s, id %s, guid %s, \"%s\""):format(
            tostring(reading.t), tostring(reading.i), tostring(reading.g), tostring(reading.x)))
    end
    if id == BOBBER or IsBobberGUID(guid) then return true end
    local name = BobberName()
    return name ~= nil and text == name
end

-----------------------------
-- The channel
-----------------------------
local frame = CreateFrame("Frame")
local channeling, inReach, pointedAt = false, false, false
local cast = {}                -- this cast: { at, reached, pointed, cued }
local cueTimer

function Cast.IsChanneling() return channeling end
function Cast.InReach() return inReach end
function Cast.PointedAt() return pointedAt end

local function Changed() if ns.KeyRefresh then ns.KeyRefresh() end end

local function SoftTarget(guid)
    inReach = IsBobberGUID(guid)
    if inReach then
        LearnBobberName()
        if channeling and not cast.reached then
            cast.reached = true
            Tally("reached")
            local took = math.max(0, GetTime() - cast.at)
            Remember("reachTimes", math.floor(took * 10 + 0.5) / 10, REACH_KEPT)
            if cast.cued then Tally("cuesEarly") end
            ns.DevPrint(("Cast: bobber in reach after %.1f s"):format(took))
        end
    end
    Changed()
end

-- Reads the soft target as it is now. Its GUID may be a secret value, so it's handed on, never
-- tested.
local function ReadSoftTarget()
    local ok, guid = pcall(UnitGUID, "softinteract")
    SoftTarget(ok and guid or nil)
end

local function Cursor()
    pointedAt = channeling and CursorOnBobber() or false
    if pointedAt and not inReach and not cast.pointed then
        cast.pointed = true
        Tally("pointed")
    end
    Changed()
end

local function Cue()
    cueTimer = nil
    if not channeling or cast.reached then return end
    ReadSoftTarget()
    if cast.reached then return end
    local key = ns.FishingKeyInUse and ns.FishingKeyInUse()
    if not key or not UIErrorsFrame then return end
    local shown = ns.KeyText(key)
    UIErrorsFrame:AddMessage(L["Bobber too far for the key. Aim at it and press %s, or press %s to recast."]:format(shown, shown),
        ns.GOLD.r, ns.GOLD.g, ns.GOLD.b)
    cast.cued = true
    Tally("cues")
end

local function ChannelStarted()
    channeling = true
    cast = { at = GetTime() }
    Tally("casts")
    ns.Sound.Start()
    frame:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED")
    frame:RegisterEvent("WORLD_CURSOR_TOOLTIP_UPDATE")
    pointedAt = CursorOnBobber()
    ReadSoftTarget()
    if cueTimer then cueTimer:Cancel() end
    cueTimer = C_Timer.NewTimer(CueWait(), Cue)
end

local function ChannelEnded()
    channeling, inReach, pointedAt = false, false, false
    frame:UnregisterEvent("PLAYER_SOFT_INTERACT_CHANGED")
    frame:UnregisterEvent("WORLD_CURSOR_TOOLTIP_UPDATE")
    if cueTimer then cueTimer:Cancel(); cueTimer = nil end
    Changed()
    if ns.Sound.IsActive() or ns.DB().fishingRestore then ns.Sound.Stop() end
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if ns.IsFishingChannel(select(3, ...)) then ChannelStarted() end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        local spellID = select(3, ...)
        -- a secret id at the end of a channel we follow is taken as ours ending
        if channeling and (ns.IsSecretV(spellID) or ns.IsFishingChannel(spellID)) then ChannelEnded() end
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        if channeling then SoftTarget((select(2, ...))) end
    elseif event == "WORLD_CURSOR_TOOLTIP_UPDATE" then
        if channeling then Cursor() end
    end
end)

function Cast.Enable(on)
    if on then
        frame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
        frame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
    else
        frame:UnregisterAllEvents()
        if cueTimer then cueTimer:Cancel(); cueTimer = nil end
        channeling, inReach, pointedAt = false, false, false
    end
end
