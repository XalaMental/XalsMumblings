-- Settings.lua
-- Simple settings page in the Blizzard AddOns list, plus the /mum slash command.
local _, ns = ...
local C = ns.COLORS

local function apply()
    if ns.Panel then ns.Panel:Rebuild() end
end

local function makeButton(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 26)
    b.shape = ns.Shape(b, 13)
    b.fs = b:CreateFontString(nil, "OVERLAY")
    b.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    b.fs:SetPoint("CENTER")
    b.fs:SetText(text)
    function b:SetOn(on)
        self.on = on
        if on then
            self.shape:SetColors(C.bgOn, C.acc)
            self.fs:SetTextColor(1, 0.86, 0.5)
        else
            self.shape:SetColors(C.bg, C.line)
            self.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
        end
    end
    b:SetOn(false)
    b:SetScript("OnEnter", function(self) if not self.on then self.shape:SetColors(C.bg, C.acc) end end)
    b:SetScript("OnLeave", function(self) self:SetOn(self.on) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A plain game checkbox.
local function makeCheck(parent, get, set)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetChecked(get and get() or false)
    if set then c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end) end
    return c
end

-- One line in Tab settings: [Show] [Pop-up] name. Values: true = both, "quiet" = show only, false = neither.
local function makeChoice(parent, text)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(252, 24)
    row.show = makeCheck(row)
    row.show:SetPoint("LEFT", 0, 0)
    row.pop = makeCheck(row)
    row.pop:SetPoint("LEFT", 40, 0)
    row.fs = row:CreateFontString(nil, "OVERLAY")
    row.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    row.fs:SetTextColor(0.9, 0.88, 0.82)
    row.fs:SetPoint("LEFT", 72, 0)
    row.fs:SetWidth(178)
    row.fs:SetJustifyH("LEFT")
    row.fs:SetWordWrap(false)
    row.fs:SetText(text)
    row.show:SetScript("OnClick", function(self) row.onSet(self:GetChecked() and "quiet" or false) end)
    row.pop:SetScript("OnClick", function(self) row.onSet(self:GetChecked() and true or "quiet") end)
    function row:Set(v)
        self.show:SetChecked(v and true or false)
        self.pop:SetChecked(v == true)
    end
    return row
end

-- A section title with the "Show" and "Pop-up" headings over both columns.
local function makeSection(parent, title)
    local h = CreateFrame("Frame", nil, parent)
    h:SetSize(508, 36)
    local t = h:CreateFontString(nil, "OVERLAY")
    t:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    t:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
    t:SetPoint("TOPLEFT", 0, 0)
    t:SetText(title)
    for col = 0, 1 do
        for _, o in ipairs({ { "Show", 12 }, { "Pop-up", 52 } }) do
            local fs = h:CreateFontString(nil, "OVERLAY")
            fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 11, "")
            fs:SetTextColor(0.54, 0.54, 0.60)
            fs:SetPoint("TOP", h, "TOPLEFT", col * 256 + o[2], -20)
            fs:SetText(o[1])
        end
    end
    return h
end
local function makeSlider(parent, min, max, step, get, set, fmt)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(230, 16)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(0.16, 0.12, 0.05, 1)
    track:SetPoint("LEFT", s, "LEFT", 0, 0)
    track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    track:SetHeight(4)
    s:SetThumbTexture(ns.MEDIA .. "Disc")
    local th = s:GetThumbTexture()
    th:SetSize(16, 16)
    th:SetVertexColor(C.acc[1], C.acc[2], C.acc[3])
    s.val = s:CreateFontString(nil, "OVERLAY")
    s.val:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    s.val:SetPoint("LEFT", s, "RIGHT", 12, 0)
    s.val:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
    s.ready = false
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        self.val:SetText(fmt and fmt(v) or tostring(v))
        if self.ready then set(v) end
    end)
    s:SetValue(get())
    s.ready = true
    return s
end

