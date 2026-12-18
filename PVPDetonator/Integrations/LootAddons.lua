-- PvP Detonator: other loot addons (AtlasLoot Classic Forever, Forever Atlas, NeedRoll and similar).
-- We never need them. When one is installed:
--   * we name it in the Gear screen (so you know your BiS data is there);
--   * we try to read its favourites / wish lists (item IDs) into the gear catalog;
--   * its tooltip lines (drop source, BiS notes) show when you hover an item in our screens, because
--     we show the game's own item tooltip.
-- Their inner tables are not documented for WoW: Forever, so every read is guarded (pcall) and
-- only takes plain item IDs. Anything else is ignored.
local _, ns = ...

local LootAddons = {}
ns.LootAddons = LootAddons

local PATTERNS = { "^AtlasLoot", "ForeverAtlas", "^NeedRoll", "LootPilot", "BiS", "Bis", "BIS", "^ForeverLoot" }

-- The saved tables these addons may use, and the names of the parts that hold item lists.
local SAVED = { "AtlasLootClassicDB", "AtlasLootDB", "AtlasLootClassicForeverDB", "ForeverAtlasDB", "NeedRollDB", "NeedRollCharDB" }
local LIST_WORDS = { "favourite", "favorite", "wishlist", "wish", "bis", "lists", "starred" }

