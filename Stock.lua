-- Wetwork - Stock
-- A compact read-only window: what the bags hold, and what those reagents
-- would turn into. It changes nothing and buys nothing. Each section folds
-- away, and what is folded is remembered per character.

local ADDON, ns = ...
if not ns.API then return end

local API, me = ns.API, ns.me

local ROW, PAD, W = 18, 12, 268
local HEAD = 16

-- The two number columns, as offsets from a row's right edge. Everything that
-- shows a number anchors to these and nothing anchors to anything else, so a
-- heading and the figures under it cannot drift apart when the digits change.
local COL_B = 0      -- "can make" / "in bags" / "blunt"
local COL_A = -62    -- "have" / "edge"
local NAME_END = -94 -- names stop short of the first column
local PAIR_ICON = -40

local win = CreateFrame("Frame", "WetworkStock", UIParent)
win:SetSize(W, 120)
win:SetPoint("CENTER", UIParent, "CENTER", 240, 0)
win:SetFrameStrata("MEDIUM")
win:Hide()
API.Skin(win, { window = true })
ns.stockWindow = win

local title = API.Text(win, "body", "LEFT")
title:SetPoint("TOPLEFT", PAD, -10)
title:SetText("|cff6ad48fWet|rwork")

local close = API.Button(win, "x", 18)
close:SetWidth(20)
close:SetPoint("TOPRIGHT", -8, -8)
close:SetScript("OnClick", function() win:Hide() end)

-- Header, right to left: close, lock, settings, bench.
local lock = API.Button(win, "", 18)
lock:SetWidth(24)
lock:SetPoint("RIGHT", close, "LEFT", -4, 0)

lock.icon = lock:CreateTexture(nil, "ARTWORK")
-- Blizzard's padlock art is a small shape in a mostly empty square, so it has
-- to be cropped before it is worth looking at. Cropped and filling the button,
-- the shackle is readable at a glance.
lock.icon:SetSize(16, 16)
lock.icon:SetPoint("CENTER", 0, 0)
lock.icon:SetTexCoord(0.2, 0.8, 0.2, 0.8)
-- Desaturated and tinted white in both states: the padlock's own art is gold,
-- and a colour change would read as a warning rather than a state. Only the
-- shackle moves.
lock.icon:SetDesaturated(true)
lock.icon:SetVertexColor(1, 1, 1)

local function paintLock()
    lock.icon:SetTexture(ns.Locked()
        and "Interface\\Buttons\\LockButton-Locked-Up"
        or "Interface\\Buttons\\LockButton-Unlocked-Up")
end

lock:SetScript("OnClick", function()
    ns.SetLocked(not ns.Locked())
    paintLock()
end)
lock:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if ns.Locked() then
        GameTooltip:AddLine("Locked", 1, 1, 1)
        GameTooltip:AddLine("Click to unlock, then drag this window by its"
            .. " top, or the bar by its middle button.", 0.6, 0.6, 0.6, true)
    else
        GameTooltip:AddLine("Unlocked", 1, 1, 1)
        GameTooltip:AddLine("Drag this window by its top, or the bar by its"
            .. " middle button. Click to lock them again.", 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end)
lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
ns.lockButton = lock
ns.PaintLock = paintLock

local settings = API.Button(win, "Settings", 18)
settings:SetWidth(62)
settings:SetPoint("RIGHT", lock, "LEFT", -4, 0)
settings:SetScript("OnClick", function() ns.ToggleSettings() end)

-- A strip across the top is the window's handle, so dragging cannot be
-- confused with clicking a row.
local handle = CreateFrame("Frame", nil, win)
handle:SetPoint("TOPLEFT", 0, 0)
handle:SetPoint("TOPRIGHT", 0, 0)
handle:SetHeight(28)
handle:EnableMouse(true)
ns.MakeDraggable(win, handle, "stock")

-- The skin goes on a shell behind the button, never on the button itself:
-- skinning a secure button can replace its OnClick, and the protected action
-- then does nothing while the button still lights up and shows its tooltip.
-- This is the same trap the coating buttons fell into.
local benchShell = CreateFrame("Frame", nil, win)
benchShell:EnableMouse(false)

local bench = CreateFrame("Button", "WetworkBenchButton", win,
    "SecureActionButtonTemplate")
bench:SetSize(52, 18)
bench:SetPoint("RIGHT", settings, "LEFT", -4, 0)
bench:RegisterForClicks("AnyUp", "AnyDown")
bench:SetAttribute("useOnKeyDown", false)
bench:Hide()

