-- Wetwork - Recipes
-- What each poison costs. Every poison craft yields one item.
-- Reagents are shared across recipes (the vials above all), so a "can make"
-- figure is what you could make if you spent everything on that one poison.

local ADDON, ns = ...
if not ns.API then return end

ns.REAGENTS = {
    { id = 3371, name = "Empty Vial" },
    { id = 3372, name = "Leaded Vial" },
    { id = 8925, name = "Crystal Vial" },
    { id = 2928, name = "Dust of Decay" },
    { id = 8924, name = "Dust of Deterioration" },
    { id = 5173, name = "Deathweed" },
    { id = 2930, name = "Essence of Pain" },
    { id = 8923, name = "Essence of Agony" },
    { id = 3818, name = "Fadeleaf" },
    { id = 2452, name = "Swiftthistle" },
    { id = 159,  name = "Refreshing Spring Water" },
}

-- Carried like a poison, but neither of them coats a weapon: Blinding Powder
-- is made on the Poisons skill, Flash Powder is only bought or pickpocketed.
ns.TOOLS = {
    { id = 5530, name = "Blinding Powder",  craftable = true },
    { id = 5140, name = "Flash Powder",     craftable = false, note = "vendor" },
    { id = 7676, name = "Thistle Tea",      craftable = true },
    { id = 5060, name = "Thieves' Tools",   craftable = false, note = "carry one",
      single = true },
}

ns.REAGENT_NAME = {}
for _, r in ipairs(ns.REAGENTS) do ns.REAGENT_NAME[r.id] = r.name end

-- [poison item id] = { [reagent id] = count, ... }
ns.RECIPES = {
    -- Instant
    [6947]  = { [2928] = 1, [3371] = 1 },
    [6949]  = { [2928] = 3, [3372] = 1 },
    [6950]  = { [8924] = 1, [3372] = 1 },
    [8926]  = { [8924] = 2, [8925] = 1 },
    [8927]  = { [8924] = 3, [8925] = 1 },
    [8928]  = { [8924] = 4, [8925] = 1 },
    -- Deadly
    [2892]  = { [5173] = 1, [3372] = 1 },
    [2893]  = { [5173] = 2, [3372] = 1 },
    [8984]  = { [5173] = 3, [8925] = 1 },
    [8985]  = { [5173] = 5, [8925] = 1 },
    [20844] = { [5173] = 7, [8925] = 1 },
    -- Wound
    [10918] = { [2930] = 1, [5173] = 1, [3372] = 1 },
    [10920] = { [2930] = 1, [5173] = 2, [3372] = 1 },
    [10921] = { [8923] = 1, [5173] = 2, [8925] = 1 },
    [10922] = { [8923] = 2, [5173] = 2, [8925] = 1 },
    -- Mind-numbing
    [5237]  = { [2928] = 1, [2930] = 1, [3371] = 1 },
    [6951]  = { [2928] = 4, [2930] = 4, [3372] = 1 },
    [9186]  = { [8924] = 2, [8923] = 2, [8925] = 1 },
    -- Crippling
    [3775]  = { [2930] = 1, [3371] = 1 },
    [3776]  = { [8923] = 3, [8925] = 1 },
    -- Blinding Powder: one Fadeleaf, three powders
    [5530]  = { [3818] = 1 },
    -- Thistle Tea: a cooking recipe, but it is rogue kit
    [7676]  = { [2452] = 1, [159] = 1 },
}

-- Everything else makes one per craft.
ns.YIELD = {
    [5530] = 3,
}

-- How many of this poison the bags could make, and which reagent runs out
-- first. nil when the recipe is unknown.
function ns.CanMake(poisonID)
    local recipe = ns.RECIPES[poisonID]
    if not recipe then return nil end

    local fewest, blocker
    for reagentID, per in pairs(recipe) do
        local batches = math.floor(ns.Have(reagentID) / per)
        if not fewest or batches < fewest then
            fewest, blocker = batches, reagentID
        end
    end
    return (fewest or 0) * (ns.YIELD[poisonID] or 1), blocker
end

-- Which recipes you have actually learned. The crafting spell carries the
-- same name as the item it makes, so the spellbook answers this directly.
-- Refreshed when the spellbook changes, since you train ranks as you level.
local known, knownFresh = {}, false

local function spellKnown(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok then return info and true or false end
    end
    if GetSpellInfo then
        local ok, got = pcall(GetSpellInfo, name)
        if ok then return got and true or false end
    end
    return false
end

local function refreshKnown()
    wipe(known)
    for _, fam in ipairs(ns.CATALOG.poison) do
        for _, entry in ipairs(fam.ranks) do
            if spellKnown(entry[2]) then known[entry[1]] = true end
        end
    end
    for _, tool in ipairs(ns.TOOLS) do
        if tool.craftable and spellKnown(tool.name) then known[tool.id] = true end
    end
    knownFresh = true
end

function ns.KnowsRecipe(id)
    if not knownFresh then refreshKnown() end
    return known[id] and true or false
end

local spellWatch = CreateFrame("Frame")
spellWatch:RegisterEvent("SPELLS_CHANGED")
spellWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
spellWatch:SetScript("OnEvent", function()
    knownFresh = false
    if ns.RefreshStock then ns.RefreshStock() end
end)

-- The rank of a family worth showing, best reason first:
--   the best rank you have learned to make, because that is the one you would
--   brew if you had the reagents,
--   otherwise the best you are carrying,
--   otherwise the top of the family.
function ns.BestCraftable(fam)
    for i = #fam.ranks, 1, -1 do
        local id = fam.ranks[i][1]
        if ns.KnowsRecipe(id) then return id end
    end
    for i = #fam.ranks, 1, -1 do
        local id = fam.ranks[i][1]
        if ns.Have(id) > 0 then return id end
    end
    return fam.ranks[#fam.ranks][1]
end
