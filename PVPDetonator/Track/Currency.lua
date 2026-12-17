-- PvP Detonator: Honor and Marks of Honor. We read what you have, and every change:
--   more than before -> earned (fires "HonorGained" / "MarkGained", the match screen adds it);
--   less than before -> spent (fires "HonorSpent" / "MarkSpent", the purchases log uses it).
-- The first read of a character only sets the start: it is not counted as earned.
local _, ns = ...

local Currency = {}
ns.Currency = Currency

local Compat, Marks = ns.Compat, ns.Marks

---------------------------------------------------------------- honor
function Currency.Honor()
  local amount, cap, icon = Compat.GetHonor()
  return amount, cap or Currency.HONOR_CAP, icon
end

Currency.HONOR_CAP = 25000

-- The Honor icon: the game's currency icon, else the faction's PvP badge.
function Currency.HonorIcon()
  local _, _, icon = Compat.GetHonor()
  if icon then
    return icon
  end
  if Compat.Faction() == "Horde" then
    return "Interface\\TargetingFrame\\UI-PVP-Horde"
  end
  return "Interface\\TargetingFrame\\UI-PVP-Alliance"
end

local function ReadHonor()
  if not ns.DB.char then
    return
  end
  local amount = Compat.GetHonor()
  if not amount then
    return
  end
  local h = ns.DB.char.honor
  if h.last == nil then
    h.last = amount
    h.peak = amount
    return
  end
  local delta = amount - h.last
  h.last = amount
  if amount > (h.peak or 0) then
    h.peak = amount
  end
  if delta > 0 then
    h.earned = h.earned + delta
    ns.Events.Fire("HonorGained", delta)
  elseif delta < 0 then
    h.spent = h.spent + (-delta)
    ns.Events.Fire("HonorSpent", -delta)
  end
  ns.Events.Fire("CurrencyChanged")
end
Currency.ReadHonor = ReadHonor

---------------------------------------------------------------- marks
-- Learns mark item IDs from the bags: "<battleground> Mark of Honor" (and the ptBR "Marca de Honra").
local function LearnMarks()
  local db = ns.DB.db
  Compat.ForEachBagItem(function(itemID, _, link)
    local name = link and link:match("%[(.-)%]")
    if name and (name:find("Mark of Honor", 1, true) or name:find("Marca de Honra", 1, true)) then
      local key = Marks.KeyForName(name)
      if key then
        db.markIDs[key] = db.markIDs[key] or {}
        db.markIDs[key][itemID] = true
      end
    end
  end)
end

local function ReadMarks()
  if not ns.DB.char then
    return
  end
  LearnMarks()
  local changed = false
  for _, m in ipairs(Marks.LIST) do
    local count = Marks.Count(m.key)
    local stats = ns.DB.MarkStats(m.key)
    if stats.last == nil then
      stats.last = count
      stats.start = count -- marks you had before the addon: they were earned too
    elseif count ~= stats.last then
      local delta = count - stats.last
      stats.last = count
      changed = true
      if delta > 0 then
        stats.earned = stats.earned + delta
        ns.Events.Fire("MarkGained", m.key, delta)
      else
        stats.spent = stats.spent + (-delta)
        ns.Events.Fire("MarkSpent", m.key, -delta)
      end
    end
  end
  if changed then
    ns.Events.Fire("CurrencyChanged")
  end
end
Currency.ReadMarks = ReadMarks

-- Bag events come in bursts: read once, a moment after the last one.
local pending = false
local function ReadMarksSoon()
  if pending then
    return
  end
  pending = true
  ns.Events.After(0.5, function()
    pending = false
    ReadMarks()
  end, "marks")
end

-- Totals for the screens.
--   have      = marks in bags + bank now
--   earned    = marks we saw arrive (after the addon was installed)
--   spent     = marks we saw leave (vendors and quests)
--   quests / questMarks = mark quests we saw you turn in, and the marks they took
--   fromGames = marks your games gave: wins x 3 + losses x 1 (your match record, with the totals
--               you typed on the Matches screen). Left games give no marks.
--   total     = every mark you won: the bigger of fromGames and (start + earned)
--   given     = marks that left you (quests, vendors): total - have
function Currency.MarkSummary(key)
  local stats = ns.DB.MarkStats(key)
  local earned, spent = stats.earned or 0, stats.spent or 0
  local start = stats.start
  if start == nil and stats.last ~= nil then
    -- Saved before we kept "start": last = start + earned - spent.
    start = math.max(0, stats.last - earned + spent)
    stats.start = start
  end
  local have = Marks.Count(key)
  local fromGames, wins, losses = 0, 0, 0
  if ns.Matches and ns.DB.char then
    local s = ns.Matches.Summary(key)
    wins, losses = s.wins, s.losses
    fromGames = wins * Marks.WIN + losses * Marks.LOSS
  end
  local total = math.max(fromGames, (start or 0) + earned)
  return {
    have = have,
    earned = earned,
    spent = spent,
    start = start or 0,
    quests = stats.quests or 0,
    questMarks = stats.questMarks or 0,
    wins = wins,
    losses = losses,
    fromGames = fromGames,
    total = total,
    given = math.max(0, total - have),
    cap = Marks.CAP,
  }
end

function Currency.HonorSummary()
  local h = ns.DB.char.honor
  local have, cap = Currency.Honor()
  return {
    have = have or h.last or 0,
    cap = cap,
    earned = h.earned or 0,
    spent = h.spent or 0,
    peak = h.peak or 0,
    known = have ~= nil,
  }
end

ns.Events.On("Ready", function()
  ReadHonor()
  ReadMarks()
end)
-- Honor events come in bursts in a battleground (every kill): read once, a moment after.
local honorPending = false
local function ReadHonorSoon()
  if honorPending then
    return
  end
  honorPending = true
  ns.Events.After(0.5, function()
    honorPending = false
    ReadHonor()
  end, "honor")
end
for _, event in ipairs({ "CURRENCY_DISPLAY_UPDATE", "HONOR_CURRENCY_UPDATE", "PLAYER_PVP_KILLS_CHANGED",
  "CHAT_MSG_COMBAT_HONOR_GAIN" }) do
  ns.Events.OnGame(event, ReadHonorSoon)
end
ns.Events.OnGame("BAG_UPDATE_DELAYED", ReadMarksSoon)
ns.Events.OnGame("BAG_UPDATE", ReadMarksSoon)
ns.Events.OnGame("BANKFRAME_CLOSED", ReadMarksSoon)
