-- PvP Detonator: the overview. Your rank and its bar, Honor, the four marks, the last matches and
-- the gear list progress: everything in one look.
local _, ns = ...

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local Util = ns.Util

local function Build(page)
  -- Kills card (top right): a skull, and your honorable kills in big numbers.
  local kills = W.Card(page, C.panel)
  kills:SetPoint("TOPRIGHT", 0, 0)
  kills:SetSize(220, 150)
  kills.Skull = kills:CreateTexture(nil, "ARTWORK")
  kills.Skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
  kills.Skull:SetSize(40, 40)
  kills.Skull:SetPoint("TOP", 0, -12)
  kills.Count = W.Text(kills, 38, true, C.loss, "CENTER")
  kills.Count:SetPoint("TOP", kills.Skull, "BOTTOM", 0, -4)
  kills.Caption = W.Caption(kills, L["KILLS"])
  kills.Caption:SetPoint("TOP", kills.Count, "BOTTOM", 0, -4)
  kills.Sub = W.Text(kills, 11, false, C.muted, "CENTER")
  kills.Sub:SetPoint("TOP", kills.Caption, "BOTTOM", 0, -4)
  kills:EnableMouse(true)
  kills:SetScript("OnEnter", function(self)
    local k = ns.Kills.Summary()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L["KILLS"], 1, 1, 1)
    GameTooltip:AddLine(string.format(L["KILLS_TIP"], Util.Number(k.total), Util.Number(k.today), Util.Number(k.kb)), nil, nil, nil, true)
    GameTooltip:Show()
  end)
  kills:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.Kills = kills

  -- Rank card (wide, on top, left of the kills).
  local rank = W.Card(page, C.panel)
  rank:SetPoint("TOPLEFT", 0, 0)
  rank:SetPoint("RIGHT", kills, "LEFT", -10, 0)
  rank:SetHeight(150)
  rank.Badge = W.Icon(rank, 64)
  rank.Badge:SetPoint("LEFT", 18, 0)
  rank.Title = W.Text(rank, 20, true)
  rank.Title:SetPoint("TOPLEFT", rank.Badge, "TOPRIGHT", 16, -2)
  rank.Sub = W.Text(rank, 12, false, C.muted)
  rank.Sub:SetPoint("TOPLEFT", rank.Title, "BOTTOMLEFT", 0, -4)
  rank.Bar = W.ProgressBar(rank, 12)
  rank.Bar:SetPoint("TOPLEFT", rank.Sub, "BOTTOMLEFT", 0, -10)
  rank.Bar:SetPoint("RIGHT", -200, 0)
  rank.BarText = W.Text(rank, 11, true, C.text)
  rank.BarText:SetPoint("LEFT", rank.Bar, "RIGHT", 12, 0)
  rank.Next = W.Text(rank, 11, false, C.muted)
  rank.Next:SetPoint("TOPLEFT", rank.Bar, "BOTTOMLEFT", 0, -6)
  rank.Open = W.Button(rank, L["SEE_RANK_MAP"], 140, 26, function() ns.Shell.Show("rank") end)
  rank.Open:SetPoint("TOPRIGHT", -14, -14)
  page.Rank = rank

  -- Four stat cards.
  local cards = {}
  local names = {
    { key = "honor", caption = L["HONOR"] },
    { key = "winrate", caption = L["WIN_RATE"], icon = "Interface\\Icons\\Achievement_BG_winWSG" },
    { key = "matches", caption = L["MATCHES"], icon = "Interface\\Icons\\INV_Sword_27" },
    { key = "invested", caption = L["INVESTED"], icon = "Interface\\Icons\\INV_Chest_Plate03" },
  }
  local cardW = math.floor((ns.Shell.CONTENT_W - 30) / 4)
  for i, n in ipairs(names) do
    local card = W.Stat(page, n.caption, n.icon or ns.Currency.HonorIcon(), cardW, 74)
    if i == 1 then
      card:SetPoint("TOPLEFT", rank, "BOTTOMLEFT", 0, -12)
    else
      card:SetPoint("LEFT", cards[i - 1], "RIGHT", 10, 0)
    end
    cards[i] = card
    cards[n.key] = card
  end
  if cards.honor.Icon then
    cards.honor.Icon:SetIcon(ns.Currency.HonorIcon(), true)
  end
  page.Cards = cards

  -- Marks (left) and last matches (right).
  local marks = W.Card(page, C.panel)
  marks:SetPoint("TOPLEFT", cards[1], "BOTTOMLEFT", 0, -12)
  marks:SetPoint("BOTTOMLEFT", 0, 0)
  marks:SetWidth(math.floor(ns.Shell.CONTENT_W * 0.5) - 5)
  local mc = W.Caption(marks, L["MARKS_OF_HONOR"])
  mc:SetPoint("TOPLEFT", 14, -12)
  marks.rows = {}
  for i, m in ipairs(ns.Marks.LIST) do
    local row = CreateFrame("Frame", nil, marks)
    row:SetHeight(48)
    row:SetPoint("TOPLEFT", 14, -30 - (i - 1) * 54)
    row:SetPoint("RIGHT", -14, 0)
    row.Icon = W.Icon(row, 38)
    row.Icon:SetPoint("LEFT", 0, 0)
    row.Name = W.Text(row, 12, true, m.color)
    row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", 10, -2)
    row.Count = W.Text(row, 16, true)
    row.Count:SetPoint("TOPRIGHT", 0, -2)
    row.Bar = W.ProgressBar(row, 6, m.color)
    row.Bar:SetPoint("BOTTOMLEFT", row.Icon, "BOTTOMRIGHT", 10, 4)
    row.Bar:SetPoint("RIGHT", 0, 0)
    row.key = m.key
    marks.rows[i] = row
  end
  page.Marks = marks

  local recent = W.Card(page, C.panel)
  recent:SetPoint("TOPLEFT", marks, "TOPRIGHT", 10, 0)
  recent:SetPoint("BOTTOMRIGHT", 0, 0)
  local rc = W.Caption(recent, L["LAST_MATCHES"])
  rc:SetPoint("TOPLEFT", 14, -12)
  recent.All = W.Button(recent, L["SEE_ALL"], 80, 22, function() ns.Shell.Show("matches") end)
  recent.All:SetPoint("TOPRIGHT", -10, -8)
  recent.rows = {}
  for i = 1, 6 do
    local row = CreateFrame("Frame", nil, recent)
    row:SetHeight(30)
    row:SetPoint("TOPLEFT", 14, -36 - (i - 1) * 34)
    row:SetPoint("RIGHT", -14, 0)
    row.Result = W.Chip(row, "", C.muted, 20)
    row.Result:SetPoint("LEFT", 0, 0)
    row.Icon = W.Icon(row, 22)
    row.Icon:SetPoint("LEFT", 58, 0)
    row.BG = W.Text(row, 12, true)
    row.BG:SetPoint("LEFT", row.Icon, "RIGHT", 8, 0)
    row.Honor = W.Text(row, 12, true, C.honor, "RIGHT")
    row.Honor:SetPoint("RIGHT", -80, 0)
    row.When = W.Text(row, 11, false, C.muted, "RIGHT")
    row.When:SetPoint("RIGHT", 0, 0)
    recent.rows[i] = row
  end
  recent.Empty = W.Empty(recent, L["NO_MATCHES"])
  recent.Empty:SetPoint("CENTER", 0, -10)
  page.Recent = recent
