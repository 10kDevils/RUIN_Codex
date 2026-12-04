-- RUIN Codex: which raids are open on WoW Forever
-- Best in Slot lists only gear you can get now, so a raid's loot, and the
-- quests that need its drops, stay out until the raid opens. Dungeons are
-- all open. A raid not listed here is closed.
local _, ns = ...

local R = {}
ns.Releases = R

-- 9 December 2026, 7:00 Pacific (15:00 UTC)
local DEC_9 = 1796828400

-- raid name (as in Dungeons.lua) -> when it opens (server time), or false: not yet
R.RAIDS = {
    ["Onyxia's Lair"] = DEC_9,
    ["Barrow Deeps"] = DEC_9,
    ["Hyjal Summit"] = DEC_9,
    ["Zul'Gurub"] = false,
    ["Ruins of Ahn'Qiraj"] = false,
    ["Molten Core"] = false,
    ["Blackwing Lair"] = false,
    ["Temple of Ahn'Qiraj"] = false,
    ["Naxxramas"] = false,
}

-- quests handed out outside a raid that need its drops (the quest's name, or
-- a pattern when it starts with ^ or ends with $)
R.QUESTS = {
    ["Onyxia's Lair"] = { "The Forging of Quel'Serrar" },
    ["Molten Core"] = { "Rise, Thunderfury!", "Fiery Plate Gauntlets", "Breastplate of the Chromatic Flight", "Legplates of the Chromatic Defier" },
    ["Blackwing Lair"] = { "The Lord of Blackrock", "For All To See", "Nefarius's Corruption" },
    ["Ruins of Ahn'Qiraj"] = { "The Fall of Ossirian", "Armaments of War", "Battlegear$", "^The Path of the ",
        "The Protector of Kalimdor", "The Qiraji Conqueror", "The Grand Invoker" },
    ["Temple of Ahn'Qiraj"] = { "Treasure of the Timeless One", "The Savior of Kalimdor", "Imperial Qiraji" },
    ["Naxxramas"] = { "^Atiesh", "The Fall of Kel'Thuzad" },
}

local function now()
    local f = rawget(_G, "GetServerTime") or time
    return f and f() or 0
end

-- Is this raid open now?
function R.RaidOpen(name)
    local at = R.RAIDS[name]
    if at == nil or at == false then return false end
    return at == true or now() >= at
end

-- the area IDs of raids still closed, and their quests' names
local cache, cacheAt
local function closed()
    local t = now()
    if cache and cacheAt and math.abs(t - cacheAt) < 60 then return cache end
    local areas, names, pats = {}, {}, {}
    for _, dg in ipairs(ns.Raids or {}) do
        if not R.RaidOpen(dg.name) then
            for _, a in ipairs(dg.areas or {}) do areas[a] = true end
        end
    end
    for raid, list in pairs(R.QUESTS) do
        if not R.RaidOpen(raid) then
            for _, n in ipairs(list) do
                if n:find("^%^") or n:find("%$$") then pats[#pats + 1] = n else names[n] = true end
            end
        end
    end
    cache, cacheAt = { areas = areas, names = names, pats = pats }, t
    return cache
end

-- Can this quest be done now? (name, zone area ID from QuestRewardQuests)
function R.QuestOpen(name, zone)
    local c = closed()
    if zone and c.areas[zone] then return false end
    if name then
        if c.names[name] then return false end
        for _, p in ipairs(c.pats) do if name:find(p) then return false end end
        -- "Imperial Qiraji Regalia", "Imperial Qiraji Armaments": a name that holds a closed quest's words
        for n in pairs(c.names) do if name:find(n, 1, true) then return false end end
    end
    return true
end

-- Is this place open? Dungeons always; raids when they open. A name that
-- isn't a raid in Dungeons.lua counts as a dungeon.
function R.PlaceOpen(name)
    if R.RAIDS[name] ~= nil then return R.RaidOpen(name) end
    return true
end

function R.Forget() cache = nil end
