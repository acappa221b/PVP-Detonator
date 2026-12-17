-- PvP Detonator: the currency screen. Honor (now, cap, earned, spent, invested in the gear you still
-- have), the four Marks of Honor as big tiles, and the log of what you bought.
local _, ns = ...

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local Util = ns.Util

local function Line(parent, label, y)
  local caption = W.Text(parent, 12, false, C.muted)
  caption:SetPoint("TOPLEFT", 16, y)
  caption:SetText(label)
  local value = W.Text(parent, 13, true, C.text, "RIGHT")
  value:SetPoint("TOPRIGHT", -16, y)
  return value
end

local function MarkTile(parent, m, width)
  local tile = W.Card(parent, C.raised)
  tile:SetSize(width, 150)
  tile.Glow = tile:CreateTexture(nil, "BACKGROUND", nil, -6)
  tile.Glow:SetPoint("TOPLEFT", 1, -1)
  tile.Glow:SetPoint("TOPRIGHT", -1, -1)
  tile.Glow:SetHeight(4)
  tile.Glow:SetColorTexture(m.color[1], m.color[2], m.color[3], 0.9)
  tile.Icon = W.Icon(tile, 40)
  tile.Icon:SetPoint("TOP", 0, -14)
  tile.Icon:EnableMouse(true)
  tile.Icon:SetScript("OnEnter", function(self)
    local id = next(ns.Marks.IDs(m.key))
    if id then
      W.ShowItemTooltip(self, id)
    end
  end)
  tile.Icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tile.Name = W.Text(tile, 12, true, m.color, "CENTER")
  tile.Name:SetPoint("TOP", tile.Icon, "BOTTOM", 0, -6)
  tile.Count = W.Text(tile, 22, true, C.text, "CENTER")
  tile.Count:SetPoint("TOP", tile.Name, "BOTTOM", 0, -4)
  tile.Bar = W.ProgressBar(tile, 5, m.color)
  tile.Bar:SetPoint("BOTTOMLEFT", 14, 38)
  tile.Bar:SetPoint("RIGHT", -14, 0)
  tile.Info = W.Text(tile, 10, false, C.muted, "CENTER")
  tile.Info:SetPoint("BOTTOMLEFT", 6, 7)
  tile.Info:SetPoint("BOTTOMRIGHT", -6, 7)
  tile.Info:SetSpacing(2)
  W.Tooltip(tile, function() return ns.Marks.Name(m.key) end, function()
    local s = ns.Currency.MarkSummary(m.key)
    return string.format(L["MARK_TILE_TIP"], s.total, s.wins, s.losses, s.fromGames, s.have, s.given,
      s.quests, s.questMarks)
  end)
  tile.key = m.key
  return tile
end

local function CreatePurchaseRow(list, index)
  local row = W.ListRow(list, index)
  row.Icon = W.Icon(row, 20)
  row.Icon:SetPoint("LEFT", 6, 0)
  row.Name = W.Text(row, 12, true)
  row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 8, 0)
  row.Name:SetWidth(220)
  row.Name:SetWordWrap(false)
  row.Cost = W.Text(row, 11, true, C.honor, "RIGHT")
  row.Cost:SetPoint("RIGHT", -110, 0)
  row.State = W.Text(row, 10, true, C.muted, "RIGHT")
  row.State:SetPoint("RIGHT", -6, 0)
  row:SetScript("OnEnter", function(self)
    self.Hover:Show()
    W.ShowItemTooltip(self, self.itemID)
  end)
  return row
end

