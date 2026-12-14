-- A minimal stand-in for the WoW API, enough to load Fish 'n' Chill outside the game (run.lua).
-- Unknown methods on frames are no-ops; the globals the scenarios drive (EQUIP, SOFT, CURSOR,
-- ENCHANT, NOW, InCombat, CVARS) are plain variables.
local NUM = { GetFrameLevel = 5, GetStringWidth = 40, GetWidth = 300, GetHeight = 20, GetTop = 500, GetBottom = 100,
  GetValue = 3, NumLines = 0, GetEffectiveScale = 1, GetNumLines = 0, GetLeft = 10, GetRight = 300 }
local frames, events = {}, {}
_G.LOG = {}
local function log(...) LOG[#LOG+1] = table.concat({...}, " ") end
_G.log = log
local Obj
local function new(kind, name)
  local o = { __kind = kind, __attr = {}, __scripts = {}, __events = {}, __shown = true }
  setmetatable(o, Obj)
  if name then _G[name] = o end
  return o
end
local NILS = { NineSlice=1, PortraitContainer=1, TitleContainer=1, CloseButton=1, portrait=1, SetPortraitToAsset=1, SetPortraitTextureSizeAndOffset=1, SetTitleOffsets=1, EnableGamePadButton=1 }
Obj = { __index = function(t, k)
  if NILS[k] then return nil end
  if NUM[k] then return function() return NUM[k] end end
  if k == "SetAttribute" then return function(self, a, v) self.__attr[a] = v; if a:match("^_") then return end; log("attr", tostring(a), tostring(v)) end end
  if k == "GetAttribute" then return function(self, a) return self.__attr[a] end end
  if k == "SetScript" then return function(self, s, f) self.__scripts[s] = f end end
  if k == "HookScript" then return function(self, s, f) self.__scripts[s] = f end end
  if k == "GetScript" then return function(self, s) return self.__scripts[s] end end
  if k == "RegisterEvent" then return function(self, e) self.__events[e] = true; events[e] = events[e] or {}; events[e][self] = true end end
  if k == "RegisterUnitEvent" then return function(self, e) self.__events[e] = true; events[e] = events[e] or {}; events[e][self] = true end end
  if k == "UnregisterEvent" then return function(self, e) self.__events[e] = nil; if events[e] then events[e][self] = nil end end end
  if k == "UnregisterAllEvents" then return function(self) for e in pairs(self.__events) do events[e][self] = nil end; self.__events = {} end end
  if type(k) == "string" and k:match("^%l") then return nil end   -- a field of ours, not a method
  if k == "SetShown" then return function(self, v) if v then self:Show() else self:Hide() end end end
  if k == "IsShown" then return function(self) return self.__shown end end
  if k == "Show" then return function(self) self.__shown = true; if self.__scripts.OnShow then self.__scripts.OnShow(self) end end end
  if k == "Hide" then return function(self) self.__shown = false; if self.__scripts.OnHide then self.__scripts.OnHide(self) end end end
  if k == "GetChecked" then return function(self) return self.__checked end end
  if k == "SetChecked" then return function(self, v) self.__checked = v end end
  if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
  if k == "GetFontString" or k:match("^Create") then return function() return new(k) end end
  if k == "SetText" and TRACE_TEXT then return function(self, v) if v and v ~= "" then log("TEXT", tostring(v)) end end end
  if k == "SetPoint" and TRACE_TEXT then return function(self, ...) local a = {...}; for i=1,#a do if type(a[i])=="table" then a[i]="obj" end; a[i]=tostring(a[i]) end; log("PT", table.concat(a, ",")) end end
  if k == "SetHeight" and TRACE_TEXT then return function(self, h) log("H", tostring(h)) end end
  if k == "IsOwned" then return function() return false end end
  return function() return nil end
end }
_G.CreateFrame = function(kind, name, parent, template) local f = new(kind, name); f.__template = template; frames[#frames+1] = f
  if template == "UIPanelScrollFrameTemplate" then end
  return f end
_G.Fire = function(e, ...) for f in pairs(events[e] or {}) do local h = f.__scripts.OnEvent; if h then h(f, e, ...) end end end
_G.UIParent, _G.WorldFrame, _G.GameTooltip, _G.UIErrorsFrame = new("UIParent"), new("WF"), new("GT"), new("UIE")
UIErrorsFrame.AddMessage = function(_, m) log("ERRFRAME", m) end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) log("CHAT", m) end }
_G.GetBuildInfo = function() return "1.60", "1", "", 16001 end
_G.GetLocale = function() return LOCALE or "frFR" end
local cvars = { Sound_SFXVolume = "0.5", Sound_MasterVolume = "0.6", Sound_MusicVolume = "0.4", Sound_AmbienceVolume = "0.3",
  Sound_DialogVolume = "0.8", Sound_EnableSFX = "1", Sound_EnablePetSounds = "1", Sound_EnableSoundWhenGameIsInBG = "0",
  SoftTargetInteract = "1", SoftTargetInteractRange = "10", SoftTargetInteractArc = "0", SoftTargetIconGameObject = "0", SoftTargetIconInteract = "0",
  GamePadEmulateShift = "none", GamePadEmulateCtrl = "none", GamePadEmulateAlt = "none" }
