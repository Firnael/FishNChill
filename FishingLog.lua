-- Fish 'n' Chill: the Fishing Log. It keeps the character's fishing session and shows it in the
-- log window (LogWindow.lua): catches, catches per hour, their value, the Fishing skill and what it
-- gained, the latest catch and everything caught so far.
--
-- A cast counts when a Fishing channel starts, whichever way it was cast. A catch is a loot window
-- the game flags as fishing loot (IsFishingLoot, which the default loot window checks too), read
-- once per window at LOOT_READY or LOOT_OPENED, whichever comes first with the flag set, Auto Loot
-- on or off.
--
-- Opening something from the bags is noted too, for what it's worth (Open.lua).
--
-- The session is FishNChillCharDB.fishingSession. Time counts while fishing (casts up to IDLE
-- seconds apart); after GAP seconds without a cast or a catch, the next one starts a new session
-- and the old one, if it caught anything, goes to the top of FishNChillCharDB.fishingHistory (the
-- last KEEP). The window opens by itself at a cast while the log is on (`fishingLog`); closed by
-- the player, it stays closed until the next session (/fnc log opens it). Nothing is listened to
-- while the log is off.

local _, ns = ...
local L = ns.L

local IDLE = 90
local GAP = 900
local KEEP = 50
local FISHING_SKILL = 356
local Session = ns.Session

local events = CreateFrame("Frame")
local window, ticker
local on = false
local lootRead = false   -- the open loot window was counted

-- The label of the latest card for a catch of rare quality or better.
local CATCH_BY_QUALITY = { [3] = L["Rare catch"], [4] = L["Epic catch"], [5] = L["Legendary catch"],
    [6] = L["Artifact catch"], [7] = L["Heirloom catch"] }

-----------------------------
-- The session
-----------------------------
local function ToHistory(s)
    if not s or (s.catches or 0) == 0 then return end
    local char = ns.CharDB()
    local history = type(char.fishingHistory) == "table" and char.fishingHistory or {}
    table.insert(history, 1, Session.Archive(s, time(), IDLE, { catches = s.catches, casts = s.casts, gain = s.gain }))
    for i = #history, KEEP + 1, -1 do history[i] = nil end
    char.fishingHistory = history
end

local function Begin()
    local s = Session.New(time())
    s.casts, s.catches = 0, 0
    ns.CharDB().fishingSession = s
    return s
end

-- The current session, or nil. With `active`, something is happening: an expired session goes to
-- History and a fresh one starts.
local function Current(active)
    local s = ns.CharDB().fishingSession
    if type(s) ~= "table" or type(s.items) ~= "table" then s = nil end
    if active and Session.Stale(s, time(), GAP) then
        ToHistory(s)
        s = Begin()
    end
    return s
end

