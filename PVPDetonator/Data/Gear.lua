-- PvP Detonator: the PvP items we know in WoW: Forever, with where and how to get them.
--
-- Source: fan guides of December 2026 (item IDs from wowforever.be; costs from gamingcy.com). Costs
-- can change with hotfixes: the merchant in the game is always right. Items from loot addons
-- (AtlasLoot and others) and items you add by link join this list in the game (Track/GearTracker.lua).
--
-- Fields: id, rank (rank needed), slot (our slot key), honor, marks = { bgKey = n }, gold (copper),
--   faction ("Alliance"/"Horde"/nil for both), vendor (key of the vendor text), kind ("gear"/"seal"/...).
local _, ns = ...

local Gear = {}
ns.Gear = Gear

-- Our slot keys, in the order of the slot filter.
Gear.SLOTS = {
  "all", "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet",
  "finger", "trinket", "weapon", "offhand", "ranged", "tabard", "seal", "other",
}

-- The game's equip location -> our slot key.
Gear.EQUIP_TO_SLOT = {
  INVTYPE_HEAD = "head", INVTYPE_NECK = "neck", INVTYPE_SHOULDER = "shoulder", INVTYPE_CLOAK = "back",
  INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands",
  INVTYPE_WAIST = "waist", INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet", INVTYPE_FINGER = "finger",
  INVTYPE_TRINKET = "trinket", INVTYPE_WEAPON = "weapon", INVTYPE_2HWEAPON = "weapon",
  INVTYPE_WEAPONMAINHAND = "weapon", INVTYPE_WEAPONOFFHAND = "offhand", INVTYPE_SHIELD = "offhand",
  INVTYPE_HOLDABLE = "offhand", INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged",
  INVTYPE_THROWN = "ranged", INVTYPE_RELIC = "ranged", INVTYPE_TABARD = "tabard", INVTYPE_BODY = "other",
}

Gear.VENDORS = {
  pvp_hall = "VENDOR_PVP_HALL",       -- Champion's Hall (Stormwind) / Hall of Legends (Orgrimmar)
  mounts = "VENDOR_MOUNTS",           -- Lieutenant Karter / Raider Bork
  dalaran = "VENDOR_DALARAN",         -- The Underbelly, Dalaran
  darkspear = "VENDOR_DARKSPEAR",     -- Darkspear Islands quartermasters
  quest = "VENDOR_QUEST",             -- Wizzik Dustfizz, Gadgetzan (weekly PvP quests)
}

local G = 10000 -- one gold in copper
local S = 100   -- one silver in copper