benchShell:SetAllPoints(bench)
benchShell:Hide()
API.Skin(benchShell, { noBackground = true })

-- The drag handle is a 28px strip across the top of the window and the header
-- buttons sit inside it, so the button has to be lifted above the handle or
-- the strip takes every click: no highlight on hover, no click, nothing.
-- API.Button does this for the buttons beside it; a raw frame does not.
local headerLevel = win:GetFrameLevel() + 10
bench:SetFrameLevel(headerLevel)
benchShell:SetFrameLevel(headerLevel - 1)
handle:SetFrameLevel(win:GetFrameLevel() + 1)

-- The skin lives on the shell now, and the highlight went with it, so the
-- button gets its own: an outline, not a filled block, to match the buttons
-- beside it. Textures in the HIGHLIGHT layer are drawn only while the mouse
-- is over the button, so four thin ones make a border that behaves itself.
local function highlightEdge(point, otherPoint, horizontal)
    local t = bench:CreateTexture(nil, "HIGHLIGHT")
    local r, g, b = 1, 0.82, 0
    if API.Accent then
        local ok, ar, ag, ab = pcall(API.Accent)
        if ok and ar then r, g, b = ar, ag, ab end
    end
    t:SetColorTexture(r, g, b, 0.9)
    t:SetPoint(point)
    t:SetPoint(otherPoint)
    if horizontal then t:SetHeight(1) else t:SetWidth(1) end
    return t
end

highlightEdge("TOPLEFT", "TOPRIGHT", true)
highlightEdge("BOTTOMLEFT", "BOTTOMRIGHT", true)
highlightEdge("TOPLEFT", "BOTTOMLEFT", false)
highlightEdge("TOPRIGHT", "BOTTOMRIGHT", false)

bench.label = API.Text(bench, "small", "CENTER")
bench.label:SetPoint("CENTER")
bench.label:SetText("Bench")

bench:SetScript("OnEnter", function(self)
    if not self.spellID then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetSpellByID(self.spellID)
    GameTooltip:Show()
end)
bench:SetScript("OnLeave", function() GameTooltip:Hide() end)
ns.benchButton = bench

-- A second click puts the bench away. The attribute is cleared before the
-- secure handler runs, so that click casts nothing; PostClick arms it again.
bench:SetScript("PreClick", function(self, _, down)
    if down then return end
    local open = ns.CraftWindow and ns.CraftWindow()
    if not open then return end
    self.suppressed = true
    if not InCombatLockdown() then self:SetAttribute("type1", nil) end
    if HideUIPanel then HideUIPanel(open) else open:Hide() end
end)

bench:SetScript("PostClick", function(self, _, down)
    if down or not self.suppressed then return end
    self.suppressed = nil
    if InCombatLockdown() then return end
    if self.spellName then
        self:SetAttribute("type1", "macro")
    elseif self.spellID then
        self:SetAttribute("type1", "spell")
    end
end)

