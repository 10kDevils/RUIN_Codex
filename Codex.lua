-- RUIN Codex
-- Class macros you can add in one click (and a reference of macro commands),
-- and a dungeon and raid journal: bosses, the loot each boss drops (from loot
-- data files, see Loot.lua), drops RUIN members have looted, and run planning
-- with RUIN Muster. Item tooltips say whether an item is an upgrade for your
-- spec, and the Best in Slot tab shows the best pieces you can get at your
-- level (Gear.lua). After a class trainer, a prompt updates your action bars
-- to the ranks you learned (RankUp.lua).
local ADDON, ns = ...

-- WoW Forever runs on the Retail 12 client, where the old global item
-- functions may be gone; these ask C_Item when they are. (Inside each
-- function the name still means the global, so tests and older clients work.)
local GetItemInfo = function(...)
    local f = GetItemInfo or (C_Item and C_Item.GetItemInfo)
    if f then return f(...) end
end
local GetItemInfoInstant = function(...)
    local f = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if f then return f(...) end
end
local R = RUIN_API
if not R or (R.apiLevel or 1) < 9 then
    print("|cff54b7d9[RUIN]|r Codex needs a newer RUIN Core (0.3.16 or later).")
    return
end
local W = R.Widgets
local C = W.COLORS

-- What the player lets RUIN share about them (RUIN Core: Settings > Display)
local function shares(kind) return not (R.Shares and not R:Shares(kind)) end

local M = R:RegisterModule("Codex", { version = "0.9.8" })
ns.Codex = M

