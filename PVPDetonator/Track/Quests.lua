-- PvP Detonator: the repeatable Mark of Honor quests ("Conquering Arathi Basin", "Invaders of
-- Alterac Valley", "Battle of Warsong Gulch"...). Each one takes 3 marks of one battleground.
--
-- New turn-ins: when the quest's reward window opens (QUEST_COMPLETE) we read which marks it asks
-- for. When you turn it in (QUEST_TURNED_IN, or the "Complete" click), we count it.
--   stats.quests     = turn-ins we saw, stats.questMarks = the marks they took.
--   char.markQuests  = { [title] = { count, marks = { [bgKey] = n } } }.
-- Those marks were already counted as "earned" when they came into your bags, so the total does
-- not add them again.
--
-- Old turn-ins: the game does not count a repeatable quest. We do not need it: the marks you won come
-- from your match record (wins x 3 + losses x 1), and what left you is "won - have"
-- (Currency.MarkSummary).
local _, ns = ...

local Quests = {}
ns.Quests = Quests

local Compat, Marks = ns.Compat, ns.Marks

-- Titles we know, for when the game does not show the required items. Lower case.
Quests.TITLES = {
  ["conquering arathi basin"] = "ab",
  ["arathi basin mark of honor"] = "ab",
  ["invaders of alterac valley"] = "av",
  ["remember alterac valley!"] = "av",
  ["alterac valley mark of honor"] = "av",
  ["battle of warsong gulch"] = "wsg",
  ["battle for warsong gulch"] = "wsg",
  ["fight for warsong gulch"] = "wsg",
  ["warsong gulch mark of honor"] = "wsg",
}

local function Api(name, ...)
  local fn = rawget(_G, name)
  if type(fn) ~= "function" then
    return nil
  end
  return Compat.Call(fn, ...)
end

-- The marks the open quest asks for: { [bgKey] = n }, or nil.
local function RequiredMarks()
  local found
  local n = tonumber(Api("GetNumQuestItems")) or 0
  for i = 1, n do
    local name, _, count = Api("GetQuestItemInfo", "required", i)
    local link = Api("GetQuestItemLink", "required", i)
    local key
    local id = Compat.ItemIDFromLink(link)
    if id then
      key = Marks.KeyForItem(id)
    end
    if not key and type(name) == "string"
      and (name:find("Mark of Honor", 1, true) or name:find("Marca de Honra", 1, true)) then
      key = Marks.KeyForName(name)
    end
    if key then
      found = found or {}
      found[key] = (found[key] or 0) + (tonumber(count) or Marks.QUEST_COST)
    end
  end
  return found
end

local pending -- { title, marks, at }

local function Commit()
  local p = pending
  pending = nil
  if not p or not ns.DB.char then
    return
  end
  local char = ns.DB.char
  char.markQuests = char.markQuests or {}
  local entry = char.markQuests[p.title] or { count = 0, marks = {} }
  char.markQuests[p.title] = entry
  entry.count = entry.count + 1
  entry.last = time and time() or 0
  for key, n in pairs(p.marks) do
    entry.marks[key] = (entry.marks[key] or 0) + n
    local stats = ns.DB.MarkStats(key)
    stats.quests = (stats.quests or 0) + 1
    stats.questMarks = (stats.questMarks or 0) + n
  end
  ns.Debug("mark quest turned in: " .. p.title)
  ns.Events.Fire("CurrencyChanged")
end
Quests.Commit = Commit

local function OnQuestComplete()
  local title = Api("GetTitleText")
  if type(title) ~= "string" or title == "" then
    pending = nil
    return
  end
  local marks = RequiredMarks()
  if not marks then
    local key = Quests.TITLES[title:lower()]
    if key then
      marks = { [key] = Marks.QUEST_COST }
    end
  end
  if marks then
    pending = { title = title, marks = marks }
  else
    pending = nil
  end
end

ns.Events.OnGame("QUEST_COMPLETE", OnQuestComplete)
ns.Events.OnGame("QUEST_TURNED_IN", function()
  if pending then
    Commit()
  end
end)

-- Some clients have no QUEST_TURNED_IN: the "Complete" click also counts, a moment later.
if type(rawget(_G, "GetQuestReward")) == "function" and hooksecurefunc then
  hooksecurefunc("GetQuestReward", function()
    local p = pending
    if not p then
      return
    end
    ns.Events.After(2, function()
      if pending == p then
        Commit()
      end
    end)
  end)
end

-- Every quest title we saw, most turned in first.
function Quests.List()
  local out = {}
  for title, e in pairs(ns.DB.char.markQuests or {}) do
    out[#out + 1] = { title = title, count = e.count, marks = e.marks }
  end
  table.sort(out, function(a, b) return a.count > b.count end)
  return out
end
