-- PvP Detonator: safe wrappers for the game's API. WoW: Forever is a new client with the 1.12 world:
-- some calls are old (1.12), some are new (C_ tables). Every call here is checked before use, so a
-- missing function never breaks the addon. What depends on the client lives HERE, not in the screens.
local _, ns = ...

local Compat = {}
ns.Compat = Compat

local function Call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b, c, d, e, f, g, h, i, j, k = pcall(fn, ...)
  if ok then
    return a, b, c, d, e, f, g, h, i, j, k
  end
  return nil
end
Compat.Call = Call

function Compat.GetVersion()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  return Call(get, "PVPDetonator", "Version") or "dev"
end

function Compat.IsAddOnLoaded(name)
  local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or rawget(_G, "IsAddOnLoaded")
  local loaded = Call(fn, name)
  return loaded == true or loaded == 1
end

---------------------------------------------------------------- items
function Compat.GetItemInfo(item)
  local fn = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
  return Call(fn, item)
end

function Compat.GetItemIcon(itemID)
  local fn = (C_Item and C_Item.GetItemIconByID) or rawget(_G, "GetItemIcon")
  local icon = Call(fn, itemID)
  if icon then
    return icon
  end
  local _, _, _, _, _, _, _, _, _, texture = Compat.GetItemInfo(itemID)
  return texture
end

-- How many the character has. includeBank: the bank too (the game remembers it once seen).
function Compat.GetItemCount(itemID, includeBank)
  local fn = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
  return tonumber(Call(fn, itemID, includeBank)) or 0
end

-- Asks the server for an item the client does not know yet (GET_ITEM_INFO_RECEIVED comes later).
function Compat.RequestItem(itemID)
  if C_Item and C_Item.RequestLoadItemDataByID then
    Call(C_Item.RequestLoadItemDataByID, itemID)
  else
    Compat.GetItemInfo(itemID)
  end
end

function Compat.ItemIDFromLink(link)
  if type(link) ~= "string" then
    return nil
  end
  return tonumber(link:match("item:(%d+)"))
end

-- Bags: 0 to 4 (backpack + 4 bags).
local function NumSlots(bag)
  local fn = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
  return tonumber(Call(fn, bag)) or 0
end

local function SlotLink(bag, slot)
  local fn = (C_Container and C_Container.GetContainerItemLink) or rawget(_G, "GetContainerItemLink")
  return Call(fn, bag, slot)
end

