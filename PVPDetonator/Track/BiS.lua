-- PvP Detonator: the PvP best-in-slot lists of every class and spec (Data/BiS.lua, our own copy:
-- no other addon is needed), and the words for where and how to get each item.
-- When AtlasLoot or a BiS addon is installed, its lists join in the game (Integrations/LootAddons.lua).
local _, ns = ...

local BiS = {}
ns.BiS = BiS

local L = ns.L

BiS.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- The gear tiers, from the easiest to get to the hardest:
--   at60  = level 60 pre-raid: dungeons, quests, crafts, battleground reputation (no raid drops)
--   pvp0  = PvP with no rank items       pvp10 = PvP up to rank 10
--   pvp   = PvP with every rank          raid  = raid gear
BiS.VARIANTS = { "at60", "pvp0", "pvp10", "pvp", "raid" }
BiS.DEFAULT_TIER = "pvp0"
-- The PvP tiers fill a missing slot from the full PvP list.
local FALLBACK = { pvp0 = "pvp", pvp10 = "pvp" }

-- The tier in use (config bisTier; the old bisRank still works).
function BiS.Tier()
  local tier = ns.DB.Config("bisTier") or ns.DB.Config("bisRank") or BiS.DEFAULT_TIER
  for _, v in ipairs(BiS.VARIANTS) do
    if v == tier then
      return tier
    end
  end
  return BiS.DEFAULT_TIER
end

-- Hide raid gear (config bisNoRaid, on by default: most players do not raid).
function BiS.HideRaid()
  return ns.DB.Config("bisNoRaid") ~= false
end

function BiS.IsRaid(id)
  local it = BiS.Item(id)
  return it ~= nil and it.raid == true
end
BiS.SLOT_ORDER = {
  "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet",
  "finger1", "finger2", "trinket1", "trinket2", "mainHand", "offHand", "ranged",
}
local SLOT_RANK = {}
for i, s in ipairs(BiS.SLOT_ORDER) do
  SLOT_RANK[s] = i
end

-- The list slot -> our slot key (Data/Gear.lua).
local LIST_SLOT = {
  finger1 = "finger", finger2 = "finger", trinket1 = "trinket", trinket2 = "trinket",
  mainHand = "weapon", offHand = "offhand",
}
-- The item's slot in the data -> our slot key.
local ITEM_SLOT = {
  ["two-hand"] = "weapon", ["one-hand"] = "weapon", ["main-hand"] = "weapon",
  ["off-hand"] = "offhand", shield = "offhand", ["held-in-off-hand"] = "offhand",
  relic = "ranged", thrown = "ranged",
}
local ARMOR = { c = "ARMOR_CLOTH", l = "ARMOR_LEATHER", m = "ARMOR_MAIL", p = "ARMOR_PLATE" }
local STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

---------------------------------------------------------------- loading the data
-- Data/BiS.lua holds the data as pieces of code in strings (ns.BiSChunks, see tools/chunk_bis.lua):
-- cheap at login. We compile one piece per frame some seconds after login, out of combat. When the
-- data is needed before that (the Gear screen), the rest is compiled at once.
local nextChunk = 1

local function Compile(code, i)
  local compile = rawget(_G, "loadstring") or load
  local fn, err = compile(code, "PVPDetonator BiS " .. i)
  if fn then
    local ok, runErr = pcall(fn, ns)
    if not ok and ns.Debug then
      ns.Debug("BiS piece " .. i .. ": " .. tostring(runErr))
    end
  elseif ns.Debug then
    ns.Debug("BiS piece " .. i .. ": " .. tostring(err))
  end
end

-- Compiles the next piece. Returns true when every piece is in.
function BiS.LoadNext()
  local chunks = ns.BiSChunks
  if not chunks then
    return true
  end
  local code = chunks[nextChunk]
  if code then
    chunks[nextChunk] = false -- the string can go: its tables are made
    Compile(code, nextChunk)
    nextChunk = nextChunk + 1
  end
  if nextChunk > #chunks then
    ns.BiSChunks = nil
    return true
  end
  return false