local function UpdatePurchaseRow(row, p)
  row.itemID = p.itemID
  local name, _, quality = ns.Compat.GetItemInfo(p.itemID)
  row.Icon:SetIcon(ns.Compat.GetItemIcon(p.itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
  row.Name:SetText(name or ("item:" .. p.itemID))
  local q = W.QualityColor(quality)
  row.Name:SetTextColor(q[1], q[2], q[3])
  local parts = {}
  if (p.honor or 0) > 0 then
    parts[#parts + 1] = Util.Number(p.honor) .. " " .. Util.Icon(ns.Currency.HonorIcon(), 12)
  end
  for key, n in pairs(p.marks or {}) do
    parts[#parts + 1] = n .. " " .. Util.Icon(ns.Marks.Icon(key), 12)
  end
  row.Cost:SetText(table.concat(parts, "  "))
  if ns.Purchases.StillOwned(p.itemID) then
    row.State:SetText(L["OWNED"])
    row.State:SetTextColor(C.win[1], C.win[2], C.win[3])
  else
    row.State:SetText(L["NOT_OWNED"])
    row.State:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
  end
end

local function Build(page)
  -- Honor panel (left).
  local honor = W.Card(page, C.panel)
  honor:SetPoint("TOPLEFT", 0, 0)
  honor:SetSize(300, 238)
  honor.Icon = W.Icon(honor, 44)
  honor.Icon:SetPoint("TOPLEFT", 16, -16)
  local caption = W.Caption(honor, L["HONOR"])
  caption:SetPoint("TOPLEFT", honor.Icon, "TOPRIGHT", 12, -2)
  honor.Value = W.Text(honor, 24, true, C.honor)
  honor.Value:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -3)
  honor.Bar = W.ProgressBar(honor, 8, C.honor)
  honor.Bar:SetPoint("TOPLEFT", 16, -72)
  honor.Bar:SetPoint("RIGHT", -16, 0)
  honor.Cap = W.Text(honor, 10, false, C.muted)
  honor.Cap:SetPoint("TOPLEFT", honor.Bar, "BOTTOMLEFT", 0, -4)
  honor.Earned = Line(honor, L["HONOR_EARNED"], -104)
  honor.Spent = Line(honor, L["HONOR_SPENT"], -126)
  honor.FromBG = Line(honor, L["HONOR_FROM_BG"], -148)
  honor.Owned = Line(honor, L["INVESTED_OWNED"], -178)
  honor.All = Line(honor, L["INVESTED_ALL"], -200)
  W.Tooltip(honor, L["HONOR"], L["HONOR_TIP"])
  page.Honor = honor

  -- Mark tiles (right of the honor panel).
  page.tiles = {}
  local tileW = math.floor((ns.Shell.CONTENT_W - 300 - 10 - 30) / 4)
  for i, m in ipairs(ns.Marks.LIST) do
    local tile = MarkTile(page, m, tileW)
    if i == 1 then
      tile:SetPoint("TOPLEFT", honor, "TOPRIGHT", 10, 0)
    else
      tile:SetPoint("LEFT", page.tiles[i - 1], "RIGHT", 10, 0)
    end
    page.tiles[i] = tile
  end
  -- Under the tiles: the mark costs note.
  local note = W.Card(page, C.panel)
  note:SetPoint("TOPLEFT", page.tiles[1], "BOTTOMLEFT", 0, -10)
  note:SetPoint("RIGHT", 0, 0)
  note:SetPoint("BOTTOM", honor, "BOTTOM", 0, 0)
  note.Text = W.Text(note, 11, false, C.muted)
  note.Text:SetPoint("TOPLEFT", 14, -10)
  note.Text:SetPoint("BOTTOMRIGHT", -14, 10)
  note.Text:SetJustifyV("TOP")
  note.Text:SetText(L["MARKS_NOTE"])

  -- Purchases.
  local panel = W.Card(page, C.panel)
  panel:SetPoint("TOPLEFT", honor, "BOTTOMLEFT", 0, -12)
  panel:SetPoint("BOTTOMRIGHT", 0, 0)
  local pc = W.Caption(panel, L["PURCHASES"])
  pc:SetPoint("TOPLEFT", 14, -12)
  page.List = W.ScrollList(panel, 28, CreatePurchaseRow, UpdatePurchaseRow)
  page.List:SetPoint("TOPLEFT", 8, -32)
  page.List:SetPoint("BOTTOMRIGHT", -8, 8)
  page.Empty = W.Empty(panel, L["NO_PURCHASES"])
  page.Empty:SetPoint("CENTER", 0, -8)
  page.Empty:SetWidth(560)
end

local function Refresh(page)
  local h = ns.Currency.HonorSummary()
  local p = ns.Purchases.Summary()
  local honor = page.Honor
  honor.Icon:SetIcon(ns.Currency.HonorIcon(), true)
  honor.Value:SetText(h.known and Util.Number(h.have) or "?")
  honor.Bar:SetValue(h.have / math.max(1, h.cap))
  honor.Cap:SetText(string.format(L["HONOR_CAP_LINE"], Util.Number(h.cap), Util.Number(math.max(0, h.cap - h.have))))
  honor.Earned:SetText(Util.Number(h.earned))
  honor.Spent:SetText(Util.Number(h.spent))
  honor.FromBG:SetText(Util.Number(ns.DB.char.stats.honor))
  honor.Owned:SetText(Util.Number(p.honorOwned))
  honor.All:SetText(Util.Number(p.honorAll))

  for _, tile in ipairs(page.tiles) do
    local m = ns.Currency.MarkSummary(tile.key)
    tile.Icon:SetIcon(ns.Marks.Icon(tile.key))
    tile.Name:SetText(ns.Marks.Name(tile.key))
    tile.Count:SetText(m.have .. W.Hex(C.muted) .. "/" .. m.cap .. "|r")
    tile.Bar:SetValue(m.have / m.cap)
    tile.Info:SetText(string.format(L["MARK_TILE_INFO"], m.total, m.given))
  end

  page.List:SetData(ns.Purchases.List())
  page.Empty:SetShown(#ns.Purchases.List() == 0)
end

ns.Shell.Register({
  id = "currency",
  label = L["NAV_CURRENCY"],
  sub = L["NAV_CURRENCY_SUB"],
  icon = "Interface\\Icons\\INV_Misc_Coin_02",
  build = Build,
  refresh = Refresh,
})
