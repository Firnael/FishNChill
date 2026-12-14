-- Fish 'n' Chill: the page under Options > AddOns. From top to bottom: what the addon does, the
-- fishing key picker, the fishing switches with Louder Splash's slider, then the Fishing Log's
-- switches and a button that opens it. Built once at login (Bootstrap.lua calls ns.BuildOptions).
--
-- The page only reads and writes FishNChillDB and calls the owners of each feature to apply a
-- change (ns.SetFishing*, ns.SetFishingLog, ns.FishingLogRefresh, ns.FishingLogShow); it holds no
-- fishing logic itself.

local _, ns = ...
local L = ns.L

local RIGHT_MARGIN = 16
local CHECK = 26                  -- check box size; its label starts CHECK + 2 to the right
local LABEL_X = CHECK + 2

local category                    -- the Settings category, once registered

-----------------------------
-- Keys
-----------------------------
-- A binding string as the player would write it ("Shift-F" for "SHIFT-F" in English).
function ns.KeyText(key)
    if type(key) ~= "string" or key == "" then return nil end
    local ok, text = pcall(GetBindingText, key)
    if ok and type(text) == "string" and text ~= "" then return text end
    return key
end

-- Pressed alone these are only modifiers: the picker keeps waiting for the real key.
local LONE_MODIFIERS = {}
for _, k in ipairs({ "LSHIFT", "RSHIFT", "LCTRL", "RCTRL", "LALT", "RALT", "LMETA", "RMETA", "UNKNOWN" }) do
    LONE_MODIFIERS[k] = true
