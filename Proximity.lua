-- Wetwork - Proximity
-- A warning that quickens as you close on something that can pull you.
--
-- The client never hands out a hostile unit's distance. What it gives is a
-- ladder of yes/no range checks. Three things are stacked to get a real number
-- out of that:
--
--   1. A rung crossing is an exact fix. The moment the 28 yard check flips,
--      you are at 28.0 yards, not "somewhere under 28".
--   2. Between fixes, your own run speed bounds how far you can have closed.
--      The estimate walks in at full speed - the worst case - and the next
--      bracket pulls it straight again. A warning should err early.
--   3. When something does pull, the distance at that instant IS its aggro
--      radius. That is a free, exact sample, filed per creature, and it
--      replaces the level guess once a mob has taught us twice.

local ADDON, ns = ...
if not ns.API then return end

---------------------------------------------------------------------------
-- The ladder
---------------------------------------------------------------------------
local LADDER = {
    { yards = 30,    kind = "spell",    id = 1725, name = "Distract" },
    { yards = 30,    kind = "spell",    id = 2764, name = "Throw" },
    { yards = 28,    kind = "interact", index = 1 },
    { yards = 11.11, kind = "interact", index = 2 },
    { yards = 9.9,   kind = "interact", index = 3 },
    { yards = 5,     kind = "spell",    id = 1752, name = "Sinister Strike" },
}

local rungs = {}

local function spellInRange(rung, unit)
    if C_Spell and C_Spell.IsSpellInRange then
        local r = C_Spell.IsSpellInRange(rung.id, unit)
        if r ~= nil then return r == true or r == 1 end
    end
    if IsSpellInRange then
        local r = IsSpellInRange(rung.name, unit)
        if r ~= nil then return r == 1 end
    end
    return nil
end

local function interactInRange(rung, unit)
    if not CheckInteractDistance then return nil end
    local ok, r = pcall(CheckInteractDistance, unit, rung.index)
    if not ok or r == nil then return nil end
    return r and true or false
end

local function ask(rung, unit)
    if rung.kind == "spell" then return spellInRange(rung, unit) end
    return interactInRange(rung, unit)
end

