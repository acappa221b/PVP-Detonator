-- PvP Detonator: the parts of our windows. The same look as Auction Detonator (its "classic" theme:
-- deep blue-black, orange accent, the Inter font, rounded buttons and boxes), but our own code:
-- the two addons never need each other.
local _, ns = ...

local W = {}
ns.Widgets = W

local MEDIA = "Interface\\AddOns\\PVPDetonator\\Media\\"
W.FONT = MEDIA .. "Fonts\\Inter-Medium.ttf"
W.FONT_BOLD = MEDIA .. "Fonts\\Inter-SemiBold.ttf"
W.ROUND = MEDIA .. "Round"
W.ROUND_EDGE = MEDIA .. "RoundEdge"

W.COLORS = {
  ground = { 0.039, 0.059, 0.082 },   -- #0a0f15 window
  bar = { 0.067, 0.094, 0.125 },      -- #111820 header
  sidebar = { 0.059, 0.082, 0.114 },  -- #0f151d menu on the left
  panel = { 0.075, 0.106, 0.145 },    -- #131b25 panels
  raised = { 0.094, 0.129, 0.173 },   -- #18212c a card on a panel
  border = { 0.161, 0.208, 0.267 },   -- #293544
  button = { 0.094, 0.129, 0.173 },
  buttonHover = { 0.125, 0.169, 0.22 },
  buttonBorder = { 0.18, 0.231, 0.298 },
  buttonBorderHover = { 0.263, 0.329, 0.412 },
  rowHover = { 1, 1, 1, 0.05 },
  rowSelected = { 0.969, 0.647, 0.165, 0.16 },
  rowStripe = { 1, 1, 1, 0.022 },
  accent = { 0.969, 0.647, 0.165 },   -- #f7a52a
  accentHover = { 1, 0.722, 0.282 },
  accentSoft = { 0.212, 0.157, 0.071 },
  accentText = { 0.102, 0.071, 0.024 },
  text = { 0.918, 0.941, 0.969 },     -- #eaf0f7
  muted = { 0.549, 0.604, 0.671 },    -- #8c9aab
  win = { 0.278, 0.824, 0.627 },      -- #47d2a0
  loss = { 0.945, 0.471, 0.486 },     -- #f1787c
  info = { 0.49, 0.714, 0.937 },      -- #7db6ef
  warning = { 0.957, 0.682, 0.388 },  -- #f4ae63
  honor = { 0.996, 0.82, 0.35 },      -- the Honor number
  alliance = { 0.35, 0.6, 1.0 },
  horde = { 0.95, 0.3, 0.25 },
  epic = { 0.64, 0.21, 0.93 },
}
local C = W.COLORS

W.Hex = ns.Util.Hex

---------------------------------------------------------------- fonts
local fonts = {}

