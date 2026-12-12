-- Settings.lua
-- Simple settings page in the Blizzard AddOns list, plus the /mum slash command.
local _, ns = ...
local C = ns.COLORS

local function apply()
    if ns.Panel then ns.Panel:Rebuild() end
end

-- Width guide: a shaded block over where the chat sits, shown while the width slider is used ------
local guide
local guideTimer
local function widthGuide(hold)
    local P = ns.Panel
    if not (P and P.frame) then return end
    local db = ns.db
    if not guide then
        guide = CreateFrame("Frame", nil, UIParent)
        guide:SetFrameStrata("HIGH")
        guide.fill = guide:CreateTexture(nil, "BACKGROUND")
        guide.fill:SetAllPoints()
        guide.fill:SetColorTexture(0.5, 0.5, 0.55, 0.45)
        guide.edge = guide:CreateTexture(nil, "BORDER")
        guide.edge:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 0.9)
        guide.edge:SetWidth(2)
        guide.edge:SetPoint("TOPRIGHT")
        guide.edge:SetPoint("BOTTOMRIGHT")
        guide.base = guide:CreateTexture(nil, "BORDER")
        guide.base:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 0.5)
        guide.base:SetHeight(1)
        guide.base:SetPoint("BOTTOMLEFT")
        guide.base:SetPoint("BOTTOMRIGHT")
        guide.fs = guide:CreateFontString(nil, "OVERLAY")
        guide.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 14, "")
        guide.fs:SetTextColor(1, 0.86, 0.5)
        guide.fs:SetPoint("TOP", guide, "TOP", 0, -12)
    end
    local w = db.fixedWidth
    guide:ClearAllPoints()
    guide:SetPoint("BOTTOMLEFT", P.frame, "BOTTOMLEFT", 0, 0)
    guide:SetSize(w, P:MaxLogHeight() + 38 + 12)
    guide.fs:SetText(w .. " px" .. (db.widthMode == "fixed" and "" or "  (Fixed mode only)"))
    guide:Show()
    if guideTimer then guideTimer:Cancel() guideTimer = nil end
    if not hold then
        guideTimer = C_Timer.NewTimer(1.5, function() guide:Hide() guideTimer = nil end)
    end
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
    desc(card0, "Pick a tab. Click a message type or channel once to show it, again to show it quietly (kept in the log, no count or pop-out), and again to remove it.", 16, -12)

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
        local catLabel = label(typeHost, cat[1], 13, C.acc[1], C.acc[2], C.acc[3])
        catLabel:SetPoint("TOPLEFT", 0, -gy)
        catLabel.cat, catLabel.homeY = cat[1], gy
        catLabels[#catLabels + 1] = catLabel
        gy = gy + 24
        local col = 0
        for _, g in ipairs(cat[2]) do
            if (not ChatTypeGroup) or ChatTypeGroup[g[1]] then
                local b = makeButton(typeHost, g[2], 164, function()
                    local cfg = db.tabs[selected]
                    if not cfg then return end
                    local cur = cfg.groups[g[1]]
                    cfg.groups[g[1]] = (not cur and true) or (cur == true and "quiet") or nil
                    ns.RebuildTabs()
                    refresh()
                end)
                b.group = g[1]
                b.baseText = g[2]
                b.cat, b.homeCol, b.homeY = cat[1], col, gy
                b:SetPoint("TOPLEFT", col * 170, -gy)
                groupBtns[#groupBtns + 1] = b
                col = col + 1
                if col == 3 then col = 0; gy = gy + 30 end
            end
        end
        if col ~= 0 then gy = gy + 30 end
        gy = gy + 8
    end
    local chanLabel = label(typeHost, "Channels", 13, C.acc[1], C.acc[2], C.acc[3])
    local lootOnly = false
    chanLabel:SetPoint("TOPLEFT", 0, -gy)
    local chanBtns = {}
    local chanBase = gy + 24
    local chanY = chanBase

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
                b = makeButton(typeHost, "", 164, function() end)
                chanBtns[i] = b
            end
            local cv = cfg and cfg.channels[k]
            b.fs:SetText(ns.ChanLabel(k) .. (cv == "quiet" and " - quiet" or ""))
            b:SetScript("OnClick", function()
                local c2 = db.tabs[selected]
                if not c2 then return end
                local cur = c2.channels[k]
                c2.channels[k] = (not cur and true) or (cur == true and "quiet") or nil
                ns.RebuildTabs()
                refresh()
            end)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", col * 170, -(chanY + row * 30))
            b:SetOn(cfg and cfg.channels[k] and true or false)
            b:Show()
            col = col + 1
            if col == 3 then col = 0; row = row + 1 end
        end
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
        -- The Loot tab only offers the reward types, listed from the top
        for _, l in ipairs(catLabels) do
            l:SetShown(not lootOnly or l.cat == "Rewards")
            if lootOnly then l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, 0)
            else l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, -l.homeY) end
        end
        local lootIdx = 0
        for _, b in ipairs(groupBtns) do
            local v = cfg.groups[b.group]
            b:SetOn(v and true or false)
            b.fs:SetText(b.baseText .. (v == "quiet" and " - quiet" or ""))
            b:ClearAllPoints()
            if lootOnly then
                b:SetShown(b.cat == "Rewards")
                if b.cat == "Rewards" then
                    b:SetPoint("TOPLEFT", (lootIdx % 3) * 170, -(24 + math.floor(lootIdx / 3) * 30))
                    lootIdx = lootIdx + 1
                end
            else
                b:Show()
                b:SetPoint("TOPLEFT", b.homeCol * 170, -b.homeY)
            end
        end
        layoutChannels()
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

    -- Message look
    local c1 = card(ct, 0, 252)
    label(c1, "Message text", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c1, "Font", 13):SetPoint("TOPLEFT", 16, -52)
    local fontBtns = {}
    local fx = 130
    for _, f in ipairs(ns.MSG_FONTS) do
        local b = makeButton(c1, f.name, 100, function()
            db.font = f.key
            for _, o in ipairs(fontBtns) do o:SetOn(o.key == db.font) end
            apply()
        end)
        b.key = f.key
        b.fs:SetFont(f.file, 13, "")
        b:SetPoint("TOPLEFT", fx, -48)
        b:SetOn(db.font == f.key)
        fontBtns[#fontBtns + 1] = b
        fx = fx + 106
        if fx > 460 then fx = 130 end
    end
    label(c1, "Text size", 13):SetPoint("TOPLEFT", 16, -94)
    makeSlider(c1, 10, 24, 1, function() return db.size end, function(v) db.size = v apply() end, function(v) return v .. " pt" end)
        :SetPoint("TOPLEFT", 130, -96)
    label(c1, "Width", 13):SetPoint("TOPLEFT", 16, -134)
    local dyn, fix
    local function setMode(m)
        db.widthMode = m
        dyn:SetOn(m == "dynamic")
        fix:SetOn(m == "fixed")
        apply()
    end
    dyn = makeButton(c1, "Dynamic", 100, function() setMode("dynamic") end)
    dyn:SetPoint("TOPLEFT", 130, -130)
    fix = makeButton(c1, "Fixed", 100, function() setMode("fixed") end)
    fix:SetPoint("TOPLEFT", 236, -130)
    dyn:SetOn(db.widthMode == "dynamic")
    fix:SetOn(db.widthMode == "fixed")
    desc(c1, "Dynamic grows with the message. Fixed keeps every pill that wide and wraps the text.", 16, -168)
    label(c1, "Fixed width", 13):SetPoint("TOPLEFT", 16, -214)
    local wSlider
    wSlider = makeSlider(c1, 220, 600, 10, function() return db.fixedWidth end, function(v) db.fixedWidth = v widthGuide(wSlider and (wSlider.dragging or wSlider:IsMouseOver())) apply() end, function(v) return v .. " px" end)
    wSlider:SetPoint("TOPLEFT", 130, -216)
    wSlider:HookScript("OnMouseDown", function(s) s.dragging = true widthGuide(true) end)
    wSlider:HookScript("OnMouseUp", function(s) s.dragging = false widthGuide(wSlider:IsMouseOver()) end)
    wSlider:HookScript("OnEnter", function() widthGuide(true) end)
    wSlider:HookScript("OnLeave", function(s) if not s.dragging then widthGuide(false) end end)
    c1:HookScript("OnHide", function() if guide then guide:Hide() end end)

    -- Timing
    local c2 = card(ct, 268, 180)
    label(c2, "Timing and log", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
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
    local c3 = card(ct, 464, 214)
    label(c3, "Position and default chat", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c3, "Chat position", 13):SetPoint("TOPLEFT", 16, -56)
    local lock
    lock = makeButton(c3, db.locked and "Locked" or "Unlocked", 110, function()
        ns.Dock:SetLocked(not db.locked)
        lock.fs:SetText(db.locked and "Locked" or "Unlocked")
        lock:SetOn(not db.locked)
    end)
    lock:SetPoint("TOPLEFT", 190, -52)
    lock:SetOn(not db.locked)
    local reset = makeButton(c3, "Reset position", 120, function() ns.Dock:ResetPosition() end)
    reset:SetPoint("TOPLEFT", 312, -52)
    desc(c3, "Unlock, then drag the small circle that appears over the chat bubble. Right-click the circle to lock it again.", 16, -92)
    label(c3, "Default chat window", 13):SetPoint("TOPLEFT", 16, -148)
    local hide
    hide = makeButton(c3, db.hideBlizzard and "Hidden" or "Shown", 110, function()
        db.hideBlizzard = not db.hideBlizzard
        hide.fs:SetText(db.hideBlizzard and "Hidden" or "Shown")
        hide:SetOn(db.hideBlizzard)
        ns.ApplyBlizzardChat()
    end)
    hide:SetPoint("TOPLEFT", 190, -144)
    hide:SetOn(db.hideBlizzard)
    desc(c3, "Hide Blizzard's chat window so Mumblings is the only chat you see.", 16, -182)

    -- Tabs
    local c4 = card(ct, 694, 130)
    label(c4, "Tabs", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    local openTabs = makeButton(c4, "Open tab settings", 150, function() ns.OpenTabSettings() end)
    openTabs:SetPoint("TOPLEFT", 16, -48)
    desc(c4, "Choose what each letter shows and make your own tabs. You can also right-click a letter on screen and pick Tab settings.", 16, -86)

    -- Group finding
    local c5 = card(ct, 840, 130)
    label(c5, "Group finding", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c5, "Whisper and Invite buttons", 13):SetPoint("TOPLEFT", 16, -56)
    local lfg
    lfg = makeButton(c5, db.lfgButtons ~= false and "On" or "Off", 80, function()
        db.lfgButtons = not (db.lfgButtons ~= false)
        lfg.fs:SetText(db.lfgButtons and "On" or "Off")
        lfg:SetOn(db.lfgButtons)
    end)
    lfg:SetPoint("TOPLEFT", 240, -52)
    lfg:SetOn(db.lfgButtons ~= false)
    desc(c5, "Every line from another player ends with [w] and [inv] links inside the bubble.", 16, -90)

    -- Typing
    local c6 = card(ct, 986, 130)
    label(c6, "Typing", 14, C.acc[1], C.acc[2], C.acc[3]):SetPoint("TOPLEFT", 16, -14)
    label(c6, "Close the bar if you start running", 13):SetPoint("TOPLEFT", 16, -56)
    local mg
    mg = makeButton(c6, db.moveGuard ~= false and "On" or "Off", 80, function()
        db.moveGuard = not (db.moveGuard ~= false)
        mg.fs:SetText(db.moveGuard and "On" or "Off")
        mg:SetOn(db.moveGuard)
    end)
    mg:SetPoint("TOPLEFT", 300, -52)
    mg:SetOn(db.moveGuard ~= false)
    desc(c6, "If the chat bar fills with www or wwaa because you forgot it was open, it clears and closes by itself.", 16, -90)
    ct:SetHeight(986 + 130 + 24)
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
    elseif msg == "chat" then
        ns.db.hideBlizzard = not ns.db.hideBlizzard
        ns.ApplyBlizzardChat()
        ns.Say(ns.db.hideBlizzard and "Default chat window hidden." or "Default chat window shown.")
    else
        ns.OpenSettings()
    end
end
