-- Fish 'n' Chill: the interface pieces the windows are built from, all of them the game's own
-- templates and textures, so the addon looks like part of the default UI rather than a skin.
--   ns.CreateWindow       a window dressed as a held bag (or an old dialog where that's missing)
--   ns.Inset              a dark box with a thin grey edge, inside a window
--   ns.CreateThemedButton the red panel button
--   ns.CreateSettingsGear the cog that opens the options
--   ns.Every              a repeating timer

local _, ns = ...

-----------------------------
-- Windows
-----------------------------
local BAG_TEMPLATES = { "PortraitFrameFlatTemplate", "PortraitFrameTemplate" }

-- The old dialog look, for a client without the portrait templates: tiled dark fill inside the
-- gold dialog edge, kept thin so a narrow window doesn't lose its room to it.
local DIALOG_DRESS = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", tile = true, tileSize = 24,
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
ns.WINDOW_INSET = 8   -- how far inside the frame's edge that border ends

-- The header plaque of the old dialogs straddles the top edge: UI-DialogBox-Header has rounded
-- caps at both ends and a plain middle, so it's drawn in three slices with the middle stretched to
-- fit the title (and the icon, when there is one).
local HEADER = "Interface\\DialogFrame\\UI-DialogBox-Header"
local HEADER_RISE = 12   -- how far it pokes out above the frame
local HEADER_SLICES = { left = { 0.21, 0.31 }, mid = { 0.31, 0.67 }, right = { 0.67, 0.77 } }

local function HeaderSlice(frame, part)
    local tex = frame:CreateTexture(nil, "OVERLAY")
    local u = HEADER_SLICES[part]
    tex:SetTexture(HEADER)
    tex:SetTexCoord(u[1], u[2], 0, 0.63)
    tex:SetHeight(40)
    return tex
end

local function DialogHeader(frame, title, icon)
    local mid, left, right = HeaderSlice(frame, "mid"), HeaderSlice(frame, "left"), HeaderSlice(frame, "right")
    mid:SetPoint("TOP", 0, HEADER_RISE)
    left:SetWidth(30)
    left:SetPoint("RIGHT", mid, "LEFT")
    right:SetWidth(30)
    right:SetPoint("LEFT", mid, "RIGHT")

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetDrawLayer("OVERLAY", 1)
    label:SetText(title)
    local width = label:GetStringWidth()
    if icon then
        local pic = frame:CreateTexture(nil, "OVERLAY", nil, 1)
        pic:SetTexture(icon)
        pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- trims the icon's baked-in frame
        pic:SetSize(16, 16)
        pic:SetPoint("TOPLEFT", mid, "TOPLEFT", 4, -12)
        label:SetPoint("LEFT", pic, "RIGHT", 5, 0)
        width = width + 25
    else
        label:SetPoint("TOP", mid, "TOP", 0, -14)
    end
    mid:SetWidth(width + 10)
end

-- The round picture in a portrait frame's corner. Newer templates take the icon themselves; older
-- ones expose the texture, which is then clipped round with the game's portrait mask.
local function RoundIcon(frame, icon)
    if frame.SetPortraitToAsset and pcall(frame.SetPortraitToAsset, frame, icon) then return end
    local tex = (frame.PortraitContainer and frame.PortraitContainer.portrait) or frame.portrait
    if not tex then return end
    tex:SetTexture(icon)
    if not (tex.AddMaskTexture and frame.CreateMaskTexture) then return end
    local mask = frame:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
end

local function TryBagFrame(name, parent)
    for _, template in ipairs(BAG_TEMPLATES) do
        local ok, frame = pcall(CreateFrame, "Frame", name, parent, template)
        if ok and frame then return frame end
    end
end

-- Dresses a portrait frame as a bag carried in hand: the HeldBagLayout nine-slice (leather title
-- strip, thin gold rim), the smaller portrait and the title moved past it, as the bags do it.
local function DressAsBag(frame, title, icon)
    if frame.NineSlice and NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
        pcall(NineSliceUtil.ApplyLayoutByName, frame.NineSlice, "HeldBagLayout")
    end
    if frame.SetPortraitTextureSizeAndOffset then pcall(frame.SetPortraitTextureSizeAndOffset, frame, 36, -4, 1) end
    if frame.SetTitleOffsets then pcall(frame.SetTitleOffsets, frame, 35) end
    RoundIcon(frame, icon)
    local titleText = frame.TitleContainer and frame.TitleContainer.TitleText
    if frame.SetTitle then frame:SetTitle(title) elseif titleText then titleText:SetText(title) end
end

-- The highest frame level among a portrait frame's own pieces. They come with fixed levels well
-- above the frame's, so anything meant to sit over the title strip has to clear this.
local function DressTop(frame)
    local top = frame:GetFrameLevel()
    for _, piece in ipairs({ frame.NineSlice, frame.PortraitContainer, frame.TitleContainer, frame.CloseButton }) do
        if piece and piece.GetFrameLevel then top = math.max(top, piece:GetFrameLevel()) end
    end
    return top
end

-- A window. The returned frame carries:
--   .bar    a strip over the title area, above the dress, for the caller's widgets
--   .close  a close button (the caller sets its OnClick)
--   .top    the y offset where content may start (negative)
--   .rise   how far the dress reaches above the frame
function ns.CreateWindow(name, parent, title, icon)
    local w = TryBagFrame(name, parent)
    if w then
        DressAsBag(w, title, icon)
        w.top, w.rise = -30, 0
    else
        w = CreateFrame("Frame", name, parent, "BackdropTemplate")
        w:SetBackdrop(DIALOG_DRESS)
        DialogHeader(w, title, icon)
        w.top, w.rise = -34, HEADER_RISE
    end

    w.bar = CreateFrame("Frame", nil, w)
    w.bar:SetPoint("TOPLEFT")
    w.bar:SetPoint("TOPRIGHT")
    w.bar:SetHeight(-w.top - 6)
    w.bar:SetFrameLevel(DressTop(w) + 10)

    -- The template's own close button never drew on WoW: Forever, so it's hidden and a plain
    -- UIPanelCloseButton takes its place, inside the bar so it stays on top.
    local stock = w.CloseButton
    if stock then stock:Hide() end
    w.close = CreateFrame("Button", nil, w.bar, "UIPanelCloseButton")
    w.close:SetPoint("TOPRIGHT", w, "TOPRIGHT", stock and 1 or -3, stock and 0 or -3)
    w.close:SetFrameLevel(w.bar:GetFrameLevel() + 1)
    return w
end

-----------------------------
-- Boxes, buttons, the cog
-----------------------------
local INSET_DRESS = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

-- Turns a BackdropTemplate frame into a recessed box (stat tiles, the catch card, History rows).
function ns.Inset(frame)
    frame:SetBackdrop(INSET_DRESS)
    frame:SetBackdropColor(0, 0, 0, 0.45)
    frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.8)
