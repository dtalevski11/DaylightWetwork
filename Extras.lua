-- Wetwork - Extras
-- The two rogue buttons that are not coatings: open the poison bench on one
-- end of the bar, pick a lock on the other. Both off by default, because a bar
-- that grows without being asked is a bar in the way.
--
-- Pick Lock is spell 1804. The poison crafting skill has no ID I could verify
-- for this client, so it is resolved at login and the button simply does not
-- appear when it cannot be found. /ww spells says what was resolved.

local ADDON, ns = ...
if not ns.API then return end

local API = ns.API

local POISON_SPELL_CANDIDATES = { 2842 }
local PICK_LOCK = 1804

local function spellName(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and info then return info.name or info end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok then return name end
    end
    return nil
end

local function known(id)
    if IsSpellKnown then
        local ok, yes = pcall(IsSpellKnown, id)
        if ok and yes then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- The spellbook, walked directly.
---------------------------------------------------------------------------
-- GetSpellInfo answers for any spell that exists, learned or not, so a name
-- coming back proves nothing. The book is the only honest source, and its
-- API differs between builds, so both shapes are tried.
local function bookEntry(i)
    if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
        local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, i,
            Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0)
        if ok and info then
            return info.name, info.spellID or info.actionID, info.isPassive
        end
        return nil
    end
    if GetSpellBookItemInfo then
        local ok, kind, id = pcall(GetSpellBookItemInfo, i, "spell")
        if not ok or not kind then return nil end
        local name = GetSpellBookItemName and select(1, GetSpellBookItemName(i, "spell"))
        return name, id, (kind == "FUTURESPELL")
    end
    return nil
end

local function bookSize()
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local total = 0
        local lines = C_SpellBook.GetNumSpellBookSkillLines() or 0
        for t = 1, lines do
            local ok, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, t)
            if ok and info then
                total = math.max(total, (info.itemIndexOffset or 0) + (info.numSpellBookItems or 0))
            end
        end
        return total
    end
    if GetNumSpellTabs and GetSpellTabInfo then
        local total = 0
        for t = 1, (GetNumSpellTabs() or 0) do
            local _, _, offset, count = GetSpellTabInfo(t)
            total = math.max(total, (offset or 0) + (count or 0))
        end
        return total
    end
    return 0
end