local function AddonList()
  local num = (C_AddOns and C_AddOns.GetNumAddOns) or rawget(_G, "GetNumAddOns")
  local info = (C_AddOns and C_AddOns.GetAddOnInfo) or rawget(_G, "GetAddOnInfo")
  local out = {}
  local count = tonumber(ns.Compat.Call(num)) or 0
  for i = 1, count do
    local name, title = ns.Compat.Call(info, i)
    if name then
      out[#out + 1] = { name = name, title = title or name }
    end
  end
  return out
end

-- The loot addons installed: { { name, title, loaded } }.
function LootAddons.Detect()
  local found = {}
  for _, a in ipairs(AddonList()) do
    for _, p in ipairs(PATTERNS) do
      if a.name:find(p) then
        local title = type(a.title) == "string" and a.title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or a.name
        found[#found + 1] = { name = a.name, title = title, loaded = ns.Compat.IsAddOnLoaded(a.name) }
        break
      end
    end
  end
  return found
end

local function HasListWord(key)
  if type(key) ~= "string" then
    return false
  end
  local lower = key:lower()
  for _, w in ipairs(LIST_WORDS) do
    if lower:find(w, 1, true) then
      return true
    end
  end
  return false
end

local function IsItemID(k)
  return type(k) == "number" and k >= 1 and k <= 400000 and k == math.floor(k)
end

-- Walks a saved table (depth-limited). Under a part named like a list ("Favourites", "wishlist"...),
-- takes numbers that look like item IDs: as keys (list[itemID] = true / "note") or as values
-- ({ 12345, 23456 }), or "i:12345" strings.
local function Collect(t, depth, inList, out, seen)
  if depth > 7 or type(t) ~= "table" or seen[t] then
    return
  end
  seen[t] = true
  for k, v in pairs(t) do
    local listHere = inList or HasListWord(k)
    if listHere then
      if IsItemID(k) and (v == true or type(v) == "string" or type(v) == "number") then
        out[k] = type(v) == "string" and v or out[k] or true
      elseif IsItemID(v) and type(k) == "number" then
        out[v] = out[v] or true
      elseif type(v) == "string" then
        for id in v:gmatch("i:(%d+)") do
          id = tonumber(id)
          if IsItemID(id) then
            out[id] = out[id] or true
          end
        end
      end
    end
    if type(v) == "table" then
      Collect(v, depth + 1, listHere, out, seen)
    end
  end
end

-- Item IDs from the installed loot addons' favourites and wish lists: { [itemID] = sourceName }.
function LootAddons.ReadLists()
  local out = {}
  for _, name in ipairs(SAVED) do
    local saved = rawget(_G, name)
    if type(saved) == "table" then
      local found = {}
      local ok = pcall(Collect, saved, 1, false, found, {})
      if ok then
        for id in pairs(found) do
          out[id] = out[id] or name:gsub("DB$", ""):gsub("Char$", "")
        end
      end
    end
  end
  return out
end

-- Pulls those lists into the gear catalog. Returns how many new items came in.
function LootAddons.Import()
  local imported = ns.DB.char.imported
  local added = 0
  for id, from in pairs(LootAddons.ReadLists()) do
    if not imported[id] then
      imported[id] = { from = from, at = time() }
      ns.Compat.RequestItem(id)
      added = added + 1
    end
  end
  if added > 0 then
    ns.Events.Fire("GearListChanged")
  end
  return added
end

---------------------------------------------------------------- AtlasLoot lists (BiS and PvP)
-- AtlasLoot keeps its loot tables in AtlasLoot.ItemDB.Storage[module][content].items[part][difficulty]
-- = { { position, itemID }, ... }. Its BiS and PvP modules load on demand: we load them only when
-- you open the list menu of the Gear screen, and only if AtlasLoot itself is on.
local AL_MODULES = { "AtlasLootClassic_BiS" } -- its PvP lists: our own data has every PvP reward
local external -- { { key, from, name, parts = { { label, ids } } } }, read once

local function LoadOnDemand(name)
  if ns.Compat.IsAddOnLoaded(name) then
    return true
  end
  local load = (C_AddOns and C_AddOns.LoadAddOn) or rawget(_G, "LoadAddOn")
  if not load then
    return false
  end
  local ok, loaded = pcall(load, name)
  return ok and (loaded == true or loaded == 1)
end

local function ItemOf(entry)
  local v = type(entry) == "table" and entry[2] or nil
  if type(v) == "string" then
    v = tonumber(v:match("^i?(%d+)$"))
  end
  if IsItemID(v) then
    return v
  end
  return nil
end

local function ReadAtlasLoot(out)
  local al = rawget(_G, "AtlasLoot")
  local storage = type(al) == "table" and type(al.ItemDB) == "table" and al.ItemDB.Storage
  if type(storage) ~= "table" then
    return
  end
  for _, module in ipairs(AL_MODULES) do
    LoadOnDemand(module)
    local db = rawget(storage, module)
    if type(db) == "table" then
      for contentKey, content in pairs(db) do
        if type(contentKey) == "string" and contentKey:sub(1, 2) ~= "__" and type(content) == "table"
          and type(rawget(content, "items")) == "table" then
          local list = { key = module .. ":" .. contentKey, from = "AtlasLoot", module = module, parts = {} }
          list.name = type(content.name) == "string" and content.name or contentKey
          for _, part in ipairs(content.items) do
            if type(part) == "table" then
              local ids, seen = {}, {}
              for diff, entries in pairs(part) do
                if type(diff) == "number" and type(entries) == "table" then
                  for _, entry in ipairs(entries) do
                    local id = ItemOf(entry)
                    if id and not seen[id] then
                      seen[id] = true
                      ids[#ids + 1] = id
                    end
                  end
                end
              end
              if #ids > 0 then
                local label = type(part.name) == "string" and part.name or ("#" .. (#list.parts + 1))
                list.parts[#list.parts + 1] = { label = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), ids = ids }
              end
            end
          end
          if #list.parts > 0 then
            out[#out + 1] = list
          end
        end
      end
    end
  end
end

-- The lists of the loot addons installed (AtlasLoot BiS and PvP), sorted by name. Empty without them.
function LootAddons.ExternalLists(reload)
  if external and not reload then
    return external
  end
  local out = {}
  pcall(ReadAtlasLoot, out)
  table.sort(out, function(a, b)
    if a.module ~= b.module then
      return a.module < b.module
    end
    return a.name < b.name
  end)
  external = out
  return out
end

function LootAddons.ExternalList(key)
  for _, list in ipairs(LootAddons.ExternalLists()) do
    if list.key == key then
      return list
    end
  end
  return nil
end

-- AtlasLoot's BiS list of each of our specs (its content key in AtlasLootClassic_BiS).
local AL_SPEC = {
  ["rogue-combat"] = "Rogue", ["hunter-beast-mastery"] = "HunterBM", ["hunter-marksmanship"] = "HunterMM",
  ["hunter-survival"] = "HunterSV", ["druid-balance"] = "DruidBalance", ["druid-feral-tank"] = "DruidBear",
  ["druid-feral"] = "DruidCat", ["druid-restoration"] = "DruidResto", ["warrior-arms"] = "WarriorArms",
  ["warrior-fury"] = "WarriorFury", ["warrior-protection"] = "WarriorProtection", ["paladin-holy"] = "PalHoly",
  ["paladin-protection"] = "PalProt", ["paladin-retribution"] = "PalRet", ["priest-holy"] = "PriestHoly",
  ["priest-shadow"] = "PriestShadow", ["shaman-elemental"] = "ShamanEle", ["shaman-enhancement"] = "ShamanEnh",
  ["shaman-restoration"] = "ShamanResto", ["mage-arcane"] = "MageArc", ["mage-frost"] = "MageFrost",
  ["warlock-affliction"] = "WarlockAff", ["warlock-demonology"] = "WarlockDemonology",
  ["warlock-destruction"] = "WarlockDestruction",
}

-- The item IDs of a spec's list in the loot addons (empty without them), in their order.
function LootAddons.SpecItems(specId)
  local key = AL_SPEC[specId]
  if not key or not LootAddons.HasAtlasLoot() then
    return {}
  end
  local list = LootAddons.ExternalList("AtlasLootClassic_BiS:" .. key)
  local out, seen = {}, {}
  for _, part in ipairs(list and list.parts or {}) do
    for _, id in ipairs(part.ids) do
      if not seen[id] then
        seen[id] = true
        out[#out + 1] = id
      end
    end
  end
  return out
end

function LootAddons.HasAtlasLoot()
  return ns.Compat.IsAddOnLoaded("AtlasLootClassic") or rawget(_G, "AtlasLoot") ~= nil
end

---------------------------------------------------------------- BiS lines from tooltips
-- BiS addons such as SpecBisTooltip keep their data inside the addon (nothing we can read), but they
-- write it on the game's item tooltip. When you hover an item in our screens, we keep the BiS lines
-- they wrote, and show them with the item. Nothing is saved: it is read again in each session.
local tipLines = {}

local function Clean(text)
  if type(text) ~= "string" then
    return nil
  end
  text = text:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then
    return nil
  end
  return text
end

function LootAddons.BisAddonLoaded()
  for _, a in ipairs(LootAddons.Detect()) do
    if a.loaded and a.name:lower():find("bis", 1, true) then
      return a.title
    end
  end
  return nil
end

function LootAddons.CaptureTooltip(tooltip, itemID)
  if not (itemID and tooltip and tooltip.NumLines and tooltip.GetName) then
    return
  end
  local from = LootAddons.BisAddonLoaded()
  if not from then
    return
  end
  local name = tooltip:GetName()
  local lines = {}
  for i = 2, (tooltip:NumLines() or 0) do
    local left = name and rawget(_G, name .. "TextLeft" .. i)
    local text = left and Clean(left:GetText())
    if text then
      local lower = text:lower()
      if lower:find("bis", 1, true) or lower:find("best in slot", 1, true) or lower:find("melhor", 1, true) then
        local right = rawget(_G, name .. "TextRight" .. i)
        local extra = right and right:IsShown() and Clean(right:GetText())
        lines[#lines + 1] = extra and (text .. "  " .. extra) or text
        if #lines >= 5 then
          break
        end
      end
    end
  end
  if #lines > 0 then
    tipLines[itemID] = { from = from, lines = lines }
  end
end

-- What a BiS addon wrote on this item's tooltip: { from, lines } or nil.
function LootAddons.TooltipLines(itemID)
  return tipLines[itemID]
end

ns.Events.On("Ready", function()
  -- The loot addons load their data a bit after login.
  ns.Events.After(8, function()
    pcall(LootAddons.Import)
  end)
end)
