-- PvP Detonator: saved data. One file for the account (PVPDETONATOR_DB), one record per character.
--
-- PVPDETONATOR_DB = {
--   version = 1,
--   config = { showMinimap, minimapAngle, pos, usableOnly, bgTimers, timersLocked,
--              timerPanels = { [bgKey] = { x, y, width, row } } },
--   bgTimers = the running battleground timers, kept over a /reload,
--   markIDs = { [bgKey] = { [itemID] = true } },   -- mark item IDs learned from the bags
--   chars = { ["Name-Realm"] = <char> },
-- }
-- <char> = {
--   name, realm, class, faction, level,
--   matches = { <match>... } newest first (MAX_MATCHES kept),
--   stats = { matches, wins, losses, left, honor, byBG = { [bgKey] = { matches, wins, losses, honor, marks } } },
--   honor = { last, earned, spent, peak },          -- every Honor change we saw
--   marks = { [bgKey] = { last, earned, spent } },  -- every mark change we saw
--   purchases = { { at, itemID, count, honor, marks = { [bgKey] = n }, money }... },
--   rank = { rank, progress, rp, at, highest },
--   tracked = { [itemID] = { at, obtainedAt } },     -- the gear tracker's list
--   imported = { [itemID] = { from, note } },        -- items from loot addons or an import text
-- }
local _, ns = ...

local DB = {}
ns.DB = DB

DB.MAX_MATCHES = 500
DB.VERSION = 1

local CONFIG_DEFAULTS = {
  showMinimap = true,
  minimapAngle = 215,
  usableOnly = true,
  gearSlot = "all",
}

local function Ensure(t, key, default)
  if type(t[key]) ~= "table" then
    t[key] = default or {}
  end
  return t[key]
end

function DB.CharKey()
  local name = UnitName and UnitName("player") or "?"
  local realm = GetRealmName and GetRealmName() or "?"
  return name .. "-" .. realm, name, realm
end

function DB.Init()
  local db = type(PVPDETONATOR_DB) == "table" and PVPDETONATOR_DB or {}
  PVPDETONATOR_DB = db
  db.version = db.version or DB.VERSION
  local config = Ensure(db, "config")
  for k, v in pairs(CONFIG_DEFAULTS) do
    if config[k] == nil then
      config[k] = v
    end
  end
  -- Left over from the battleground windows (removed in v0.6.0).
  config.abWindow, config.abStyle, config.abPos, db.abRates = nil, nil, nil, nil
  Ensure(db, "markIDs")
  Ensure(db, "chars")

  local key, name, realm = DB.CharKey()
  local char = Ensure(db.chars, key)
  char.name, char.realm = name, realm
  char.class = ns.Compat.PlayerClass()
  char.faction = ns.Compat.Faction()
  char.level = ns.Compat.PlayerLevel()
  Ensure(char, "matches")
  local stats = Ensure(char, "stats")
  stats.matches = stats.matches or 0
  stats.wins = stats.wins or 0
  stats.losses = stats.losses or 0
  stats.left = stats.left or 0
  stats.honor = stats.honor or 0
  Ensure(stats, "byBG")
  local honor = Ensure(char, "honor")
  honor.earned = honor.earned or 0
  honor.spent = honor.spent or 0
  Ensure(char, "marks")
  Ensure(char, "purchases")
  Ensure(char, "rank")
  Ensure(char, "tracked")
  Ensure(char, "imported")
  DB.db, DB.char, DB.key = db, char, key
  return db
end

function DB.Config(key)
  return DB.db and DB.db.config[key]
end

function DB.SetConfig(key, value)
  if DB.db then
    DB.db.config[key] = value
  end
end

-- The numbers of one battleground for this character (made when missing).
function DB.BGStats(bgKey)
  local byBG = DB.char.stats.byBG
  local s = byBG[bgKey]
  if not s then
    s = { matches = 0, wins = 0, losses = 0, honor = 0, marks = 0 }
    byBG[bgKey] = s
  end
  return s
end

function DB.MarkStats(bgKey)
  local marks = DB.char.marks
  local m = marks[bgKey]
  if not m then
    m = { earned = 0, spent = 0 }
    marks[bgKey] = m
  end
  return m
end

-- Every character of the account (for the account totals).
function DB.Characters()
  return DB.db and DB.db.chars or {}
end