local function buildLadder()
    wipe(rungs)
    for _, rung in ipairs(LADDER) do
        if ask(rung, "player") ~= nil then rungs[#rungs + 1] = rung end
    end
    table.sort(rungs, function(a, b) return a.yards > b.yards end)
end

local function bracket(unit)
    local near, far = 0, 100
    for _, rung in ipairs(rungs) do
        local inside = ask(rung, unit)
        if inside == true then
            if rung.yards < far then far = rung.yards end
        elseif inside == false then
            if rung.yards > near then near = rung.yards end
        end
    end
    return near, far
end

---------------------------------------------------------------------------
-- What a mob has taught us
---------------------------------------------------------------------------
local function creatureID(unit)
    local guid = UnitGUID(unit)
    if not guid then return nil end
    local id = select(6, strsplit("-", guid))
    return tonumber(id)
end

local function lore()
    WetworkLore = WetworkLore or {}
    return WetworkLore
end

local function stealthed()
    return (IsStealthed and IsStealthed()) and true or false
end
ns.Stealthed = stealthed

-- Stealth is learned separately. A mob that pulls at 21 yards in the open may
-- pull at 6 while you are stealthed, and averaging the two would be worse than either.
local function learned(unit)
    local id = creatureID(unit)
    if not id then return nil end
    local entry = lore()[id]
    if not entry then return nil end
    if stealthed() then
        if entry.sn and entry.sn >= 2 then return entry.sr, entry.sn end
        return nil
    end
    if entry.n and entry.n >= 2 then return entry.r, entry.n end
    return nil
end

-- One entry per creature that ever pulled you adds up over an account's life.
-- Keep the ones seen most recently; a mob you have not met in months is not
-- worth carrying forever.
local LORE_CAP = 600

local function pruneLore()
    local book = lore()
    local n = 0
    for _ in pairs(book) do n = n + 1 end
    if n <= LORE_CAP then return end

    local ids = {}
    for id, entry in pairs(book) do
        ids[#ids + 1] = { id = id, seen = entry.seen or 0 }
    end
    table.sort(ids, function(a, b) return a.seen > b.seen end)
    for i = LORE_CAP + 1, #ids do book[ids[i].id] = nil end
end

local function teach(unit, yards)
    local id = creatureID(unit)
    if not id or not yards or yards <= 0 or yards > 60 then return end
    local book = lore()
    local entry = book[id]
    if not entry then
        entry = {}
        book[id] = entry
    end

    -- A running mean, but the early samples count for more: the first few
    -- pulls say most of what there is to say about a mob.
    entry.seen = time and time() or GetTime()
    if stealthed() then
        entry.sn = (entry.sn or 0) + 1
        entry.sr = (entry.sr or yards)
            + (yards - (entry.sr or yards)) / math.min(entry.sn, 10)
    else
        entry.n = (entry.n or 0) + 1
        entry.r = (entry.r or yards)
            + (yards - (entry.r or yards)) / math.min(entry.n, 10)
    end
end

-- Level guess, used until a mob has taught us better.
local function guessRadius(unit)
    local mine = UnitLevel("player") or 1
    local theirs = UnitLevel(unit) or mine
    if theirs < 0 then theirs = mine + 3 end
    local diff = theirs - mine

    if stealthed() then
        -- Stealthed, a mob has to almost tread on you. Still a yard per level,
        -- because a higher level sees further through it.
        local base = ns.Get("proxStealthRange") or 6
        return math.max(1, math.min(25, base + diff))
    end

    -- 15 yards between equals, not Classic's 20: Aggro Gauge measured roughly
    -- 14.6 on this server, and it has far more samples than this addon does.
    return math.max(5, math.min(45, 15 + diff))
end

local function aggroRadius(unit)
    local r = learned(unit) or guessRadius(unit)
    return math.max(2, r + (ns.Get("proxBias") or 0))
end
ns.AggroRadius = aggroRadius

---------------------------------------------------------------------------
-- Tracking: one record per nameplate, carrying the running estimate
---------------------------------------------------------------------------
local track = {}

-- Only things that will come for you on their own. UnitCanAttack is true of a
-- neutral mob as well, which is why they were setting the warning off: you can
-- hit them, but they will not start it. Reaction 4 is neutral, 5 and up
-- friendly, 3 and below actually hostile.
local function watchable(unit)
    if not UnitExists(unit) then return false end
    if UnitIsPlayer(unit) then return false end
    if UnitIsDeadOrGhost(unit) or UnitIsDead(unit) then return false end
    if not UnitCanAttack("player", unit) then return false end

    local reaction = UnitReaction and UnitReaction(unit, "player")
    if reaction and reaction >= 4 then return false end
    return true
end

-- The estimate, best first:
--   a trilaterated fix, which is a real number,
--   otherwise a rung crossing, which is exact at that instant,
--   otherwise dead reckoning inside the band we know we are in.
local function estimate(unit, rec, dt)
    local near, far = bracket(unit)
    local crossed

    if rec.near ~= near or rec.far ~= far then
        if rec.far and far < rec.far then crossed = far
        elseif rec.near and near > rec.near then crossed = near
        end
        rec.near, rec.far = near, far
    end

    -- Hand the reading to the solver. Once enough rings have been collected
    -- from enough places, it answers with a distance instead of a range.
    local key = rec.guid
    if key then
        local fixed, spread = ns.LocateFeed(key, near, far, crossed)
        if fixed then
            rec.d, rec.spread, rec.pinned = fixed, spread, true
            return fixed
        end
    end
    rec.pinned = false

    if crossed then
        rec.d = crossed
        return crossed
    end

    local speed = (GetUnitSpeed and GetUnitSpeed("player")) or 0
    local d = (rec.d or ((near + math.min(far, 45)) / 2)) - speed * dt
    rec.d = math.max(near, math.min(d, far))
    return rec.d
end

---------------------------------------------------------------------------
-- The warning
---------------------------------------------------------------------------
-- Sound kits vary by client. These are the ones Daylight itself plays, so
-- they are known to exist here, with numeric fallbacks in case the named
-- constant is missing.
-- Sound kits vary by client, so each has a numeric fallback. Every fallback
-- is a different number: giving two entries the same one would make them the
-- same sound on any client missing the named constant, which is a confusing
-- way to fail.
ns.PROX_SOUNDS = {
    { key = "ping",  label = "Map ping",
      kit = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175 },
    { key = "tick",  label = "Soft tick",
      kit = (SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON) or 1115 },
    { key = "warn",  label = "Raid warning",
      kit = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959 },
    { key = "ready", label = "Ready check",
      kit = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960 },
    { key = "page",  label = "Page turn",
      kit = (SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN) or 839 },
    { key = "alarm", label = "Alarm clock",
      kit = (SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3) or 12867 },
}

-- PlaySound says whether it will actually play. A kit this client does not
-- have fails quietly, which is indistinguishable from the warning not firing
-- at all, so say so rather than leave it a mystery.
function ns.PlayProxSound(key, loud)
    key = key or ns.Get("proxSound")
    local choice = ns.PROX_SOUNDS[1]
    for _, o in ipairs(ns.PROX_SOUNDS) do
        if o.key == key then choice = o end
    end

    local ok, played = pcall(PlaySound, choice.kit, "Master")
    if ok and played ~= false then return true end

    if loud then
        print("|cff6ad48fWetwork|r: this client will not play \""
            .. choice.label .. "\" (sound " .. tostring(choice.kit)
            .. "). Falling back to the map ping.")
    end
    pcall(PlaySound, ns.PROX_SOUNDS[1].kit, "Master")
    return false
end

local lastPlay, worst = 0, 0

-- The scale Aggro Gauge draws: red is the aggro radius, yellow a five yard
-- buffer beyond it, green one more radius past that.
ns.BUFFER = 5

function ns.StateFor(d, radius)
    if d <= radius then return "danger" end
    if d <= radius + ns.BUFFER then return "caution" end
    return "safe"
end

-- 0 at the far edge of green, 1 on the aggro line.
local function tierFor(d, radius)
    local outer = radius * 2 + ns.BUFFER
    if d >= outer then return 0 end
    if d <= radius then return 1 end
    return (outer - d) / (outer - radius)
end
ns.TierFor = tierFor

-- One warning per mob, as it crosses into yellow. Not a ding per step: the
-- point is "this one can see you now", and that is a single fact. Backing off
-- into green arms it again, so a second approach is warned about afresh.
-- FLOOR only stops two mobs crossing in the same instant from speaking over
-- each other.
local FLOOR = 0.25

local function earned(rec, state, now)
    local was = rec.state
    rec.state = state

    if state == "safe" then return false end
    if was and was ~= "safe" then return false end
    if (now - lastPlay) < FLOOR then return false end
    return true
end

local last = GetTime()

local function sweep()
    local now = GetTime()
    local dt = now - last
    last = now

    worst = 0
    ns.worstInfo = nil
    ns.anyPulled = false

    local sound = ns.Get("proximity")
    local on = sound or ns.Get("gauge")
    -- Stealthed and not are warned about separately: the ranges differ enough
    -- that wanting one without the other is reasonable.
    local sneaking = stealthed()
    local wanted = sneaking and ns.Get("proxWhenStealthed")
        or (not sneaking and ns.Get("proxWhenVisible"))

    local idle = not wanted
        or (ns.Get("proxOnlyOOC") and UnitAffectingCombat("player"))
        or (UnitOnTaxi and UnitOnTaxi("player"))
        or UnitIsDeadOrGhost("player")

    for i = 1, 40 do
        local unit = "nameplate" .. i
        if watchable(unit) then
            local rec = track[unit]
            if not rec or rec.guid ~= UnitGUID(unit) then
                rec = { guid = UnitGUID(unit) }
                track[unit] = rec
            end

            local d = estimate(unit, rec, dt)
            local fighting = UnitAffectingCombat(unit)

            -- It just pulled, so where we stood is its radius. Only worth
            -- filing when the distance was actually pinned down: a sample
            -- taken from a vague band would drag the average towards a guess,
            -- and a wrong learned number is worse than no learned number.
            if fighting and not rec.wasFighting and rec.d and rec.pinned then
                teach(unit, rec.d)
                rec.taught = true
            end
            if fighting then ns.anyPulled = true end
            rec.wasFighting = fighting

            if on and not idle and not fighting then
                local radius = aggroRadius(unit)
                local t = tierFor(d, radius)
                local state = ns.StateFor(d, radius)
                if t > worst then
                    worst = t
                    ns.worstInfo = {
                        d = d, radius = radius, tier = t,
                        state = state,
                        name = UnitName(unit),
                        pinned = rec.pinned,
                    }
                end
                if sound and earned(rec, state, now) then
                    lastPlay = now
                    ns.PlayProxSound()
                end
            else
                rec.state = nil
            end
        else
            local gone = track[unit]
            if gone and gone.guid then ns.LocateDrop(gone.guid) end
            track[unit] = nil
        end
    end

end

ns.ProximityTier = function() return worst end

local driver, since = CreateFrame("Frame"), 0
driver:SetScript("OnUpdate", function(_, elapsed)
    if not ns.IsRogue() then return end
    if not ns.Get("proximity") and not ns.Get("gauge") then return end
    since = since + elapsed
    if since < 0.2 then return end
    local dt = since
    since = 0

    local start = debugprofilestop and debugprofilestop()
    pcall(sweep, dt)
    if start then
        local spent = debugprofilestop() - start
        ns.sweepN = (ns.sweepN or 0) + 1
        ns.sweepMs = (ns.sweepMs or 0) + spent
        if spent > (ns.sweepWorst or 0) then ns.sweepWorst = spent end
    end
end)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function()
    buildLadder()
    lore()
    pruneLore()
end)

---------------------------------------------------------------------------
-- What the client answers, and what it has worked out so far
---------------------------------------------------------------------------
-- Picking a sound plays it. A separate button to hear your own choice is a
-- step that need not exist.
ns.API.On("SettingChanged", function(scope, path, _, source)
    if scope ~= "Wetwork" or path ~= "proxSound" then return end
    if source and source ~= "player" then return end
    ns.PlayProxSound(nil, true)
end, "Wetwork")

-- Plays each in turn, a second apart, and reports any the client refuses.
function ns.TestSounds()
    print("|cff6ad48fWetwork|r: playing each warning sound, one a second.")
    local i = 0
    local ticker = CreateFrame("Frame")
    local since = 0
    ticker:SetScript("OnUpdate", function(self, elapsed)
        since = since + elapsed
        if since < 1 then return end
        since = 0
        i = i + 1
        local o = ns.PROX_SOUNDS[i]
        if not o then
            self:SetScript("OnUpdate", nil)
            print("  done.")
            return
        end
        local ok, played = pcall(PlaySound, o.kit, "Master")
        local note = ""
        if not ok or played == false then note = "  |cffff5555refused|r" end
        for j = 1, i - 1 do
            if ns.PROX_SOUNDS[j].kit == o.kit then
                note = note .. "  |cffffd100same kit as "
                    .. ns.PROX_SOUNDS[j].label .. "|r"
            end
        end
        print(string.format("  %s (kit %s)%s", o.label, tostring(o.kit), note))
    end)
end

function ns.RangeReport()
    if #rungs == 0 then buildLadder() end
    print("|cff6ad48fWetwork|r range checks this client answers:"
        .. (stealthed() and "  |cff88ccff(stealthed)|r" or ""))
    for _, rung in ipairs(rungs) do
        print(string.format("  %.2f yd  (%s %s)", rung.yards, rung.kind,
            rung.name or tostring(rung.index)))
    end
    if #rungs == 0 then
        print("  none - the warning cannot work on this client.")
        return
    end

    local seen = 0
    for i = 1, 40 do
        local unit = "nameplate" .. i
        if watchable(unit) then
            seen = seen + 1
            local rec = track[unit] or {}
            local near, far = bracket(unit)
            local r, n = learned(unit)
            local fix, cands, clueCount = ns.LocateInfo(rec.guid or "")
            print(string.format("  %s (lv %s): %s, pulls at %s, tier %.2f",
                UnitName(unit) or "?", tostring(UnitLevel(unit)),
                rec.pinned and string.format("%.1f yd pinned (+/-%.1f)",
                        rec.d or -1, rec.spread or 0)
                    or string.format("~%.1f yd [band %.1f-%.1f]", rec.d or -1, near, far),
                r and string.format("%.1f learned from %d", r, n)
                  or string.format("~%d guessed", guessRadius(unit)),
                tierFor(rec.d or 99, aggroRadius(unit))))
            if cands and cands > 0 then
                print(string.format("      %d spots left from %d clues",
                    cands, clueCount or 0))
            end
        end
    end
    if seen == 0 then
        print("  no hostile nameplates up - stand near some mobs and run it again.")
    end

    local kinds, open, sneak = 0, 0, 0
    for _, entry in pairs(lore()) do
        kinds = kinds + 1
        open = open + (entry.n or 0)
        sneak = sneak + (entry.sn or 0)
    end
    print(string.format("  learned: %d kinds of mob, from %d pulls in the open and %d stealthed.",
        kinds, open, sneak))
end

function ns.ForgetLore()
    WetworkLore = {}
    wipe(track)
    print("|cff6ad48fWetwork|r: forgot every learned pull range.")
end