end
-- The mouse buttons a fishing key may be. Left and right click stay the mouse's and cancel.
local MOUSE_BINDINGS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function HeldPrefix()
    local held = {}
    if IsAltKeyDown() then held[#held + 1] = "ALT-" end
    if IsControlKeyDown() then held[#held + 1] = "CTRL-" end
    if IsShiftKeyDown() then held[#held + 1] = "SHIFT-" end
    if IsMetaKeyDown and IsMetaKeyDown() then held[#held + 1] = "META-" end
    return table.concat(held)
end

-- "ALT-CTRL-F" for F pressed with Alt and Ctrl held; nil for a bare modifier.
local function Chord(key)
    if type(key) ~= "string" or key == "" or LONE_MODIFIERS[key] then return nil end
    return HeldPrefix() .. key
end

-- The game's controller mode lets a pad button act as Shift, Ctrl or Alt; such a button is a
-- modifier like LSHIFT, not a key of its own.
local function IsPadModifier(button)
    for _, cvar in ipairs({ "GamePadEmulateShift", "GamePadEmulateCtrl", "GamePadEmulateAlt" }) do
        local ok, held = pcall(GetCVar, cvar)
        if ok and held == button then return true end
    end
    return false
end

-- What the player's own bindings do with `key`: nil when nothing, the action's display name when
-- the game has one, "" when bound to something we can't name.
local function ExistingAction(key)
    local ok, action = pcall(GetBindingAction, key)
    if not ok or type(action) ~= "string" or action == "" then return nil end
    local display = _G["BINDING_NAME_" .. action]
    if type(display) == "string" and display ~= "" then return display end
    local kind, what = action:match("^(%u+) (.+)$")
    if kind == "SPELL" or kind == "ITEM" or kind == "MACRO" then return what end
    return ""
end

-- The warning under the picker when the key is already in use. Whole sentences per case, so each
-- translates as one.
local function ClashNote(key)
    local action = key and ExistingAction(key)
    if not action then return "" end
    if action == "" then return L["This key already does something else. Fish 'n' Chill takes it over while you hold a fishing pole."] end
    return L["This key is already bound to %s. Fish 'n' Chill takes it over while you hold a fishing pole."]:format(action)
end

-----------------------------
-- Building blocks
-----------------------------
-- A wrapped line of small white text, from `anchor`'s bottom-left to the page's right margin.
local function Blurb(page, anchor, x, y, text, font)
    local fs = page:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, y)
    fs:SetPoint("RIGHT", page, "RIGHT", -RIGHT_MARGIN, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

-- An invisible point at `anchor`'s bottom, `x` across: the next row hangs from it.
local function Below(page, anchor, x)
    local p = CreateFrame("Frame", nil, page)
    p:SetSize(1, 1)
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, 0)
    return p
end

-- A labelled check box with its description, under `anchor`. The label is part of the click
-- area; the game's tick sounds play. `checked` is its state now, `onClick(checked)` applies a
-- change. Returns the point under the description, back at the box's left edge.
local function Switch(page, anchor, gap, label, text, checked, onClick)
    local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    box:SetSize(CHECK, CHECK)
    box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, gap)
    box:SetChecked(checked)
    local name = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("LEFT", box, "RIGHT", 2, 1)
    name:SetText(label)
    box:SetHitRectInsets(0, -(name:GetStringWidth() + 4), 0, 0)
    box:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    box:SetScript("PostClick", function(self)
        if not (PlaySound and SOUNDKIT) then return end
        PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    end)
    local about = Blurb(page, name, 0, -2, text)
    return Below(page, about, -LABEL_X)
end

-- Louder Splash's multiple: a label, a description, and "- slider +" for fine steps.
local function BoostRow(page, anchor)
    local B = ns.LOUD_BOOST
    local db = ns.DB()
    if db.fishingLoudBoost == nil then db.fishingLoudBoost = B.default end
    local function Times(v) return (v % 1 == 0 and "%dx" or "%.1fx"):format(v) end

    local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    title:SetText(L["How Much Louder"])
    local about = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    about:SetWidth(350)
    about:SetJustifyH("LEFT")
    about:SetText(L["A multiple of your own effects volume, capped at the loudest the game allows."])

    -- OptionsSliderTemplate finds its Low, High and Text labels by the slider's global name.
    local sliderName = "FishNChillBoostSlider"
    local down = ns.CreateThemedButton(page, "-", 24, 24)
    down:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 6, -18)
    local slider = CreateFrame("Slider", sliderName, page, "OptionsSliderTemplate")
    slider:SetPoint("LEFT", down, "RIGHT", 6, 0)
    slider:SetWidth(200)
    slider:SetMinMaxValues(B.min, B.max)
    slider:SetValueStep(B.step)
    slider:SetObeyStepOnDrag(true)
    local up = ns.CreateThemedButton(page, "+", 24, 24)
    up:SetPoint("LEFT", slider, "RIGHT", 6, 0)

    local low, high, current = _G[sliderName .. "Low"], _G[sliderName .. "High"], _G[sliderName .. "Text"]
    if low then low:SetText(Times(B.min)) end
    if high then high:SetText(Times(B.max)) end
    slider:SetValue(db.fishingLoudBoost)
    if current then current:SetText(Times(db.fishingLoudBoost)) end
    slider:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value / B.step + 0.5) * B.step
        ns.DB().fishingLoudBoost = value
        if current then current:SetText(Times(value)) end
        if ns.FishingLoudBoostChanged then ns.FishingLoudBoostChanged() end
    end)
    down:SetScript("OnClick", function()
        local v = slider:GetValue() - B.step
        if v >= B.min then slider:SetValue(v) end
    end)
    up:SetScript("OnClick", function()
        local v = slider:GetValue() + B.step
        if v <= B.max then slider:SetValue(v) end
    end)
    return Below(page, down, -6), 20   -- the slider row ends 10 lower than a switch does
end

-----------------------------
-- The key picker
-----------------------------
-- While the picker waits, the next key goes to an invisible frame shown only then. A frame with
-- a key script, once shown, swallows every key; kept on the button itself it ate Escape whenever
-- the panel was open. Hidden, it takes nothing, and since it never lets keys through to the game
-- nothing here is restricted in combat.
local catcher, onCaught
local function Catcher()
    if catcher then return catcher end
    catcher = CreateFrame("Frame", nil, UIParent)
    catcher:SetFrameStrata("TOOLTIP")
    catcher:SetPoint("TOPLEFT")
    catcher:SetSize(1, 1)
    catcher:Hide()
    catcher:SetScript("OnKeyDown", function(_, key) if onCaught then onCaught(key, false) end end)
    catcher:SetScript("OnGamePadButtonDown", function(_, button) if onCaught then onCaught(button, true) end end)
    if not InCombatLockdown() then
        pcall(catcher.EnableKeyboard, catcher, true)
        if catcher.EnableGamePadButton then pcall(catcher.EnableGamePadButton, catcher, true) end
    end
    return catcher
