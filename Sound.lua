-- Fish 'n' Chill: what a cast changes in the game's settings, and putting it back.
--
-- For as long as one cast lasts (Cast.lua starts it with the channel, Key.lua with a press of the
-- cast button), a few CVars are moved:
--   * soft-target interaction on for keyboards, its reach at least REACH yards and its arc wide,
--     so the Interact Key can reach a bobber that lands 10 to 20 yards out;
--   * with Icon Over the Bobber, the soft-target icons on, so the player sees when it can;
--   * with Mute Other Sounds, music, ambience and dialog volumes at 0 (the volumes rather than the
--     music switch, which would restart the track at every cast) and pet sounds off;
--   * with Louder Splash, effects on and at `fishingLoudBoost` times the player's level (see
--     Amplify), so the splash, a sound effect, carries;
--   * with Sound in Background, sound kept on while the game isn't the active window.
--
-- Every change is written down first in FishNChillDB.fishingRestore as { [cvar] = { o = old,
-- s = set } }. At the end of the cast, at logout, or at the next login if the game died mid-cast,
-- each one goes back to its old value, but only if it still holds ours: anything the player moved
-- in the meantime is theirs and stays. A CVar this client doesn't have is skipped.

local _, ns = ...

local Sound = {}
ns.Sound = Sound

local REACH = 30               -- yards
local INTERACT_ALL = 3         -- SoftTargetInteract: keyboard and controller
local ARC_WIDE = 2             -- SoftTargetInteractArc: the whole front
local NO_CAST_WAIT = 3         -- seconds a press has to turn into a cast before its changes go back