-- A font object of the Inter font at `size` (the game's font when Inter cannot load).
function W.Font(size, bold)
  size = size or 12
  local key = (bold and "B" or "M") .. size
  if fonts[key] then
    return fonts[key]
  end
  local name = "PVPDetonatorFont" .. key
  local font = CreateFont(name)
  local ok = pcall(font.SetFont, font, bold and W.FONT_BOLD or W.FONT, size, "")
  if not ok or not font:GetFont() then
    font:SetFontObject(GameFontHighlight)
  end
  font:SetTextColor(C.text[1], C.text[2], C.text[3])
  fonts[key] = name
  return name
end

-- A text. color: a color table (default: text).
function W.Text(parent, size, bold, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", W.Font(size, bold))
  color = color or C.text
  fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

-- A small grey title over a part ("HONOR", "LAST MATCHES").
function W.Caption(parent, text)
  local fs = W.Text(parent, 10, true, C.muted)
  fs:SetText(text and text:upper() or "")
  return fs
end

---------------------------------------------------------------- skins (fill + outline)
local function Slice(texture, file)
  if not texture.SetTextureSliceMargins then
    return false
  end
  texture:SetTexture(file)
  texture:SetTextureSliceMargins(8, 8, 8, 8)
  if texture.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
    texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  end
  return true
end

local Skin = {}
Skin.__index = Skin

function Skin:SetColors(fill, edge)
  self.bg:SetVertexColor(fill[1], fill[2], fill[3], fill[4] or 1)
  for _, line in ipairs(self.edges) do
    line:SetVertexColor(edge[1], edge[2], edge[3], edge[4] or 1)
  end
end

-- rounded: buttons, cards, chips. Square: the window, bars, panels.
function W.Skin(frame, fill, edge, rounded)
  local skin = setmetatable({ edges = {} }, Skin)
  local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
  bg:SetAllPoints()
  local round = rounded and Slice(bg, W.ROUND)
  if not round then
    bg:SetColorTexture(1, 1, 1)
  end
  skin.bg = bg
  if round then
    local line = frame:CreateTexture(nil, "BORDER")
    line:SetAllPoints()
    Slice(line, W.ROUND_EDGE)
    skin.edges[1] = line
  else
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
      local line = frame:CreateTexture(nil, "BORDER")
      line:SetColorTexture(1, 1, 1)
      if side == "TOP" or side == "BOTTOM" then
        line:SetPoint(side .. "LEFT")
        line:SetPoint(side .. "RIGHT")
        line:SetHeight(1)
      else
        line:SetPoint("TOP" .. side)
        line:SetPoint("BOTTOM" .. side)
        line:SetWidth(1)
      end
      skin.edges[#skin.edges + 1] = line
    end
  end
  skin:SetColors(fill or C.panel, edge or C.border)
  return skin
end

function W.Flat(frame, fill, edge)
  return W.Skin(frame, fill, edge, false)
end

-- A card: a rounded box on a panel.
function W.Card(parent, fill)
  local card = CreateFrame("Frame", nil, parent)
  card.Skin = W.Skin(card, fill or C.panel, C.border, true)
  return card
end

function W.Divider(parent)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
  line:SetHeight(1)
  return line
end

---------------------------------------------------------------- tooltips
-- body may be a function (made when shown).
function W.Tooltip(frame, title, body)
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(type(title) == "function" and title() or title, 1, 1, 1)
    local text = type(body) == "function" and body() or body
    if text and text ~= "" then
      GameTooltip:AddLine(text, nil, nil, nil, true)
    end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

-- The game's item tooltip (with every line other addons add: AtlasLoot sources, BiS notes...).
function W.ShowItemTooltip(owner, itemID, anchor)
  if not itemID then
    return
  end
  GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  if GameTooltip.SetItemByID then
    GameTooltip:SetItemByID(itemID)
  else
    GameTooltip:SetHyperlink("item:" .. itemID)
  end
  GameTooltip:Show()
  -- Keep what a BiS addon wrote on it (Integrations/LootAddons.lua).
  if ns.LootAddons and ns.LootAddons.CaptureTooltip then
    pcall(ns.LootAddons.CaptureTooltip, GameTooltip, itemID)
  end
end

---------------------------------------------------------------- buttons
-- style: nil (quiet) or "primary" (orange).
function W.Button(parent, text, width, height, onClick, style)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width or 100, height or 26)
  button.Skin = W.Skin(button, C.button, C.buttonBorder, true)
  button.Label = W.Text(button, 12, true, C.text, "CENTER")
  button.Label:SetPoint("CENTER")
  button.Label:SetText(text or "")
  button.style = style
  function button:Paint()
    local fill, edge, ink
    if self.disabled then
      fill, edge, ink = C.button, C.buttonBorder, C.muted
    elseif self.style == "primary" or self.selected then
      fill = self.over and C.accentHover or C.accent
      edge, ink = fill, C.accentText
      if self.selected and self.style ~= "primary" then
        fill, edge, ink = C.accentSoft, C.accent, C.accent
      end
    else
      fill = self.over and C.buttonHover or C.button
      edge = self.over and C.buttonBorderHover or C.buttonBorder
      ink = C.text
    end
    self.Skin:SetColors(fill, edge)
    self.Label:SetTextColor(ink[1], ink[2], ink[3])
  end
  function button:SetSelected(on)
    self.selected = on
    self:Paint()
  end
  function button:SetEnabledState(on)
    self.disabled = not on
    self:EnableMouse(on)
    self:Paint()
  end
  function button:SetLabel(t)
    self.Label:SetText(t)
  end
  button:SetScript("OnEnter", function(self)
    self.over = true
    self:Paint()
  end)
  button:SetScript("OnLeave", function(self)
    self.over = false
    self:Paint()
  end)
  if onClick then
    button:SetScript("OnClick", onClick)
  end
  button:Paint()
  return button
end

-- A row of buttons where one is picked (filters).
function W.Segmented(parent, options, width, onChange)
  local group = CreateFrame("Frame", nil, parent)
  group:SetHeight(24)
  group.buttons = {}
  local previous
  for i, opt in ipairs(options) do
    local b = W.Button(group, opt.label, width or 80, 24, nil)
    b.value = opt.value
    if previous then
      b:SetPoint("LEFT", previous, "RIGHT", 4, 0)
    else
      b:SetPoint("LEFT", 0, 0)
    end
    b:SetScript("OnClick", function()
      group:Select(opt.value)
      onChange(opt.value)
    end)
    group.buttons[i] = b
    previous = b
  end
  group:SetWidth(#options * ((width or 80) + 4))
  function group:Select(value)
    self.value = value
    for _, b in ipairs(self.buttons) do
      b:SetSelected(b.value == value)
    end
  end
  return group
end

-- A small colored tag ("WIN", "LOSS").
function W.Chip(parent, text, color, height)
  local chip = CreateFrame("Frame", nil, parent)
  chip:SetHeight(height or 18)
  chip.Skin = W.Skin(chip, { color[1], color[2], color[3], 0.18 }, { color[1], color[2], color[3], 0.6 }, true)
  chip.Label = W.Text(chip, 10, true, color, "CENTER")
  chip.Label:SetPoint("CENTER")
  function chip:Set(t, c)
    c = c or color
    self.Label:SetText(t)
    self.Label:SetTextColor(c[1], c[2], c[3])
    self.Skin:SetColors({ c[1], c[2], c[3], 0.18 }, { c[1], c[2], c[3], 0.6 })
    self:SetWidth(math.max(40, math.ceil(self.Label:GetStringWidth() or 30) + 16))
  end
  chip:Set(text or "", color)
  return chip
end

---------------------------------------------------------------- icons and item slots
-- An icon with a thin dark frame (cropped like the game's item icons).
function W.Icon(parent, size, texture)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(size, size)
  holder.Back = holder:CreateTexture(nil, "BACKGROUND")
  holder.Back:SetAllPoints()
  holder.Back:SetColorTexture(0, 0, 0, 0.6)
  holder.Texture = holder:CreateTexture(nil, "ARTWORK")
  holder.Texture:SetPoint("TOPLEFT", 1, -1)
  holder.Texture:SetPoint("BOTTOMRIGHT", -1, 1)
  holder.Texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  if texture then
    holder.Texture:SetTexture(texture)
  end
  function holder:SetIcon(t, full)
    self.Texture:SetTexture(t)
    if full then
      self.Texture:SetTexCoord(0, 1, 0, 1)
    else
      self.Texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
  end
  return holder
end

-- The color of an item quality (0 grey ... 4 epic).
function W.QualityColor(quality)
  if quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
    local q = ITEM_QUALITY_COLORS[quality]
    return { q.r, q.g, q.b }
  end
  return C.text
end

-- A bag slot: the item's icon, its quality on the border, green + a check when obtained.
function W.ItemSlot(parent, size)
  local slot = CreateFrame("Button", nil, parent)
  slot:SetSize(size, size)
  -- The border is a full square in the border color, with the dark ground and the icon 2 px inside.
  -- No thin lines: at some UI scales the game drops a 1 px line, and a side of the border went away.
  slot.Frame = slot:CreateTexture(nil, "BACKGROUND", nil, 0)
  slot.Frame:SetAllPoints()
  slot.Frame:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
  slot.Back = slot:CreateTexture(nil, "BACKGROUND", nil, 1)
  slot.Back:SetPoint("TOPLEFT", 2, -2)
  slot.Back:SetPoint("BOTTOMRIGHT", -2, 2)
  slot.Back:SetColorTexture(C.ground[1], C.ground[2], C.ground[3], 1)
  slot.Icon = slot:CreateTexture(nil, "ARTWORK")
  slot.Icon:SetPoint("TOPLEFT", 2, -2)
  slot.Icon:SetPoint("BOTTOMRIGHT", -2, 2)
  slot.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- slot.Edge:SetColors(_, edge): the border color (same call as the old 1 px skin).
  slot.Edge = {
    SetColors = function(_, _, edge)
      edge = edge or C.border
      slot.Frame:SetColorTexture(edge[1], edge[2], edge[3], edge[4] == 0 and 0 or 1)
    end,
  }
  slot.Glow = slot:CreateTexture(nil, "OVERLAY")
  slot.Glow:SetAllPoints(slot.Icon)
  slot.Glow:SetColorTexture(C.win[1], C.win[2], C.win[3], 0.22)
  slot.Glow:Hide()
  slot.Check = slot:CreateTexture(nil, "OVERLAY", nil, 2)
  slot.Check:SetSize(math.floor(size * 0.45), math.floor(size * 0.45))
  slot.Check:SetPoint("BOTTOMRIGHT", -1, 1)
  slot.Check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  slot.Check:Hide()
  slot.Lock = slot:CreateTexture(nil, "OVERLAY", nil, 1)
  slot.Lock:SetAllPoints(slot.Icon)
  slot.Lock:SetColorTexture(0, 0, 0, 0.55)
  slot.Lock:Hide()
  slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local hl = slot.GetHighlightTexture and slot:GetHighlightTexture()
  if hl and hl.SetAllPoints then
    hl:ClearAllPoints()
    hl:SetAllPoints(slot.Icon)
  end
  -- state: "have"/"obtained" (green), "locked" (dark: rank too low), nil
  function slot:SetItem(itemID, state)
    self.itemID = itemID
    if not itemID then
      self.Icon:SetTexture(nil)
      self.Edge:SetColors({ 0, 0, 0, 0 }, C.border)
      self.Glow:Hide()
      self.Check:Hide()
      self.Lock:Hide()
      return
    end
    local _, _, quality = ns.Compat.GetItemInfo(itemID)
    self.Icon:SetTexture(ns.Compat.GetItemIcon(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local done = state == "have" or state == "obtained"
    local edge = done and C.win or W.QualityColor(quality)
    self.Edge:SetColors({ 0, 0, 0, 0 }, edge)
    self.Glow:SetShown(done)
    self.Check:SetShown(done)
    self.Lock:SetShown(state == "locked")
  end
  slot:SetScript("OnEnter", function(self)
    W.ShowItemTooltip(self, self.itemID)
  end)
  slot:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return slot
end

---------------------------------------------------------------- progress bar
function W.ProgressBar(parent, height, color)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(height or 10)
  bar.Back = bar:CreateTexture(nil, "BACKGROUND")
  bar.Back:SetAllPoints()
  W.RoundOrFlat(bar.Back)
  bar.Back:SetVertexColor(C.ground[1], C.ground[2], C.ground[3], 1)
  bar.Fill = bar:CreateTexture(nil, "ARTWORK")
  bar.Fill:SetPoint("TOPLEFT")
  bar.Fill:SetPoint("BOTTOMLEFT")
  W.RoundOrFlat(bar.Fill)
  color = color or C.accent
  bar.Fill:SetVertexColor(color[1], color[2], color[3], 1)
  bar.Edge = W.Skin(bar, { 0, 0, 0, 0 }, C.border, true)
  bar.Edge.bg:Hide()
  function bar:SetValue(v)
    v = math.max(0, math.min(1, tonumber(v) or 0))
    self.value = v
    local w = (self:GetWidth() or 0) * v
    self.Fill:SetWidth(math.max(0.01, w))
    self.Fill:SetShown(v > 0)
  end
  function bar:SetColor(c)
    self.Fill:SetVertexColor(c[1], c[2], c[3], 1)
  end
  bar:SetScript("OnSizeChanged", function(self)
    self:SetValue(self.value or 0)
  end)
  return bar
end

function W.RoundOrFlat(texture)
  if not Slice(texture, W.ROUND) then
    texture:SetColorTexture(1, 1, 1)
  end
end

---------------------------------------------------------------- inputs
function W.Checkbox(parent, label, getter, setter)
  local box = CreateFrame("Button", nil, parent)
  box:SetSize(18, 18)
  box.Skin = W.Skin(box, C.ground, C.buttonBorder, true)
  box.Mark = box:CreateTexture(nil, "OVERLAY")
  box.Mark:SetPoint("TOPLEFT", -3, 3)
  box.Mark:SetPoint("BOTTOMRIGHT", 3, -3)
  box.Mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  box.Label = W.Text(box, 12, false, C.text)
  box.Label:SetPoint("LEFT", box, "RIGHT", 6, 0)
  box.Label:SetText(label or "")
  function box:Refresh()
    self.Mark:SetShown(getter() and true or false)
  end
  box:SetScript("OnClick", function(self)
    setter(not getter())
    self:Refresh()
  end)
  box:Refresh()
  return box
end

function W.EditBox(parent, width, height, placeholder)
  local edit = CreateFrame("EditBox", nil, parent)
  edit:SetSize(width or 160, height or 24)
  edit:SetAutoFocus(false)
  edit:SetFontObject(W.Font(12))
  edit:SetTextInsets(8, 8, 0, 0)
  edit.Skin = W.Skin(edit, C.ground, C.buttonBorder, true)
  edit.Placeholder = W.Text(edit, 12, false, C.muted)
  edit.Placeholder:SetPoint("LEFT", 9, 0)
  edit.Placeholder:SetText(placeholder or "")
  edit.Placeholder:SetPoint("RIGHT", -8, 0)
  edit.Placeholder:SetWordWrap(false)
  local function Update(self)
    self.Placeholder:SetShown((self:GetText() or "") == "" and not self:HasFocus())
  end
  edit:SetScript("OnEditFocusGained", Update)
  edit:SetScript("OnEditFocusLost", Update)
  edit:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  edit:HookScript("OnTextChanged", Update)
  return edit
end

-- A menu under a button: items = { { label, onClick, checked } }.
local menu
function W.PopupMenu(owner, items)
  if not menu then
    menu = CreateFrame("Frame", "PVPDetonatorMenu", UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.Skin = W.Skin(menu, C.raised, C.border, true)
    menu.rows = {}
    menu:EnableMouse(true)
    menu:SetScript("OnUpdate", function(self)
      if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then
        self.away = (self.away or 0) + 1
        if self.away > 90 then
          self:Hide()
        end
      else
        self.away = 0
      end
    end)
  end
  if menu:IsShown() and menu.owner == owner then
    menu:Hide()
    return
  end
  for _, row in ipairs(menu.rows) do
    row:Hide()
  end
  local width = 140
  local perColumn = #items > 18 and math.ceil(#items / math.ceil(#items / 18)) or #items
  for i, item in ipairs(items) do
    local row = menu.rows[i]
    if not row then
      row = CreateFrame("Button", nil, menu)
      row:SetHeight(22)
      row.Hover = row:CreateTexture(nil, "BACKGROUND")
      row.Hover:SetAllPoints()
      row.Hover:SetColorTexture(1, 1, 1, 0.07)
      row.Hover:Hide()
      row.Label = W.Text(row, 12, false, C.text)
      row.Label:SetPoint("LEFT", 10, 0)
      row:SetScript("OnEnter", function(self) self.Hover:Show() end)
      row:SetScript("OnLeave", function(self) self.Hover:Hide() end)
      menu.rows[i] = row
    end
    row.Label:SetText(item.label)
    local ink = item.checked and C.accent or C.text
    row.Label:SetTextColor(ink[1], ink[2], ink[3])
    row:SetScript("OnClick", function()
      menu:Hide()
      item.onClick()
    end)
    row:Show()
    width = math.max(width, math.ceil(row.Label:GetStringWidth() or 0) + 30)
  end
  -- Place the rows now that the column width is known.
  for i = 1, #items do
    local row = menu.rows[i]
    local column, line = math.floor((i - 1) / perColumn), (i - 1) % perColumn
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 4 + column * width, -4 - line * 22)
    row:SetWidth(width - 2)
  end
  local columns = math.ceil(#items / math.max(perColumn, 1))
  menu:SetSize(columns * width + 8, perColumn * 22 + 8)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
  menu.owner = owner
  menu.away = 0
  menu:Show()
end

---------------------------------------------------------------- scroll list
-- A list with a fixed number of rows: createRow(parent, index) builds a row, updateRow(row, data,
-- index) fills it. list:SetData(rows) shows them; the mouse wheel scrolls.
function W.ScrollList(parent, rowHeight, createRow, updateRow)
  local list = CreateFrame("Frame", nil, parent)
  list.rowHeight = rowHeight
  list.rows = {}
  list.data = {}
  list.offset = 0
  list:EnableMouseWheel(true)

  local bar = CreateFrame("Slider", nil, list)
  bar:SetWidth(6)
  bar:SetPoint("TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", 0, 0)
  bar:SetOrientation("VERTICAL")
  bar:SetMinMaxValues(0, 0)
  bar:SetValueStep(1)
  bar.Back = bar:CreateTexture(nil, "BACKGROUND")
  bar.Back:SetAllPoints()
  bar.Back:SetColorTexture(1, 1, 1, 0.04)
  local thumb = bar:CreateTexture(nil, "OVERLAY")
  thumb:SetColorTexture(C.buttonBorderHover[1], C.buttonBorderHover[2], C.buttonBorderHover[3], 1)
  thumb:SetSize(6, 30)
  bar:SetThumbTexture(thumb)
  list.Bar = bar

  local function Visible()
    return math.max(1, math.floor((list:GetHeight() or rowHeight) / rowHeight))
  end

  function list:Refresh()
    local count = Visible()
    for i = 1, count do
      if not self.rows[i] then
        local row = createRow(self, i)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
        row:SetPoint("RIGHT", -10, 0)
        row:SetHeight(rowHeight)
        self.rows[i] = row
      end
    end
    local maxOffset = math.max(0, #self.data - count)
    self.offset = math.max(0, math.min(self.offset, maxOffset))
    bar:SetMinMaxValues(0, maxOffset)
    bar:SetShown(maxOffset > 0)
    if math.floor(bar:GetValue() + 0.5) ~= self.offset then
      self.settingBar = true
      bar:SetValue(self.offset)
      self.settingBar = false
    end
    for i, row in ipairs(self.rows) do
      local index = i + self.offset
      local data = self.data[index]
      if i <= count and data then
        updateRow(row, data, index)
        row:Show()
      else
        row:Hide()
      end
    end
  end

  function list:SetData(rows)
    self.data = rows or {}
    self:Refresh()
  end

  list:SetScript("OnMouseWheel", function(self, delta)
    self.offset = self.offset - delta * 3
    self:Refresh()
  end)
  bar:SetScript("OnValueChanged", function(_, value)
    if list.settingBar then
      return
    end
    list.offset = math.floor(value + 0.5)
    list:Refresh()
  end)
  list:SetScript("OnSizeChanged", function(self)
    self:Refresh()
  end)
  return list
end

-- A plain row of a list: hover and stripes.
function W.ListRow(parent, index)
  local row = CreateFrame("Button", nil, parent)
  row.Stripe = row:CreateTexture(nil, "BACKGROUND")
  row.Stripe:SetAllPoints()
  local stripe = index % 2 == 0 and C.rowStripe or { 0, 0, 0, 0 }
  row.Stripe:SetColorTexture(stripe[1], stripe[2], stripe[3], stripe[4])
  row.Hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
  row.Hover:SetAllPoints()
  row.Hover:SetColorTexture(C.rowHover[1], C.rowHover[2], C.rowHover[3], C.rowHover[4])
  row.Hover:Hide()
  row.Selected = row:CreateTexture(nil, "BACKGROUND", nil, 2)
  row.Selected:SetAllPoints()
  row.Selected:SetColorTexture(C.rowSelected[1], C.rowSelected[2], C.rowSelected[3], C.rowSelected[4])
  row.Selected:Hide()
  row:SetScript("OnEnter", function(self) self.Hover:Show() end)
  row:SetScript("OnLeave", function(self)
    self.Hover:Hide()
    GameTooltip:Hide()
  end)
  return row
end

---------------------------------------------------------------- big number card (KPI)
-- A card with an icon, a caption, a big number and a small line under it.
function W.Stat(parent, caption, icon, width, height)
  local card = W.Card(parent, C.raised)
  card:SetSize(width or 180, height or 74)
  if icon then
    card.Icon = W.Icon(card, 36, icon)
    card.Icon:SetPoint("LEFT", 12, 0)
  end
  card.Caption = W.Caption(card, caption)
  card.Caption:SetPoint("TOPLEFT", card.Icon or card, card.Icon and "TOPRIGHT" or "TOPLEFT", card.Icon and 10 or 12, card.Icon and 2 or -12)
  card.Value = W.Text(card, 20, true, C.text)
  card.Value:SetPoint("TOPLEFT", card.Caption, "BOTTOMLEFT", 0, -4)
  card.Sub = W.Text(card, 10, false, C.muted)
  card.Sub:SetPoint("TOPLEFT", card.Value, "BOTTOMLEFT", 0, -3)
  card.Sub:SetPoint("RIGHT", -8, 0)
  card.Sub:SetWordWrap(false)
  function card:Set(value, sub, color)
    self.Value:SetText(value or "")
    color = color or C.text
    self.Value:SetTextColor(color[1], color[2], color[3])
    self.Sub:SetText(sub or "")
  end
  return card
end

-- An empty list message.
function W.Empty(parent, text)
  local fs = W.Text(parent, 12, false, C.muted, "CENTER")
  fs:SetText(text)
  return fs
end
