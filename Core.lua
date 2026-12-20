-- Wetwork - Core
-- Plugin registration, settings and the shared helpers every other file uses.

local ADDON, ns = ...

local DUI = DaylightUI
if not DUI then return end

ns.ADDON = ADDON

BINDING_HEADER_WETWORK = "Wetwork"

-- A CLICK binding is named by its whole binding string, which is not a valid
-- Lua identifier, so these go through the globals table.
_G["BINDING_NAME_CLICK WetworkButton2:LeftButton"] = "Apply main hand poison"
_G["BINDING_NAME_CLICK WetworkButton3:LeftButton"] = "Apply off hand poison"
_G["BINDING_NAME_CLICK WetworkButton1:LeftButton"] = "Apply main hand stone"
_G["BINDING_NAME_CLICK WetworkButton4:LeftButton"] = "Apply off hand stone"
_G["BINDING_NAME_CLICK WetworkBothButton:LeftButton"] = "Apply poison to both weapons"
_G["BINDING_NAME_CLICK WetworkBothStoneButton:LeftButton"] = "Apply stone to both weapons"
_G["BINDING_NAME_CLICK WetworkTea:LeftButton"] = "Drink Thistle Tea"
_G["BINDING_NAME_CLICK WetworkPickLock:LeftButton"] = "Pick Lock"
_G["BINDING_NAME_CLICK WetworkMidButton:LeftButton"] = "Open the stock window"

DUI:RegisterPlugin("Wetwork", {
    needs = { 1, 22 },
    icon  = "Interface\\AddOns\\DaylightWetwork\\icon",
    color = "6ad48f",
    short = "Wetwork",
    blurb = "Poisons and stones, on four buttons.",
})

local API = DUI.API
local me  = API.For("Wetwork")
ns.API, ns.me = API, me

---------------------------------------------------------------------------
-- Settings. Everything the player can change lives in the Daylight profile;
-- only the "what did I pick last" state is ours (see WetworkChoices).
---------------------------------------------------------------------------
ns.DEFAULTS = {
    size      = 36,     -- button edge, pixels
    spacing   = 4,      -- gap between the two buttons of one hand
    handGap   = 10,     -- the whole split between the hands, divider included
    swapHands = false,  -- false: main hand on the left
    timerBar  = true,   -- the time-left bar under each button
    charges   = true,   -- the charge count inside the bar (poisons only)
    lowAt     = 300,    -- seconds left before the bar turns to the warning colour
    lowCharges = 20,    -- charges left before a poison counts as nearly gone
    fadeBare  = true,   -- fade a button with nothing on and nothing left
    flashLow  = true,   -- pulse a button whose coating is nearly gone
    fade      = { mode = "never" },  -- Daylight's fade, for the bar
    stockFade = { mode = "never" },  -- and for the stock window
    teaButton   = true,  -- Thistle Tea, at the left end
    pickButton  = true,  -- pick lock, at the right end
    everyRank = false,  -- flyout: every rank, not just the best one you carry

    pullWarn      = true,     -- say something when a fight opens on a bad weapon
    pullWarnWhere = "always", -- "always" or "instances"
    pullWarnSound = false,    -- a tone with it

    gauge       = false, -- the threat line above the bar
    gaugeAlways = false, -- keep it on screen even with nothing near
    gaugeY      = 8,     -- the line's height, from the top edge of the buttons:
                         -- up is positive, down crosses the buttons
    gaugeH      = 6,     -- how thick the line is, pixels
    proximity  = false, -- the closing-on-a-mob warning
    proxOnlyOOC = true, -- only while you are out of combat
    proxStealthRange = 6,     -- pull range while stealthed, before level difference
    proxWhenVisible  = true,  -- warn while stealth is down
    proxWhenStealthed = true, -- warn while stealthed
    proxSound   = "ping", -- which tone the warning uses
    proxBias    = 0,    -- yards added to the estimated pull range
}

DUI:RegisterModule("Wetwork", {
    plugin   = "Wetwork",
    label    = "Wetwork",
    defaults = ns.DEFAULTS,
})

function ns.Get(key)
    local v = API.GetSetting("Wetwork", key)
    if v == nil then return ns.DEFAULTS[key] end
    return v
end

---------------------------------------------------------------------------
-- The four slots. "hand" is the inventory slot the coating goes on,
-- "kind" is what the button applies.
---------------------------------------------------------------------------
ns.SLOTS = {
    { id = "mh_stone",  hand = 16, kind = "stone",  label = "Main hand stone"  },
    { id = "mh_poison", hand = 16, kind = "poison", label = "Main hand poison" },
    { id = "oh_poison", hand = 17, kind = "poison", label = "Off hand poison"  },
    { id = "oh_stone",  hand = 17, kind = "stone",  label = "Off hand stone"   },
}

---------------------------------------------------------------------------
-- Remembered picks, per character.
---------------------------------------------------------------------------
-- Picks are item IDs. A pick saved by an older build was a name: drop it
-- rather than feed a string to the button.
function ns.Choice(slotId)
    WetworkChoices = WetworkChoices or {}
    local v = WetworkChoices[slotId]
    if type(v) ~= "number" then return nil end
    return v
end

function ns.SetChoice(slotId, itemID)
    WetworkChoices = WetworkChoices or {}
    WetworkChoices[slotId] = itemID
end

