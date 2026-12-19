-- PvP Detonator: every battleground match. A match starts when the game says a battleground is
-- "active" and ends when you leave it. Win or loss comes from GetBattlefieldWinner when the game ends.
-- Honor and marks: what Track/Currency.lua sees coming in while you are inside, and up to
-- AFTER_SECONDS after you leave (the bonus honor and the marks often come a moment later).
--
-- <match> = { at, bg (key or name), result ("win"/"loss"/"left"), duration, honor, marks = { [bgKey] = n },
--             kb, hk, deaths, faction, rp (Rank Points gained; nil = not known) }
local _, ns = ...

local Matches = {}
ns.Matches = Matches

local Compat, Marks, DB = ns.Compat, ns.Marks, ns.DB

local AFTER_SECONDS = 90

local current     -- the match you are in
local lastClosed  -- the match you just left (still takes honor and marks for AFTER_SECONDS)

local function Target()
  if current then
    return current
  end
  if lastClosed and lastClosed.closedAt and time() - lastClosed.closedAt <= AFTER_SECONDS then
    return lastClosed
  end
  return nil
end

local function StatsAdd(match, field, amount)
  local key = match.bg
  if not key then
    return
  end
  local s = DB.BGStats(key)
  s[field] = (s[field] or 0) + amount
end

local function Start(mapName)
  local key = Marks.KeyForName(mapName) or Marks.KeyForName(GetRealZoneText and GetRealZoneText()) or mapName
  current = {
    at = time(),
    bg = key or "?",
    result = nil,
    honor = 0,
    marks = {},
    faction = Compat.Faction(),
    rp = Compat.RankPoints() and 0 or nil,
  }
  -- The team is known a moment after you enter: read it then (mercenary mode changes it).
  ns.Events.After(5, function()
    if current and not current.team then
      current.team = Compat.MyTeam()
    end
  end)
  ns.Events.Fire("MatchStarted", current)
end

-- Your line of the score. The game hides it until the match is over, so we look again at every
-- scoreboard update after the end.
local function ReadScore()
  local score = current and Compat.MyScore()
  if score then
    current.kb, current.hk, current.deaths = score.kb, score.hk, score.deaths
    current.scoreHonor = score.honor
    ns.Events.Fire("MatchUpdated", current)
  end
end

-- The game ended (scoreboard with a winner): win or loss, and your line of the score.
local function ReadEnd()
  if not current then
    return
  end
  if current.result then
    ReadScore()
    return
  end
  local winner = Compat.Winner()
  if winner == nil then
    return
  end
  if winner ~= 0 and winner ~= 1 then
    return -- 255 or other: no winner yet (or a draw)
  end
  local mine = current.team or Compat.MyTeam()
  current.result = (winner == mine) and "win" or "loss"
  current.duration = current.duration or Compat.RunTime()
  ReadScore()
  -- The final numbers can come a moment later: ask for them.
  for _, wait in ipairs({ 1, 3, 8 }) do
    ns.Events.After(wait, function()
      if current and current.result then
        Compat.RequestScore()
        ReadScore()
      end
    end, "match score")
  end
  ns.Events.Fire("MatchEnded", current)
end

local function Close()
  if not current then
    return
  end
  local match = current
  -- One more look (the event order is not always the same).
  if not match.result then
    ReadEnd()
  end
  if not match.kb then
    ReadScore()
  end
  current = nil
  match.result = match.result or "left"
  match.duration = match.duration or (time() - match.at)
  match.closedAt = time()

  local char = DB.char
  table.insert(char.matches, 1, match)
  while #char.matches > DB.MAX_MATCHES do
    table.remove(char.matches)
  end
  local stats = char.stats
  stats.matches = stats.matches + 1
  StatsAdd(match, "matches", 1)
  if match.result == "win" then
    stats.wins = stats.wins + 1
    StatsAdd(match, "wins", 1)
  elseif match.result == "loss" then
    stats.losses = stats.losses + 1
    StatsAdd(match, "losses", 1)
  else
    stats.left = stats.left + 1
    StatsAdd(match, "left", 1)
  end
  stats.honor = stats.honor + (match.honor or 0)
  StatsAdd(match, "honor", match.honor or 0)
  for _, n in pairs(match.marks) do
    StatsAdd(match, "marks", n)
  end
  lastClosed = match
  ns.Events.Fire("MatchSaved", match)
end

local function Check()
  if not DB.char then
    return
  end
  local mapName = Compat.ActiveBattleground()
  if mapName and not current then
    Start(mapName)
  elseif not mapName and current then
    Close()
  end
  if current then
    ReadEnd()
  end
end
Matches.Check = Check