-- Sources (December 2026): vendor lists of forever.warcraftdb.com (costs), Wowhead Forever tooltips
-- (names, ranks, sets), skill-capped.com + mobalytics (blue set costs: no vendor dump has them).
Gear.LIST = {
  -- Rank 1: tabard
  { id = 272694, rank = 1, slot = "tabard", faction = "Alliance", gold = 1 * G, vendor = "pvp_hall", kind = "gear" },
  { id = 272449, rank = 1, slot = "tabard", faction = "Horde", gold = 1 * G, vendor = "pvp_hall", kind = "gear" },
  -- Rank 2: the PvP trinket (every class)
  { id = 274445, rank = 2, slot = "trinket", faction = "Alliance", honor = 5250, gold = 1.5 * G, vendor = "pvp_hall", kind = "gear" },
  { id = 274444, rank = 2, slot = "trinket", faction = "Horde", honor = 5250, gold = 1.5 * G, vendor = "pvp_hall", kind = "gear" },
  -- Rank 3: cloak (stats) or cape (stamina + armor)
  { id = 272698, rank = 3, slot = "back", faction = "Alliance", honor = 4500, marks = { ab = 10 }, vendor = "pvp_hall", kind = "gear" },
  { id = 272699, rank = 3, slot = "back", faction = "Alliance", honor = 4500, marks = { ab = 10 }, vendor = "pvp_hall", kind = "gear" },
  { id = 272578, rank = 3, slot = "back", faction = "Horde", honor = 4500, marks = { ab = 10 }, vendor = "pvp_hall", kind = "gear" },
  { id = 272589, rank = 3, slot = "back", faction = "Horde", honor = 4500, marks = { ab = 10 }, vendor = "pvp_hall", kind = "gear" },
  -- Rank 4: necklace
  { id = 274969, rank = 4, slot = "neck", faction = "Alliance", honor = 7500, marks = { dsi = 10 }, vendor = "pvp_hall", kind = "gear" },
  { id = 274968, rank = 4, slot = "neck", faction = "Horde", honor = 7500, marks = { dsi = 10 }, vendor = "pvp_hall", kind = "gear" },
  -- Rank 5: combat potions
  { id = 18839, rank = 5, slot = "other", gold = 10 * S, vendor = "pvp_hall", kind = "consumable" },
  { id = 18841, rank = 5, slot = "other", gold = 11 * S, vendor = "pvp_hall", kind = "consumable",
    classes = { "MAGE", "PRIEST", "WARLOCK", "DRUID", "SHAMAN", "PALADIN", "HUNTER" } },
  -- Rank 6: tabard
  { id = 272695, rank = 6, slot = "tabard", faction = "Alliance", gold = 4 * G, vendor = "pvp_hall", kind = "gear" },
  { id = 272450, rank = 6, slot = "tabard", faction = "Horde", gold = 4 * G, vendor = "pvp_hall", kind = "gear" },
  -- Rank 7: battle standard
  { id = 18606, rank = 7, slot = "other", faction = "Alliance", gold = 5 * G, vendor = "pvp_hall", kind = "standard" },
  { id = 18607, rank = 7, slot = "other", faction = "Horde", gold = 5 * G, vendor = "pvp_hall", kind = "standard" },
  -- Rank 11: black war mounts (Horde IDs; the Alliance ones are not in the vendor data yet)
  { id = 18247, rank = 11, slot = "other", faction = "Horde", gold = 100 * G, vendor = "mounts", kind = "mount" },
  { id = 18245, rank = 11, slot = "other", faction = "Horde", gold = 100 * G, vendor = "mounts", kind = "mount" },
  { id = 18246, rank = 11, slot = "other", faction = "Horde", gold = 100 * G, vendor = "mounts", kind = "mount" },
  { id = 18248, rank = 11, slot = "other", faction = "Horde", gold = 100 * G, vendor = "mounts", kind = "mount" },
}

-- Ranks 8 to 13: Premier Emboldened Seals. Each one turns the blue PvP piece of its slot into the epic one.
Gear.SEALS = {
  wrist = { id = 275240, rank = 8, honor = 1200 },
  waist = { id = 275244, rank = 8, honor = 1500 },
  feet = { id = 275243, rank = 9, honor = 1500 },
  hands = { id = 275239, rank = 10, honor = 2250 },
  shoulder = { id = 275229, rank = 12, honor = 2250 },
  legs = { id = 275242, rank = 12, honor = 2650 },
  head = { id = 275241, rank = 13, honor = 2650 },
  chest = { id = 275238, rank = 13, honor = 2650 },
}
for slot, seal in pairs(Gear.SEALS) do
  Gear.LIST[#Gear.LIST + 1] = { id = seal.id, rank = seal.rank, slot = "seal", honor = seal.honor,
    vendor = "pvp_hall", kind = "seal", upgrades = slot }
end

-- The blue Premier set: no rank needed, Honor + marks (cost of each slot, the same for every class).
Gear.BLUE_COST = {
  head = { 9000, { av = 15 } },
  chest = { 9350, { ab = 15 } },
  legs = { 9000, { wsg = 15 } },
  shoulder = { 6350, { ab = 10 } },
  hands = { 7500, { wsg = 10 } },
  feet = { 7500, { dsi = 10 } },
  wrist = { 4500, { wsg = 10 } },
  waist = { 6000, { ab = 10 } },
}
Gear.SET_ORDER = { "head", "shoulder", "chest", "wrist", "hands", "waist", "legs", "feet" }

