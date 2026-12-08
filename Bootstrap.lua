-- Fish 'n' Chill: start-up, loaded last. Once the player is in the world, it switches the fishing
-- key on (always, while the addon is installed), the Fishing Log unless it was turned off, builds
-- the options page, registers the chat commands and says in the chat how to fish.
--   /fnc, /fishnchill   the options
--   /fishlog            the Fishing Log, open or closed

local _, ns = ...
local L = ns.L

-- One line in the chat at login: which key fishes, or where to pick one.
local function Greet()
    local key = ns.KeyText(ns.DB().fishingKey)
    if key then
        ns.Print(L["%s: equip a fishing pole, then press %s to fish."]:format(ns.TAG, key))
    else
        ns.Print(L["%s: no fishing key yet. Pick one in Options > %s > Fish 'n' Chill, or type /fnc."]:format(ns.TAG, ADDONS or "AddOns"))
    end
end

local function Start()
    local db = ns.DB()
    ns.SetFishing(true)
    if db.fishingLog == nil then db.fishingLog = true end
    ns.SetFishingLog(db.fishingLog ~= false)
    ns.BuildOptions()

    SLASH_FISHNCHILL1, SLASH_FISHNCHILL2 = "/fnc", "/fishnchill"
    SlashCmdList.FISHNCHILL = function() ns.OpenOptions() end
    SLASH_FISHNCHILLLOG1 = "/fishlog"
    SlashCmdList.FISHNCHILLLOG = function() ns.FishingLogToggle() end

    Greet()
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Start()
end)