local DEFAULTS = { drops = {}, kills = {}, mobs = {}, collapsed = {}, tooltip = true, spec = "Auto", installed = {},
                   lootFilter = "All loot", dungeonSort = "Level" }
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- "WARRIOR" -> "Warrior" (the game's own name when it has one).
function ns.ClassLabel(class)
    if class == "SHARED" then return "All classes" end
    local names = LOCALIZED_CLASS_NAMES_MALE
    if names and names[class] then return names[class] end
    class = tostring(class or "")
    return class:sub(1, 1) .. class:sub(2):lower()
end
local RAID_NEED = { [10] = { 2, 3, 5 }, [20] = { 3, 5, 12 }, [40] = { 5, 10, 25 } }
local db
local ui = { selected = 1, raid = 1, raidSize = 20 }

---------------------------------------------------------------------------
-- Your class and spec
---------------------------------------------------------------------------
local function myClass()
    local _, class = UnitClass("player")
    return class
end

-- Points spent in each talent tree: { { name, points }, ... } (names as the
-- weights know them), or nil when the client has no talent trees.
-- WoW Forever: the talent trees live in the trait system. The active config
-- (type CamelotCombat) has one tree; its three tabs are trait groups, and
-- each group's currency says how many points are spent in it (a group with
-- none spent is left out of the answer).
local function sv(v) return not (issecretvalue and issecretvalue(v)) and v or nil end
local function traitTreePoints(class)
    local CT, TR = rawget(_G, "C_ClassTalents"), rawget(_G, "C_Traits")
    if not (CT and CT.GetActiveConfigID and TR and TR.GetConfigInfo and TR.GetGroupDisplayInfoByTreeID and TR.GetGroupCurrencyInfo) then return nil end
    local ok, configID = pcall(CT.GetActiveConfigID)
    configID = ok and sv(configID)
    if not configID then return nil end
    local okc, info = pcall(TR.GetConfigInfo, configID)
    local treeID = okc and type(info) == "table" and type(info.treeIDs) == "table" and sv(info.treeIDs[1])
    if not treeID then return nil end
    local okg, groups = pcall(TR.GetGroupDisplayInfoByTreeID, treeID)
    if not (okg and type(groups) == "table" and #groups > 0) then return nil end
    table.sort(groups, function(a, b) return (tonumber(a.orderIndex) or 0) < (tonumber(b.orderIndex) or 0) end)
    local ids = {}
    for _, g in ipairs(groups) do if sv(g.groupID) then ids[#ids + 1] = g.groupID end end
    local spent = {}
    local okp, list = pcall(TR.GetGroupCurrencyInfo, configID, ids)
    if okp and type(list) == "table" then
        for _, e in ipairs(list) do
            local n = 0
            for _, c in ipairs(type(e.currencyInfos) == "table" and e.currencyInfos or {}) do n = n + (tonumber(sv(c.spent)) or 0) end
            if sv(e.traitNodeGroupID) then spent[e.traitNodeGroupID] = n end
        end
    end
    local order = ns.SpecOrder[class] or {}
    local out = {}
    for i, g in ipairs(groups) do
        local name = sv(g.displayName)
        name = name and (ns.SpecAlias[name] or name)
        if not (name and ns.SpecWeights[class] and ns.SpecWeights[class][name]) then name = order[i] end
        if name then out[#out + 1] = { name, spent[g.groupID] or 0, tab = i } end
    end
    return #out > 0 and out or nil, "trait groups"
end

local function treePoints(class)
    local fromTraits, src = traitTreePoints(class)
    if fromTraits then return fromTraits, src end
    if not GetTalentTabInfo then return nil end
    local out = {}
    for tab = 1, 3 do
        local res = { pcall(GetTalentTabInfo, tab) }
        if res[1] then
            -- the name is the first string; points the first whole number 0-61 after it
            -- (newer clients put an id before the name and an icon id after it)
            local name, points
            for i = 2, #res do
                local v = res[i]
                if not name and type(v) == "string" and v ~= "" then name = v
                elseif name and points == nil and type(v) == "number" and v >= 0 and v <= 61 and v == math.floor(v) then points = v end
            end
            name = name and (ns.SpecAlias[name] or name)
            if name and ns.SpecWeights[class] and ns.SpecWeights[class][name] then out[#out + 1] = { name, points or 0, tab = tab } end
        end
    end
    -- no points from the tree headers: count the talents themselves
    local total = 0
    for _, t in ipairs(out) do total = total + t[2] end
    if total == 0 and GetNumTalents and GetTalentInfo then
        local order = ns.SpecOrder[class] or {}
        for tab = 1, 3 do
            local okn, n = pcall(GetNumTalents, tab)
            local sum = 0
            for i = 1, (okn and tonumber(n) or 0) do
                local res = { pcall(GetTalentInfo, tab, i) }
                if res[1] then
                    local rank
                    if type(res[2]) == "table" then rank = res[2].rank or res[2].currentRank
                    else rank = res[6] end                      -- name, icon, tier, column, rank, max rank
                    if type(rank) == "number" then sum = sum + rank end
                end
            end
            local entry
            for _, t in ipairs(out) do if t.tab == tab then entry = t end end
            if entry then entry[2] = sum
            elseif order[tab] then out[#out + 1] = { order[tab], sum, tab = tab } end
        end
    end
    return #out > 0 and out or nil
end
M.TreePoints = function() return treePoints(myClass()) end
M.TalentProbe = function()
    local have = {}
    for _, n in ipairs({ "C_ClassTalents", "C_Traits", "GetTalentTabInfo", "GetTalentInfo", "GetNumTalents" }) do
        if rawget(_G, n) then have[#have + 1] = n end
    end
    return table.concat(have, ", ")
end

local function talentSpec(class)
    -- Talent trees first: the tree with the most points. WoW Forever has
    -- talent trees, and its client still answers GetSpecialization with the
    -- first spec (Discipline for a priest) whatever your talents are.
    local trees = treePoints(class)
    if trees then
        local best, second
        for _, t in ipairs(trees) do
            if not best or t[2] > best[2] then best, second = t, best
            elseif not second or t[2] > second[2] then second = t end
        end
        if best and best[2] > 0 and (not second or best[2] > second[2]) then return best[1] end
        if best and best[2] > 0 then return best[1] end        -- a tie: the first of them
    end
    -- No talent points spent: the chosen specialization, on clients that have one.
    if GetSpecialization and GetSpecializationInfo then
        local ok, idx = pcall(GetSpecialization)
        if ok and idx then
            local _, name = GetSpecializationInfo(idx)
            name = name and (ns.SpecAlias[name] or name)
            if name and ns.SpecWeights[class] and ns.SpecWeights[class][name] then return name end
        end
    end
    return nil
end

local function mySpec()
    local class = myClass()
    if db.spec ~= "Auto" and ns.SpecWeights[class] and ns.SpecWeights[class][db.spec] then return db.spec end
    return talentSpec(class) or (ns.SpecOrder[class] and ns.SpecOrder[class][1])
end
M.MySpec = function() return mySpec() end
M.TalentSpec = function() return talentSpec(myClass()) end

-- Ruinous Forever Planner picks its profile from the client's spec, and when
-- the client gives none, from the spec last picked in its own menu. Codex
-- gives it the talent tree with the most points instead.
local PLANNER_NAME = { ["Feral (cat)"] = "Feral", ["Feral (bear)"] = "Guardian" }
local syncing
local function syncPlanner()
    local P = rawget(_G, "RuinousForeverPlanner")
    if syncing or type(P) ~= "table" or type(P.Profile) ~= "function" or not P.char or P.detectedSpec then return end
    local class = P.actualClass or myClass()
    local spec = talentSpec(class)
    if not spec then return end
    local list = P.Data and P.Data.profiles and P.Data.profiles[class]
    if type(list) ~= "table" then return end
    local want = PLANNER_NAME[spec] or spec
    for _, v in ipairs(list) do
        if v:lower() == want:lower() then
            if P.char.spec ~= v then
                syncing = true
                pcall(P.Profile, class, v)
                syncing = false
                if type(P.Refresh) == "function" then pcall(P.Refresh) end
            end
            P.profileDetection = "Talent points (RUIN Codex): " .. v
            return
        end
    end
end
M.SyncPlanner = syncPlanner
local plannerHooked
local function hookPlanner()
    local P = rawget(_G, "RuinousForeverPlanner")
    if plannerHooked or type(P) ~= "table" or type(P.AutoProfile) ~= "function" then return end
    plannerHooked = true
    hooksecurefunc(P, "AutoProfile", syncPlanner)
end
M.HookPlanner = hookPlanner

---------------------------------------------------------------------------
-- Item helpers
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
-- Bows, guns, crossbows, thrown and wands: their damage counts as ranged (RDPS).
local RANGED_LOC = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- Retail has no ranged slot: bows, guns and wands go in the main hand.
if R and R.client == "retail" then
    SLOTS.INVTYPE_RANGED, SLOTS.INVTYPE_RANGEDRIGHT, SLOTS.INVTYPE_THROWN = { 16 }, { 16 }, { 16 }
end
M.SLOTS, M.RANGED_LOC = SLOTS, RANGED_LOC
local SLOT_NAMES = { [1] = "head", [2] = "neck", [3] = "shoulders", [5] = "chest", [6] = "waist", [7] = "legs",
    [8] = "feet", [9] = "wrists", [10] = "hands", [11] = "ring 1", [12] = "ring 2", [13] = "trinket 1",
    [14] = "trinket 2", [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged" }

local function itemStats(link)
    if C_Item and C_Item.GetItemStats then return C_Item.GetItemStats(link) end
    if GetItemStats then return GetItemStats(link) end
    return nil
end

local function equipLoc(link)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return nil end
    return select(4, f(link))
end

local function itemIdFromLink(link)
    return tonumber(tostring(link):match("item:(%d+)"))
end

local function baseWeights(class, spec)
    local byClass = ns.SpecWeights[class or ""]
    return byClass and (byClass[spec or ""] or byClass[(ns.SpecOrder[class] or {})[1] or ""]) or ns.Weights[class or ""]
end

-- While leveling, a caster's mana is what runs out: a small pool, and drinking
-- between pulls. Intellect, Spirit and mana per 5 are worth more the lower your
-- level (about twice as much at 25, as at 60 from 60 on), against spell power and healing.
local MANA_SPECS = { PRIEST = true, MAGE = true, WARLOCK = true, ["DRUID:Balance"] = true, ["DRUID:Restoration"] = true,
                     ["SHAMAN:Elemental"] = true, ["SHAMAN:Restoration"] = true, ["PALADIN:Holy"] = true }
local leveled = {}
function M.ManaFactor(level)
    level = tonumber(level) or 60
    return math.max(1, math.min(2.5, 1 + 1.5 * (60 - level) / 50))
end
local function weightsFor(class, spec, level)
    local w = baseWeights(class, spec)
    if not w or not (MANA_SPECS[class or ""] or MANA_SPECS[(class or "") .. ":" .. (spec or "")]) then return w end
    level = level or (UnitLevel and UnitLevel("player")) or 60
    local f = M.ManaFactor(level)
    if f <= 1 then return w end
    local k = tostring(class) .. ":" .. tostring(spec) .. ":" .. tostring(level)
    if leveled[k] then return leveled[k] end
    local out = {}
    for stat, v in pairs(w) do out[stat] = v end
    for _, stat in ipairs({ "INT", "SPI", "MP5" }) do if out[stat] then out[stat] = out[stat] * f end end
    leveled[k] = out
    return out
end
M.WeightsFor = weightsFor

-- An item's value for a class and spec: the item API's stats plus its
-- tooltip's "Equip:" lines (spell damage and healing, crit, hit, attack
-- power, mana per 5...), weighed by the spec's stat weights.
local function score(link, class, spec)
    local stats = ns.ItemStats.Read(link)
    if not stats then return nil end
    class = class or myClass()
    spec = spec or mySpec()
    local w = weightsFor(class, spec)
    if not w then return nil end
    return ns.ItemStats.Score(stats, w, class, spec, RANGED_LOC[equipLoc(link) or ""] == true)
end
M.Score = score
function M.SlotName(slot) return SLOT_NAMES[slot] end
-- for RUIN Exchange's watch list: your Best in Slot pieces that can be bought
function M:BisBuyable() return ns.Gear and ns.Gear.Buyable and ns.Gear.Buyable() or {} end

local function sameItem(a, b)
    return a and b and itemIdFromLink(a) == itemIdFromLink(b)
end

-- Ruinous Forever Planner, when it's loaded, does the gear comparing: its
-- tooltip lines replace Codex's, and Codex's answers to other modules
-- (Compare, IsUpgrade) come from the planner, so RUIN gives one verdict.
local function planner()
    local P = rawget(_G, "RuinousForeverPlanner")
    if type(P) == "table" and type(P.CompareEquipment) == "function" and type(P.ItemDetails) == "function"
        and type(P.WeightedStatScore) == "function" then
        return P
    end
    return nil
end
function M.PlannerHandlesGear() return planner() ~= nil end

-- Weapons are compared as a set: a two-hander against your main hand plus off
-- hand, a one-hander against the two-hander you wield, and the off hand slot
-- only for a class that can wield two weapons.
local WEAPON_LOC = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true,
                     INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local OFFHAND_LOC = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local function canDualWield()
    local f = rawget(_G, "CanDualWield")
    if f then
        local ok, v = pcall(f)
        if ok and v ~= nil then return v and true or false end
    end
    local c = myClass()
    return c == "WARRIOR" or c == "ROGUE" or c == "HUNTER"
end
M.CanDualWield = canDualWield

-- Your best off hand, for a one-hander weighed against the two-hander you
-- wield: the best-scoring off hand piece you could put on (a shield for a
-- class that uses them, a held item, or an off hand weapon if you can wield
-- two) in your bags or your bank (the bank as last seen open).
local SHIELD_CLASS = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local function bankKey() return UnitGUID and UnitGUID("player") or "me" end
local function bagSlots()
    local CC = rawget(_G, "C_Container")
    return CC, (CC and CC.GetContainerNumSlots), (CC and CC.GetContainerItemLink)
end
local function bankBagIds()
    local ids = { -1 }
    local first = (rawget(_G, "NUM_BAG_SLOTS") or 4) + 1
    for b = first, first + (rawget(_G, "NUM_BANKBAGSLOTS") or 7) - 1 do ids[#ids + 1] = b end
    local BI = Enum and Enum.BagIndex
    if BI then
        for i = 1, 6 do
            local id = BI["CharacterBankTab_" .. i]
            if id then ids[#ids + 1] = id end
        end
    end
    return ids
end
local function readBank()
    local CC, num, getLink = bagSlots()
    if not (num and getLink) then return end
    local out = {}
    for _, bag in ipairs(bankBagIds()) do
        local ok, n = pcall(num, bag)
        for slot = 1, (ok and n or 0) do
            local link = getLink(bag, slot)
            if link then out[#out + 1] = link end
        end
    end
    db.bank = type(db.bank) == "table" and db.bank or {}
    db.bank[bankKey()] = out
end
M.ReadBank = readBank

local function canUseOffhand(link)
    local loc = equipLoc(link)
    if loc == "INVTYPE_HOLDABLE" then -- anyone
    elseif loc == "INVTYPE_SHIELD" then if not SHIELD_CLASS[myClass() or ""] then return false end
    elseif loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_WEAPON" then if not canDualWield() then return false end
    else return false end
    local minLevel = select(5, GetItemInfo(link))
    if minLevel and UnitLevel and minLevel > (UnitLevel("player") or 0) then return false end
    return true
end

local function bestOffhand(except)
    local CC, num, getLink = bagSlots()
    local links = {}
    if num and getLink then
        for bag = 0, (rawget(_G, "NUM_BAG_SLOTS") or 4) do
            for slot = 1, num(bag) or 0 do
                local l = getLink(bag, slot)
                if l then links[#links + 1] = l end
            end
        end
    end
    for _, l in ipairs(type(db.bank) == "table" and db.bank[bankKey()] or {}) do links[#links + 1] = l end
    local best, bestScore
    local skip = except and itemIdFromLink(except)
    for _, l in ipairs(links) do
        if itemIdFromLink(l) ~= skip and canUseOffhand(l) then
            local sc = score(l)
            if sc and sc > 0 and (not bestScore or sc > bestScore) then best, bestScore = l, sc end
        end
    end
    return best, bestScore
end
M.BestOffhand = bestOffhand

local function pctOf(new, base, label)
    if base <= 0 then return "noscore", label end
    return (new - base) / base * 100, label
end

local function compareHands(link, loc, new)
    local mh, oh = GetInventoryItemLink("player", 16), GetInventoryItemLink("player", 17)
    if (mh and sameItem(mh, link)) or (oh and sameItem(oh, link)) then return "same" end
    local twoHander = mh and equipLoc(mh) == "INVTYPE_2HWEAPON"
    local ms = mh and (score(mh) or 0) or 0
    local os = oh and (score(oh) or 0) or 0
    if loc == "INVTYPE_2HWEAPON" then
        if not mh and not oh then return "empty", "main hand" end
        return pctOf(new, ms + os, oh and "main hand + off hand" or (twoHander and "two-hander" or "main hand"))
    end
    if OFFHAND_LOC[loc] then
        if loc == "INVTYPE_WEAPONOFFHAND" and not canDualWield() then return nil end
        if twoHander then return "twohander", "two-hander" end
        if not oh then return "empty", "off hand" end
        return pctOf(new, os, "off hand")
    end
    -- a one-hand or main hand weapon
    if twoHander then
        -- with your best off hand from your bags or bank, against the whole two-hander
        local ohLink, ohScore = bestOffhand(link)
        if ohLink then
            local name = GetItemInfo(ohLink) or "your best off hand"
            return pctOf(new + ohScore, ms, "two-hander (with " .. name .. " in the off hand)")
        end
        return pctOf(new, ms, "two-hander (your off hand would be empty)")
    end
    local ohIsWeapon = oh and (equipLoc(oh) == "INVTYPE_WEAPON" or equipLoc(oh) == "INVTYPE_WEAPONOFFHAND")
    if loc == "INVTYPE_WEAPON" and canDualWield() and (not oh or ohIsWeapon) then
        -- either hand: against the weaker one
        if not mh then return "empty", "main hand" end
        if not oh then return "empty", "off hand" end
        if os < ms then return pctOf(new, os, "off hand") end
    end
    if not mh then return "empty", "main hand" end
    return pctOf(new, ms, "main hand")
end

-- The planner's comparison, in Codex's terms.
local function oneHandVsTwoHander(link)
    local loc = equipLoc(link)
    if loc ~= "INVTYPE_WEAPON" and loc ~= "INVTYPE_WEAPONMAINHAND" then return false end
    local mh = GetInventoryItemLink("player", 16)
    return mh and equipLoc(mh) == "INVTYPE_2HWEAPON" and not sameItem(mh, link) and true or false
end
local function plannerCompare(P, link)
    if oneHandVsTwoHander(link) then
        -- the planner weighs a one-hander alone against the two-hander; Codex
        -- adds your best off hand, so the two are compared as wholes
        local new = score(link)
        if new and new > 0 then return compareHands(link, equipLoc(link), new) end
    end
    local ok, d = pcall(P.ItemDetails, link)
    if not ok or type(d) ~= "table" or not d.equipLoc then return nil end
    local loc = d.equipLoc
    local slots = SLOTS[loc]
    if not slots then return nil end
    if loc == "INVTYPE_WEAPON" then slots = canDualWield() and { 16, 17 } or { 16 } end
    if RANGED_LOC[loc] then slots = { 18 } end
    local best, bestLabel
    for _, slot in ipairs(slots) do
        local eq = GetInventoryItemLink("player", slot)
        if eq and sameItem(eq, link) then return "same" end
        local okc, cmp = pcall(P.CompareEquipment, slot, d, P.WeightedStatScore)
        if okc and type(cmp) == "table" and type(cmp.before) == "number" and type(cmp.after) == "number" then
            local label = cmp.hands and "main hand + off hand" or SLOT_NAMES[slot]
            local r
            if cmp.before <= 0 then r = cmp.empty and "empty" or "noscore"
            else r = (cmp.after - cmp.before) / cmp.before * 100 end
            if type(r) ~= "number" then return r, label end
            if not best or r > best then best, bestLabel = r, label end
        end
    end
    return best, bestLabel
end

-- How an item compares with what you wear: pct (or "empty" / "noscore"),
-- the slot it was compared against, and a debug line.
local function compare(link)
    local P = planner()
    if P then return plannerCompare(P, link) end
    local loc = equipLoc(link)
    local slots = SLOTS[loc or ""]
    if not slots then return nil end
    local new = score(link)
    if not new then return nil, nil, "Codex debug: no stats readable for this item" end
    if new <= 0 then return nil, nil, "Codex debug: no stats your spec weighs" end
    if WEAPON_LOC[loc] and not RANGED_LOC[loc] then
        local r, label = compareHands(link, loc, new)
        return r, label, ("Codex debug: %s vs %s, %s weights, this=%.1f"):format(loc, tostring(label), tostring(mySpec()), new)
    end

    -- Compare against the weakest item in the slot(s) it can go in.
    local weakest, weakestSlot, weakestScore, detail = nil, nil, nil, {}
    for _, slot in ipairs(slots) do
        local eq = GetInventoryItemLink("player", slot)
        if eq and sameItem(eq, link) then return "same" end      -- you're hovering the item you wear
        local s = eq and score(eq)
        detail[#detail + 1] = ("%s=%s"):format(SLOT_NAMES[slot] or slot, eq and (s and ("%.1f"):format(s) or "no stats") or "empty")
        local cmp = eq and (s or 0) or -1                    -- empty slot ranks lowest
        if weakest == nil or cmp < weakestScore then weakest, weakestSlot, weakestScore = eq or false, slot, cmp end
    end
    local dbg = ("Codex debug: %s %s, %s weights, this=%.1f, %s"):format(loc, weakestSlot and SLOT_NAMES[weakestSlot] or "?",
        tostring(mySpec()), new, table.concat(detail, ", "))
    if weakest == false then return "empty", weakestSlot, dbg end
    if weakestScore <= 0 then return "noscore", weakestSlot, dbg end
    return (new - weakestScore) / weakestScore * 100, weakestSlot, dbg
end

-- Returns the tooltip line, plus a debug line describing the comparison.
local function upgradeLine(link)
    -- Ruinous Forever Planner's tooltip lines cover it, except a one-hander
    -- against your two-hander, which Codex weighs with your best off hand
    if planner() and not oneHandVsTwoHander(link) then return nil end
    local pct, slot, dbg = compare(link)
    if pct == nil or pct == "same" then return nil, dbg end
    local slotName = type(slot) == "string" and slot or SLOT_NAMES[slot] or "that slot"
    if pct == "twohander" then return ("%sCodex: off hand (you're wielding a two-hander)|r"):format(C.dim), dbg end
    if pct == "empty" then return ("%sCodex: upgrade (nothing in %s)|r"):format(C.good, slotName), dbg end
    if pct == "noscore" then
        return ("%sCodex: upgrade (your %s item has no stats Codex weighs)|r"):format(C.good, slotName), dbg
    end
    local spec = mySpec()
    if pct >= 1 then return ("%sCodex: +%d%% upgrade over your %s|r %s(%s)|r"):format(C.good, pct, slotName, C.dim, spec or "rough"), dbg end
    if pct <= -1 then return ("%sCodex: %d%% vs your %s|r"):format(C.bad, pct, slotName), dbg end
    return ("%sCodex: about the same as your %s|r"):format(C.dim, slotName), dbg
end

local function dropSources(id)
    local out = {}
    for inst, items in pairs(db.drops) do
        local e = items[id]
        if e then out[#out + 1] = { inst = inst, n = e.n or 1 } end
    end
    table.sort(out, function(a, b) return a.n > b.n end)
    return out
end

local function dropLine(link)
    local id = itemIdFromLink(link)
    if not id then return nil end
    local src = dropSources(id)[1]
    if src then return ("%sCodex: drops in %s (looted %dx by RUIN)|r"):format(C.gold, src.inst, src.n) end
    return nil
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function onTooltip(tooltip)
    if not db or not db.tooltip then return end
    local link
    if TooltipUtil and TooltipUtil.GetDisplayedItem then
        link = select(2, TooltipUtil.GetDisplayedItem(tooltip))
    elseif tooltip.GetItem then
        link = select(2, tooltip:GetItem())
    end
    if not link or (issecretvalue and issecretvalue(link)) then return end
    local ok, line, dbg = pcall(upgradeLine, link)
    if ok and line then tooltip:AddLine(line) end
    if ok and dbg and RUIN_DB and RUIN_DB.settings and RUIN_DB.settings.debug then
        tooltip:AddLine(C.dim .. dbg .. "|r", nil, nil, nil, true)
    end
    local ok2, line2 = pcall(dropLine, link)
    if ok2 and line2 then tooltip:AddLine(line2) end
    if ns.Wishlist then
        local ok3, line3 = pcall(ns.Wishlist.TooltipLine, itemIdFromLink(link))
        if ok3 and line3 then tooltip:AddLine(line3, nil, nil, nil, true) end
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onTooltip)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetItem", onTooltip)
end

---------------------------------------------------------------------------
-- Learning drops: loot inside a dungeon or raid is shared with RUIN. Your
-- own loot always; a groupmate's who doesn't run RUIN by one RUIN member of
-- the group; members who were offline catch up when they connect.
---------------------------------------------------------------------------
local refreshPage = function() end

local function recordDrop(inst, id)
    db.drops[inst] = db.drops[inst] or {}
    local e = db.drops[inst][id] or { n = 0 }
    e.n, e.t = e.n + 1, GetServerTime()
    db.drops[inst][id] = e
    refreshPage()
end

local function qualityOf(id, link)
    if C_Item and C_Item.GetItemQualityByID then
        local q = C_Item.GetItemQualityByID(id)
        if q then return q end
    end
    local q = GetItemInfo and select(3, GetItemInfo(id))
    if q then return q end
    local iq = link:match("|cnIQ(%d):")
    if iq then return tonumber(iq) end
    local colors = { ff9d9d9d = 0, ffffffff = 1, ff1eff00 = 2, ff0070dd = 3, ffa335ee = 4, ffff8000 = 5 }
    return colors[(link:match("|c(%x%x%x%x%x%x%x%x)") or ""):lower()]
end

-- Which lines are real loot: "X receives loot: [item]." and "You receive loot:
-- [item]." (and their "xN" forms). Items handed out by quests, crafting or
-- the roll system's "won"/"selected Need" lines don't count.
local lootPatterns
local function toPattern(g)
    g = g:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1")
    return "^" .. g:gsub("%%s", "(.+)"):gsub("%%d", "%%d+") .. "$"
end
local function buildPatterns()
    lootPatterns = {}
    local function add(g, self)
        if type(g) == "string" and g ~= "" then lootPatterns[#lootPatterns + 1] = { p = toPattern(g), self = self } end
    end
    add(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", true)
    add(LOOT_ITEM_SELF or "You receive loot: %s.", true)
    add(LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d.", false)
    add(LOOT_ITEM or "%s receives loot: %s.", false)
end

-- The looter of a loot line ("me" for your own), or nil if it isn't a loot line.
local function parseLoot(text)
    if not lootPatterns then buildPatterns() end
    for _, lp in ipairs(lootPatterns) do
        local a, b = text:match(lp.p)
        if a then
            if lp.self then return "me", a end
            return a, b
        end
    end
    return nil
end

local function short(n) return (tostring(n or ""):gsub("%-.*$", "")) end

-- RUIN members online, by short name (lower case).
-- (compared by the first word: WoW Forever's unit names leave the second out,
-- "Asterion" for "Asterion Sumarr", and rosters and chat don't)
local function first1(n) return (short(n):match("^%S+") or ""):lower() end
local function ruinNames()
    local set = {}
    for _, p in ipairs(R:GetOnlineMembers() or {}) do if p.name then set[first1(p.name)] = true end end
    return set
end

-- Your group, by short name (you included).
local function groupNames()
    local out = { short(R:GetPlayer().name) }
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local raid = IsInRaid and IsInRaid()
    for k = 1, n do
        local unit = raid and ("raid" .. k) or ("party" .. k)
        local name = UnitName(unit)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) and first1(name) ~= first1(out[1]) then out[#out + 1] = short(name) end
    end
    return out
end

-- Should you report this player's loot? Your own always. Someone else's when
-- they don't run RUIN and you're the first RUIN member of the group by name,
-- so each drop is counted once however many RUIN members are there.
local function reportsFor(looter)
    local me = first1(R:GetPlayer().name)
    if looter == "me" or first1(looter) == me then return true end
    local ruin = ruinNames()
    if ruin[first1(looter)] then return false end           -- their own RUIN reports it
    local first
    for _, n in ipairs(groupNames()) do
        local low = first1(n)
        if (ruin[low] or low == me) and (not first or low < first) then first = low end
    end
    return first == me
end
M.ReportsFor = reportsFor

local recent = {}          -- "id|looter" -> time, so the chat line and the encounter event count once
local function report(inst, id, looter, q)
    if not id or (q ~= nil and q < 2) then return end
    local key = id .. "|" .. first1(looter == "me" and R:GetPlayer().name or looter)
    if recent[key] and GetTime() - recent[key] < 15 then return end
    recent[key] = GetTime()
    recordDrop(inst, id)
    if shares("loot") then M:Send("DROP", { i = inst, id = id }, "ORG", nil, R.PRIORITY.BULK) end
end

local function inGroupInstance()
    if not IsInInstance then return false end
    local inInstance, kind = IsInInstance()
    return inInstance and (kind == "party" or kind == "raid")
end

local function onLoot(_, text, looterArg)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
    R.Items.RememberLinks(text)
    if not inGroupInstance() then return end
    local looter = parseLoot(text)
    if not looter then return end
    if looter ~= "me" and type(looterArg) == "string" and looterArg ~= "" and not (issecretvalue and issecretvalue(looterArg)) then
        looter = looterArg
    end
    if not reportsFor(looter) then return end
    local inst = GetInstanceInfo and GetInstanceInfo() or "Unknown"
    for link in text:gmatch("|H(item:[^|]+)|h") do
        local id = itemIdFromLink(link)
        report(inst, id, looter, id and qualityOf(id, text))
    end
end

-- Retail: boss loot also comes as an event, which still works where loot lines are hidden.
local function onEncounterLoot(_, _, itemID, itemLink, _, playerName)
    if not inGroupInstance() or type(playerName) ~= "string" or (issecretvalue and (issecretvalue(playerName) or issecretvalue(itemID))) then return end
    if not reportsFor(playerName) then return end
    local id = tonumber(itemID) or (type(itemLink) == "string" and itemIdFromLink(itemLink))
    report(GetInstanceInfo and GetInstanceInfo() or "Unknown", id, playerName, id and qualityOf(id, type(itemLink) == "string" and itemLink or ""))
end

-- What other players report is checked before it counts: the same report
-- from the same player twice in a few seconds (a boss kill: two minutes) counts once, each player
-- has a budget of reports every few minutes, and the catch-up totals another
-- member sends can't make a count jump past twice ours (plus a little).
local heard, budget = {}, {}
local function fresh(sender, what, window)
    local now = GetTime()
    local key = tostring(sender) .. "\31" .. what
    if heard[key] and now - heard[key] < (window or 15) then return false end
    heard[key] = now
    local b = budget[sender]
    if not b or now - b.t > 300 then b = { t = now, n = 0 }; budget[sender] = b end
    b.n = b.n + 1
    if b.n > 60 then return false end
    -- keep the tables small
    local n = 0
    for k, t in pairs(heard) do n = n + 1; if now - t > 300 then heard[k] = nil end end
    return true
end
local function capped(ours, theirs)
    ours = ours or 0
    return math.min(theirs, math.max(ours * 2, ours + 25))
end
M.CappedCount = capped

function M:OnDrop(d, sender)
    if type(d.i) ~= "string" or type(d.id) ~= "number" then return end
    if d.id < 1 or d.id > 10000000 or d.id ~= math.floor(d.id) or #d.i > 64 then return end
    if not fresh(sender, "d" .. d.i .. d.id) then return end
    recordDrop(d.i, d.id)
end

-- Members who were offline catch up: on connecting, ask; one member who
-- knows more answers with their drop counts, which merge by the larger count.
local lastHeard, sharePending = -999, false
local function knownCount()
    local n = 0
    for _, items in pairs(db.drops) do for _ in pairs(items) do n = n + 1 end end
    for _, bosses in pairs(db.kills or {}) do for _ in pairs(bosses) do n = n + 1 end end
    for _, m in pairs(db.mobs or {}) do for _ in pairs(m.items or {}) do n = n + 1 end end
    return n
end

function M:OnDropAsk(d)
    if sharePending or knownCount() <= (tonumber(d.n) or 0) then return end
    sharePending = true
    local asked = GetTime()
    C_Timer.After(3 + math.random() * 10, function()
        sharePending = false
        if lastHeard >= asked then return end
        for inst, items in pairs(db.drops) do
            local batch = {}
            for id, e in pairs(items) do
                batch[#batch + 1] = { id, e.n or 1 }
                if #batch >= 25 then M:Send("DROPS", { i = inst, l = batch }, "ORG", nil, R.PRIORITY.BULK); batch = {} end
            end
            if #batch > 0 then M:Send("DROPS", { i = inst, l = batch }, "ORG", nil, R.PRIORITY.BULK) end
        end
        M.SendTallies()
    end)
end

function M:OnDrops(d)
    lastHeard = GetTime()
    if type(d.i) ~= "string" or type(d.l) ~= "table" or #d.i > 64 then return end
    db.drops[d.i] = db.drops[d.i] or {}
    local changed = false
    for k, it in ipairs(d.l) do
        if k > 40 then break end
        local id, n = type(it) == "table" and tonumber(it[1]), type(it) == "table" and tonumber(it[2])
        if id and n and id >= 1 and id <= 10000000 and id == math.floor(id) and n >= 1 then
            local e = db.drops[d.i][id] or { n = 0 }
            n = capped(e.n, n)
            if n > (e.n or 0) then e.n, e.t = math.min(n, 9999), e.t or GetServerTime(); changed = true end
            db.drops[d.i][id] = e
        end
    end
    if changed then refreshPage() end
end

---------------------------------------------------------------------------
-- Kill and mob-loot tallies, for the Journal's reference numbers: how often
-- RUIN killed each boss (so a listed drop shows "3 of 12 kills"), and the
-- greens and blues in the loot windows of the dungeon's mobs (the General
-- list, with a drop chance per mob looted). Shared with the org like drops.
---------------------------------------------------------------------------
local function bossKey(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end

-- The dungeon's boss list (the journal's names), so encounter names that
-- differ a little ("Faldrim" vs "Faldrim Anvilmar") count for the right boss.
local function bossesOf(inst)
    local dg = M.FindDungeon and M:FindDungeon(inst)
    local out = {}
    if dg then
        for _, b in ipairs(dg.bosses or {}) do out[#out + 1] = b[1] end
        local loot = ns.Loot and ns.Loot.For(dg)
        for _, b in ipairs(loot and loot.bosses or {}) do out[#out + 1] = b.name end
    end
    return out
end

local function matchBoss(inst, name)
    local k = bossKey(name)
    if k == "" then return nil end
    for _, b in ipairs(bossesOf(inst)) do
        local bk = bossKey(b)
        if bk == k or (#k >= 4 and bk:find(k, 1, true)) or (#bk >= 4 and k:find(bk, 1, true)) then return b end
    end
    return nil
end
M.MatchBoss = matchBoss

-- The first RUIN member of your group by name reports for the group (you,
-- when you're alone or the only RUIN member), so a kill counts once.
local function iReportForGroup()
    local me = first1(R:GetPlayer().name)
    local ruin = ruinNames()
    local first
    for _, n in ipairs(groupNames()) do
        local low = first1(n)
        if (ruin[low] or low == me) and (not first or low < first) then first = low end
    end
    return first == nil or first == me
end

local function recordKill(inst, boss, n)
    db.kills[inst] = db.kills[inst] or {}
    db.kills[inst][boss] = (db.kills[inst][boss] or 0) + (n or 1)
    -- a dated log of the last week's kills, for the weekly recap
    db.killLog = type(db.killLog) == "table" and db.killLog or {}
    local t = GetServerTime()
    db.killLog[#db.killLog + 1] = { i = inst, b = boss, t = t }
    while #db.killLog > 0 and (t - (db.killLog[1].t or 0) > 8 * 86400 or #db.killLog > 600) do table.remove(db.killLog, 1) end
    refreshPage()
end

-- this week's boss kills by RUIN: total, and by dungeon or raid { [inst] = n }
function M.WeekKills(since)
    since = since or (GetServerTime() - 7 * 86400)
    local total, by = 0, {}
    for _, e in ipairs(db and db.killLog or {}) do
        if (e.t or 0) >= since then total = total + 1; by[e.i] = (by[e.i] or 0) + 1 end
    end
    return total, by
end

local recentKill = {}
local bossGUIDs = {}       -- boss corpses aren't counted as mobs
local function onBossDown(name, guid)
    if guid then bossGUIDs[guid] = true end
    if not inGroupInstance() then return end
    local inst = GetInstanceInfo and GetInstanceInfo() or "Unknown"
    local boss = matchBoss(inst, name)
    if not boss then return end
    local k = inst .. "|" .. bossKey(boss)
    if recentKill[k] and GetTime() - recentKill[k] < 300 then return end
    recentKill[k] = GetTime()
    if not iReportForGroup() then return end
    recordKill(inst, boss)
    if shares("loot") then M:Send("KILL", { i = inst, b = boss }, "ORG", nil, R.PRIORITY.BULK) end
end

local function okText(s, max) return type(s) == "string" and s ~= "" and #s <= (max or 64) and not (issecretvalue and issecretvalue(s)) end

function M:OnKill(d, sender)
    if not okText(d.i) or not okText(d.b) then return end
    if not fresh(sender, "k" .. d.i .. d.b, 120) then return end
    recordKill(d.i, d.b)
end

-- ENCOUNTER_END (encounterID, name, difficulty, size, success)
local function onEncounterEnd(_, _, name, _, _, success)
    if success == 1 or success == true then onBossDown(name) end
end

-- WoW Forever: a boss dying in the combat log (its dungeons may have no encounters)
local function onCombatLog()
    if not CombatLogGetCurrentEventInfo then return end
    local _, sub, _, _, _, _, _, guid, name = CombatLogGetCurrentEventInfo()
    if sub ~= "UNIT_DIED" or not okText(name) or not inGroupInstance() then return end
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or not guid:find("^Creature") then return end
    local inst = GetInstanceInfo and GetInstanceInfo() or "Unknown"
    if matchBoss(inst, name) then onBossDown(name, guid) end
end

-- Mob loot windows: every corpse RUIN members open inside counts once, and
-- each green or blue in it counts as a drop from the dungeon's mobs.
local seenCorpse = {}
local pendingMobs = {}     -- inst -> { n = corpses, items = { [id] = n } } not yet sent
local flushQueued = false

local function mobsOf(inst)
    db.mobs[inst] = db.mobs[inst] or { n = 0, items = {} }
    db.mobs[inst].items = db.mobs[inst].items or {}
    return db.mobs[inst]
end

local function flushMobs()
    flushQueued = false
    if not shares("loot") then pendingMobs = {}; return end
    for inst, p in pairs(pendingMobs) do
        local batch = {}
        for id, n in pairs(p.items) do
            batch[#batch + 1] = { id, n }
            if #batch >= 25 then M:Send("MOBS", { i = inst, n = 0, l = batch }, "ORG", nil, R.PRIORITY.BULK); batch = {} end
        end
        M:Send("MOBS", { i = inst, n = p.n, l = batch }, "ORG", nil, R.PRIORITY.BULK)
    end
    pendingMobs = {}
end
M.FlushMobs = flushMobs

local function isCorpse(guid)
    return type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and (guid:find("^Creature") or guid:find("^Vehicle")) ~= nil
end

local function onLootOpened()
    if not inGroupInstance() or not GetNumLootItems or not GetLootSlotLink then return end
    local inst = GetInstanceInfo and GetInstanceInfo() or "Unknown"
    local tguid = UnitGUID and UnitGUID("target")
    if isCorpse(tguid) and UnitName and matchBoss(inst, UnitName("target")) then bossGUIDs[tguid] = true end
    local corpses, found = {}, {}
    for slot = 1, GetNumLootItems() or 0 do
        local srcs = GetLootSourceInfo and { GetLootSourceInfo(slot) } or {}
        local guid = srcs[1]
        if not isCorpse(guid) then
            guid = (UnitIsDead and UnitIsDead("target") and isCorpse(tguid)) and tguid or nil
        end
        if guid and not bossGUIDs[guid] and not seenCorpse[guid] then
            for k = 1, #srcs, 2 do if isCorpse(srcs[k]) and not bossGUIDs[srcs[k]] then corpses[srcs[k]] = true end end
            corpses[guid] = true
            local link = GetLootSlotLink(slot)
            local id = type(link) == "string" and not (issecretvalue and issecretvalue(link)) and itemIdFromLink(link)
            local q = id and qualityOf(id, link)
            if id and (q == 2 or q == 3) then found[#found + 1] = id end
        end
    end
    local n = 0
    for guid in pairs(corpses) do seenCorpse[guid] = true; n = n + 1 end
    if n == 0 then return end
    local m = mobsOf(inst)
    pendingMobs[inst] = pendingMobs[inst] or { n = 0, items = {} }
    local p = pendingMobs[inst]
    m.n, p.n = m.n + n, p.n + n
    for _, id in ipairs(found) do
        m.items[id] = (m.items[id] or 0) + 1
        p.items[id] = (p.items[id] or 0) + 1
    end
    refreshPage()
    if not flushQueued then
        flushQueued = true
        C_Timer.After(30, flushMobs)
    end
end
M.OnLootOpened = onLootOpened

function M:OnMobs(d, sender)
    if not okText(d.i) or type(d.l) ~= "table" then return end
    local n = tonumber(d.n) or 0
    if n < 0 or n > 500 or n ~= math.floor(n) then return end
    if not fresh(sender, "m" .. d.i .. n .. #d.l) then return end
    local m = mobsOf(d.i)
    m.n = m.n + n
    for k, it in ipairs(d.l) do
        if k > 40 then break end
        local id, c = type(it) == "table" and tonumber(it[1]), type(it) == "table" and tonumber(it[2])
        if id and c and id >= 1 and id <= 10000000 and id == math.floor(id) and c >= 1 and c <= 500 then
            m.items[id] = (m.items[id] or 0) + c
        end
    end
    refreshPage()
end

-- catch-up: totals, merged by the larger count (like drops)
function M:OnTally(d)
    lastHeard = GetTime()
    if not okText(d.i) then return end
    local changed = false
    if type(d.k) == "table" then
        db.kills[d.i] = db.kills[d.i] or {}
        for k, it in ipairs(d.k) do
            if k > 40 then break end
            local b, n = type(it) == "table" and it[1], type(it) == "table" and tonumber(it[2])
            if okText(b) and n and n >= 1 and n == math.floor(n) then n = capped(db.kills[d.i][b], n) end
            if okText(b) and n and n >= 1 and n == math.floor(n) and n > (db.kills[d.i][b] or 0) then
                db.kills[d.i][b] = math.min(n, 99999); changed = true
            end
        end
    end
    local mn = tonumber(d.m)
    if mn or type(d.l) == "table" then
        local m = mobsOf(d.i)
        if mn and mn == math.floor(mn) then mn = capped(m.n, mn) end
        if mn and mn == math.floor(mn) and mn > m.n then m.n = math.min(mn, 9999999); changed = true end
        for k, it in ipairs(type(d.l) == "table" and d.l or {}) do
            if k > 40 then break end
            local id, n = type(it) == "table" and tonumber(it[1]), type(it) == "table" and tonumber(it[2])
            if id and n and id >= 1 and id <= 10000000 and id == math.floor(id) and n >= 1 then n = capped(m.items[id], n) end
            if id and n and id >= 1 and id <= 10000000 and id == math.floor(id) and n >= 1 and n > (m.items[id] or 0) then
                m.items[id] = math.min(n, 9999999); changed = true
            end
        end
    end
    if changed then refreshPage() end
end

function M.SendTallies()
    for inst, bosses in pairs(db.kills) do
        local list = {}
        for b, n in pairs(bosses) do list[#list + 1] = { b, n } end
        if #list > 0 then M:Send("TALLY", { i = inst, k = list }, "ORG", nil, R.PRIORITY.BULK) end
    end
    for inst, m in pairs(db.mobs) do
        local batch, first = {}, true
        for id, n in pairs(m.items or {}) do
            batch[#batch + 1] = { id, n }
            if #batch >= 25 then
                M:Send("TALLY", { i = inst, m = first and m.n or nil, l = batch }, "ORG", nil, R.PRIORITY.BULK)
                batch, first = {}, false
            end
        end
        if first or #batch > 0 then M:Send("TALLY", { i = inst, m = first and m.n or nil, l = batch }, "ORG", nil, R.PRIORITY.BULK) end
    end
end

local function itemInfo(id)
    if not GetItemInfo then return nil end
    -- not on the client yet: ask through Core's queue (a loot list asks for
    -- a hundred items at once) instead of straight to the server
    if R.Items.IsCached and not R.Items.IsCached(tonumber(id) or id) then
        R.Items.Request(tonumber(id) or id)
        return nil
    end
    local name, link, quality, _, minLevel = GetItemInfo(id)
    if not name then R.Items.Request(tonumber(id) or id) end
    return name, link, quality, minLevel
end

-- For other modules (Exchange's bag sweep, Core's party dungeon signal): how
-- an item compares with your gear, counting its "Equip:" spell damage and
-- healing lines. Takes an item link or an item id. Returns a percentage,
-- "empty", "noscore", "same", or nil (unknown, or the item isn't loaded yet).
function M:Compare(link)
    if type(link) == "number" then link = "item:" .. math.floor(link) end
    if type(link) ~= "string" then return nil end
    local ok, pct = pcall(compare, link)
    if ok then return pct end
end

-- true = an upgrade for your spec, false = not, nil = Codex can't tell.
function M:IsUpgrade(link)
    local pct = self:Compare(link)
    if pct == "empty" or pct == "noscore" then return true end
    if pct == "same" then return false end
    if type(pct) == "number" then return pct >= 1 end
    return nil
end

---------------------------------------------------------------------------
-- Raid planning with RUIN Muster
---------------------------------------------------------------------------
-- Post a joint RUIN run of a dungeon (5 players) or a raid (10, 20 or 40)
-- to RUIN Muster, where everyone signs up by role.
function M:PlanRun(entry, when, size, isRaid)
    local mu = R:GetModule("Muster")
    if not mu or not mu.Create then return self:Print("Install RUIN Muster to schedule runs.") end
    if mu.CanPost and not mu:CanPost() then return self:Print("Only officers schedule runs (or switch on Muster's practice mode).") end
    if not entry then return end
    if not isRaid then size = 5 end
    local need = isRaid and (RAID_NEED[size] or RAID_NEED[20]) or { 1, 1, 3 }
    return mu:Create(entry.name, when, { kind = isRaid and "Raid" or "Dungeon", size = tostring(size),
                                         need = { need[1], need[2], need[3] },
                                         desc = ("Joint %d-player %s, planned in Codex."):format(size, entry.name) })
end

function M:PlanRaid(raid, when, size) return self:PlanRun(raid, when, size, true) end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
-- The item's link or name (never a bare ID): Core remembers names it has
-- seen, and a loot list's own name stands in until the game sends the item.
local function itemText(id, fallback)
    return R.Items.Text(id, fallback)
end

local function chanceText(it)
    return it.chance and (C.dim .. ("  %s%%"):format(it.chance % 1 == 0 and ("%d"):format(it.chance) or ("%.1f"):format(it.chance)) .. "|r") or ""
end

local function seenText(seen, id)
    local e = seen and seen[id]
    return e and ("  " .. C.good .. "looted " .. (e.n or 1) .. "x by RUIN|r") or ""
end

local function pctText(n, of)
    local p = n / of * 100
    if p >= 10 or p == math.floor(p) then return ("%d%%"):format(math.floor(p + 0.5)) end
    return ("%.1f%%"):format(p)
end

-- the reference tracker after a listed drop: "3/12 kills · 25%"
local function trackText(seen, id, kills)
    local n = id and seen and seen[id] and (seen[id].n or 1) or 0
    if kills and kills > 0 then
        return "  " .. C.dim .. ("%d/%d kill%s"):format(math.min(n, kills), kills, kills == 1 and "" or "s")
            .. " · " .. pctText(math.min(n, kills), kills) .. "|r"
    end
    return n > 0 and seenText(seen, id) or ""
end

-- An item's link for the tooltip: the game's own, or "item:<id>" (the
-- tooltip loads it from the server), or nil when only its name is known.
local function linkFor(id)
    if not id then return nil end
    local _, link = itemInfo(id)
    return link or ("item:" .. id)
end

-- A listed name the game already knows (seen in a bag, chat or the AH).
local function idByName(name)
    if type(name) ~= "string" or name == "" or not GetItemInfo then return nil end
    local _, link = GetItemInfo(name)
    return type(link) == "string" and itemIdFromLink(link) or nil
end

-- The journal page for one dungeon or raid: where it is, what's known about
-- it (quests, attunement, set, quest XP, notes), each boss with its tips and
-- the loot it drops (from loot data files), other drops, then drops RUIN
-- members looted that no list has yet.
local STATUS_TEXT = { complete = "fully documented", strong = "well documented", partial = "partly documented",
                      story_only = "story only, no boss list yet", minimal = "little published yet" }

---------------------------------------------------------------------------
-- Every dungeon's loot, read while you play from a quest database addon
-- when one is installed (nothing of it is copied into RUIN): which NPCs stand in each
-- dungeon (their spawns), then which items those NPCs drop. Built once in
-- the background over a few seconds, saved, and built again only when the
-- database changes. Bosses and rares get their own lists; the rest is
-- "Trash", leaving out world drops (items most of whose droppers are
-- outside the dungeon) and anything that isn't gear, a recipe or a quest item.
---------------------------------------------------------------------------
local QL = { state = "idle" }
M.DungeonLoot = QL
local KEEP_CLASS = { [2] = true, [4] = true, [9] = true, [12] = true }   -- weapon, armor, recipe, quest
local BOSS_WORLD_DROP = 40       -- a boss drop with more droppers than this anywhere is a world drop

-- The database addon's tables (contract 4), or the other kind's own.
local function lootSource()
    local lib = rawget(_G, "LibQuestieDB")
    if type(lib) == "table" and type(lib.RequireContract) == "function" then
        local ok, compatible = pcall(lib.RequireContract, 4)
        local N, I = lib.Npc, lib.Item
        if ok and compatible and type(N) == "table" and type(I) == "table" and type(N.GetAllIds) == "function"
            and type(I.GetAllIds) == "function" and type(N.Get) == "function" and type(I.Get) == "function" then
            return { name = "quest database", addon = "QuestieDB",
                     npcs = function() return N.GetAllIds() end, items = function() return I.GetAllIds() end,
                     npc = function(id, f) return N.Get(id, f) end, item = function(id, f) return I.Get(id, f) end }
        end
    end
    local loader = rawget(_G, "QuestieLoader")
    if type(loader) == "table" and type(loader.ImportModule) == "function" then
        local ok, Q = pcall(loader.ImportModule, loader, "QuestieDB")
        if ok and type(Q) == "table" and type(Q.QueryNPCSingle) == "function" and type(Q.QueryItemSingle) == "function"
            and type(Q.NPCPointers) == "table" and type(Q.ItemPointers) == "table" then
            local function list(t) local out = {}; for id in pairs(t) do out[#out + 1] = id end; table.sort(out); return out end
            return { name = "quest database", addon = "Questie",
                     npcs = function() return list(Q.NPCPointers) end, items = function() return list(Q.ItemPointers) end,
                     npc = function(id, f) return Q.QueryNPCSingle(id, f) end, item = function(id, f) return Q.QueryItemSingle(id, f) end }
        end
    end
    return nil
end
QL.Source = function() local s = lootSource(); return s and s.name end

local function allEntries()
    local out = {}
    for _, list in ipairs({ ns.Dungeons or {}, ns.Raids or {} }) do
        for _, dg in ipairs(list) do out[#out + 1] = dg end
    end
    return out
end

-- A wing (Scarlet Monastery's Graveyard...) is its own entry; the quest
-- database, Pathfinder and the game's instance name may know only the whole
-- place (its group).
local function dataName(dg) return dg.group or dg.name end
M.DataName = dataName
local function siblingsOf(dg)
    local out = {}
    if not dg.group then return out end
    for _, o in ipairs(ns.Dungeons or {}) do if o ~= dg and o.group == dg.group then out[#out + 1] = o end end
    return out
end

local function stampOf(src, nNpc, nItem)
    local ver = ""
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    if getMeta then
        local ok, v = pcall(getMeta, src.addon, "Version")
        ver = ok and tostring(v or "") or ""
    end
    local areas = {}
    for _, dg in ipairs(allEntries()) do for _, a in ipairs(dg.areas or {}) do areas[#areas + 1] = a end end
    return ("%s:%s:%d:%d:%d:3"):format(src.name, ver, nNpc, nItem, #areas)
end

local function safe(f, id, field)
    local ok, v = pcall(f, id, field)
    if ok then return v end
end

-- Build the lists in a coroutine, a few hundred records per frame.
local function build(src)
    local areaOf = {}
    for _, dg in ipairs(allEntries()) do for _, a in ipairs(dg.areas or {}) do areaOf[a] = dataName(dg) end end
    local npcs, items = src.npcs(), src.items()
    local stamp = stampOf(src, #npcs, #items)
    if db.qloot and db.qloot.stamp == stamp then return db.qloot end
    local inside, npcInfo = {}, {}       -- npc -> dungeon name; npc -> { name, rank, level }
    for i, id in ipairs(npcs) do
        local spawns = safe(src.npc, id, "spawns")
        if type(spawns) == "table" then
            for area in pairs(spawns) do
                local d = areaOf[area]
                if d then inside[id] = d; break end
            end
        end
        if inside[id] then
            npcInfo[id] = { safe(src.npc, id, "name"), tonumber(safe(src.npc, id, "rank")) or 0, tonumber(safe(src.npc, id, "minLevel")) or 0 }
        end
        if i % 400 == 0 then coroutine.yield() end
    end
    local out = { stamp = stamp, d = {} }
    for i, id in ipairs(items) do
        local drops = safe(src.item, id, "npcDrops")
        if type(drops) == "table" and #drops > 0 then
            local byDungeon
            for _, n in ipairs(drops) do
                local d = inside[n]
                if d then
                    byDungeon = byDungeon or {}
                    local l = byDungeon[d] or {}
                    l[#l + 1] = n
                    byDungeon[d] = l
                end
            end
            if byDungeon then
                local class = tonumber(safe(src.item, id, "class"))
                if KEEP_CLASS[class] then
                    local name = safe(src.item, id, "name")
                    local ilvl = tonumber(safe(src.item, id, "itemLevel")) or 0
                    for d, list in pairs(byDungeon) do
                        local e = out.d[d] or { npcs = {}, items = {} }
                        out.d[d] = e
                        for _, n in ipairs(list) do e.npcs[n] = npcInfo[n] end
                        e.items[#e.items + 1] = { id, type(name) == "string" and name or nil, class, ilvl, #drops, list }
                    end
                end
            end
        end
        if i % 400 == 0 then coroutine.yield() end
    end
    return out
end

-- Start reading (once); refreshes the Journal when done.
function QL.Start()
    if QL.state ~= "idle" then return end
    local src = lootSource()
    if not src then return end
    QL.state = "building"
    local co = coroutine.create(build)
    local function step()
        local ok, res = coroutine.resume(co, src)
        if not ok then
            QL.state, QL.err = "failed", tostring(res)
            return
        end
        if coroutine.status(co) == "dead" then
            db.qloot = res
            QL.state = "ready"
            refreshPage()
            return
        end
        C_Timer.After(0, step)
    end
    step()
end

local function lootKey(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end

-- One dungeon's drops, in Loot.For's shape (see Loot.lua), or nil.
function QL.For(entry)
    if QL.state ~= "ready" or type(db.qloot) ~= "table" or type(entry) ~= "table" then return nil end
    local e = db.qloot.d and (db.qloot.d[entry.name] or db.qloot.d[dataName(entry)])
    if not e then return nil end
    local bossKeys = {}
    for _, b in ipairs(entry.bosses or {}) do bossKeys[lootKey(b[1])] = b[1] end
    -- a wing: the other wings' bosses (and bosses no wing lists) aren't its own
    local wing = entry.group ~= nil
    local otherKeys = {}
    for _, o in ipairs(siblingsOf(entry)) do
        for _, b in ipairs(o.bosses or {}) do otherKeys[lootKey(b[1])] = true end
    end
    -- an elite with gear only it drops (two pieces or more) is a boss the journal doesn't list yet
    local ownGear = {}
    if not entry.size then
        for _, rec in ipairs(e.items) do
            if (rec[3] == 2 or rec[3] == 4) and rec[5] == 1 and rec[6][1] then ownGear[rec[6][1]] = (ownGear[rec[6][1]] or 0) + 1 end
        end
    end
    local function bossOf(npc)
        local info = e.npcs[npc]
        local name = info and info[1]
        if not name then return nil end
        local k = lootKey(name)
        if bossKeys[k] then return bossKeys[k], false end
        for bk, bn in pairs(bossKeys) do
            if #k >= 5 and #bk >= 5 and (bk:find(k, 1, true) or k:find(bk, 1, true)) then return bn, false end
        end
        if otherKeys[k] then return nil, nil, true end
        local rank = info[2]
        if wing and (rank >= 2 or (rank >= 1 and (ownGear[npc] or 0) >= 2)) then return nil, nil, true end
        if rank == 2 or rank == 4 then return name, true end      -- rare elite, rare
        if rank == 3 or (rank >= 1 and (ownGear[npc] or 0) >= 2) then return name, false end
        return nil
    end
    local sections, secIndex, trash = {}, {}, {}
    local function add(list, it) list[#list + 1] = it end
    for _, rec in ipairs(e.items) do
        local id, name, class, ilvl, total, droppers = rec[1], rec[2], rec[3], rec[4], rec[5], rec[6]
        local it = { id = id, name = name, quest = class == 12 or nil, ilvl = ilvl, class = class }
        local onBoss = false
        if total <= BOSS_WORLD_DROP then
            for _, n in ipairs(droppers) do
                local boss, rare, elsewhere = bossOf(n)
                if elsewhere then onBoss = true end
                if boss then
                    local i = secIndex[boss]
                    if not i then
                        sections[#sections + 1] = { name = boss, rare = rare, items = {}, level = (e.npcs[n] and e.npcs[n][3]) or 0 }
                        i = #sections
                        secIndex[boss] = i
                    end
                    local dup = false
                    for _, x in ipairs(sections[i].items) do if x.id == id then dup = true end end
                    if not dup then add(sections[i].items, it) end
                    onBoss = true
                end
            end
        end
        -- trash: mostly dropped inside this dungeon
        if not onBoss and #droppers * 2 >= total then add(trash, it) end
    end
    local function order(a, b)
        local ca = a.quest and 3 or (a.class == 9 and 2) or 1
        local cb = b.quest and 3 or (b.class == 9 and 2) or 1
        if ca ~= cb then return ca < cb end
        if (a.ilvl or 0) ~= (b.ilvl or 0) then return (a.ilvl or 0) > (b.ilvl or 0) end
        return (a.name or "") < (b.name or "")
    end
    for _, s in ipairs(sections) do table.sort(s.items, order) end
    table.sort(trash, order)
    table.sort(sections, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.name < b.name end)
    return { sections = sections, trash = trash }
end
ns.Loot.fromDatabase = QL.For

---------------------------------------------------------------------------
-- Dungeon quests: every quest the dungeon has for your race and class, with
-- where it starts, the quests that unlock it, its rewards and whether you've
-- done it. RUIN Pathfinder reads them from RUIN Quest Data; without
-- them the Journal shows the launch data's quest names.
---------------------------------------------------------------------------
local STATE_TEXT = {
    done = { "Done", "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t" },
    ready = { "Ready to hand in", "|TInterface\\GossipFrame\\ActiveQuestIcon:14:14|t" },
    active = { "In your quest log", "|TInterface\\GossipFrame\\IncompleteQuestIcon:14:14|t" },
    available = { "Available", "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14|t" },
    low = { "Needs level %d", "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14|t" },
    locked = { "Do the quests before it first", "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14|t" },
}

-- Quest rewards from Ruinous Forever Planner's dungeon lists, when it's installed.
local rewardIndex
local function questRewards(qid)
    if rewardIndex == nil then
        rewardIndex = false
        local P = rawget(_G, "RuinousForeverPlanner")
        local ed = type(P) == "table" and type(P.EfficiencyData) == "table" and P.EfficiencyData.dungeons
        if type(ed) == "table" then
            rewardIndex = {}
            for _, d in ipairs(ed) do
                for _, it in ipairs(type(d.items) == "table" and d.items or {}) do
                    local q, id = tonumber(it.questID), tonumber(it.id)
                    if q and id then
                        local list = rewardIndex[q] or {}
                        local dup = false
                        for _, x in ipairs(list) do if x.id == id then dup = true end end
                        if not dup then list[#list + 1] = { id = id, name = it.name } end
                        rewardIndex[q] = list
                    end
                end
            end
        end
    end
    return rewardIndex and rewardIndex[qid] or nil
end
M.QuestRewards = questRewards

local function questLines(lines, dg)
    local PF = R:GetModule("Pathfinder")
    local list, why
    if PF and PF.DungeonQuests then list, why = PF:DungeonQuests(dataName(dg)) end
    if not list then
        lines[#lines + 1] = { C.gold .. "Quests|r", header = "quests", title = "Quests" }
        for _, t in ipairs(dg.quests or {}) do lines[#lines + 1] = { "    " .. C.dim .. "-|r " .. t } end
        local hint = not PF and "Install RUIN Pathfinder to see every quest for your faction, where it starts, the quests that unlock it, and a route through them."
            or ("Quest details: " .. tostring(why or "not available").. ".")
        lines[#lines + 1] = { "    " .. C.dim .. hint .. "|r" }
        return
    end
    local done = 0
    for _, q in ipairs(list) do if q.state == "done" then done = done + 1 end end
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "your faction"
    local qsub = ("%d quest%s, %d done · from the quest database"):format(#list, #list == 1 and "" or "s", done)
    lines[#lines + 1] = { C.gold .. "Quests for " .. faction .. "|r  " .. C.dim .. qsub .. "|r", header = "quests", title = "Quests for " .. faction, sub = qsub }
    if #list == 0 then
        lines[#lines + 1] = { "    " .. C.dim .. "The quest database lists no quests here for your character yet.|r" }
        for _, t in ipairs(dg.quests or {}) do lines[#lines + 1] = { "    " .. C.dim .. "- " .. t .. " (launch data)|r" } end
        return
    end
    lines[#lines + 1] = { "    " .. (W.AddonHex and W.AddonHex("Pathfinder") or C.good) .. "> Open the quest route in Pathfinder|r  " .. C.dim .. "every quest here and the ones that unlock them, in order|r",
        action = function() PF:OpenDungeonRoute(dataName(dg)) end,
        tip = { "Quest route", "Starts a Pathfinder route through every quest above: the quests that unlock them first, then the pick-ups, the run and the hand-ins." } }
    local function qname(id)
        local i = PF.QuestInfo and PF:QuestInfo(id)
        return i and i.name or ("quest " .. id)
    end
    for _, q in ipairs(list) do
        local st = STATE_TEXT[q.state] or STATE_TEXT.available
        local label = st[1]:find("%%d") and st[1]:format(q.req or 0) or st[1]
        local color = (q.state == "done" and C.good) or ((q.state == "ready" or q.state == "available") and C.white) or C.dim
        local head = "    " .. st[2] .. " " .. color .. q.name .. "|r  " .. C.dim .. "[" .. (q.level or "?") .. "]"
            .. (q.req and (" · needs level " .. q.req) or "") .. " · " .. label .. "|r"
        local where = {}
        if q.item then where[#where + 1] = "Starts from " .. q.item .. (q.inside and " (inside)" or "")
        elseif q.starts and q.starts[1] then where[#where + 1] = "Starts: " .. q.starts[1] .. (q.inside and " (inside)" or "") end
        if q.ends and q.ends[1] then where[#where + 1] = "Hand in: " .. q.ends[1] .. (q.endsInside and " (inside)" or "") end
        local tip = { q.name, q.objective or "" }
        lines[#lines + 1] = { head, quest = q.id, tip = tip }
        if #where > 0 then lines[#lines + 1] = { "        " .. C.dim .. table.concat(where, "  ·  ") .. "|r", quest = q.id, tip = tip } end
        if #q.pre > 0 then
            local chain = {}
            for _, p in ipairs(q.pre) do
                local ok = PF.QuestDone and PF:QuestDone(p)
                chain[#chain + 1] = (ok and C.good or C.white) .. qname(p) .. (ok and " (done)" or "") .. "|r"
            end
            lines[#lines + 1] = { "        " .. C.dim .. "First: |r" .. table.concat(chain, C.dim .. " > |r"), quest = q.pre[1], tip = { "Quests before " .. q.name, "Do these in order to unlock it. Click to mark the first on your map." } }
        end
        local rewards = questRewards(q.id)
        if rewards then
            for _, rw in ipairs(rewards) do
                local id = rw.id
                local up = (M.IsUpgradeFor and M.IsUpgradeFor(id)) and (M.UP_ARROW .. " ") or ""
                lines[#lines + 1] = { "        " .. C.dim .. "Reward:|r " .. up .. itemText(id, rw.name), link = linkFor(id),
                    hit = "        " .. C.dim .. "Reward:|r " .. up .. itemText(id, rw.name) }
            end
        end
    end
end

-- An item's slot, from the game once it knows the item ("Two-Hand", "Head").
local function slotText(id)
    if not id or not GetItemInfo then return nil end
    local _, _, _, _, _, _, subType, _, equipLoc = GetItemInfo(id)
    local slot = type(equipLoc) == "string" and equipLoc ~= "" and rawget(_G, equipLoc) or nil
    if type(slot) ~= "string" then return nil end
    if type(subType) == "string" and subType ~= "" and subType ~= "Miscellaneous" and subType ~= "Junk" then return slot .. ", " .. subType end
    return slot
end

---------------------------------------------------------------------------
-- Loot filter, what your class can use, and the upgrade arrow
---------------------------------------------------------------------------
local LOOT_FILTERS = { "All loot", "Upgrades for me", "Usable by me", "Cloth", "Leather", "Mail", "Plate", "Shields",
    "Off-hands", "Cloaks", "Jewelry", "One-Hand", "Two-Hand", "Ranged", "Daggers", "Swords", "Axes", "Maces",
    "Fist Weapons", "Polearms", "Staves", "Bows", "Guns", "Crossbows", "Wands", "Thrown" }
M.LOOT_FILTERS = LOOT_FILTERS
local ARMOR_SUB = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shields" }
local WEAPON_SUB = { [0] = "Axes", [1] = "Axes", [2] = "Bows", [3] = "Guns", [4] = "Maces", [5] = "Maces", [6] = "Polearms",
    [7] = "Swords", [8] = "Swords", [10] = "Staves", [13] = "Fist Weapons", [15] = "Daggers", [16] = "Thrown",
    [18] = "Crossbows", [19] = "Wands" }
local TWO_HAND_SUB = { [1] = true, [5] = true, [6] = true, [8] = true, [10] = true }
local RANGED_SUB = { [2] = true, [3] = true, [16] = true, [18] = true, [19] = true }
local JEWELRY = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true }
-- from a loot list's own words, while the game hasn't sent the item
local INFO_WORDS = { { "Cloth", "Cloth" }, { "Leather", "Leather" }, { "Mail", "Mail" }, { "Plate", "Plate" },
    { "Shield", "Shields" }, { "Off%-hand", "Off-hands" }, { "Held In Off%-hand", "Off-hands" }, { "Back", "Cloaks" }, { "Cloak", "Cloaks" },
    { "Neck", "Jewelry" }, { "Finger", "Jewelry" }, { "Ring", "Jewelry" }, { "Trinket", "Jewelry" },
    { "Dagger", "Daggers" }, { "Sword", "Swords" }, { "Axe", "Axes" }, { "Mace", "Maces" }, { "Fist", "Fist Weapons" },
    { "Polearm", "Polearms" }, { "Sta[fv]", "Staves" }, { "Bow", "Bows" }, { "Gun", "Guns" }, { "Crossbow", "Crossbows" },
    { "Wand", "Wands" }, { "Thrown", "Thrown" }, { "Two%-Hand", "Two-Hand" }, { "One%-Hand", "One-Hand" }, { "Ranged", "Ranged" } }

local function itemFacts(id)
    if not id or not GetItemInfo then return nil end
    local name, _, _, _, _, _, _, _, loc, _, _, classID, subID = GetItemInfo(id)
    if not name then return nil end
    return tonumber(classID), tonumber(subID), loc
end

-- The kinds an item is ("Leather", "Two-Hand", "Staves"...), or nil when unknown.
local function itemKinds(id, info)
    local classID, subID, loc = itemFacts(id)
    local k = {}
    if classID == 4 then
        if loc == "INVTYPE_CLOAK" then k.Cloaks = true
        elseif JEWELRY[loc] then k.Jewelry = true
        elseif loc == "INVTYPE_HOLDABLE" then k["Off-hands"] = true
        elseif ARMOR_SUB[subID] then k[ARMOR_SUB[subID]] = true end
        return k
    elseif classID == 2 then
        if WEAPON_SUB[subID] then k[WEAPON_SUB[subID]] = true end
        if loc == "INVTYPE_2HWEAPON" or TWO_HAND_SUB[subID] then k["Two-Hand"] = true
        elseif RANGED_SUB[subID] or loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT" or loc == "INVTYPE_THROWN" then k.Ranged = true
        else k["One-Hand"] = true end
        return k
    elseif classID then
        return k
    end
    if type(info) ~= "string" or info == "" then return nil end
    for _, w in ipairs(INFO_WORDS) do if info:find(w[1]) then k[w[2]] = true end end
    if k.Staves or k.Polearms then k["Two-Hand"] = true end
    if (k.Bows or k.Guns or k.Crossbows or k.Wands or k.Thrown) then k.Ranged = true end
    if (k.Daggers or k.Swords or k.Axes or k.Maces or k["Fist Weapons"]) and not k["Two-Hand"] then k["One-Hand"] = true end
    return k
end
M.ItemKinds = itemKinds

-- What your class can wear and wield (WoW's trainable proficiencies; mail
-- and plate come at level 40).
-- (M.AsLevel: judge as if at that level, for Best in Slot's level preview)
local ARMOR_MAX = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
local ARMOR_BEFORE_40 = { WARRIOR = 3, PALADIN = 3, HUNTER = 2, SHAMAN = 2 }
local SHIELDS = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELIC = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }
local WEAPONS = {
    WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
    HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }, ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 },
    WARLOCK = { 7, 10, 15, 19 }, DRUID = { 4, 5, 10, 13, 15 },
}
-- The same answer from an item's class and subclass alone, before the game
-- has sent the item (cloaks, jewellery and off-hands are subclass 0: yes).
function M.CanUseKind(classID, subID)
    local cls = myClass()
    if not (classID and cls) then return nil end
    if classID == 4 then
        if not subID or subID == 0 then return true end
        if subID >= 1 and subID <= 4 then
            local max = ARMOR_MAX[cls] or 1
            if (M.AsLevel or (UnitLevel and UnitLevel("player")) or 60) < 40 and ARMOR_BEFORE_40[cls] then max = ARMOR_BEFORE_40[cls] end
            return subID <= max
        end
        if subID == 6 then return SHIELDS[cls] == true end
        if RELIC[subID] then return RELIC[subID] == cls end
        return true
    elseif classID == 2 then
        for _, w in ipairs(WEAPONS[cls] or {}) do if w == subID then return true end end
        return false
    end
    return false
end

local function canUse(id)
    local classID, subID, loc = itemFacts(id)
    local cls = myClass()
    if not classID or not cls then return nil end
    if classID == 4 then
        if loc == "INVTYPE_CLOAK" or JEWELRY[loc] or loc == "INVTYPE_HOLDABLE" or loc == "INVTYPE_TABARD"
            or loc == "INVTYPE_BODY" or subID == 0 then return true end
        if subID and subID >= 1 and subID <= 4 then
            local max = ARMOR_MAX[cls] or 1
            if (M.AsLevel or (UnitLevel and UnitLevel("player")) or 60) < 40 and ARMOR_BEFORE_40[cls] then max = ARMOR_BEFORE_40[cls] end
            return subID <= max
        end
        if subID == 6 then return SHIELDS[cls] == true end
        if RELIC[subID] then return RELIC[subID] == cls end
        return true
    elseif classID == 2 then
        for _, w in ipairs(WEAPONS[cls] or {}) do if w == subID then return true end end
        return false
    end
    return false
end
M.CanUse = canUse

-- Upgrade verdicts (Planner's when it's installed, else Codex's weights),
-- remembered until your gear or spec changes.
local upgradeCache = {}
local function isUpgradeFor(id)
    if not id then return false end
    local v = upgradeCache[id]
    if v ~= nil then return v end
    if canUse(id) ~= true then
        if itemFacts(id) then upgradeCache[id] = false end
        return false
    end
    local ok, up = pcall(M.IsUpgrade, M, "item:" .. id)
    if not ok or up == nil then return false end
    upgradeCache[id] = up == true
    return up == true
end
M.IsUpgradeFor = isUpgradeFor
function M.ForgetUpgrades() upgradeCache = {} end

local UP_ARROW = "|A:bags-greenarrow:14:14|a"
local BOSS_ICON = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:14:14|t"
M.UP_ARROW = UP_ARROW
local function arrowFor(id) return isUpgradeFor(id) and (UP_ARROW .. " ") or "" end

-- Does an item pass the Journal's loot filter?
local function passesFilter(id, info)
    local f = db.lootFilter or "All loot"
    if f == "All loot" then return true end
    if f == "Upgrades for me" then return isUpgradeFor(id) end
    if f == "Usable by me" then return canUse(id) == true end
    local k = itemKinds(id, info)
    return k ~= nil and k[f] == true
end
M.PassesFilter = passesFilter

local function journalLines(dg, isRaid)
    QL.Start()
    local loot = ns.Loot and ns.Loot.For(dg)
    local fromData = loot and loot.source == "database"
    -- what RUIN recorded under this entry's name and (for a wing) the whole place's
    local function merge(t)
        local a, b = t[dg.name], dg.group and t[dg.group] or nil
        if not b then return a end
        if not a then return b end
        local out = {}
        for k, v in pairs(b) do out[k] = v end
        for k, v in pairs(a) do
            if type(v) == "table" and type(out[k]) == "table" then out[k] = { n = (v.n or 0) + (out[k].n or 0) }
            elseif type(v) == "number" then out[k] = v + (tonumber(out[k]) or 0)
            else out[k] = v end
        end
        return out
    end
    local seen = merge(db.drops)
    local filterOn = (db.lootFilter or "All loot") ~= "All loot"
    -- drops RUIN looted, by name, so a listed name without an ID can show the real item
    local seenByName = {}
    for id in pairs(seen or {}) do
        local name = itemInfo(id)
        if name then seenByName[name:lower()] = id end
    end
    local lines = {}
    if fromData then
        lines[#lines + 1] = { W.TagText("Live", QL.Source() or "quest database") .. C.dim .. "  Loot read from " .. (QL.Source() or "quest database")
            .. "'s WoW Forever database while you play" .. (dg.forever and ", with the launch data's lists" or "") .. ". \"Looted by RUIN\" is real.|r" }
    elseif dg.forever then
        lines[#lines + 1] = { W.TagText("Unverified", "WoW Forever launch data") .. C.dim .. "  From the WoW Forever launch databases ("
            .. dg.forever .. ")" .. (dg.status and STATUS_TEXT[dg.status] and (", " .. STATUS_TEXT[dg.status]) or "")
            .. ". Not yet checked by RUIN. \"Looted by RUIN\" is real.|r" }
    else
        lines[#lines + 1] = { W.TagText("Sample", "WoW Classic sample") .. C.dim .. "  Level ranges, boss tips and loot lists are Classic's until RUIN records Forever's. \"Looted by RUIN\" is real.|r" }
    end
    lines[#lines + 1] = { C.gold .. dg.name .. "|r" }
    lines[#lines + 1] = { C.dim .. (isRaid and (dg.size .. " players") or ("Levels " .. dg.levels)) .. "  ·  " .. dg.where .. "|r" }
    if dg.group then
        local parts = { dg }
        for _, o in ipairs(siblingsOf(dg)) do parts[#parts + 1] = o end
        table.sort(parts, function(a, b) return (tonumber((a.levels or ""):match("%d+")) or 0) < (tonumber((b.levels or ""):match("%d+")) or 0) end)
        local names = {}
        for _, o in ipairs(parts) do names[#names + 1] = (o == dg and (C.white .. o.wing .. "|r") or (C.dim .. o.wing .. "|r")) end
        lines[#lines + 1] = { C.dim .. "One of " .. dg.group .. "'s " .. #parts .. " wings:|r " .. table.concat(names, C.dim .. "  ·  |r") }
    end
    -- what's known about the place
    local aboutOpen = false
    local function section(title, list)
        if not list or #list == 0 then return end
        if not aboutOpen then
            aboutOpen = true
            lines[#lines + 1] = { C.gold .. "About this dungeon|r", header = "about", title = isRaid and "About this raid" or "About this dungeon" }
        end
        lines[#lines + 1] = { C.white .. title .. "|r" }
        for _, t in ipairs(list) do lines[#lines + 1] = { "    " .. C.dim .. "-|r " .. t } end
    end
    questLines(lines, dg)
    if dg.questXP then section("Quest XP", { dg.questXP }) end
    if dg.attunement then
        local a = dg.attunement
        local list = {}
        if a.alliance and a.alliance ~= "" then list[#list + 1] = "Alliance: " .. a.alliance end
        if a.horde and a.horde ~= "" then list[#list + 1] = "Horde: " .. a.horde end
        if a.note and a.note ~= "" then list[#list + 1] = C.dim .. a.note .. "|r" end
        section("Attunement", list)
    end
    if dg.set then
        local list = {}
        for _, bn in ipairs(dg.set.bonuses or {}) do list[#list + 1] = "(" .. bn[1] .. ") " .. bn[2] end
        section("Set: " .. dg.set.name .. (dg.set.pieces and (" (" .. dg.set.pieces .. " pieces)") or ""), list)
    end
    section("Notes", dg.notes)

    lines[#lines + 1] = { C.gold .. "Bosses and loot|r", header = "loot", title = "Bosses and loot" }
    if QL.state == "building" and not fromData then
        lines[#lines + 1] = { "    " .. C.dim .. "Reading every dungeon's loot from " .. (QL.Source() or "quest database") .. " (a few seconds, once)...|r" }
    elseif not fromData and not QL.Source() and dg.areas then
        lines[#lines + 1] = { "    " .. C.dim .. "Install a quest database addon for this dungeon's full loot list.|r" }
    end
    local bosses = loot and loot.bosses or {}
    if #bosses == 0 then
        for _, b in ipairs(dg.bosses) do bosses[#bosses + 1] = { name = b[1], tip = b[2], items = {} } end
    end
    if #bosses == 0 then lines[#lines + 1] = { "    " .. C.dim .. "No boss list published yet.|r" } end
    local kills = merge(db.kills) or {}
    local function killsOf(boss)
        local k = bossKey(boss)
        for b, n in pairs(kills) do if bossKey(b) == k then return n end end
        return 0
    end
    local function itemLine(it, k)
        local id = it.id or (it.name and (seenByName[it.name:lower()] or idByName(it.name)))
        if filterOn and not passesFilter(id, it.info) then return nil end
        local text = arrowFor(id) .. (id and itemText(id, it.name) or (C.white .. it.name .. "|r"))
        local slot = it.info or (id and slotText(id)) or (it.quest and "quest item") or nil
        local info = slot and ("  " .. C.dim .. "(" .. slot .. ")|r") or ""
        local track = (k and k > 0) and trackText(seen, id, k) or (chanceText(it) .. (id and seenText(seen, id) or ""))
        return { "    " .. C.dim .. "-|r " .. text .. info .. track, link = linkFor(id), name = it.name, info = it.info,
                 hit = "    " .. C.dim .. "-|r " .. text }
    end
    for bi, b in ipairs(bosses) do
        local k = killsOf(b.name)
        local shown = {}
        for _, it in ipairs(b.items) do
            local l = itemLine(it, k)
            if l then shown[#shown + 1] = l end
        end
        local rare = b.tip and b.tip:find("^Rare") ~= nil
        local count = #b.items > 0 and (filterOn and ("%d of %d"):format(#shown, #b.items) or (#b.items .. " drop" .. (#b.items == 1 and "" or "s"))) or nil
        lines[#lines + 1] = { BOSS_ICON .. " " .. C.white .. b.name .. "|r"
            .. (rare and "  |cffc0c0d8Rare|r" or "")
            .. (count and ("  " .. C.dim .. count .. "|r") or "")
            .. (k > 0 and ("  " .. C.good .. "killed " .. k .. "x by RUIN|r") or ""), boss = bi }
        local tip = b.tip and b.tip:gsub("^Rare[%.:]?%s*", "") or nil
        if tip and tip ~= "" then lines[#lines + 1] = { "    " .. C.dim .. tip .. "|r", bossTip = true } end
        for _, l in ipairs(shown) do lines[#lines + 1] = l end
        if loot and #b.items == 0 then
            lines[#lines + 1] = { "    " .. C.dim .. (fromData and "- nothing listed for it in " .. (QL.Source() or "quest database") .. " (for a group of bosses, see each one below)|r"
                or "- no list for this boss yet|r") }
        elseif filterOn and #shown == 0 then
            lines[#lines + 1] = { "    " .. C.dim .. "- nothing here matches " .. db.lootFilter .. "|r" }
        end
    end
    if loot and loot.trash and #loot.trash > 0 then
        local tsub = dg.group and ("drops from mobs anywhere in " .. dg.group) or "drops from the dungeon's other mobs"
        lines[#lines + 1] = { C.gold .. (fromData and "Trash|r  " .. C.dim .. tsub .. "|r" or "Other drops inside|r"),
            header = "trash", title = fromData and "Trash" or "Other drops inside", sub = fromData and tsub or nil }
        for _, it in ipairs(loot.trash) do
            local l = itemLine(it)
            if l then lines[#lines + 1] = l end
        end
    end
    local listed, listedNames = {}, {}
    if ns.Loot then listed, listedNames = ns.Loot.Listed(dg) end
    -- a wing: what the other wings list isn't this one's
    for _, o in ipairs(ns.Loot and siblingsOf(dg) or {}) do
        local l2, n2 = ns.Loot.Listed(o)
        for k2, v in pairs(l2 or {}) do listed[k2] = listed[k2] or v end
        for k2, v in pairs(n2 or {}) do listedNames[k2] = listedNames[k2] or v end
    end
    local function isListed(id)
        local name = itemInfo(id)
        return listed[id] or (name and listedNames[name:lower()])
    end
    -- General: greens and blues from the dungeon's mobs, counted in the loot
    -- windows RUIN members opened, with a chance per mob looted
    local mobs = db.mobs[dg.name] or (dg.group and db.mobs[dg.group])
    local general = {}
    for id, n in pairs(mobs and mobs.items or {}) do
        if not isListed(id) and (not filterOn or passesFilter(id)) then general[#general + 1] = { id = id, n = n } end
    end
    table.sort(general, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
    local looted = mobs and mobs.n or 0
    local gsub = "greens and blues from the mobs inside" .. (looted > 0 and (" · " .. looted .. " mob" .. (looted == 1 and "" or "s") .. " looted by RUIN") or "")
    lines[#lines + 1] = { C.gold .. "General|r  " .. C.dim .. gsub .. "|r", header = "general", title = "General", sub = gsub }
    for i, g in ipairs(general) do
        if i > 60 then
            lines[#lines + 1] = { "    " .. C.dim .. ("and %d more"):format(#general - 60) .. "|r" }
            break
        end
        lines[#lines + 1] = { hit = "    " .. C.dim .. "-|r " .. arrowFor(g.id) .. itemText(g.id), "    " .. C.dim .. "-|r " .. arrowFor(g.id) .. itemText(g.id) .. "  " .. C.dim .. ("x%d"):format(g.n)
            .. (looted > 0 and (" · about " .. pctText(math.min(g.n, looted), looted) .. " per mob") or "") .. "|r", link = linkFor(g.id) }
    end
    if #general == 0 then
        lines[#lines + 1] = { "    " .. C.dim .. "Nothing yet. Greens and blues show here as RUIN members loot the mobs.|r" }
    end
    -- what RUIN looted that no list (and not General) has
    local inGeneral = {}
    for _, g in ipairs(general) do inGeneral[g.id] = true end
    local extra = {}
    for id in pairs(seen or {}) do
        if not isListed(id) and not inGeneral[id] and (not filterOn or passesFilter(id)) then extra[#extra + 1] = id end
    end
    table.sort(extra, function(a, b) return (seen[a].n or 0) > (seen[b].n or 0) end)
    local alsoTitle = loot and "Also looted by RUIN members" or "Looted by RUIN members"
    lines[#lines + 1] = { C.gold .. alsoTitle .. "|r", header = "also", title = alsoTitle }
    for _, id in ipairs(extra) do
        lines[#lines + 1] = { arrowFor(id) .. itemText(id) .. C.dim .. "  x" .. (seen[id].n or 1) .. "|r", link = linkFor(id), hit = arrowFor(id) .. itemText(id) }
    end
    if #extra == 0 then
        lines[#lines + 1] = { C.dim .. (loot and "Nothing beyond the list yet." or "Nothing yet. Drops appear here as RUIN members loot them.") .. "|r" }
    end
    -- where the loot list comes from: always shown, under the last section
    if loot then
        local src = loot.source == "database" and "the WoW Forever quest database, read while you play" or (loot.source or "a loot data file")
        lines[#lines + 1] = { (loot.verified and W.TagText("Verified", "Checked on Forever") or W.TagText("Unverified", "Not checked on Forever"))
            .. C.dim .. "  Loot list: " .. src .. "|r", always = true }
    else
        lines[#lines + 1] = { C.dim .. "No loot list for this one yet. Drops RUIN members loot appear above as they happen.|r", always = true }
    end
    return lines
end

M.JournalLines = journalLines   -- for tests and other modules
M.UI = ui

-- Clicking an item: the full tooltip that stays open (like an item link in
-- chat); shift-click links it in chat, ctrl-click tries it on.
function M.ShowItem(link, button)
    if type(link) ~= "string" then return end
    local hyper = link:match("|H(item:[^|]+)|h") or link
    local full = link:find("|H", 1, true) and link
    if not full then
        local name, l = itemInfo(tonumber(hyper:match("^item:(%d+)")) or 0)
        full = l or ("|cffffffff|H" .. hyper .. "|h[" .. (name or "item") .. "]|h|r")
    end
    if IsModifiedClick and HandleModifiedItemClick and IsModifiedClick() then
        local ok, done = pcall(HandleModifiedItemClick, full)
        if ok and done then return end
    end
    if SetItemRef and pcall(SetItemRef, hyper, full, button or "LeftButton") then return end
    local tip = ItemRefTooltip
    if tip then
        if ShowUIPanel then pcall(ShowUIPanel, tip) end
        if not tip:IsShown() then tip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
        pcall(tip.SetHyperlink, tip, hyper)
        tip:Show()
    end
end

-- Journal text: one line per entry, each as tall as its wrapped text, in a
-- scrolling column (item lines show the item's tooltip on hover).
-- Journal sections fold: a header line ({ header = key, title, sub }) owns
-- the lines after it up to the next header. Quests start folded; the rest
-- start open, and what you fold stays folded (per section, every dungeon).
local FOLDED_AT_FIRST = { quests = true }
local PLUS, MINUS = "|TInterface\\Buttons\\UI-PlusButton-Up:16:16|t", "|TInterface\\Buttons\\UI-MinusButton-Up:16:16|t"
local function isFolded(key)
    local v = type(db.collapsed) == "table" and db.collapsed[key]
    if v == nil then return FOLDED_AT_FIRST[key] or false end
    return v == true
end
M.IsFolded = isFolded

local function foldLines(lines)
    local counts, k = {}, nil
    for _, l in ipairs(lines) do
        if l.header then k = l.header; counts[k] = 0
        elseif k and l[1] ~= " " and not l.always then counts[k] = counts[k] + 1 end
    end
    local out, cur, folded = {}, nil, false
    for _, l in ipairs(lines) do
        if l.header then
            local key = l.header
            cur, folded = key, isFolded(key)
            local text = (folded and PLUS or MINUS) .. " " .. C.gold .. (l.title or key) .. "|r"
                .. (l.sub and ("  " .. C.dim .. l.sub .. "|r") or "")
                .. (folded and not l.sub and counts[key] > 0 and ("  " .. C.dim .. "(click to show)|r") or "")
            out[#out + 1] = { text, header = key, folded = folded, action = function()
                db.collapsed = type(db.collapsed) == "table" and db.collapsed or {}
                db.collapsed[key] = not isFolded(key)
                refreshPage()
            end }
        elseif l.always then
            out[#out + 1] = l
        elseif l[1] ~= " " and not (cur and folded) then     -- spacers go: the headers set the sections apart
            out[#out + 1] = l
        end
    end
    return out
end
M.FoldLines = foldLines

local function detailList(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    if W.SmoothScroll then W.SmoothScroll(sf, 72) end
    if W.ScrollDressing then W.ScrollDressing(sf, child) end
    local obj = { frame = sf, rows = {} }
    local measure = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    measure:Hide()
    -- how wide a piece of text draws (the hover area of an item row is its name)
    local function widthOf(text, base)
        if not text then return nil end
        local f, sz, fl = base:GetFont()
        if f then measure:SetFont(f, sz, fl) end
        measure:SetText(text)
        return measure:GetStringWidth()
    end
    function obj:SetItems(lines)
        local width = math.max(120, (sf:GetWidth() or 400) - 4)
        child:SetWidth(width)
        local y = 0
        for i, line in ipairs(lines) do
            local row = self.rows[i]
            if not row then
                row = CreateFrame("Frame", nil, child)
                row.text = W.Label(row, "")
                row.text:SetPoint("TOPLEFT", 4, 0)
                row.text:SetJustifyV("TOP")
                row:EnableMouse(true)
                row:SetScript("OnEnter", function(self)
                    if not GameTooltip then return end
                    if self.tipLines then
                        W.TipOwner(self)
                        GameTooltip:AddLine(self.tipLines[1], 1, 1, 1)
                        if self.tipLines[2] and self.tipLines[2] ~= "" then GameTooltip:AddLine(self.tipLines[2], 0.8, 0.85, 0.95, true) end
                        if self.quest then GameTooltip:AddLine(C.dim .. "Click to mark it on your map.|r") end
                        GameTooltip:Show()
                    elseif self.link then
                        W.TipOwner(self)
                        pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
                        GameTooltip:AddLine(C.dim .. "Click for the full tooltip. Shift-click to link it in chat.|r")
                        GameTooltip:Show()
                    elseif self.itemName then
                        W.TipOwner(self)
                        GameTooltip:AddLine(self.itemName, 1, 1, 1)
                        if self.itemInfo then GameTooltip:AddLine(self.itemInfo, 0.7, 0.7, 0.7) end
                        GameTooltip:AddLine("The game hasn't sent this item yet. Its full tooltip shows here once a RUIN member loots it or you see it in game.", 0.6, 0.6, 0.6, true)
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave", function(self) if (self.link or self.itemName or self.tipLines) and GameTooltip then GameTooltip:Hide() end end)
                row:SetScript("OnMouseUp", function(self, button)
                    if self.action then self.action()
                    elseif self.quest then
                        local PF = R:GetModule("Pathfinder")
                        if PF and PF.ShowQuestOnMap then PF:ShowQuestOnMap(self.quest) end
                    elseif self.link then M.ShowItem(self.link, button) end
                end)
                self.rows[i] = row
            end
            -- a section header: a tinted band with the page's color along its left edge
            if line.header and not row.band then
                local c = W.SchemeOf(row).accent
                row.band = row:CreateTexture(nil, "BACKGROUND")
                row.band:SetAllPoints()
                row.band:SetColorTexture(c[1], c[2], c[3], 0.16)
                row.bandEdge = row:CreateTexture(nil, "ARTWORK")
                row.bandEdge:SetPoint("TOPLEFT")
                row.bandEdge:SetPoint("BOTTOMLEFT")
                row.bandEdge:SetWidth(3)
                row.bandEdge:SetColorTexture(c[1], c[2], c[3], 0.9)
                row.bandLine = row:CreateTexture(nil, "ARTWORK")
                row.bandLine:SetPoint("BOTTOMLEFT")
                row.bandLine:SetPoint("BOTTOMRIGHT")
                row.bandLine:SetHeight(1)
                row.bandLine:SetColorTexture(c[1], c[2], c[3], 0.45)
            end
            if row.band then
                row.band:SetShown(line.header ~= nil)
                row.bandEdge:SetShown(line.header ~= nil)
                row.bandLine:SetShown(line.header ~= nil)
            end
            -- a boss: a faint band of its own, so each boss and its drops read as one block
            if line.boss and not row.bossBand then
                local c = W.SchemeOf(row).accent
                row.bossBand = row:CreateTexture(nil, "BACKGROUND")
                row.bossBand:SetAllPoints()
                row.bossBand:SetColorTexture(c[1], c[2], c[3], 0.07)
                row.bossEdge = row:CreateTexture(nil, "ARTWORK")
                row.bossEdge:SetPoint("TOPLEFT", 0, 0)
                row.bossEdge:SetPoint("BOTTOMLEFT", 0, 0)
                row.bossEdge:SetWidth(2)
                row.bossEdge:SetColorTexture(c[1], c[2], c[3], 0.55)
            end
            if row.bossBand then
                row.bossBand:SetShown(line.boss ~= nil)
                row.bossEdge:SetShown(line.boss ~= nil)
            end
            if line.header and i > 1 then y = y + 10 end            -- room above each section
            if line.boss and line.boss > 1 then y = y + 8 end       -- and between bosses
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            row:SetPoint("RIGHT", child, "RIGHT", 0, 0)
            row.text:SetWidth(width - 14)
            row.text:ClearAllPoints()
            row.text:SetPoint("TOPLEFT", line.header and 8 or (line.boss and 8) or 4, line.header and -4 or (line.boss and -3) or 0)
            row.text:SetText(line[1])
            row.link = line.link
            row.itemName, row.itemInfo = not line.link and line.name or nil, line.info
            row.quest, row.action, row.tipLines = line.quest, line.action, line.tip
            local blank = line[1] == " "
            local h = blank and 6 or math.max(14, row.text:GetStringHeight() or 14)
            if line.header then h = math.max(24, h + 8) end
            if line.boss then h = math.max(20, h + 6) end
            -- only rows with something to show or do take the mouse, and only over their text
            local interactive = line.header or line.link or line.name or line.quest or line.action or line.tip
            row:EnableMouse(interactive and true or false)
            if interactive and row.SetHitRectInsets then
                local left = line.header and 8 or 4
                local w = tonumber(widthOf(line.hit, row.text) or (line.header and (width - left)) or row.text:GetStringWidth()) or (width - left)
                w = math.min(w, width - left - 8)
                row:SetHitRectInsets(0, math.max(0, width - (left + w + 6)), 0, 0)
            end
            row:SetHeight(h)
            row:Show()
            y = y + h + (blank and 0 or 6)
        end
        for i = #lines + 1, #self.rows do self.rows[i]:Hide() end
        child:SetHeight(math.max(10, y))
        if W.FitScrollBar then W.FitScrollBar(sf) end   -- no scroll bar when it all fits
    end
    return obj
end

local function specOptions()
    local opts = { "Auto" }
    for _, s in ipairs(ns.SpecOrder[myClass() or ""] or {}) do opts[#opts + 1] = s end
    return opts
end

-- Journal: dungeons and raids behind a Dungeons / Raids switch. Pick one on
-- the left; the right shows run planning (posted to RUIN Muster) and the
-- entry's bosses and the drops RUIN members have looted there.
local function journalEntries()
    if ui.jmode == "Raids" then return ns.Raids or {}, ui.raid or 1 end
    return ns.Dungeons or {}, ui.selected or 1
end

-- The list on the left: dungeons by level (or A-Z); raids by size (10, 20,
-- 40 players) under a header for each, in tier order (or A-Z) within it.
local function lowLevel(e) return tonumber((e.levels or ""):match("^(%d+)")) or 0 end
local function highLevel(e) return tonumber((e.levels or ""):match("(%d+)%s*$")) or 0 end
local function sortName(e) return (tostring(e.name):gsub("^The ", "")) end
local function sortedEntries()
    local raids = ui.jmode == "Raids"
    local src = raids and (ns.Raids or {}) or (ns.Dungeons or {})
    local items = {}
    for i, e in ipairs(src) do items[#items + 1] = { e = e, i = i } end
    local az = db.dungeonSort == "A-Z"
    table.sort(items, function(a, b)
        if raids then
            local sa, sb = a.e.size or 40, b.e.size or 40
            if sa ~= sb then return sa < sb end
        end
        if az then
            local na, nb = sortName(a.e), sortName(b.e)
            if na ~= nb then return na < nb end
            return a.i < b.i
        end
        if not raids then
            if lowLevel(a.e) ~= lowLevel(b.e) then return lowLevel(a.e) < lowLevel(b.e) end
            if highLevel(a.e) ~= highLevel(b.e) then return highLevel(a.e) < highLevel(b.e) end
        end
        return a.i < b.i
    end)
    local out, lastSize = {}, nil
    for _, it in ipairs(items) do
        if raids and it.e.size ~= lastSize then
            lastSize = it.e.size
            out[#out + 1] = { header = (it.e.size or 40) .. "-player raids" }
        end
        out[#out + 1] = it
    end
    return out
end
M.SortedEntries = sortedEntries

local function buildJournal(page)
    ui.jmode = ui.jmode or "Dungeons"
    ui.modeBtns = {}
    for i, mode in ipairs({ "Dungeons", "Raids" }) do
        local b = W.Button(page, mode, 82, function() ui.jmode = mode; refreshPage() end)
        b:SetPoint("TOPLEFT", (i - 1) * 86, 0)
        ui.modeBtns[mode] = b
    end
    -- item tooltip line settings (the upgrade line uses your spec's stat weights)
    ui.tipCheck = W.Check(page, "Tooltip upgrade line", function() return db.tooltip end, function(v) db.tooltip = v end)
    ui.tipCheck.tip = "Item tooltips say how an item compares with what you wear, weighed for your spec (spell power and other Equip: lines count)."
    ui.tipCheck:SetPoint("BOTTOMLEFT", 0, 2)
    ui.specCycle = W.Cycle(page, 172, specOptions(), function() return db.spec end, function(v) db.spec = v; M.ForgetUpgrades(); refreshPage() end, "Weights: ")
    ui.specCycle.format = function(v) return v == "Auto" and ("Auto (" .. tostring(mySpec()) .. ")") or v end
    ui.specCycle.tipTitle = "Which spec's stat weights the upgrade line uses (Auto = the talent tree you have the most points in)"
    ui.specCycle:SetPoint("BOTTOMLEFT", 0, 30)
    ui.plannerNote = W.Label(page, C.dim .. "Gear upgrades:|r " .. C.white .. "Ruinous Forever Planner|r\n" .. C.dim .. "compares your gear (its tooltip lines).|r", "GameFontHighlightSmall")
    ui.plannerNote:SetPoint("BOTTOMLEFT", 0, 8)
    ui.plannerNote:SetWidth(176)
    ui.plannerNote:SetJustifyH("LEFT")
    ui.plannerNote:Hide()
    ui.sortCycle = W.Cycle(page, 168, { "Level", "A-Z" }, function() return db.dungeonSort or "Level" end,
        function(v) db.dungeonSort = v; refreshPage() end, "Sort: ")
    ui.sortCycle:SetPoint("TOPLEFT", 0, -30)
    ui.sortCycle.tipTitle = "Dungeons by level, or A-Z. Raids stay grouped by size: 10, 20, then 40 players."
    ui.entries = W.List(page, 28, function(row)
        row.btn = W.Button(row, "", 168)
        row.btn:SetPoint("LEFT", 0, 0)
        row.btn.label:ClearAllPoints()
        row.btn.label:SetPoint("LEFT", 8, 0)
        row.btn.label:SetPoint("RIGHT", -44, 0)
        row.btn.label:SetJustifyH("LEFT")
        row.lv = W.Label(row.btn, "", "GameFontHighlightSmall")
        row.lv:SetPoint("RIGHT", -6, 0)
        row.head = W.Label(row, "", "GameFontNormalSmall")
        row.head:SetPoint("LEFT", 4, -2)
    end, function(row, item)
        if item.header then
            row.btn:Hide()
            row.head:SetText(C.gold .. item.header .. "|r")
            row.head:Show()
            return
        end
        row.head:Hide()
        row.btn:Show()
        local e, i = item.e, item.i
        local _, sel = journalEntries()
        row.btn:SetText(e.short or e.name)
        row.lv:SetText(e.levels and (C.dim .. e.levels .. "|r") or "")
        if i == sel then row.btn:LockHighlight() else row.btn:UnlockHighlight() end
        row.btn:SetScript("OnClick", function()
            if ui.jmode == "Raids" then
                ui.raid = i
                ui.raidSize = e.size <= 20 and e.size or 20
            else
                ui.selected = i
            end
            refreshPage()
        end)
    end)
    if W.SmoothScroll then W.SmoothScroll(ui.entries.frame, 56) end
    ui.entries.frame:SetPoint("TOPLEFT", 0, -60)
    ui.entries.frame:SetPoint("BOTTOMLEFT", 0, 62)
    ui.entries.frame:SetWidth(176)

    local card = W.Card(page)
    card:SetPoint("TOPLEFT", 200, 0)
    card:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    card:SetHeight(112)
    ui.planHeader = W.Header(card, "Plan a joint RUIN run")
    ui.planHeader:SetPoint("TOPLEFT", 8, -6)
    ui.runWhen = W.WhenPicker(card)
    ui.runWhen:SetPoint("TOPLEFT", 54, -28)
    local wl = W.Label(card, C.dim .. "Starts|r", "GameFontHighlightSmall")
    wl:SetPoint("RIGHT", ui.runWhen, "LEFT", -8, 0)
    ui.raidSize = ui.raidSize or 20
    ui.sizeBtn = W.Cycle(card, 96, { 10, 20, 40 }, function() return ui.raidSize end, function(v) ui.raidSize = v end, "Size: ")
    ui.sizeBtn:SetPoint("TOPLEFT", 54, -58)
    ui.sizeBtn.tipTitle = "How many players"
    ui.sizeFixed = W.Label(card, C.dim .. "5 players: 1 tank, 1 healer, 3 DPS|r", "GameFontHighlightSmall")
    ui.sizeFixed:SetPoint("TOPLEFT", 56, -63)
    local sl = W.Label(card, C.dim .. "Group|r", "GameFontHighlightSmall")
    sl:SetPoint("TOPLEFT", 10, -63)
    ui.runPost = W.Button(card, "Post in Muster", 120, function()
        local list, sel = journalEntries()
        local entry = list[sel]
        local at, err = ui.runWhen:GetTime()
        if not at then return M:Print("Check the start time: " .. tostring(err) .. ".") end
        if at < GetServerTime() - 60 then return M:Print("That start time has already passed.") end
        if entry and M:PlanRun(entry, at, ui.raidSize, ui.jmode == "Raids") then refreshPage() end
    end)
    ui.runPost:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -56)
    ui.questRoute = W.Button(card, "Quest route", 104, function()
        local list, sel = journalEntries()
        local entry = list[sel] or list[1]
        local PF = R:GetModule("Pathfinder")
        if entry and PF and PF.OpenDungeonRoute then PF:OpenDungeonRoute(dataName(entry)) end
    end)
    ui.questRoute:SetPoint("RIGHT", ui.runPost, "LEFT", -6, 0)
    if W.LinkTo then W.LinkTo(ui.runPost, "Muster"); W.LinkTo(ui.questRoute, "Pathfinder") end
    ui.questRoute.tip = "Open a RUIN Pathfinder route through every quest of this dungeon for your character, with the quests that unlock them."
    ui.runs = W.Label(card, "", "GameFontHighlightSmall")
    ui.runs:SetPoint("TOPLEFT", 10, -88)
    ui.runs:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    ui.runs:SetWordWrap(false)

    -- the loot filter, over the bosses and their drops
    ui.lootFilter = W.Dropdown(page, 196, LOOT_FILTERS, function() return db.lootFilter or "All loot" end,
        function(v) db.lootFilter = v; refreshPage() end, "Show: ")
    ui.lootFilter:SetPoint("TOPLEFT", 200, -120)
    ui.lootFilter.tipTitle = "Show only one kind of loot: an armor type, a weapon type, what your class can use, or upgrades for you"
    ui.upLegend = W.Label(page, "", "GameFontHighlightSmall")
    ui.upLegend:SetPoint("LEFT", ui.lootFilter, "RIGHT", 10, 0)
    ui.detail = detailList(page)
    ui.detail.frame:SetPoint("TOPLEFT", 200, -150)
    ui.detail.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -24, 0)
end

local function refreshJournal()
    local raids = ui.jmode == "Raids"
    for mode, b in pairs(ui.modeBtns) do
        if mode == ui.jmode then b:LockHighlight() else b:UnlockHighlight() end
    end
    local list, sel = journalEntries()
    ui.entries:SetItems(sortedEntries())
    ui.sortCycle.Refresh()
    ui.lootFilter.Refresh()
    ui.upLegend:SetText(UP_ARROW .. " " .. C.dim .. "an upgrade for you, by " .. (planner() and "Ruinous Forever Planner" or "Codex's stat weights") .. "|r")
    local entry = list[sel] or list[1]
    ui.detail:SetItems(entry and foldLines(journalLines(entry, raids)) or {})
    ui.sizeBtn:SetShown(raids)
    ui.sizeFixed:SetShown(not raids)
    if raids then ui.sizeBtn.Refresh() end
    local byPlanner = planner() ~= nil
    ui.tipCheck:SetShown(not byPlanner)
    ui.specCycle:SetShown(not byPlanner)
    ui.plannerNote:SetShown(byPlanner)
    ui.tipCheck:Refresh()
    ui.specCycle.Refresh()
    local mu = R:GetModule("Muster")
    ui.runPost:SetEnabled(mu ~= nil)
    local PF = R:GetModule("Pathfinder")
    -- a route only where the quest database knows quests for this character
    -- (WoW Forever's newest dungeons have none published yet)
    local canRoute = PF ~= nil and PF.OpenDungeonRoute ~= nil and entry ~= nil and PF:DungeonEntry(dataName(entry)) ~= nil
    local qlist = canRoute and PF.DungeonQuests and PF:DungeonQuests(dataName(entry))
    if canRoute and type(qlist) == "table" and #qlist == 0 then canRoute = false end
    ui.questRoute:SetEnabled(canRoute)
    ui.questRoute.tip = canRoute and "Open a RUIN Pathfinder route through every quest of this dungeon for your character, with the quests that unlock them."
        or (entry and PF and ("No quests are known for " .. entry.name .. " yet, so there's no quest route.") or "Needs RUIN Pathfinder.")
    local runs = {}
    if mu and mu.GetUpcoming and entry then
        for _, ev in ipairs(mu:GetUpcoming()) do
            if ev.title:lower():find(entry.name:lower(), 1, true) then
                runs[#runs + 1] = ("%s (%d signed)"):format(W.WhenText(ev.at), ev.signed)
            end
        end
    end
    ui.runs:SetText(not mu and (C.dim .. "Install RUIN Muster to schedule runs and take sign-ups.|r")
        or (#runs > 0 and (C.good .. "Upcoming: |r" .. table.concat(runs, ",  ")) or (C.dim .. "No run scheduled yet.|r")))
end

local TAB_BIS, TAB_JOURNAL, TAB_MACROS = 1, 2, 3      -- Best in Slot comes first

local function buildPage(panel)
    ui.panel = panel
    ui.tabs = W.SubTabs(panel, { "Best in Slot", "Journal", "Macros" }, function() refreshPage() end)
    buildJournal(ui.tabs.pages[TAB_JOURNAL])
    if ns.Macros then ns.Macros.Build(ui.tabs.pages[TAB_MACROS]) end
    if ns.Gear then ns.Gear.Build(ui.tabs.pages[TAB_BIS]) end

    refreshPage = function()
        if not ui.panel:IsVisible() then return end
        local tab = ui.tabs.selected
        if tab == TAB_MACROS then
            if ns.Macros then ns.Macros.Refresh() end
        elseif tab == TAB_BIS then
            if ns.Gear then ns.Gear.Refresh() end
        elseif tab == TAB_JOURNAL then
            refreshJournal()
        end
    end
    panel:SetScript("OnShow", function() refreshPage() end)
    ui.tabs:Select(TAB_BIS)
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
-- Another addon (a loot database) adds a boss loot list. See Loot.lua.
-- Looks up a dungeon or raid by name, ignoring case, punctuation and a leading "The".
local function normName(s)
    s = tostring(s or ""):lower():gsub("[^%a%d']+", " ")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^the ", ""))
end
function M:FindDungeon(name)
    local want = normName(name)
    if want == "" then return nil end
    for _, list in ipairs({ ns.Dungeons or {}, ns.Raids or {} }) do
        for _, dg in ipairs(list) do
            if normName(dg.name) == want then return dg end
        end
    end
    -- the whole of a place split into wings: every wing's bosses
    local whole
    for _, dg in ipairs(ns.Dungeons or {}) do
        if dg.group and normName(dg.group) == want then
            whole = whole or { id = dg.group, name = dg.group, where = dg.where, areas = dg.areas, bosses = {}, wings = {} }
            whole.wings[#whole.wings + 1] = dg
            for _, b in ipairs(dg.bosses or {}) do whole.bosses[#whole.bosses + 1] = b end
        end
    end
    return whole
end
-- Codex's short name for a dungeon ("The Deadmines" -> "DM"), for RUIN Core's
-- party dungeon signal. nil when Codex doesn't know it.
function M:DungeonShort(name)
    local dg = self:FindDungeon(name)
    if dg and dg.wings then return "SM" end
    return dg and dg.id and tostring(dg.id):upper() or nil
end
-- Where the entrance is ("Moonbrook, Westfall"), when Codex knows it.
function M:DungeonWhere(name)
    local dg = self:FindDungeon(name)
    return dg and dg.where or nil
end

function M:AddLoot(instance, data)
    local ok, err = ns.Loot.Add(instance, data)
    if ok then refreshPage() end
    return ok, err
end

function M:OnEnable()
    if ns.RewardPick then ns.RewardPick.Init(self) end
    if type(RUIN_CodexDB) ~= "table" then RUIN_CodexDB = {} end
    db = RUIN_CodexDB
    for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
    -- Gear Path and best-in-slot lists moved out of Codex (a gear addon will handle them)
    db.bis, db.pathSolo, db.pathGroup, db.pathSort, db.onlyUpgrades = nil, nil, nil, nil, nil
    ns.CodexDB = function() return db end
    ns.CodexHelpers = { myClass = myClass, mySpec = mySpec, CLASSES = CLASSES }
    if ns.Wishlist then
        ns.Wishlist.Init(self, db)
        self.Wishlist = ns.Wishlist      -- for RUIN Muster
    end
    if ns.Macros then ns.Macros.Init(self) end
    if ns.RankUp then ns.RankUp.Init(self) end
    -- a loot data addon can fill RUIN_CodexLoot = { [instance] = data, ... } before Codex loads
    if type(RUIN_CodexLoot) == "table" then
        for inst, data in pairs(RUIN_CodexLoot) do ns.Loot.Add(inst, data) end
    end

    self:Listen("DROP", "OnDrop")
    self:Listen("DROPQ", "OnDropAsk")
    self:Listen("DROPS", "OnDrops")
    local redrawQueued = false
    pcall(self.RegisterEvent, self, "GET_ITEM_INFO_RECEIVED", function()
        if redrawQueued or not (ui.panel and ui.panel:IsVisible()) then return end
        redrawQueued = true
        C_Timer.After(0.5, function() redrawQueued = false; refreshPage() end)
    end)
    C_Timer.After(15, function() QL.Start() end)      -- have the loot lists ready before the Journal opens
    self:Listen("KILL", "OnKill")
    self:Listen("MOBS", "OnMobs")
    self:Listen("TALLY", "OnTally")
    pcall(self.RegisterEvent, self, "ENCOUNTER_END", onEncounterEnd)
    pcall(self.RegisterEvent, self, "BOSS_KILL", function(_, _, name) onBossDown(name) end)
    -- Core skips the combat log on Retail, where it belongs to Blizzard's UI
    pcall(self.RegisterEvent, self, "COMBAT_LOG_EVENT_UNFILTERED", onCombatLog)
    pcall(self.RegisterEvent, self, "LOOT_OPENED", onLootOpened)
    pcall(self.RegisterEvent, self, "ENCOUNTER_LOOT_RECEIVED", onEncounterLoot)
    R:Subscribe("CHANNELS_CHANGED", function()
        C_Timer.After(15, function() if R:IsConnected() then self:Send("DROPQ", { n = knownCount() }, "ORG", nil, R.PRIORITY.BULK) end end)
    end)
    self:AddTab("Codex", buildPage)
    self:RegisterEvent("CHAT_MSG_LOOT", onLoot)
    -- keep Ruinous Forever Planner on the spec your talents say
    hookPlanner()
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED" }) do
        pcall(self.RegisterEvent, self, ev, function() hookPlanner(); C_Timer.After(1, syncPlanner) end)
    end
    -- the bank as last seen, for the best off hand you own
    local bankOpen
    self:RegisterEvent("BANKFRAME_OPENED", function() bankOpen = true; readBank() end)
    self:RegisterEvent("BANKFRAME_CLOSED", function() if bankOpen then readBank() end; bankOpen = false end)
    self:RegisterEvent("PLAYERBANKSLOTS_CHANGED", function() if bankOpen then readBank() end end)
    self:RegisterEvent("BAG_UPDATE_DELAYED", function() if bankOpen then readBank() end end)
    R:Subscribe("Muster:EVENTS", function() refreshPage() end)

    -- Item names arrive from the server a moment after they're first asked for.
    local pending = false
    R:Subscribe("ITEMS_LOADED", function()
        if pending then return end
        pending = true
        C_Timer.After(0.2, function() pending = false; refreshPage() end)
    end)

    -- upgrade arrows follow your gear, spec and level
    for _, ev in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "QUEST_TURNED_IN" }) do
        pcall(self.RegisterEvent, self, ev, function() M.ForgetUpgrades(); if ns.Gear then ns.Gear.Forget() end; refreshPage() end)
    end

    -- Opening Codex inside a dungeon jumps to that dungeon's entry.
    self:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        local inst = GetInstanceInfo and GetInstanceInfo()
        local exact = false
        for _, dg in ipairs(ns.Dungeons) do if dg.name == inst then exact = true end end
        for i, dg in ipairs(ns.Dungeons) do
            if dg.name == inst or (not exact and dg.group and dg.group == inst and not (ui.selected and ns.Dungeons[ui.selected].group == inst)) then
                ui.selected = i; ui.jmode = "Dungeons"
            end
        end
        for i, r in ipairs(ns.Raids) do if r.name == inst then ui.raid = i; ui.jmode = "Raids" end end
        flushMobs()     -- leaving a dungeon sends its mob loot now
    end)
end

function RUIN_Codex_Open() M:OpenTab() end
BINDING_HEADER_RUIN_CODEX = "RUIN Codex"
BINDING_NAME_RUIN_CODEX_OPEN = "Open Codex"

-- /codex [dungeon or raid name] | journal | raids | macros | commands | bis | ranks | spec <name|auto>
SLASH_RUINCODEX1 = "/codex"
SlashCmdList.RUINCODEX = function(msg)
    msg = (msg or ""):lower()
    local cmd, rest = msg:match("^(%S*)%s*(.*)$")
    local tab = TAB_BIS
    if cmd == "journal" or cmd == "dungeons" then tab = TAB_JOURNAL; if cmd == "dungeons" then ui.jmode = "Dungeons" end
    elseif cmd == "raids" or cmd == "raid" then tab = TAB_JOURNAL; ui.jmode = "Raids"
    elseif cmd == "macros" or cmd == "macro" then tab = TAB_MACROS; if ns.Macros then ns.Macros.SetMode("macros") end
    elseif cmd == "commands" or cmd == "cmds" then tab = TAB_MACROS; if ns.Macros then ns.Macros.SetMode("commands") end
    elseif cmd == "path" or cmd == "gear" or cmd == "bis" or cmd == "upgrades" then tab = TAB_BIS
    elseif cmd == "ranks" or cmd == "rank" then
        if ns.RankUp then ns.RankUp.Check(true) end
        return
    elseif cmd == "spellmath" then
        M:Print(M.SpellMathReport and M.SpellMathReport() or "Spell math isn't loaded.")
        return
    elseif cmd == "spec" and rest == "" then
        local trees, src = M.TreePoints()
        local parts = {}
        for _, t in ipairs(trees or {}) do parts[#parts + 1] = t[1] .. " " .. t[2] end
        M:Print(("Talent points: %s%s. Auto picks %s; the weights in use: %s%s."):format(
            #parts > 0 and table.concat(parts, ", ") or "none readable", src and (" (from " .. src .. ")") or "",
            tostring(M.TalentSpec() or "(none: the client's spec)"), tostring(mySpec()),
            db.spec ~= "Auto" and " (picked by hand; /codex spec auto for Auto)" or ""))
        if #parts == 0 then M:Print("Talent APIs here: " .. M.TalentProbe()) end
        return
    elseif cmd == "spec" then
        local pick = "Auto"
        for _, s in ipairs(ns.SpecOrder[myClass() or ""] or {}) do if s:lower() == rest then pick = s end end
        db.spec = pick
        M:Print("Codex weights: " .. (pick == "Auto" and ("auto (" .. tostring(mySpec()) .. ")") or pick) .. ".")
        return
    elseif msg ~= "" then
        for i, dg in ipairs(ns.Dungeons) do
            if dg.name:lower():find(msg, 1, true) or dg.id == msg then ui.selected = i; ui.jmode = "Dungeons"; tab = TAB_JOURNAL end
        end
        for i, r in ipairs(ns.Raids) do
            if r.name:lower():find(msg, 1, true) or r.id == msg then ui.raid = i; ui.jmode = "Raids"; tab = TAB_JOURNAL end
        end
    end
    M:OpenTab()
    if ui.tabs then ui.tabs:Select(tab) end
    refreshPage()
end
