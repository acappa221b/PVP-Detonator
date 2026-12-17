-- PvP Detonator: the rank map. All 14 ranks on one road: the badge, the title of your faction, the RP
-- you need from zero, and what each rank unlocks. Ranks you have are lit, the next one glows orange,
-- and a marker shows where you are on the road. Click a rank to see its rewards on the right.
local _, ns = ...

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local Util = ns.Util
local Ranks = ns.Ranks

local picked -- the rank shown in the detail panel

-- One step of the ladder: badge, rank, title, RP from zero, what it unlocks, state.
local function Step(parent, rank, height)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(height)
  row.Bg = row:CreateTexture(nil, "BACKGROUND")
  row.Bg:SetAllPoints()
  row.Bg:SetColorTexture(1, 1, 1, 0)
  row.Badge = row:CreateTexture(nil, "ARTWORK")
  row.Badge:SetSize(height - 6, height - 6)
  row.Badge:SetPoint("LEFT", 8, 0)
  row.Badge:SetTexture(Ranks.Icon(rank))
  row.Number = W.Text(row, 12, true, C.text, "RIGHT")
  row.Number:SetPoint("LEFT", 38, 0)
  row.Number:SetWidth(20)
  row.Title = W.Text(row, 12, true)
  row.Title:SetPoint("LEFT", 66, 0)
  row.Title:SetWidth(128)
  row.Title:SetWordWrap(false)
  row.RP = W.Text(row, 11, true, C.muted, "RIGHT")
  row.RP:SetPoint("LEFT", 194, 0)
  row.RP:SetWidth(72)
  row.Unlock = W.Text(row, 11, false, C.honor)
  row.Unlock:SetPoint("LEFT", 280, 0)
  row.Unlock:SetPoint("RIGHT", -70, 0)
  row.Unlock:SetWordWrap(false)
  row.State = W.Text(row, 10, true, C.muted, "RIGHT")
  row.State:SetPoint("RIGHT", -8, 0)
  row.rank = rank
  row:SetScript("OnClick", function(self)
    picked = self.rank
    ns.Shell.RefreshCurrent()
  end)
  row:SetScript("OnEnter", function(self)
    self.hover = true
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local r = Ranks.LIST[self.rank]
    GameTooltip:SetText(string.format(L["RANK_N"], self.rank) .. ": " .. Ranks.Title(self.rank, ns.Compat.Faction()), 1, 1, 1)
    GameTooltip:AddLine(string.format(L["RP_NEEDED_LINE"], Util.Number(r.rpTotal), Util.Number(r.rpCost)), nil, nil, nil, true)
    GameTooltip:AddLine(L[r.unlock], 1, 0.82, 0.3, true)
    GameTooltip:Show()
    ns.Shell.RefreshCurrent()
  end)
  row:SetScript("OnLeave", function(self)
    self.hover = nil
    GameTooltip:Hide()
    ns.Shell.RefreshCurrent()
  end)
  return row
end

