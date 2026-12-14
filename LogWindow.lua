-- Fish 'n' Chill: the Fishing Log's window and its History panel. FishingLog.lua decides what goes
-- in it; this file only draws.
--
-- Top to bottom: three stat tiles, the skill bars, the lure bar, a card for the latest find, the
-- items, a footer line and a row of buttons. The window grows to fit. It's made the first time
-- it's needed, can be dragged (its place saved in FishNChillDB[posKey]) and stays on screen.
--
-- Its History button opens a panel under it (over it when the screen ends below): one card per past
-- session, newest first, scrolled with the wheel.

local _, ns = ...
local L = ns.L

local WIDTH = 310
local PAD = 14                 -- inside the dress's gold rim, with some air
local TILE_H, BAR_H, BUFF_H, CARD_H, ALSO_H, ROW_H = 44, 30, 22, 46, 24, 22
local MAX_ROWS, MAX_BARS, MAX_BUFFS, MAX_ALSO = 10, 2, 2, 7
local LURE_ICON, LURE_SPOTS = 24, 3
local PANEL_H, ENTRY_H, ENTRY_ICONS = 300, 66, 8
local HALO, RAYS, FX_SECONDS = 56, 84, 3.8
local OPEN_W = 44
local PART_ICON = 16             -- the skill bonus' icons, their edge included
local SPARK_SECONDS, GLOW_SECONDS = 0.6, 1
local QUESTION_MARK = 134400
local BAR_TEXTURE = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar"

local Q = ns.QualityColor

