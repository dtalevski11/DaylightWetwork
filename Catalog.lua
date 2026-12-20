-- Wetwork - Catalog
-- Every poison and stone, by item ID. IDs are the one thing that does not
-- shift between clients; the icon is asked of the running client at runtime,
-- because Forever ships a different texture than Classic for a few of these.

local ADDON, ns = ...
if not ns.API then return end

ns.CATALOG = {
    poison = {
        { key = "instant", label = "Instant Poison", ranks = {
            { 6947,  "Instant Poison" },
            { 6949,  "Instant Poison II" },
            { 6950,  "Instant Poison III" },
            { 8926,  "Instant Poison IV" },
            { 8927,  "Instant Poison V" },
            { 8928,  "Instant Poison VI" },
        } },
        { key = "deadly", label = "Deadly Poison", ranks = {
            { 2892,  "Deadly Poison" },
            { 2893,  "Deadly Poison II" },
            { 8984,  "Deadly Poison III" },
            { 8985,  "Deadly Poison IV" },
            { 20844, "Deadly Poison V" },
        } },
        { key = "wound", label = "Wound Poison", ranks = {
            { 10918, "Wound Poison" },
            { 10920, "Wound Poison II" },
            { 10921, "Wound Poison III" },
            { 10922, "Wound Poison IV" },
        } },
        { key = "numbing", label = "Mind-numbing Poison", ranks = {
            { 5237,  "Mind-numbing Poison" },
            { 6951,  "Mind-numbing Poison II" },
            { 9186,  "Mind-numbing Poison III" },
        } },
        { key = "crippling", label = "Crippling Poison", ranks = {
            { 3775,  "Crippling Poison" },
            { 3776,  "Crippling Poison II" },
        } },
    },
    stone = {
        { key = "sharpening", label = "Sharpening Stones", ranks = {
            { 2862,  "Rough Sharpening Stone" },
            { 2863,  "Coarse Sharpening Stone" },
            { 2871,  "Heavy Sharpening Stone" },
            { 7964,  "Solid Sharpening Stone" },
            { 12404, "Dense Sharpening Stone" },
            { 18262, "Elemental Sharpening Stone" },
            { 23122, "Consecrated Sharpening Stone" },
        } },
        { key = "weightstone", label = "Weightstones", ranks = {
            { 3239,  "Rough Weightstone" },
            { 3240,  "Coarse Weightstone" },
            { 3241,  "Heavy Weightstone" },
            { 7965,  "Solid Weightstone" },
            { 12643, "Dense Weightstone" },
        } },
    },
}

-- Stones read best as pairs: each grade has an edged stone and a blunt one,
-- the same tier of the same craft. The two odd ones out have no blunt twin.
ns.STONE_GRADES = {
    { label = "Dense",  sharp = 12404, weight = 12643 },
    { label = "Solid",  sharp = 7964,  weight = 7965 },
    { label = "Heavy",  sharp = 2871,  weight = 3241 },
    { label = "Coarse", sharp = 2863,  weight = 3240 },
    { label = "Rough",  sharp = 2862,  weight = 3239 },
}
ns.STONE_TOP = 1          -- grades above this index fold away as "lower"

ns.STONE_SPECIAL = { 18262, 23122 }   -- Elemental, Consecrated

---------------------------------------------------------------------------
-- Index
---------------------------------------------------------------------------
ns.byID = {}
for kind, families in pairs(ns.CATALOG) do
    for _, fam in ipairs(families) do
        for rank, entry in ipairs(fam.ranks) do
            ns.byID[entry[1]] = {
                kind = kind, family = fam.key, rank = rank,
                name = entry[2], id = entry[1],
            }
        end
    end
end

ns.byName = {}
for id, info in pairs(ns.byID) do ns.byName[info.name] = info end

function ns.Info(id) return ns.byID[id] end
function ns.InfoByName(name) return name and ns.byName[name] or nil end

function ns.NameFor(id)
    local info = ns.byID[id]
    if info then return info.name end
    local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    return n or (GetItemInfo and GetItemInfo(id)) or ("item:" .. tostring(id))
end

-- Whatever texture this client actually ships for the item. Nothing is
-- hardcoded: Forever and Classic disagree on a few of these.
local iconCache = {}
function ns.IconFor(id)
    if not id then return "Interface\\Icons\\INV_Misc_QuestionMark" end
    if iconCache[id] then return iconCache[id] end
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
        or (GetItemIcon and GetItemIcon(id))
    if icon then
        iconCache[id] = icon
        return icon
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Which kind a coating is, asked of its icon. The weapon enchant carries an
-- icon, and that icon belongs to one item, so it answers "stone or poison?"
-- on its own. Built on first use, because the client has to have loaded the
-- item before it will hand over a texture.
local kindByIcon, iconMapBuilt = {}, false