---------------------------------------------------------------------------
-- /ww bench - what the button is actually doing
---------------------------------------------------------------------------
-- Three guesses at this have been wrong, so this reports rather than fixes:
-- whether the click reaches the button, what it is armed with, whether the
-- spell is really learned, and whether the client refused the action.
local blocked = CreateFrame("Frame")
blocked.hits = {}
blocked:SetScript("OnEvent", function(_, event, who, what)
    if who == ADDON or who == "DaylightWetwork" then
        blocked.hits[#blocked.hits + 1] = event .. " " .. tostring(what)
    end
end)

local function watchBlocks()
    blocked.hits = {}
    blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
    blocked:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

bench:HookScript("OnClick", function(_, button, down)
    if bench.watching then
        print("|cff6ad48fWetwork|r bench: OnClick fired ("
            .. tostring(button) .. ", down=" .. tostring(down) .. ")")
    end
end)

-- OnClick may not fire on a secure button, so the mouse is watched too: this
-- one says whether the click physically lands on the button at all.
bench:HookScript("OnMouseDown", function()
    if bench.watching then
        print("|cff6ad48fWetwork|r bench: the mouse reached the button")
    end
end)

function ns.BenchReport()
    if ns.ResolveSpells then ns.ResolveSpells() end
    local id, name = ns.spellIDs.craft, ns.spellIDs.craftName

    print("|cff6ad48fWetwork|r bench report:")
    print("  resolved name: " .. tostring(name))
    print("  resolved id:   " .. tostring(id))
    if id and IsSpellKnown then
        print("  IsSpellKnown:  " .. tostring(select(1, pcall(IsSpellKnown, id))
            and tostring(IsSpellKnown(id)) or "call failed"))
    end
    print("  shown: " .. tostring(bench:IsShown())
        .. "   mouse: " .. tostring(bench:IsMouseEnabled())
        .. "   protected: " .. tostring(bench:IsProtected()))
    print("  levels - bench " .. bench:GetFrameLevel()
        .. ", handle " .. handle:GetFrameLevel()
        .. ", window " .. win:GetFrameLevel())
    print("  type1: " .. tostring(bench:GetAttribute("type1"))
        .. "   spell1: " .. tostring(bench:GetAttribute("spell1"))
        .. "   macrotext1: " .. tostring(bench:GetAttribute("macrotext1")))
    print("  useOnKeyDown: " .. tostring(bench:GetAttribute("useOnKeyDown")))
    print("  in combat: " .. tostring(InCombatLockdown()))

    -- Everything in the book with "poison" in it, so a renamed skill shows up.
    if ns.WalkSpellbook then
        local _, order = ns.WalkSpellbook()
        print("  spellbook has " .. #order .. " entries; poison-ish ones:")
        local found = 0
        for _, e in ipairs(order) do
            if string.find(string.lower(e.name), "poison", 1, true) then
                found = found + 1
                print("    " .. e.name .. " (" .. tostring(e.id or "?") .. ")"
                    .. (e.passive and " [passive]" or ""))
            end
        end
        if found == 0 then print("    none - the book has no poison spell at all") end
    end

    -- The watch is a diagnostic, not a mode: it stops on its own so a player
    -- who ran this once is not told about every click from now on.
    bench.watching = true
    if not bench.watchTimer then
        bench.watchTimer = CreateFrame("Frame")
        bench.watchTimer:SetScript("OnUpdate", function(self, elapsed)
            self.left = (self.left or 0) - elapsed
            if self.left <= 0 then
                bench.watching = nil
                blocked:UnregisterAllEvents()
                self:Hide()
            end
        end)
    end
    bench.watchTimer.left = 20
    bench.watchTimer:Show()
    watchBlocks()
    print("  |cffffd100Now click Bench.|r Then run /ww bench again.")
    print("  Also try typing this in chat: /cast " .. tostring(name))

    if #blocked.hits > 0 then
        print("  the client refused these since last time:")
        for _, h in ipairs(blocked.hits) do print("    " .. h) end
    end
end

function ns.ArmBench()
    ns.WhenSafe(function()
        if ns.ResolveSpells then ns.ResolveSpells() end
        local id = ns.spellIDs and ns.spellIDs.craft
        local name = ns.spellIDs and ns.spellIDs.craftName
        bench.spellID, bench.spellName = id, name

        -- By name through a macro, not by id through the spell attribute:
        -- the id form is what was not firing, and every other button in the
        -- addon already casts this way.
        -- /cast resolves a name against the character's own spellbook, which
        -- is the one lookup that cannot pick up the retail spell of the same
        -- name. The id is kept only when it looks like a real spell id: the
        -- number the book hands back here is an action id, not a castable one.
        if name then
            bench:SetAttribute("type1", "macro")
            bench:SetAttribute("macrotext1", "/cast " .. name)
            bench:Show()
            benchShell:Show()
        elseif id and id < 300000 then
            bench:SetAttribute("type1", "spell")
            bench:SetAttribute("spell1", id)
            bench:SetAttribute("macrotext1", nil)
            bench:Show()
            benchShell:Show()
        else
            bench:SetAttribute("type1", nil)
            bench:SetAttribute("spell1", nil)
            bench:SetAttribute("macrotext1", nil)
            bench:Hide()
            benchShell:Hide()
        end
    end)
end

---------------------------------------------------------------------------
-- What is folded away
---------------------------------------------------------------------------
local function panels()
    WetworkPanels = WetworkPanels or {}
    return WetworkPanels
end

local function isShut(key) return panels()[key] and true or false end

local function toggle(key)
    panels()[key] = not panels()[key]
    ns.RefreshStock()
end

---------------------------------------------------------------------------
-- Pools
---------------------------------------------------------------------------
local GREEN = { 0.42, 0.83, 0.56 }
local LOW   = { 0.95, 0.40, 0.30 }
local GREY  = { 0.45, 0.45, 0.45 }
local WHITE = { 0.85, 0.85, 0.85 }

local function paint(fs, text, colour)
    fs:SetText(text)
    fs:SetTextColor(colour[1], colour[2], colour[3])
end

local rows, heads = {}, {}

local function row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Frame", nil, win)
    r:SetSize(W - PAD * 2, ROW)

    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW - 3, ROW - 3)
    r.icon:SetPoint("LEFT")
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    r.right = API.Text(r, "small", "RIGHT")
    r.right:SetPoint("RIGHT", r, "RIGHT", COL_B, 0)

    r.mid = API.Text(r, "small", "RIGHT")
    r.mid:SetPoint("RIGHT", r, "RIGHT", COL_A, 0)

    r.name = API.Text(r, "small", "LEFT")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", r, "RIGHT", NAME_END, 0)
    r.name:SetWordWrap(false)

    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.itemID)
        if self.recipeFor then
            local recipe = ns.RECIPES[self.recipeFor]
            if recipe then
                GameTooltip:AddLine(" ")
                local per = ns.YIELD[self.recipeFor] or 1
                GameTooltip:AddLine(per > 1
                    and ("Each craft makes " .. per .. ", and costs:")
                    or "Each one costs:", 1, 1, 1)
                for reagentID, need in pairs(recipe) do
                    local have = ns.Have(reagentID)
                    local ok = have >= need
                    GameTooltip:AddDoubleLine(
                        need .. "x " .. (ns.REAGENT_NAME[reagentID] or reagentID),
                        have, 0.8, 0.8, 0.8,
                        ok and 0.42 or 0.95, ok and 0.83 or 0.4, ok and 0.56 or 0.3)
                end
            end
            if self.blocker then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Short on: "
                    .. (ns.REAGENT_NAME[self.blocker] or self.blocker), 0.95, 0.4, 0.3)
            end
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)

    rows[i] = r
    return r
