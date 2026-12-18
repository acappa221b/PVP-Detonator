-- PvP Detonator: the gear tracker. A catalog (the PvP items we know + items from loot addons + items
-- you add by link) and your list of tracked items. When you get a tracked item, it turns green
-- ("Obtained") and stays so, with the date.
local _, ns = ...

local GearTracker = {}
ns.GearTracker = GearTracker

local Compat, Gear, DB = ns.Compat, ns.Gear, ns.DB

-- Every item of the catalog: { [itemID] = { from = "builtin"/addon name/"manual", data = Gear entry } }.
function GearTracker.Catalog()
  local out = {}
  for _, item in ipairs(Gear.LIST) do
    out[item.id] = { from = "builtin", data = item }
  end
  -- Every PvP reward of our BiS data: honor, marks, battleground reputation.
  if ns.BiS then
    for _, id in ipairs(ns.BiS.PvPItems()) do
      out[id] = out[id] or { from = "bis" }
    end
  end
  for id, info in pairs(DB.char.imported) do
    out[id] = out[id] or { from = info.from or "manual", note = info.note }
  end
  for id in pairs(DB.char.tracked) do
    out[id] = out[id] or { from = (ns.BiS and ns.BiS.Item(id)) and "bis" or "manual" }
  end
  return out
end

-- An item's name: the game's, else our BiS data's.
function GearTracker.NameOf(id)
  local name = Compat.GetItemInfo(id)
  return name or (ns.BiS and ns.BiS.Name(id)) or nil
end

