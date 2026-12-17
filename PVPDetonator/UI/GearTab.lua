-- PvP Detonator: the gear tracker screen. Left: the catalog (only what your class and faction can
-- use, if you want). Right: your list, drawn like a bag: green with a check when you have it. Under
-- the bag: the picked item, where to get it and what it costs, and what you still miss.
-- Add any item: Shift+click it into the box (from bags, chat, AtlasLoot...) or paste an AtlasLoot
-- export ("i:12345,i:23456"). Hover any item: the game's tooltip, with the lines of your loot addons.
local _, ns = ...

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local Util = ns.Util
local Gear, GearTracker = ns.Gear, ns.GearTracker

local selected -- the item shown in the detail panel
local search = ""

local BAG_COLS, BAG_SLOT = 8, 40

---------------------------------------------------------------- catalog rows
local function CreateRow(list, index)
  local row = W.ListRow(list, index)
  row.Slot = W.ItemSlot(row, 28)
  row.Slot:SetPoint("LEFT", 4, 0)
  row.Slot:EnableMouse(false)
  row.Name = W.Text(row, 12, true)
  row.Name:SetPoint("TOPLEFT", row.Slot, "TOPRIGHT", 8, -1)
  row.Name:SetPoint("RIGHT", -70, 0)
  row.Name:SetWordWrap(false)
  row.Info = W.Text(row, 10, false, C.muted)
  row.Info:SetPoint("BOTTOMLEFT", row.Slot, "BOTTOMRIGHT", 8, 1)
  row.Info:SetPoint("RIGHT", -70, 0)
  row.Info:SetWordWrap(false)
  row.Track = W.Button(row, "+", 26, 22)
  row.Track:SetPoint("RIGHT", -6, 0)
  row.Track:SetScript("OnClick", function(self)
    GearTracker.Toggle(self:GetParent().itemID)
  end)
  W.Tooltip(row.Track, L["TRACK"], L["TRACK_TIP"])
  row.State = W.Text(row, 10, true, C.win, "RIGHT")
  row.State:SetPoint("RIGHT", row.Track, "LEFT", -6, 0)
  row:SetScript("OnClick", function(self)
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
      local _, link = ns.Compat.GetItemInfo(self.itemID)
      if link and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
      end
      return
    end
    selected = self.itemID
    ns.Shell.RefreshCurrent()
  end)
  row:SetScript("OnEnter", function(self)
    self.Hover:Show()
    W.ShowItemTooltip(self, self.itemID)
  end)
  return row
end