end

-- A grade of stone: the edged one and the blunt one side by side.
local prows = {}
local function pairRow(i)
    if prows[i] then return prows[i] end
    local r = CreateFrame("Frame", nil, win)
    r:SetSize(W - PAD * 2, ROW)

    local function chip(anchorTo, dx)
        local b = CreateFrame("Button", nil, r)
        b:SetSize(ROW - 3, ROW - 3)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.itemID)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end

    r.a = chip()
    r.a:SetPoint("LEFT")

    r.aCount = API.Text(r, "small", "RIGHT")
    r.aCount:SetPoint("RIGHT", r, "RIGHT", COL_A, 0)

    r.b = chip()
    r.b:SetPoint("RIGHT", r, "RIGHT", PAIR_ICON, 0)

    r.bCount = API.Text(r, "small", "RIGHT")
    r.bCount:SetPoint("RIGHT", r, "RIGHT", COL_B, 0)

    r.name = API.Text(r, "small", "LEFT")
    r.name:SetPoint("LEFT", r.a, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", r, "RIGHT", NAME_END, 0)
    r.name:SetWordWrap(false)

    prows[i] = r
    return r
end

-- A line you can click, used for "show the lower grades".
local links = {}
local function link(i)
    if links[i] then return links[i] end
    local b = CreateFrame("Button", nil, win)
    b:SetSize(W - PAD * 2, ROW - 2)
    b.label = API.Text(b, "tiny", "LEFT")
    b.label:SetPoint("LEFT", ROW + 3, 0)
    b:SetScript("OnEnter", function(self) self.label:SetTextColor(0.8, 0.8, 0.8) end)
    b:SetScript("OnLeave", function(self) self.label:SetTextColor(0.5, 0.5, 0.5) end)
    links[i] = b
    return b
end

local function head(i)
    if heads[i] then return heads[i] end
    local h = CreateFrame("Button", nil, win)
    h:SetSize(W - PAD * 2, HEAD)
    h.label = API.Text(h, "tiny", "LEFT")
    h.label:SetPoint("LEFT")
    h.colA = API.Text(h, "tiny", "RIGHT")
    h.colA:SetPoint("RIGHT", h, "RIGHT", COL_A, 0)
    h.colB = API.Text(h, "tiny", "RIGHT")
    h.colB:SetPoint("RIGHT", h, "RIGHT", COL_B, 0)
    h:SetScript("OnClick", function(self) toggle(self.key) end)
    h:SetScript("OnEnter", function(self)
        self.label:SetTextColor(1, 0.9, 0.5)
        if self.desc then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.plain or "", 1, 1, 1)
            GameTooltip:AddLine(self.desc, 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end
    end)
    h:SetScript("OnLeave", function(self)
        self.label:SetTextColor(0.85, 0.72, 0.36)
        GameTooltip:Hide()
    end)
    heads[i] = h
    return h
end

---------------------------------------------------------------------------
-- Fill
---------------------------------------------------------------------------
function ns.RefreshStock()
    if not win:IsShown() then return end

    local y, usedRows, usedHeads = -34, 0, 0

    -- Draws a heading and says whether its rows should follow.
    local function section(key, label, colA, colB, desc)
        usedHeads = usedHeads + 1
        local h = head(usedHeads)
        h.key, h.plain, h.desc = key, label, desc
        local shut = isShut(key)
        h.label:SetText((shut and "|cff888888+|r  " or "|cff888888-|r  ") .. label)
        h.label:SetTextColor(0.85, 0.72, 0.36)
        h.colA:SetText(shut and "" or (colA or ""))
        h.colA:SetTextColor(0.5, 0.5, 0.5)
        h.colB:SetText(shut and "" or (colB or ""))
        h.colB:SetTextColor(0.5, 0.5, 0.5)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
        h:Show()
        y = y - HEAD
        return not shut
    end

    local function line(id, name, midText, midColour, rightText, rightColour, opts)
        opts = opts or {}
        usedRows = usedRows + 1
        local r = row(usedRows)
        r.itemID = id
        r.recipeFor = opts.recipeFor
        r.blocker = opts.blocker
        if id then
            r.icon:SetTexture(ns.IconFor(id))
            r.icon:SetDesaturated(opts.dim and true or false)
        else
            r.icon:SetTexture(nil)
        end
        paint(r.name, name, opts.dim and GREY or WHITE)
        paint(r.mid, midText or "", midColour or WHITE)
        paint(r.right, rightText or "", rightColour or WHITE)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
        r:Show()
        y = y - ROW
    end

    -- Poisons: what you hold, and what the bags could still make.
    if section("poisons", "Poisons", "have", "can make") then
        for _, fam in ipairs(ns.CATALOG.poison) do
            local id = ns.BestCraftable(fam)
            local can, blocker = ns.CanMake(id)
            local have = ns.Have(id)
            line(id, ns.NameFor(id),
                tostring(have), have > 0 and WHITE or GREY,
                tostring(can or 0), (can or 0) > 0 and GREEN or GREY,
                { recipeFor = id, blocker = (can == 0) and blocker or nil,
                  dim = (have == 0 and (can or 0) == 0) })
        end
    end

    -- Stones, best first, as pairs: edged stone then blunt stone of the same
    -- grade. The lower grades fold away, since nobody carries Rough at 60.
    local usedPairs, usedLinks = 0, 0

    local function stonePair(grade)
        usedPairs = usedPairs + 1
        local r = pairRow(usedPairs)
        local haveA, haveB = ns.Have(grade.sharp), ns.Have(grade.weight)

        r.a.itemID = grade.sharp
        r.a.tex:SetTexture(ns.IconFor(grade.sharp))
        r.a.tex:SetDesaturated(haveA == 0)
        r.a:SetAlpha(haveA > 0 and 1 or 0.4)
        paint(r.aCount, tostring(haveA), haveA > 0 and WHITE or GREY)

        r.b.itemID = grade.weight
        r.b.tex:SetTexture(ns.IconFor(grade.weight))
        r.b.tex:SetDesaturated(haveB == 0)
        r.b:SetAlpha(haveB > 0 and 1 or 0.4)
        paint(r.bCount, tostring(haveB), haveB > 0 and WHITE or GREY)

        paint(r.name, grade.label, (haveA > 0 or haveB > 0) and WHITE or GREY)

        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
        r:Show()
        y = y - ROW
    end

    y = y - 4
    if section("stones", "Stones", "edge", "blunt",
        "Every grade of sharpening stone and weightstone. The two columns are the edged stone and its blunt twin of the same grade.") then

        local showLow = panels().stonesLow
        local shown = showLow and #ns.STONE_GRADES or ns.STONE_TOP
        for i = 1, shown do stonePair(ns.STONE_GRADES[i]) end

        local hidden = #ns.STONE_GRADES - ns.STONE_TOP
        if hidden > 0 then
            usedLinks = usedLinks + 1
            local l = link(usedLinks)
            l.label:SetText(showLow and "hide the lower grades"
                or ("show " .. hidden .. " lower grades"))
            l.label:SetTextColor(0.5, 0.5, 0.5)
            l:SetScript("OnClick", function()
                panels().stonesLow = not panels().stonesLow
                ns.RefreshStock()
            end)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
            l:Show()
            y = y - ROW
        end

        -- The odd ones out go last: they have no blunt twin, so they break the
        -- two-column rhythm, and they are the ones you buy rather than grind
        -- through in order.
        for _, id in ipairs(ns.STONE_SPECIAL) do
            local have = ns.Have(id)
            line(id, ns.NameFor(id), "", WHITE,
                tostring(have), have > 0 and WHITE or GREY, { dim = have == 0 })
        end
    end

    -- Blind, Vanish, energy and locks.
    y = y - 4
    if section("tools", "Tools", "have", "can make") then
        for _, tool in ipairs(ns.TOOLS) do
            local have = ns.Have(tool.id)
            local can, blocker = ns.CanMake(tool.id)
            local midText, midColour
            if tool.single then
                midText = have > 0 and "yes" or "no"
                midColour = have > 0 and GREEN or LOW
            else
                midText = tostring(have)
                midColour = have > 0 and WHITE or GREY
            end
            line(tool.id, tool.name, midText, midColour,
                tool.craftable and tostring(can or 0) or (tool.note or "-"),
                tool.craftable and ((can or 0) > 0 and GREEN or GREY) or GREY,
                { recipeFor = tool.craftable and tool.id or nil,
                  blocker = (tool.craftable and can == 0) and blocker or nil,
                  dim = (have == 0 and (can or 0) == 0) })
        end
    end

    -- Reagents: the raw count, nothing clever.
    y = y - 4
    if section("reagents", "Reagents", nil, "in bags") then
        for _, reagent in ipairs(ns.REAGENTS) do
            local have = ns.Have(reagent.id)
            line(reagent.id, reagent.name, "", WHITE,
                tostring(have), have > 0 and WHITE or GREY,
                { dim = have == 0 })
        end
    end

    -- Unopened boxes: powders you have not unpacked yet.
    local boxIDs = {}
    for id in pairs(ns.junkboxes) do boxIDs[#boxIDs + 1] = id end
    table.sort(boxIDs)
    y = y - 4
    if section("boxes", "Junkboxes", nil, "unopened",
        "Lockboxes you have pickpocketed but not picked open yet. They are where Blinding Powder and Flash Powder come from, so these are powders you own but have not unpacked.") then
        if #boxIDs == 0 then
            line(nil, "none in your bags", "", GREY, "", GREY, { dim = true })
        end
        for _, id in ipairs(boxIDs) do
            local box = ns.junkboxes[id]
            line(id, box.name, "", WHITE, tostring(box.count), WHITE)
        end
    end

    for i = usedRows + 1, #rows do rows[i]:Hide() end
    for i = usedHeads + 1, #heads do heads[i]:Hide() end
    for i = (usedPairs or 0) + 1, #prows do prows[i]:Hide() end
    for i = (usedLinks or 0) + 1, #links do links[i]:Hide() end

    local note = win.note
    if not note then
        note = API.Text(win, "tiny", "LEFT")
        note:SetWidth(W - PAD * 2)
        note:SetWordWrap(true)
        win.note = note
    end
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y - 6)
    note:SetText("Each line assumes you spend every reagent on that one thing. Vials are shared.")
    note:SetTextColor(0.45, 0.45, 0.45)

    win:SetHeight(math.abs(y) + note:GetStringHeight() + 20)
    API.Skin(win, { window = true })
end

function ns.ToggleStock()
    if win:IsShown() then
        win:Hide()
        return
    end
    win:Show()
    ns.HoldPoint("stock", win)
    if ns.PaintLock then ns.PaintLock() end
    ns.ArmBench()
    ns.ScanBags()
    ns.RefreshStock()
end

ns.On("STOCK", function() ns.RefreshStock() end)

me.RegisterMover(win, "stock", "Wetwork stock", { "CENTER", UIParent, "CENTER", 240, 0 })

if me.RegisterFade then
    me.RegisterFade({
        key = "stock",
        frames = function() return { win } end,
        scope = "Wetwork",
        path = "stockFade",
    })
end