-- The Fishing skill now; with a session, its gain since the session began (counted afresh if the
-- skill's name changed, as with another language).
local function Skill(s)
    local skill = ns.ProfessionSkill(FISHING_SKILL)
    if skill then skill.parts = ns.FishingBonusParts(skill.bonus) end
    if not skill or not s then return skill end
    if not s.skill0 or s.skillName ~= skill.name then s.skill0, s.skillName = skill.cur, skill.name end
    s.gain = skill.cur - s.skill0
    skill.gain = s.gain
    return skill
end

-----------------------------
-- Celebrating
-----------------------------
-- A great catch (rare or better, or something to open) gets the window's halo and a loot toast
-- sound, the legendary one from epic up, on the Master channel since Louder Splash may have moved
-- the others. The numbers stand in for a client without the SOUNDKIT names.
local function Celebrating() return ns.DB().fishingFanfare ~= false end

local function Fanfare(quality)
    if not (Celebrating() and PlaySound) then return end
    local kits = SOUNDKIT or {}
    local sound = (tonumber(quality) or 0) >= 4 and (kits.UI_LEGENDARY_LOOT_TOAST or 63971) or (kits.UI_EPICLOOT_TOAST or 31578)
    pcall(PlaySound, sound, "Master")
end

-----------------------------
-- The window
-----------------------------
local function Model()
    local s = Current(false) or Session.New(time())
    local elapsed = Session.Elapsed(s, time(), IDLE)
    local rows, total = Session.Rows(s, "count")
    local openable = ns.OpenableInBags()
    for _, row in ipairs(rows) do row.openable = openable[row.id] end
    local perHour = ns.PerHour(s.catches, elapsed)
    local valuePerHour = total and ns.PerHour(total, elapsed)
    local valueTip
    if not total then
        valueTip = L["No prices yet: open the Auction House and press Scan AH."]
    elseif valuePerHour then
        valueTip = L["%s per hour"]:format(ns.Money(valuePerHour))
    end
    local footer
    local casts = s.casts or 0
    if casts > 0 then
        local landed = math.floor(math.min(1, (s.catches or 0) / casts) * 100 + 0.5)
        footer = L[casts == 1 and "%d cast · %d%% landed" or "%d casts · %d%% landed"]:format(casts, landed)
    end
    local skill = Skill(s)
    if skill then
        skill.shine = Celebrating()
        skill.tip = function() ns.FishingZoneTip(skill.cur + (skill.bonus or 0)) end
    end
    return {
        timer = elapsed,
        stats = {
            { label = L["Catches"], value = tostring(s.catches or 0) },
            { label = L["Per hour"], value = perHour and tostring(math.floor(perHour + 0.5)) or "--" },
            { label = L["Value"], value = ns.Money(total), tip = valueTip },
        },
        skills = skill and { skill } or nil,
        buffs = ns.FishingBuffs(),
        lure = ns.LureRow and ns.LureRow(),
        latest = Session.Card(s, L["Latest catch"], CATCH_BY_QUALITY),
        items = rows,
        footer = footer,
        empty = L["Your catches will show up here once you cast."],
    }
end

local function Refresh()
    if window and window:IsShown() then window:Set(Model()) end
end
ns.FishingLogRefresh = Refresh

local function NewSession()
    ToHistory(Current(false))
    Begin()
    Refresh()
end

local function Describe(entry)
    local catches = entry.catches or 0
    local line = L[catches == 1 and "%d catch" or "%d catches"]:format(catches)
    if (entry.gain or 0) > 0 then line = line .. L[" · Fishing +%d"]:format(entry.gain) end
    return line
end

local function Window()
    if window then return window end
    window = ns.NewLogWindow({
        name = "FishNChillLog", title = ns.TITLE, icon = "Interface\\Icons\\Trade_Fishing",
        posKey = "fishingLogPos",
        gearTip = L["Fishing settings"],
        buttons = {
            { text = L["Scan AH"], width = 60, scan = L["Looks up what your catch sells for at the Auction House, which must be open."] },
            { text = L["History"], width = 56, history = true },
            { text = L["New session"], width = 80, onClick = NewSession },
        },
        history = {
            title = L["Fishing History"],
            get = function() return ns.CharDB().fishingHistory end,
            describe = Describe,
        },
        onShow = function() ticker = ticker or ns.Every(1, Refresh) end,
        onHide = function()
            if ticker then ticker:Cancel(); ticker = nil end
        end,
        onClose = function()
            Session.Closed(Current(false), L["The Fishing Log stays closed until your next session. /fnc log brings it back."])
            if ns.FishingRearm then ns.FishingRearm() end
        end,
        onLayout = function()
            if ns.LureSync then ns.LureSync() end
            if ns.OpenSync then ns.OpenSync() end
        end,
    })
    if ns.AttachLure then ns.AttachLure(window) end
    if ns.AttachOpen then ns.AttachOpen(window) end
    return window
end

-- Opens the window, unless the player closed it this session and `force` isn't set.
local function Open(force)
    local s = Current(false)
    if s then
        if s.hidden and not force then return end
        s.hidden = nil
    end
    local w = Window()
    w:Set(Model())
    w:Show()
end

function ns.FishingLogShow() Open(true) end

function ns.FishingLogToggle()
    if not (window and window:IsShown()) then Open(true) return end
    local s = Current(false)
    if s then s.hidden = true end
    window:Hide()
    if ns.FishingRearm then ns.FishingRearm() end
end

-- The fishing key just put a lure on (Key.lua): fishing is about to start, so the log opens as for
-- a cast, without counting one.
function ns.FishingLogLure()
    if not on then return end
    Current(true)
    Open(false)
    Refresh()
end

-- What Scan AH should price: the items of this session.
function ns.FishingLogItemIDs()
    local s = Current(false)
    local ids = {}
    for _, id in ipairs(s and type(s.order) == "table" and s.order or {}) do ids[#ids + 1] = id end
    return ids
end

-----------------------------
-- Casts and catches
-----------------------------
local function Cast()
    local s = Current(true)
    Session.Touch(s, time(), IDLE)
    s.casts = (s.casts or 0) + 1
    Skill(s)
    Open(false)
    Refresh()
end

local function Catch()
    local s = Current(true)
    local now = time()
    Session.Touch(s, now, IDLE)
    s.catches = (s.catches or 0) + 1
    local found, best = ns.ReadLootWindow()
    for _, f in ipairs(found) do Session.Add(s, f.item, f.count) end
    -- something to open takes the card from any catch below rare: it's the find of this cast
    local great = Celebrating() and best ~= nil and best.item.quality >= 3
    if best and not great and Celebrating() then
        for _, f in ipairs(found) do
            if ns.IsOpenable(f.item.id) then
                best, great = f, true
                break
            end
        end
    end
    if best then s.latest = Session.Latest(found, best, now) end
    Skill(s)
    Open(false)
    Refresh()
    if best and window then window:Celebrate(best.item.quality, great) end
    if great then Fanfare(best.item.quality) end
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if ns.IsFishingChannel(select(3, ...)) then Cast() end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        if lootRead then return end
        local ok, fishing = pcall(IsFishingLoot)
        if ok and fishing then
            lootRead = true
            Catch()
        elseif ns.NoteOpened(Current(false), event == "LOOT_OPENED" and select(2, ...) == true) then
            lootRead = true
            Refresh()
        end
    elseif event == "LOOT_SLOT_CLEARED" then
        ns.OpenedSlotCleared()
    elseif event == "LOOT_CLOSED" then
        lootRead = false
        ns.OpenedClosed()
    elseif event == "SKILL_LINES_CHANGED" then
        Refresh()
    end
end)

function ns.SetFishingLog(enable)
    on = enable and true or false
    if on then
        events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
        for _, e in ipairs({ "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "LOOT_SLOT_CLEARED", "SKILL_LINES_CHANGED" }) do events:RegisterEvent(e) end
    else
        events:UnregisterAllEvents()
        lootRead = false
        if window then window:Hide() end
    end
end
