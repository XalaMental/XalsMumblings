-- Core.lua
-- Xal's Mumblings: settings, message storage, chat events, sending.
local ADDON, ns = ...
_G.XalsMumblings = ns

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local FONTS = "Interface\\AddOns\\" .. ADDON .. "\\Fonts\\"
ns.MEDIA, ns.FONTS = MEDIA, FONTS

-- The five built-in letters, bottom to top. Players can add their own tabs after these.
ns.BUILTIN = { "general", "trade", "guild", "party", "loot", "whisper" }
ns.ORDER = { "general", "trade", "guild", "party", "loot", "whisper" }
ns.CH = {
    general = { l = "M", c = { 0.72, 0.55, 0.22 }, name = "Main", art = "Main" },
    trade   = { l = "T", c = { 1.00, 0.75, 0.75 }, name = "Trade", art = "Trade" },
    guild   = { l = "G", c = { 0.25, 1.00, 0.25 }, name = "Guild", art = "Guild" },
    party   = { l = "P", c = { 0.67, 0.67, 1.00 }, name = "Party", art = "Party" },
    loot    = { l = "L", c = { 1.00, 0.82, 0.20 }, name = "Loot", art = "Loot" },
    whisper = { l = "W", c = { 1.00, 0.50, 1.00 }, name = "Whisper", art = "Whisper" },
}
ns.BNET_BLUE = { 0, 0.71, 0.94 }

-- Every kind of message Blizzard's chat tabs can show, by Blizzard's own group name (ChatTypeGroup).
-- Whispers are not listed: they have their own letter.
ns.GROUP_CATS = {
    { "Chat", {
        { "SAY", "Say" }, { "EMOTE", "Emotes" }, { "YELL", "Yell" },
        { "GUILD", "Guild chat" }, { "GUILD_DISCORD", "Guild Discord" }, { "OFFICER", "Officer chat" },
        { "GUILD_ACHIEVEMENT", "Guild achievements" }, { "ACHIEVEMENT", "Achievements" },
        { "PARTY", "Party" }, { "PARTY_LEADER", "Party leader" },
        { "RAID", "Raid" }, { "RAID_LEADER", "Raid leader" }, { "RAID_WARNING", "Raid warning" },
        { "INSTANCE_CHAT", "Instance and battleground" }, { "INSTANCE_CHAT_LEADER", "Instance leader" },
    } },
    { "Creatures", {
        { "MONSTER_SAY", "NPC says" }, { "MONSTER_EMOTE", "NPC emotes" }, { "MONSTER_YELL", "NPC yells" },
        { "MONSTER_WHISPER", "NPC whispers" }, { "MONSTER_BOSS_EMOTE", "Boss emotes" }, { "MONSTER_BOSS_WHISPER", "Boss whispers" },
    } },
    { "Rewards", {
        { "COMBAT_XP_GAIN", "Experience" }, { "COMBAT_HONOR_GAIN", "Honor" }, { "COMBAT_FACTION_CHANGE", "Reputation" },
        { "SKILL", "Skill-ups" }, { "LOOT", "Loot" }, { "CURRENCY", "Currency" }, { "MONEY", "Money" },
        { "TRADESKILLS", "Trade skills" }, { "OPENING", "Opening and lockpicking" }, { "PET_INFO", "Pet info" },
        { "COMBAT_MISC_INFO", "Other combat info" },
    } },
    { "PvP", {
        { "BG_HORDE", "Battleground (Horde)" }, { "BG_ALLIANCE", "Battleground (Alliance)" }, { "BG_NEUTRAL", "Battleground (neutral)" },
    } },
    { "System", {
        { "SYSTEM", "System messages" }, { "ERRORS", "Errors" }, { "IGNORED", "Ignored" },
        { "TARGETICONS", "Target icons" }, { "BN_INLINE_TOAST_ALERT", "Battle.net alerts" },
        { "PET_BATTLE_COMBAT_LOG", "Pet battle log" }, { "PET_BATTLE_INFO", "Pet battle info" },
        { "PING", "Pings" }, { "COLLECTED_APPEARANCE", "Collected looks" },
        { "AFK", "Away" }, { "DND", "Do not disturb" },
    } },
}
ns.GROUP_LABEL = {}
ns.GROUP_BY_LABEL = {}
for _, cat in ipairs(ns.GROUP_CATS) do
    for _, g in ipairs(cat[2]) do ns.GROUP_LABEL[g[1]] = g[2]; ns.GROUP_BY_LABEL[g[2]] = g[1] end
end
-- Groups whose messages come from a named player or creature (the rest show their group name instead).
ns.PLAYER_GROUPS = {
    SAY = true, EMOTE = true, YELL = true, GUILD = true, GUILD_DISCORD = true, OFFICER = true, PARTY = true, PARTY_LEADER = true,
    RAID = true, RAID_LEADER = true, RAID_WARNING = true, INSTANCE_CHAT = true, INSTANCE_CHAT_LEADER = true,
    MONSTER_SAY = true, MONSTER_EMOTE = true, MONSTER_YELL = true, MONSTER_WHISPER = true,
    MONSTER_BOSS_EMOTE = true, MONSTER_BOSS_WHISPER = true, CHANNEL = true, COMMUNITIES_CHANNEL = true,
}

-- Colours offered for custom tabs.
ns.TAB_COLORS = {
    { 0.95, 0.60, 0.20 }, { 0.30, 0.80, 1.00 }, { 0.40, 1.00, 0.55 }, { 1.00, 0.45, 0.45 },
    { 0.80, 0.55, 1.00 }, { 1.00, 0.90, 0.40 }, { 0.30, 1.00, 0.95 }, { 0.85, 0.85, 0.90 },
}

