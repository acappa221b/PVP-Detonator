-- PvP Detonator: the battleground timers on the screen (Track/BGTimers.lua finds them).
--
-- A small panel, shown only in battlegrounds: one thin bar per timer, blue when the Alliance takes
-- the base, red when the Horde does. No box and no title until the mouse is over it.
--   Drag it: move.   Drag the corner: sideways = longer bars, up and down = thicker bars.
--   Right click: menu (lock, reset, turn off).
-- Each battleground keeps its own place and size. "/pvpd timers" opens the setup: sample bars, and
-- arrows to pick the battleground, so you can place every panel without being in a match.
local _, ns = ...

local Panel = {}
ns.TimerPanel = Panel

local L = ns.L
local W = ns.Widgets
local C = W.COLORS
local T = ns.BGTimers

local HEADER, GAP, PAD = 16, 2, 4
Panel.WIDTH, Panel.ROW = 170, 16 -- the first size
local MIN_W, MAX_W, MIN_ROW, MAX_ROW = 100, 420, 11, 34
local COLOR = { Alliance = { 0.22, 0.48, 0.95 }, Horde = { 0.86, 0.2, 0.18 } }
local NEUTRAL = { 0.62, 0.5, 0.26 }

local frame
local setup          -- the battleground shown in the setup, or nil
local shownKey       -- whose place and size the panel has now

---------------------------------------------------------------- place and size, per battleground
local function Layout(key)
  local all = ns.DB.Config("timerPanels")
  if type(all) ~= "table" then
    all = {}
    ns.DB.SetConfig("timerPanels", all)
  end
  all[key] = all[key] or {}
  return all[key]
end

local function Locked()
  return ns.DB.Config("timersLocked") == true and not setup
end

local function Place()
  local layout = Layout(shownKey)
  frame:ClearAllPoints()
  if layout.x and layout.y then
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", layout.x, layout.y)
  else
    frame:SetPoint("TOPLEFT", UIParent, "LEFT", 24, 80)
  end
  frame:SetWidth(layout.width or Panel.WIDTH)
end

local function SavePlace()
  local x, y = frame:GetLeft(), frame:GetTop()
  if x and y then
    -- Always from the top left corner: new bars go down and the panel does not jump.
    local layout = Layout(shownKey)
    layout.x, layout.y = x, y
    Place()
  end
end

---------------------------------------------------------------- bars
local function Clock(seconds)
  seconds = math.ceil(seconds)
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function Bar(i)
  local bar = frame.bars[i]
  if bar then
    return bar
  end
  bar = CreateFrame("Frame", nil, frame)
  bar.Back = bar:CreateTexture(nil, "BACKGROUND")
  bar.Back:SetAllPoints()
  bar.Back:SetColorTexture(0, 0, 0, 0.45)
  bar.Fill = bar:CreateTexture(nil, "ARTWORK")
  bar.Fill:SetPoint("TOPLEFT")
  bar.Fill:SetPoint("BOTTOMLEFT")
  bar.Fill:SetColorTexture(1, 1, 1, 1)
  bar.Time = W.Text(bar, 11, true, C.text, "RIGHT")
  bar.Time:SetPoint("RIGHT", -4, 0)
  bar.Label = W.Text(bar, 11, false, C.text)
  bar.Label:SetPoint("LEFT", 4, 0)
  bar.Label:SetPoint("RIGHT", bar.Time, "LEFT", -4, 0)
  bar.Label:SetWordWrap(false)
  for _, text in ipairs({ bar.Time, bar.Label }) do
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
  end
  frame.bars[i] = bar
  return bar
end

local function SetFont(text, size, bold, color)
  text:SetFontObject(_G[W.Font(size, bold)])
  text:SetTextColor(color[1], color[2], color[3])
end