local function Build(page)
  -- Top: where you are.
  local top = W.Card(page, C.panel)
  top:SetPoint("TOPLEFT", 0, 0)
  top:SetPoint("RIGHT", 0, 0)
  top:SetHeight(84)
  top.Badge = W.Icon(top, 56)
  top.Badge:SetPoint("LEFT", 16, 0)
  top.Title = W.Text(top, 18, true)
  top.Title:SetPoint("TOPLEFT", top.Badge, "TOPRIGHT", 14, -2)
  top.Sub = W.Text(top, 11, false, C.muted)
  top.Sub:SetPoint("TOPLEFT", top.Title, "BOTTOMLEFT", 0, -4)
  top.Bar = W.ProgressBar(top, 10)
  top.Bar:SetPoint("TOPLEFT", top.Sub, "BOTTOMLEFT", 0, -8)
  top.Bar:SetPoint("RIGHT", -230, 0)
  local stats = {}
  for i, key in ipairs({ "RP_NOW", "RP_LEFT", "WINS_LEFT" }) do
    local caption = W.Caption(top, L[key])
    caption:SetPoint("TOPRIGHT", -16 - (3 - i) * 72, -18)
    caption:SetJustifyH("RIGHT")
    local value = W.Text(top, 16, true, C.text, "RIGHT")
    value:SetPoint("TOPRIGHT", caption, "BOTTOMRIGHT", 0, -4)
    stats[key] = value
  end
  top.Stats = stats
  page.Top = top

  -- The road: a ladder, Rank 1 at the top, Rank 14 at the bottom. Read it top to bottom.
  local road = W.Card(page, C.panel)
  road:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12)
  road:SetPoint("RIGHT", -270, 0)
  road:SetPoint("BOTTOM", 0, 0)
  local caption = W.Caption(road, L["RANK_ROAD"])
  caption:SetPoint("TOPLEFT", 14, -10)
  W.Tooltip(road, L["RANK_ROAD"], L["RANK_LEGEND"])
  -- Column titles.
  local heads = { { L["COL_RANK"], 66 }, { "RP", 194, 72, "RIGHT" }, { L["UNLOCKS"], 280 } }
  for _, h in ipairs(heads) do
    local fs = W.Caption(road, h[1])
    fs:SetPoint("TOPLEFT", 8 + h[2], -26)
    if h[3] then
      fs:SetWidth(h[3])
      fs:SetJustifyH(h[4])
    end
  end
  local roadH = ns.Shell.CONTENT_H - 84 - 12
  local rowH = math.min(30, math.floor((roadH - 44) / Ranks.MAX))
  road.rows = {}
  road.links = {}
  for rank = 1, Ranks.MAX do
    local row = Step(road, rank, rowH)
    row:SetPoint("TOPLEFT", 6, -40 - (rank - 1) * rowH)
    row:SetPoint("RIGHT", -6, 0)
    road.rows[rank] = row
  end
  -- The line of the ladder, behind the badges: green up to your rank.
  for rank = 1, Ranks.MAX - 1 do
    local link = road:CreateTexture(nil, "BORDER")
    link:SetWidth(3)
    link:SetPoint("TOP", road.rows[rank].Badge, "BOTTOM", 0, 1)
    link:SetPoint("BOTTOM", road.rows[rank + 1].Badge, "TOP", 0, -1)
    link:SetColorTexture(1, 1, 1, 1)
    road.links[rank] = link
  end
  page.Road = road

  -- Detail panel (right).
  local detail = W.Card(page, C.panel)
  detail:SetPoint("TOPLEFT", road, "TOPRIGHT", 10, 0)
  detail:SetPoint("BOTTOMRIGHT", 0, 0)
  detail.Badge = W.Icon(detail, 48)
  detail.Badge:SetPoint("TOPLEFT", 14, -14)
  detail.Title = W.Text(detail, 15, true)
  detail.Title:SetPoint("TOPLEFT", detail.Badge, "TOPRIGHT", 10, -2)
  detail.Title:SetPoint("RIGHT", -10, 0)
  detail.Sub = W.Text(detail, 11, false, C.accent)
  detail.Sub:SetPoint("TOPLEFT", detail.Title, "BOTTOMLEFT", 0, -3)
  detail.State = W.Chip(detail, "", C.muted, 18)
  detail.State:SetPoint("TOPLEFT", detail.Sub, "BOTTOMLEFT", 0, -6)
  detail.RP = W.Text(detail, 11, false, C.text)
  detail.RP:SetPoint("TOPLEFT", 14, -92)
  detail.RP:SetPoint("RIGHT", -14, 0)
  detail.RP:SetJustifyV("TOP")
  local uc = W.Caption(detail, L["UNLOCKS"])
  uc:SetPoint("TOPLEFT", 14, -140)
  detail.Unlock = W.Text(detail, 12, true, C.honor)
  detail.Unlock:SetPoint("TOPLEFT", uc, "BOTTOMLEFT", 0, -5)
  detail.Unlock:SetPoint("RIGHT", -14, 0)
  detail.slots = {}
  for i = 1, 8 do
    local slot = W.ItemSlot(detail, 36)
    slot:SetPoint("TOPLEFT", 14 + ((i - 1) % 5) * 42, -200 - math.floor((i - 1) / 5) * 42)
    slot:SetScript("OnClick", function(self)
      if self.itemID then
        ns.GearTracker.Toggle(self.itemID)
      end
    end)
    detail.slots[i] = slot
  end
  detail.Hint = W.Text(detail, 10, false, C.muted)
  detail.Hint:SetPoint("BOTTOMLEFT", 14, 12)
  detail.Hint:SetPoint("RIGHT", -14, 0)
  detail.Hint:SetText(L["RANK_ITEM_HINT"])
  page.Detail = detail
end