function ns.KindByIcon(icon)
    if not icon then return nil end
    if not iconMapBuilt then
        local missing = false
        for id, info in pairs(ns.byID) do
            local t = ns.IconFor(id)
            if t and t ~= "Interface\\Icons\\INV_Misc_QuestionMark" then
                kindByIcon[t] = info.kind
            else
                missing = true
            end
        end
        -- One pass short of complete is not worth caching: try again later.
        iconMapBuilt = not missing
    end
    return kindByIcon[icon]
end

---------------------------------------------------------------------------
-- What is in the bags, counted by item ID
---------------------------------------------------------------------------
ns.stock = {}
ns.junkboxes = {}          -- id -> { count, name }, found by name while scanning

local nameCache = {}
local function nameOf(id)
    local cached = nameCache[id]
    if cached ~= nil then return cached or nil end
    local n = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))
        or (GetItemInfo and GetItemInfo(id))
    nameCache[id] = n or false
    return n
end

local container = C_Container
local NumSlots  = (container and container.GetContainerNumSlots) or GetContainerNumSlots
local SlotInfo  = container and container.GetContainerItemInfo or nil

local function readSlot(bag, slot)
    if SlotInfo then
        local info = SlotInfo(bag, slot)
        if type(info) ~= "table" then return nil end
        return ns.Plain(info.itemID), ns.Plain(info.stackCount)
    end
    local _, count = GetContainerItemInfo(bag, slot)
    local link = GetContainerItemLink and GetContainerItemLink(bag, slot)
    return link and tonumber(link:match("item:(%d+)")), count
end

function ns.ScanBags()
    wipe(ns.stock)
    wipe(ns.junkboxes)
    if not NumSlots then return end
    for bag = 0, 4 do
        local slots = NumSlots(bag) or 0
        for slot = 1, slots do
            local id, count = readSlot(bag, slot)
            if id then
                ns.stock[id] = (ns.stock[id] or 0) + (count or 1)
                -- Unopened pickpocket boxes: the powders you have not got yet.
                -- Matched on the name so a mistyped id cannot lose one.
                local n = nameOf(id)
                if n and n:find("Junkbox") then
                    local box = ns.junkboxes[id]
                    if box then
                        box.count = box.count + (count or 1)
                    else
                        ns.junkboxes[id] = { count = count or 1, name = n }
                    end
                end
            end
        end
    end
    ns.Fire("STOCK")
end

function ns.Have(id)
    return (id and ns.stock[id]) or 0
end

-- The rank of a family you should be offered: the best one you are carrying,
-- or the top rank of the family when you have none, so the flyout still shows
-- you what you are out of.
function ns.TopRank(fam)
    for i = #fam.ranks, 1, -1 do
        local id = fam.ranks[i][1]
        if ns.Have(id) > 0 then return id, true end
    end
    return fam.ranks[#fam.ranks][1], false
end

-- Best thing of a kind you are carrying at all: what a button falls back to.
function ns.BestOwned(kind)
    for _, fam in ipairs(ns.CATALOG[kind]) do
        local id, owned = ns.TopRank(fam)
        if owned then return id end
    end
    return nil
end

-- Anything in the bags that looks like a coating but is not in the catalog.
-- The catalog holds Classic's twenty poisons and thirteen stones; this server
-- ships more than that, and what it does not know about it cannot offer.
function ns.ScanUnknown()
    print("|cff6ad48fWetwork|r bag scan:")

    local knownCount, unknown = 0, 0
    if not NumSlots then
        print("  cannot read bags on this client.")
        return
    end

    for bag = 0, 4 do
        local slots = NumSlots(bag) or 0
        for slot = 1, slots do
            local id, count = readSlot(bag, slot)
            if id then
                local name = nameOf(id)
                local looks = name and (name:find("Poison") or name:find("Sharpening Stone")
                    or name:find("Weightstone") or name:find("Oil") or name:find("Stone"))
                if looks then
                    if ns.byID[id] then
                        knownCount = knownCount + 1
                        print(string.format("  known    %s  (id %d) x%d",
                            name, id, count or 1))
                    else
                        unknown = unknown + 1
                        print(string.format("  |cffff5555UNKNOWN|r  %s  (id %d) x%d",
                            name, id, count or 1))
                    end
                end
            end
        end
    end

    print(string.format("  %d known, %d not in the catalog.", knownCount, unknown))
    if unknown > 0 then
        print("  Send me the UNKNOWN lines and I will add them.")
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function() ns.ScanBags() end)
