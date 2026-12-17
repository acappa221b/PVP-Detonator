-- Builds PVPDetonator/Data/BiS.lua from the ForeverMyBIS data (MIT code/scores, CC BY-SA 4.0 item sources).
-- Usage: luajit extract.lua <FMB Data dir> <output file>
-- Keeps: the gear tiers of every spec and faction at level 60 (pre-raid, PvP with no rank / up to rank 10 / every
-- rank, raid), and for every item in them:
-- name, quality, item level, required level, slot, armor, icon, faction, classes, raid gear or not, where and how
-- to get it.
local dir, out = arg[1], arg[2]

local ns = {}
local env = { pairs = pairs, ipairs = ipairs, setmetatable = setmetatable, rawset = rawset, assert = assert,
  loadstring = function(s, n) local f, e = loadstring(s, n) if f then setfenv(f, {}) end return f, e end,
  type = type, tostring = tostring, table = table, string = string, math = math, next = next, select = select }
for _, name in ipairs({ "Specs", "Items", "Guides", "Loadouts", "Stats" }) do
  local f = assert(loadfile(dir .. "/" .. name .. ".lua"))
  setfenv(f, env)
  f(nil, ns)
end

---------------------------------------------------------------- serializer (sorted keys: same output every run)
local function key(k)
  if type(k) == "string" and k:match("^[%a_][%w_]*$") then return k end
  if type(k) == "number" then return "[" .. k .. "]" end
  return "[" .. string.format("%q", k) .. "]"