-- What each built-in tab shows and where typed text goes, until the player changes it.
local function defaultTabs()
    return {
        general = { groups = { SAY = true }, channels = { general = true }, sendTo = "CHANNEL:general" },
        trade   = { groups = {}, channels = { trade = true }, sendTo = "CHANNEL:trade" },
        guild   = { groups = { GUILD = true, OFFICER = true }, channels = {}, sendTo = "GUILD" },
        party   = { groups = { PARTY = true, PARTY_LEADER = true, RAID = true, RAID_LEADER = true, RAID_WARNING = true,
                               INSTANCE_CHAT = true, INSTANCE_CHAT_LEADER = true }, channels = {}, sendTo = "AUTO" },
        loot    = { groups = { LOOT = "quiet", CURRENCY = "quiet", MONEY = "quiet", COMBAT_XP_GAIN = "quiet",
                               COMBAT_HONOR_GAIN = "quiet", COMBAT_FACTION_CHANGE = "quiet" }, channels = {}, sendTo = "" },
        whisper = { groups = {}, channels = {}, sendTo = "WHISPER" },
    }
end

-- Message fonts players can pick from.
ns.FONT_STYLES = { "Clean", "Serif", "Script", "Fantasy", "Western", "Fun" }
ns.MSG_FONTS = {
    { key = "fira", name = "Fira Sans", style = "Clean", file = FONTS .. "FiraSans-Medium.ttf" },
    { key = "inter", name = "Inter", style = "Clean", file = FONTS .. "Inter-Regular.ttf" },
    { key = "intersb", name = "Inter SemiBold", style = "Clean", file = FONTS .. "Inter-SemiBold.ttf" },
    { key = "simply", name = "Simply Sans", style = "Clean", file = FONTS .. "CustomFont.ttf" },
    { key = "salsa", name = "Salsa", style = "Clean", file = FONTS .. "Salsa.ttf" },
    { key = "hansa", name = "Hansa", style = "Clean", file = FONTS .. "Hansa.ttf" },
    { key = "gravity", name = "Gravity", style = "Clean", file = FONTS .. "Gravity.ttf" },
    { key = "cinzelbold", name = "Cinzel Bold", style = "Serif", file = FONTS .. "CinzelBold.ttf" },
    { key = "oldenburg", name = "Oldenburg", style = "Serif", file = FONTS .. "Oldenburg.ttf" },
    { key = "margot", name = "Margot", style = "Serif", file = FONTS .. "Margot.ttf" },
    { key = "roskell", name = "Roskell", style = "Serif", file = FONTS .. "Roskell.ttf" },
    { key = "chronicle", name = "Chronicle", style = "Serif", file = FONTS .. "Chronicle.ttf", spacing = 0.38 },
    { key = "reclame", name = "Reclame", style = "Serif", file = FONTS .. "Reclame.ttf" },
    { key = "glowingmidnight", name = "Glowing Midnight", style = "Script", file = FONTS .. "GlowingMidnight.ttf" },
    { key = "aetherius", name = "Aetherius", style = "Script", file = FONTS .. "Aetherius.ttf" },
    { key = "greetings", name = "Greetings", style = "Script", file = FONTS .. "Greetings.ttf" },
    { key = "lilly", name = "Lilly", style = "Script", file = FONTS .. "Lilly.ttf" },
    { key = "mistress", name = "Mistress", style = "Script", file = FONTS .. "Mistress.ttf" },
    { key = "nathan", name = "Nathan", style = "Script", file = FONTS .. "Nathan.ttf" },
    { key = "vintagefeeling", name = "Vintage Feeling", style = "Script", file = FONTS .. "VintageFeeling.ttf" },
    { key = "dragonslayer", name = "Dragon Slayer", style = "Fantasy", file = FONTS .. "DragonSlayer.ttf" },
    { key = "demonblade", name = "Demon Blade", style = "Fantasy", file = FONTS .. "DemonBlade.ttf" },
    { key = "roseknight", name = "Rose Knight", style = "Fantasy", file = FONTS .. "RoseKnight.ttf" },
    { key = "vengefulgods", name = "Vengeful Gods", style = "Fantasy", file = FONTS .. "VengefulGods.ttf" },
    { key = "whitbybrewers", name = "Whitby Brewers", style = "Fantasy", file = FONTS .. "WhitbyBrewers.ttf" },
    { key = "tuscannarrow", name = "Tuscan Narrow", style = "Western", file = FONTS .. "TuscanNarrow.ttf" },
    { key = "tradingpost", name = "Trading Post", style = "Western", file = FONTS .. "TradingPost.ttf" },
    { key = "hercules", name = "Hercules", style = "Western", file = FONTS .. "Hercules.ttf" },
    { key = "heroes", name = "Heroes", style = "Western", file = FONTS .. "Heroes.ttf" },
    { key = "markoone", name = "Marko One", style = "Fun", file = FONTS .. "MarkoOne.ttf" },
    { key = "chelaone", name = "Chela One", style = "Fun", file = FONTS .. "ChelaOne.ttf" },
    { key = "autourone", name = "Autour One", style = "Fun", file = FONTS .. "AutourOne.ttf" },
    { key = "jeepers", name = "Jeepers", style = "Fun", file = FONTS .. "Jeepers.ttf" },
    { key = "carnivaltrash", name = "Carnival Trash", style = "Fun", file = FONTS .. "CarnivalTrash.otf" },
    { key = "cheerfuldynamite", name = "Cheerful Dynamite", style = "Fun", file = FONTS .. "CheerfulDynamite.ttf" },
    { key = "candyballoon", name = "Candy Balloon", style = "Fun", file = FONTS .. "CandyBalloon.ttf" },
    { key = "typoster", name = "Typoster", style = "Fun", file = FONTS .. "Typoster.otf" },
}
ns.LETTER_FONT = FONTS .. "GlowingMidnight.ttf"

