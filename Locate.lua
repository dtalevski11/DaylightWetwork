-- Wetwork - Locate
-- Turning a band into a number.
--
-- The client will not say how far away a mob is. It will say where YOU are,
-- and it will answer yes or no to "is this mob within N yards". Put those
-- together and every check becomes a ring drawn around the spot you stood on.
-- Walk a few paces, check again, and the rings cross. Where they all agree is
-- where the mob is, and the distance from there is a number, not a band.
--
-- Crossing a rung is the sharpest clue of all: at that instant the mob is at
-- exactly that radius, a thin circle rather than a wide ring.
--
-- Candidates live on a one yard grid, seeded once from the first usable ring
-- and then only ever filtered, so the cost per clue stays small. When the
-- clues stop agreeing the mob has moved: everything is thrown away and it
-- starts again.

local ADDON, ns = ...
if not ns.API then return end

local sqrt, floor, abs, huge = math.sqrt, math.floor, math.abs, math.huge

local WINDOW     = 12      -- seconds a clue is worth keeping
local MAX_CLUES  = 24
local TOL        = 0.8     -- slack on a ring, yards
local CROSS_TOL  = 1.2     -- slack on a crossing
local MOVE_MIN   = 1.0     -- move this far before a new ring is worth having
local MAX_SEED   = 2600    -- refuse to seed a ring bigger than this many spots
local ANSWER_MAX = 400     -- more candidates than this means not pinned yet
local MAX_SPREAD = 2.0     -- yards of disagreement still counted as a fix

---------------------------------------------------------------------------
-- Where you are
---------------------------------------------------------------------------
function ns.PlayerPos()
    if UnitPosition then
        local ok, y, x = pcall(UnitPosition, "player")
        if ok and type(x) == "number" and type(y) == "number"
            and not ns.IsSecret(x) and not ns.IsSecret(y) then
            return x, y
        end
    end
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition
        and C_Map.GetMapWorldSize then
        local map = select(2, pcall(C_Map.GetBestMapForUnit, "player"))
        if map then
            local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
            local okS, w, h = pcall(C_Map.GetMapWorldSize, map)
            if okP and pos and okS and type(w) == "number" and w > 0 then
                local px, py = pos:GetXY()
                if type(px) == "number" and not ns.IsSecret(px) then
                    return px * w, py * h
                end
            end
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Clues and candidates, one set per mob
---------------------------------------------------------------------------
local state = {}

local function fits(c, x, y)
    local dx, dy = x - c.x, y - c.y
    local d = sqrt(dx * dx + dy * dy)
    if c.exact then return abs(d - c.exact) <= CROSS_TOL end
    if d < c.lo - TOL then return false end
    if c.hi and d > c.hi + TOL then return false end
    return true
end

-- Every grid spot the first clue allows.
local function seed(st, c)
    local outer = c.exact and (c.exact + CROSS_TOL) or (c.hi and c.hi + TOL)
    if not outer then return false end
    local inner = c.exact and math.max(c.exact - CROSS_TOL, 0)
        or math.max(c.lo - TOL, 0)
    if 3.2 * (outer * outer - inner * inner) > MAX_SEED then return false end

    local xs, ys, n = {}, {}, 0
    local x0, y0 = floor(c.x), floor(c.y)
    local R = math.ceil(outer)
    local o2, i2 = outer * outer, inner * inner
    for gx = -R, R do
        for gy = -R, R do
            local x, y = x0 + gx, y0 + gy
            local dx, dy = x - c.x, y - c.y
            local d2 = dx * dx + dy * dy
            if d2 <= o2 and d2 >= i2 then
                n = n + 1
                xs[n], ys[n] = x, y
            end
        end
    end
    st.xs, st.ys, st.n = xs, ys, n
    return n > 0
end

local function filter(st, c)
    local xs, ys, n, m = st.xs, st.ys, st.n, 0
    for i = 1, n do
        local x, y = xs[i], ys[i]
        if fits(c, x, y) then
            m = m + 1
            xs[m], ys[m] = x, y
        end
    end
    for i = m + 1, n do xs[i], ys[i] = nil, nil end
    st.n = m
end

local function forget(st)
    st.clues, st.xs, st.ys, st.n, st.fix = {}, nil, nil, 0, nil
end

---------------------------------------------------------------------------
-- One reading
---------------------------------------------------------------------------
-- near / far: the band the ladder gives. crossed: the exact radius of a rung
-- that just flipped, if one did.
function ns.LocateFeed(key, near, far, crossed)
    local px, py = ns.PlayerPos()
    if not px then return nil end

    local st = state[key]
    if not st then
        st = { clues = {}, n = 0 }
        state[key] = st
    end

    local now = GetTime()
    local moved = huge
    if st.lastX then
        local dx, dy = px - st.lastX, py - st.lastY
        moved = sqrt(dx * dx + dy * dy)
    end

    -- A crossing is always worth recording. A plain ring is only worth it once
    -- you have actually moved, or it says nothing the last one did not.
    if crossed or moved >= MOVE_MIN then
        local clue = { x = px, y = py, lo = near, hi = far, exact = crossed, t = now }
        local clues = st.clues
        clues[#clues + 1] = clue
        st.lastX, st.lastY = px, py

        while #clues > MAX_CLUES or (clues[1] and now - clues[1].t > WINDOW) do
            table.remove(clues, 1)
            st.xs = nil          -- the seed is no longer built from clue one
        end

        if not st.xs then
            -- Seed from the tightest clue available.
            local best, bestWidth = nil, huge
            for _, c in ipairs(clues) do
                local width = c.exact and 0 or ((c.hi or 100) - c.lo)
                if width < bestWidth then best, bestWidth = c, width end
            end
            if best and seed(st, best) then
                for _, c in ipairs(clues) do
                    if c ~= best then filter(st, c) end
                end
            end
        else
            filter(st, clue)
        end

        if st.xs and st.n == 0 then
            forget(st)           -- the clues disagree: it moved
            return nil
        end
    end

    -- Read the answer off the surviving candidates.
    if st.xs and st.n > 0 and st.n <= ANSWER_MAX then
        local lo, hi, sum = huge, -huge, 0
        for i = 1, st.n do
            local dx, dy = st.xs[i] - px, st.ys[i] - py
            local d = sqrt(dx * dx + dy * dy)
            if d < lo then lo = d end
            if d > hi then hi = d end
            sum = sum + d
        end
        if hi - lo <= MAX_SPREAD then
            st.fix = { d = sum / st.n, spread = hi - lo, n = st.n, t = now }
            return st.fix.d, st.fix.spread
        end
    end

    return nil
end

function ns.LocateDrop(key) state[key] = nil end

function ns.LocateInfo(key)
    local st = state[key]
    if not st then return nil end
    return st.fix, st.n or 0, #(st.clues or {})
end
