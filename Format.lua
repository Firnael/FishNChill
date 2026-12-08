-- Fish 'n' Chill: numbers and times as the log writes them, and item quality colours.

local _, ns = ...
local L = ns.L

-- Money with the game's coin icons after each amount ("4[g] 12[s]"). The icons are inline text,
-- so they follow the font size. Past 100 gold only gold shows; then gold and silver; silver; copper.
local function CoinIcon(name) return "|TInterface\\MoneyFrame\\UI-" .. name .. "Icon:0:0:2:0|t" end
local GOLD, SILVER, COPPER = CoinIcon("Gold"), CoinIcon("Silver"), CoinIcon("Copper")

function ns.Money(copper)
    if not copper then return "--" end
    copper = math.floor(copper + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    if gold > 0 then
        local text = (BreakUpLargeNumbers and BreakUpLargeNumbers(gold) or tostring(gold)) .. GOLD
        if gold < 100 and silver > 0 then text = text .. " " .. silver .. SILVER end
        return text
    end
    if silver > 0 then return silver .. SILVER end
    return (copper % 100) .. COPPER
end

-- "4:07", or "1:04:07" past an hour.
function ns.Clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

-- How long ago, coarsely: "just now", "12 min ago", "2 h ago".
function ns.Ago(when, now)
    local d = math.max(0, (now or time()) - (when or 0))
    if d < 60 then return L["just now"] end
    if d < 3600 then return L["%d min ago"]:format(math.floor(d / 60)) end
    return L["%d h ago"]:format(math.floor(d / 3600))
end

-- How long a session lasted: "under a minute", "7 min", "1 h 12 min".
function ns.Duration(seconds)
    local minutes = math.floor((tonumber(seconds) or 0) / 60)
    if minutes < 1 then return L["under a minute"] end
    if minutes < 60 then return minutes .. " min" end
    return ("%d h %d min"):format(math.floor(minutes / 60), minutes % 60)
end

-- When a session started, in the style of the player's language (ns.DATE_STYLE): "Oct 21, 2:17 AM",
-- "21 oct. à 14:17". The English short month from date("%b") is the key to its translation.
function ns.SessionDate(t)
    t = t or 0
    local d = date("*t", t)
    local style = ns.DATE_STYLE or {}
    local month = L[date("%b", t)]
    local day = style.dayFirst and (d.day .. " " .. month) or (month .. " " .. d.day)
    local clock
    if style.clock24 then
        clock = ("%d:%02d"):format(d.hour, d.min)
    else
        clock = ("%d:%02d %s"):format((d.hour + 11) % 12 + 1, d.min, d.hour < 12 and "AM" or "PM")
    end
    return L["%s, %s"]:format(day, clock)
end

-- A rate per hour, once there's at least a minute to judge by.
function ns.PerHour(amount, seconds)
    if not amount or not seconds or seconds < 60 then return nil end
    return amount * 3600 / seconds
end

-- The game's colour for an item quality, or a copy of its usual values where the table is missing.
local QUALITY_RGB = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 }, [6] = { 0.9, 0.8, 0.5 }, [7] = { 0, 0.8, 1 },
}
function ns.QualityColor(quality)
    quality = tonumber(quality) or 1
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c and c.r then return c.r, c.g, c.b end
    c = QUALITY_RGB[quality] or QUALITY_RGB[1]
    return c[1], c[2], c[3]
end