ns.DEFAULTS = {
    font = "fira",
    size = 13,
    widthMode = "fixed",     -- the width is the widest a pill gets; shorter messages hug their text
    fixedWidth = 380,
    faded = {},              -- letters set to fade when quiet (still clickable, light up when something arrives)
    setupDone = false,       -- the first-start setup walkthrough
    namePop = true,          -- pop a circle when someone says your name
    nameWords = "",          -- your own words for that circle, comma separated
    spamOn = false,          -- hide repeats and blocked words in Main and Trade
    spamWords = "",          -- comma separated
    pillSeconds = 3,
    retractSeconds = 9,
    logLines = 500,
    locked = true,
    tucked = false,          -- letters out beside the bubble; the bubble tucks them in
    hideBlizzard = true,
    lfgButtons = true,
    moveGuard = true,
    x = 70, y = 40,
}

ns.unread = { general = 0, trade = 0, guild = 0, party = 0, loot = 0, whisper = 0 }
ns.convos = {}      -- whisper conversations by key
ns.levels = {}      -- short name -> { lvl, cls }
ns.lastUnreadConvo = nil

------------------------------------------------------------------ helpers
local function readable(v)
    if v == nil then return false end
    if issecretvalue and issecretvalue(v) then return false end
    return true
end
ns.readable = readable

function ns.Short(name)
    if not readable(name) or type(name) ~= "string" then return nil end
    if Ambiguate then return Ambiguate(name, "short") end
    return (name:gsub("%-.*$", ""))
end

local CLASS_FILE = {}
for _, tbl in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
    for file, loc in pairs(tbl) do CLASS_FILE[loc] = file end
end
function ns.ClassFileFromName(localized) return localized and CLASS_FILE[localized] end

function ns.ClassName(file)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[file]) or file or ""
end

function ns.ClassColor(file)
    if file == "PRIEST" then return 0.78, 0.78, 0.82 end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if c then return c.r, c.g, c.b end
    return 0.70, 0.70, 0.70
end

-- Fonts other addons have added to the game (LibSharedMedia), when that library is around.
local function sharedMedia()
    return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

function ns.MsgFontFile()
    local key = ns.db.font
    for _, f in ipairs(ns.MSG_FONTS) do
        if f.key == key then return f.file end
    end
    local name = type(key) == "string" and key:match("^lsm:(.+)$")
    local lsm = name and sharedMedia()
    if lsm then
        local path = lsm:Fetch("font", name, true)
        if path then return path end
    end
    return ns.MSG_FONTS[1].file
end

-- Extra space between lines (a fraction of the text size) for fonts whose letters are taller than their line height.
function ns.MsgSpacing(size)
    for _, f in ipairs(ns.MSG_FONTS) do
        if f.key == ns.db.font then return (f.spacing or 0) * size end
    end
    return 0
end