-- PvP armor sets by class and faction: the blue piece and the epic piece of each slot.
Gear.SETS = {
  WARRIOR = {
    Alliance = {
      blue = "Lieutenant Commander's Battlegear", epic = "Field Marshal's Battlegear",
      head = { 272738, 272787 }, chest = { 272739, 272786 }, legs = { 272740, 272788 },
      shoulder = { 272741, 272789 }, hands = { 272717, 272793 }, feet = { 272716, 272792 },
      wrist = { 272828, 272790 }, waist = { 273325, 272791 },
    },
    Horde = {
      blue = "Champion's Battlegear", epic = "Warlord's Battlegear",
      head = { 272480, 272507 }, chest = { 272479, 272506 }, legs = { 272481, 272508 },
      shoulder = { 272637, 272509 }, hands = { 272478, 272513 }, feet = { 272477, 272510 },
      wrist = { 272579, 272511 }, waist = { 273324, 272512 },
    },
  },
}
for class, byFaction in pairs(Gear.SETS) do
  for faction, set in pairs(byFaction) do
    for _, slot in ipairs(Gear.SET_ORDER) do
      local ids, cost, seal = set[slot], Gear.BLUE_COST[slot], Gear.SEALS[slot]
      Gear.LIST[#Gear.LIST + 1] = { id = ids[1], slot = slot, faction = faction, classes = { class },
        honor = cost[1], marks = cost[2], vendor = "pvp_hall", kind = "blue", set = set.blue, setKey = class .. faction .. "blue" }
      Gear.LIST[#Gear.LIST + 1] = { id = ids[2], rank = seal.rank, slot = slot, faction = faction, classes = { class },
        honor = seal.honor, vendor = "pvp_hall", kind = "epic", set = set.epic, setKey = class .. faction .. "epic",
        from = ids[1], seal = seal.id }
    end
  end
end

-- Rank 14 weapons a Warrior can use. 2H: 22,500 Honor + 20 AV. 1H and ranged: 12,000 + 10 DSI.
-- Shields: 10,500 + 10 DSI.
local WEAPONS = {
  Alliance = {
    two = { 272851, 272840, 272848, 272858, 272849 },
    one = { 272693, 272859, 272839, 272847, 272857, 272843, 272844, 272845, 272841, 272842, 272846 },
    shield = { 272838, 278468 },
  },
  Horde = {
    two = { 272604, 272593, 272601, 272682, 272602 },
    one = { 272452, 272684, 272592, 272600, 272681, 272596, 272597, 272598, 272594, 272595, 272599 },
    shield = { 272591, 278469 },
  },
}
local WEAPON_COST = { two = { 22500, { av = 20 } }, one = { 12000, { dsi = 10 } }, shield = { 10500, { dsi = 10 } } }
for faction, groups in pairs(WEAPONS) do
  for group, ids in pairs(groups) do
    for _, id in ipairs(ids) do
      Gear.LIST[#Gear.LIST + 1] = { id = id, rank = 14, slot = group == "shield" and "offhand" or "weapon",
        faction = faction, honor = WEAPON_COST[group][1], marks = WEAPON_COST[group][2], vendor = "pvp_hall", kind = "gear" }
    end
  end
end

Gear.BY_ID = {}
for _, item in ipairs(Gear.LIST) do
  Gear.BY_ID[item.id] = item
end

-- Every item of one set (setKey), in slot order.
function Gear.SetItems(setKey)
  local out = {}
  for _, slot in ipairs(Gear.SET_ORDER) do
    for _, item in ipairs(Gear.LIST) do
      if item.setKey == setKey and item.slot == slot then
        out[#out + 1] = item
      end
    end
  end
  return out
end

---------------------------------------------------------------- can my class use it?
-- Armor the class can wear at level 40+ (Mail for Hunters and Shamans from 40, Plate for Warriors
-- and Paladins from 40).
local ARMOR = {
  WARRIOR = { Cloth = true, Leather = true, Mail = true, Plate = true, Shields = true },
  PALADIN = { Cloth = true, Leather = true, Mail = true, Plate = true, Shields = true, Librams = true },
  HUNTER = { Cloth = true, Leather = true, Mail = true },
  SHAMAN = { Cloth = true, Leather = true, Mail = true, Shields = true, Totems = true },
  ROGUE = { Cloth = true, Leather = true },
  DRUID = { Cloth = true, Leather = true, Idols = true },
  MAGE = { Cloth = true },
  PRIEST = { Cloth = true },
  WARLOCK = { Cloth = true },
}

-- Weapons by the game's subclass ID (item class 2).
local WEAPON_IDS = {
  WARRIOR = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  PALADIN = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true },
  HUNTER = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [18] = true },
  SHAMAN = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true },
  ROGUE = { [0] = true, [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  DRUID = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true },
  MAGE = { [7] = true, [10] = true, [15] = true, [19] = true },
  PRIEST = { [4] = true, [10] = true, [15] = true, [19] = true },
  WARLOCK = { [7] = true, [10] = true, [15] = true, [19] = true },
}