local EFFECTS, MASTER = "Sound_SFXVolume", "Sound_MasterVolume"
-- Everything the master volume scales apart from effects. Encounter cues ("Gameplay Sound
-- Effects") are their own channel.
local UNDER_MASTER = { "Sound_MusicVolume", "Sound_AmbienceVolume", "Sound_DialogVolume",
    "Sound_GameplaySFX", "Sound_PingVolume", "Sound_EncounterWarningsVolume" }
local MUTED = { "Sound_MusicVolume", "Sound_AmbienceVolume", "Sound_DialogVolume" }
local PET_SOUNDS = "Sound_EnablePetSounds"
local BACKGROUND = "Sound_EnableSoundWhenGameIsInBG"
local ICONS = { "SoftTargetIconGameObject", "SoftTargetIconInteract" }

-- The CVars each group of options may touch. The sound options share volumes, so turning any of
-- them mid-cast resets all sound CVars and applies the options again.
local SOUND_SET, ICON_SET = {}, {}
for _, list in ipairs({ { EFFECTS, MASTER, "Sound_EnableSFX", PET_SOUNDS, BACKGROUND }, UNDER_MASTER, MUTED }) do
    for _, cvar in ipairs(list) do SOUND_SET[cvar] = true end
end
for _, cvar in ipairs(ICONS) do ICON_SET[cvar] = true end

local active = false           -- the CVars are ours right now
local multiple                 -- the Louder Splash multiple applied this cast (nil: not yet)
local stopTimer                -- a press that hasn't cast yet
local frame = CreateFrame("Frame")

-----------------------------
-- Values
-----------------------------
local function Num(v) return tonumber(v) end
local function Close(a, b)
    a, b = Num(a), Num(b)
    return a ~= nil and b ~= nil and math.abs(a - b) < 0.001
end
local function FourPlaces(v) return math.floor(v * 10000 + 0.5) / 10000 end

local function Multiple()
    local B = ns.LOUD_BOOST
    local m = Num(ns.DB().fishingLoudBoost) or B.default
    return math.min(B.max, math.max(B.min, m))
end

-- Rules for a CVar's new value from its current one; nil leaves it alone.
local function Exactly(n) return function(cur) if Num(cur) ~= n then return n end end end
local function AtLeast(n) return function(cur) if (Num(cur) or 0) < n then return n end end end
local function Silenced(cur) if (Num(cur) or 0) > 0 then return 0 end end
local function Fixed(n) return function() return n end end

-- Returns set(cvar, rule) for one pass: a CVar already in `log` is left as it is (it's ours from
-- earlier this cast), and each change made is logged with the value it replaced.
local function Changer(log)
    return function(cvar, rule)
        if log[cvar] then return end
        local cur = GetCVar(cvar)
        if cur == nil then return end
        local new = rule(cur)
        if new == nil then return end
        new = tostring(new)
        if new == cur or Close(new, cur) then return end
        if pcall(SetCVar, cvar, new) then log[cvar] = { o = cur, s = new } end
    end
end

-- Louder Splash. The game has no per-sound volume, so all effects go up: to the player's own
-- level times the multiple. When that's past 100 %, master rises to make up the rest, up to 100 %,
-- and every volume under master drops by the same ratio, so music and the rest sound exactly as
-- before. Effects at 0 are the player's choice and are left at 0.
local function Amplify(set, log)
    local effects = Num(GetCVar(EFFECTS))
    if not effects or effects <= 0 then return end
    local wanted = effects * multiple
    local newEffects = math.min(1, FourPlaces(wanted))
    set(EFFECTS, Fixed(newEffects))

    local master = Num(GetCVar(MASTER))
    if wanted <= newEffects or not master or master <= 0 or master >= 1 then return end
    local newMaster = math.min(1, FourPlaces(master * wanted / newEffects))
    set(MASTER, Fixed(newMaster))
    if not log[MASTER] then return end
    local ratio = newMaster / master
    for _, cvar in ipairs(UNDER_MASTER) do
        set(cvar, function(cur)
            local v = Num(cur)
            if v and v > 0 then return FourPlaces(v / ratio) end
        end)
    end
end

-----------------------------
-- Start and stop
-----------------------------
local function WaitForCombatEnd() frame:RegisterEvent("PLAYER_REGEN_ENABLED") end

function Sound.IsActive() return active end
local function Pending() return active or ns.DB().fishingRestore ~= nil end

-- Applies the options to the CVars (again, after an option changed: only what isn't ours yet).
function Sound.Start()
    if stopTimer then stopTimer:Cancel(); stopTimer = nil end
    if InCombatLockdown() then WaitForCombatEnd() return end
    local db = ns.DB()
    local log = db.fishingRestore or {}
    local set = Changer(log)

    set("SoftTargetInteract", Exactly(INTERACT_ALL))
    set("SoftTargetInteractRange", AtLeast(REACH))
    set("SoftTargetInteractArc", AtLeast(ARC_WIDE))
    if ns.Setting("fishingIcon", true) then
        for _, cvar in ipairs(ICONS) do set(cvar, Exactly(1)) end
    end
    -- Mute goes before Louder Splash: a volume already at 0 is no longer its to scale.
    if ns.Setting("fishingMute", false) then
        for _, cvar in ipairs(MUTED) do set(cvar, Silenced) end
        set(PET_SOUNDS, Exactly(0))
    end
    if ns.Setting("fishingLoud", true) then
        set("Sound_EnableSFX", Exactly(1))
        if not multiple then
            multiple = Multiple()
            Amplify(set, log)
        end
    end
    if ns.Setting("fishingBackground", true) then set(BACKGROUND, Exactly(1)) end

    db.fishingRestore = next(log) and log or nil
    if not active then
        active = true
        frame:RegisterEvent("PLAYER_LOGOUT")
    end
end

-- Puts back the logged CVars (all of them, or those in `only`) that still hold our value.
local function Restore(only)
    local db = ns.DB()
    local log = db.fishingRestore
    if not log then return end
    for cvar, entry in pairs(log) do
        if not only or only[cvar] then
            local cur = GetCVar(cvar)
            if cur == entry.s or Close(cur, entry.s) then pcall(SetCVar, cvar, entry.o) end
            log[cvar] = nil
        end
    end
    db.fishingRestore = next(log) and log or nil
end

function Sound.Stop()
    if stopTimer then stopTimer:Cancel(); stopTimer = nil end
    if InCombatLockdown() then WaitForCombatEnd() return end
    Restore()
    if active then
        active, multiple = false, nil
        frame:UnregisterEvent("PLAYER_LOGOUT")
    end
end

-- A press of the cast button: if no channel follows within NO_CAST_WAIT, the changes go back, so a
-- cast that didn't happen never leaves the sound raised.
function Sound.StopUnlessCasting()
    if stopTimer then stopTimer:Cancel() end
    stopTimer = C_Timer.NewTimer(NO_CAST_WAIT, function()
        stopTimer = nil
        if not ns.Cast.IsChanneling() then Sound.Stop() end
    end)
end

-- Fishing switched on: changes left over from a crash go back. Switched off: everything goes back.
function Sound.Settle(fishingOn)
    if fishingOn then
        if not active and ns.DB().fishingRestore then Sound.Stop() end
    elseif active then
        Sound.Stop()
    end
end

frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGOUT" then
        Restore()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if ns.Cast.IsChanneling() then
            Sound.Start()
        elseif Pending() and not stopTimer then
            Sound.Stop()
        end
    end
end)

-----------------------------
-- Options changed mid-cast
-----------------------------
-- Turning an option on joins the cast at once; turning it off puts its CVars back. In combat, the
-- end of the cast sorts it out.
local function Changed(key, on, set)
    ns.DB()[key] = on and true or false
    if not active or InCombatLockdown() then return end
    Restore(set)
    if set == SOUND_SET then multiple = nil end
    Sound.Start()
end

function ns.SetFishingLoud(on) Changed("fishingLoud", on, SOUND_SET) end
function ns.SetFishingMute(on) Changed("fishingMute", on, SOUND_SET) end
function ns.SetFishingBackground(on) Changed("fishingBackground", on, SOUND_SET) end
function ns.SetFishingIcon(on) Changed("fishingIcon", on, ICON_SET) end

-- The slider has saved a new multiple: mid-cast, the volumes are reset and scaled again, unless
-- it landed back on the multiple in use.
function ns.FishingLoudBoostChanged()
    if not active or not ns.Setting("fishingLoud", true) or multiple == Multiple() then return end
    if InCombatLockdown() then return end
    Restore(SOUND_SET)
    multiple = nil
    Sound.Start()
end