_G.CVARS = cvars
_G.GetCVar = function(k) return cvars[k] end
_G.SetCVar = function(k, v) cvars[k] = tostring(v) end
_G.issecretvalue = nil
_G.InCombat = false
_G.InCombatLockdown = function() return InCombat end
_G.C_Timer = { After = function(t, f) TIMERS[#TIMERS+1] = f end, NewTimer = function(t, f) local h = { f = f, Cancel = function(s) s.dead = true end }; TIMERS[#TIMERS+1] = h; return h end,
  NewTicker = function(t, f) return { Cancel = function() end } end }
_G.FRAMES_WITH_UPDATE = function() local out = {} for _, f in ipairs(frames) do if f.__scripts.OnUpdate and f.__shown then out[#out+1] = f end end return out end
_G.TIMERS = {}
_G.RunTimers = function() local ts = TIMERS; TIMERS = {}; for _, t in ipairs(ts) do if type(t) == "function" then t() elseif not t.dead then t.f() end end end
_G.C_Spell = { GetSpellName = function(id) if id == 7620 or id == 7731 then return "Pêche" end end }
_G.EQUIP = { [16] = 6256 }
_G.GetInventoryItemID = function(_, s) return EQUIP[s] end
_G.GetInventoryItemLink = function(_, s) return EQUIP[s] and ("|Hitem:" .. EQUIP[s] .. "|h") end
_G.GetInventoryItemTexture = function(_, s) return EQUIP[s] and "tex" .. s end
_G.C_Item = { GetItemCount = function() return 0 end, GetItemInfo = function() end,
  GetItemInfoInstant = function(id) if id == 6256 then return id, nil, nil, nil, nil, 2, 20 end return id, nil, nil, nil, nil, 2, 7 end,
  EquipItemByName = function(l, s) log("EQUIP", l, s) end }
_G.Enum = {}
_G.GetWeaponEnchantInfo = function() return ENCHANT end
_G.SetOverrideBinding = function(o, p, k, a) log("BIND", k, a) end
_G.SetOverrideBindingClick = function(o, p, k, b) log("BINDCLICK", k, b) end
_G.ClearOverrideBindings = function() log("CLEAR") end
_G.RegisterStateDriver = function(o, s, v) log("DRIVER", v) end
_G.SecureCmdOptionParse = function() return "1" end
_G.IsMouselooking = function() return false end
_G.GetBindingText = function(k) return k end
_G.GetBindingAction = function(k) return "" end
_G.UnitGUID = function() return SOFT end
_G.UnitName = function() return "Flotteur" end
_G.C_TooltipInfo = { GetWorldCursor = function() return CURSOR end, GetItemByID = function() return { lines = {} } end }
_G.GetTime = function() return NOW or 0 end
_G.time = os.time; _G.date = os.date
_G.strsplit = function(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)%" .. sep) do t[#t+1] = p end return unpack(t) end
_G.hooksecurefunc = function() end
_G.C_AuctionHouse = {}
_G.Settings = { RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end, RegisterAddOnCategory = function() end, OpenToCategory = function() log("OPENOPTIONS") end }
_G.SlashCmdList = {}
_G.GetNumLootItems = function() return 0 end
_G.IsFishingLoot = function() return true end
_G.GetProfessions = function() return nil, nil, nil, 1 end
_G.GetProfessionInfo = function() return "Pêche", nil, 120, 300, nil, nil, 356, 0 end
_G.IsAltKeyDown = function() return false end; _G.IsControlKeyDown = IsAltKeyDown; _G.IsShiftKeyDown = function() return SHIFT end
_G.PlaySound = function() end; _G.SOUNDKIT = {}
_G.GameTooltip_Hide = function() end
_G.GameFontNormalSmall, _G.GameFontHighlightSmall, _G.GameFontDisableSmall = {}, {}, {}
_G.NineSliceUtil = { ApplyLayoutByName = function() end }
_G.ADDONS = "AddOns"
_G.BreakUpLargeNumbers = tostring
_G.debugprofilestop = function() return 0 end
_G.ITEM_OPENABLE, _G.LOCKED = "<Clic droit pour ouvrir>", "Verrouillé"
_G.C_Container = { GetContainerNumSlots = function() return 0 end }
_G.GetContainerNumSlots = function() return 0 end