-- Armor subclass IDs (item class 4) -> name above.
local ARMOR_SUB = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shields", [7] = "Librams", [8] = "Idols", [9] = "Totems" }

-- Classes with no mana: caster stats are useless for them.
local NO_MANA = { WARRIOR = true, ROGUE = true }
local CASTER_STATS = {
  ITEM_MOD_INTELLECT_SHORT = true, ITEM_MOD_MANA_SHORT = true, ITEM_MOD_MANA_REGENERATION_SHORT = true,
  ITEM_MOD_POWER_REGEN0_SHORT = true, ITEM_MOD_SPELL_POWER_SHORT = true, ITEM_MOD_SPELL_HEALING_DONE_SHORT = true,
  ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = true,
}

-- true when the item has mana or spell stats (stats API, else the tooltip text).
local function HasCasterStats(itemID)
  local _, link = ns.Compat.GetItemInfo(itemID)
  local getStats = (C_Item and C_Item.GetItemStats) or rawget(_G, "GetItemStats")
  if link and getStats then
    local ok, stats = pcall(getStats, link)
    if ok and type(stats) == "table" then
      for key in pairs(stats) do
        if CASTER_STATS[key] then
          return true
        end
      end
    end
  end
  local tip = rawget(_G, "C_TooltipInfo")
  if tip and tip.GetItemByID then
    local ok, data = pcall(tip.GetItemByID, itemID)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      for _, line in ipairs(data.lines) do
        local text = type(line.leftText) == "string" and line.leftText:lower() or ""
        if text:find("mana", 1, true) or text:find("spell", 1, true) or text:find("healing", 1, true)
          or text:find("intellect", 1, true) or text:find("intelecto", 1, true) or text:find("feiti", 1, true) then
          return true
        end
      end
    end
  end
  return false
end
Gear.HasCasterStats = HasCasterStats

-- true / false, or nil when the game has not sent the item yet.
function Gear.CanUse(itemID, class, faction)
  -- Our BiS data knows the class and side of many items.
  if ns.BiS and ns.BiS.CanUse(itemID, class or ns.Compat.PlayerClass(), faction) == false then
    return false
  end
  local known = Gear.BY_ID[itemID]
  if known and known.faction and faction and known.faction ~= faction then
    return false
  end
  class = class or ns.Compat.PlayerClass()
  if known and known.classes and class then
    local fits = false
    for _, c in ipairs(known.classes) do
      if c == class then
        fits = true
      end
    end
    if not fits then
      return false
    end
  end
  local name, _, _, _, _, _, _, _, equipLoc, _, _, classID, subclassID = ns.Compat.GetItemInfo(itemID)
  if not name then
    return nil
  end
  class = class or ns.Compat.PlayerClass()
  if classID == 4 and subclassID and subclassID ~= 0 and equipLoc ~= "INVTYPE_CLOAK" then
    local armor = ARMOR_SUB[subclassID]
    if armor and not (ARMOR[class] or {})[armor] then
      return false
    end
  elseif classID == 2 and subclassID then
    local ok = (WEAPON_IDS[class] or {})[subclassID]
    if ok == nil and subclassID ~= 14 and subclassID ~= 20 then
      return false
    end
  end
  -- Gear with mana or spell stats is no use to a Warrior or a Rogue (trinkets, rings, necks...).
  if NO_MANA[class] and (classID == 2 or classID == 4) and HasCasterStats(itemID) then
    return false
  end
  return true
end

-- Our slot for an item: the game's equip location, else the built-in list.
function Gear.SlotOf(itemID)
  local _, _, _, _, _, _, _, _, equipLoc = ns.Compat.GetItemInfo(itemID)
  if equipLoc and Gear.EQUIP_TO_SLOT[equipLoc] then
    return Gear.EQUIP_TO_SLOT[equipLoc]
  end
  local known = Gear.BY_ID[itemID]
  return (known and known.slot) or (ns.BiS and ns.BiS.SlotKey(itemID)) or "other"
end
