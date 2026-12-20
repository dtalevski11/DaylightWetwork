-- Wetwork - Bar
-- Four buttons: [main stone][main poison]  [off poison][off stone].
-- Left click re-applies what you picked last. Right click opens the flyout.
--
-- On the icon: how many you are carrying (top left), charges left (top right).
-- Under the icon: the time left, centred, and nothing at all when the weapon
-- carries nothing.

local ADDON, ns = ...
if not ns.API then return end

local API, me = ns.API, ns.me
local Get = ns.Get

local bar = CreateFrame("Frame", "WetworkBar", UIParent)
bar:SetPoint("CENTER", UIParent, "CENTER", 0, -190)
bar:SetFrameStrata("MEDIUM")
ns.bar = bar

ns.buttons = {}

-- Made further down, once the bar exists, but named here: RefreshAttributes
-- can run before that point.
local both, bothStone

---------------------------------------------------------------------------
-- What a button applies
---------------------------------------------------------------------------
local function itemFor(slot)
    local picked = ns.Choice(slot.id)
    if picked and ns.Info(picked) then return picked end
    return ns.BestOwned(slot.kind)
end
ns.ItemFor = itemFor

-- Coating a weapon is a protected action, so this has to be a real secure
-- button, and the macro can only be rewritten out of combat.
local function applyAction(button, slot, id)
    -- Only the "1" attributes: a plain "type" would answer for every mouse
    -- button, which would make a right click apply instead of opening the
    -- picker. type2 is left unset on purpose, so right click does nothing
    -- secure and our own PostClick handles it.
    button:SetAttribute("type", nil)
    button:SetAttribute("macrotext", nil)
    button:SetAttribute("type2", nil)

    if not id then
        button:SetAttribute("type1", nil)
        button:SetAttribute("macrotext1", nil)
        return
    end

    button:SetAttribute("type1", "macro")
    button:SetAttribute("macrotext1",
        string.format("/use item:%d\n/use %d", id, slot.hand))
end

function ns.RefreshAttributes()
    ns.WhenSafe(function()
        for _, button in ipairs(ns.buttons) do
            applyAction(button, button.slot, itemFor(button.slot))
        end

        -- Both weapons in one press, poisons on one binding and stones on
        -- another. Mixing them would mean four applications from one key,
        -- which is more than one press should ever do.
        local function arm(button, aSlot, bSlot)
            if not button then return end
            local lines = {}
            local a, b = itemFor(aSlot), itemFor(bSlot)
            if a then
                lines[#lines + 1] = string.format("/use item:%d\n/use %d",
                    a, aSlot.hand)
            end
            if b then
                lines[#lines + 1] = string.format("/use item:%d\n/use %d",
                    b, bSlot.hand)
            end
            if #lines > 0 then
                button:SetAttribute("type1", "macro")
                button:SetAttribute("macrotext1", table.concat(lines, "\n"))
            else
                button:SetAttribute("type1", nil)
                button:SetAttribute("macrotext1", nil)
            end
        end

        arm(both, ns.SLOTS[2], ns.SLOTS[3])        -- poisons
        arm(bothStone, ns.SLOTS[1], ns.SLOTS[4])   -- stones
    end)
end

