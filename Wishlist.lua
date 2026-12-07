-- RUIN Codex: raid loot wishlists
-- A level 60's Best in Slot picks (the best through 5th best for each slot)
-- that drop in a raid that's open become their wishlist, shared with the org.
-- Pieces you already wear from those raids are shared too, as "has it".
-- When an item drops (or you hover it anywhere), its tooltip says who in RUIN
-- wants it and how high it ranks for them, and who already has it. RUIN
-- Muster shows the lists by raid and boss (Loot > Wishlist).
local ADDON, ns = ...
local R = RUIN_API
if not R or (R.apiLevel or 1) < 8 then return end
local W = R.Widgets
local C = W.COLORS

local WL = {}
ns.Wishlist = WL

local KEEP = 30 * 86400
local MAX = 60                -- items a member can wish for
local ORD = { "BiS", "2nd", "3rd", "4th", "5th" }

local M, db
local function now() return GetServerTime() end
local function short(n) return R.Util.ShortName(n or "?") end
local function key(n) return short(n):lower() end

local function store()
    db.wishes = type(db.wishes) == "table" and db.wishes or {}
    return db.wishes
end

---------------------------------------------------------------------------
-- What drops in open raids: item id -> { raid, boss }
---------------------------------------------------------------------------
local raidCache, raidStamp
function WL.RaidLoot()
    local Rl = ns.Releases
    local stamp = ns.Gear and ns.Gear.ReleaseStamp and ns.Gear.ReleaseStamp() or ""
    if raidCache and raidStamp == stamp then return raidCache end
    local out, order = {}, {}
    for _, dg in ipairs(ns.Raids or {}) do
        if not Rl or Rl.RaidOpen(dg.name) then
            local d = ns.Loot and ns.Loot.For and ns.Loot.For(dg)
            local raid = { name = dg.name, bosses = {} }
            for _, b in ipairs(d and d.bosses or {}) do
                local boss = { name = b.name, items = {} }
                for _, it in ipairs(b.items or {}) do
                    if it.id and not it.quest then
                        out[it.id] = out[it.id] or { raid = dg.name, boss = b.name }
                        boss.items[#boss.items + 1] = it.id
                    end
                end
                if #boss.items > 0 then raid.bosses[#raid.bosses + 1] = boss end
            end
            local trash = {}
            for _, it in ipairs(d and d.trash or {}) do
                if it.id and not out[it.id] then out[it.id] = { raid = dg.name, boss = "Trash" }; trash[#trash + 1] = it.id end
            end
            if #trash > 0 then raid.bosses[#raid.bosses + 1] = { name = "Trash", items = trash } end
            if #raid.bosses > 0 then order[#order + 1] = raid end
        end
    end
    raidCache, raidStamp = { items = out, raids = order }, stamp
    return raidCache
end

-- raids not open yet that have an opening time: { { name, at }, ... }, soonest first
function WL.Upcoming()
    local Rl = ns.Releases
    local out = {}
    if not (Rl and Rl.RAIDS) then return out end
    for _, dg in ipairs(ns.Raids or {}) do
        local at = Rl.RAIDS[dg.name]
        if type(at) == "number" and not Rl.RaidOpen(dg.name) then out[#out + 1] = { name = dg.name, at = at } end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.name < b.name end)
    return out
end

-- raids open now (by Releases.lua), whether or not their loot lists are known
function WL.OpenRaids()
    local Rl, out = ns.Releases, {}
    for _, dg in ipairs(ns.Raids or {}) do
        if not Rl or Rl.RaidOpen(dg.name) then out[#out + 1] = dg.name end
    end
    return out
end

---------------------------------------------------------------------------
-- Your own list
---------------------------------------------------------------------------
local function worn()
    local out = {}
    for slot = 1, 19 do
        local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
        local id = link and tonumber(tostring(link):match("item:(%d+)"))
        if id then out[id] = true end
    end
    return out
end

-- { w = { id, rank, ... }, h = { id, ... } } from your Best in Slot at 60
function WL.Mine()
    local G = ns.Gear
    local res = G and G.MyLevel() >= G.MAX_LEVEL and G.Result60 and G.Result60()
    local loot = WL.RaidLoot().items
    local have, wish, seen = worn(), {}, {}
    if res and res.slots then
        for slot = 1, 19 do
            for rank, e in ipairs(G.Choices(res, slot, G.TOP_MAX)) do
                if e.id and loot[e.id] and not have[e.id] and not seen[e.id] and #wish < MAX * 2 then
                    seen[e.id] = true
                    wish[#wish + 1] = e.id
                    wish[#wish + 1] = rank
                end
            end
        end
    end
    local has = {}
    for id in pairs(have) do if loot[id] then has[#has + 1] = id end end
    table.sort(has)
    return { w = wish, h = has }
end

local function signature(l) return table.concat(l.w, ",") .. "|" .. table.concat(l.h, ",") end

local lastSent
function WL.Send(force)
    if not M then return end
    local G = ns.Gear
    if not (G and G.MyLevel() >= G.MAX_LEVEL) then return end
    local mine = WL.Mine()
    local sig = signature(mine)
    if not force and sig == lastSent then return end
    lastSent = sig
    local p = R:GetPlayer()
    WL.Add({ w = mine.w, h = mine.h, c = p.class }, p.name)
    M:Send("WISH", { w = mine.w, h = mine.h, c = p.class }, "ORG", nil, R.PRIORITY.BULK)
end

-- once your level's Best in Slot has been worked out
function WL.Update()
    local G = ns.Gear
    if not (G and G.MyLevel() >= G.MAX_LEVEL) then return end
    pcall(G.Compute, function() WL.Send() end)
end

---------------------------------------------------------------------------
-- Everyone's lists
---------------------------------------------------------------------------
-- a member's own list, from them (nobody sends a list for someone else)
function WL.Add(d, sender)
    if type(d) ~= "table" or type(d.w) ~= "table" or type(sender) ~= "string" then return end
    local w, h = {}, {}
    for i = 1, math.min(#d.w, MAX * 2), 2 do
        local id, rank = tonumber(d.w[i]), tonumber(d.w[i + 1])
        if id and id > 0 and rank and rank >= 1 and rank <= 5 then w[#w + 1] = { id = id, rank = math.floor(rank) } end
    end
    for i = 1, math.min(#(d.h or {}), MAX) do
        local id = tonumber(d.h[i])
        if id and id > 0 then h[#h + 1] = id end
    end
    store()[key(sender)] = { n = short(sender), c = type(d.c) == "string" and d.c:sub(1, 16) or nil, w = w, h = h, t = now() }
    for k, e in pairs(store()) do if now() - (e.t or 0) > KEEP then store()[k] = nil end end
    WL.Forget()
    if WL.onChange then pcall(WL.onChange) end
end

-- Item id -> the lists that want it / have it, built from everyone's lists
-- the first time it's needed (the tooltip asks on every item hover) and
-- built again after a list comes in, or when the saved lists are replaced.
local index = { wants = nil, has = nil, from = nil }
local function lookup()
    local s = store()
    if index.wants and index.from == s then return index end
    local wants, has = {}, {}
    for _, e in pairs(s) do
        local seenW, seenH = {}, {}
        for _, x in ipairs(e.w or {}) do
            -- the first entry for an id counts (a list names each id once)
            if x.id and not seenW[x.id] then
                seenW[x.id] = true
                local l = wants[x.id] or {}
                l[#l + 1] = { e = e, rank = x.rank }
                wants[x.id] = l
            end
        end
        for _, h in ipairs(e.h or {}) do
            if not seenH[h] then
                seenH[h] = true
                local l = has[h] or {}
                l[#l + 1] = e
                has[h] = l
            end
        end
    end
    index.wants, index.has, index.from = wants, has, s
    return index
end
function WL.Forget() index.wants, index.has, index.from = nil, nil, nil end

-- who wants this item, best rank first: { { name, class, rank } }; and who has it
function WL.For(id)
    id = tonumber(id)
    local want, has = {}, {}
    if not id then return want, has end
    local ix = lookup()
    for _, x in ipairs(ix.wants[id] or {}) do want[#want + 1] = { name = x.e.n, class = x.e.c, rank = x.rank } end
    for _, e in ipairs(ix.has[id] or {}) do has[#has + 1] = { name = e.n, class = e.c } end
    table.sort(want, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end)
    table.sort(has, function(a, b) return a.name < b.name end)
    return want, has
end

-- a member's wished item ids
function WL.Of(name)
    local e = store()[key(name)]
    local out = {}
    for _, x in ipairs(e and e.w or {}) do out[#out + 1] = x.id end
    return out
end

function WL.RankName(r) return ORD[r] or (tostring(r) .. "th") end

function WL.Members()
    local n = 0
    for _ in pairs(store()) do n = n + 1 end
    return n
end

-- "RUIN wishlist: Ann (BiS), Bo (3rd) · has it: Cy", or nil
function WL.TooltipLine(id)
    local want, has = WL.For(id)
    if #want == 0 and #has == 0 then return nil end
    local parts = {}
    for i, x in ipairs(want) do
        if i > 6 then parts[#parts + 1] = "+" .. (#want - 6); break end
        parts[#parts + 1] = W.ClassName(x.name, x.class) .. C.dim .. " (" .. WL.RankName(x.rank) .. ")|r"
    end
    local text = C.gold .. "RUIN wishlist:|r " .. (#want > 0 and table.concat(parts, ", ") or (C.dim .. "nobody|r"))
    if #has > 0 then
        local hp = {}
        for i, x in ipairs(has) do if i <= 4 then hp[#hp + 1] = short(x.name) end end
        text = text .. C.dim .. "  ·  has it: " .. table.concat(hp, ", ") .. (#has > 4 and (" +" .. (#has - 4)) or "") .. "|r"
    end
    return text
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
local asked = -999
function WL.Init(module, cdb)
    M, db = module, cdb
    store()
    M:Listen("WISH", function(_, d, sender) WL.Add(d, sender) end)
    -- someone connected: send your own list, a little later
    M:Listen("WASK", function()
        if GetTime() - asked < 30 then return end
        asked = GetTime()
        C_Timer.After(2 + math.random() * 8, function() WL.Send(true) end)
    end)
    R:Subscribe("CHANNELS_CHANGED", function()
        C_Timer.After(25, function()
            if not R:IsConnected() then return end
            M:Send("WASK", {}, "ORG", nil, R.PRIORITY.BULK)
            WL.Update()
        end)
    end)
    -- a raid opening while you're online: your list changes then, so send it
    local timed = {}
    for _, r in ipairs(WL.Upcoming()) do
        local wait = r.at - now() + 30
        if wait > 0 and wait < 7 * 86400 and not timed[r.at] then      -- one update per opening time
            timed[r.at] = true
            C_Timer.After(wait, function() WL.Update() end)
        end
    end
    -- gear changes: send again when the list changes
    local pending = false
    pcall(M.RegisterEvent, M, "PLAYER_EQUIPMENT_CHANGED", function()
        if pending then return end
        pending = true
        C_Timer.After(20, function() pending = false; WL.Update() end)
    end)
end