local function SlotCount(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = Call(C_Container.GetContainerItemInfo, bag, slot)
    return info and info.stackCount or 0
  end
  local _, count = Call(rawget(_G, "GetContainerItemInfo"), bag, slot)
  return tonumber(count) or 0
end

-- Calls fn(itemID, count, link) for every stack in the bags.
function Compat.ForEachBagItem(fn)
  for bag = 0, 4 do
    for slot = 1, NumSlots(bag) do
      local link = SlotLink(bag, slot)
      local id = Compat.ItemIDFromLink(link)
      if id then
        fn(id, SlotCount(bag, slot), link)
      end
    end
  end
end

-- Calls fn(itemID, slotID, link) for every equipped item (slots 1 to 19).
function Compat.ForEachEquipped(fn)
  for slot = 1, 19 do
    local link = Call(rawget(_G, "GetInventoryItemLink"), "player", slot)
    local id = Compat.ItemIDFromLink(link)
    if id then
      fn(id, slot, link)
    end
  end
end

---------------------------------------------------------------- honor (a currency in WoW: Forever)
-- Forever pays gear with Honor (a currency, capped at 25,000). We do not know its currency ID for
-- sure, so we try, in order: a known ID list, the currency list by name, then the old TBC call.
local HONOR_NAMES = { honor = true, ["honor points"] = true, ["honra"] = true, ["pontos de honra"] = true }
Compat.HONOR_IDS = { 1901, 1792, 392 } -- tried first; the first that answers with "Honor" is kept

local honorID -- found once, kept for the session

local function CurrencyInfo(id)
  if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then
    return nil
  end
  return Call(C_CurrencyInfo.GetCurrencyInfo, id)
end

-- A search that found nothing is not done again for a minute (the currency list is long, and Honor
-- changes many times a minute in a battleground).
local lastSearch
local function FindHonorID()
  if honorID then
    return honorID
  end
  if Compat.honorListIndex then
    return nil -- found in the list without an ID: GetHonor reads it by its place
  end
  local now = time()
  if lastSearch and now - lastSearch < 60 then
    return nil
  end
  lastSearch = now
  for _, id in ipairs(Compat.HONOR_IDS) do
    local info = CurrencyInfo(id)
    if info and type(info.name) == "string" and HONOR_NAMES[info.name:lower()] then
      honorID = id
      return id
    end
  end
  -- The currency list (the character's Currency tab).
  if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo then
    local size = tonumber(Call(C_CurrencyInfo.GetCurrencyListSize)) or 0
    for i = 1, size do
      local info = Call(C_CurrencyInfo.GetCurrencyListInfo, i)
      if info and not info.isHeader and type(info.name) == "string" and HONOR_NAMES[info.name:lower()] then
        local link = C_CurrencyInfo.GetCurrencyListLink and Call(C_CurrencyInfo.GetCurrencyListLink, i)
        local id = link and tonumber(link:match("currency:(%d+)"))
        if id then
          honorID = id
          return id
        end
        Compat.honorListIndex = i
      end
    end
  end
  return nil
end

-- The Honor you have now, its cap and icon. nil when the client tells us nothing.
function Compat.GetHonor()
  local id = FindHonorID()
  if id then
    local info = CurrencyInfo(id)
    if info then
      return tonumber(info.quantity) or 0, tonumber(info.maxQuantity), info.iconFileID
    end
  end
  if Compat.honorListIndex and C_CurrencyInfo then
    local info = Call(C_CurrencyInfo.GetCurrencyListInfo, Compat.honorListIndex)
    if info then
      return tonumber(info.quantity) or 0, tonumber(info.maxQuantity), info.iconFileID
    end
  end
  local old = Call(rawget(_G, "GetHonorCurrency"))
  if old then
    return tonumber(old) or 0, nil, nil
  end
  return nil
end

function Compat.HonorCurrencyID()
  return FindHonorID()
end

---------------------------------------------------------------- PvP rank (1.12 API)
-- UnitPVPRank: 0 = no rank, 5 = rank 1 ... 18 = rank 14 (the old numbers).
function Compat.GetRank()
  local raw = tonumber(Call(rawget(_G, "UnitPVPRank"), "player")) or 0
  local rank = raw >= 5 and (raw - 4) or 0
  local name = Call(rawget(_G, "GetPVPRankInfo"), raw, "player")
  local progress = tonumber(Call(rawget(_G, "GetPVPRankProgress"))) -- 0..1 inside this rank
  return rank, name, progress
end

-- Honorable kills of the session / lifetime (old API; nil when missing).
function Compat.GetKills()
  local todayHK = Call(rawget(_G, "GetPVPSessionStats"))
  local lifetimeHK = Call(rawget(_G, "GetPVPLifetimeStats"))
  return tonumber(todayHK), tonumber(lifetimeHK)
end

---------------------------------------------------------------- battlegrounds
-- The battleground you are in now: its name, or nil.
function Compat.ActiveBattleground()
  local max = tonumber(Call(rawget(_G, "GetMaxBattlefieldID"))) or 3
  for i = 1, max do
    local status, mapName = Call(rawget(_G, "GetBattlefieldStatus"), i)
    if status == "active" then
      return mapName, i
    end
  end
  return nil
end

-- 0 Horde, 1 Alliance, nil while the game runs.
function Compat.Winner()
  return tonumber(Call(rawget(_G, "GetBattlefieldWinner")))
end

-- Your team in this battleground: 0 = Horde, 1 = Alliance (the same numbers as Winner).
-- GetBattlefieldArenaFaction knows mercenary mode (you fight for the other side); else your faction.
function Compat.MyTeam()
  local team = tonumber(Call(rawget(_G, "GetBattlefieldArenaFaction")))
  if team == 0 or team == 1 then
    return team
  end
  return Compat.Faction() == "Horde" and 0 or 1
end

function Compat.RunTime()
  local ms = tonumber(Call(rawget(_G, "GetBattlefieldInstanceRunTime")))
  return ms and math.floor(ms / 1000) or nil
end

-- The player's own line of the scoreboard: kills, deaths, honorable kills, honor gained.
function Compat.MyScore()
  local me = UnitName and UnitName("player")
  local n = tonumber(Call(rawget(_G, "GetNumBattlefieldScores"))) or 0
  for i = 1, n do
    local name, killingBlows, honorableKills, deaths, honorGained = Call(rawget(_G, "GetBattlefieldScore"), i)
    if name and me and (name == me or name:match("^([^%-]+)") == me) then
      return { kb = killingBlows, hk = honorableKills, deaths = deaths, honor = honorGained }
    end
  end
  return nil
end

function Compat.Faction()
  local faction = Call(rawget(_G, "UnitFactionGroup"), "player")
  return faction == "Horde" and "Horde" or "Alliance"
end

function Compat.PlayerClass()
  local _, class = Call(rawget(_G, "UnitClass"), "player")
  return class or "WARRIOR"
end

function Compat.PlayerLevel()
  return tonumber(Call(rawget(_G, "UnitLevel"), "player")) or 60
end

---------------------------------------------------------------- merchant
-- The costs of a merchant line: { honor = n, items = { [itemID] = n }, money = copper }.
function Compat.MerchantCost(index)
  local cost = { honor = 0, items = {}, money = 0 }
  local _, _, price = Call(rawget(_G, "GetMerchantItemInfo"), index)
  cost.money = tonumber(price) or 0
  -- New clients: itemCount. Old TBC style: honorPoints, arenaPoints, itemCount.
  local first, _, third = Call(rawget(_G, "GetMerchantItemCostInfo"), index)
  local n
  if third ~= nil then
    cost.honor = tonumber(first) or 0
    n = tonumber(third) or 0
  else
    n = tonumber(first) or 0
  end
  for i = 1, n do
    local texture, value, link, name = Call(rawget(_G, "GetMerchantItemCostItem"), index, i)
    value = tonumber(value) or 0
    local itemID = Compat.ItemIDFromLink(link)
    if itemID then
      cost.items[itemID] = (cost.items[itemID] or 0) + value
    elseif link and link:find("currency:") then
      local cid = tonumber(link:match("currency:(%d+)"))
      if cid and cid == FindHonorID() then
        cost.honor = cost.honor + value
      end
    elseif (type(name) == "string" and HONOR_NAMES[name:lower()])
        or (type(texture) == "string" and texture:find("PVP%-Currency")) then
      cost.honor = cost.honor + value
    end
  end
  return cost
end