-- The font picker's lists: the six styles from the mockup, each with its fonts.
function ns.FontSections()
    local sections = {}
    for _, style in ipairs(ns.FONT_STYLES) do
        local sec = { name = style, fonts = {} }
        for _, f in ipairs(ns.MSG_FONTS) do
            if f.style == style then sec.fonts[#sec.fonts + 1] = { key = f.key, name = f.name, file = f.file } end
        end
        sections[#sections + 1] = sec
    end
    return sections
end

-- The name shown for the font in use.
function ns.FontName()
    for _, f in ipairs(ns.MSG_FONTS) do
        if f.key == ns.db.font then return f.name end
    end
    local name = type(ns.db.font) == "string" and ns.db.font:match("^lsm:(.+)$")
    return name or ns.MSG_FONTS[1].name
end

local function classFromGUID(guid)
    if not guid or not readable(guid) or not GetPlayerInfoByGUID then return nil end
    local ok, _, file = pcall(GetPlayerInfoByGUID, guid)
    if ok and file and file ~= "" then return file end
end

------------------------------------------------------------------ roster cache (levels + classes)
local lastRoster = 0
function ns.RefreshRoster(force)
    local now = GetTime()
    if not force and now - lastRoster < 5 then return end
    lastRoster = now
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, (GetNumGuildMembers() or 0) do
            local n, _, _, lvl, _, _, _, _, _, _, classFile = GetGuildRosterInfo(i)
            n = ns.Short(n)
            if n then ns.levels[n] = { lvl = lvl, cls = classFile } end
        end
    end
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, (C_FriendList.GetNumFriends() or 0) do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.name then
                ns.levels[ns.Short(info.name)] = { lvl = info.level, cls = ns.ClassFileFromName(info.className) }
            end
        end
    end
    local function unit(u)
        if UnitExists(u) then
            local n = UnitName(u)
            local _, cf = UnitClass(u)
            if n then ns.levels[n] = { lvl = UnitLevel(u), cls = cf } end
        end
    end
    unit("player")
    for i = 1, 4 do unit("party" .. i) end
    for i = 1, 40 do unit("raid" .. i) end
end

------------------------------------------------------------------ whisper conversations
function ns.GetConvo(key, init)
    local c = ns.convos[key]
    if not c then
        c = { key = key }
        ns.convos[key] = c
    end
    if init then for k, v in pairs(init) do if v ~= nil then c[k] = v end end end
    return c
end

-- Fill a Battle.net conversation's character info.
function ns.RefreshBNConvo(c)
    if not c.bnid or not C_BattleNet or not C_BattleNet.GetAccountInfoByID then return end
    local ok, info = pcall(C_BattleNet.GetAccountInfoByID, c.bnid)
    if ok and info then
        c.bnName = info.accountName or c.bnName
        local g = info.gameAccountInfo
        if g and g.characterName then
            c.charName = g.characterName
            c.cls = ns.ClassFileFromName(g.className) or c.cls
            c.lvl = tonumber(g.characterLevel) or c.lvl
            c.zone = g.areaName or c.zone
        end
    end
end

function ns.ConvoLabel(c)
    if not c then return "" end
    if c.bnid then
        if c.charName then return (c.bnName or "?") .. " (" .. c.charName .. ")" end
        return c.bnName or "?"
    end
    return c.name or "?"
end

------------------------------------------------------------------ messages
local function trimLog(list, cap)
    if #list > cap + 50 then
        local drop = #list - cap
        for i = 1, #list - drop do list[i] = list[i + drop] end
        for i = #list, #list - drop + 1, -1 do list[i] = nil end
    end
end

-- k = channel key; m = { w=name, cls=, lvl=, t=text, ts=time, conv=key, me=bool, bn=bool }
function ns.AddMessage(k, m)
    local list = ns.log[k]
    list[#list + 1] = m
    trimLog(list, ns.db.logLines)
    if not (ns.Panel and ns.Panel.frame and ns.Dock and ns.Dock.anchor) then return end
    -- every whisper, sent or received, keeps its circle until you close it yourself
    if k == "whisper" and m.conv then
        local c = ns.convos[m.conv]
        if not m.me and not m.quiet and not ns.Panel:ShowsMessage(k, m) then
            ns.unread[k] = (ns.unread[k] or 0) + 1
            ns.lastUnreadConvo = m.conv
            if c then c.unread = (c.unread or 0) + 1 end
            ns.Dock:Refresh()
        end
        ns.Dock:WhisperCircle(m)
        if ns.Panel:ShowsMessage(k, m) then ns.Panel:Append(k, m) end
        return
    end
    if ns.Panel:ShowsMessage(k, m) then
        ns.Panel:Append(k, m)
        return
    end
    if m.me then return end
    -- Set to quiet on this tab: it stays in the log, but no count and no pop-out
    if m.quiet then return end
    ns.unread[k] = (ns.unread[k] or 0) + 1
    if k == "whisper" then
        ns.lastUnreadConvo = m.conv
        local c = ns.convos[m.conv]
        if c then c.unread = (c.unread or 0) + 1 end
    end
    if ns.Dock then ns.Dock:Refresh() end
    if k == "whisper" then
        if ns.Dock then ns.Dock:WhisperCircle(m) end
    elseif ns.Panel and (not m.sys or m.pop) then
        ns.Panel:Toast(k, m)
    end
end

------------------------------------------------------------------ tabs: what each letter shows
-- Channel names come as "General - Ashenvale"; the part before " - " names the channel.
function ns.ChanKey(name)
    if not readable(name) or type(name) ~= "string" then return nil end
    local n = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
    n = n:gsub("%s+%-%s+.*$", "")
    if n:find("general", 1, true) then return "general" end
    if n:find("trade", 1, true) then return "trade" end
    return n
end

-- Readable name for a channel key (communities show their community name when the game gives it).
function ns.ChanLabel(key)
    local seen = ns.db and ns.db.seenChannels and ns.db.seenChannels[key]
    if seen then return seen end
    return (key:gsub("^%l", string.upper))
end

function ns.TabCfg(k)
    return ns.db.tabs[k]
end

-- Rebuild the letter list, the colour table and the group -> tabs lookup after any tab change.
function ns.RebuildTabs()
    local order = {}
    for _, k in ipairs(ns.BUILTIN) do order[#order + 1] = k end
    for _, t in ipairs(ns.db.custom) do
        order[#order + 1] = t.id
        ns.CH[t.id] = { l = t.letter or "?", c = t.color or ns.TAB_COLORS[1], name = t.name or "Tab", custom = true }
        ns.db.tabs[t.id] = ns.db.tabs[t.id] or { groups = {}, channels = {} }
        ns.unread[t.id] = ns.unread[t.id] or 0
        if ns.log then ns.log[t.id] = ns.log[t.id] or {} end
    end
    for k in pairs(ns.CH) do
        local alive = false
        for _, o in ipairs(order) do if o == k then alive = true end end
        if not alive then ns.CH[k] = nil end
    end
    ns.ORDER = order
    ns.groupTabs, ns.chanTabs = {}, {}
    local loot = ns.db.tabs.loot
    if loot and not loot.items then
        -- first time: every kind starts wherever the old single Loot switch was
        loot.items = {}
        for _, kind in ipairs(ns.ITEM_KINDS) do loot.items[kind[1]] = loot.groups.LOOT or false end
    end
    for _, k in ipairs(order) do
        local cfg = ns.db.tabs[k]
        if cfg and k ~= "whisper" then
            for g, on in pairs(cfg.groups) do
                if on then ns.groupTabs[g] = ns.groupTabs[g] or {}; table.insert(ns.groupTabs[g], k) end
            end
            for ck, on in pairs(cfg.channels) do
                if on then ns.chanTabs[ck] = ns.chanTabs[ck] or {}; table.insert(ns.chanTabs[ck], k) end
            end
        end
    end
end

-- Can text typed on this tab be sent anywhere?
function ns.CanSend(k)
    if k == "whisper" then return true end
    local cfg = ns.db and ns.db.tabs[k]
    return cfg and cfg.sendTo and cfg.sendTo ~= "" and true or false
end

-- Is the message's source (message type or channel) still switched on for this tab?
-- Lines logged before it was switched off are hidden, not deleted.
function ns.SourceOn(k, m)
    local cfg = ns.db and ns.db.tabs and ns.db.tabs[k]
    if not cfg or k == "whisper" then return true end
    local kind, id = m.srcKind, m.src
    if not kind and m.sys then kind, id = "groups", ns.GROUP_BY_LABEL[m.w] end
    if not kind or not id then return true end
    if id == "LOOT" and cfg.items then return cfg.items[ns.ItemKind(m.t)] and true or false end
    return (cfg[kind] and cfg[kind][id]) and true or false
end

ns.ITEM_KINDS = {
    { "LEATHER", "Leather" }, { "CLOTH", "Cloth" }, { "ORE", "Ore and stone" }, { "HERB", "Herbs" },
    { "MEAT", "Meat and fish" }, { "GEM", "Gems" }, { "ENCHANT", "Enchanting" }, { "GEAR", "Gear" },
    { "QUEST", "Quest items" }, { "JUNK", "Junk" }, { "OTHER", "Other items" },
}
-- the old game files gems under the same heading as other trade goods, so they are listed by number
local GEM_IDS = {}
for _, id in ipairs({ 774, 818, 1206, 1210, 1529, 1705, 3864, 5498, 5500, 7909, 7910, 7971, 11754, 12361, 12364, 12799,
                      12800, 13926 }) do GEM_IDS[id] = true end
local TRADE_KIND = { [5] = "CLOTH", [6] = "LEATHER", [7] = "ORE", [8] = "MEAT", [9] = "HERB", [12] = "ENCHANT" }

-- Which kind of item a loot line is about.
function ns.ItemKind(text)
    if type(text) ~= "string" then return "OTHER" end
    local id = tonumber(text:match("|Hitem:(%d+)"))
    if not id then return "OTHER" end
    if text:lower():find("9d9d9d|hitem", 1, true) or text:find("|cnIQ0:|Hitem", 1, true) then return "JUNK" end
    if GEM_IDS[id] then return "GEM" end
    local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not info then return "OTHER" end
    local _, _, _, _, _, class, sub = info(id)
    if class == 7 then return TRADE_KIND[sub] or "OTHER" end
    if class == 2 or class == 4 then return "GEAR" end
    if class == 3 then return "GEM" end
    if class == 12 then return "QUEST" end
    return "OTHER"
end

-- The Loot tab listens for loot while at least one kind of item is switched on.
function ns.SyncLootGroup(cfg)
    local any = false
    for _, kind in ipairs(ns.ITEM_KINDS) do if cfg.items[kind[1]] then any = true end end
    cfg.groups.LOOT = any and "quiet" or nil
end

-- kind = "groups" or "channels", id = the group or channel; a tab can mark that source quiet
-- The Loot tab also has its own choice per kind of item (cfg.items): true = pops up, "quiet", or off.
local function addToTabs(tabs, m, kind, id)
    if not tabs then return end
    local done = {}
    for _, k in ipairs(tabs) do
        if not done[k] then
            done[k] = true
            local cfg = ns.db.tabs[k]
            local quiet = cfg and kind and cfg[kind] and cfg[kind][id] == "quiet" or nil
            local pop, show = m.pop, true
            if id == "LOOT" and cfg and cfg.items then
                local v = cfg.items[ns.ItemKind(m.t)]
                show = v and true or false
                quiet = v == "quiet" or nil
                pop = pop or v == true
            elseif m.sys and cfg and kind and cfg[kind] and cfg[kind][id] == true then
                pop = true   -- Pop-up is ticked: reward and system lines pop out too
            end
            if pop then quiet = nil end   -- green-or-better loot always pops up
            if show then
                ns.AddMessage(k, { w = m.w, cls = m.cls, lvl = m.lvl, t = m.t, ts = m.ts, me = m.me, sys = m.sys, full = m.full,
                                   quiet = quiet, srcKind = kind, src = id, pop = pop })
            end
        end
    end
end

-- Spam filter: blocked words, and the same longer message from the same person within ten minutes.
local spamSeen = {}
local function isSpam(author, text)
    local low = text:lower()
    for word in (ns.db.spamWords or ""):lower():gmatch("[^,]+") do
        word = word:match("^%s*(.-)%s*$")
        if word ~= "" and low:find(word, 1, true) then return true end
    end
    if #low < 20 then return false end
    local key = author .. "\1" .. low:gsub("%s+", " ")
    local now, last = time(), spamSeen[key]
    spamSeen[key] = now
    return last ~= nil and now - last < 600
end

-- One word or phrase standing on its own (not inside a longer word), any capitals.
local function hasWord(low, want)
    local from = 1
    while true do
        local a, b = low:find(want, from, true)
        if not a then return false end
        local before, after = low:sub(a - 1, a - 1), low:sub(b + 1, b + 1)
        if a == 1 then before = "" end
        if not before:find("[%a\128-\255]") and not after:find("[%a\128-\255]") then return true end
        from = b + 1
    end
end

-- Your character's name, or one of the words you added.
local function saysMyName(text)
    local low = text:lower()
    local me = UnitName("player")
    if me and hasWord(low, me:lower()) then return true end
    for word in (ns.db.nameWords or ""):lower():gmatch("[^,]+") do
        word = word:match("^%s*(.-)%s*$")
        if word ~= "" and hasWord(low, word) then return true end
    end
    return false
end

local function fromPlayer(tabs, author, guid, text, kind, id)
    if not readable(text) or not readable(author) then return end
    local name = ns.Short(author)
    if not name then return end
    if ns.db.spamOn and name ~= UnitName("player") and (kind == "channels" or id == "SAY" or id == "YELL")
        and isSpam(author, text) then
        -- spam stays off Main and Trade only; other tabs still get it
        local keep = {}
        for _, k in ipairs(tabs) do
            if k ~= "general" and k ~= "trade" then keep[#keep + 1] = k end
        end
        tabs = keep
    end
    ns.RefreshRoster()
    local known = ns.levels[name]
    local cls = classFromGUID(guid) or (known and known.cls)
    local msg = { w = name, cls = cls, lvl = known and known.lvl, t = text, ts = time(),
                  me = (name == UnitName("player")), full = author }
    addToTabs(tabs, msg, kind, id)
    if ns.db.namePop and not msg.me and saysMyName(text) and ns.Dock and ns.Dock.anchor then
        -- one circle for the message, on the first tab showing it that is not set to quiet
        for _, k in ipairs(tabs) do
            local cfg = ns.db.tabs[k]
            if not (cfg and kind and cfg[kind] and cfg[kind][id] == "quiet") then
                if not (ns.Panel and ns.Panel.open == k) then ns.Dock:NameCircle(k, msg) end
                break
            end
        end
    end
end

local H = {}

-- Every Blizzard chat event that belongs to a message group some tab shows comes through here.
local EVENT_GROUP = {}
-- Item colours for green quality and better
local GOOD_LOOT = { ["1eff00"] = true, ["0070dd"] = true, ["a335ee"] = true, ["ff8000"] = true, ["e6cc80"] = true, ["00ccff"] = true }
local function isGoodLoot(text)
    for col in text:gmatch("|c%x%x(%x%x%x%x%x%x)|Hitem") do
        if GOOD_LOOT[col:lower()] then return true end
    end
    return false
end
local function isMyLoot(text, author)
    if readable(author) and type(author) == "string" and author ~= "" then
        return ns.Short(author) == UnitName("player")
    end
    return text:find("^You ") ~= nil
end

local function groupHandler(event)
    return function(text, author, _, chanStr, _, _, _, _, chanName, _, _, guid)
        local group = EVENT_GROUP[event]
        local tabs = ns.groupTabs and ns.groupTabs[group]
        if not tabs then return end
        if not readable(text) then return end
        if group == "LOOT" then
            -- only what you pick up yourself; green or better also pops up
            if not isMyLoot(text, author) then return end
            addToTabs(tabs, { w = ns.GROUP_LABEL[group], t = text, ts = time(), sys = true, pop = isGoodLoot(text) }, "groups", group)
            return
        end
        if ns.PLAYER_GROUPS[group] and readable(author) and type(author) == "string" and author ~= "" then
            fromPlayer(tabs, author, guid, text, "groups", group)
        else
            addToTabs(tabs, { w = ns.GROUP_LABEL[group] or group, t = text, ts = time(), sys = true }, "groups", group)
        end
    end
end

-- Named channels: General, Trade, any channel you joined, and community channels.
local function channelHandler(text, author, _, chanStr, _, _, _, _, chanName, _, _, guid)
    local raw = (readable(chanName) and chanName ~= "" and chanName) or chanStr
    local key = ns.ChanKey(raw)
    if not key then return end
    if ns.db.seenChannels[key] == nil then
        local shown = raw
        if readable(chanStr) and type(chanStr) == "string" then
            local club = chanStr:match("^Community:(%d+):")
            if club and C_Club and C_Club.GetClubInfo then
                local ok, info = pcall(C_Club.GetClubInfo, club)
                if ok and info and info.name then shown = info.name end
            end
        end
        ns.db.seenChannels[key] = (type(shown) == "string" and shown:gsub("%s+%-%s+.*$", "")) or key
    end
    local tabs = ns.chanTabs and ns.chanTabs[key]
    if tabs then fromPlayer(tabs, author, guid, text, "channels", key) end
end
H.CHAT_MSG_CHANNEL = channelHandler
H.CHAT_MSG_COMMUNITIES_CHANNEL = channelHandler
local function wowWhisper(text, other, guid, outgoing)
    if not readable(text) or not readable(other) then return end
    local name = ns.Short(other)
    if not name then return end
    ns.RefreshRoster()
    local known = ns.levels[name]
    local cls = classFromGUID(guid) or (known and known.cls)
    local c = ns.GetConvo("w:" .. name, { name = name, cls = cls, lvl = known and known.lvl })
    ns.AddMessage("whisper", { w = outgoing and UnitName("player") or name, cls = outgoing and select(2, UnitClass("player")) or cls,
                               lvl = outgoing and UnitLevel("player") or (known and known.lvl),
                               t = text, ts = time(), conv = c.key, me = outgoing })
end
function H.CHAT_MSG_WHISPER(text, other, _, _, _, _, _, _, _, _, _, guid) wowWhisper(text, other, guid, false) end
function H.CHAT_MSG_WHISPER_INFORM(text, other, _, _, _, _, _, _, _, _, _, guid) wowWhisper(text, other, guid, true) end

local function bnWhisper(text, sender, bnid, outgoing)
    if not readable(text) or not readable(bnid) or not bnid then return end
    local c = ns.GetConvo("b:" .. bnid, { bnid = bnid, bnName = readable(sender) and sender or nil })
    ns.RefreshBNConvo(c)
    ns.AddMessage("whisper", { w = outgoing and UnitName("player") or (c.bnName or "?"), bn = not outgoing,
                               cls = outgoing and select(2, UnitClass("player")) or c.cls,
                               lvl = outgoing and UnitLevel("player") or c.lvl,
                               t = text, ts = time(), conv = c.key, me = outgoing, bnchar = (not outgoing) and c.charName or nil })
end
function H.CHAT_MSG_BN_WHISPER(text, sender, _, _, _, _, _, _, _, _, _, _, bnid) bnWhisper(text, sender, bnid, false) end
function H.CHAT_MSG_BN_WHISPER_INFORM(text, sender, _, _, _, _, _, _, _, _, _, _, bnid) bnWhisper(text, sender, bnid, true) end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        XalsMumblingsDB = XalsMumblingsDB or {}
        XalsMumblingsCharDB = XalsMumblingsCharDB or {}
        for k, v in pairs(ns.DEFAULTS) do
            if XalsMumblingsDB[k] == nil then XalsMumblingsDB[k] = v end
        end
        ns.db = XalsMumblingsDB
        XalsMumblingsCharDB.log = XalsMumblingsCharDB.log or {}
        for _, k in ipairs(ns.ORDER) do XalsMumblingsCharDB.log[k] = XalsMumblingsCharDB.log[k] or {} end
        ns.log = XalsMumblingsCharDB.log
        local db = ns.db
        -- the width is now always "the widest a pill gets", so older saved choices of Dynamic move to it
        if not db.widthIsMax then
            db.widthMode = "fixed"
            db.widthIsMax = true
        end
        db.faded = db.faded or {}
        db.tabs = db.tabs or {}
        db.custom = db.custom or {}
        db.seenChannels = db.seenChannels or {}
        -- The Loot tab is each character's own. The first character keeps the choices already made,
        -- every other one starts fresh.
        if not XalsMumblingsCharDB.loot then
            XalsMumblingsCharDB.loot = (not db.lootSplit and db.tabs.loot) or defaultTabs().loot
            db.lootSplit = true
        end
        db.tabs.loot = XalsMumblingsCharDB.loot
        for k, d in pairs(defaultTabs()) do
            if not db.tabs[k] then db.tabs[k] = d end
            db.tabs[k].groups = db.tabs[k].groups or {}
            db.tabs[k].channels = db.tabs[k].channels or {}
        end
        -- Say shows on Main from now on (once; it can be unticked in Tab settings)
        if not db.sayOnMain then
            db.tabs.general.groups.SAY = true
            db.sayOnMain = true
        end
        for _, t in ipairs(db.custom) do
            db.tabs[t.id] = db.tabs[t.id] or { groups = {}, channels = {} }
            ns.unread[t.id] = ns.unread[t.id] or 0
            ns.log[t.id] = ns.log[t.id] or {}
        end
        ns.RebuildTabs()
        -- Listen for every chat event Blizzard sorts into the groups we offer (whispers are handled separately).
        if ChatTypeGroup then
            for group, events in pairs(ChatTypeGroup) do
                if ns.GROUP_LABEL[group] then
                    for _, e in ipairs(events) do
                        if e ~= "CHAT_MSG_CHANNEL" and e ~= "CHAT_MSG_COMMUNITIES_CHANNEL" and not H[e] then
                            EVENT_GROUP[e] = group
                            H[e] = groupHandler(e)
                        end
                    end
                end
            end
        end
        for e in pairs(H) do pcall(self.RegisterEvent, self, e) end
        self:RegisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        self:RegisterEvent("FRIENDLIST_UPDATE")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
    elseif event == "PLAYER_LOGIN" then
        if ns.Dock then ns.Dock:Init() end
        if ns.Panel then ns.Panel:Init() end
        if ns.SettingsInit then ns.SettingsInit() end
        if ns.ApplyBlizzardChat then ns.ApplyBlizzardChat() end
        if ns.Setup and not ns.db.setupDone then C_Timer.After(3, function() ns.Setup:Open(1) end) end
        if C_GuildInfo and C_GuildInfo.GuildRoster and IsInGuild and IsInGuild() then C_GuildInfo.GuildRoster() end
        if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    elseif event == "GUILD_ROSTER_UPDATE" or event == "FRIENDLIST_UPDATE" or event == "GROUP_ROSTER_UPDATE" then
        lastRoster = 0
    elseif H[event] then
        local ok, err = pcall(H[event], ...)
        if not ok and ns.debug then print("|cffb88c38Mumblings:|r " .. tostring(err)) end
    end
end)

------------------------------------------------------------------ sending
local function channelId(key)
    if not GetChannelList then return nil end
    local list = { GetChannelList() }
    for i = 1, #list, 3 do
        local id, name = list[i], list[i + 1]
        if type(name) == "string" and ns.ChanKey(name) == key then return id end
    end
end

function ns.Say(msg) print("|cffb88c38Mumblings:|r " .. msg) end

function ns.ToLabel(k, convo)
    if k == "whisper" then return "To " .. ns.ConvoLabel(convo) .. ":" end
    return "To " .. ns.CH[k].name .. ":"
end

-- Newer game versions moved sending; use the new call where it exists, the old one otherwise.
local function sendChat(...)
    if C_ChatInfo and C_ChatInfo.SendChatMessage then C_ChatInfo.SendChatMessage(...) else SendChatMessage(...) end
end
local function sendBN(id, text)
    if C_BattleNet and C_BattleNet.SendWhisper then C_BattleNet.SendWhisper(id, text) else BNSendWhisper(id, text) end
end

-- Send text typed in the oval to wherever this tab is set to send.
function ns.Send(k, text, convo)
    if not text or text == "" then return end
    if text:sub(1, 1) == "/" then
        local eb = ChatFrame1EditBox or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
        if eb and (eb.SendText or ChatEdit_SendText) then
            eb:SetText(text)
            if eb.SendText then eb:SendText(1) else ChatEdit_SendText(eb, 1) end
        end
        return
    end
    if k == "whisper" then
        if not convo then return end
        if convo.bnid then sendBN(convo.bnid, text) else sendChat(text, "WHISPER", nil, convo.name) end
        return
    end
    local cfg = ns.db.tabs[k]
    local to = cfg and cfg.sendTo
    if not to or to == "" then return end
    local key = to:match("^CHANNEL:(.+)$")
    if key then
        local id = channelId(key)
        if id then sendChat(text, "CHANNEL", nil, id)
        else ns.Say("You are not in the " .. ns.ChanLabel(key) .. " channel here.") end
    elseif to == "GUILD" then
        if IsInGuild and IsInGuild() then sendChat(text, "GUILD") else ns.Say("You are not in a guild.") end
    elseif to == "AUTO" then
        local ct
        if IsInRaid and IsInRaid() then ct = "RAID"
        elseif IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then ct = "INSTANCE_CHAT"
        elseif IsInGroup and IsInGroup() then ct = "PARTY" end
        if ct then sendChat(text, ct) else ns.Say("You are not in a group.") end
    else
        sendChat(text, to)   -- SAY, YELL, EMOTE, OFFICER, PARTY, RAID, RAID_WARNING, INSTANCE_CHAT
    end
end
------------------------------------------------------------------ rounded shapes
-- Rounded rectangle made of one disc texture (corners) and solid rects.
local DISC = MEDIA .. "Disc"
function ns.RoundRect(parent, sub, radius, inset)
    local rr = { tex = {}, corners = {}, rects = {} }
    inset = inset or 0
    local R = radius
    local function corner(point, l, r, t, b)
        local tx = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
        tx:SetTexture(DISC)
        tx:SetTexCoord(l, r, t, b)
        tx:SetSize(R, R)
        local sx = (point:find("LEFT") and inset or -inset)
        local sy = (point:find("TOP") and -inset or inset)
        tx:SetPoint(point, parent, point, sx, sy)
        rr.corners[#rr.corners + 1] = tx
        return tx
    end
    corner("TOPLEFT", 0, 0.5, 0, 0.5)
    corner("TOPRIGHT", 0.5, 1, 0, 0.5)
    corner("BOTTOMLEFT", 0, 0.5, 0.5, 1)
    corner("BOTTOMRIGHT", 0.5, 1, 0.5, 1)
    local function rect(p1, x1, y1, p2, x2, y2, h)
        local tx = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
        tx:SetColorTexture(1, 1, 1, 1)
        tx:SetPoint(p1, parent, p1, x1, y1)
        tx:SetPoint(p2, parent, p2, x2, y2)
        if h then tx:SetHeight(h) end
        rr.rects[#rr.rects + 1] = tx
    end
    rect("TOPLEFT", inset + R, -inset, "TOPRIGHT", -inset - R, -inset, R)
    rect("BOTTOMLEFT", inset + R, inset, "BOTTOMRIGHT", -inset - R, inset, R)
    rect("TOPLEFT", inset, -inset - R, "BOTTOMRIGHT", -inset, inset + R)
    function rr:SetColor(r, g, b, a)
        a = a or 1
        for _, tx in ipairs(self.corners) do tx:SetVertexColor(r, g, b, a) end
        for _, tx in ipairs(self.rects) do tx:SetColorTexture(r, g, b, a) end
    end
    function rr:SetShown(s)
        for _, tx in ipairs(self.corners) do tx:SetShown(s) end
        for _, tx in ipairs(self.rects) do tx:SetShown(s) end
    end
    return rr
end

-- Bordered rounded shape: border colour outside, fill colour inside.
function ns.Shape(parent, radius)
    local s = {}
    s.outer = ns.RoundRect(parent, 1, radius, 0)
    s.inner = ns.RoundRect(parent, 2, radius - 1, 1)
    function s:SetColors(fill, border)
        self.inner:SetColor(fill[1], fill[2], fill[3], fill[4] or 1)
        self.outer:SetColor(border[1], border[2], border[3], border[4] or 1)
    end
    return s
end

ns.COLORS = {
    bg = { 0.035, 0.035, 0.035, 0.96 },
    bgOn = { 0.082, 0.071, 0.039, 0.97 },
    line = { 0.16, 0.12, 0.05, 1 },
    acc = { 0.72, 0.55, 0.22, 1 },
    dim = { 0.54, 0.54, 0.60, 1 },
}