end
local function ser(v)
  local t = type(v)
  if t == "string" then return (string.format("%q", v):gsub("\\\n", "\\n")) end
  if t == "number" then
    if v == math.floor(v) then return tostring(v) end
    return string.format("%.1f", v)
  end
  if t == "boolean" then return tostring(v) end
  if t ~= "table" then return "nil" end
  local parts, n = {}, #v
  for i = 1, n do parts[#parts + 1] = ser(v[i]) end
  local keys = {}
  for k in pairs(v) do
    if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then keys[#keys + 1] = k end
  end
  table.sort(keys, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
  end)
  for _, k in ipairs(keys) do parts[#parts + 1] = key(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

---------------------------------------------------------------- lists
local SIDES = { alliance = "Alliance", horde = "Horde" }
-- at60: the level 60 list with no raid drops (dungeons, quests, crafts, battleground reputation).
local VARIANTS = { "at60", "pvp0", "pvp10", "pvp", "raid" }
local used = {}
local lists, specs = {}, {}
for specId, spec in pairs(ns.specs) do
  local lo = ns.loadouts[specId]
  if lo then
    specs[specId] = { class = spec.class:upper(), name = spec.name, role = spec.role, priority = spec.priority, tree = spec.tree }
    lists[specId] = {}
    for side, faction in pairs(SIDES) do
      local F = lo[side]
      if F then
        local byVariant = {}
        for _, variant in ipairs(VARIANTS) do
          local L = F[variant]
          if L then
            local slots = {}
            for slot, e in pairs(L) do
              if e.p or (e.c and #e.c > 0) then
                local ids = {}
                for i, c in ipairs(e.c or {}) do
                  if i <= 8 then ids[#ids + 1] = c[1] used[c[1]] = true end
                end
                if e.p then used[e.p] = true end
                slots[slot] = { p = e.p, c = ids }
              end
            end
            byVariant[variant] = slots
          end
        end
        -- Variants equal to "pvp" for a slot are left out (the reader falls back to "pvp").
        for _, variant in ipairs({ "pvp10", "pvp0" }) do
          local V = byVariant[variant]
          if V then
            for slot, e in pairs(V) do
              if ser(e) == ser(byVariant.pvp and byVariant.pvp[slot]) then V[slot] = nil end
            end
            if next(V) == nil then byVariant[variant] = nil end
          end
        end
        lists[specId][faction] = byVariant
      end
    end
  end
end

---------------------------------------------------------------- every PvP reward
-- Every item from honor, honor + marks, or a battleground reputation (not only the best 8 of a slot).
local pvpItems = {}
for id, it in pairs(ns.items) do
  if type(id) == "number" and id > 0 and it.r and it.r >= 1 then
    local pvp = it.bgr ~= nil
    for _, s in ipairs(it.so or {}) do
      if s.k == "h" or s.k == "hm" then pvp = true end
    end
    if pvp and it.s then
      pvpItems[#pvpItems + 1] = id
      used[id] = true
    end
  end
end
table.sort(pvpItems)

-- Every gear item of the game (all levels): the complete catalog. Random-suffix copies (negative IDs) are left out.
for id, it in pairs(ns.items) do
  if type(id) == "number" and id > 0 and it.s then
    used[id] = true
  end
end

-- Stats that only casters and healers use.
local CASTER = { ["in"] = true, sp = true, he = true, sd = true, hd = true, fd = true, nd = true, fzd = true,
  shd = true, ad = true, mp = true, ma = true, his = true, crs = true, has = true, pe = true }
local function StatInfo(id)
  local code = ns.itemStats and ns.itemStats[id]
  if type(code) ~= "string" then
    return nil, false
  end
  local caster = false
  for key in code:gmatch("(%a+)[%d%.%-]+") do
    if CASTER[key] then caster = true end
  end
  return code, caster
end

-- The kind of source, for the filter of the catalog.
local function Category(it)
  if it.pl and it.pl % 64 >= 32 then return "raid" end
  if it.bgr then return "pvp" end
  local best
  local ORDER = { pvp = 1, dungeon = 2, quest = 3, craft = 4, rep = 5, vendor = 6, drop = 7, world = 8 }
  for _, s in ipairs(it.so or {}) do
    local cat
    if s.k == "h" or s.k == "hm" then cat = "pvp"
    elseif s.k == "d" then
      local place = s.w and ns.places[s.w]
      cat = ((place and ns.dungeons[place]) or it.dz) and "dungeon" or "drop"
    elseif s.k == "q" or s.k == "qr" then cat = "quest"
    elseif s.k == "c" then cat = "craft"
    elseif s.k == "r" then cat = "rep"
    elseif s.k == "v" then cat = it.rep and "rep" or "vendor"
    elseif s.k == "w" then cat = "world"
    end
    if cat and (not best or ORDER[cat] < ORDER[best]) then best = cat end
  end
  return best or "other"
end

---------------------------------------------------------------- items
local function npc(v) return type(v) == "number" and ns.npcs[v] or v end
local function place(w) return w and ns.places[w] or nil end
local function quest(q) return type(q) == "number" and (ns.quests[q] or tostring(q)) or q end
local function side(f) return f == "a" and "Alliance" or (f == "h" and "Horde" or nil) end
local function costName(c)
  return c.n or (c.c and ns.currencies[c.c]) or (c.i and ns.items[c.i] and ns.items[c.i].n) or "?"
end

local function source(rec, it)
  local k = rec.k
  if k == "d" then
    return { k = "drop", who = npc(rec.n), where = place(rec.w), chance = rec.c }
  elseif k == "q" then
    return { k = "quest", quest = quest(rec.q), lv = rec.lv, giver = npc(rec.g), f = side(rec.f) }
  elseif k == "v" then
    local cost
    if rec.co then
      cost = {}
      for _, c in ipairs(rec.co) do cost[#cost + 1] = { a = c.a, n = costName(c) } end
    end
    return { k = "vendor", who = npc(rec.n), where = place(rec.w), cost = cost, f = side(rec.f) }
  elseif k == "c" then
    return { k = "craft", skill = ns.skills[rec.sk] or tostring(rec.sk), rank = rec.r }
  elseif k == "w" then
    return { k = "world" }
  elseif k == "h" then
    return { k = "honor", rank = rec.rk }
  elseif k == "hm" then
    return { k = "honormarks" }
  elseif k == "r" and it.rep then
    return { k = "rep", faction = ns.factions[it.rep.fa] or tostring(it.rep.fa), standing = it.rep.s }
  elseif k == "qr" then
    return { k = "questreward" }
  end
  return nil
end

local function spot(l)
  return { z = l.z, x = l.x, y = l.y, who = l.l, place = l.p, f = l.f and SIDES[l.f] or nil, q = l.q }
end

local items = {}
local count = 0
for id in pairs(used) do
  local it = ns.items[id]
  if it then
    count = count + 1
    local rec = { n = it.n, q = it.q, i = it.i, r = it.r, s = it.s, am = it.am, ic = it.ic, wk = it.wk }
    -- Raid gear: pool bit 32 (raid drops, quests their bosses start, crafts from their materials).
    if it.pl and it.pl % 64 >= 32 then rec.raid = true end
    if it.f then rec.f = SIDES[it.f] end
    if it.cl then
      rec.cl = {}
      for _, c in ipairs(it.cl) do rec.cl[#rec.cl + 1] = c:upper() end
    end
    if it.so then
      rec.src = {}
      for _, s in ipairs(it.so) do
        local x = source(s, it)
        if x and #rec.src < 4 then rec.src[#rec.src + 1] = x end
      end
      if #rec.src == 0 then rec.src = nil end
    end
    local at = {}
    for _, l in ipairs(it.vl or {}) do if #at < 2 then at[#at + 1] = spot(l) end end
    for _, l in ipairs(it.ql or {}) do if #at < 2 then at[#at + 1] = spot(l) end end
    if it.dz then rec.dz = it.dz[1] end
    if it.bgr then rec.bgr = it.bgr end
    rec.cat = Category(it)
    local code, caster = StatInfo(id)
    if code then rec.st = code end
    if caster then rec.cs = true end
    if #at > 0 then rec.at = at end
    local g = ns.guides[id]
    if g then
      rec.g = g.s
      local r = g.r and g.r[1]
      if r and r.st then
        rec.steps = {}
        for i, s in ipairs(r.st) do if i <= 4 then rec.steps[i] = s end end
      end
    end
    items[id] = rec
  end
end

local f = assert(io.open(out, "wb"))
f:write("-- PvP Detonator: PvP best-in-slot lists of every spec, and where and how to get each item.\n")
f:write("-- GENERATED by tools/extract_bis.lua from ForeverMyBIS " .. tostring(ns.meta.version) .. " (client build "
  .. tostring(ns.meta.build) .. "). Do not edit by hand.\n")
f:write("-- Lists and scores: ForeverMyBIS (MIT). Item sources: CC BY-SA 4.0 (AllTheThings, Efficient Games, Drop Tables,\n")
f:write("-- Warcraft Wiki, wowsims): see Data/BiS-LICENSE.txt.\n")
f:write("local _, ns = ...\n")
f:write("ns.BiSData = {}\n")
f:write("ns.BiSData.source = " .. ser({ name = "ForeverMyBIS", version = ns.meta.version, build = ns.meta.build, site = ns.meta.site }) .. "\n")
f:write("ns.BiSData.specs = " .. ser(specs) .. "\n")
local ids = {}
for specId in pairs(lists) do ids[#ids + 1] = specId end
table.sort(ids)
f:write("ns.BiSData.pvpItems = " .. ser(pvpItems) .. "\n")
local weapons = {}
for class, cl in pairs(ns.classes) do
  weapons[class:upper()] = {}
  for _, w in ipairs(cl.weapons or {}) do weapons[class:upper()][w] = true end
end
f:write("ns.BiSData.weapons = " .. ser(weapons) .. "\n")
f:write("ns.BiSData.lists = {}\n")
for _, specId in ipairs(ids) do
  f:write("ns.BiSData.lists[" .. string.format("%q", specId) .. "] = " .. ser(lists[specId]) .. "\n")
end
local itemIds = {}
for id in pairs(items) do itemIds[#itemIds + 1] = id end
table.sort(itemIds)
f:write("ns.BiSData.items = {}\n")
f:write("local I = ns.BiSData.items\n")
for _, id in ipairs(itemIds) do
  f:write("I[" .. id .. "] = " .. ser(items[id]) .. "\n")
end
f:close()
print("specs", #ids, "items", count)
-- The game loads the data in pieces (see tools/chunk_bis.lua).
local here = (arg[0]:match("^(.*[/\\])") or "")
dofile(here .. "chunk_bis.lua")(out, out)