local function Refresh(page)
  local info = ns.Rank.Info()
  local faction = ns.Compat.Faction()
  local top = page.Top
  top.Badge:SetIcon(Ranks.Icon(info.rank), true)
  top.Title:SetText(info.rank > 0 and (string.format(L["RANK_N"], info.rank) .. "  " .. W.Hex(C.accent) .. Ranks.Title(info.rank, faction) .. "|r") or L["RANK_NONE"])
  local sub = info.nextRank and string.format(L["RANK_TO_NEXT"], info.nextRank, Ranks.Title(info.nextRank, faction), math.floor(info.progress * 100 + 0.5)) or L["RANK_MAXED"]
  if info.rpCap then
    sub = sub .. "   " .. W.Hex(C.muted) .. string.format(L["RP_CAP_LINE"], Util.Number(info.rpCap), Util.Number(info.capWeek or 0)) .. "|r"
  elseif not info.exact then
    sub = sub .. "   " .. W.Hex(C.muted) .. L["RANK_OPEN_PVP"] .. "|r"
  end
  top.Sub:SetText(sub)
  top.Bar:SetValue(info.nextRank and info.progress or 1)
  top.Stats.RP_NOW:SetText(Util.Number(info.rp))
  top.Stats.RP_LEFT:SetText(Util.Number(info.rpLeft))
  top.Stats.WINS_LEFT:SetText(info.nextRank and ("~" .. info.winsLeft) or "-")

  local road = page.Road
  local show = picked or info.nextRank or Ranks.MAX
  for rank, row in ipairs(road.rows) do
    local r = Ranks.LIST[rank]
    local reached = rank <= info.rank
    local isNext = rank == info.nextRank
    row.Badge:SetDesaturated(not reached and not isNext)
    row.Badge:SetAlpha((reached or isNext) and 1 or 0.5)
    local ink = reached and C.win or (isNext and C.accent or C.text)
    row.Number:SetText(rank)
    row.Number:SetTextColor(ink[1], ink[2], ink[3])
    row.Title:SetText(Ranks.Title(rank, faction))
    row.Title:SetTextColor(ink[1], ink[2], ink[3], (reached or isNext) and 1 or 0.6)
    row.RP:SetText(Util.Number(r.rpTotal))
    row.Unlock:SetText(L[r.unlock])
    row.Unlock:SetAlpha((reached or isNext) and 1 or 0.6)
    if reached then
      row.State:SetText(L["REACHED"])
      row.State:SetTextColor(C.win[1], C.win[2], C.win[3])
    elseif isNext then
      row.State:SetText(string.format(L["RP_LEFT_SHORT"], Util.Number(info.rpLeft)))
      row.State:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
    else
      row.State:SetText("")
    end
    if rank == show then
      row.Bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.14)
    elseif row.hover then
      row.Bg:SetColorTexture(1, 1, 1, 0.05)
    elseif isNext then
      row.Bg:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.06)
    else
      row.Bg:SetColorTexture(1, 1, 1, 0)
    end
  end
  for rank, link in ipairs(road.links) do
    local color = rank < info.rank and C.win or C.border
    link:SetColorTexture(color[1], color[2], color[3], 1)
  end

  local r = Ranks.LIST[show]
  local d = page.Detail
  d.Badge:SetIcon(Ranks.Icon(show), true)
  d.Title:SetText(Ranks.Title(show, faction))
  d.Sub:SetText(string.format(L["RANK_N"], show))
  if show <= info.rank then
    d.State:Set(L["REACHED"], C.win)
  elseif show == info.nextRank then
    d.State:Set(L["NEXT"], C.accent)
  else
    d.State:Set(L["LOCKED"], C.muted)
  end
  local left = math.max(0, r.rpTotal - info.rp)
  d.RP:SetText(string.format(L["RP_DETAIL"], Util.Number(r.rpTotal), Util.Number(r.rpCost),
    left > 0 and Util.Number(left) or "0", left > 0 and math.ceil(left / Ranks.RP_WIN) or 0))
  d.Unlock:SetText(L[r.unlock])
  local items = {}
  for _, item in ipairs(ns.Gear.LIST) do
    if item.rank == show and (not item.faction or item.faction == faction)
      and ns.Gear.CanUse(item.id, nil, faction) ~= false then
      items[#items + 1] = item.id
    end
  end
  for i, slot in ipairs(d.slots) do
    local id = items[i]
    if id then
      local state = ns.GearTracker.State(id)
      if not state and show > info.rank then
        state = "locked"
      end
      slot:SetItem(id, state)
      slot:Show()
    else
      slot:Hide()
    end
  end
end

ns.Shell.Register({
  id = "rank",
  label = L["NAV_RANK"],
  sub = L["NAV_RANK_SUB"],
  icon = "Interface\\PvPRankBadges\\PvPRank06",
  build = Build,
  refresh = Refresh,
})