-- Honor and marks that come in during a match (or just after) belong to it.
ns.Events.On("HonorGained", function(amount)
  local m = Target()
  if not m then
    return
  end
  m.honor = (m.honor or 0) + amount
  if m.closedAt then -- already saved: the totals need it too
    DB.char.stats.honor = DB.char.stats.honor + amount
    StatsAdd(m, "honor", amount)
  end
  ns.Events.Fire("MatchUpdated", m)
end)

ns.Events.On("MarkGained", function(key, n)
  local m = Target()
  if not m then
    return
  end
  m.marks[key] = (m.marks[key] or 0) + n
  if m.closedAt then
    StatsAdd(m, "marks", n)
  end
  ns.Events.Fire("MatchUpdated", m)
end)

ns.Events.On("RankPointsGained", function(amount)
  local m = Target()
  if m then
    m.rp = (m.rp or 0) + amount
    ns.Events.Fire("MatchUpdated", m)
  end
end)

-- How long a match took. Old versions saved 0 for many: then, from when you came in to when you left.
function Matches.Duration(match)
  if (match.duration or 0) > 0 then
    return match.duration
  end
  if match.closedAt and match.at and match.closedAt > match.at then
    return match.closedAt - match.at
  end
  return nil
end

function Matches.Current()
  return current
end

function Matches.List()
  return DB.char and DB.char.matches or {}
end

-- Matches the addon saw for one battleground: { wins, losses, left }.
local function Seen(bgKey)
  local s = DB.BGStats(bgKey)
  local wins, losses = s.wins or 0, s.losses or 0
  return wins, losses, s.left or math.max(0, (s.matches or 0) - wins - losses)
end

-- Your matches from before the addon (or a fix): stats.byBG[key].adjust = { wins, losses, left }.
-- You give your real totals; we keep the difference to what the addon saw.
function Matches.SetTotals(bgKey, wins, losses, left)
  if not Marks.BY_KEY[bgKey] or not DB.char then
    return false
  end
  local sw, sl, sleft = Seen(bgKey)
  DB.BGStats(bgKey).adjust = {
    wins = math.floor(tonumber(wins) or 0) - sw,
    losses = math.floor(tonumber(losses) or 0) - sl,
    left = math.floor(tonumber(left) or 0) - sleft,
  }
  ns.Events.Fire("MatchSaved")
  return true
end

local function Adjust(bgKey)
  local w, l, left = 0, 0, 0
  for key, s in pairs(DB.char.stats.byBG) do
    if (not bgKey or key == bgKey) and s.adjust then
      w, l, left = w + (s.adjust.wins or 0), l + (s.adjust.losses or 0), left + (s.adjust.left or 0)
    end
  end
  return w, l, left
end

-- Win rate, honor per match, marks: all games or one battleground. Wins, losses and left include
-- your adjust (the matches from before the addon).
function Matches.Summary(bgKey)
  local s = bgKey and DB.BGStats(bgKey) or DB.char.stats
  local aw, al, aleft = Adjust(bgKey)
  local seenPlayed = s.matches or 0
  local seenWins, seenLosses = s.wins or 0, s.losses or 0
  local seenLeft = s.left or math.max(0, seenPlayed - seenWins - seenLosses)
  local wins = math.max(0, seenWins + aw)
  local losses = math.max(0, seenLosses + al)
  local leftCount = math.max(0, seenLeft + aleft)
  local played = wins + losses + leftCount
  local marks = 0
  if bgKey then
    marks = s.marks or 0
  else
    for _, b in pairs(DB.char.stats.byBG) do
      marks = marks + (b.marks or 0)
    end
  end
  return {
    matches = played,
    wins = wins,
    losses = losses,
    left = leftCount,
    winRate = ns.Util.Percent(wins, wins + losses),
    honor = s.honor or 0,
    honorPerMatch = seenPlayed > 0 and math.floor((s.honor or 0) / seenPlayed + 0.5) or 0,
    seen = seenPlayed,
    marks = marks,
  }
end

-- The last N results, newest first ("win"/"loss"/"left").
function Matches.Streak(count)
  local out = {}
  for i = 1, math.min(count, #Matches.List()) do
    out[i] = Matches.List()[i].result
  end
  return out
end

for _, event in ipairs({ "UPDATE_BATTLEFIELD_STATUS", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
  ns.Events.OnGame(event, function()
    ns.Events.After(1, Check, "matches")
  end)
end
ns.Events.OnGame("UPDATE_BATTLEFIELD_SCORE", ReadEnd)
ns.Events.OnGame("PVP_MATCH_COMPLETE", function(_, duration)
  duration = tonumber(duration) or 0
  if current and duration > 0 then
    current.duration = math.floor(duration)
  end
  ReadEnd()
end)
ns.Events.On("Ready", Check)
