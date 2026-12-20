-- Wetwork - Flyout
-- Right click a button and you get one cell per family: the best rank you are
-- carrying, or the top rank of that family when you have run out. "Every rank"
-- in the settings opens it all up again.

local ADDON, ns = ...
if not ns.API then return end

local API = ns.API

local flyout = CreateFrame("Frame", "WetworkFlyout", UIParent)
flyout:SetFrameStrata("DIALOG")
flyout:Hide()
flyout:SetClampedToScreen(true)
flyout:EnableKeyboard(true)
flyout:SetPropagateKeyboardInput(true)
API.Skin(flyout, { window = true })

flyout:SetScript("OnKeyDown", function(self, key)
    if key == "ESCAPE" then
        self:SetPropagateKeyboardInput(false)
        self:Hide()
    else
        self:SetPropagateKeyboardInput(true)
    end
end)

-- One click opens it, the next click closes it, wherever that click lands.
-- A sheet over the screen under the flyout catches everything else.
local catcher = CreateFrame("Button", nil, UIParent)
catcher:SetAllPoints(UIParent)
catcher:SetFrameStrata("DIALOG")
catcher:SetFrameLevel(1)
catcher:RegisterForClicks("AnyUp")
catcher:Hide()
catcher:SetScript("OnClick", function() flyout:Hide() end)

flyout:SetFrameLevel(20)
flyout:SetScript("OnShow", function() catcher:Show() end)
flyout:SetScript("OnHide", function() catcher:Hide() end)

local title = API.Text(flyout, "small", "LEFT")
title:SetPoint("TOPLEFT", 12, -10)

local ICON, PAD, GAP = 32, 12, 5
local cells, labels = {}, {}

-- Each cell is a secure button of its own, so clicking one APPLIES that
-- coating there and then. Picking without applying was the whole problem: the
-- button would claim a poison that was not on the weapon.
local function cell(i)
    if cells[i] then return cells[i] end
    local c = CreateFrame("Button", "WetworkFlyoutCell" .. i, flyout,
        "SecureActionButtonTemplate")
    c:SetSize(ICON, ICON)
    c:RegisterForClicks("AnyUp", "AnyDown")
    c:SetAttribute("useOnKeyDown", false)

    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetAllPoints()
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.count = API.Text(c, "tiny", "LEFT")
    c.count:SetPoint("TOPLEFT", 2, -2)
    c.mark = c:CreateTexture(nil, "OVERLAY")
    c.mark:SetAllPoints()
    c.mark:SetColorTexture(0.42, 0.83, 0.56, 0.25)
    c.mark:Hide()
    API.Skin(c, { noBackground = true })

    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.itemID)
        if ns.Have(self.itemID) == 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("None in your bags", 1, 0.4, 0.4)
        end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- The secure half puts it on the weapon. This half remembers the choice
    -- and gets out of the way.
    c:SetScript("PostClick", function(self, click, down)
        if down then return end
        local button = flyout.button
        flyout:Hide()
        if not button or not self.itemID then return end

        ns.SetChoice(button.slot.id, self.itemID)
        ns.RefreshAttributes()
        ns.UpdateAll()

        if self.armed == false then
            print("|cff6ad48fWetwork|r: " .. ns.NameFor(self.itemID)
                .. " chosen. It goes on when you leave combat, or click the"
                .. " button itself.")
        end
    end)

    cells[i] = c
    return c
end

local function heading(i)
    if labels[i] then return labels[i] end
    labels[i] = API.Text(flyout, "tiny", "LEFT")
    return labels[i]
end

-- Stones always show every grade: Dense and Elemental are different tools, not
-- better and worse. Poisons collapse to one cell per family, side by side.
local function build(kind, slotId)
    local picked = ns.Choice(slotId)
    local everyRank = (kind == "stone") or ns.Get("everyRank")
    local used, headings = 0, 0
    local y, widest = -30, 0

    local hand = flyout.button and flyout.button.slot.hand or 16
    local locked = InCombatLockdown()

    local function place(id, x)
        used = used + 1
        local c = cell(used)
        local have = ns.Have(id)

        c.itemID = id

        -- Attributes cannot be written in combat, so a flyout opened mid-fight
        -- can only record the choice.
        if not locked then
            c:SetAttribute("type1", "macro")
            c:SetAttribute("macrotext1",
                string.format("/use item:%d\n/use %d", id, hand))
            c.armed = true
        else
            c.armed = false
        end
        c.icon:SetTexture(ns.IconFor(id))
        c.icon:SetDesaturated(have == 0)
        c:SetAlpha(have > 0 and 1 or 0.35)
        c.count:SetText(have > 0 and have or "")
        c.mark:SetShown(picked == id)

        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", flyout, "TOPLEFT", x, y)
        c:Show()
        return x + ICON + GAP
    end

    if not everyRank then
        -- one row, one cell per family, no headings
        local x = PAD
        for _, fam in ipairs(ns.CATALOG[kind]) do
            x = place((ns.TopRank(fam)), x)
        end
        widest = x
        y = y - ICON - 8
    else
        for _, fam in ipairs(ns.CATALOG[kind]) do
            headings = headings + 1
            local head = heading(headings)
            head:SetText(fam.label)
            head:SetTextColor(0.65, 0.65, 0.65)
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", flyout, "TOPLEFT", PAD, y)
            head:Show()
            y = y - 15

            local x = PAD
            for _, entry in ipairs(fam.ranks) do
                x = place(entry[1], x)
            end
            widest = math.max(widest, x)
            y = y - ICON - 9
        end
    end

    for i = used + 1, #cells do cells[i]:Hide() end
    for i = headings + 1, #labels do labels[i]:Hide() end

    flyout:SetSize(math.max(widest + PAD - GAP, 170), math.abs(y) + 4)
    API.Skin(flyout, { window = true })
end

function ns.ToggleFlyout(button)
    if flyout:IsShown() and flyout.button == button then
        flyout:Hide()
        return
    end
    flyout.button = button
    title:SetText(button.slot.label)
    build(button.slot.kind, button.slot.id)

    flyout:ClearAllPoints()
    local _, y = button:GetCenter()
    if y and y > (UIParent:GetHeight() / 2) then
        flyout:SetPoint("TOP", button, "BOTTOM", 0, -6)
    else
        flyout:SetPoint("BOTTOM", button, "TOP", 0, 6)
    end
    flyout:Show()
end

ns.On("STOCK", function()
    if flyout:IsShown() and flyout.button then
        build(flyout.button.slot.kind, flyout.button.slot.id)
    end
end)
