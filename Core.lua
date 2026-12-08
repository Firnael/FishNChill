-- Fish 'n' Chill: the shared ground every other file stands on. The addon's names, its two
-- saved tables, and its way of talking in the chat frame. Widgets.lua holds the interface pieces.
-- WoW: Forever only (its .toc lists no other client).

local _, ns = ...

ns.TITLE = "Fish 'n' Chill"                 -- what the player reads; files and data say FishNChill
ns.GOLD = { r = 1, g = 0.82, b = 0 }        -- NORMAL_FONT_COLOR, the game's label gold
ns.TAG = "|cffffd100" .. ns.TITLE .. "|r"   -- the same gold, for chat lines

-- Louder Splash's multiple of the player's own effects volume: the slider's range and its
-- starting point (Options.lua), and the bounds the sound code clamps to (Sound.lua).
ns.LOUD_BOOST = { min = 1.5, max = 5, step = 0.5, default = 3 }

-- The saved tables, created on first touch. A value that isn't a table (a hand-edited file, a
-- failed load) is replaced rather than trusted.
local function Saved(name)
    local t = _G[name]
    if type(t) ~= "table" then
        t = {}
        _G[name] = t
    end
    return t
end
function ns.DB() return Saved("FishNChillDB") end            -- account
function ns.CharDB() return Saved("FishNChillCharDB") end    -- this character

-- A saved on/off setting: false only once the player turned it off, `default` until they touch it.
function ns.Setting(key, default)
    local v = ns.DB()[key]
    if v == nil then return default end
    return v ~= false
end

-- Restricted content hands addons "secret" values that error when compared or tested; anything
-- that came from the game in such a place is checked with this first.
function ns.IsSecretV(value)
    if not issecretvalue then return false end
    return issecretvalue(value) and true or false
end

-- Chat lines go straight to the chat frame: the global print() runs through a handler that
-- taints it.
function ns.Print(...)
    local chat = DEFAULT_CHAT_FRAME or ChatFrame1
    if not (chat and chat.AddMessage) then return end
    local words = {}
    for i = 1, select("#", ...) do words[i] = tostring((select(i, ...))) end
    chat:AddMessage(table.concat(words, " "))
end

-- Developer chatter, silent unless FishNChillDB.debug is true (/run FishNChillDB.debug = true).
function ns.DevPrint(...)
    local db = FishNChillDB
    if type(db) == "table" and db.debug == true then ns.Print(...) end
end
