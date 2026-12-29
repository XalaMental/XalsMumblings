-- .luacheckrc
-- Xal's Mumblings
std = "lua51"

globals = {
    "XalsMumblings", "XalsMumblingsDB", "XalsMumblingsCharDB",
    "SLASH_XALSMUMBLINGS1", "SLASH_XALSMUMBLINGS2", "SlashCmdList",
}

read_globals = {
    "CreateFrame", "UIParent", "GetTime", "time", "date", "wipe", "hooksecurefunc", "print",
    "C_Timer", "C_ChatInfo", "C_FriendList", "C_BattleNet", "C_GuildInfo", "Settings",
    "issecretvalue", "Ambiguate", "GetPlayerInfoByGUID", "UnitName", "UnitClass", "UnitLevel", "UnitExists",
    "IsInGuild", "GetNumGuildMembers", "GetGuildRosterInfo", "IsInRaid", "IsInGroup", "LE_PARTY_CATEGORY_INSTANCE",
    "GetChannelList", "SendChatMessage", "BNSendWhisper", "BNGetNumFriends",
    "RAID_CLASS_COLORS", "LOCALIZED_CLASS_NAMES_MALE", "LOCALIZED_CLASS_NAMES_FEMALE",
    "ChatFrame1EditBox", "DEFAULT_CHAT_FRAME", "ChatEdit_SendText", "ChatEdit_GetActiveWindow", "ChatEdit_DeactivateChat", "ChatEdit_ActivateChat", "SetOverrideBindingClick", "ClearOverrideBindings", "InCombatLockdown", "GetBindingKey", "GetChannelName", "C_PartyInfo", "InviteUnit","UISpecialFrames", "GameTooltip", "GetChannelList", "ChatTypeGroup", "C_Club", "EventRegistry", "SetCVar", "GetCVar",
    "LibStub", "ChatFrameUtil", "ChatFrame_OpenChat", "NUM_CHAT_WINDOWS", "MouseIsOver", "IsControlKeyDown", "GetCursorPosition", "SetItemRef", "C_Item", "GetItemInfoInstant",
}

max_line_length = false
unused_args = false
exclude_files = { "old/**" }