---------------------------------------------------------------------------
-- One button
---------------------------------------------------------------------------
local function makeButton(slot, index)
    -- The shell is its own frame sitting behind the button. Skinning the
    -- secure button directly can replace its OnClick, which quietly kills the
    -- protected action while every other part still behaves normally.
    local shell = CreateFrame("Frame", nil, bar)

    local b = CreateFrame("Button", "WetworkButton" .. index, bar,
        "SecureActionButtonTemplate")
    b.shell = shell
    b.slot = slot
    b.index = index
    -- Both halves of the click are registered and useOnKeyDown says which one
    -- acts. Register only one without it and the handler runs, finds nothing
    -- to do, and the click silently does nothing.
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- A slow pulse while a coating is nearly gone. It runs on the icon, so a
    -- faded button (nothing in the bags) still reads as faded underneath.
    b.flash = b.icon:CreateAnimationGroup()
    b.flash:SetLooping("BOUNCE")
    local pulse = b.flash:CreateAnimation("Alpha")
    pulse:SetFromAlpha(1)
    pulse:SetToAlpha(0.3)
    pulse:SetDuration(0.7)
    pulse:SetSmoothing("IN_OUT")

    -- how many are in the bags
    b.stock = API.Text(b, "tiny", "LEFT")
    b.stock:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)

    -- charges left on the weapon
    b.charges = API.Text(b, "tiny", "RIGHT")
    b.charges:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)

    -- time left, under the icon
    b.time = API.Text(bar, "tiny", "CENTER")

    -- PostClick runs after the secure handler, outside its call chain. Hooking
    -- OnClick instead taints it and the item use is dropped with no error.
    b:SetScript("PostClick", function(self, click, down)
        -- The button listens to both halves of a click, so this runs twice.
        -- Acting on the press and again on the release would open the picker
        -- and shut it in the same click.
        if down then return end
        if click == "RightButton" then ns.ToggleFlyout(self) end
    end)

    b:SetScript("OnEnter", function(self)
        local id = itemFor(self.slot)
        local coat = ns.CoatingOn(self.slot.hand, self.slot.kind)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if coat and coat.name then
            GameTooltip:AddLine("On the weapon: " .. coat.name, 0.42, 0.83, 0.56)
            if id and ns.NameFor(id) ~= coat.name then
                GameTooltip:AddLine("Next click applies: " .. ns.NameFor(id),
                    0.95, 0.82, 0.4)
            end
            GameTooltip:AddLine(" ")
        end
        if id then
            GameTooltip:SetHyperlink("item:" .. id)
            GameTooltip:AddLine(" ")
            local have = ns.Have(id)
            GameTooltip:AddLine(self.slot.label, 1, 1, 1)
            GameTooltip:AddLine(have > 0 and ("In bags: " .. have) or "None in bags",
                have > 0 and 0.7 or 1, have > 0 and 0.7 or 0.4, have > 0 and 0.7 or 0.4)
        else
            GameTooltip:AddLine(self.slot.label, 1, 1, 1)
            GameTooltip:AddLine("Nothing picked yet", 1, 0.4, 0.4)
        end
        GameTooltip:AddLine("Right click to pick another", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return b
end

for i, slot in ipairs(ns.SLOTS) do
    ns.buttons[i] = makeButton(slot, i)
end

-- The hamburger in the middle. Thin, so it reads as a divider between the two
-- hands rather than a seventh coating. The poison bench and the settings both
-- live inside the window it opens.
local stockButton = CreateFrame("Button", "WetworkMidButton", bar)
stockButton:RegisterForClicks("AnyUp")
API.Skin(stockButton, { noBackground = true })

for i = 1, 3 do
    local pip = stockButton:CreateTexture(nil, "ARTWORK")
    pip:SetSize(8, 2)
    pip:SetPoint("CENTER", stockButton, "CENTER", 0, (i - 2) * 5)
    pip:SetColorTexture(0.42, 0.83, 0.56, 0.9)
end

stockButton:SetScript("OnClick", function() ns.ToggleStock() end)
stockButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Wetwork", 1, 1, 1)
    GameTooltip:AddLine("Your bags, the poison bench and the settings.",
        0.6, 0.6, 0.6)
    if not ns.Locked() then
        GameTooltip:AddLine("Drag to move the bar.", 0.95, 0.82, 0.4)
    end
    GameTooltip:Show()
end)
stockButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
ns.stockButton = stockButton

-- The hamburger doubles as the bar's drag handle while things are unlocked.
-- It is the one part of the row that is not a coating, so grabbing it cannot
-- be confused with trying to apply something.
ns.MakeDraggable(bar, stockButton, "bar")

ns.BuildExtras(bar)

-- Both weapons in one press. Keybinding only: it has no place on the bar, but
-- it is the press you actually want before a pull.
both = CreateFrame("Button", "WetworkBothButton", bar,
    "SecureActionButtonTemplate")
both:SetSize(1, 1)
both:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
both:RegisterForClicks("AnyUp", "AnyDown")
both:SetAttribute("useOnKeyDown", false)
both:SetAlpha(0)
both:EnableMouse(false)
ns.bothButton = both

-- The same again for stones. Keybinding only, like its poison twin.
bothStone = CreateFrame("Button", "WetworkBothStoneButton", bar,
    "SecureActionButtonTemplate")
bothStone:SetSize(1, 1)
bothStone:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
bothStone:RegisterForClicks("AnyUp", "AnyDown")
bothStone:SetAttribute("useOnKeyDown", false)
bothStone:SetAlpha(0)
bothStone:EnableMouse(false)
ns.bothStoneButton = bothStone

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
-- The row reads from the middle out: tea in the centre, a poison either side
-- of it, then a stone either side of those, then the bench and the lockpick,
-- and a grip at each end. Anything switched off is simply left out, and what
-- remains stays balanced because it is still built as pairs.
function ns.Layout()
    ns.WhenSafe(function()
        local size    = Get("size")
        local spacing = Get("spacing")
        local handGap = math.max(Get("handGap"), 0)
        local lineH   = Get("timerBar") and 14 or 0

        local mhStone, mhPoison = ns.buttons[1], ns.buttons[2]
        local ohPoison, ohStone = ns.buttons[3], ns.buttons[4]
        if Get("swapHands") then
            mhStone, mhPoison, ohPoison, ohStone =
                ohStone, ohPoison, mhPoison, mhStone
        end

        local tea  = Get("teaButton") and ns.extras.tea
        local pick = Get("pickButton") and ns.extras.pick
        -- Always there: it is the divider between the hands, not a feature.
        local stock = stockButton

        local gripW = math.max(math.floor(size * 0.33), 10)
        local gripH = math.max(size * 0.7, 16)

        -- Six buttons around a divider: tea against the lockpick, stone
        -- against stone, poison against poison, hands split down the middle.
        local row = {}
        local function add(frame, w, gap, kind)
            if not frame then return end
            row[#row + 1] = { frame = frame, w = w, gap = gap, kind = kind }
        end

        add(tea, size, spacing, "extra")
        add(mhStone, size, spacing, "coat")
        -- The hand gap is the whole space between the two hands, with the
        -- divider sitting in the middle of it, so the slider widens the split
        -- rather than nudging one side.
        local halfGap = math.max(math.floor(handGap / 2), 2)
        add(mhPoison, size, halfGap, "coat")
        add(stock, gripW, halfGap, "grip")
        add(ohPoison, size, spacing, "coat")
        add(ohStone, size, spacing, "coat")
        add(pick, size, 0, "extra")

        -- Listing these in one table would truncate at the first nil, so each
        -- is hidden on its own. The shell is a separate frame parented to the
        -- bar rather than to the button, so it has to be hidden with it or it
        -- stays on screen as an empty square.
        local function park(f)
            if not f then return end
            f:Hide()
            if f.shell then f.shell:Hide() end
        end
        park(ns.extras.tea)
        park(ns.extras.craft)
        park(ns.extras.pick)
        park(stockButton)

        local x, total = 0, 0
        for i, item in ipairs(row) do
            total = total + item.w + ((i < #row) and item.gap or 0)
        end

        for i, item in ipairs(row) do
            local f = item.frame
            f:ClearAllPoints()

            if item.kind == "grip" then
                f:SetSize(item.w, gripH)
                f:SetPoint("CENTER", bar, "TOPLEFT", x + item.w / 2, -size / 2)
                API.Skin(f, { noBackground = true })
            else
                f:SetSize(size, size)
                f:SetPoint("TOPLEFT", bar, "TOPLEFT", x, 0)

                if f.shell then
                    f.shell:ClearAllPoints()
                    f.shell:SetAllPoints(f)
                    f.shell:SetFrameLevel(math.max(f:GetFrameLevel() - 1, 0))
                    f.shell:EnableMouse(false)
                    API.Skin(f.shell, { noBackground = true })
                    f.shell:Show()
                end

                if item.kind == "coat" then
                    f.time:ClearAllPoints()
                    f.time:SetPoint("TOP", f, "BOTTOM", 0, -2)
                    f.time:SetShown(Get("timerBar"))
                end
            end

            f:Show()
            x = x + item.w + item.gap
        end

        bar:SetSize(math.max(total, 1), size + lineH + 2)
        if ns.LayoutGauge then ns.LayoutGauge(bar, size) end
        ns.UpdateAll()
        if ns.UpdateExtras then ns.UpdateExtras() end
    end)
end

---------------------------------------------------------------------------
-- Paint
---------------------------------------------------------------------------
local LOW  = { 0.95, 0.40, 0.30 }
local GOOD = { 0.80, 0.80, 0.80 }

local function updateButton(b)
    local slot = b.slot
    local picked = itemFor(slot)
    local coat = ns.CoatingOn(slot.hand, slot.kind)

    -- The big icon is what is ON the weapon, never what you have merely chosen,
    -- and never what you started to apply and then called off.
    --
    -- The enchant itself carries an icon, which is the one thing here that
    -- cannot be wrong: it needs no name match and no tooltip read. Only when
    -- the client withholds it do we fall back to naming the coating, and then
    -- to whatever this button last legitimately showed. We never fall back to
    -- the pick while something is on the weapon: that is how a cancelled
    -- application ends up looking like a finished one.
    local onWeapon, texture
    if coat then
        if coat.name then
            local info = ns.InfoByName(coat.name)
            onWeapon = info and info.id or nil
        end
        texture = coat.icon
            or (onWeapon and ns.IconFor(onWeapon))
            or b.lastTexture
        b.lastTexture = texture
        b.lastOn = onWeapon or b.lastOn
    else
        b.lastTexture, b.lastOn = nil, nil
        texture = picked and ns.IconFor(picked)
    end

    b.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")

    -- Faded means nothing is on the weapon. The bags do not come into it: a
    -- bright button should mean the weapon is coated, and only that, so that
    -- the bar can be read at a glance without counting anything.
    local have = picked and ns.Have(picked) or 0
    local dim = Get("fadeBare") and not coat

    b.icon:SetDesaturated(dim and true or false)
    b:SetAlpha(dim and 0.45 or 1)
    b.stock:SetText(have > 0 and have or "")

    -- Charges: a poison thing. A stone never shows one. A poison dies by
    -- charges as often as by the clock, so they get their own low mark.
    -- Charges belong to poisons. A stone reports zero, which means "not
    -- counted" and never "run out", so a zero is not a warning and is not
    -- drawn. Guarded on the number as well as the slot, because a coating
    -- that lands in the wrong slot should still not invent a warning.
    local chargeMark = Get("lowCharges") or 0
    local counts = coat and slot.kind == "poison"
        and coat.charges and coat.charges > 0
    local lowCharge = counts and chargeMark > 0 and coat.charges <= chargeMark

    if counts and Get("charges") then
        b.charges:SetText(coat.charges)
        if lowCharge then
            b.charges:SetTextColor(LOW[1], LOW[2], LOW[3])
        else
            b.charges:SetTextColor(0.42, 0.83, 0.56)
        end
    else
        b.charges:SetText("")
    end

    local seconds = coat and coat.seconds
    local lowTime = seconds and seconds <= (Get("lowAt") or 300)

    if (lowTime or lowCharge) and Get("flashLow") then
        if not b.flash:IsPlaying() then b.flash:Play() end
    else
        if b.flash:IsPlaying() then
            b.flash:Stop()
            b.icon:SetAlpha(1)
        end
    end

    -- Time: only while something is actually on the weapon.
    if not Get("timerBar") or not coat then
        b.time:SetText("")
        return
    end

    if seconds then
        local c = lowTime and LOW or GOOD
        b.time:SetText(ns.Clock(seconds))
        b.time:SetTextColor(c[1], c[2], c[3])
    else
        -- A fight is hiding the number. Say it is on rather than invent a clock.
        b.time:SetText("on")
        b.time:SetTextColor(GOOD[1], GOOD[2], GOOD[3])
    end
end

function ns.UpdateAll()
    for _, b in ipairs(ns.buttons) do pcall(updateButton, b) end
end

ns.On("WEAPONS", ns.UpdateAll)
ns.On("STOCK", function()
    ns.RefreshAttributes()
    ns.UpdateAll()
end)

---------------------------------------------------------------------------
-- Start up
---------------------------------------------------------------------------
me.RegisterMover(bar, "bar", "Wetwork", { "CENTER", UIParent, "CENTER", 0, -190 },
    { page = "Wetwork.main", setting = "size" })

-- Follow Daylight's own fade, so the bar behaves like the rest of the UI
-- instead of sitting at full brightness while everything else dims.
if me.RegisterFade then
    me.RegisterFade({
        key = "bar",
        frames = function() return { bar } end,
        scope = "Wetwork",
        path = "fade",
    })
end

API.On("SettingChanged", function(scope)
    if scope == "Wetwork" then ns.Layout() end
end, "Wetwork")

API.On("StyleChanged", function() ns.Layout() end, "Wetwork")

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(_, event)
    bar:SetShown(ns.IsRogue())
    if not ns.IsRogue() then return end

    -- Zoning re-runs the movers, so the spot is claimed again each time. The
    -- rest of the setup only needs doing once.
    ns.HoldPoint("bar", bar)
    if event ~= "PLAYER_LOGIN" then return end

    ns.ScanBags()
    ns.ReadWeapons()
    ns.Layout()
    ns.RefreshAttributes()
    ns.ArmExtras()
end)