-- Every spell the character actually has, name -> id.
function ns.WalkSpellbook()
    local out, order = {}, {}
    for i = 1, bookSize() do
        local name, id, passive = bookEntry(i)
        if name and not out[name] then
            out[name] = id or true
            order[#order + 1] = { name = name, id = id, passive = passive }
        end
    end
    return out, order
end

-- The bench is whatever opens the poison window. On a server that renames it
-- the exact match fails and the loose one catches it, and the crafting spells
-- for individual poisons are skipped so "Instant Poison" cannot win.
local function findBench()
    local book, order = ns.WalkSpellbook()

    local madeHere = {}
    for _, fam in ipairs(ns.CATALOG and ns.CATALOG.poison or {}) do
        for _, entry in ipairs(fam.ranks or {}) do madeHere[entry[2]] = true end
    end

    for _, want in ipairs({ "Poisons", "Poison" }) do
        if book[want] then return book[want] ~= true and book[want] or nil, want end
    end

    for _, e in ipairs(order) do
        if not e.passive and not madeHere[e.name]
           and string.find(string.lower(e.name), "poison", 1, true) then
            return e.id, e.name
        end
    end

    return nil, nil
end

ns.SpellName = spellName

-- An id the server invented has no icon under the client's own lookup, so
-- the name is tried after it, and a question mark after that.
function ns.SpellIcon(id, name)
    local function tex(key)
        if not key then return nil end
        if C_Spell and C_Spell.GetSpellTexture then
            local ok, t = pcall(C_Spell.GetSpellTexture, key)
            if ok and t then return t end
        end
        if GetSpellTexture then
            local ok, t = pcall(GetSpellTexture, key)
            if ok and t then return t end
        end
        return nil
    end
    return tex(id) or tex(name) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

ns.spellIDs = {}

-- Any spell of the character's, found by name in the book. Same reasoning as
-- the bench: the book's id is the only one worth trusting on this server.
local function fromBook(wanted, fallbackID)
    local book = ns.WalkSpellbook()
    for _, name in ipairs(wanted) do
        if book[name] and book[name] ~= true then return book[name], name end
    end
    if fallbackID and known(fallbackID) then
        return fallbackID, spellName(fallbackID)
    end
    return nil, nil
end

function ns.ResolveSpells()
    ns.spellIDs.pick = fromBook({ "Pick Lock", "Picklock" }, PICK_LOCK)

    -- The book first, always. Forever's poison skill is its own spell with
    -- its own id, and the retail spell of the same name also exists in the
    -- client: GetSpellInfo and IsSpellKnown both answer for it, and casting
    -- by name picks it and does nothing. Only an id read out of the player's
    -- own spellbook is trustworthy here.
    local id, name = findBench()
    ns.spellIDs.craft, ns.spellIDs.craftName = id, name

    if not ns.spellIDs.craft then
        for _, fallback in ipairs(POISON_SPELL_CANDIDATES) do
            if known(fallback) then
                ns.spellIDs.craft = fallback
                ns.spellIDs.craftName = spellName(fallback)
                break
            end
        end
    end
end

function ns.SpellReport()
    ns.ResolveSpells()
    print("|cff6ad48fWetwork|r spells:")
    print("  poison bench: " .. (ns.spellIDs.craftName
        and (ns.spellIDs.craftName
             .. (ns.spellIDs.craft and (" (" .. ns.spellIDs.craft .. ")") or ""))
        or "not found in your spellbook"))
    print("  pick lock:    " .. (ns.spellIDs.pick
        and (spellName(ns.spellIDs.pick) .. " (" .. ns.spellIDs.pick .. ")")
        or "not learned"))

    -- When the bench cannot be found, the book itself is the next question,
    -- so print it rather than make the player go looking.
    if not ns.spellIDs.craftName then
        local _, order = ns.WalkSpellbook()
        print("  your spellbook (" .. #order .. " entries):")
        for _, e in ipairs(order) do
            print("    " .. e.name .. " (" .. tostring(e.id or "?") .. ")"
                .. (e.passive and " [passive]" or ""))
        end
        print("  tell me which line opens your poison window.")
    end
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------
local function makeExtra(name, parent)
    local b = CreateFrame("Button", "Wetwork" .. name, parent,
        "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)

    b.shell = CreateFrame("Frame", nil, parent)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.spellID then
            GameTooltip:SetSpellByID(self.spellID)
        else
            GameTooltip:AddLine(self.label or "Not available", 1, 1, 1)
            GameTooltip:AddLine("This spell is not learned, or Wetwork could"
                .. " not find it on this client.", 0.95, 0.4, 0.3, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end

local THISTLE_TEA = 7676

ns.extras = {}

function ns.BuildExtras(bar)
    ns.extras.craft = makeExtra("Craft", bar)
    ns.extras.craft.label = "Poison bench"
    ns.extras.pick = makeExtra("PickLock", bar)
    ns.extras.pick.label = "Pick Lock"

    -- Tea is an item, not a spell, and it sits in the middle of the row.
    local tea = makeExtra("Tea", bar)
    tea.itemID = THISTLE_TEA
    tea.count = ns.API.Text(tea, "tiny", "LEFT")
    tea.count:SetPoint("TOPLEFT", tea, "TOPLEFT", 2, -2)
    tea:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. THISTLE_TEA)
        if ns.Have(THISTLE_TEA) == 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("None in your bags", 1, 0.4, 0.4)
        end
        GameTooltip:Show()
    end)
    ns.extras.tea = tea
end

-- The tea button carries a count and fades when you are out, like the
-- coatings do. It is armed once; the item never changes.
function ns.UpdateExtras()
    local tea = ns.extras.tea
    if not tea then return end
    local have = ns.Have(THISTLE_TEA)
    tea.icon:SetTexture(ns.IconFor(THISTLE_TEA))
    tea.icon:SetDesaturated(have == 0)
    tea:SetAlpha(have > 0 and 1 or 0.45)
    tea.count:SetText(have > 0 and have or "")
end

function ns.ArmExtras()
    ns.WhenSafe(function()
        ns.ResolveSpells()

        local tea = ns.extras.tea
        if tea then
            tea:SetAttribute("type1", "item")
            tea:SetAttribute("item1", "item:" .. THISTLE_TEA)
            tea.spellID = nil
        end
        -- Cast by name through a macro. The spell attribute with a bare id
        -- was quietly doing nothing on this client, which is what kept the
        -- bench dead; every working button in the addon uses a macro.
        local wanted = {
            craft = { id = ns.spellIDs.craft, name = ns.spellIDs.craftName },
            pick  = { id = ns.spellIDs.pick,
                      name = ns.spellIDs.pick and spellName(ns.spellIDs.pick) },
        }

        for key, spell in pairs(wanted) do
            local b = ns.extras[key]
            if b then
                b.spellID, b.spellName = spell.id, spell.name

                -- Arming and painting are separate: the icon used to hang off
                -- one arm of the branch, so arming by id left the button blank.
                -- The name, through /cast, which resolves against the
                -- character's own book. The id the book reports on this
                -- server is an action id, not a castable spell id, so it is
                -- only used when it looks like a real one.
                if spell.name then
                    b:SetAttribute("type1", "macro")
                    b:SetAttribute("spell1", nil)
                    b:SetAttribute("macrotext1", "/cast " .. spell.name)
                elseif spell.id and spell.id < 300000 then
                    b:SetAttribute("type1", "spell")
                    b:SetAttribute("spell1", spell.id)
                    b:SetAttribute("macrotext1", nil)
                else
                    b:SetAttribute("type1", nil)
                    b:SetAttribute("spell1", nil)
                    b:SetAttribute("macrotext1", nil)
                end

                local armed = spell.id or spell.name
                if armed then
                    b.icon:SetTexture(ns.SpellIcon(spell.id, spell.name))
                    b.icon:SetDesaturated(false)
                    b:SetAlpha(1)
                else
                    b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                    b.icon:SetDesaturated(true)
                    b:SetAlpha(0.4)
                end
            end
        end
        -- The layout hides a button with no spell, and the spells are only
        -- known now, so the bar has to be measured again.
        if ns.Layout then ns.Layout() end
    end)
end
