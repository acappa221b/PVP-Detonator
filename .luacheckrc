std = "lua51"
max_line_length = false
self = false
unused_args = false
exclude_files = { "tools/**" }

globals = {
  "PVPDETONATOR_DB", "SLASH_PVPDETONATOR1", "SLASH_PVPDETONATOR2", "SlashCmdList", "UISpecialFrames",
  "PVPDetonator_OnCompartmentClick", "PVPDetonator_OnCompartmentEnter", "PVPDetonator_OnCompartmentLeave",
}

read_globals = {
  "CreateFrame", "CreateFont", "GetTime", "C_Map", "bit", "InCombatLockdown", "loadstring", "UIParent", "GameTooltip", "Minimap", "GameFontHighlight", "DEFAULT_CHAT_FRAME",
  "C_Timer", "C_PvP", "C_Item", "C_Container", "C_CurrencyInfo", "C_AddOns", "Enum", "ITEM_QUALITY_COLORS", "SOUNDKIT",
  "GetLocale", "GetRealmName", "UnitName", "GetCursorPosition", "GetRealZoneText", "GetCoinTextureString",
  "IsModifiedClick", "ChatEdit_InsertLink", "PlaySound", "hooksecurefunc", "date", "time",
}