end

local redrawKey   -- the picker's redraw, for ns.RefreshKeyRow

local function KeyRow(page, anchor)
    local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)
    title:SetText(L["Fishing Key"])
    local about = Blurb(page, title, 0, -2,
        L["Click here, then press the key you want: keyboard, mouse (middle or side buttons) or controller. Escape to cancel."])

    local pick = ns.CreateThemedButton(page, L["Not set"], 160, 24)
    pick:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -8)
    pick:RegisterForClicks("AnyUp")
    local clear = ns.CreateThemedButton(page, L["Clear"], 70, 24)
    clear:SetPoint("LEFT", pick, "RIGHT", 8, 0)
    local warning = Blurb(page, pick, 0, -6, "", "GameFontNormalSmall")

    local waiting = false
    local function Redraw()
        local key = ns.DB().fishingKey
        pick:SetText(waiting and L["Waiting for a key..."] or ns.KeyText(key) or L["Not set"])
        clear:SetShown(key ~= nil and not waiting)
        warning:SetText(waiting and "" or ClashNote(key))
    end
    redrawKey = Redraw

    local function StopWaiting()
        if not waiting then return end
        waiting = false
        onCaught = nil
        if catcher then catcher:Hide() end
        Redraw()
    end
    local function Choose(chord)
        StopWaiting()
        if chord and ns.SetFishingKey then ns.SetFishingKey(chord) end
    end

    pick:SetScript("OnClick", function(_, button)
        if waiting then
            local mouse = MOUSE_BINDINGS[button]
            if mouse then Choose(Chord(mouse)) else StopWaiting() end
            return
        end
        if button ~= "LeftButton" then return end
        waiting = true
        onCaught = function(key, pad)
            if not pad and key == "ESCAPE" then StopWaiting() return end
            if pad and IsPadModifier(key) then return end
            local chord = Chord(key)
            if chord then Choose(chord) end
        end
        Catcher():Show()
        Redraw()
    end)
    pick:SetScript("OnHide", StopWaiting)
    clear:SetScript("OnClick", function() if ns.SetFishingKey then ns.SetFishingKey(nil) end end)

    Redraw()
    return Below(page, warning, 0)
end

-- The fishing key changed somewhere else (Key.lua calls this after saving it).
function ns.RefreshKeyRow()
    if redrawKey then pcall(redrawKey) end
end

-----------------------------
-- The page
-----------------------------
local DESCRIPTION = L["With a fishing pole in hand, one key does it all: press it to cast, press it again when a fish bites, and with Auto Loot off, once more to loot. If the bobber lands out of reach, aim at it, then press."]

local function Caller(name) return function(on) if ns[name] then ns[name](on) end end end

-- A Fishing Log switch: the default is written down the first time, then a change is saved
-- before `after` runs.
local function LogSwitch(page, at, key, label, text, after)
    local db = ns.DB()
    if db[key] == nil then db[key] = true end
    return Switch(page, at, -12, label, text, db[key] ~= false, function(on)
        ns.DB()[key] = on
        if after then after(on) end
    end)
end

