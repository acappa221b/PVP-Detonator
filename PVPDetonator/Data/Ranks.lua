-- PvP Detonator: the 14 ranks of WoW: Forever.
--
-- Source: fan guides of December 2026 (gamingcy.com 16/12, wowforever.be ~14/12, rankedboost.com 07/12).
-- They agree on the Rank Points (RP) per rank. Blizzard can change these numbers: the screen says so.
-- Rank Points are never spent: they only move you up. Your rank unlocks what Honor can buy.
--   rpCost  = RP from the rank before to this one
--   rpTotal = RP from zero to this rank
--   unlocks = what this rank lets you buy (key of the locale text, and item IDs when known)
local _, ns = ...

local Ranks = {}
ns.Ranks = Ranks

Ranks.MAX = 14
Ranks.LIST = {
  [1]  = { alliance = "Private",              horde = "Scout",              rpCost = 750,  rpTotal = 750,   unlock = "UNLOCK_R1" },
  [2]  = { alliance = "Corporal",             horde = "Grunt",              rpCost = 900,  rpTotal = 1650,  unlock = "UNLOCK_R2" },
  [3]  = { alliance = "Sergeant",             horde = "Sergeant",           rpCost = 1050, rpTotal = 2700,  unlock = "UNLOCK_R3" },
  [4]  = { alliance = "Master Sergeant",      horde = "Senior Sergeant",    rpCost = 1200, rpTotal = 3900,  unlock = "UNLOCK_R4" },
  [5]  = { alliance = "Sergeant Major",       horde = "First Sergeant",     rpCost = 1350, rpTotal = 5250,  unlock = "UNLOCK_R5" },
  [6]  = { alliance = "Knight",               horde = "Stone Guard",        rpCost = 1500, rpTotal = 6750,  unlock = "UNLOCK_R6" },
  [7]  = { alliance = "Knight-Lieutenant",    horde = "Blood Guard",        rpCost = 1650, rpTotal = 8400,  unlock = "UNLOCK_R7" },
  [8]  = { alliance = "Knight-Captain",       horde = "Legionnaire",        rpCost = 1800, rpTotal = 10200, unlock = "UNLOCK_R8" },
  [9]  = { alliance = "Knight-Champion",      horde = "Centurion",          rpCost = 1950, rpTotal = 12150, unlock = "UNLOCK_R9" },
  [10] = { alliance = "Lieutenant Commander", horde = "Champion",           rpCost = 2100, rpTotal = 14250, unlock = "UNLOCK_R10" },
  [11] = { alliance = "Commander",            horde = "Lieutenant General", rpCost = 2350, rpTotal = 16600, unlock = "UNLOCK_R11" },
  [12] = { alliance = "Marshal",              horde = "General",            rpCost = 2500, rpTotal = 19100, unlock = "UNLOCK_R12" },
  [13] = { alliance = "Field Marshal",        horde = "Warlord",            rpCost = 2650, rpTotal = 21750, unlock = "UNLOCK_R13" },
  [14] = { alliance = "Grand Marshal",        horde = "High Warlord",       rpCost = 3000, rpTotal = 24750, unlock = "UNLOCK_R14" },
}

-- RP for one battleground. The guides do not agree (100/25 newest, 150/35 older). Alterac Valley:
-- no RP in the older guide. Only used for "about N more wins".
Ranks.RP_WIN = 100
Ranks.RP_LOSS = 25

-- The rank badge of the game (Interface\PvPRankBadges\PvPRank01..14).
function Ranks.Icon(rank)
  if not rank or rank < 1 then
    return "Interface\\Icons\\INV_BannerPVP_02"
  end
  return string.format("Interface\\PvPRankBadges\\PvPRank%02d", rank)
end

function Ranks.Title(rank, faction)
  local r = Ranks.LIST[rank]
  if not r then
    return ns.L["RANK_NONE"]
  end
  return faction == "Horde" and r.horde or r.alliance
end

function Ranks.TotalFor(rank)
  local r = Ranks.LIST[rank]
  return r and r.rpTotal or 0
end

-- Rank + progress inside it (0..1) -> RP from zero.
function Ranks.EstimateRP(rank, progress)
  rank = rank or 0
  progress = ns.Util.Clamp(tonumber(progress) or 0, 0, 1)
  local base = Ranks.TotalFor(rank)
  local nextRank = Ranks.LIST[rank + 1]
  if not nextRank then
    return base
  end
  return math.floor(base + progress * nextRank.rpCost + 0.5)
end