-- One row per item name: the same item comes in many copies (one per level, one per side). The rows
-- are sorted best first, so the first copy of a name is kept. group: names repeat only inside a group.
local function OnePerName(rows, group)
  local out, seen = {}, {}
  for _, row in ipairs(rows) do
    local key = (group and group(row) or "") .. "|" .. tostring(row.name):lower()
    if not seen[key] then
      seen[key] = true
      out[#out + 1] = row
    end
  end
  return out
end
GearTracker.OnePerName = OnePerName

-- The complete gear catalog (list.kind = "gear"): every item with a known source, best first.
-- Fast: it only uses our data (no item requests to the server for thousands of items).
-- list.cat = a kind of source or "all". usableOnly: your class, side and level.
local function GearRows(list, opts)
  local text = opts.text and opts.text ~= "" and opts.text:lower() or nil
  local class, faction, level = Compat.PlayerClass(), Compat.Faction(), Compat.PlayerLevel()
  local catalog = DB.char.tracked
  local rows = {}
  for _, id in ipairs(ns.BiS.AllGear()) do
    local it = ns.BiS.Item(id)
    local keep = not list.cat or list.cat == "all" or it.cat == list.cat
    if keep and opts.trackedOnly and not catalog[id] then
      keep = false
    end
    if keep and opts.slot and opts.slot ~= "all" and ns.BiS.SlotKey(id) ~= opts.slot then
      keep = false
    end
    if keep and opts.usableOnly and ((it.r or 1) > level or ns.BiS.CanUse(id, class, faction) == false) then
      keep = false
    end
    if keep and text and not (it.n and it.n:lower():find(text, 1, true)) then
      keep = false
    end
    if keep then
      rows[#rows + 1] = { id = id, name = it.n or ("item:" .. id), entry = { from = "bis" }, gear = true }
    end
  end
  return OnePerName(rows)
end

-- The rows of a spec's BiS list, slot by slot: our list, and the same spec's list of the loot addons.
-- list = { kind = "bis", spec, variant, hideRaid }.
local function ListRows(list, opts)
  if list.kind == "gear" then
    return GearRows(list, opts)
  end
  local text = opts.text and opts.text ~= "" and opts.text:lower() or nil
  local catalog = GearTracker.Catalog()
  local source = {}
  local extra = ns.LootAddons.SpecItems(list.spec)
  for _, r in ipairs(ns.BiS.List(list.spec, Compat.Faction(), list.variant, list.hideRaid, extra)) do
    source[#source + 1] = { id = r.id, group = ns.BiS.SlotRank(r.slot), order = r.order, pick = r.pick,
      slotKey = ns.BiS.ListSlotKey(r.slot) }
  end
  local rows = {}
  for _, r in ipairs(source) do
    local name = GearTracker.NameOf(r.id)
    if not Compat.GetItemInfo(r.id) then
      Compat.RequestItem(r.id)
    end
    local keep = true
    if opts.trackedOnly and not DB.char.tracked[r.id] then
      keep = false
    end
    if keep and opts.slot and opts.slot ~= "all" and (r.slotKey or Gear.SlotOf(r.id)) ~= opts.slot then
      keep = false
    end
    if keep and text and not (name and name:lower():find(text, 1, true)) then
      keep = false
    end
    if keep then
      rows[#rows + 1] = {
        id = r.id, name = name or ("item:" .. r.id),
        entry = catalog[r.id] or { from = "bis" },
        list = { group = r.group, order = r.order, pick = r.pick, label = r.label },
      }
    end
  end
  table.sort(rows, function(a, b)
    if a.list.group ~= b.list.group then
      return a.list.group < b.list.group
    end
    return a.list.order < b.list.order
  end)
  return OnePerName(rows, function(row) return row.list.group end)
end

-- The catalog for the screen, sorted: rank, then slot, then name.
-- opts = { slot = "all"/key, usableOnly = bool, text = "search", trackedOnly = bool, list = see ListRows }
function GearTracker.Filtered(opts)
  opts = opts or {}
  if opts.list then
    return ListRows(opts.list, opts)
  end
  local class, faction = Compat.PlayerClass(), Compat.Faction()
  local text = opts.text and opts.text ~= "" and opts.text:lower() or nil
  local rows = {}
  for id, entry in pairs(GearTracker.Catalog()) do
    local name = GearTracker.NameOf(id)
    if not Compat.GetItemInfo(id) then
      Compat.RequestItem(id)
    end
    local keep = true
    if opts.trackedOnly and not DB.char.tracked[id] then
      keep = false
    end
    if keep and opts.slot and opts.slot ~= "all" and Gear.SlotOf(id) ~= opts.slot then
      keep = false
    end
    if keep and opts.usableOnly and Gear.CanUse(id, class, faction) == false then
      keep = false
    end
    if keep and text and not (name and name:lower():find(text, 1, true)) then
      keep = false
    end
    if keep then
      rows[#rows + 1] = { id = id, name = name or ("item:" .. id), entry = entry }
    end
  end
  table.sort(rows, function(a, b)
    -- Built-in items by rank (no rank = 0: the blue set), then items from addons and links.
    local function RankOf(row)
      if row.entry.data then
        return row.entry.data.rank or 0
      end
      if row.entry.from == "bis" then
        return ns.BiS.HonorRank(row.id) or 0
      end
      return 99
    end
    local ra, rb = RankOf(a), RankOf(b)
    if ra ~= rb then
      return ra < rb
    end
    if a.name ~= b.name then
      return a.name < b.name
    end
    -- The same name: the best copy first (it is the one kept).
    local ia, ib = ns.BiS.Item(a.id), ns.BiS.Item(b.id)
    return (ia and ia.i or 0) > (ib and ib.i or 0)
  end)
  return OnePerName(rows)
end

function GearTracker.IsTracked(id)
  return DB.char.tracked[id] ~= nil
end

function GearTracker.Toggle(id)
  local tracked = DB.char.tracked
  if tracked[id] then
    tracked[id] = nil
  else
    tracked[id] = { at = time() }
    if GearTracker.Have(id) then
      tracked[id].obtainedAt = time()
    end
  end
  ns.Events.Fire("GearListChanged")
end

function GearTracker.Have(id)
  return Compat.GetItemCount(id, true) > 0
end

-- "have" (in bags/bank/worn now), "obtained" (got it once), or nil.
function GearTracker.State(id)
  if GearTracker.Have(id) then
    return "have"
  end
  local t = DB.char.tracked[id]
  if t and t.obtainedAt then
    return "obtained"
  end
  return nil
end

-- How many tracked items you have / the list size.
function GearTracker.Progress()
  local total, done = 0, 0
  for id in pairs(DB.char.tracked) do
    total = total + 1
    if GearTracker.State(id) then
      done = done + 1
    end
  end
  return done, total
end

-- Can you buy it now? { ok, missing = { rank = n, honor = n, marks = { key = n } } }
function GearTracker.Afford(id)
  local data = Gear.BY_ID[id]
  if not data then
    return nil
  end
  local missing = { marks = {} }
  local ok = true
  local rank = ns.Rank.Info().rank
  if data.rank and rank < data.rank then
    missing.rank = data.rank
    ok = false
  end
  local honor = ns.Currency.HonorSummary().have
  if data.honor and honor < data.honor then
    missing.honor = data.honor - honor
    ok = false
  end
  for key, n in pairs(data.marks or {}) do
    local have = ns.Marks.Count(key)
    if have < n then
      missing.marks[key] = n - have
      ok = false
    end
  end
  return { ok = ok, missing = missing }
end

-- What it costs to buy every item of your list you do not have yet.
-- { items, honor, honorLeft, marks = { key = n }, marksLeft = { key = n }, gold, unknown, rank }
--   honorLeft / marksLeft = what you still need on top of what you have now.
function GearTracker.CostLeft()
  local out = { items = 0, honor = 0, marks = {}, marksLeft = {}, gold = 0, unknown = 0, rank = 0 }
  for id in pairs(DB.char.tracked) do
    if not GearTracker.State(id) then
      out.items = out.items + 1
      local data = Gear.BY_ID[id]
      if data then
        out.honor = out.honor + (data.honor or 0)
        out.gold = out.gold + (data.gold or 0)
        out.rank = math.max(out.rank, data.rank or 0)
        for key, n in pairs(data.marks or {}) do
          out.marks[key] = (out.marks[key] or 0) + n
        end
      else
        out.unknown = out.unknown + 1
      end
    end
  end
  out.honorLeft = math.max(0, out.honor - (ns.Currency.HonorSummary().have or 0))
  for key, n in pairs(out.marks) do
    local left = n - ns.Marks.Count(key)
    if left > 0 then
      out.marksLeft[key] = left
    end
  end
  return out
end

-- Adds items from a text: item links, "i:12345" (the AtlasLoot export) or plain numbers.
function GearTracker.AddFromText(text, track)
  if type(text) ~= "string" then
    return 0
  end
  local ids = {}
  for id in text:gmatch("item:(%d+)") do
    ids[tonumber(id)] = true
  end
  for id in text:gmatch("i:(%d+)") do
    ids[tonumber(id)] = true
  end
  if not next(ids) then
    for id in text:gmatch("(%d%d%d+)") do
      ids[tonumber(id)] = true
    end
  end
  local added = 0
  for id in pairs(ids) do
    if id and id > 0 and id < 1000000 then
      if not Gear.BY_ID[id] and not DB.char.imported[id] then
        DB.char.imported[id] = { from = "manual", at = time() }
      end
      if track and not DB.char.tracked[id] then
        DB.char.tracked[id] = { at = time() }
      end
      Compat.RequestItem(id)
      added = added + 1
    end
  end
  if added > 0 then
    ns.Events.Fire("GearListChanged")
  end
  return added
end

function GearTracker.Remove(id)
  DB.char.imported[id] = nil
  DB.char.tracked[id] = nil
  ns.Events.Fire("GearListChanged")
end

-- A tracked item came in: green, with a message.
local function Scan()
  if not DB.char then
    return
  end
  for id, t in pairs(DB.char.tracked) do
    if not t.obtainedAt and GearTracker.Have(id) then
      t.obtainedAt = time()
      local _, link = Compat.GetItemInfo(id)
      ns.Util.Print(string.format(ns.L["GEAR_OBTAINED_MSG"], link or ("item:" .. id)))
      if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then
        pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST)
      end
      ns.Events.Fire("GearListChanged")
    end
  end
end
GearTracker.Scan = Scan

local pending = false
local function ScanSoon()
  if pending then
    return
  end
  pending = true
  ns.Events.After(1, function()
    pending = false
    Scan()
  end, "gear scan")
end

ns.Events.On("Ready", Scan)
ns.Events.OnGame("BAG_UPDATE_DELAYED", ScanSoon)
ns.Events.OnGame("BAG_UPDATE", ScanSoon)
ns.Events.OnGame("PLAYER_EQUIPMENT_CHANGED", ScanSoon)
ns.Events.OnGame("GET_ITEM_INFO_RECEIVED", function()
  ns.Events.Fire("ItemInfoReceived")
end)
