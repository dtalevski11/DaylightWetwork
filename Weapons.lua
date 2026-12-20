-- Wetwork - Weapons
-- What is on each weapon right now. A weapon here can carry two coatings at
-- once (a stone and a poison), so one hand can feed two trackers.
--
-- Two sources, best first:
--   1. the weapon's tooltip, which NAMES each coating - the only way to tell a
--      stone from a poison,
--   2. C_Item.GetWeaponEnchantInfo(slot), which gives exact time and charges
--      but no name.
-- In a fight some of this comes back secret. What was matched out of combat is
-- remembered per enchant id, so the trackers keep their labels mid-pull.

local ADDON, ns = ...
if not ns.API then return end

local Plain, IsSecret = ns.Plain, ns.IsSecret

local SLOT_ENUM = {
    [16] = (Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand) or 0,
    [17] = (Enum and Enum.WeaponSlot and Enum.WeaponSlot.OffHand) or 1,
}

local NOT_TIMED = {}
if Enum and Enum.ItemEnchantType then
    for name, value in pairs(Enum.ItemEnchantType) do
        if name == "None" or name == "Permanent" then NOT_TIMED[value] = true end
    end
end

ns.known = {}   -- enchantID -> item name, learned out of combat

---------------------------------------------------------------------------
-- 1. the tooltip: names, in the order the game lists them
---------------------------------------------------------------------------
local scanner
local function tooltipLines(slot)
    local out = {}
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local data = C_TooltipInfo.GetInventoryItem("player", slot)
        if type(data) == "table" and data.lines then
            for _, line in ipairs(data.lines) do
                local text = line and Plain(line.leftText)
                if text then out[#out + 1] = text end
            end
        end
        return out
    end
    if not scanner then
        scanner = CreateFrame("GameTooltip", "WetworkScanner", nil, "GameTooltipTemplate")
        scanner:SetOwner(UIParent, "ANCHOR_NONE")
    end
    scanner:ClearLines()
    scanner:SetInventoryItem("player", slot)
    for i = 1, scanner:NumLines() do
        local fs = _G["WetworkScannerTextLeft" .. i]
        local text = fs and fs:GetText()
        if text then out[#out + 1] = text end
    end
    return out
end

-- A coating's tooltip line reads "Instant Poison VI (48 min)". Anything we can
-- name against the catalog is a coating; everything else is ordinary item text.
local function namesOn(slot)
    local found = {}
    for _, text in ipairs(tooltipLines(slot)) do
        local label = text:match("^(.-)%s*%(%s*%d+%s+%a+%s*%)%s*$") or text
        label = label:gsub("^%s+", ""):gsub("%s+$", "")
        local info = ns.InfoByName(label)
        if info then
            found[#found + 1] = { name = label, kind = info.kind }
        end
    end
    return found
end

---------------------------------------------------------------------------
-- 2. the API: exact time and charges, in a list
---------------------------------------------------------------------------
local function apiEntries(slot)
    local fn = C_Item and C_Item.GetWeaponEnchantInfo
    if not fn then return nil end
    local res = { pcall(fn, SLOT_ENUM[slot]) }
    if not res[1] then return nil end

    local list, out = res[2], {}

    if type(list) == "boolean" then                 -- flat: has, ms, charges, id
        if list then
            out[1] = { ms = Plain(res[3]), charges = Plain(res[4]), id = Plain(res[5]) }
        end
        return out
    end
    if type(list) ~= "table" or IsSecret(list) then return nil end
    if list.hasEnchant ~= nil then list = { list } end

    for _, info in pairs(list) do
        if type(info) == "table" and not IsSecret(info) then
            local has = info.hasEnchant
            if IsSecret(has) then return nil end
            local kind = Plain(info.enchantType)
            if has and not (kind and NOT_TIMED[kind]) then
                local icon = Plain(info.enchantIconID)
                out[#out + 1] = {
                    ms      = Plain(info.timeLeft),
                    charges = Plain(info.charges),
                    id      = Plain(info.enchantID),
                    icon    = (icon and icon ~= 0) and icon or nil,
                }
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Put the two together: one record per coating, with a kind on it.
---------------------------------------------------------------------------
local function coatings(slot)
    local named = namesOn(slot)
    local api   = apiEntries(slot)
    local out   = {}

    if api then
        for i, e in ipairs(api) do
            local rec = {
                seconds = e.ms and (e.ms / 1000) or nil,
                charges = e.charges,
                icon    = e.icon,
                id      = e.id,
            }
            local n = named[i]
            if n then
                rec.name, rec.kind = n.name, n.kind
                if e.id and not InCombatLockdown() then ns.known[e.id] = n.name end
            elseif e.id and ns.known[e.id] then
                rec.name = ns.known[e.id]
                local info = ns.InfoByName(rec.name)
                rec.kind = info and info.kind
            end
            out[#out + 1] = rec
        end
        -- The tooltip saw a coating the API did not report (a secret entry in a
        -- fight): keep it, with a name but no clock.
        if #named > #api then
            for i = #api + 1, #named do
                out[#out + 1] = { name = named[i].name, kind = named[i].kind }
            end
        end
        return out
    end

    for _, n in ipairs(named) do
        out[#out + 1] = { name = n.name, kind = n.kind }
    end
    return out
end

ns.hands = {}

function ns.ReadWeapons()
    for _, slot in ipairs({ 16, 17 }) do
        local list = coatings(slot)
        local byKind = { poison = nil, stone = nil }
        for _, rec in ipairs(list) do
            if rec.kind and not byKind[rec.kind] then byKind[rec.kind] = rec end
        end
        -- A coating we could not name still deserves a clock: give it to
        -- whichever tracker is still empty.
        for _, rec in ipairs(list) do
            if not rec.kind then
                if not byKind.poison then byKind.poison = rec
                elseif not byKind.stone then byKind.stone = rec end
            end
        end
        ns.hands[slot] = byKind
    end
    ns.Fire("WEAPONS")
end

function ns.CoatingOn(slot, kind)
    local hand = ns.hands[slot]
    return hand and hand[kind] or nil
end

-- Nothing in this file means anything to another class, and a tooltip read
-- four times a second on a mage is pure waste. One error in here would repeat
-- forever at that rate too, so the loop is guarded.
local f, since = CreateFrame("Frame"), 0
f:SetScript("OnUpdate", function(_, elapsed)
    if not ns.IsRogue() then return end
    since = since + elapsed
    if since < 0.25 then return end
    since = 0
    local ok, err = pcall(ns.ReadWeapons)
    if not ok and not ns.toldWeaponError then
        ns.toldWeaponError = true
        print("|cff6ad48fWetwork|r: weapon reading stopped - " .. tostring(err))
        f:SetScript("OnUpdate", nil)
    end
end)
f:RegisterEvent("UNIT_INVENTORY_CHANGED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, _, unit)
    if not ns.IsRogue() then return end
    if unit and unit ~= "player" then return end
    pcall(ns.ReadWeapons)
end)