end

local function ResultChip(chip, result)
  if result == "win" then
    chip:Set(L["WIN"], C.win)
  elseif result == "loss" then
    chip:Set(L["LOSS"], C.loss)
  else
    chip:Set(L["LEFT_MATCH"], C.muted)
  end
end
ns.ResultChip = ResultChip

local function Refresh(page)
  local info = ns.Rank.Info()
  local faction = ns.Compat.Faction()
  local r = page.Rank
  r.Badge:SetIcon(ns.Ranks.Icon(info.rank), true)
  r.Title:SetText(info.rank > 0 and (string.format(L["RANK_N"], info.rank) .. "  " .. W.Hex(C.accent) .. ns.Ranks.Title(info.rank, faction) .. "|r") or L["RANK_NONE"])
  r.Sub:SetText(string.format(L[info.exact and "RP_TOTAL_EXACT" or "RP_TOTAL_LINE"], Util.Number(info.rp), Util.Number(info.rpMax)))
  if info.nextRank then
    r.Bar:SetValue(info.progress)
    r.BarText:SetText(math.floor(info.progress * 100 + 0.5) .. "%")
    r.Next:SetText(string.format(L["RP_NEXT_LINE"], Util.Number(info.rpLeft), info.nextRank,
      ns.Ranks.Title(info.nextRank, faction), info.winsLeft))
  else
    r.Bar:SetValue(1)
    r.BarText:SetText("MAX")
    r.Next:SetText(L["RANK_MAXED"])
  end

  local k = ns.Kills.Summary()
  page.Kills.Count:SetText(Util.Number(k.total))
  page.Kills.Sub:SetText(string.format(L["KILLS_SUB"], Util.Number(k.today), Util.Number(k.kb)))

  local honor = ns.Currency.HonorSummary()
  local cards = page.Cards
  local honorColor = honor.have >= honor.cap and C.warning or C.honor
  cards.honor:Set(Util.Number(honor.have), string.format(L["HONOR_CARD_SUB"], Util.Number(honor.cap), Util.Number(honor.earned)), honorColor)
  local s = ns.Matches.Summary()
  cards.winrate:Set(s.winRate .. "%", string.format(L["WLL_LINE"], s.wins, s.losses, s.left), s.winRate >= 50 and C.win or C.loss)
  cards.matches:Set(Util.Number(s.matches), string.format(L["HONOR_PER_MATCH"], Util.Number(s.honorPerMatch)))
  local p = ns.Purchases.Summary()
  cards.invested:Set(Util.Number(p.honorOwned), string.format(L["INVESTED_SUB"], Util.Number(p.honorAll)), C.honor)

  for _, row in ipairs(page.Marks.rows) do
    local m = ns.Currency.MarkSummary(row.key)
    row.Icon:SetIcon(ns.Marks.Icon(row.key))
    row.Name:SetText(ns.Marks.Name(row.key))
    row.Count:SetText(m.have .. W.Hex(C.muted) .. " / " .. m.cap .. "|r")
    row.Count:SetTextColor((m.have >= m.cap and C.warning or C.text)[1], (m.have >= m.cap and C.warning or C.text)[2], (m.have >= m.cap and C.warning or C.text)[3])
    row.Bar:SetValue(m.have / m.cap)
  end

  local list = ns.Matches.List()
  for i, row in ipairs(page.Recent.rows) do
    local match = list[i]
    if match then
      ResultChip(row.Result, match.result)
      row.Icon:SetIcon(ns.Marks.Icon(match.bg))
      row.BG:SetText(ns.Marks.Name(match.bg))
      row.Honor:SetText((match.honor or 0) > 0 and ("+" .. Util.Number(match.honor) .. " " .. Util.Icon(ns.Currency.HonorIcon(), 12)) or "")
      row.When:SetText(Util.Ago(match.at))
      row:Show()
    else
      row:Hide()
    end
  end
  page.Recent.Empty:SetShown(#list == 0)
end

ns.Shell.Register({
  id = "overview",
  label = L["NAV_OVERVIEW"],
  sub = L["NAV_OVERVIEW_SUB"],
  icon = "Interface\\Icons\\INV_Misc_Map_01",
  build = Build,
  refresh = Refresh,
})
