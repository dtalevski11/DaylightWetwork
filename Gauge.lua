-- Wetwork - Gauge
-- A threat line above the bar: it grows from the middle outwards as something
-- closes on you, and turns from green through yellow to red on the way.
--
-- The scale is Aggro Gauge's, because it is the one that has been measured on
-- this server: red is the mob's aggro radius, yellow a five yard buffer past
-- it, green one more radius beyond that. Full red means something has pulled.

local ADDON, ns = ...
if not ns.API then return end

local API = ns.API

local COLORS = {
    safe    = { 0.20, 0.85, 0.30 },
    caution = { 1.00, 0.80, 0.10 },
    danger  = { 0.95, 0.20, 0.20 },
}

local gauge = CreateFrame("Frame", "WetworkGauge", UIParent)
gauge:Hide()
ns.gauge = gauge

gauge.track = gauge:CreateTexture(nil, "BACKGROUND")
gauge.track:SetAllPoints()
gauge.track:SetColorTexture(0, 0, 0, 0.45)

-- The same shell the buttons wear, drawn a pixel thin: at this height a
-- heavier border would be most of the line.
API.Skin(gauge, { noBackground = true, borderPx = 1 })

-- Two halves growing out of the middle, so the movement reads as "closing in"
-- rather than a bar filling left to right.
gauge.left = gauge:CreateTexture(nil, "ARTWORK")
gauge.left:SetPoint("RIGHT", gauge, "CENTER", 0, 0)
gauge.right = gauge:CreateTexture(nil, "ARTWORK")
gauge.right:SetPoint("LEFT", gauge, "CENTER", 0, 0)

-- A tick down the middle, so an empty gauge still reads as a gauge.
gauge.pip = gauge:CreateTexture(nil, "OVERLAY")
gauge.pip:SetSize(2, 1)
gauge.pip:SetPoint("CENTER")
gauge.pip:SetColorTexture(1, 1, 1, 0.35)

gauge.pulse = gauge:CreateAnimationGroup()
gauge.pulse:SetLooping("BOUNCE")
local fade = gauge.pulse:CreateAnimation("Alpha")
fade:SetFromAlpha(1)
fade:SetToAlpha(0.45)
fade:SetDuration(0.5)
fade:SetSmoothing("IN_OUT")

function ns.LayoutGauge(bar, size)
    -- Thickness is the player's, not a fraction of the button size: this is
    -- the one part of the bar they line up against other art by eye.
    local h = math.max(math.floor(ns.Get("gaugeH") or 6), 2)

    -- One number, measured from the top edge of the buttons: nothing is added
    -- behind it, so 0 really is flush with that edge. Up is positive. Going
    -- negative walks the line down over the icons, and far enough down it
    -- runs through the middle of them, which is a legitimate place to want
    -- it rather than a mistake to guard against.
    local y = ns.Get("gaugeY") or 0

    gauge:ClearAllPoints()
    gauge:SetSize(bar:GetWidth(), h)
    gauge:SetPoint("CENTER", bar, "TOP", 0, y)

    -- Over the icons it has to be the thing on top, or it is half hidden
    -- behind them; clear of them the level makes no difference.
    gauge:SetFrameStrata(bar:GetFrameStrata())
    gauge:SetFrameLevel(bar:GetFrameLevel() + 20)

    -- The fills sit inside the border rather than under it, and at two
    -- pixels there is no inside left to sit in.
    local inner = math.max(h - 2, 1)
    gauge.left:SetHeight(inner)
    gauge.right:SetHeight(inner)
    gauge.pip:SetHeight(inner)

    API.Skin(gauge, { noBackground = true, borderPx = 1 })
end

local function paint(state, fraction)
    local c = COLORS[state] or COLORS.safe
    local half = (gauge:GetWidth() - 2) / 2
    local w = math.max(half * fraction, 0)

    gauge.left:SetColorTexture(c[1], c[2], c[3], 0.95)
    gauge.right:SetColorTexture(c[1], c[2], c[3], 0.95)
    gauge.left:SetWidth(math.max(w, 0.01))
    gauge.right:SetWidth(math.max(w, 0.01))
    gauge.left:SetShown(w > 0.05)
    gauge.right:SetShown(w > 0.05)
end

function ns.UpdateGauge()
    if not ns.Get("gauge") or not ns.IsRogue() then
        gauge:Hide()
        if gauge.pulse:IsPlaying() then gauge.pulse:Stop() end
        return
    end

    local info = ns.worstInfo

    -- Something has hold of you: the whole line, red, no pulsing. Pulsing is
    -- for "this is getting worse"; by now it already has.
    if ns.anyPulled then
        gauge:Show()
        paint("danger", 1)
        if gauge.pulse:IsPlaying() then gauge.pulse:Stop() end
        gauge:SetAlpha(1)
        return
    end

    if not info or info.tier <= 0 then
        if ns.Get("gaugeAlways") then
            gauge:Show()
            paint("safe", 0)
        else
            gauge:Hide()
        end
        if gauge.pulse:IsPlaying() then gauge.pulse:Stop() end
        gauge:SetAlpha(1)
        return
    end

    gauge:Show()
    paint(info.state, info.tier)

    -- The pulse starts where the colour does: inside the buffer.
    if info.state ~= "safe" then
        if not gauge.pulse:IsPlaying() then gauge.pulse:Play() end
    else
        if gauge.pulse:IsPlaying() then
            gauge.pulse:Stop()
            gauge:SetAlpha(1)
        end
    end
end

gauge:SetScript("OnEnter", function(self)
    local info = ns.worstInfo
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Wetwork threat line", 1, 1, 1)
    if ns.anyPulled then
        GameTooltip:AddLine("Something has pulled.", 0.95, 0.2, 0.2)
    elseif info then
        GameTooltip:AddLine(string.format("%s: %s%.0f yd, pulls at ~%.0f",
            info.name or "?", info.pinned and "" or "about ",
            info.d or 0, info.radius or 0), 0.7, 0.7, 0.7)
    else
        GameTooltip:AddLine("Nothing near enough to worry about.", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end)
gauge:SetScript("OnLeave", function() GameTooltip:Hide() end)

local driver, since = CreateFrame("Frame"), 0
driver:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.1 then return end
    since = 0
    pcall(ns.UpdateGauge)
end)