local function Rows(page, top)
    local at = KeyRow(page, top)

    at = Switch(page, at, -10, L["Louder Splash"],
        L["Your sound effects get louder while you fish, so the splash stands out. Everything else keeps its volume."],
        ns.Setting("fishingLoud", true), Caller("SetFishingLoud"))
    local gap
    at, gap = BoostRow(page, at)
    at = Switch(page, at, -gap, L["Mute Other Sounds"],
        L["While you fish, music, ambience, dialog and pet sounds go quiet."],
        ns.Setting("fishingMute", false), Caller("SetFishingMute"))
    at = Switch(page, at, -10, L["Sound in Background"],
        L["While you fish, sound keeps playing even when the game isn't the active window, so you hear the splash from elsewhere."],
        ns.Setting("fishingBackground", true), Caller("SetFishingBackground"))
    at = Switch(page, at, -10, L["Icon Over the Bobber"],
        L["While you fish, an icon marks your bobber once your fishing key can reach it."],
        ns.Setting("fishingIcon", true), Caller("SetFishingIcon"))
    at = Switch(page, at, -10, L["Lure Before Casting"],
        L["When your pole has no lure, your fishing key first puts on the one ticked in the Fishing Log's lure row; the next press casts. No lure where your skill is already enough to miss nothing."],
        ns.Setting("fishingAutoLure", true), Caller("SetFishingAutoLure"))

    local function Redraw() if ns.FishingLogRefresh then ns.FishingLogRefresh() end end
    at = Switch(page, at, -14, L["Fishing Log"],
        L["Opens a window while you fish with your catches, catches per hour, their value and your Fishing skill. Also /fnc log."],
        ns.DB().fishingLog, function(on)
            ns.DB().fishingLog = on
            if ns.SetFishingLog then ns.SetFishingLog(on) end
        end)
    at = LogSwitch(page, at, "fishingFanfare", L["Celebrate Great Catches"],
        L["Rare or better catches, and crates or chests to open, light up the log and play a fanfare. The skill bar shines when you gain a point."])
    at = LogSwitch(page, at, "fishingAuctionator", L["Use Auctionator's Prices"],
        L["With Auctionator installed, the log can price your catch with its data too, using whichever price is fresher, its own or Scan AH's."],
        Redraw)
    at = LogSwitch(page, at, "fishingRearm", L["Weapons Back When You Close the Log"],
        L["When you close the Fishing Log, the weapons your fishing pole replaced go back on."])
    at = LogSwitch(page, at, "fishingLureButton", L["Lures in the Log"],
        L["When your pole has no lure, the Fishing Log shows up to three lures from your bags; click one to put it on."],
        Redraw)

    local open = ns.CreateThemedButton(page, L["Open Fishing Log"], 130, 22)
    open:SetWidth(math.max(130, open.label:GetStringWidth() + 20))
    open:SetPoint("TOPLEFT", at, "BOTTOMLEFT", 0, -8)
    open:SetScript("OnClick", function() if ns.FishingLogShow then ns.FishingLogShow() end end)
    return open
end

function ns.BuildOptions()
    if category or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = ns.TITLE

    -- More rows than the Settings canvas is tall: they scroll, with the game's scroll bar.
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)
    local page = CreateFrame("Frame", nil, scroll)
    page:SetSize(1, 1)
    scroll:SetScrollChild(page)

    local heading = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 18, -14)
    heading:SetText(ns.TITLE)
    local intro = Blurb(page, heading, 0, -12, DESCRIPTION, "GameFontHighlight")
    intro:SetPoint("RIGHT", page, "RIGHT", -8, 0)

    local last = Rows(page, intro)

    -- The page is as wide as the scroll frame, so the text wraps to it, and as tall as its rows,
    -- read a frame later, once the wrapping has settled.
    local function Fit()
        local top, bottom = page:GetTop(), last:GetBottom()
        if top and bottom then page:SetHeight(math.max(1, top - bottom + 16)) end
    end
    local function Widen(width)
        page:SetWidth(math.max(1, width or scroll:GetWidth()))
        C_Timer.After(0, Fit)
    end
    scroll:SetScript("OnSizeChanged", function(_, width) Widen(width) end)
    panel:SetScript("OnShow", function() Widen() end)

    category = Settings.RegisterCanvasLayoutCategory(panel, ns.TITLE)
    Settings.RegisterAddOnCategory(category)
end

-- /fnc and the log's cog. The Settings window can't open in combat.
function ns.OpenOptions()
    if InCombatLockdown() then
        ns.Print(L["%s can't open its options during combat."]:format(ns.TAG))
        return
    end
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    end
end
