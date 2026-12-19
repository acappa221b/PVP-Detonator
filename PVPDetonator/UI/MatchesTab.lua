-- PvP Detonator: the matches screen. A card for each battleground (wins, losses, honor, marks) and
-- the list of every match, newest first. The cards filter the list.
local _, ns = ...

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local Util = ns.Util

local filter = "all"

-- Columns: { key, width, justify }
local COLUMNS = {
  { key = "COL_RESULT", width = 70 },
  { key = "COL_BG", width = 172 },
  { key = "COL_DATE", width = 92 },
  { key = "COL_TIME", width = 60, justify = "RIGHT" },
  { key = "COL_HONOR", width = 74, justify = "RIGHT" },
  { key = "COL_RP", width = 66, justify = "RIGHT" },
  { key = "COL_MARKS", width = 68, justify = "RIGHT" },
  { key = "COL_KB", width = 50, justify = "RIGHT" },
  { key = "COL_HK", width = 50, justify = "RIGHT" },
  { key = "COL_DEATHS", width = 64, justify = "RIGHT" },
}

local function Place(row, parts)
  local x = 8
  for i, col in ipairs(COLUMNS) do
    local part = parts[i]
    part:ClearAllPoints()
    part:SetPoint("LEFT", x, 0)
    if part.SetWidth and part.GetObjectType and part:GetObjectType() == "FontString" then
      part:SetWidth(col.width - 8)
      part:SetJustifyH(col.justify or "LEFT")
    end
    x = x + col.width
  end
  row.width = x
end

local function CreateRow(list, index)
  local row = W.ListRow(list, index)
  row.Result = W.Chip(row, "", C.muted, 18)
  row.BGBox = CreateFrame("Frame", nil, row)
  row.BGBox:SetSize(164, 20)
  row.Icon = W.Icon(row.BGBox, 18)
  row.Icon:SetPoint("LEFT", 0, 0)
  row.BG = W.Text(row.BGBox, 12, true)
  row.BG:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
  row.Date = W.Text(row, 11, false, C.muted)
  row.Time = W.Text(row, 11, false, C.muted)
  row.Honor = W.Text(row, 12, true, C.honor)
  row.RP = W.Text(row, 12, true, C.accent)
  row.Marks = W.Text(row, 12, true)
  row.KB = W.Text(row, 11, false)
  row.HK = W.Text(row, 11, false)
  row.Deaths = W.Text(row, 11, false)
  Place(row, { row.Result, row.BGBox, row.Date, row.Time, row.Honor, row.RP, row.Marks, row.KB, row.HK, row.Deaths })
  return row
end

local function UpdateRow(row, match)
  ns.ResultChip(row.Result, match.result)
  row.Icon:SetIcon(ns.Marks.Icon(match.bg))
  row.BG:SetText(ns.Marks.Name(match.bg))
  row.Date:SetText(Util.When(match.at))
  local duration = ns.Matches.Duration(match)
  row.Time:SetText(duration and Util.Duration(duration) or "-")
  row.Honor:SetText((match.honor or 0) > 0 and ("+" .. Util.Number(match.honor)) or "0")
  row.RP:SetText(match.rp and (match.rp > 0 and "+" .. Util.Number(match.rp) or "0") or "-")
  local marks = 0
  for _, n in pairs(match.marks or {}) do
    marks = marks + n
  end
  row.Marks:SetText(marks > 0 and ("+" .. marks .. " " .. Util.Icon(ns.Marks.Icon(match.bg), 12)) or "-")
  row.KB:SetText(match.kb or "-")
  row.HK:SetText(match.hk or "-")
  row.Deaths:SetText(match.deaths or "-")
end

local screen -- this screen (for the editor)