end

function BiS.LoadAll()
  while not BiS.LoadNext() do
  end
end

function BiS.Loaded()
  return ns.BiSChunks == nil
end

local function Data()
  if ns.BiSChunks then
    BiS.LoadAll()
  end
  return ns.BiSData
end

-- After login: one piece per frame, waiting while you fight.
local loader = CreateFrame("Frame")
local function StartLoader()
  if not ns.BiSChunks then
    return
  end
  loader:SetScript("OnUpdate", function(self)
    if InCombatLockdown and InCombatLockdown() then
      return
    end
    local clock = rawget(_G, "debugprofilestop")
    local start = clock and clock()
    local done = BiS.LoadNext()
    if start then
      ns.Events.AddCost("BiS data loading", clock() - start)
    end
    if done then
      self:SetScript("OnUpdate", nil)
    end
  end)
end
ns.Events.On("Ready", function()
  ns.Events.After(5, StartLoader, "bis loader")
end)

function BiS.HasData()
  if ns.BiSChunks then
    return true
  end
  local D = ns.BiSData
  return D ~= nil and D.lists ~= nil
end

-- The specs of a class: { { id, name, role } } in talent tree order.
function BiS.Specs(class)
  local out = {}
  local D = Data()
  if not D then
    return out
  end
  for id, spec in pairs(D.specs) do
    if spec.class == class and D.lists[id] then
      out[#out + 1] = { id = id, name = spec.name, role = spec.role, tree = spec.tree or 9 }
    end
  end
  table.sort(out, function(a, b)
    if a.tree ~= b.tree then
      return a.tree < b.tree
    end
    return a.name < b.name
  end)
  return out
end

function BiS.Spec(specId)
  local D = Data()
  return D and D.specs[specId]
end

function BiS.ClassName(class)
  local names = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
  if type(names) == "table" and names[class] then
    return names[class]
  end
  return class:sub(1, 1) .. class:sub(2):lower()
end

-- "Arms Warrior".
function BiS.SpecLabel(specId)
  local spec = BiS.Spec(specId)
  if not spec then
    return tostring(specId)
  end
  return string.format(L["BIS_SPEC_LABEL"], spec.name, BiS.ClassName(spec.class))
end

-- The player's first spec: the default list.
function BiS.DefaultSpec()
  local specs = BiS.Specs(ns.Compat.PlayerClass())
  return specs[1] and specs[1].id
end

-- The list of a spec for a tier: { { id, slot = list slot, pick = true for the best, order } }, slot by slot.
-- hideRaid: raid gear is left out, and the best item left becomes the pick.
function BiS.List(specId, faction, variant, hideRaid, extra)
  local D = Data()
  local byFaction = D and D.lists[specId]
  local F = byFaction and (byFaction[faction or ns.Compat.Faction()] or byFaction.Alliance or byFaction.Horde)
  if not F then
    return {}
  end
  variant = variant or BiS.DEFAULT_TIER
  local V = F[variant] or {}
  local main = FALLBACK[variant] and F[FALLBACK[variant]] or {}
  local rows, seen = {}, {}
  for _, slot in ipairs(BiS.SLOT_ORDER) do
    local e = V[slot] or main[slot]
    if e then
      local order = 0
      local function add(id)
        local key = slot:gsub("%d$", "") .. ":" .. id
        if seen[key] or (hideRaid and BiS.IsRaid(id)) then
          return
        end
        seen[key] = true
        order = order + 1
        rows[#rows + 1] = { id = id, slot = slot, pick = order == 1, order = order }
      end
      if e.p then
        add(e.p)
      end
      for _, id in ipairs(e.c or {}) do
        add(id)
      end
    end
    -- Items of the same spec from the loot addons, in this slot (the first slot of a pair).
    if extra then
      local key = BiS.ListSlotKey(slot)
      local order = 0
      for _, row in ipairs(rows) do
        if row.slot == slot then
          order = math.max(order, row.order)
        end
      end
      for _, id in ipairs(extra) do
        local seenKey = slot:gsub("%d$", "") .. ":" .. id
        if not seen[seenKey] and BiS.SlotKey(id) == key and not (hideRaid and BiS.IsRaid(id)) then
          seen[seenKey] = true
          order = order + 1
          rows[#rows + 1] = { id = id, slot = slot, pick = order == 1, order = order }
        end
      end
    end
  end
  return rows
end

function BiS.SlotRank(slot)
  return SLOT_RANK[slot] or 99
end

function BiS.Item(id)
  local D = Data()
  return D and D.items[id]
end

function BiS.Name(id)
  local it = BiS.Item(id)
  return it and it.n
end

-- Our slot key from the data (nil when the data does not have the item).
function BiS.SlotKey(id)
  local it = BiS.Item(id)
  if not (it and it.s) then
    return nil
  end
  return ITEM_SLOT[it.s] or it.s
end

function BiS.ListSlotKey(slot)
  return LIST_SLOT[slot] or slot
end

-- "Item level 65 · Requires level 60 · Plate".
function BiS.InfoLine(id)
  local it = BiS.Item(id)
  if not it then
    return nil
  end
  local parts = {}
  if it.i then
    parts[#parts + 1] = string.format(L["BIS_ILVL"], it.i)
  end
  if it.r and it.r > 1 then
    parts[#parts + 1] = string.format(L["BIS_REQ"], it.r)
  end
  if it.am and ARMOR[it.am] then
    parts[#parts + 1] = L[ARMOR[it.am]]
  end
  if it.f then
    parts[#parts + 1] = it.f == "Horde" and L["FACTION_HORDE"] or L["FACTION_ALLIANCE"]
  end
  return table.concat(parts, "  ·  ")
end

local function SideOK(f, faction)
  return f == nil or f == faction
end

local function StandingName(s)
  local g = rawget(_G, "FACTION_STANDING_LABEL" .. tostring(s))
  if type(g) == "string" and g ~= "" then
    return g
  end
  return STANDING[s] or tostring(s)
end

local function Place(who, where, spots, faction)
  local text = who or ""
  for _, at in ipairs(spots or {}) do
    if SideOK(at.f, faction) and (not who or at.who == who) and at.x then
      return string.format(L["BIS_AT_COORDS"], text, at.place or at.z or where or "?", at.z or "", at.x, at.y)
    end
  end
  if where then
    return text ~= "" and (text .. " — " .. where) or where
  end
  return text
end

-- One source in words.
local function SourceText(src, it, faction)
  local k = src.k
  if k == "vendor" then
    local line = string.format(L["BIS_SRC_VENDOR"], Place(src.who, src.where, it.at, faction))
    if src.cost then
      local parts = {}
      for _, c in ipairs(src.cost) do
        parts[#parts + 1] = c.a .. "x " .. c.n
      end
      line = line .. "  (" .. table.concat(parts, " + ") .. ")"
    end
    return line
  elseif k == "drop" then
    if src.who and src.where then
      return string.format(L["BIS_SRC_DROP"], src.who .. " — " .. src.where)
    end
    return string.format(L["BIS_SRC_DROP"], src.who or src.where or (it.dz or "?"))
  elseif k == "quest" then
    local line = string.format(L["BIS_SRC_QUEST"], src.quest or "?")
    if src.giver then
      line = line .. " — " .. Place(src.giver, nil, it.at, faction)
    end
    return line
  elseif k == "craft" then
    return string.format(L["BIS_SRC_CRAFT"], src.skill or "?", src.rank or 0)
  elseif k == "world" then
    return L["BIS_SRC_WORLD"]
  elseif k == "honor" then
    return string.format(L["BIS_SRC_HONOR"], src.rank or 0)
  elseif k == "honormarks" then
    return L["BIS_SRC_HONOR_MARKS"]
  elseif k == "rep" then
    return string.format(L["BIS_SRC_REP"], src.faction or "?", StandingName(src.standing))
  elseif k == "questreward" then
    return L["BIS_SRC_QUEST_REWARD"]
  end
  return nil
end

-- The sources for your side, one line each (at most 3).
function BiS.SourceLines(id, faction)
  local it = BiS.Item(id)
  local out = {}
  if not (it and it.src) then
    return out
  end
  faction = faction or ns.Compat.Faction()
  for _, src in ipairs(it.src) do
    if SideOK(src.f, faction) and #out < 3 then
      local line = SourceText(src, it, faction)
      if line then
        out[#out + 1] = line
      end
    end
  end
  -- Only the other side sells it: say so.
  if #out == 0 and it.src[1] then
    out[1] = SourceText(it.src[1], it, it.src[1].f) or nil
  end
  return out
end

-- The first source, short (for a list row).
function BiS.ShortSource(id, faction)
  return BiS.SourceLines(id, faction)[1]
end

-- Where to go: the sources, one per line.
function BiS.WhereText(id, faction)
  local lines = BiS.SourceLines(id, faction)
  if #lines == 0 then
    return nil
  end
  return table.concat(lines, "\n")
end

-- How to get it: the guide's short text and its first steps (English, as the data has them).
function BiS.HowText(id)
  local it = BiS.Item(id)
  if not it then
    return nil
  end
  local lines = {}
  local rep = BiS.BgRep(id)
  if rep then
    lines[#lines + 1] = rep
  end
  if it.g then
    lines[#lines + 1] = it.g
  end
  for i, step in ipairs(it.steps or {}) do
    if i <= 3 then
      lines[#lines + 1] = i .. ". " .. step
    end
  end
  if #lines == 0 then
    return nil
  end
  return table.concat(lines, "\n")
end

-- The armor each class can wear (c = cloth, l = leather, m = mail, p = plate).
local WEARS = {
  WARRIOR = { c = true, l = true, m = true, p = true }, PALADIN = { c = true, l = true, m = true, p = true },
  HUNTER = { c = true, l = true, m = true }, SHAMAN = { c = true, l = true, m = true },
  ROGUE = { c = true, l = true }, DRUID = { c = true, l = true },
  PRIEST = { c = true }, MAGE = { c = true }, WARLOCK = { c = true },
}

-- true / false from the data alone (class, faction, armor, weapon), nil when the data does not say.
function BiS.CanUse(id, class, faction)
  local it = BiS.Item(id)
  if not it then
    return nil
  end
  if it.f and faction and it.f ~= faction then
    return false
  end
  if class and it.am and WEARS[class] and not WEARS[class][it.am] then
    return false
  end
  -- Mana and spell stats are no use to a Warrior or a Rogue.
  if it.cs and (class == "WARRIOR" or class == "ROGUE") then
    return false
  end
  local D = Data()
  local weapons = D and D.weapons and class and D.weapons[class]
  if weapons and it.wk and not weapons[it.wk] then
    return false
  end
  if it.cl and class then
    for _, c in ipairs(it.cl) do
      if c == class then
        return true
      end
    end
    return false
  end
  return nil
end

---------------------------------------------------------------- the complete gear catalog
-- The kinds of source, in the order of the filter menu.
BiS.CATEGORIES = { "all", "dungeon", "quest", "craft", "vendor", "rep", "pvp", "drop", "world", "raid" }

local allGear
-- Every gear item with a known source (about 9,300), best item level first.
function BiS.AllGear()
  if allGear then
    return allGear
  end
  local D = Data()
  allGear = {}
  for id, it in pairs(D and D.items or {}) do
    if it.cat and it.cat ~= "other" then
      allGear[#allGear + 1] = id
    end
  end
  local items = D and D.items or {}
  table.sort(allGear, function(a, b)
    local ia, ib = items[a], items[b]
    if (ia.i or 0) ~= (ib.i or 0) then
      return (ia.i or 0) > (ib.i or 0)
    end
    if (ia.q or 0) ~= (ib.q or 0) then
      return (ia.q or 0) > (ib.q or 0)
    end
    return (ia.n or "") < (ib.n or "")
  end)
  return allGear
end

function BiS.Category(id)
  local it = BiS.Item(id)
  return it and it.cat
end

-- The short names of the stats (the data's codes).
local STAT = {
  st = "STA", sr = "STR", ag = "AGI", ["in"] = "INT", si = "SPI", ap = "AP", rap = "RAP", fap = "FAP",
  sp = "SP", he = "HEAL", sd = "SPELLDMG", cr = "CRIT", hi = "HIT", ha = "HASTE", de = "DEF", ["do"] = "DODGE",
  pa = "PARRY", bl = "BLOCK", bv = "BLOCKV", mp = "MP5", hp = "HP5", hl = "HEALTH", ma = "MANA", ba = "ARMORB",
  a = "ARMOR", w = "DPS", his = "SPELLHIT", crs = "SPELLCRIT", him = "HIT", crm = "CRIT", hir = "HIT", crr = "CRIT",
  fd = "FIRE", fzd = "FROST", nd = "NATURE", shd = "SHADOW", ad = "ARCANE", hd = "HOLY",
  rf = "RFIRE", rz = "RFROST", rn = "RNATURE", rs = "RSHADOW", rc = "RARCANE",
}
-- The data writes these in points: 14 points = 1%.
local PERCENT = { cr = true, hi = true, ha = true, ["do"] = true, pa = true, bl = true, his = true, crs = true,
  has = true, him = true, crm = true, hir = true, crr = true, ham = true, har = true }

-- "+15 STR · +10 STA · +1% Crit · 52.4 DPS" (armor left out: the tooltip has it).
function BiS.StatsText(id)
  local it = BiS.Item(id)
  if not (it and it.st) then
    return nil
  end
  local parts = {}
  for key, value in it.st:gmatch("(%a+)([%d%.%-]+)") do
    local name = STAT[key]
    if name and key ~= "a" then
      local label = rawget(L, "STAT_" .. name) or name
      if key == "w" then
        parts[#parts + 1] = value .. " " .. label
      elseif PERCENT[key] and tonumber(value) then
        local pct = tonumber(value) / 14
        parts[#parts + 1] = "+" .. (pct == math.floor(pct) and tostring(pct) or string.format("%.1f", pct)) .. "% " .. label
      else
        parts[#parts + 1] = "+" .. value .. " " .. label
      end
    end
  end
  if #parts == 0 then
    return nil
  end
  return table.concat(parts, " · ")
end

-- Every PvP reward of our data (honor, honor + marks, battleground reputation).
function BiS.PvPItems()
  local D = Data()
  return D and D.pvpItems or {}
end

-- The honor rank an item needs (from its source), or nil.
function BiS.HonorRank(id)
  local it = BiS.Item(id)
  for _, src in ipairs(it and it.src or {}) do
    if src.k == "honor" then
      return src.rank
    end
  end
  return nil
end

-- The battleground reputation of an item, for your side: "Frostwolf Clan (Alterac Valley)", or nil.
local BG_REP = {
  wsg = { Horde = "Warsong Outriders", Alliance = "Silverwing Sentinels", bg = "Warsong Gulch" },
  ab = { Horde = "The Defilers", Alliance = "The League of Arathor", bg = "Arathi Basin" },
  av = { Horde = "Frostwolf Clan", Alliance = "Stormpike Guard", bg = "Alterac Valley" },
}
function BiS.BgRep(id, faction)
  local it = BiS.Item(id)
  local rep = it and it.bgr and BG_REP[it.bgr]
  if not rep then
    return nil
  end
  return string.format(L["BIS_BG_REP"], rep[faction or ns.Compat.Faction()] or rep.Horde, rep.bg)
end

-- The specs whose PvP list has this item as the best of a slot: { "Arms Warrior", ... }.
function BiS.PickedBy(id, faction)
  local D = Data()
  local out = {}
  if not D then
    return out
  end
  faction = faction or ns.Compat.Faction()
  for specId, byFaction in pairs(D.lists) do
    local F = byFaction[faction]
    local main = F and F.pvp
    if main then
      for _, e in pairs(main) do
        if e.p == id then
          out[#out + 1] = BiS.SpecLabel(specId)
          break
        end
      end
    end
  end
  table.sort(out)
  return out
end
