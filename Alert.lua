-- Wetwork - Alert
-- The check you meant to do before the pull and didn't: a word when a fight
-- starts on a weapon that is bare, nearly out of time, or nearly out of
-- charges.
--
-- It speaks when combat opens and when you walk into an instance, because
-- those are the two moments the answer still changes anything. It stays quiet
-- the rest of the time: a reminder that arrives while you are stood in a city
-- is a reminder nobody reads.

local ADDON, ns = ...
if not ns.API then return end

-- Only once a fight, and not again for a while after: pulling three packs in
-- a row should not mean three warnings about the same empty dagger.
local QUIET = 20
local lastSpoke = 0

local function thresholds()
    return ns.Get("lowAt") or 0, ns.Get("lowCharges") or 0
end

-- What is wrong with one slot, or nil when nothing is.
local function fault(slot)
    local coat = ns.CoatingOn(slot.hand, slot.kind)
    if not coat then
        -- Nothing on the weapon is only worth saying when you could do
        -- something about it. With an empty bag it is not news.
        return ns.BestOwned(slot.kind) and "bare" or nil
    end

    local lowTime, lowCharges = thresholds()

    if coat.seconds and lowTime > 0 and coat.seconds <= lowTime then
        return "time"
    end

    -- Stones carry no charges, so a zero there means "not counted", not "out".
    if slot.kind == "poison" and coat.charges and lowCharges > 0
       and coat.charges > 0 and coat.charges <= lowCharges then
        return "charges"
    end

    return nil
end

local WORDS = {
    bare    = "bare",
    time    = "nearly out of time",
    charges = "nearly out of charges",
}

local function check(reason)
    if not ns.Get("pullWarn") or not ns.IsRogue() then return end

    local now = GetTime and GetTime() or 0
    if (now - lastSpoke) < QUIET then return end

    if ns.Get("pullWarnWhere") == "instances" then
        local inside = IsInInstance and IsInInstance()
        if not inside then return end
    end

    local faults = {}
    for _, slot in ipairs(ns.SLOTS) do
        -- A slot whose button is switched off is not something to nag about.
        local f = fault(slot)
        if f then
            faults[#faults + 1] = slot.label .. " " .. WORDS[f]
        end
    end

    if #faults == 0 then return end
    lastSpoke = now

    print("|cff6ad48fWetwork|r: " .. table.concat(faults, ", ") .. ".")

    if ns.Get("pullWarnSound") then
        -- The raid warning, not whichever tone the proximity alert uses:
        -- these two mean different things and should not sound alike.
        ns.PlayProxSound("warn")
    end

    -- The buttons say which, so the message does not have to be read closely.
    if ns.FlashLow then pcall(ns.FlashLow) end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        -- Zoning in: the weapons have not been read yet, so the check waits
        -- for the first sweep rather than reporting two bare weapons.
        if C_Timer and C_Timer.After then
            C_Timer.After(2, function() pcall(check, "zone") end)
        end
        return
    end
    pcall(check, "combat")
end)

-- Shared with the slash command, so /ww check answers the same question
-- without waiting for a fight.
function ns.CheckCoatings()
    local said = {}
    for _, slot in ipairs(ns.SLOTS) do
        local f = fault(slot)
        if f then said[#said + 1] = slot.label .. " " .. WORDS[f] end
    end
    if #said == 0 then
        print("|cff6ad48fWetwork|r: all four slots are good.")
    else
        print("|cff6ad48fWetwork|r: " .. table.concat(said, ", ") .. ".")
    end
end
