-- PvP Detonator: your rank and Rank Points (RP).
--
-- Best source: Compat.RankPoints (source = "api"), exact and always there. We read it at every
-- reputation change, and what it grows goes to the match you play ("RankPointsGained").
-- Without it: the old rank API (UnitPVPRank), which gives 0 in WoW: Forever, and the text of the
-- game's own PvP window when you open it:
--   "Rank 2 - Grunt", "Rank Points: 225 / 1050", "Total Rank Progress: 1875 / 16600",
--   "Cap increase this week: 4450".
-- What we read there is saved (char.rank, source = "window") and is the exact RP.
-- With no window read, the RP comes from the old API and the rank table: an estimate.
local _, ns = ...

local Rank = {}
ns.Rank = Rank

local Ranks = ns.Ranks

local function Num(text)
  if not text then
    return nil
  end
  return tonumber((text:gsub("[%.,%s]", "")))
end

-- No color codes, no textures, one space for any run of spaces or new lines.
local function Clean(raw)
  return (raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- gap: the pattern between a label and its numbers. "%s*" for one text; "%D-" (any words, no digits)
-- when the label and the numbers are two texts of the window, read joined.
local function ParseOne(t, out, gap)
  local rank = t:match("Rank (%d+)%s*%-%s*%a") or t:match("%(Rank (%d+)%)") or t:match("%(Rank (%d+)%)")
    or t:match("^Rank (%d+)$")
  if rank and not out.rank then
    out.rank = tonumber(rank)
  end
  local nums = gap .. "([%d%.,]+)%s*/%s*([%d%.,]+)"
  local a, b = t:match("Rank Points:" .. nums)
  if not a then
    a, b = t:match("Pontos de [Rr]ank:" .. nums)
  end
  if a and not out.rpIn then
    out.rpIn, out.rpInMax = Num(a), Num(b)
  end
  a, b = t:match("Total Rank Progress:" .. nums)
  if not a then
    a, b = t:match("Progresso [Tt]otal[^:]*:" .. nums)
  end
  if a and not out.rpTotal then
    out.rpTotal, out.rpCap = Num(a), Num(b)
  end
  a = t:match("Cap increase this week:" .. gap .. "([%d%.,]+)")
  if a and not out.capWeek then
    out.capWeek = Num(a)
  end
end

-- Reads the rank from a list of texts. Returns a table or nil.
function Rank.ParseTexts(texts)
  local out, clean = {}, {}
  for _, raw in ipairs(texts) do
    if type(raw) == "string" then
      local t = Clean(raw)
      clean[#clean + 1] = t
      ParseOne(t, out, "%s*")
    end
  end
  -- The window may write a label and its numbers in two texts ("Rank Points:" + "225 / 1050"):
  -- read all its texts joined, in order.
  if not (out.rpTotal or out.rpIn) then
    ParseOne(table.concat(clean, " "), out, "%D-")
  end
  -- "Rank 3" alone shows in many places (spell ranks): we need the RP lines too.
  if out.rpTotal or out.rpIn then
    return out
  end
  return nil
end

-- All texts shown inside a frame and its children.
-- A protected (forbidden) frame of the game: even reading it makes the game block the addon.
-- IsForbidden is the one call that is safe on any frame.
local function Forbidden(frame)
  if type(frame) ~= "table" or type(frame.IsForbidden) ~= "function" then
    return type(frame) ~= "table"
  end
  local ok, forbidden = pcall(frame.IsForbidden, frame)
  return not ok or forbidden == true
end
Rank.Forbidden = Forbidden

local function CollectTexts(frame, texts, depth)
  if not frame or depth > 12 or Forbidden(frame) or (frame.IsShown and not frame:IsShown()) then
    return
  end
  if frame.GetRegions then
    for _, region in ipairs({ frame:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsShown() then
        local text = region:GetText()
        if type(text) == "string" and text ~= "" then
          texts[#texts + 1] = text
        end
      end
    end
  end
  if frame.GetChildren then
    for _, child in ipairs({ frame:GetChildren() }) do
      CollectTexts(child, texts, depth + 1)
    end
  end
end

local function Save(found, source)
  if not found or not ns.DB.char then
    return false
  end
  local saved = ns.DB.char.rank
  local before = saved.rank
  if not found.rank and found.rpTotal then
    found.rank = 0
    for r = 1, Ranks.MAX do
      if found.rpTotal >= Ranks.TotalFor(r) then
        found.rank = r
      end
    end
  end
  if found.rank then
    saved.rank = found.rank
  end
  if found.rpTotal then
    saved.rpExact = found.rpTotal
    saved.rpCap = found.rpCap
  end
  if found.rpIn and found.rpInMax then
    saved.rpIn, saved.rpInMax = found.rpIn, found.rpInMax
  end
  saved.capWeek = found.capWeek or saved.capWeek
  saved.source = source or "window"
  saved.at = time()
  saved.highest = math.max(saved.highest or 0, saved.rank or 0)
  if before and saved.rank and saved.rank > before then
    ns.Util.Print(string.format(ns.L["RANK_UP_MSG"], saved.rank, Ranks.Title(saved.rank, ns.Compat.Faction())))
  end
  ns.Events.Fire("RankChanged")
  return true
end

function Rank.ScanFrame(frame)
  if ns.DB.char and ns.DB.char.rank.source == "api" then
    return true
  end
  local texts = {}
  CollectTexts(frame, texts, 0)
  local found = Rank.ParseTexts(texts)
  if not found then
    return false
  end
  -- Same as last time: nothing to save, no refresh.
  local saved = ns.DB.char and ns.DB.char.rank
  if saved and saved.source == "window" and saved.rpExact == found.rpTotal and saved.rpIn == found.rpIn
    and (not found.rank or saved.rank == found.rank) then
    return true
  end
  return Save(found)
end

-- Every shown frame (only when you ask: /pvpd scan).
function Rank.ScanAll()
  local enumerate = rawget(_G, "EnumerateFrames")
  if type(enumerate) ~= "function" then
    return false
  end
  -- Every visible frame, its own texts only (EnumerateFrames already gives the children).
  local texts = {}
  Rank.lastLines = {}
  local frame = enumerate()
  while frame do
    if not Forbidden(frame) and frame.IsVisible and frame:IsVisible() and frame.GetRegions then
      for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsShown() then
          local text = region:GetText()
          if type(text) == "string" and text ~= "" then
            texts[#texts + 1] = text
            local lower = text:lower()
            if #Rank.lastLines < 12 and (lower:find("rank", 1, true) or lower:find("honor", 1, true)
              or lower:find("points", 1, true) or lower:find("pontos", 1, true)) then
              Rank.lastLines[#Rank.lastLines + 1] = Clean(text):sub(1, 80)
            end
            if not Rank.learned and (text:find("Rank Points", 1, true) or text:find("Total Rank Progress", 1, true)) then
              Rank.Learn(frame)
            end
          end
        end
      end
    end
    frame = enumerate(frame)
  end
  return Save(Rank.ParseTexts(texts))
end

-- { rank, title, progress, rp, exact, nextRank, rpNext, rpLeft, winsLeft, rpMax, rpCap, capWeek, highest }
function Rank.Info()
  local rank, title, progress = ns.Compat.GetRank()
  local saved = ns.DB.char and ns.DB.char.rank or {}
  local rp, exact
  if saved.source == "api" or ((rank or 0) == 0 and saved.source == "window" and (saved.rank or 0) > 0) then
    -- The exact points (or, when the old API gave nothing, what the PvP window said).
    rank, title = saved.rank, nil
    if saved.rpIn and saved.rpInMax and saved.rpInMax > 0 then
      progress = saved.rpIn / saved.rpInMax
    end
    rp, exact = saved.rpExact, saved.rpExact ~= nil
  elseif rank == 0 and (saved.rank or 0) > 0 and not progress then
    rank, progress = saved.rank, saved.progress -- the client told us nothing: keep the last read
  end
  progress = progress or 0
  rp = rp or Ranks.EstimateRP(rank, progress)
  local nextRank = rank < Ranks.MAX and rank + 1 or nil
  local rpNext = nextRank and Ranks.TotalFor(nextRank) or rp
  local rpLeft = math.max(0, rpNext - rp)
  if exact and saved.rpIn and saved.rpInMax then
    rpLeft = math.max(0, saved.rpInMax - saved.rpIn)
    rpNext = rp + rpLeft
  end
  return {
    rank = rank,
    title = title or Ranks.Title(rank, ns.Compat.Faction()),
    progress = progress,
    rp = rp,
    exact = exact or false,
    nextRank = nextRank,
    rpNext = rpNext,
    rpLeft = rpLeft,
    winsLeft = math.ceil(rpLeft / Ranks.RP_WIN),
    rpMax = Ranks.TotalFor(Ranks.MAX),
    rpCap = saved.rpCap,
    capWeek = saved.capWeek,
    highest = math.max(saved.highest or 0, rank),
  }
end

-- The exact points from the game. Returns true when the client has them.
local lastTotal -- at the last read of this session (points won while away are not a match's)
local function ReadPoints()
  local found = ns.Compat.RankPoints()
  if not found then
    return false
  end
  local saved = ns.DB.char.rank
  if found.rpTotal == 0 and (saved.rpExact or 0) > 0 and not lastTotal then
    return saved.source == "api" -- just logged in: the game does not have the numbers yet
  end
  local gained = lastTotal and found.rpTotal - lastTotal or 0
  lastTotal = found.rpTotal
  if saved.source ~= "api" or saved.rpExact ~= found.rpTotal or saved.rank ~= found.rank
    or saved.rpCap ~= found.rpCap or saved.capWeek ~= (found.capWeek or saved.capWeek) then
    Save(found, "api")
  end
  if gained > 0 then
    ns.Events.Fire("RankPointsGained", gained)
  end
  return true
end

local function Read()
  if not ns.DB.char or ReadPoints() then
    return
  end
  local rank, _, progress = ns.Compat.GetRank()
  local saved = ns.DB.char.rank
  if (rank or 0) == 0 and (saved.source == "window" or saved.source == "api") then
    ns.Events.Fire("RankChanged") -- the old API is empty here: keep the exact points we have
    return
  end
  local before = saved.rank
  saved.rank = rank
  saved.progress = progress
  saved.rp = Ranks.EstimateRP(rank, progress)
  saved.at = time()
  saved.highest = math.max(saved.highest or 0, rank)
  if before and rank > before then
    ns.Util.Print(string.format(ns.L["RANK_UP_MSG"], rank, Ranks.Title(rank, ns.Compat.Faction())))
  end
  ns.Events.Fire("RankChanged")
end
Rank.Read = Read

-- The game's PvP window opens: read it a moment later (its texts fill in after it shows).
local CANDIDATE_NAME -- filled below: the names of the PvP windows we read
local function ScanSoon(frame)
  if type(frame) ~= "table" or Forbidden(frame) then
    return
  end
  -- Only the PvP windows (the game shows many other panels: we never read those).
  local okName, name = pcall(function() return frame.GetName and frame:GetName() end)
  if not (okName and type(name) == "string" and (CANDIDATE_NAME[name] or name == ns.DB.Config("rankFrame"))) then
    return
  end
  ns.Events.After(0.3, function() Rank.ScanFrame(frame) end)
  ns.Events.After(1.2, function() Rank.ScanFrame(frame) end)
end

local CANDIDATES = { "PVPFrame", "PVPUIFrame", "PVPParentFrame", "HonorFrame", "PVPHonorFrame", "PVPRankFrame",
  "CharacterFrame" }
CANDIDATE_NAME = {}
for _, name in ipairs(CANDIDATES) do
  CANDIDATE_NAME[name] = true
end

-- The watcher: every 2 seconds, look for a shown PvP window (only the windows we know by name) and
-- read it. Once found, we only check that frame. Never every frame of the game: too slow.
local known -- the PvP window we found
local lastScan = 0

-- /pvpd scan found the rank text in this frame: keep its window (the child of UIParent) for the
-- watcher, and its name for the next sessions.
function Rank.Learn(frame)
  local top = frame
  while top.GetParent and top:GetParent() and top:GetParent() ~= UIParent do
    top = top:GetParent()
  end
  known = top
  Rank.learned = true
  local name = top.GetName and top:GetName()
  if type(name) == "string" and ns.DB.db then
    ns.DB.db.config.rankFrame = name
  end
end

local function Watch()
  ns.Events.After(2, Watch, "rank watch")
  if not ns.DB.char or ns.DB.char.rank.source == "api" then
    return -- the exact points come from the game: no window to read
  end
  if not known then
    local name = ns.DB.Config("rankFrame")
    local frame = name and rawget(_G, name)
    -- An old learned name that is not a window (UIParent itself): forget it.
    if frame == UIParent then
      frame = nil
    end
    if type(frame) == "table" and not Forbidden(frame) and frame.IsShown then
      known = frame
    end
  end
  if known then
    if known:IsShown() and time() - lastScan >= 2 then
      lastScan = time()
      Rank.ScanFrame(known)
    end
    return
  end
  -- The PvP windows we know by name (in WoW Classic the Honor tab lives in the Character window).
  for _, name in ipairs(CANDIDATES) do
    local frame = rawget(_G, name)
    if type(frame) == "table" and not Forbidden(frame) and frame.IsVisible and frame:IsVisible() and Rank.ScanFrame(frame) then
      known = frame
      lastScan = time()
      return
    end
  end
end
Rank.Watch = Watch

local hooked = {}
local function HookWindows()
  if not hooked.ShowUIPanel and hooksecurefunc and type(rawget(_G, "ShowUIPanel")) == "function" then
    hooked.ShowUIPanel = true
    hooksecurefunc("ShowUIPanel", ScanSoon)
  end
  for _, name in ipairs(CANDIDATES) do
    local frame = rawget(_G, name)
    if not hooked[name] and type(frame) == "table" and not Forbidden(frame) and frame.HookScript then
      hooked[name] = true
      frame:HookScript("OnShow", ScanSoon)
    end
  end
end

ns.Events.On("Ready", function()
  Read()
  HookWindows()
  Watch()
end)
ns.Events.OnGame("PLAYER_PVP_RANK_CHANGED", Read)
-- Reputation changes come in bursts: read once, a moment after.
local readPending = false
local function ReadSoon()
  if readPending then
    return
  end
  readPending = true
  ns.Events.After(0.5, function()
    readPending = false
    Read()
  end, "rank points")
end
for _, event in ipairs({ "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PVP_MATCH_COMPLETE" }) do
  ns.Events.OnGame(event, ReadSoon)
end
ns.Events.OnGame("PLAYER_ENTERING_WORLD", function()
  ns.Events.After(2, Read)
end)
-- Load-on-demand PvP window: hook it when it loads.
ns.Events.OnGame("ADDON_LOADED", function(name)
  if type(name) == "string" and name:find("PVP", 1, true) then
    ns.Events.After(0, HookWindows)
  end
end)