local function label(parent, text, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", size or 14, "")
    fs:SetTextColor(r or 0.9, g or 0.88, b or 0.82)
    fs:SetText(text)
    return fs
end

-- Small grey help text that wraps inside the card instead of running off its edge.
local function desc(parent, text, x, y, width)
    local fs = label(parent, text, 12, 0.54, 0.54, 0.60)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetWidth(width or 508)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

local function card(parent, y, h)
    local c = CreateFrame("Frame", nil, parent)
    c:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
    c:SetSize(540, h)
    c.shape = ns.Shape(c, 14)
    c.shape:SetColors({ 0.05, 0.05, 0.055, 1 }, C.line)
    return c
end

-- shared with the setup walkthrough
ns.UI = { button = makeButton, check = makeCheck, slider = makeSlider, label = label, desc = desc, card = card }

-- Tabs: what each letter shows ---------------------------------------------------------------
local function knownChannels()
    local set, list = { general = true, trade = true }, {}
    if GetChannelList then
        local l = { GetChannelList() }
        for i = 1, #l, 3 do
            local n = l[i + 1]
            local k = type(n) == "string" and ns.ChanKey(n)
            if k then
                set[k] = true
                if not ns.db.seenChannels[k] then ns.db.seenChannels[k] = (n:gsub("%s+%-%s+.*$", "")) end
            end
        end
    end
    for k in pairs(ns.db.seenChannels) do set[k] = true end
    for k in pairs(set) do list[#list + 1] = k end
    table.sort(list)
    return list
end

local function applyTabs()
    ns.RebuildTabs()
    if ns.Dock then ns.Dock:RebuildLetters() end
end

local SEND_CHOICES = {
    { "", "Read only" }, { "SAY", "Say" }, { "YELL", "Yell" }, { "GUILD", "Guild" }, { "OFFICER", "Officer" },
    { "AUTO", "Group" }, { "CHANNEL", "A channel" },
}

local function buildTabs(ct, opts)
    opts = opts or {}
    local db = ns.db
    local card0 = CreateFrame("Frame", nil, ct)
    card0:SetPoint("TOPLEFT", ct, "TOPLEFT", 0, 0)
    card0:SetSize(540, 1400)
    desc(card0, "Pick a tab. Tick Show to list something on it, and Pop-up to have it pop out and count. Green or better loot pops up whenever Show is ticked.", 16, -12)

    local selected = opts.selected or "general"
    local tabBtns = {}
    local refresh

    -- selector row
    local selectorHost = CreateFrame("Frame", nil, card0)
    selectorHost:SetPoint("TOPLEFT", 16, -52)
    selectorHost:SetSize(508, 10)
    local d, whisperNote
    local function layoutSelector()
        for _, b in ipairs(tabBtns) do b:Hide() end
        local x, y = 0, 0
        local keys = {}
        for _, k in ipairs(ns.ORDER) do keys[#keys + 1] = k end
        keys[#keys + 1] = "+"
        for i, k in ipairs(keys) do
            local b = tabBtns[i]
            if not b then
                b = makeButton(selectorHost, "", 96, function() end)
                tabBtns[i] = b
            end
            local text = (k == "+") and "+ New tab" or ns.CH[k].name
            b.fs:SetText(text)
            b.key = k
            b:SetScript("OnClick", function()
                if k == "+" then
                    db.customN = (db.customN or 0) + 1
                    local id = "custom" .. db.customN
                    table.insert(db.custom, { id = id, name = "New tab", letter = "N", color = ns.TAB_COLORS[1] })
                    db.tabs[id] = { groups = {}, channels = {}, sendTo = "" }
                    ns.log[id] = {}
                    applyTabs()
                    selected = id
                else
                    selected = k
                end
                layoutSelector()
                refresh()
            end)
            if x + 100 > 508 then x = 0; y = y + 32 end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", selectorHost, "TOPLEFT", x, -y)
            b:Show()
            b:SetOn(k == selected)
            x = x + 102
        end
        selectorHost:SetHeight(y + 30)
        if opts.afterSelector then opts.afterSelector(y + 30) end
        if d then
            d:ClearAllPoints()
            d:SetPoint("TOPLEFT", card0, "TOPLEFT", 16, -(52 + y + 30 + 18))
        end
        if whisperNote then
            whisperNote:ClearAllPoints()
            whisperNote:SetPoint("TOPLEFT", card0, "TOPLEFT", 16, -(52 + y + 30 + 18))
        end
    end

    d = CreateFrame("Frame", nil, card0)
    d:SetPoint("TOPLEFT", card0, "TOPLEFT", 16, -140)
    d:SetSize(508, 1000)

    -- name, letter, colour (custom tabs only)
    local custom = CreateFrame("Frame", nil, d)
    custom:SetPoint("TOPLEFT", 0, 0)
    custom:SetSize(508, 70)
    local function edit(parent, w, maxLetters, onChange)
        local e = CreateFrame("EditBox", nil, parent)
        e:SetSize(w, 26)
        e:SetAutoFocus(false)
        e:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
        e:SetTextColor(0.9, 0.88, 0.82)
        e:SetTextInsets(10, 10, 0, 0)
        if maxLetters then e:SetMaxLetters(maxLetters) end
        e.shape = ns.Shape(e, 13)
        e.shape:SetColors(C.bg, C.line)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:SetScript("OnEnterPressed", e.ClearFocus)
        e:SetScript("OnTextChanged", function(self, user) if user then onChange(self:GetText()) end end)
        return e
    end
    local function customEntry()
        for _, t in ipairs(db.custom) do if t.id == selected then return t end end
    end
    label(custom, "Name", 13):SetPoint("TOPLEFT", 0, -6)
    local nameBox = edit(custom, 170, 20, function(v)
        local t = customEntry()
        if t then t.name = (v ~= "" and v) or "Tab"; applyTabs(); layoutSelector() end
    end)
    nameBox:SetPoint("TOPLEFT", 60, -2)
    label(custom, "Letter", 13):SetPoint("TOPLEFT", 252, -6)
    local letterBox = edit(custom, 60, 2, function(v)
        local t = customEntry()
        if t then t.letter = (v ~= "" and v:upper()) or "?"; applyTabs() end
    end)
    letterBox:SetPoint("TOPLEFT", 310, -2)
    local del = makeButton(custom, "Delete tab", 100, function()
        local t = customEntry()
        if not t then return end
        for i, v in ipairs(db.custom) do if v.id == t.id then table.remove(db.custom, i) break end end
        db.tabs[t.id] = nil
        if ns.log then ns.log[t.id] = nil end
        if ns.Panel and ns.Panel.open == t.id then ns.Panel:Close() end
        applyTabs()
        selected = "general"
        layoutSelector()
        refresh()
    end)
    del:SetPoint("TOPLEFT", 408, -1)
    label(custom, "Colour", 13):SetPoint("TOPLEFT", 0, -46)
    local swatches = {}
    for i, col in ipairs(ns.TAB_COLORS) do
        local b = CreateFrame("Button", nil, custom)
        b:SetSize(26, 26)
        b.shape = ns.Shape(b, 13)
        b.shape:SetColors({ col[1] * 0.5, col[2] * 0.5, col[3] * 0.5, 1 }, col)
        b:SetPoint("TOPLEFT", 60 + (i - 1) * 32, -38)
        b.col = col
        b:SetScript("OnClick", function()
            local t = customEntry()
            if t then t.color = col; applyTabs(); refresh() end
        end)
        swatches[i] = b
    end

    -- where typed text goes
    local sendHost = CreateFrame("Frame", nil, d)
    sendHost:SetPoint("TOPLEFT", 0, -84)
    sendHost:SetSize(508, 100)
    label(sendHost, "Typing here sends to", 13):SetPoint("TOPLEFT", 0, -6)
    local sendBtns = {}
    local function sendKey(cfg)
        local to = cfg.sendTo or ""
        if to:find("^CHANNEL:") then return "CHANNEL" end
        return to
    end
    for i, ch in ipairs(SEND_CHOICES) do
        local b = makeButton(sendHost, ch[2], 78, function()
            local cfg = db.tabs[selected]
            if not cfg then return end
            if ch[1] == "CHANNEL" then
                local first
                for _, k in ipairs(knownChannels()) do if cfg.channels[k] then first = k break end end
                if not first then ns.Say("Tick a channel below first, then pick A channel.") return end
                cfg.sendTo = "CHANNEL:" .. first
            else
                cfg.sendTo = ch[1]
            end
            refresh()
        end)
        b.val = ch[1]
        b:SetPoint("TOPLEFT", ((i - 1) % 6) * 84, -(math.floor((i - 1) / 6) * 32) - 28)
        sendBtns[i] = b
    end

    -- message types
    local typeHost = CreateFrame("Frame", nil, d)
    typeHost:SetPoint("TOPLEFT", 0, -196)
    typeHost:SetSize(508, 900)
    local groupBtns = {}
    local catLabels = {}
    local gy = 0
    for _, cat in ipairs(ns.GROUP_CATS) do
        local catLabel = makeSection(typeHost, cat[1])
        catLabel:SetPoint("TOPLEFT", 0, -gy)
        catLabel.cat, catLabel.homeY = cat[1], gy
        catLabels[#catLabels + 1] = catLabel
        gy = gy + 38
        local col = 0
        for _, g in ipairs(cat[2]) do
            if (not ChatTypeGroup) or ChatTypeGroup[g[1]] then
                local b = makeChoice(typeHost, g[2])
                b.onSet = function(v)
                    local cfg = db.tabs[selected]
                    if not cfg then return end
                    cfg.groups[g[1]] = v or nil
                    ns.RebuildTabs()
                    refresh()
                end
                b.group = g[1]
                b.cat, b.homeCol, b.homeY = cat[1], col, gy
                b:SetPoint("TOPLEFT", col * 256, -gy)
                groupBtns[#groupBtns + 1] = b
                col = col + 1
                if col == 2 then col = 0; gy = gy + 26 end
            end
        end
        if col ~= 0 then gy = gy + 26 end
        gy = gy + 8
    end
    -- kinds of item, on the Loot tab only
    local itemLabel = makeSection(typeHost, "Items")
    itemLabel:SetPoint("TOPLEFT", 0, 0)
    itemLabel:Hide()
    local itemBtns = {}
    for i, kind in ipairs(ns.ITEM_KINDS) do
        local b = makeChoice(typeHost, kind[2])
        b.onSet = function(v)
            local cfg = db.tabs.loot
            cfg.items[kind[1]] = v
            ns.SyncLootGroup(cfg)
            ns.RebuildTabs()
            refresh()
        end
        b.kind = kind[1]
        b:SetPoint("TOPLEFT", ((i - 1) % 2) * 256, -(38 + math.floor((i - 1) / 2) * 26))
        b:Hide()
        itemBtns[#itemBtns + 1] = b
    end
    local itemsH = 38 + math.ceil(#ns.ITEM_KINDS / 2) * 26 + 8   -- room the items take above Rewards
    local chanLabel = makeSection(typeHost, "Channels")
    local lootOnly = false
    chanLabel:SetPoint("TOPLEFT", 0, -gy)
    local chanBtns = {}
    local chanBase = gy + 38
    local chanY = chanBase
    local usedH = 0
    -- custom tabs only: type a channel or community name and add it to this tab
    local addHost = CreateFrame("Frame", nil, typeHost)
    addHost:SetPoint("TOPLEFT", typeHost, "TOPLEFT", 0, -(chanBase))
    addHost:SetSize(508, 34)
    local addBox = edit(addHost, 300, 40, function() end)
    addBox:SetPoint("TOPLEFT", 0, 0)
    local function addChannel()
        local cfg = db.tabs[selected]
        local name = (addBox:GetText() or ""):match("^%s*(.-)%s*$")
        if not cfg or name == "" then return end
        local k = ns.ChanKey(name)
        if not k then return end
        db.seenChannels[k] = name
        cfg.channels[k] = true
        addBox:SetText("")
        addBox:ClearFocus()
        ns.RebuildTabs()
        refresh()
        if GetChannelName and (GetChannelName(name) or 0) == 0 then
            ns.Say("Added " .. name .. " to this tab. Join it in game (/join " .. name .. ") so its messages arrive.")
        end
    end
    local addBtn = makeButton(addHost, "Add channel", 110, addChannel)
    addBtn:SetPoint("TOPLEFT", 312, 0)
    addBox:SetScript("OnEnterPressed", addChannel)
    local function layoutChannels()
        for _, b in ipairs(chanBtns) do b:Hide() end
        chanLabel:SetShown(not lootOnly)
        if lootOnly then addHost:Hide() return end
        local cfg = db.tabs[selected]
        local isCustom = customEntry() ~= nil
        addHost:SetShown(isCustom)
        chanY = chanBase + (isCustom and 44 or 0)
        local col, row = 0, 0
        for i, k in ipairs(knownChannels()) do
            local b = chanBtns[i]
            if not b then
                b = makeChoice(typeHost, "")
                chanBtns[i] = b
            end
            b.fs:SetText(ns.ChanLabel(k))
            b.onSet = function(v)
                local c2 = db.tabs[selected]
                if not c2 then return end
                c2.channels[k] = v or nil
                ns.RebuildTabs()
                refresh()
            end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", col * 256, -(chanY + row * 26))
            b:Set(cfg and cfg.channels[k] or false)
            b:Show()
            col = col + 1
            if col == 2 then col = 0; row = row + 1 end
        end
        usedH = chanY + (row + (col > 0 and 1 or 0)) * 26
    end
    whisperNote = desc(card0, "Whispers have their own letter. Pick a person from the W to open a conversation.", 16, -150)

    function refresh()
        local cfg = db.tabs[selected]
        for _, b in ipairs(tabBtns) do if b:IsShown() then b:SetOn(b.key == selected) end end
        local isWhisper = (selected == "whisper")
        whisperNote:SetShown(isWhisper)
        d:SetShown(not isWhisper)
        if isWhisper or not cfg then return end
        local t = customEntry()
        custom:SetShown(t ~= nil)
        if t then
            nameBox:SetText(t.name or "")
            letterBox:SetText(t.letter or "")
            for _, b in ipairs(swatches) do
                local tc = t.color or {}
                local on = (math.abs((tc[1] or -1) - b.col[1]) < 0.01 and math.abs((tc[2] or -1) - b.col[2]) < 0.01 and math.abs((tc[3] or -1) - b.col[3]) < 0.01)
                b.shape:SetColors(on and { b.col[1], b.col[2], b.col[3], 1 } or { b.col[1] * 0.5, b.col[2] * 0.5, b.col[3] * 0.5, 1 }, on and { 1, 1, 1, 1 } or b.col)
            end
        end
        lootOnly = (selected == "loot")
        sendHost:SetShown(not lootOnly)
        sendHost:ClearAllPoints()
        sendHost:SetPoint("TOPLEFT", d, "TOPLEFT", 0, t and -84 or 0)
        typeHost:ClearAllPoints()
        typeHost:SetPoint("TOPLEFT", d, "TOPLEFT", 0, lootOnly and 0 or (t and -196 or -112))
        local sk = sendKey(cfg)
        for _, b in ipairs(sendBtns) do b:SetOn(b.val == sk) end
        -- The Loot tab offers kinds of item, then the reward types
        itemLabel:SetShown(lootOnly)
        for _, b in ipairs(itemBtns) do
            b:SetShown(lootOnly)
            if lootOnly and cfg.items then b:Set(cfg.items[b.kind]) end
        end
        for _, l in ipairs(catLabels) do
            l:SetShown(not lootOnly or l.cat == "Rewards")
            if lootOnly then l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, -itemsH)
            else l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, -l.homeY) end
        end
        local lootIdx = 0
        for _, b in ipairs(groupBtns) do
            b:Set(cfg.groups[b.group] or false)
            b:ClearAllPoints()
            if lootOnly then
                local shown = b.cat == "Rewards" and b.group ~= "LOOT"   -- the item kinds replace "Loot"
                b:SetShown(shown)
                if shown then
                    b:SetPoint("TOPLEFT", (lootIdx % 2) * 256, -(itemsH + 38 + math.floor(lootIdx / 2) * 26))
                    lootIdx = lootIdx + 1
                end
            else
                b:Show()
                b:SetPoint("TOPLEFT", b.homeCol * 256, -b.homeY)
            end
        end
        layoutChannels()
        if lootOnly then usedH = itemsH + 38 + math.ceil(lootIdx / 2) * 26 end
        -- as tall as what is listed, so the window scrolls exactly that far
        local total = usedH + 320
        typeHost:SetHeight(usedH)
        card0:SetHeight(total)
        ct:SetHeight(total)
    end

    layoutSelector()
    refresh()
    return {
        height = 1500,
        select = function(id)
            selected = id
            layoutSelector()
            refresh()
        end,
        selected = function() return selected end,
    }
end
-- The tab settings panel: its own floating window, opened from the right-click menu or the settings page.
local tabPanel
function ns.OpenTabSettings(id)
    if not tabPanel then
        local m = CreateFrame("Frame", "XalsMumblingsTabSettings", UIParent)
        m:SetSize(590, 580)
        m:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        m:SetFrameStrata("DIALOG")
        m:SetMovable(true)
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        m:RegisterForDrag("LeftButton")
        m:SetScript("OnDragStart", function(s) s:StartMoving() end)
        m:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)
        m.shape = ns.Shape(m, 16)
        m.shape:SetColors({ 0.035, 0.035, 0.04, 0.98 }, C.acc)
        m.title = label(m, "Tab settings", 16, C.acc[1], C.acc[2], C.acc[3])
        m.title:SetPoint("TOPLEFT", 20, -18)
        local close = makeButton(m, "Close", 80, function() m:Hide() end)
        close:SetPoint("TOPRIGHT", -18, -14)
        local sf = CreateFrame("ScrollFrame", nil, m)
        sf:SetPoint("TOPLEFT", m, "TOPLEFT", 20, -58)
        sf:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -26, 20)
        local ct = CreateFrame("Frame", nil, sf)
        ct:SetSize(540, 1500)
        sf:SetScrollChild(ct)
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(s, d)
            local range = s:GetVerticalScrollRange() or 0
            s:SetVerticalScroll(math.max(0, math.min(range, (s:GetVerticalScroll() or 0) - d * 40)))
        end)
        m.sf = sf
        m.handle = buildTabs(ct, { selected = id })
        m:Hide()
        if UISpecialFrames then table.insert(UISpecialFrames, "XalsMumblingsTabSettings") end
        tabPanel = m
    end
    if id and tabPanel.handle then tabPanel.handle.select(id) end
    tabPanel.sf:SetVerticalScroll(0)
    tabPanel:Show()
    tabPanel:Raise()
end

local function build(host)
    local sf = CreateFrame("ScrollFrame", nil, host)
    sf:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -80)
    sf:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -28, 12)
    local ct = CreateFrame("Frame", nil, sf)
    ct:SetSize(560, 820)
    sf:SetScrollChild(ct)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(s, d)
        local range = s:GetVerticalScrollRange() or 0
        s:SetVerticalScroll(math.max(0, math.min(range, (s:GetVerticalScroll() or 0) - d * 40)))
    end)

    local title = label(host, "Xal's Mumblings", 20, C.acc[1], C.acc[2], C.acc[3])
    title:SetPoint("TOPLEFT", host, "TOPLEFT", 16, -16)
    local sub = label(host, "Chat that stays out of your way.", 13, 0.54, 0.54, 0.60)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

    local db = ns.db

    -- Message look (laid out as in the mockup: size, style, font, then a preview)
    local c1 = card(ct, 0, 270)
    label(c1, "Message text", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    local pv
    local function updatePreview()
        if not pv then return end
        local file, size = ns.MsgFontFile(), db.size
        pv.name:SetFont(file, math.floor(size * 0.96 + 0.5), "")
        pv.name:SetTextColor(0, 0.44, 0.87)
        pv.name:SetText("Thrallbro")
        pv.cls:SetFont(file, math.max(8, math.floor(size * 0.81 + 0.5)), "")
        pv.cls:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        pv.cls:SetText("Shaman <24>")
        pv.tx:SetFont(file, size, "")
        pv.tx:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
        pv.tx:SetText("anyone doing the Deadmines run? LFM, need a healer.")
    end
    local function applyLook() apply() updatePreview() end
    label(c1, "Text size", 13):SetPoint("TOPLEFT", 16, -52)
    makeSlider(c1, 10, 24, 1, function() return db.size end, function(v) db.size = v applyLook() end, function(v) return v .. " pt" end)
        :SetPoint("TOPLEFT", 130, -54)
    label(c1, "Font style", 13):SetPoint("TOPLEFT", 16, -92)
    label(c1, "Font", 13):SetPoint("TOPLEFT", 16, -130)
    local pick
    if ns.MakeFontPickers then
        pick = ns.MakeFontPickers(c1, 230, 230, applyLook)
        pick.style:SetPoint("TOPLEFT", 130, -86)
        pick.font:SetPoint("TOPLEFT", 130, -124)
    end
    label(c1, "Preview", 11, 0.54, 0.54, 0.60):SetPoint("TOPLEFT", 16, -166)
    pv = CreateFrame("Frame", nil, c1)
    pv:SetSize(500, 70)
    pv:SetPoint("TOPLEFT", 16, -182)
    pv.shape = ns.Shape(pv, 18)
    pv.shape:SetColors(C.bg, { C.acc[1], C.acc[2], C.acc[3], 0.4 })
    pv.name = pv:CreateFontString(nil, "OVERLAY")
    pv.name:SetPoint("TOPLEFT", 16, -10)
    pv.cls = pv:CreateFontString(nil, "OVERLAY")
    pv.cls:SetPoint("LEFT", pv.name, "RIGHT", 7, 0)
    pv.tx = pv:CreateFontString(nil, "OVERLAY")
    pv.tx:SetPoint("TOPLEFT", pv.name, "BOTTOMLEFT", 0, -4)
    pv.tx:SetWidth(468)
    pv.tx:SetJustifyH("LEFT")
    pv.tx:SetWordWrap(true)
    c1:HookScript("OnShow", function() if pick then pick.Refresh() end updatePreview() end)
    updatePreview()
    -- Timing
    local c2 = card(ct, 286, 204)
    label(c2, "Timing and log", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    desc(c2, "The two timers only apply when your letters are tucked into the bubble. With the letters out, chat stays open.", 16, -166)
    label(c2, "Pill stays for", 13):SetPoint("TOPLEFT", 16, -54)
    makeSlider(c2, 0.5, 10, 0.5, function() return db.pillSeconds end, function(v) db.pillSeconds = v end, function(v) return v .. " s" end)
        :SetPoint("TOPLEFT", 180, -56)
    label(c2, "Chat retracts after", 13):SetPoint("TOPLEFT", 16, -94)
    makeSlider(c2, 3, 30, 1, function() return db.retractSeconds end, function(v) db.retractSeconds = v end, function(v) return v .. " s" end)
        :SetPoint("TOPLEFT", 180, -96)
    label(c2, "Keep chat log", 13):SetPoint("TOPLEFT", 16, -136)
    local logBtns = {}
    local lx = 180
    for _, n in ipairs({ 200, 500, 1000, 2000 }) do
        local b = makeButton(c2, n .. " lines", 78, function()
            db.logLines = n
            for _, o in ipairs(logBtns) do o:SetOn(o.n == db.logLines) end
        end)
        b.n = n
        b:SetPoint("TOPLEFT", lx, -132)
        b:SetOn(db.logLines == n)
        logBtns[#logBtns + 1] = b
        lx = lx + 84
    end

    -- Position and default chat
    local c3 = card(ct, 506, 214)
    label(c3, "Position and default chat", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c3, "Chat position", 13):SetPoint("TOPLEFT", 16, -56)
    local lock = makeCheck(c3, function() return db.locked end, function(v) ns.Dock:SetLocked(v) end)
    lock:SetPoint("TOPLEFT", 190, -52)
    label(c3, "Locked", 13):SetPoint("LEFT", lock, "RIGHT", 4, 0)
    lock:SetScript("OnShow", function(self) self:SetChecked(db.locked) end)
    local reset = makeButton(c3, "Reset position", 120, function() ns.Dock:ResetPosition() end)
    reset:SetPoint("TOPLEFT", 312, -52)
    desc(c3, "Unlock, then drag the small circle that appears over the chat bubble. Right-click the circle to lock it again.", 16, -92)
    label(c3, "Blizzard chat window", 13):SetPoint("TOPLEFT", 16, -148)
    local hide = makeCheck(c3, function() return db.hideBlizzard end, function(v)
        db.hideBlizzard = v
        ns.ApplyBlizzardChat()
    end)
    hide:SetPoint("TOPLEFT", 190, -144)
    label(c3, "Hidden", 13):SetPoint("LEFT", hide, "RIGHT", 4, 0)
    desc(c3, "Hide Blizzard's chat window so Mumblings is the only chat you see.", 16, -182)

    -- Tabs
    local c4 = card(ct, 736, 130)
    label(c4, "Tabs", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    local openTabs = makeButton(c4, "Open tab settings", 150, function() ns.OpenTabSettings() end)
    openTabs:SetPoint("TOPLEFT", 16, -48)
    desc(c4, "Choose what each letter shows and make your own tabs. You can also right-click a letter on screen and pick Tab settings.", 16, -86)

    -- Group finding
    local c5 = card(ct, 882, 130)
    label(c5, "Group finding", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c5, "Whisper and Invite buttons", 13):SetPoint("TOPLEFT", 16, -56)
    local lfg = makeCheck(c5, function() return db.lfgButtons ~= false end, function(v) db.lfgButtons = v end)
    lfg:SetPoint("TOPLEFT", 240, -52)
    desc(c5, "Every line from another player ends with [w] and [inv] links inside the bubble.", 16, -90)

    -- Typing
    local c6 = card(ct, 1028, 130)
    label(c6, "Typing", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c6, "Close the bar if you start running", 13):SetPoint("TOPLEFT", 16, -56)
    local mg = makeCheck(c6, function() return db.moveGuard ~= false end, function(v) db.moveGuard = v end)
    mg:SetPoint("TOPLEFT", 300, -52)
    desc(c6, "If the chat bar fills with www or wwaa because you forgot it was open, it clears and closes by itself.", 16, -90)

    -- Channel letters and the setup walkthrough
    local nLet = #ns.ORDER
    local rowsN = math.ceil(nLet / 2)
    local c7h = 92 + rowsN * 32 + 62
    local c7 = card(ct, 1174, c7h)
    label(c7, "Channel letters", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    desc(c7, "Untick a letter to fade it when it is quiet. It still works and lights up when a message arrives. Nothing is thrown away.", 16, -44)
    for i, k in ipairs(ns.ORDER) do
        local ch = ns.CH[k]
        local x = 16 + ((i - 1) % 2) * 260
        local y = -92 - math.floor((i - 1) / 2) * 32
        local cb = makeCheck(c7, function() return not (db.faded and db.faded[k]) end, function(v)
            db.faded = db.faded or {}
            db.faded[k] = (not v) or nil
            if ns.Dock then ns.Dock:Refresh() end
        end)
        cb:SetPoint("TOPLEFT", x, y)
        local fs = label(c7, ch.name, 13, ch.c[1], ch.c[2], ch.c[3])
        fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end
    local setupBtn = makeButton(c7, "Setup walkthrough", 160, function() if ns.Setup then ns.Setup:Open(1) end end)
    setupBtn:SetPoint("TOPLEFT", 16, -(92 + rowsN * 32 + 14))
    -- Spam filter
    local c8y = 1174 + c7h + 16
    local c8 = card(ct, c8y, 156)
    label(c8, "Spam filter", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    local spamCb = makeCheck(c8, function() return db.spamOn end, function(v) db.spamOn = v end)
    spamCb:SetPoint("TOPLEFT", 16, -40)
    label(c8, "Hide repeated ads and blocked words in Main and Trade", 13):SetPoint("LEFT", spamCb, "RIGHT", 4, 0)
    desc(c8, "Blocked words or phrases, separated by commas:", 16, -76)
    local words = CreateFrame("EditBox", nil, c8)
    words:SetSize(500, 26)
    words:SetPoint("TOPLEFT", 16, -102)
    words:SetAutoFocus(false)
    words:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    words:SetTextColor(0.9, 0.88, 0.82)
    words:SetTextInsets(10, 10, 0, 0)
    words.shape = ns.Shape(words, 13)
    words.shape:SetColors(C.bg, C.line)
    words:SetText(db.spamWords or "")
    words:SetScript("OnEscapePressed", words.ClearFocus)
    words:SetScript("OnEnterPressed", words.ClearFocus)
    words:SetScript("OnTextChanged", function(self, user) if user then db.spamWords = self:GetText() end end)
    -- Name pop-up
    local c9y = c8y + 156 + 16
    local c9 = card(ct, c9y, 156)
    label(c9, "Your name", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    local nameCb = makeCheck(c9, function() return db.namePop end, function(v) db.namePop = v end)
    nameCb:SetPoint("TOPLEFT", 16, -40)
    label(c9, "Pop up when someone says your name", 13):SetPoint("LEFT", nameCb, "RIGHT", 4, 0)
    desc(c9, "Your own words too, such as a nickname, separated by commas:", 16, -76)
    local mine = CreateFrame("EditBox", nil, c9)
    mine:SetSize(500, 26)
    mine:SetPoint("TOPLEFT", 16, -102)
    mine:SetAutoFocus(false)
    mine:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    mine:SetTextColor(0.9, 0.88, 0.82)
    mine:SetTextInsets(10, 10, 0, 0)
    mine.shape = ns.Shape(mine, 13)
    mine.shape:SetColors(C.bg, C.line)
    mine:SetText(db.nameWords or "")
    mine:SetScript("OnEscapePressed", mine.ClearFocus)
    mine:SetScript("OnEnterPressed", mine.ClearFocus)
    mine:SetScript("OnTextChanged", function(self, user) if user then db.nameWords = self:GetText() end end)
    ct:SetHeight(c9y + 156 + 24)
end
function ns.OpenSettings()
    if not ns.category then return end
    if Settings and Settings.OpenToCategory then
        if ns.category.GetID then Settings.OpenToCategory(ns.category:GetID()) else Settings.OpenToCategory(ns.category) end
    end
end

function ns.SettingsInit()
    local host = CreateFrame("Frame")
    host.name = "Xal's Mumblings"
    local built = false
    host:SetScript("OnShow", function(self)
        if not built then built = true build(self) end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(host, host.name)
        Settings.RegisterAddOnCategory(cat)
        ns.category = cat
    end
end

SLASH_XALSMUMBLINGS1 = "/mumblings"
SLASH_XALSMUMBLINGS2 = "/mum"
SlashCmdList["XALSMUMBLINGS"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "lock" then
        ns.Dock:SetLocked(true)
        ns.Say("Locked.")
    elseif msg == "unlock" then
        ns.Dock:SetLocked(false)
        ns.Say("Unlocked. Drag the highlighted box, then type /mum lock.")
    elseif msg == "reset" then
        ns.Dock:ResetPosition()
        ns.Say("Position reset.")
    elseif msg == "setup" then
        if ns.Setup then ns.Setup:Open(1) end
    elseif msg == "chat" then
        ns.db.hideBlizzard = not ns.db.hideBlizzard
        ns.ApplyBlizzardChat()
        ns.Say(ns.db.hideBlizzard and "Blizzard chat window hidden." or "Blizzard chat window shown.")
    else
        ns.OpenSettings()
    end
end