end

-- The red panel button. `small` swaps in the small fonts, for a row of buttons in a narrow window.
-- The returned button's .label is its font string, so a caller can widen it for a long translation.
function ns.CreateThemedButton(parent, text, width, height, small)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 100, height or 22)
    if small then
        b:SetNormalFontObject(GameFontNormalSmall)
        b:SetHighlightFontObject(GameFontHighlightSmall)
        b:SetDisabledFontObject(GameFontDisableSmall)
    end
    b:SetText(text)
    b.label = b:GetFontString()
    return b
end

-- The cog in a window's title strip: it opens the options (ns.OpenOptions, Options.lua).
function ns.CreateSettingsGear(parent, tip)
    local cog = CreateFrame("Button", nil, parent)
    local art = "Interface\\Buttons\\UI-OptionsButton"
    cog:SetSize(18, 18)
    cog:SetNormalTexture(art)
    cog:SetHighlightTexture(art, "ADD")
    cog:SetScript("OnClick", function() if ns.OpenOptions then ns.OpenOptions() end end)
    cog:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tip or SETTINGS or "Settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", GameTooltip_Hide)
    return cog
end

-----------------------------
-- Timer
-----------------------------
-- Calls fn every `seconds` until the returned handle's :Cancel().
function ns.Every(seconds, fn)
    return C_Timer.NewTicker(seconds, fn)
end