-- Sample bars for the setup.
local function Samples(key)
  local now = T.CAPTURE[key]
  local list = {}
  if now then
    list[1] = { label = L["TIMER_SAMPLE_BASE"] .. " 1", team = "Horde", left = now * 0.35, duration = now }
    list[2] = { label = L["TIMER_SAMPLE_BASE"] .. " 2", team = "Alliance", left = now * 0.8, duration = now }
  end
  if T.FLAG[key] then
    list[#list + 1] = { label = L["TIMER_FLAG"], left = T.FLAG[key] * 0.6, duration = T.FLAG[key] }
  end
  return list
end

local function Draw()
  local list = setup and Samples(setup) or T.List()
  local layout = Layout(shownKey)
  local width, rowH = layout.width or Panel.WIDTH, layout.row or Panel.ROW
  local size = math.max(8, math.floor(rowH * 0.68))
  local inner = width - PAD * 2
  for i, t in ipairs(list) do
    local bar = Bar(i)
    local left = t.left or T.Left(t)
    if bar.rowH ~= rowH or bar.width ~= width then
      bar.rowH, bar.width = rowH, width
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", PAD, -HEADER - (i - 1) * (rowH + GAP))
      bar:SetSize(inner, rowH)
      SetFont(bar.Label, size, false, C.text)
      SetFont(bar.Time, size, true, C.text)
      bar.hot = nil
    end
    local color = COLOR[t.team] or NEUTRAL
    bar.Fill:SetVertexColor(color[1], color[2], color[3], t.unknown and 0.3 or 0.75)
    bar.Fill:SetWidth(math.max(0.01, inner * (t.unknown and 1 or math.min(1, left / t.duration))))
    bar.Label:SetText(t.label)
    bar.Time:SetText(t.unknown and "?" or Clock(left))
    -- The last 10 seconds: an orange clock.
    local hot = not t.unknown and left <= 10
    if bar.hot ~= hot then
      bar.hot = hot
      local ink = hot and C.accentHover or C.text
      bar.Time:SetTextColor(ink[1], ink[2], ink[3])
    end
    bar:Show()
  end
  for i = #list + 1, #frame.bars do
    frame.bars[i]:Hide()
  end
  frame:SetHeight(HEADER + #list * (rowH + GAP) + PAD)

  -- The box, the title and the corner: only under the mouse or in the setup.
  local over = setup ~= nil or frame.sizing or (not Locked() and frame:IsMouseOver()) or false
  frame.Box:SetShown(over)
  frame.Grip:SetShown(over and not Locked())
  -- With no timer yet, a faint name shows where the panel is (not when locked).
  frame.Title:SetAlpha(over and 1 or (#list == 0 and not Locked() and 0.35) or 0)
end

---------------------------------------------------------------- the frame
local function Menu()
  local items = {
    { label = ns.DB.Config("timersLocked") and L["TIMER_UNLOCK"] or L["TIMER_LOCK"], onClick = function()
      ns.DB.SetConfig("timersLocked", not ns.DB.Config("timersLocked"))
      if ns.DB.Config("timersLocked") then
        ns.Util.Print(L["TIMER_LOCKED_MSG"])
      end
      Panel.Update()
    end },
    { label = L["TIMER_RESET"], onClick = function()
      ns.DB.Config("timerPanels")[shownKey] = nil
      Place()
      Draw()
    end },
    { label = L["TIMER_OFF"], onClick = function()
      setup = nil
      ns.DB.SetConfig("bgTimers", false)
      ns.Util.Print(L["TIMER_OFF_MSG"])
      Panel.Update()
    end },
  }
  if setup then
    items[#items + 1] = { label = L["TIMER_DONE"], onClick = Panel.CloseSetup }
  else
    items[#items + 1] = { label = L["TIMER_SETUP"], onClick = Panel.OpenSetup }
  end
  W.PopupMenu(frame, items)
end

local function Small(text, onClick)
  local b = CreateFrame("Button", nil, frame)
  b:SetSize(16, HEADER)
  b.Label = W.Text(b, 12, true, C.accent, "CENTER")
  b.Label:SetPoint("CENTER")
  b.Label:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function StopSizing()
  frame.sizing = nil
  frame.Grip:SetScript("OnUpdate", nil)
end

local function StartSizing()
  SavePlace()
  local scale = frame:GetEffectiveScale()
  local startX, startY = GetCursorPosition()
  local layout = Layout(shownKey)
  local width, row = layout.width or Panel.WIDTH, layout.row or Panel.ROW
  local rows = math.max(1, setup and #Samples(setup) or #T.List())
  frame.sizing = true
  frame.Grip:SetScript("OnUpdate", function()
    local x, y = GetCursorPosition()
    Panel.SetSize(shownKey, width + (x - startX) / scale, row + (startY - y) / scale / rows)
  end)
end

local function Build()
  frame = CreateFrame("Frame", "PVPDetonatorTimers", UIParent)
  frame.bars = {}
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:Hide()

  frame.Box = CreateFrame("Frame", nil, frame)
  frame.Box:SetAllPoints()
  frame.Box:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
  local ground = C.ground
  W.Flat(frame.Box, { ground[1], ground[2], ground[3], 0.75 }, { C.border[1], C.border[2], C.border[3], 0.8 })

  frame.Title = W.Text(frame, 9, true, C.muted, "CENTER")
  frame.Title:SetPoint("TOPLEFT", 18, -4)
  frame.Title:SetPoint("RIGHT", -34, 0)
  frame.Title:SetWordWrap(false)
  frame.Prev = Small("<", function() Panel.Step(-1) end)
  frame.Prev:SetPoint("TOPLEFT", 2, 0)
  frame.Next = Small(">", function() Panel.Step(1) end)
  frame.Next:SetPoint("TOPRIGHT", -18, 0)
  frame.Close = Small("x", function() Panel.CloseSetup() end)
  frame.Close:SetPoint("TOPRIGHT", -2, 0)

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", 0, 0)
  grip:SetFrameLevel(frame:GetFrameLevel() + 5)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown", StartSizing)
  grip:SetScript("OnMouseUp", StopSizing)
  frame.Grip = grip

  frame:SetScript("OnDragStart", function(self)
    if not Locked() then
      self:StartMoving()
    end
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePlace()
  end)
  frame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      Menu()
    end
  end)
  frame:SetScript("OnHide", function(self)
    self:StopMovingOrSizing()
    StopSizing()
  end)
  -- 10 times a second, and only while it shows.
  local wait = 0
  frame:SetScript("OnUpdate", function(_, delta)
    wait = wait + (delta or 0)
    if wait >= 0.1 then
      wait = 0
      Draw()
    end
  end)
end

---------------------------------------------------------------- show, hide, setup
function Panel.SetSize(key, width, row)
  local layout = Layout(key)
  layout.width = math.floor(ns.Util.Clamp(width, MIN_W, MAX_W) + 0.5)
  layout.row = math.floor(ns.Util.Clamp(row, MIN_ROW, MAX_ROW) + 0.5)
  if frame and key == shownKey then
    frame:SetWidth(layout.width)
    Draw()
  end
end

function Panel.Update()
  local key = setup or (ns.DB.Config("bgTimers") ~= false and T.Key()) or nil
  if not key then
    if frame then
      frame:Hide()
    end
    return
  end
  if not frame then
    Build()
  end
  if shownKey ~= key then
    if frame:IsShown() then
      frame:StopMovingOrSizing()
    end
    StopSizing()
    shownKey = key
    Place()
  end
  frame.Title:SetText(key == "other" and L["TIMER_TITLE"] or ns.Marks.Name(key))
  frame.Prev:SetShown(setup ~= nil)
  frame.Next:SetShown(setup ~= nil)
  frame.Close:SetShown(setup ~= nil)
  -- Locked: the clicks go through to the game.
  frame:EnableMouse(not Locked())
  frame:Show()
  Draw()
end

function Panel.OpenSetup()
  ns.DB.SetConfig("bgTimers", true)
  local key = T.Key()
  setup = ns.Marks.BY_KEY[key] and key or ns.Marks.LIST[1].key
  Panel.Update()
  ns.Util.Print(L["TIMER_SETUP_MSG"])
end

function Panel.CloseSetup()
  setup = nil
  Panel.Update()
end

function Panel.ToggleSetup()
  if setup then
    Panel.CloseSetup()
  else
    Panel.OpenSetup()
  end
end

-- The next or the previous battleground in the setup.
function Panel.Step(by)
  local list = ns.Marks.LIST
  for i, m in ipairs(list) do
    if m.key == setup then
      setup = list[(i - 1 + by) % #list + 1].key
      break
    end
  end
  Panel.Update()
end

-- For the tests.
function Panel.Frame()
  return frame, shownKey, setup
end

ns.Events.On("BGTimersChanged", Panel.Update)
ns.Events.On("Ready", Panel.Update)