-----------------------------
-- Small parts
-----------------------------
local function Label(parent, font, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    if r then fs:SetTextColor(r, g, b) end
    return fs
end

local function OneLine(fs)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- An item icon in the bags' frame, its border tinted to the quality from uncommon up.
local function ItemIcon(parent, size)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(size + 2, size + 2)
    local pic = box:CreateTexture(nil, "ARTWORK")
    pic:SetPoint("TOPLEFT", 1, -1)
    pic:SetPoint("BOTTOMRIGHT", -1, 1)
    pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local rim = box:CreateTexture(nil, "OVERLAY")
    rim:SetAllPoints()
    rim:SetTexture("Interface\\Common\\WhiteIconFrame")
    function box:Set(icon, quality)
        pic:SetTexture(icon or QUESTION_MARK)
        rim:SetShown((tonumber(quality) or 1) >= 2)
        rim:SetVertexColor(Q(quality))
    end
    return box
end

-- The item's own tooltip, with the market line under it when a scan saw every listing.
local function ShowItemTip(self)
    local item = self.item
    if not item then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if item.link then GameTooltip:SetHyperlink(item.link) elseif item.id then GameTooltip:SetItemByID(item.id) end
    local market = item.id and ns.AHMarketLine and ns.AHMarketLine(item.id)
    if market then GameTooltip:AddLine(market, 0.7, 0.7, 0.7, true) end
    if item.id and ns.AddOpenedLine then ns.AddOpenedLine(item.id) end
    GameTooltip:Show()
end

-- Shift-click links it in the chat, as anywhere else in the game.
local function LinkItem(self)
    local link = self.item and self.item.link
    if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
end

local function ItemButton(button)
    button:SetScript("OnEnter", ShowItemTip)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnClick", LinkItem)
end

-- A small icon with its count in the corner (the card's extras, History entries).
local function CountedIcon(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    b.icon = ItemIcon(b, 20)
    b.icon:SetPoint("CENTER")
    b.count = Label(b, "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", 3, -1)
    return b
end

-----------------------------
-- Scan AH's button
-----------------------------
-- AHScan.lua reports its progress here; the button shows "12/70" with a gold bar along its bottom.
local scanButtons = {}
local progress           -- { done, total } while a scan runs

local function ScanTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Scan AH"], 1, 1, 1)
    if progress then
        GameTooltip:AddLine(L["%d of %d items looked up. Leave the Auction House open."]:format(progress.done, progress.total),
            0.7, 0.7, 0.7, true)
        GameTooltip:AddLine(L["Click to stop."], 0.7, 0.7, 0.7)
    else
        GameTooltip:AddLine(self.about, 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
end

local function DrawScanButton(b)
    if progress then
        b:SetText(progress.done .. "/" .. progress.total)
        b.fill:SetWidth(math.max(1, (b.fullWidth - 6) * progress.done / math.max(1, progress.total)))
    else
        b:SetText(b.caption)
    end
    b.fill:SetShown(progress ~= nil)
    if GameTooltip.IsOwned and GameTooltip:IsOwned(b) then ScanTip(b) end
end

-- done, total while a scan runs; nothing once it's over.
function ns.ScanProgress(done, total)
    progress = total and { done = done or 0, total = total } or nil
    for _, b in ipairs(scanButtons) do DrawScanButton(b) end
end

local function MakeScanButton(b, caption, about)
    b.caption, b.about, b.fullWidth = caption, about, b:GetWidth()
    b.fill = b:CreateTexture(nil, "OVERLAY")
    b.fill:SetPoint("BOTTOMLEFT", 3, 3)
    b.fill:SetHeight(2)
    b.fill:SetColorTexture(ns.GOLD.r, ns.GOLD.g, ns.GOLD.b, 0.9)
    b:SetScript("OnClick", function() if ns.ScanAH then ns.ScanAH() end end)
    b:SetScript("OnEnter", ScanTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    scanButtons[#scanButtons + 1] = b
    DrawScanButton(b)
end

-----------------------------
-- The window's sections
-----------------------------
local function Tiles(f)
    local tiles = {}
    local w = (WIDTH - PAD * 2 - 12) / 3
    for i = 1, 3 do
        local t = CreateFrame("Frame", nil, f, "BackdropTemplate")
        t:SetSize(w, TILE_H)
        t:SetPoint("TOPLEFT", PAD + (i - 1) * (w + 6), f.top - 6)
        ns.Inset(t)
        t.label = Label(t, "GameFontNormalSmall")
        t.label:SetPoint("TOPLEFT", 7, -6)
        t.value = OneLine(Label(t, "GameFontHighlightLarge"))
        t.value:SetPoint("BOTTOMLEFT", 7, 6)
        t.value:SetPoint("RIGHT", t, "RIGHT", -4, 0)
        t:SetScript("OnEnter", function(self)
            if not self.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.label:GetText() or "", 1, 1, 1)
            GameTooltip:AddLine(self.tip, 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", GameTooltip_Hide)
        tiles[i] = t
    end
    return tiles
end

-- A bar as the old character sheet drew skills, in a thin gold frame. Under it, a second bar in
-- green shows the bonus on top of the skill.
local function Bar(f, r, g, b)
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(WIDTH - PAD * 2, BAR_H)
    row.name = Label(row, "GameFontHighlightSmall", 0.85, 0.85, 0.87)
    row.name:SetPoint("TOPLEFT")
    row.gain = Label(row, "GameFontHighlightSmall")
    row.gain:SetPoint("TOPRIGHT")

    row.bar = CreateFrame("StatusBar", nil, row)
    row.bar:SetPoint("TOPLEFT", 0, -15)
    row.bar:SetPoint("TOPRIGHT", 0, -15)
    row.bar:SetHeight(9)
    row.bar:SetStatusBarTexture(BAR_TEXTURE)
    row.bar:SetStatusBarColor(r, g, b)

    local ground = row:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints(row.bar)
    ground:SetColorTexture(0, 0, 0, 0.5)

    row.extra = CreateFrame("StatusBar", nil, row)
    row.extra:SetAllPoints(row.bar)
    row.extra:SetStatusBarTexture(BAR_TEXTURE)
    row.extra:SetStatusBarColor(0.12, 0.8, 0)
    row.extra:SetMinMaxValues(0, 1)
    row.extra:SetValue(0)
    row.extra:SetFrameLevel(row.bar:GetFrameLevel())
    row.bar:SetFrameLevel(row.extra:GetFrameLevel() + 1)

    local rim = CreateFrame("Frame", nil, row.bar, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", -3, 3)
    rim:SetPoint("BOTTOMRIGHT", 3, -3)
    rim:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    rim:SetBackdropBorderColor(ns.GOLD.r * 0.8, ns.GOLD.g * 0.8, ns.GOLD.b * 0.8, 0.9)
    return row
end

-- The skill's line goes on past its name with the bonus' parts, row:Part(i): an icon in a silver
-- edge one screen pixel wide, then text (an icon written in a text can't have an edge).
local function PartsOfSkill(row)
    row.parts = {}
    function row:Part(i)
        local bit = self.parts[i]
        if bit then return bit end
        bit = CreateFrame("Frame", nil, self)
        bit:SetSize(PART_ICON, PART_ICON)
        bit:SetPoint("LEFT", i == 1 and self.name or self.parts[i - 1].text, "RIGHT", 3, 0)
        local edge = bit:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints()
        edge:SetColorTexture(0.75, 0.75, 0.78)
        local px = PixelUtil and PixelUtil.GetNearestPixelSize(1, self:GetEffectiveScale(), 1) or 1
        bit.pic = bit:CreateTexture(nil, "ARTWORK")
        bit.pic:SetPoint("TOPLEFT", px, -px)
        bit.pic:SetPoint("BOTTOMRIGHT", -px, px)
        bit.pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        bit.text = Label(bit, "GameFontHighlightSmall", 0.85, 0.85, 0.87)
        bit.text:SetPoint("LEFT", bit, "RIGHT", 3, 0)
        self.parts[i] = bit
        return bit
    end
end

-- Pointed at, a skill shows what the log says of it (`tip`, a function that fills the tooltip). Only
-- the pointing is taken: a drag that starts on the bar still moves the window.
local function SkillTip(row)
    if not row.tip then return end
    GameTooltip:SetOwner(row, "ANCHOR_TOP")
    row.tip()
    GameTooltip:Show()
end

local function TipSkillBar(row)
    row:SetScript("OnEnter", SkillTip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetMouseClickEnabled(false)
end

-- A buff that helps fishing: its icon, name and time left, and the game's own tooltip.
local function BuffRow(f)
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(WIDTH - PAD * 2, BUFF_H)
    row.icon = ItemIcon(row, 16)
    row.icon:SetPoint("TOPLEFT")
    row.left = Label(row, "GameFontHighlightSmall", 0.6, 0.6, 0.65)
    row.left:SetPoint("TOPRIGHT", 0, -2)
    row.name = OneLine(Label(row, "GameFontHighlightSmall", 0.12, 1, 0))
    row.name:SetPoint("TOPLEFT", 22, -2)
    row.name:SetPoint("RIGHT", row.left, "LEFT", -6, 0)
    row:SetScript("OnEnter", function(self)
        if not (self.auraID and GameTooltip.SetUnitBuffByAuraInstanceID) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetUnitBuffByAuraInstanceID("player", self.auraID)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetMouseClickEnabled(false)
    return row
end

-- The skill bar's extra: row:SkillUp(share), for a point of skill gained. A spark runs along the bar
-- to the new skill (`share` of its width), then the bar glows gold and the session's gain pops.
-- Moved by hand each frame, as the card's effects are (see Effects).
local function DressSkillBar(row)
    local fx = CreateFrame("Frame", nil, row.bar)
    fx:SetAllPoints()
    fx:SetFrameLevel(row.bar:GetFrameLevel() + 1)
    fx:Hide()

    local spark = fx:CreateTexture(nil, "OVERLAY")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetSize(22, 26)
    local glow = fx:CreateTexture(nil, "ARTWORK")
    glow:SetPoint("TOPLEFT")
    glow:SetPoint("BOTTOMLEFT")
    glow:SetColorTexture(ns.GOLD.r, ns.GOLD.g, ns.GOLD.b, 1)
    glow:SetBlendMode("ADD")

    local t, reach = 0, 0
    local function Pop(size)
        if row.gain.SetTextScale then row.gain:SetTextScale(size) end
    end
    local function Draw()
        if t < SPARK_SECONDS then
            local p = t / SPARK_SECONDS
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", fx, "LEFT", reach * p * p * (3 - 2 * p), 0)   -- eased at both ends
            return
        end
        local rest = math.max(0, 1 - (t - SPARK_SECONDS) / GLOW_SECONDS)
        spark:SetAlpha(0)
        glow:SetAlpha(0.6 * rest)
        Pop(1 + 0.5 * rest * rest)
        row.gain:SetTextColor(0.12 + (ns.GOLD.r - 0.12) * rest, 1 + (ns.GOLD.g - 1) * rest, ns.GOLD.b * rest)   -- gold to green
    end
    fx:SetScript("OnUpdate", function(self, elapsed)
        t = t + elapsed
        Draw()
        if t >= SPARK_SECONDS + GLOW_SECONDS then self:Hide() end
    end)
    fx:SetScript("OnHide", function(self)   -- over, or the log closed halfway
        if self:IsShown() then self:Hide() end
        Pop(1)
    end)

    function row:SkillUp(share)
        t, reach = 0, (WIDTH - PAD * 2) * math.min(1, math.max(0, share))
        glow:SetWidth(math.max(1, reach))
        glow:SetAlpha(0)
        spark:SetAlpha(1)
        Pop(1)
        Draw()
        fx:Show()
    end
end

-- The lure bar's extras: a bag slot at the left for the lure on the pole, and LURE_SPOTS places at
-- the right where Lure.lua lays its secure buttons (they can't be children of this window).
local function DressLureBar(row)
    local top = -(BAR_H - LURE_ICON) / 2
    local slot = CreateFrame("Button", nil, row)
    slot:SetSize(LURE_ICON, LURE_ICON)
    slot:SetPoint("TOPLEFT", 0, top)
    local empty = slot:CreateTexture(nil, "BACKGROUND")
    empty:SetAllPoints()
    empty:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetAllPoints()
    slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
    slot:SetScript("OnLeave", GameTooltip_Hide)
    row.slot = slot
    row.spots = {}
    for k = 1, LURE_SPOTS do
        local spot = CreateFrame("Frame", nil, row)
        spot:SetSize(LURE_ICON, LURE_ICON)
        spot:SetPoint("TOPRIGHT", -(k - 1) * (LURE_ICON + 4), top)
        row.spots[k] = spot
    end
end

-- The latest find's effects. Any new find: the card fades and grows in. A great one also gets a
-- flash and a halo pulsing four times around its icon, in its quality colour (gold below rare);
-- epic, rays turning behind the icon; legendary and up, the halo swelling with each pulse. Rays and
-- swelling are moved by hand each frame: the game's Rotation and Scale animations on these
-- textures threw them across the card (Nov 2026).
local function Effects(card)
    local appear = card:CreateAnimationGroup()
    local fadeIn = appear:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(0.25)
    local growIn = appear:CreateAnimation("Scale")
    if growIn.SetScaleFrom then growIn:SetScaleFrom(0.94, 0.94); growIn:SetScaleTo(1, 1) end
    growIn:SetDuration(0.25)

    local flash = card:CreateTexture(nil, "OVERLAY")
    flash:SetPoint("TOPLEFT", 3, -3)
    flash:SetPoint("BOTTOMRIGHT", -3, 3)
    flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    flash:SetBlendMode("ADD")
    flash:SetAlpha(0)
    local fade = flash:CreateAnimationGroup()
    local fadeOut = fade:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(0.45)
    fadeOut:SetToAlpha(0)
    fadeOut:SetDuration(1.4)
    fade:SetScript("OnFinished", function() flash:SetAlpha(0) end)

    local halo = card:CreateTexture(nil, "OVERLAY", nil, 1)
    halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    halo:SetBlendMode("ADD")
    halo:SetSize(HALO, HALO)
    halo:SetPoint("CENTER", card.icon, "CENTER")
    halo:SetAlpha(0)
    local pulse = halo:CreateAnimationGroup()
    local up = pulse:CreateAnimation("Alpha")
    up:SetFromAlpha(0.2); up:SetToAlpha(1); up:SetDuration(0.45); up:SetOrder(1)
    local down = pulse:CreateAnimation("Alpha")
    down:SetFromAlpha(1); down:SetToAlpha(0.2); down:SetDuration(0.45); down:SetOrder(2)
    pulse:SetLooping("REPEAT")
    local beats = 0
    pulse:SetScript("OnPlay", function() beats = 0 end)
    pulse:SetScript("OnLoop", function(self)
        beats = beats + 1
        if beats >= 4 then self:Stop() end
    end)
    pulse:SetScript("OnStop", function() halo:SetAlpha(0) end)

    -- the cooldown flash's star, behind the icon (the icon is a child frame, so it draws on top);
    -- it spills past the card on purpose, for the few seconds it lasts
    local rays = card:CreateTexture(nil, "OVERLAY", nil, -1)
    rays:SetTexture("Interface\\Cooldown\\star4")
    rays:SetBlendMode("ADD")
    rays:SetSize(RAYS, RAYS)
    rays:SetPoint("CENTER", card.icon, "CENTER")
    rays:SetAlpha(0)

    local driver = CreateFrame("Frame", nil, card)
    driver:Hide()
    local t, spin, swell = 0, false, false
    driver:SetScript("OnUpdate", function(self, elapsed)
        t = t + elapsed
        if t >= FX_SECONDS then
            self:Hide()
            rays:SetAlpha(0)
            halo:SetSize(HALO, HALO)
            return
        end
        if spin then
            rays:SetAlpha(0.9 * math.min(1, t / 0.3, (FX_SECONDS - t) / 1.2))   -- in 0.3 s, out over 1.2 s
            if rays.SetRotation then rays:SetRotation(-0.7 * t) end
        end
        if swell then
            local beat = 0.5 - 0.5 * math.cos(t * 2 * math.pi / 0.9)             -- the pulse's 0.9 s
            halo:SetSize(HALO * (1 + 0.18 * beat), HALO * (1 + 0.18 * beat))
        end
    end)

    function card:Tint(r, g, b) flash:SetVertexColor(r, g, b) end

    function card:Celebrate(quality, great)
        appear:Stop()
        appear:Play()
        if not (quality >= 3 or great) then return end
        local r, g, b = ns.GOLD.r, ns.GOLD.g, ns.GOLD.b
        if quality >= 3 then r, g, b = Q(quality) end
        flash:SetVertexColor(r, g, b)
        halo:SetVertexColor(r, g, b)
        rays:SetVertexColor(r, g, b)
        rays:SetAlpha(0)
        halo:SetSize(HALO, HALO)
        t, spin, swell = 0, quality >= 4, quality >= 5
        driver:SetShown(spin or swell)
        fade:Stop()
        flash:SetAlpha(0.45)
        fade:Play()
        pulse:Stop()
        pulse:Play()
    end
end

local function Card(f)
    local card = CreateFrame("Button", nil, f, "BackdropTemplate")
    card:SetSize(WIDTH - PAD * 2, CARD_H - 6)
    ns.Inset(card)
    card.icon = ItemIcon(card, 28)
    card.icon:SetPoint("TOPLEFT", 9, -(CARD_H - 6 - 28) / 2)
    card.name = OneLine(Label(card, "GameFontNormal"))
    card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, -2)
    card.name:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    card.sub = Label(card, "GameFontDisableSmall")
    card.sub:SetPoint("BOTTOMLEFT", card.icon, "BOTTOMRIGHT", 8, 2)
    ItemButton(card)
    card.also = {}
    for k = 1, MAX_ALSO do
        local b = CountedIcon(card)
        b:SetPoint("TOPLEFT", card, "TOPLEFT", 45 + (k - 1) * 28, -(CARD_H - 6) + 2)
        ItemButton(b)
        b:Hide()
        card.also[k] = b
    end
    card.more = Label(card, "GameFontDisableSmall")
    Effects(card)
    return card
end

local function ItemRows(f)
    local rows = {}
    for i = 1, MAX_ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(WIDTH - PAD * 2, ROW_H)
        local hover = r:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.05)
        r.icon = ItemIcon(r, 18)
        r.icon:SetPoint("LEFT")
        r.value = Label(r, "GameFontHighlightSmall", 1, 0.82, 0)
        r.value:SetPoint("RIGHT", -2, 0)
        r.value:SetWidth(58)
        r.value:SetJustifyH("RIGHT")
        r.count = Label(r, "GameFontHighlightSmall", 0.6, 0.6, 0.65)
        r.count:SetPoint("RIGHT", r.value, "LEFT", -4, 0)
        -- the place of the "Open" button, which Open.lua lays over it
        r.open = CreateFrame("Frame", nil, r)
        r.open:SetSize(OPEN_W, ROW_H - 4)
        r.open:SetPoint("RIGHT", r.value, "LEFT", -34, 0)   -- past the count
        r.name = OneLine(Label(r, "GameFontHighlightSmall"))
        ItemButton(r)
        rows[i] = r
    end
    return rows
end

-----------------------------
-- History
-----------------------------
local function EntryIconTip(self)
    local it = self.entryItem
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(it.n or "?", Q(it.q))
    GameTooltip:AddLine("x" .. (it.c or 0), 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function HistoryPanel(name, parent, spec, icon)
    local p = ns.CreateWindow(name, parent, spec.title, icon)
    p:SetSize(WIDTH, PANEL_H)
    p:EnableMouse(true)
    p:Hide()
    p.close:SetScript("OnClick", function() p:Hide() end)
    local count = Label(p.bar, "GameFontHighlightSmall", 0.6, 0.6, 0.65)
    count:SetPoint("RIGHT", p.close, "LEFT", -4, 0)

    local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD, p.top - 4)
    scroll:SetPoint("BOTTOMRIGHT", -28, PAD)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(WIDTH - PAD - 28, 1)
    scroll:SetScrollChild(list)
    local none = Label(p, "GameFontDisableSmall")
    none:SetPoint("TOP", p, "TOP", 0, p.top - 28)
    none:SetText(L["Finished sessions are listed here."])

    local entries, drawnFor = {}, nil

    local function Entry(i)
        if entries[i] then return entries[i] end
        local e = CreateFrame("Frame", nil, list, "BackdropTemplate")
        e:SetSize(WIDTH - PAD - 28, ENTRY_H - 4)
        ns.Inset(e)
        e.when = Label(e, "GameFontHighlightSmall")
        e.when:SetPoint("TOPLEFT", 6, -5)
        e.value = Label(e, "GameFontHighlightSmall")
        e.value:SetPoint("TOPRIGHT", -6, -5)
        e.line = OneLine(Label(e, "GameFontDisableSmall"))
        e.line:SetPoint("TOPLEFT", 6, -19)
        e.line:SetPoint("RIGHT", e, "RIGHT", -6, 0)
        e.icons = {}
        for k = 1, ENTRY_ICONS do
            local b = CountedIcon(e)
            b:SetPoint("BOTTOMLEFT", 5 + (k - 1) * 30, 5)
            b:SetScript("OnEnter", EntryIconTip)
            b:SetScript("OnLeave", GameTooltip_Hide)
            e.icons[k] = b
        end
        entries[i] = e
        return e
    end

    local function Sessions()
        local got = spec.get and spec.get()
        return type(got) == "table" and got or {}
    end
    local function Signature(sessions) return #sessions .. ":" .. tostring(sessions[1] and sessions[1].date) end

    local function Draw()
        local sessions = Sessions()
        drawnFor = Signature(sessions)
        count:SetText(#sessions == 1 and L["1 session"] or L["%d sessions"]:format(#sessions))
        for i, s in ipairs(sessions) do
            local e = Entry(i)
            e:ClearAllPoints()
            e:SetPoint("TOPLEFT", 0, -(i - 1) * ENTRY_H)
            e.when:SetText(ns.SessionDate(s.date))
            local value = tonumber(s.value)
            e.value:SetText(value and ns.Money(value) or "")
            local said = spec.describe and spec.describe(s)
            local lasted = ns.Duration(s.elapsed)
            e.line:SetText((said and said ~= "") and (said .. " · " .. lasted) or lasted)
            local items = type(s.items) == "table" and s.items or {}
            for k, b in ipairs(e.icons) do
                local it = items[k]
                b.entryItem = it
                if it then
                    local n = tonumber(it.c) or 0
                    b.icon:Set(it.i, it.q)
                    b.count:SetText(n > 1 and tostring(n) or "")
                end
                b:SetShown(it ~= nil)
            end
            e:Show()
        end
        for i = #sessions + 1, #entries do entries[i]:Hide() end
        list:SetHeight(math.max(1, #sessions * ENTRY_H))
        none:SetShown(#sessions == 0)
    end

    -- Under the window, or over it when there isn't room below; the gap clears whatever pokes out
    -- of the lower window's top edge.
    function p:Toggle()
        if self:IsShown() then self:Hide() return end
        self:ClearAllPoints()
        local gap = self.rise + 4
        local bottom = parent:GetBottom()
        if bottom and bottom < PANEL_H + 20 + gap then
            self:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", 0, gap)
        else
            self:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -gap)
        end
        Draw()
        if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
        self:Show()
    end

    -- Drawn again only when a session was added meanwhile, not at every tick of the window.
    function p:Follow()
        if self:IsShown() and Signature(Sessions()) ~= drawnFor then Draw() end
    end
    return p
end

-----------------------------
-- The window
-----------------------------
-- spec: name, title, icon, posKey, gearTip, history = { title, get, describe }, buttons = {
-- { text, width, onClick | history = true | scan = its tooltip line } }, onShow, onHide, onClose
-- (the player's close), onLayout (after each draw).
-- Returns the log, with :Frame(), :LureRow(), :IsShown(), :Show(), :Hide(), :Set(model),
-- :Celebrate(quality, great).
-- model: timer, stats = { { label, value, tip } x3 }, skills = { { name, cur, max, bonus, parts, gain, shine } },
-- lure = { name, right, value, max, none, icon, tip, slots }, latest = { a card from
-- Session.Card }, items (Session.Rows), footer, empty.
function ns.NewLogWindow(spec)
    local log, f, panel = {}, nil, nil

    local function Place()
        local saved = ns.DB()[spec.posKey]
        f:ClearAllPoints()
        if type(saved) == "table" and saved[1] then
            f:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        else
            f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -220)
        end
    end

    local function Footer()
        f.divider = f:CreateTexture(nil, "ARTWORK")
        f.divider:SetHeight(1)
        f.divider:SetColorTexture(1, 1, 1, 0.12)
        f.footer = Label(f, "GameFontDisableSmall")
        -- buttons from the right edge leftwards, each as wide as its text needs
        local right
        for i = #spec.buttons, 1, -1 do
            local s = spec.buttons[i]
            local b = ns.CreateThemedButton(f, s.text, s.width or 70, 20, true)
            b:SetWidth(math.max(s.width or 70, b.label:GetStringWidth() + 16))
            if right then b:SetPoint("RIGHT", right, "LEFT", -6, 0) else b:SetPoint("BOTTOMRIGHT", -PAD, PAD) end
            if s.scan then
                MakeScanButton(b, s.text, s.scan)
            elseif s.history then
                b:SetScript("OnClick", function()
                    panel = panel or HistoryPanel(spec.name .. "History", f, spec.history, spec.icon)
                    panel:Toggle()
                end)
            else
                b:SetScript("OnClick", s.onClick)
            end
            right = b
        end
    end

    local function Build()
        f = ns.CreateWindow(spec.name, UIParent, spec.title, spec.icon)
        f:SetSize(WIDTH, 200)
        f:SetFrameStrata("MEDIUM")
        f:SetToplevel(true)
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        Place()
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relativePoint, x, y = self:GetPoint()
            ns.DB()[spec.posKey] = { point, relativePoint, x, y }
        end)
        f:SetScript("OnShow", function() if spec.onShow then spec.onShow() end end)
        f:SetScript("OnHide", function()
            if panel then panel:Hide() end
            if spec.onHide then spec.onHide() end
        end)

        f.close:SetScript("OnClick", function()
            if spec.onClose then spec.onClose() end
            f:Hide()
        end)
        local leftOfClose = f.close
        if spec.gearTip then
            local cog = ns.CreateSettingsGear(f.bar, spec.gearTip)
            cog:SetSize(15, 15)
            cog:SetPoint("RIGHT", f.close, "LEFT")
            leftOfClose = cog
        end
        f.timer = Label(f.bar, "GameFontHighlightSmall", 0.6, 0.6, 0.65)
        f.timer:SetPoint("RIGHT", leftOfClose, "LEFT", -4, 0)

        f.tiles = Tiles(f)
        f.skills = {}
        for i = 1, MAX_BARS do
            f.skills[i] = Bar(f, 0.25, 0.4, 0.9)                           -- the old skill window's blue
            DressSkillBar(f.skills[i])
            TipSkillBar(f.skills[i])
            PartsOfSkill(f.skills[i])
        end
        f.buffs = {}
        for i = 1, MAX_BUFFS do f.buffs[i] = BuffRow(f) end
        f.lure = Bar(f, 1, 0.7, 0)                                         -- the cast bar's yellow
        DressLureBar(f.lure)
        f.card = Card(f)
        f.rows = ItemRows(f)
        f.more = Label(f, "GameFontDisableSmall")
        f.empty = Label(f, "GameFontDisableSmall")
        f.empty:SetJustifyH("CENTER")
        Footer()
        f:Hide()
    end

    local function Ensure() if not f then Build() end return f end

    function log:Frame() return Ensure() end
    function log:LureRow() return Ensure().lure end
    function log:ItemRows() return Ensure().rows end
    function log:IsShown() return f ~= nil and f:IsShown() end
    function log:Show() Ensure():Show() end
    function log:Hide() if f then f:Hide() end end

    -- Each section from the top; `y` is where the next one starts. Returns the new y.
    local function DrawTiles(m)
        for i, t in ipairs(f.tiles) do
            local st = m.stats[i] or {}
            t.label:SetText(st.label or "")
            t.value:SetText(st.value or "--")
            t.value:SetTextColor(1, 1, 1)
            t.tip = st.tip
        end
        return f.top - (6 + TILE_H + 10)
    end

    -- "Fishing 225 (200 +25) / 300": the skill that counts in white, and with a bonus, the base and
    -- the bonus in green, as the character sheet writes it. With the bonus' parts ({ icon, value }),
    -- each behind its icon: "(200 + [pole] 20 + [lure] 75)". Returns the line's width.
    local function DrawSkillText(row, sk)
        local bonus = tonumber(sk.bonus) or 0
        local parts = bonus ~= 0 and sk.parts or {}
        if bonus == 0 then
            row.name:SetText(("%s |cffffffff%d|r / %d"):format(sk.name, sk.cur, sk.max))
        elseif #parts == 0 then
            row.name:SetText(("%s |cffffffff%d|r |cff1eff00(%d %+d)|r / %d"):format(sk.name, sk.cur + bonus, sk.cur, bonus, sk.max))
        else
            row.name:SetText(("%s |cffffffff%d|r |cff1eff00(%d +|r"):format(sk.name, sk.cur + bonus, sk.cur))
        end
        local width = row.name:GetStringWidth()
        for i, part in ipairs(parts) do
            local bit = row:Part(i)
            bit.pic:SetTexture(part.icon)
            bit.text:SetText(i < #parts and ("|cff1eff00%d +|r"):format(part.value) or ("|cff1eff00%d)|r / %d"):format(part.value, sk.max))
            bit:Show()
            width = width + PART_ICON + 6 + bit.text:GetStringWidth()
        end
        for i = #parts + 1, #row.parts do row.parts[i]:Hide() end
        return width
    end

    local function DrawSkills(m, y)
        for i, row in ipairs(f.skills) do
            local sk = m.skills and m.skills[i]
            row:SetShown(sk ~= nil)
            if sk then
                local bonus = tonumber(sk.bonus) or 0
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", PAD, y)
                local width = DrawSkillText(row, sk)
                local top = math.max(1, sk.max)
                row.bar:SetMinMaxValues(0, top)
                row.bar:SetValue(sk.cur)
                row.extra:SetMinMaxValues(0, top)
                row.extra:SetValue(math.max(0, sk.cur + bonus))
                if sk.gain and sk.gain > 0 then
                    row.gain:SetText(L["+%d this session"]:format(sk.gain))
                    -- a long detail leaves room for the number alone
                    if width + row.gain:GetStringWidth() + 8 > WIDTH - PAD * 2 then
                        row.gain:SetText(("+%d"):format(sk.gain))
                    end
                    row.gain:SetTextColor(0.12, 1, 0)
                elseif sk.cur >= sk.max then
                    row.gain:SetText(L["Maxed"])
                    row.gain:SetTextColor(0.5, 0.5, 0.55)
                else
                    row.gain:SetText("")
                end
                if sk.shine and row.drawn and row.drawnName == sk.name and sk.cur > row.drawn then row:SkillUp(sk.cur / top) end
                row.drawn, row.drawnName = sk.cur, sk.name
                row.tip = sk.tip
                if GameTooltip:IsOwned(row) then SkillTip(row) end   -- the zone or a lure changed
                y = y - BAR_H
            end
        end
        return y
    end

    local function DrawBuffs(m, y)
        for i, row in ipairs(f.buffs) do
            local buff = m.buffs and m.buffs[i]
            row:SetShown(buff ~= nil)
            if buff then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", PAD, y)
                row.auraID = buff.auraID
                row.icon:Set(buff.icon)
                row.name:SetText(buff.name or "")
                row.left:SetText(buff.left and L["%s left"]:format(ns.Clock(buff.left)) or "")
                y = y - BUFF_H
            end
        end
        return y
    end

    local function DrawLure(m, y)
        local row, lb = f.lure, m.lure
        row:SetShown(lb ~= nil)
        if not lb then return y end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, y)
        -- the text and bar run from past the slot to short of the offered lures
        local offered = math.min(LURE_SPOTS, tonumber(lb.slots) or 0)
        local left = LURE_ICON + 6
        local right = offered > 0 and -(offered * (LURE_ICON + 4) + 2) or 0
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", left, 0)
        row.gain:ClearAllPoints()
        row.gain:SetPoint("TOPRIGHT", right, 0)
        row.bar:ClearAllPoints()
        row.bar:SetPoint("TOPLEFT", left, -15)
        row.bar:SetPoint("TOPRIGHT", right, -15)
        row.name:SetText(lb.name or "")
        if lb.none then row.name:SetTextColor(0.6, 0.6, 0.65) else row.name:SetTextColor(0.85, 0.85, 0.87) end
        row.gain:SetText(lb.right or "")
        row.bar:SetMinMaxValues(0, math.max(1, lb.max or 1))
        row.bar:SetValue(lb.value or 0)
        row.slot.icon:SetTexture(lb.icon)
        row.slot.icon:SetShown(lb.icon ~= nil)
        row.slot.tip = lb.tip
        for k, spot in ipairs(row.spots) do spot:SetShown(k <= offered) end
        return y - BAR_H
    end

    local function DrawCard(m, y)
        local card, it = f.card, m.latest
        card:SetShown(it ~= nil)
        if not it then return y end
        local r, g, b = Q(it.quality)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", PAD, y - 2)
        card.item = it
        card:Tint(r, g, b)
        card.icon:Set(it.icon, it.quality)
        local count = (it.count or 1) > 1 and (" |cffaaaaaax" .. it.count .. "|r") or ""
        card.name:SetText((it.name or "?") .. count)
        card.name:SetTextColor(r, g, b)
        card.sub:SetText(it.label .. " · " .. ns.Ago(it.at))
        local also = it.also or {}
        for k, btn in ipairs(card.also) do
            local o = also[k]
            btn.item = o
            if o then
                btn.icon:Set(o.icon, o.quality)
                btn.count:SetText((o.count or 1) > 1 and o.count or "")
            end
            btn:SetShown(o ~= nil)
        end
        card.more:SetShown(#also > MAX_ALSO)
        if #also > MAX_ALSO then
            card.more:ClearAllPoints()
            card.more:SetPoint("LEFT", card.also[MAX_ALSO], "RIGHT", 6, 0)
            card.more:SetText("+" .. (#also - MAX_ALSO))
        end
        local h = CARD_H + (#also > 0 and ALSO_H or 0)
        card:SetHeight(h - 6)
        return y - h
    end

    local function DrawItems(m, y)
        local items = m.items or {}
        for i, row in ipairs(f.rows) do
            local it = items[i]
            row.item = it
            row:SetShown(it ~= nil)
            if it then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", PAD, y)
                row.icon:Set(it.icon, it.quality)
                row.name:SetText(it.name or "?")
                row.name:SetTextColor(Q(it.quality))
                row.count:SetText("x" .. it.count)
                row.open:SetShown(it.openable == true)
                row.name:ClearAllPoints()
                row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
                row.name:SetPoint("RIGHT", it.openable and row.open or row.count, "LEFT", -6, 0)
                row.value:SetText(it.value and (it.guess and "~" or "") .. ns.Money(it.value) or "--")
                if it.value then row.value:SetTextColor(1, 1, 1) else row.value:SetTextColor(0.45, 0.45, 0.5) end
                y = y - ROW_H
            end
        end
        local hidden = #items - MAX_ROWS
        f.more:SetShown(hidden > 0)
        if hidden > 0 then
            f.more:ClearAllPoints()
            f.more:SetPoint("TOPLEFT", PAD, y - 2)
            f.more:SetText(L["+%d more"]:format(hidden))
            y = y - 18
        end
        local empty = #items == 0 and not m.latest
        f.empty:SetShown(empty)
        if empty then
            f.empty:ClearAllPoints()
            f.empty:SetPoint("TOP", f, "TOP", 0, y - 10)
            f.empty:SetText(m.empty or "")
            y = y - 36
        end
        return y
    end

    function log:Set(m)
        Ensure()
        f.timer:SetText(ns.Clock(m.timer))
        local y = DrawTiles(m)
        y = DrawSkills(m, y)
        y = DrawBuffs(m, y)
        y = DrawLure(m, y)
        y = DrawCard(m, y)
        y = DrawItems(m, y) - 6
        f.divider:ClearAllPoints()
        f.divider:SetPoint("TOPLEFT", PAD, y)
        f.divider:SetPoint("TOPRIGHT", -PAD, y)
        f.footer:ClearAllPoints()
        f.footer:SetPoint("TOPLEFT", PAD, y - 8)
        f.footer:SetText(m.footer or "")
        f:SetHeight(-y + 8 + 14 + 6 + 20 + PAD)   -- footer gap, its line, air, the buttons, the rim
        if panel then panel:Follow() end
        if spec.onLayout then spec.onLayout() end   -- Lure.lua's buttons follow their places
    end

    function log:Celebrate(quality, great)
        if not (f and f:IsShown() and f.card:IsShown()) then return end
        f.card:Celebrate(tonumber(quality) or 0, great)
    end

    return log
end