local function BGCard(_, m, width)
  local card = CreateFrame("Button", nil, screen)
  card:SetSize(width, 96)
  card.Skin = W.Skin(card, C.raised, C.border, true)
  card.Icon = W.Icon(card, 32)
  card.Icon:SetPoint("TOPLEFT", 10, -10)
  -- The name: up to two lines next to the icon, never out of the card.
  card.Name = W.Text(card, 12, true, m and m.color or C.text)
  card.Name:SetPoint("LEFT", card.Icon, "RIGHT", 8, 0)
  card.Name:SetPoint("RIGHT", -8, 0)
  card.Name:SetHeight(32)
  card.Name:SetJustifyV("MIDDLE")
  card.Name:SetWordWrap(true)
  if card.Name.SetMaxLines then
    card.Name:SetMaxLines(2)
  end
  -- Wins · losses · left (short), and the win rate on the right.
  card.Rate = W.Text(card, 15, true, C.text, "RIGHT")
  card.Rate:SetPoint("TOPRIGHT", -10, -48)
  card.WL = W.Text(card, 11, true, C.text)
  card.WL:SetPoint("TOPLEFT", 10, -50)
  card.WL:SetPoint("RIGHT", card.Rate, "LEFT", -4, 0)
  card.WL:SetWordWrap(false)
  card.Bar = W.ProgressBar(card, 6, C.win)
  card.Bar:SetPoint("BOTTOMLEFT", 12, 26)
  card.Bar:SetPoint("RIGHT", -12, 0)
  card.Bar.Back:SetVertexColor(C.loss[1], C.loss[2], C.loss[3], 0.5)
  card.Info = W.Text(card, 10, false, C.muted)
  card.Info:SetPoint("BOTTOMLEFT", 12, 9)
  card.Info:SetPoint("RIGHT", -10, 0)
  card.Info:SetWordWrap(false)
  card.key = m and m.key or "all"
  card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  card:SetScript("OnClick", function(self, button)
    if button == "RightButton" and self.key ~= "all" then
      screen.Editor:Open(self)
      return
    end
    -- Click: only this battleground. Click it again: every battleground.
    filter = (filter == self.key) and "all" or self.key
    ns.Shell.RefreshCurrent()
  end)
  if m then
    W.Tooltip(card, function() return ns.Marks.Name(card.key) end, L["EDIT_TOTALS_TIP"])
  end
  return card
end

-- Right-click a battleground card: type your real totals (wins, losses, left).
local function Editor(parent)
  local box = W.Card(parent, C.raised)
  box:SetSize(250, 118)
  box:SetFrameStrata("DIALOG")
  box:EnableMouse(true)
  box:Hide()
  box.Title = W.Text(box, 12, true)
  box.Title:SetPoint("TOPLEFT", 12, -10)
  box.Title:SetPoint("RIGHT", -12, 0)
  box.fields = {}
  for i, key in ipairs({ "WINS", "LOSSES", "LEFT_N" }) do
    local caption = W.Caption(box, L[key])
    caption:SetPoint("TOPLEFT", 12 + (i - 1) * 78, -32)
    local edit = W.EditBox(box, 66, 24, "0")
    edit:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -3)
    if edit.SetNumeric then
      edit:SetNumeric(true)
    end
    box.fields[i] = edit
  end
  local save = W.Button(box, L["SAVE"], 90, 24, function()
    local v = {}
    for i, edit in ipairs(box.fields) do
      v[i] = tonumber(edit:GetText()) or 0
    end
    ns.Matches.SetTotals(box.key, v[1], v[2], v[3])
    box:Hide()
    ns.Shell.RefreshCurrent()
  end, "primary")
  save:SetPoint("BOTTOMRIGHT", -12, 10)
  local cancel = W.Button(box, L["CANCEL"], 80, 24, function() box:Hide() end)
  cancel:SetPoint("RIGHT", save, "LEFT", -6, 0)
  function box:Open(card)
    self.key = card.key
    self.Title:SetText(string.format(L["EDIT_TOTALS"], ns.Marks.Name(card.key)))
    local s = ns.Matches.Summary(card.key)
    self.fields[1]:SetText(tostring(s.wins))
    self.fields[2]:SetText(tostring(s.losses))
    self.fields[3]:SetText(tostring(s.left))
    self:ClearAllPoints()
    self:SetPoint("TOP", card, "BOTTOM", 0, -4)
    self:Show()
  end
  return box
end

