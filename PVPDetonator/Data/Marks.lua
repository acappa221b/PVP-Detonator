-- PvP Detonator: the four battlegrounds of WoW: Forever and their Marks of Honor.
--
-- A win gives 3 marks, a loss gives 1 (all guides). Marks stack to 30 (newer guides; Classic had 20).
-- The item IDs below are the 1.12 ones; WoW: Forever may use new IDs, so the addon also learns them
-- from your bags (any item named "<battleground> Mark of Honor"), see Track/Currency.lua.
local _, ns = ...

local Marks = {}
ns.Marks = Marks

Marks.CAP = 30
Marks.WIN = 3
Marks.LOSS = 1
Marks.QUEST_COST = 3 -- the repeatable mark quests take 3 marks of one battleground

Marks.LIST = {
  {
    key = "wsg",
    ids = { 20558 },
    icon = "Interface\\Icons\\INV_Misc_Rune_07",
    color = { 0.38, 0.78, 0.35 },
    names = { "Warsong Gulch", "Ravina Brado Guerreiro", "Garganta Grito de Guerra" },
    label = "BG_WSG",
    size = "10v10",
  },
  {
    key = "ab",
    ids = { 20559 },
    icon = "Interface\\Icons\\INV_Jewelry_Amulet_07",
    color = { 0.95, 0.75, 0.25 },
    names = { "Arathi Basin", "Bacia Arathi" },
    label = "BG_AB",
    size = "15v15",
  },
  {
    key = "dsi",
    ids = { 274895 }, -- Darkspear Islands Mark of Honor (WoW: Forever)
    icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    color = { 0.85, 0.35, 0.85 },
    names = { "Darkspear Islands", "Ilhas Lançanegra", "Ilhas Lanca Negra" },
    label = "BG_DSI",
    size = "15v15",
  },
  {
    key = "av",
    ids = { 20560 },
    icon = "Interface\\Icons\\INV_Jewelry_Necklace_21",
    color = { 0.45, 0.70, 1.0 },
    names = { "Alterac Valley", "Vale Alterac" },
    label = "BG_AV",
    size = "40v40",
  },
}

Marks.BY_KEY = {}
for _, m in ipairs(Marks.LIST) do
  Marks.BY_KEY[m.key] = m
end

-- A battleground or zone name -> its key ("wsg"...), or nil.
function Marks.KeyForName(name)
  if type(name) ~= "string" then
    return nil
  end
  local lower = name:lower()
  for _, m in ipairs(Marks.LIST) do
    for _, n in ipairs(m.names) do
      if lower:find(n:lower(), 1, true) then
        return m.key
      end
    end
  end
  return nil
end

-- Every item ID we know for a mark: the built-in ones and the ones learned in the game.
function Marks.IDs(key)
  local out = {}
  local m = Marks.BY_KEY[key]
  if m then
    for _, id in ipairs(m.ids) do
      out[id] = true
    end
  end
  local learned = ns.DB.db and ns.DB.db.markIDs[key]
  if learned then
    for id in pairs(learned) do
      out[id] = true
    end
  end
  return out
end

-- itemID -> mark key, or nil.
function Marks.KeyForItem(itemID)
  for _, m in ipairs(Marks.LIST) do
    if Marks.IDs(m.key)[itemID] then
      return m.key
    end
  end
  return nil
end

-- How many marks of this battleground the character has (bags + bank).
function Marks.Count(key)
  local total = 0
  for id in pairs(Marks.IDs(key)) do
    total = total + ns.Compat.GetItemCount(id, true)
  end
  return total
end

-- The mark's icon: the real item's when the game knows it.
function Marks.Icon(key)
  for id in pairs(Marks.IDs(key)) do
    local icon = ns.Compat.GetItemIcon(id)
    if icon then
      return icon
    end
  end
  local m = Marks.BY_KEY[key]
  return m and m.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Marks.Name(key)
  local m = Marks.BY_KEY[key]
  return m and ns.L[m.label] or tostring(key)
end