-- "Rank 8 · 1,500 Honor · 10 AB" for an item of the built-in list; the source for the others.
local function CostLine(id, entry)
  local data = Gear.BY_ID[id]
  if not data then
    local short = ns.BiS.ShortSource(id)
    if short then
      return short
    end
    local from = entry and entry.from
    if from == "manual" or from == "bis" then
      return L["FROM_MANUAL"]
    end
    return string.format(L["FROM_ADDON"], tostring(from or "?"))
  end
  local parts = {}
  if data.rank then
    parts[#parts + 1] = string.format(L["RANK_N"], data.rank)
  end
  if data.honor then
    parts[#parts + 1] = Util.Number(data.honor) .. " " .. Util.Icon(ns.Currency.HonorIcon(), 11)
  end
  for key, n in pairs(data.marks or {}) do
    parts[#parts + 1] = n .. " " .. Util.Icon(ns.Marks.Icon(key), 11)
  end
  if data.gold then
    parts[#parts + 1] = (GetCoinTextureString and GetCoinTextureString(data.gold)) or (math.floor(data.gold / 10000) .. "g")
  end
  return table.concat(parts, "  ·  ")
end

local function UpdateRow(row, data)
  row.itemID = data.id
  local name, _, quality = ns.Compat.GetItemInfo(data.id)
  local state = GearTracker.State(data.id)
  row.Slot:SetItem(data.id, state)
  row.Name:SetText(name or GearTracker.NameOf(data.id) or ("item:" .. data.id))
  local bisItem = ns.BiS.Item(data.id)
  local q = state and C.win or W.QualityColor(quality or (bisItem and bisItem.q))
  row.Name:SetTextColor(q[1], q[2], q[3])
  -- In a list: "Head · #2" (or the loot addon's part name), then where to get it.
  local head = L["SLOT_" .. Gear.SlotOf(data.id):upper()]
  if data.gear and bisItem then
    head = head .. "  ·  " .. string.format(L["BIS_ILVL_SHORT"], bisItem.i or 0)
      .. "  ·  " .. L["GEAR_CAT_" .. (bisItem.cat or "all"):upper()]
  end
  if data.list then
    head = (data.list.label or head) .. "  ·  " .. (data.list.pick and (W.Hex(C.accent) .. L["BIS_PICK"] .. "|r") or ("#" .. data.list.order))
  end
  if ns.BiS.IsRaid(data.id) then
    head = head .. "  ·  " .. W.Hex(C.loss) .. L["BIS_RAID_TAG"] .. "|r"
  end
  row.Info:SetText(head .. "  ·  " .. CostLine(data.id, data.entry))
  local tracked = GearTracker.IsTracked(data.id)
  row.Track:SetLabel(tracked and "-" or "+")
  row.Track:SetSelected(tracked)
  row.State:SetText(state == "have" and L["HAVE"] or (state == "obtained" and L["OBTAINED"] or ""))
  row.Selected:SetShown(selected == data.id)
end

---------------------------------------------------------------- which list
-- config gearList: "all", "bis:<spec id>" or "ext:<loot addon list key>". Nothing set: your class's BiS.
local function CurrentList()
  local key = ns.DB.Config("gearList")
  if key == nil then
    local spec = ns.BiS.DefaultSpec()
    key = spec and ("bis:" .. spec) or "all"
  end
  if key == "gear" then
    return { kind = "gear", cat = ns.DB.Config("gearCat") or "all" }, L["GEAR_ALL"]
  end
  local kind, value = key:match("^(%a+):(.+)$")
  if kind == "bis" and ns.BiS.Spec(value) then
    return { kind = "bis", spec = value, variant = ns.BiS.Tier(), hideRaid = ns.BiS.HideRaid() }, ns.BiS.SpecLabel(value)
  elseif kind == "ext" then
    local ext = ns.LootAddons.ExternalList(value)
    if ext then
      return { kind = "ext", key = value }, ext.from .. ": " .. ext.name
    end
  end
  return nil, L["BIS_ALL_ITEMS"]
end

local function SetList(key)
  ns.DB.SetConfig("gearList", key)
  ns.Shell.RefreshCurrent()
end

-- The list menu: all items, then a class (its specs open next), then the loot addons' lists.
local function ListMenu(owner)
  local current = ns.DB.Config("gearList")
  local items = {
    { label = L["GEAR_ALL_MENU"], checked = current == "gear", onClick = function() SetList("gear") end },
    { label = L["BIS_ALL_ITEMS"], checked = current == "all", onClick = function() SetList("all") end },
  }
  for _, class in ipairs(ns.BiS.CLASS_ORDER) do
    local specs = ns.BiS.Specs(class)
    if #specs > 0 then
      local colors = rawget(_G, "RAID_CLASS_COLORS")
      local color = type(colors) == "table" and colors[class]
      local label = ns.BiS.ClassName(class)
      if color and color.colorStr then
        label = "|c" .. color.colorStr .. label .. "|r"
      end
      items[#items + 1] = {
        label = string.format(L["BIS_CLASS_MENU"], label),
        checked = class == ns.Compat.PlayerClass(),
        onClick = function()
          local sub = {}
          for _, spec in ipairs(specs) do
            sub[#sub + 1] = {
              label = ns.BiS.SpecLabel(spec.id),
              checked = current == "bis:" .. spec.id,
              onClick = function() SetList("bis:" .. spec.id) end,
            }
          end
          W.PopupMenu(owner, sub)
        end,
      }
    end
  end
  -- AtlasLoot (when it is installed): its BiS and PvP lists, read in the game.
  if ns.LootAddons.HasAtlasLoot() then
    local groups, order = {}, {}
    for _, list in ipairs(ns.LootAddons.ExternalLists(true)) do
      if not groups[list.module] then
        groups[list.module] = {}
        order[#order + 1] = list.module
      end
      local g = groups[list.module]
      g[#g + 1] = list
    end
    for _, module in ipairs(order) do
      local lists = groups[module]
      local CHUNK = 22
      for first = 1, #lists, CHUNK do
        local part = math.floor(first / CHUNK) + 1
        local name = module:gsub("^AtlasLootClassic_", "AtlasLoot ")
        if #lists > CHUNK then
          name = name .. " (" .. part .. ")"
        end
        items[#items + 1] = {
          label = name .. "  >",
          onClick = function()
            local sub = {}
            for i = first, math.min(#lists, first + CHUNK - 1) do
              local list = lists[i]
              sub[#sub + 1] = {
                label = list.name,
                checked = current == "ext:" .. list.key,
                onClick = function() SetList("ext:" .. list.key) end,
              }
            end
            W.PopupMenu(owner, sub)
          end,
        }
      end
    end
  end
  W.PopupMenu(owner, items)
end

---------------------------------------------------------------- the page
local function Build(page)
  -- Filters.
  local bar = CreateFrame("Frame", nil, page)
  bar:SetPoint("TOPLEFT", 0, 0)
  bar:SetPoint("RIGHT", 0, 0)
  bar:SetHeight(28)
  page.Search = W.EditBox(bar, 170, 26, L["SEARCH"])
  page.Search:SetPoint("LEFT", 0, 0)
  page.Search:SetScript("OnTextChanged", function(self)
    search = self:GetText() or ""
    ns.Shell.RefreshCurrent()
  end)
  page.SlotButton = W.Button(bar, "", 130, 26)
  page.SlotButton:SetPoint("LEFT", page.Search, "RIGHT", 8, 0)
  page.SlotButton:SetScript("OnClick", function(self)
    local items = {}
    for _, key in ipairs(Gear.SLOTS) do
      items[#items + 1] = {
        label = L["SLOT_" .. key:upper()],
        checked = ns.DB.Config("gearSlot") == key,
        onClick = function()
          ns.DB.SetConfig("gearSlot", key)
          ns.Shell.RefreshCurrent()
        end,
      }
    end
    W.PopupMenu(self, items)
  end)
  page.Usable = W.Checkbox(bar, L["USABLE_ONLY"], function() return ns.DB.Config("usableOnly") end, function(v)
    ns.DB.SetConfig("usableOnly", v)
    ns.Shell.RefreshCurrent()
  end)
  page.Usable:SetPoint("LEFT", page.SlotButton, "RIGHT", 12, 0)
  page.TrackedOnly = W.Checkbox(bar, L["TRACKED_ONLY"], function() return page.trackedOnly end, function(v)
    page.trackedOnly = v
    ns.Shell.RefreshCurrent()
  end)
  page.TrackedOnly:SetPoint("LEFT", page.Usable.Label, "RIGHT", 14, 0)

  -- Add items: Shift+click a link here, or paste an AtlasLoot export. It takes the room left in the
  -- bar, so it never covers the check boxes. (The loot addons are read by themselves and from the
  -- list menu: no button for it here.)
  page.Add = W.EditBox(bar, 160, 26, L["ADD_ITEM_HINT"])
  page.Add:ClearAllPoints()
  page.Add:SetPoint("LEFT", page.TrackedOnly.Label, "RIGHT", 16, 0)
  page.Add:SetPoint("RIGHT", 0, 0)
  page.Add:SetScript("OnEnterPressed", function(self)
    local n = GearTracker.AddFromText(self:GetText(), true)
    self:SetText("")
    self:ClearFocus()
    Util.Print(string.format(L["ADDED_N"], n))
  end)
  W.Tooltip(page.Add, L["ADD_ITEM"], L["ADD_ITEM_TIP"])

  if hooksecurefunc and rawget(_G, "ChatEdit_InsertLink") then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      if page.Add:HasFocus() and type(link) == "string" then
        page.Add:Insert(link)
      end
    end)
  end

  -- Catalog (left).
  local catalog = W.Card(page, C.panel)
  catalog:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -10)
  catalog:SetPoint("BOTTOMLEFT", 0, 0)
  catalog:SetWidth(400)
  -- Which list: all the PvP items, the PvP BiS of a class and spec, or a list of a loot addon.
  page.ListButton = W.Button(catalog, "", 262, 24)
  page.ListButton:SetPoint("TOPLEFT", 8, -7)
  page.ListButton:SetScript("OnClick", function(self)
    ListMenu(self)
  end)
  W.Tooltip(page.ListButton, L["BIS_LIST"], L["BIS_LIST_TIP"])
  -- The gear tier: pre-raid, PvP with no rank / up to rank 10 / every rank, raid. And: hide raid gear.
  page.RankButton = W.Button(catalog, "", 118, 24)
  page.RankButton:SetPoint("LEFT", page.ListButton, "RIGHT", 6, 0)
  page.RankButton:SetScript("OnClick", function(self)
    local items = {}
    if ns.DB.Config("gearList") == "gear" then
      for _, cat in ipairs(ns.BiS.CATEGORIES) do
        items[#items + 1] = {
          label = L["GEAR_CAT_" .. cat:upper()],
          checked = (ns.DB.Config("gearCat") or "all") == cat,
          onClick = function()
            ns.DB.SetConfig("gearCat", cat)
            ns.Shell.RefreshCurrent()
          end,
        }
      end
      W.PopupMenu(self, items)
      return
    end
    for i, v in ipairs(ns.BiS.VARIANTS) do
      items[#items + 1] = {
        label = i .. ". " .. L["BIS_TIER_" .. v:upper() .. "_LONG"],
        checked = ns.BiS.Tier() == v,
        onClick = function()
          ns.DB.SetConfig("bisTier", v)
          ns.Shell.RefreshCurrent()
        end,
      }
    end
    local hide = ns.BiS.HideRaid()
    items[#items + 1] = {
      label = (hide and "[x] " or "[  ] ") .. L["BIS_HIDE_RAID"],
      checked = hide,
      onClick = function()
        ns.DB.SetConfig("bisNoRaid", not hide)
        ns.Shell.RefreshCurrent()
      end,
    }
    W.PopupMenu(self, items)
  end)
  W.Tooltip(page.RankButton, L["BIS_TIER"], L["BIS_TIER_TIP"])
  page.List = W.ScrollList(catalog, 38, CreateRow, UpdateRow)
  page.List:SetPoint("TOPLEFT", 6, -38)
  page.List:SetPoint("BOTTOMRIGHT", -6, 30)
  page.Count = W.Text(catalog, 10, false, C.muted, "RIGHT")
  page.Count:SetPoint("BOTTOMRIGHT", -12, 10)
  page.Addons = W.Text(catalog, 10, false, C.muted)
  page.Addons:SetPoint("BOTTOMLEFT", 12, 10)
  page.Addons:SetPoint("RIGHT", page.Count, "LEFT", -8, 0)
  page.Addons:SetWordWrap(false)
  page.Empty = W.Empty(catalog, L["CATALOG_EMPTY"])
  page.Empty:SetPoint("CENTER")
  page.Empty:SetWidth(340)

  -- My list (right): a bag.
  local bag = W.Card(page, C.panel)
  bag:SetPoint("TOPLEFT", catalog, "TOPRIGHT", 10, 0)
  bag:SetPoint("RIGHT", 0, 0)
  bag:SetHeight(28 + 4 * (BAG_SLOT + 4) + 44)
  -- What the whole list still costs.
  page.Cost = W.Text(bag, 11, true, C.text)
  page.Cost:SetPoint("BOTTOMLEFT", 12, 22)
  page.Cost:SetPoint("RIGHT", -12, 0)
  page.Cost:SetWordWrap(false)
  page.CostHover = CreateFrame("Frame", nil, bag)
  page.CostHover:SetAllPoints(page.Cost)
  page.CostHover:EnableMouse(true)
  W.Tooltip(page.CostHover, L["COST_LEFT"], function() return page.costTip end)
  local bc = W.Caption(bag, L["MY_LIST"])
  bc:SetPoint("TOPLEFT", 12, -10)
  page.Progress = W.Text(bag, 11, true, C.win, "RIGHT")
  page.Progress:SetPoint("TOPRIGHT", -12, -9)
  page.ProgressBar = W.ProgressBar(bag, 4, C.win)
  page.ProgressBar:SetPoint("BOTTOMLEFT", 12, 10)
  page.ProgressBar:SetPoint("RIGHT", -12, 0)
  page.slots = {}
  for i = 1, BAG_COLS * 4 do
    local slot = W.ItemSlot(bag, BAG_SLOT)
    slot:SetPoint("TOPLEFT", 12 + ((i - 1) % BAG_COLS) * (BAG_SLOT + 4), -28 - math.floor((i - 1) / BAG_COLS) * (BAG_SLOT + 4))
    slot:SetScript("OnClick", function(self)
      if self.itemID then
        selected = self.itemID
        ns.Shell.RefreshCurrent()
      end
    end)
    page.slots[i] = slot
  end
  page.BagEmpty = W.Empty(bag, L["MY_LIST_EMPTY"])
  page.BagEmpty:SetPoint("CENTER", 0, -6)
  page.BagEmpty:SetWidth(330)

  -- The picked item.
  local d = W.Card(page, C.panel)
  d:SetPoint("TOPLEFT", bag, "BOTTOMLEFT", 0, -10)
  d:SetPoint("BOTTOMRIGHT", 0, 0)
  d.Slot = W.ItemSlot(d, 44)
  d.Slot:SetPoint("TOPLEFT", 12, -12)
  d.Name = W.Text(d, 14, true)
  d.Name:SetPoint("TOPLEFT", d.Slot, "TOPRIGHT", 10, -2)
  d.Name:SetPoint("RIGHT", -12, 0)
  d.Name:SetWordWrap(false)
  d.State = W.Chip(d, "", C.muted, 18)
  d.State:SetPoint("TOPRIGHT", -12, -34)
  d.Kind = W.Text(d, 11, false, C.muted)
  d.Kind:SetPoint("TOPLEFT", d.Name, "BOTTOMLEFT", 0, -4)
  d.Kind:SetPoint("RIGHT", d.State, "LEFT", -8, 0)
  d.Kind:SetWordWrap(false)
  local where = W.Caption(d, L["WHERE"])
  d.WhereCap = where
  where:SetPoint("TOPLEFT", 12, -68)
  d.Where = W.Text(d, 11, false, C.text)
  d.Where:SetPoint("TOPLEFT", where, "BOTTOMLEFT", 0, -3)
  d.Where:SetPoint("RIGHT", -12, 0)
  d.Where:SetJustifyV("TOP")
  local how = W.Caption(d, L["HOW"])
  d.HowCap = how
  how:SetPoint("TOPLEFT", d.Where, "BOTTOMLEFT", 0, -10)
  d.How = W.Text(d, 11, false, C.text)
  d.How:SetPoint("TOPLEFT", how, "BOTTOMLEFT", 0, -3)
  d.How:SetPoint("RIGHT", -12, 0)
  d.How:SetJustifyV("TOP")
  -- Long guides must stay in the card.
  if d.Where.SetMaxLines then
    d.Where:SetMaxLines(2)
  end
  d.Missing = W.Text(d, 11, true, C.warning)
  d.Missing:SetPoint("BOTTOMLEFT", 12, 46)
  d.Missing:SetPoint("RIGHT", -12, 0)
  d.Missing:SetWordWrap(false)
  -- How fills the room down to the "you still need" line; a longer text ends with "...".
  d.How:SetPoint("BOTTOM", d.Missing, "TOP", 0, 6)
  d.Track = W.Button(d, L["TRACK"], 110, 26, function()
    if selected then
      GearTracker.Toggle(selected)
    end
  end, "primary")
  d.Track:SetPoint("BOTTOMLEFT", 12, 12)
  d.Remove = W.Button(d, L["REMOVE"], 90, 26, function()
    if selected then
      GearTracker.Remove(selected)
      selected = nil
    end
  end)
  d.Remove:SetPoint("LEFT", d.Track, "RIGHT", 8, 0)
  -- Track (or stop tracking) every piece of the item's set.
  d.TrackSet = W.Button(d, L["TRACK_SET"], 130, 26, function()
    local data = selected and Gear.BY_ID[selected]
    if not (data and data.setKey) then
      return
    end
    local items = Gear.SetItems(data.setKey)
    local all = true
    for _, item in ipairs(items) do
      if not GearTracker.IsTracked(item.id) then
        all = false
      end
    end
    for _, item in ipairs(items) do
      if GearTracker.IsTracked(item.id) == all then
        GearTracker.Toggle(item.id)
      end
    end
  end)
  d.TrackSet:SetPoint("LEFT", d.Track, "RIGHT", 8, 0)
  d.Empty = W.Empty(d, L["PICK_AN_ITEM"])
  d.Empty:SetPoint("CENTER")
  page.Detail = d
end

local function WhereText(id, entry)
  local data = Gear.BY_ID[id]
  if data and data.vendor then
    local text = L[Gear.VENDORS[data.vendor]]
    if data.vendor == "pvp_hall" then
      text = ns.Compat.Faction() == "Horde" and L["VENDOR_PVP_HALL_H"] or L["VENDOR_PVP_HALL_A"]
    end
    return text
  end
  local bis = ns.BiS.WhereText(id)
  if bis then
    return bis
  end
  if entry and entry.from and entry.from ~= "manual" and entry.from ~= "bis" then
    return string.format(L["WHERE_ADDON"], tostring(entry.from))
  end
  return L["WHERE_UNKNOWN"]
end

local function HowText(id)
  local data = Gear.BY_ID[id]
  local extra = {}
  local picked = ns.BiS.PickedBy(id)
  if #picked > 0 then
    local shown = {}
    for i = 1, math.min(4, #picked) do
      shown[i] = picked[i]
    end
    extra[#extra + 1] = W.Hex(C.accent) .. string.format(L["BIS_PICKED_BY"], table.concat(shown, ", ")
      .. (#picked > 4 and (" +" .. (#picked - 4)) or "")) .. "|r"
  end
  local tip = ns.LootAddons.TooltipLines(id)
  if tip then
    extra[#extra + 1] = W.Hex(C.muted) .. tip.from .. ":|r " .. table.concat(tip.lines, " · ")
  end
  if not data then
    local how = ns.BiS.HowText(id)
    if how then
      table.insert(extra, 1, how)
    end
    local stats = ns.BiS.StatsText(id)
    if stats then
      table.insert(extra, 1, W.Hex(C.win) .. stats .. "|r")
    end
    return #extra > 0 and table.concat(extra, "\n") or L["HOW_UNKNOWN"]
  end
  local lines = {}
  if data.rank then
    lines[#lines + 1] = string.format(L["HOW_RANK"], data.rank, ns.Ranks.Title(data.rank, ns.Compat.Faction()))
  end
  local cost = {}
  if data.honor then
    cost[#cost + 1] = Util.Number(data.honor) .. " " .. L["HONOR"]
  end
  for key, n in pairs(data.marks or {}) do
    cost[#cost + 1] = n .. "x " .. ns.Marks.Name(key)
  end
  if data.gold then
    cost[#cost + 1] = (GetCoinTextureString and GetCoinTextureString(data.gold)) or ""
  end
  if #cost > 0 then
    lines[#lines + 1] = string.format(L["HOW_COST"], table.concat(cost, " + "))
  end
  if data.kind == "seal" and data.upgrades then
    lines[#lines + 1] = string.format(L["HOW_SEAL"], L["SLOT_" .. data.upgrades:upper()])
  end
  if data.kind == "blue" then
    lines[#lines + 1] = L["HOW_BLUE"]
  elseif data.kind == "epic" and data.from then
    local blueName = ns.Compat.GetItemInfo(data.from) or ("item:" .. data.from)
    lines[#lines + 1] = string.format(L["HOW_EPIC"], blueName, L["SLOT_" .. data.slot:upper()])
  end
  if data.setKey then
    local honor, marks = 0, {}
    for _, item in ipairs(Gear.SetItems(data.setKey)) do
      honor = honor + (item.honor or 0)
      for key, n in pairs(item.marks or {}) do
        marks[key] = (marks[key] or 0) + n
      end
    end
    local parts = { Util.Number(honor) .. " " .. L["HONOR"] }
    for _, m in ipairs(ns.Marks.LIST) do
      if marks[m.key] then
        parts[#parts + 1] = marks[m.key] .. "x " .. ns.Marks.Name(m.key)
      end
    end
    lines[#lines + 1] = string.format(L["HOW_SET_TOTAL"], data.set, table.concat(parts, " + "))
  end
  for _, line in ipairs(extra) do
    lines[#lines + 1] = line
  end
  lines[#lines + 1] = L["HOW_PRICE_NOTE"]
  return table.concat(lines, "\n")
end

local function RefreshDetail(page)
  local d = page.Detail
  local shown = selected ~= nil
  for _, part in ipairs({ d.Slot, d.Name, d.Kind, d.State, d.WhereCap, d.Where, d.HowCap, d.How, d.Missing, d.Track, d.Remove, d.TrackSet }) do
    part:SetShown(shown)
  end
  d.Empty:SetShown(not shown)
  if not shown then
    return
  end
  local id = selected
  local catalog = GearTracker.Catalog()
  local entry = catalog[id]
  local name, _, quality = ns.Compat.GetItemInfo(id)
  local state = GearTracker.State(id)
  d.Slot:SetItem(id, state)
  d.Name:SetText(name or GearTracker.NameOf(id) or ("item:" .. id))
  local bisItem = ns.BiS.Item(id)
  local q = W.QualityColor(quality or (bisItem and bisItem.q))
  d.Name:SetTextColor(q[1], q[2], q[3])
  local usable = Gear.CanUse(id)
  local setName = Gear.BY_ID[id] and Gear.BY_ID[id].set
  local info = ns.BiS.InfoLine(id)
  d.Kind:SetText(L["SLOT_" .. Gear.SlotOf(id):upper()] .. (setName and ("  ·  " .. W.Hex(C.accent) .. setName .. "|r") or "")
    .. (info and info ~= "" and ("  ·  " .. info) or "")
    .. (ns.BiS.IsRaid(id) and ("  ·  " .. W.Hex(C.loss) .. L["BIS_RAID_TAG"] .. "|r") or "")
    .. (usable == false and ("  ·  " .. W.Hex(C.loss) .. L["CANNOT_USE"] .. "|r") or ""))
  if state == "have" then
    d.State:Set(L["HAVE"], C.win)
  elseif state == "obtained" then
    local t = ns.DB.char.tracked[id]
    d.State:Set(L["OBTAINED"] .. (t and t.obtainedAt and (" " .. Util.When(t.obtainedAt)) or ""), C.win)
  elseif GearTracker.IsTracked(id) then
    d.State:Set(L["TRACKING"], C.accent)
  else
    d.State:Set(L["NOT_TRACKED"], C.muted)
  end
  d.Where:SetText(WhereText(id, entry))
  d.How:SetText(HowText(id))
  local afford = GearTracker.Afford(id)
  if state then
    d.Missing:SetText("")
  elseif afford and afford.ok then
    d.Missing:SetText(W.Hex(C.win) .. L["CAN_BUY_NOW"] .. "|r")
  elseif afford then
    local parts = {}
    if afford.missing.rank then
      parts[#parts + 1] = string.format(L["RANK_N"], afford.missing.rank)
    end
    if afford.missing.honor then
      parts[#parts + 1] = Util.Number(afford.missing.honor) .. " " .. L["HONOR"]
    end
    for key, n in pairs(afford.missing.marks) do
      parts[#parts + 1] = n .. "x " .. ns.Marks.Name(key)
    end
    d.Missing:SetText(string.format(L["MISSING"], table.concat(parts, ", ")))
  else
    d.Missing:SetText("")
  end
  d.Track:SetLabel(GearTracker.IsTracked(id) and L["UNTRACK"] or L["TRACK"])
  d.Remove:SetShown(not Gear.BY_ID[id] and not (entry and entry.from == "bis"))
  local data = Gear.BY_ID[id]
  d.TrackSet:SetShown(data and data.setKey ~= nil or false)
  if data and data.setKey then
    local all = true
    for _, item in ipairs(Gear.SetItems(data.setKey)) do
      if not GearTracker.IsTracked(item.id) then
        all = false
      end
    end
    d.TrackSet:SetLabel(all and L["UNTRACK_SET"] or L["TRACK_SET"])
  end
end

local function Refresh(page)
  local slotKey = ns.DB.Config("gearSlot") or "all"
  page.SlotButton:SetLabel(L["SLOT"] .. ": " .. L["SLOT_" .. slotKey:upper()])
  page.Usable:Refresh()
  page.TrackedOnly:Refresh()
  local list, listLabel = CurrentList()
  page.ListButton:SetLabel(listLabel)
  if list and list.kind == "gear" then
    page.RankButton:SetLabel(L["GEAR_CAT_" .. (list.cat or "all"):upper()])
  else
    page.RankButton:SetLabel(L["BIS_TIER_" .. ns.BiS.Tier():upper()])
  end
  page.RankButton:SetShown(list ~= nil and (list.kind == "bis" or list.kind == "gear"))
  local rows = GearTracker.Filtered({
    slot = slotKey,
    usableOnly = ns.DB.Config("usableOnly"),
    text = search,
    trackedOnly = page.trackedOnly,
    list = list,
  })
  page.List:SetData(rows)
  page.Count:SetText(string.format(L["N_ITEMS"], #rows))
  page.Empty:SetShown(#rows == 0)

  -- Loot addons found.
  local found = ns.LootAddons.Detect()
  if #found > 0 then
    local names = {}
    for _, a in ipairs(found) do
      names[#names + 1] = (a.loaded and W.Hex(C.win) or W.Hex(C.muted)) .. a.title .. "|r"
    end
    page.Addons:SetText(L["LOOT_ADDONS"] .. ": " .. table.concat(names, ", "))
  else
    page.Addons:SetText(L["LOOT_ADDONS_NONE"])
  end

  -- The bag: tracked items, the ones you miss first.
  local tracked = {}
  for id in pairs(ns.DB.char.tracked) do
    tracked[#tracked + 1] = id
  end
  table.sort(tracked, function(a, b)
    local sa, sb = GearTracker.State(a) and 1 or 0, GearTracker.State(b) and 1 or 0
    if sa ~= sb then
      return sa < sb
    end
    return a < b
  end)
  for i, slot in ipairs(page.slots) do
    local id = tracked[i]
    slot:SetItem(id, id and GearTracker.State(id) or nil)
    slot.Edge:SetColors({ 0, 0, 0, 0 }, (id and id == selected) and C.accent or (id and GearTracker.State(id) and C.win or C.border))
  end
  local done, total = GearTracker.Progress()
  page.Progress:SetText(total > 0 and string.format(L["OBTAINED_N"], done, total) or "")
  page.ProgressBar:SetValue(total > 0 and done / total or 0)
  page.BagEmpty:SetShown(total == 0)

  -- The cost of everything you still miss.
  local cost = GearTracker.CostLeft()
  if cost.items == 0 then
    page.Cost:SetText(total > 0 and (W.Hex(C.win) .. L["COST_ALL_DONE"] .. "|r") or "")
    page.costTip = nil
  else
    local parts = { Util.Number(cost.honor) .. " " .. Util.Icon(ns.Currency.HonorIcon(), 12) }
    for _, m in ipairs(ns.Marks.LIST) do
      if cost.marks[m.key] then
        parts[#parts + 1] = cost.marks[m.key] .. " " .. Util.Icon(ns.Marks.Icon(m.key), 12)
      end
    end
    if cost.gold > 0 then
      parts[#parts + 1] = (GetCoinTextureString and GetCoinTextureString(cost.gold)) or (math.floor(cost.gold / 10000) .. "g")
    end
    local left = cost.honorLeft > 0 and (W.Hex(C.warning) .. string.format(L["COST_HONOR_LEFT"], Util.Number(cost.honorLeft)) .. "|r")
      or (W.Hex(C.win) .. L["COST_HONOR_OK"] .. "|r")
    page.Cost:SetText(L["COST_LEFT"] .. ": " .. table.concat(parts, "  ") .. "   " .. left)
    local tip = { string.format(L["COST_TIP_ITEMS"], cost.items) }
    tip[#tip + 1] = string.format(L["COST_TIP_HONOR"], Util.Number(cost.honor), Util.Number(ns.Currency.HonorSummary().have or 0), Util.Number(cost.honorLeft))
    for _, m in ipairs(ns.Marks.LIST) do
      if cost.marks[m.key] then
        tip[#tip + 1] = string.format(L["COST_TIP_MARK"], ns.Marks.Name(m.key), cost.marks[m.key], ns.Marks.Count(m.key), cost.marksLeft[m.key] or 0)
      end
    end
    if cost.rank > 0 then
      tip[#tip + 1] = string.format(L["COST_TIP_RANK"], cost.rank)
    end
    if cost.unknown > 0 then
      tip[#tip + 1] = string.format(L["COST_TIP_UNKNOWN"], cost.unknown)
    end
    page.costTip = table.concat(tip, "\n")
  end
  RefreshDetail(page)
end

ns.Shell.Register({
  id = "gear",
  label = L["NAV_GEAR"],
  sub = L["NAV_GEAR_SUB"],
  icon = "Interface\\Icons\\INV_Chest_Plate03",
  build = Build,
  refresh = Refresh,
})