---------------------------------------------------------------------------
-- Where the windows sit, and whether they can be dragged.
--
-- Daylight's own movers (/dui unlock) still work. A position saved by dragging
-- here is applied after those, so the last drag wins.
---------------------------------------------------------------------------
function ns.UIState()
    WetworkPanels = WetworkPanels or {}
    WetworkPanels.pos = WetworkPanels.pos or {}
    return WetworkPanels
end

function ns.Locked()
    local st = ns.UIState()
    if st.locked == nil then st.locked = true end
    return st.locked
end

function ns.SetLocked(v)
    ns.UIState().locked = v and true or false
    ns.Fire("LOCK")
end

function ns.SavePoint(key, frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    if not point then return end
    ns.UIState().pos[key] = {
        point = point, relPoint = relPoint,
        x = math.floor(x + 0.5), y = math.floor(y + 0.5),
    }
end

function ns.RestorePoint(key, frame)
    local p = ns.UIState().pos[key]
    if not p then return false end
    frame:ClearAllPoints()
    frame:SetPoint(p.point, UIParent, p.relPoint or p.point, p.x, p.y)
    return true
end

-- Daylight's movers put their own saved spot on a frame at login, and they do
-- it after this addon has loaded. Restoring once is therefore not enough: the
-- mover lands afterwards and the window jumps back. Re-applying a few times
-- over the first couple of seconds lets ours be the one that sticks, without
-- having to guess exactly when the mover runs.
function ns.HoldPoint(key, frame)
    if not ns.UIState().pos[key] then return end
    ns.RestorePoint(key, frame)
    if not C_Timer or not C_Timer.After then return end
    for _, delay in ipairs({ 0, 0.2, 0.5, 1, 2 }) do
        C_Timer.After(delay, function()
            if not frame.beingDragged then ns.RestorePoint(key, frame) end
        end)
    end
end

-- Turns a frame into something you can drag by a handle of your choosing.
function ns.MakeDraggable(frame, handle, key)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if ns.Locked() then return end
        frame:StartMoving()
        frame.beingDragged = true
    end)
    handle:SetScript("OnDragStop", function()
        if not frame.beingDragged then return end
        frame:StopMovingOrSizing()
        frame.beingDragged = nil
        ns.SavePoint(key, frame)
    end)
end

---------------------------------------------------------------------------
-- Small shared helpers.
---------------------------------------------------------------------------
local issecret = issecretvalue or function() return false end
ns.IsSecret = issecret

-- Nothing read in a fight can be trusted blindly: a secret value is simply
-- "we don't know", never a number to compare against.
function ns.Plain(v)
    if v == nil or issecret(v) then return nil end
    return v
end

function ns.Clock(seconds)
    if not seconds or seconds < 0 then return "" end
    if seconds >= 3600 then return string.format("%dh", math.floor(seconds / 3600 + 0.5)) end
    if seconds >= 60 then return string.format("%dm", math.floor(seconds / 60)) end
    return string.format("%ds", math.floor(seconds))
end

-- Opening our own settings page. The card is added to "Wetwork.main", but a
-- page id Daylight does not own gets rehomed onto a Settings page it makes in
-- our section, so that id is not necessarily openable. "plugin:<name>" is the
-- documented way in. Try each and believe only a window that actually opened.
function ns.OpenSettings()
    local API = ns.API
    local function shown()
        if API.IsOptionsShown then return API.IsOptionsShown() and true or false end
        return nil     -- this build cannot tell us
    end

    if API.OpenOptions then
        for _, page in ipairs({ "plugin:Wetwork", "Wetwork.main", "Wetwork" }) do
            local ok = pcall(API.OpenOptions, page)
            local up = shown()
            if ok and up ~= false then return true end
        end
    end

    print("|cff6ad48fWetwork|r: could not open the options window from here.")
    print("  Open Daylight UI's options and look under Plugins for Wetwork.")
    return false
end

-- The same button closes it again. Open on somebody else's page, it jumps to
-- Wetwork first: closing a window the player is reading would be rude.
function ns.ToggleSettings()
    local API = ns.API
    local panel = _G.DaylightUI and _G.DaylightUI.OptionsPanel

    if API.IsOptionsShown and API.IsOptionsShown() and panel then
        local page = panel.Current and panel.Current()
        local mine = type(page) == "string" and string.find(page, "Wetwork", 1, true)
        if mine and panel.Toggle then
            panel.Toggle()
            return false
        end
    end

    return ns.OpenSettings()
end

-- The poison bench, likewise: the window it opens is the one to close.
function ns.CraftWindow()
    for _, name in ipairs({ "CraftFrame", "TradeSkillFrame" }) do
        local f = _G[name]
        if f and f.IsShown and f:IsShown() then return f end
    end
    return nil
end

function ns.IsRogue()
    local _, class = UnitClass("player")
    return class == "ROGUE"
end

-- Attribute writes are refused in combat, so anything that touches a secure
-- button queues up here and runs the moment the fight ends.
local pending, waiter = {}, CreateFrame("Frame")
waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
waiter:SetScript("OnEvent", function()
    for i = 1, #pending do
        local fn = pending[i]
        pending[i] = nil
        pcall(fn)
    end
end)

function ns.WhenSafe(fn)
    if InCombatLockdown() then
        pending[#pending + 1] = fn
        return false
    end
    fn()
    return true
end

ns.callbacks = {}
function ns.On(event, fn)
    ns.callbacks[event] = ns.callbacks[event] or {}
    table.insert(ns.callbacks[event], fn)
end

function ns.Fire(event, ...)
    local list = ns.callbacks[event]
    if not list then return end
    for i = 1, #list do pcall(list[i], ...) end
end