local function Build(page)
  screen = page
  page.Editor = Editor(page)
  page.cards = {}
  -- Top: the totals of every battleground (wins, losses, left, win rate).
  local totals = W.Card(page, C.panel)
  totals:SetPoint("TOPLEFT", 0, 0)
  totals:SetPoint("RIGHT", 0, 0)
  totals:SetHeight(44)
  totals.parts = {}
  local spec = {
    { "WINS", C.win }, { "LOSSES", C.loss }, { "LEFT_N", C.muted }, { "COL_MATCHES", C.text }, { "WIN_RATE", C.accent },
  }
  local step = math.floor((ns.Shell.CONTENT_W - 24) / #spec)
  for i, s in ipairs(spec) do
    local caption = W.Caption(totals, L[s[1]])
    caption:SetPoint("LEFT", 14 + (i - 1) * step, 0)
    local value = W.Text(totals, 18, true, s[2])
    value:SetPoint("LEFT", caption, "RIGHT", 8, 0)
    totals.parts[i] = value
  end
  page.Totals = totals

  -- The battleground timers' setup (on the page's title line).
  page.Timers = W.Button(page, L["TIMER_TITLE"], 120, 26, function() ns.TimerPanel.ToggleSetup() end)
  page.Timers:SetPoint("BOTTOMRIGHT", page, "TOPRIGHT", 0, 20)
  W.Tooltip(page.Timers, L["TIMER_TITLE"], L["TIMER_TIP"])

  -- One card for each battleground (no "all" card: no card picked = every battleground).
  local width = math.floor((ns.Shell.CONTENT_W - 30) / 4)
  for i, m in ipairs(ns.Marks.LIST) do
    local card = BGCard(page, m, width)
    if i == 1 then
      card:SetPoint("TOPLEFT", totals, "BOTTOMLEFT", 0, -10)
    else
      card:SetPoint("LEFT", page.cards[i - 1], "RIGHT", 10, 0)
    end
    page.cards[i] = card
  end

  local panel = W.Card(page, C.panel)
  panel:SetPoint("TOPLEFT", page.cards[1], "BOTTOMLEFT", 0, -12)
  panel:SetPoint("BOTTOMRIGHT", 0, 0)
  local header = CreateFrame("Frame", nil, panel)
  header:SetPoint("TOPLEFT", 6, -6)
  header:SetPoint("RIGHT", -6, 0)
  header:SetHeight(24)
  local parts = {}
  for i, col in ipairs(COLUMNS) do
    parts[i] = W.Caption(header, L[col.key])
  end
  Place(header, parts)
  local line = W.Divider(panel)
  line:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
  line:SetPoint("RIGHT", -6, 0)

  page.List = W.ScrollList(panel, 28, CreateRow, UpdateRow)
  page.List:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
  page.List:SetPoint("BOTTOMRIGHT", -6, 6)
  page.Empty = W.Empty(panel, L["NO_MATCHES_LONG"])
  page.Empty:SetPoint("CENTER")
  page.Empty:SetWidth(500)
end

local function Refresh(page)
  local all = ns.Matches.Summary()
  local t = page.Totals.parts
  t[1]:SetText(all.wins)
  t[2]:SetText(all.losses)
  t[3]:SetText(all.left)
  t[4]:SetText(all.matches)
  t[5]:SetText(all.wins + all.losses > 0 and (all.winRate .. "%") or "-")
  for _, card in ipairs(page.cards) do
    local key = card.key
    local s = ns.Matches.Summary(key)
    card.Icon:SetIcon(ns.Marks.Icon(key))
    card.Name:SetText(ns.Marks.Name(key))
    card.WL:SetText(W.Hex(C.win) .. string.format(L["W_SHORT"], s.wins) .. "|r" .. W.Hex(C.muted) .. " · |r" ..
      W.Hex(C.loss) .. string.format(L["L_SHORT"], s.losses) .. "|r" .. W.Hex(C.muted) .. " · " ..
      string.format(L["LEFT_SHORT"], s.left) .. "|r")
    card.Rate:SetText(s.wins + s.losses > 0 and (s.winRate .. "%") or "-")
    local rateColor = s.winRate >= 50 and C.win or C.loss
    card.Rate:SetTextColor(rateColor[1], rateColor[2], rateColor[3])
    card.Bar:SetValue(s.wins + s.losses > 0 and s.wins / (s.wins + s.losses) or 0)
    card.Info:SetText(Util.Icon(ns.Currency.HonorIcon(), 11) .. " " .. Util.Number(s.honor) .. "   " ..
      Util.Icon(ns.Marks.Icon(key), 11) .. " " .. s.marks)
    local picked = card.key == filter
    card.Skin:SetColors(picked and C.accentSoft or C.raised, picked and C.accent or C.border)
  end
  local rows = {}
  for _, match in ipairs(ns.Matches.List()) do
    if filter == "all" or match.bg == filter then
      rows[#rows + 1] = match
    end
  end
  page.List:SetData(rows)
  page.Empty:SetShown(#rows == 0)
end

ns.Shell.Register({
  id = "matches",
  label = L["NAV_MATCHES"],
  sub = L["NAV_MATCHES_SUB"],
  icon = "Interface\\Icons\\INV_Sword_27",
  build = Build,
  refresh = Refresh,
})
