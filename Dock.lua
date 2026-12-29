-- Dock.lua
-- The idle chat bubble and the column of channel letters on the left edge.
local _, ns = ...
local Dock = {}
ns.Dock = Dock
local C = ns.COLORS

local STEP = 46
local LETTER_X = 50   -- the letters stand in their own column, to the right of the bubble

local function bounce(frame, from, to, dur)
    local ag = frame:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    if a.SetFromAlpha then a:SetFromAlpha(from); a:SetToAlpha(to) else a:SetChange(to - from) end
    a:SetDuration(dur)
    ag:SetLooping("BOUNCE")
    return ag
end

local function makeLetter(parent, k)
    local ch = ns.CH[k]
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(42, 40)
    b.shape = ns.Shape(b, 20)
    b.shape:SetColors(C.bg, C.line)
    if ch.art then
        -- the original hand-made letter picture
        b.fs = b:CreateTexture(nil, "OVERLAY")
        b.fs:SetTexture(ns.MEDIA .. "Letter_" .. ch.art)
        b.fs:SetSize(32, 32)
        b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    else
        b.fs = b:CreateFontString(nil, "OVERLAY")
        b.fs:SetFont(ns.LETTER_FONT, (#ch.l > 1) and 18 or 26, "OUTLINE")
        b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.fs:SetText(ch.l)
        b.fs:SetTextColor(ch.c[1], ch.c[2], ch.c[3])
    end
    b.count = b:CreateFontString(nil, "OVERLAY")
    b.count:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
    b.count:SetPoint("LEFT", b, "LEFT", 9, 0)
    b.count:SetTextColor(ch.c[1], ch.c[2], ch.c[3])
    b.flash = bounce(b, 1, 0.4, 0.5)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then Dock:ShowContext(self) else ns.Panel:ClickLetter(k) end
    end)
    b:SetScript("OnEnter", function(self)
        self.shape:SetColors(C.bgOn, ch.c)
        if not self.flash:IsPlaying() then self:SetAlpha(1) end
    end)
    b:SetScript("OnLeave", function() Dock:Paint(k) end)
    b.key = k
    return b
end

function Dock:Paint(k)
    local b = self.letters[k]
    if not b then return end
    local isOpen = ns.Panel and ns.Panel.open == k
    if isOpen then b.shape:SetColors(C.bgOn, ns.CH[k].c) else b.shape:SetColors(C.bg, C.line) end
    -- a letter set to fade sits quietly until you open it or something arrives for it
    if not b.flash:IsPlaying() then
        local faded = ns.db.faded and ns.db.faded[k] and not isOpen and (ns.unread[k] or 0) == 0
        b:SetAlpha(faded and 0.18 or 1)
    end
end

-- Letters set to fade sit above the ones that don't; the ones that stay lit keep the bottom.
local function orderedKeys()
    local lit, dim = {}, {}
    for _, k in ipairs(ns.ORDER) do
        if ns.db.faded and ns.db.faded[k] then dim[#dim + 1] = k else lit[#lit + 1] = k end
    end
    for _, k in ipairs(dim) do lit[#lit + 1] = k end
    return lit
end

-- A soft glow on the bubble, used by the setup walkthrough.
function Dock:GlowBubble(on)
    local b = self.bubble
    if not b then return end
    if not b.glow then
        b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
        b.glow:SetTexture(ns.MEDIA .. "Disc")
        b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -10, 10)
        b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 10, -10)
        b.glow:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 0.55)
        b.glowAnim = bounce(b, 1, 0.55, 0.7)
    end
    b.glow:SetShown(on and true or false)
    if on then
        if not b.glowAnim:IsPlaying() then b.glowAnim:Play() end
    else
        b.glowAnim:Stop()
        b:SetAlpha(1)
    end
end

function Dock:Init()
    local db = ns.db
    local a = CreateFrame("Frame", "XalsMumblingsDock", UIParent)
    a:SetSize(40, 40)
    a:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", db.x, db.y)
    a:SetMovable(true)
    a:SetClampedToScreen(true)
    a:SetFrameStrata("MEDIUM")
    self.anchor = a

    -- Idle bubble
    local bub = CreateFrame("Button", nil, a)
    bub:SetSize(44, 44)
    bub:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", -2, -2)
    bub.shape = ns.Shape(bub, 22)
    bub.shape:SetColors(C.bg, C.line)
    local ic = bub:CreateTexture(nil, "OVERLAY")
    ic:SetTexture(ns.MEDIA .. "Bubble")
    ic:SetSize(30, 30)
    ic:SetPoint("CENTER")
    bub:SetScript("OnEnter", function(s) s.shape:SetColors(C.bg, C.acc) end)
    bub:SetScript("OnLeave", function(s) s.shape:SetColors(C.bg, C.line) end)
    bub:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bub:SetScript("OnClick", function(btnFrame, btn)
        if btn == "RightButton" then Dock:ShowContext(btnFrame) else Dock:ToggleTuck() end
    end)
    self.bubble = bub

    self.circles = {}

    -- Letters
    self.letters = {}
    self:RebuildLetters()

    -- Move handle, only while unlocked
    local ov = CreateFrame("Frame", nil, a)
    ov:SetFrameLevel(a:GetFrameLevel() + 20)
    ov:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", -2, -2)
    ov:SetSize(44, 44)
    ov.shape = ns.Shape(ov, 22)
    ov.shape:SetColors({ 0.30, 0.22, 0.08, 0.92 }, { 1, 0.86, 0.5, 1 })
    ov.arrows = ov:CreateTexture(nil, "OVERLAY")
    ov.arrows:SetTexture(ns.MEDIA .. "Chevron")
    ov.arrows:SetSize(26, 26)
    ov.arrows:SetPoint("CENTER")
    ov.arrows:SetVertexColor(1, 0.86, 0.5)
    ov:SetScript("OnEnter", function(s)
        if GameTooltip then
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            GameTooltip:SetText("Drag to move")
            GameTooltip:AddLine("Right-click to lock", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end
    end)
    ov:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)    ov:EnableMouse(true)
    ov:RegisterForDrag("LeftButton")
    ov:SetScript("OnMouseUp", function(frame, btn)
        if btn == "RightButton" then Dock:ShowContext(frame) end
    end)
    ov:SetScript("OnDragStart", function() a:StartMoving() end)
    ov:SetScript("OnDragStop", function()
        a:StopMovingOrSizing()
        local l, b = a:GetLeft(), a:GetBottom()
        if l and b then
            db.x, db.y = l, b
            a:ClearAllPoints()
            a:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
        end
    end)
    ov:Hide()
    self.overlay = ov

    self:SetLocked(db.locked)
end

-- Make a letter for every tab that has none, drop the ones whose tab was deleted.
function Dock:RebuildLetters()
    for _, k in ipairs(ns.ORDER) do
        local old = self.letters[k]
        if old and old.sig ~= ns.CH[k].l .. (ns.CH[k].name or "") .. table.concat(ns.CH[k].c, ",") then
            old:Hide(); old.key = nil; self.letters[k] = nil
        end
        if not self.letters[k] then
            local b = makeLetter(self.anchor, k)
            b.sig = ns.CH[k].l .. (ns.CH[k].name or "") .. table.concat(ns.CH[k].c, ",")
            b:Hide()
            self.letters[k] = b
        end
    end
    for k, b in pairs(self.letters) do
        if not ns.CH[k] then b:Hide(); self.letters[k] = nil end
    end
    if self.Refresh and self.bubble then self:Refresh() end
end

function Dock:SetLocked(locked)
    ns.db.locked = locked and true or false
    if self.overlay then self.overlay:SetShown(not ns.db.locked) end
    self:Refresh()
end

function Dock:ResetPosition()
    ns.db.x, ns.db.y = ns.DEFAULTS.x, ns.DEFAULTS.y
    self.anchor:ClearAllPoints()
    self.anchor:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", ns.db.x, ns.db.y)
end

-- Incoming whispers: one pulsing circle per sender, above the dock, with that sender's unread count.
-- They stay until the conversation is opened.
local function initials(c, m)
    local name = (c and (c.charName or c.bnName or c.name)) or m.w or "?"
    local words = {}
    for w in tostring(name):gmatch("%S+") do words[#words + 1] = w end
    local first = words[1] and words[1]:sub(1, 1) or "?"
    local last = (#words > 1) and words[#words]:sub(1, 1) or ""
    return string.upper(first .. last)
end

function Dock:CircleButton(key)
    local b = self.circles[key]
    if not b then
        b = CreateFrame("Button", nil, self.anchor)
        b:SetSize(44, 44)
        b:SetFrameLevel(self.anchor:GetFrameLevel() + 10)
        b.shape = ns.Shape(b, 22)
        b.text = b:CreateFontString(nil, "OVERLAY")
        b.text:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 16, "OUTLINE")
        b.text:SetPoint("CENTER")
        b.count = b:CreateFontString(nil, "OVERLAY")
        b.count:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 15, "OUTLINE")
        b.count:SetPoint("LEFT", b, "RIGHT", 7, 0)
        b.pulse = bounce(b, 1, 0.45, 0.5)
        b.key = key
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(s, btn)
            if btn == "RightButton" then Dock:CloseWhisper(s.key) return end
            if s.channel then
                local k = s.channel
                Dock:ClearWhisper(s.key)
                if ns.Panel then ns.Panel:OpenChannel(k) end
                return
            end
            local cv = ns.convos[s.key]
            if cv then ns.Panel:OpenConvo(cv) else Dock:ClearWhisper(s.key) end
        end)
        -- small x on hover closes the circle (right-click does the same)
        b.close = CreateFrame("Button", nil, b)
        b.close:SetSize(18, 18)
        b.close:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
        b.close:SetFrameLevel(b:GetFrameLevel() + 2)
        b.close.shape = ns.Shape(b.close, 9)
        b.close.shape:SetColors({ 0.05, 0.05, 0.055, 1 }, { 0.62, 0.62, 0.68, 1 })
        b.close.fs = b.close:CreateFontString(nil, "OVERLAY")
        b.close.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 12, "")
        b.close.fs:SetPoint("CENTER", 0, 1)
        b.close.fs:SetTextColor(0.85, 0.85, 0.9)
        b.close.fs:SetText("x")
        b.close:Hide()
        b.close:SetScript("OnClick", function(s) Dock:CloseWhisper(s:GetParent().key) end)
        b.close:SetScript("OnLeave", function(s) if not s:GetParent():IsMouseOver() then s:Hide() end end)
        b:SetScript("OnEnter", function(s) s.close:Show() end)
        b:SetScript("OnLeave", function(s) if not s.close:IsMouseOver() then s.close:Hide() end end)
        self.circles[key] = b
    end
    return b
end

-- Someone said your name: a circle in that channel's color, one per channel. Clicking opens the channel.
function Dock:NameCircle(k, m)
    if not ns.CH[k] then return end
    local b = self:CircleButton("n:" .. k)
    b.channel = k
    b.said = (b.said or 0) + 1
    local col = ns.CH[k].c
    b.shape:SetColors({ col[1] * 0.35, col[2] * 0.35, col[3] * 0.35, 1 }, col)
    b.text:SetText(initials(nil, m))
    b.text:SetTextColor(col[1], col[2], col[3])
    b.count:SetText(b.said)
    b.count:SetTextColor(col[1], col[2], col[3])
    b:Show()
    if not b.pulse:IsPlaying() then b.pulse:Play() end
    self:PlaceCircles()
end

function Dock:WhisperCircle(m)
    local key = m.conv
    if not key then return end
    local c = ns.convos[key]
    local b = self:CircleButton(key)
    local col = c and c.cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.cls]
    col = col and { col.r, col.g, col.b } or ns.CH.whisper.c
    b.shape:SetColors({ col[1] * 0.35, col[2] * 0.35, col[3] * 0.35, 1 }, col)
    b.text:SetText(initials(c, m))
    b.text:SetTextColor(col[1], col[2], col[3])
    local unread = (c and c.unread) or 0
    b.count:SetText(unread > 0 and unread or "")
    b.count:SetTextColor(col[1], col[2], col[3])
    b:Show()
    -- pulses and counts only while something is unread; once read it sits quietly until closed
    if unread > 0 then
        if not b.pulse:IsPlaying() then b.pulse:Play() end
    else
        b.pulse:Stop()
        b:SetAlpha(1)
    end
    self:PlaceCircles()
end

-- Close a whisper circle yourself: anything unread there counts as read.
function Dock:CloseWhisper(key)
    local c = ns.convos[key]
    if c and (c.unread or 0) > 0 then
        ns.unread.whisper = math.max(0, ns.unread.whisper - c.unread)
        c.unread = 0
        if ns.lastUnreadConvo == key then
            ns.lastUnreadConvo = nil
            for k2, cv in pairs(ns.convos) do if (cv.unread or 0) > 0 then ns.lastUnreadConvo = k2 end end
        end
        if ns.Panel then ns.Panel:ClearToasts("whisper", key) end
    end
    self:ClearWhisper(key)
    self:Refresh()
end

function Dock:ClearWhisper(key)
    local b = self.circles and self.circles[key]
    if not b then return end
    b.pulse:Stop()
    b:SetAlpha(1)
    b:Hide()
    self.circles[key] = nil
    self:PlaceCircles()
end

function Dock:PlaceCircles()
    local y = STEP + 4   -- whisper circles stack above the bubble, the letters have their own column
    local keys = {}
    for key in pairs(self.circles) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local b = self.circles[key]
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", self.anchor, "BOTTOMLEFT", -2, y)
        y = y + 48
    end
end
-- Right-click menu on the bubble or any letter: lock/unlock, reset position, settings.
function Dock:ShowContext(owner)
    if not self.ctx then
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("DIALOG")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", function() Dock:HideContext() end)
        catcher:Hide()
        local m = CreateFrame("Frame", nil, UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetSize(160, 4 * 32 + 12)
        m.shape = ns.Shape(m, 14)
        m.shape:SetColors(C.bgOn, C.acc)
        m:Hide()
        local function item(_, onClick)
            local b = CreateFrame("Button", nil, m)
            b:SetSize(148, 28)
            b.shape = ns.Shape(b, 12)
            b.shape:SetColors(C.bg, C.line)
            b.fs = b:CreateFontString(nil, "OVERLAY")
            b.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 13, "")
            b.fs:SetPoint("CENTER")
            b.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
            b:SetScript("OnEnter", function(s) s.shape:SetColors(C.bgOn, C.acc); s.fs:SetTextColor(1, 0.86, 0.5) end)
            b:SetScript("OnLeave", function(s) s.shape:SetColors(C.bg, C.line); s.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3]) end)
            b:SetScript("OnClick", function() Dock:HideContext(); onClick() end)
            return b
        end
        m.tabs = item(1, function() ns.OpenTabSettings(m.tabId) end)
        m.lock = item(2, function() Dock:SetLocked(not ns.db.locked) end)
        m.reset = item(3, function() Dock:ResetPosition() end)
        m.settings = item(4, function() ns.OpenSettings() end)
        m.tabs.fs:SetText("Tab settings")
        m.reset.fs:SetText("Reset position")
        m.settings.fs:SetText("Settings")
        self.ctx, self.catcher = m, catcher
    end
    local m = self.ctx
    m.lock.fs:SetText(ns.db.locked and "Unlock position" or "Lock position")
    -- Tab settings is on every menu; from a letter it opens on that tab
    local tabId = owner.key
    if tabId == "whisper" or not (tabId and ns.CH[tabId]) then tabId = nil end
    m.tabId = tabId
    m.tabs:Show()
    local rows = { m.tabs, m.lock, m.reset, m.settings }
    for i, b in ipairs(rows) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 6, -6 - (i - 1) * 32)
    end
    m:SetHeight(#rows * 32 + 12)
    m:ClearAllPoints()
    m:SetPoint("BOTTOMLEFT", owner, "BOTTOMRIGHT", 8, 0)
    self.catcher:Show()
    self.ctx:Show()
end

function Dock:HideContext()
    if self.ctx then self.ctx:Hide() end
    if self.catcher then self.catcher:Hide() end
end
-- Bubble click: the letters fall into the bubble (nothing shows), or come back out.
-- While they are tucked in, a letter still pops out when something arrives for it.
function Dock:ToggleTuck()
    ns.db.tucked = not ns.db.tucked
    if ns.db.tucked and ns.Panel and ns.Panel.open then ns.Panel:Close() end
    self:Refresh()
end

function Dock:Refresh()
    if not self.anchor then return end
    local open = ns.Panel and ns.Panel.open
    local tucked = ns.db.tucked
    local y = 0
    for _, k in ipairs(orderedKeys()) do
        local b = self.letters[k]
        local n = ns.unread[k] or 0
        if b then
            if (not tucked) or n > 0 or open == k then
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", self.anchor, "BOTTOMLEFT", LETTER_X, y)
                b:Show()
                y = y + STEP
            else
                b:Hide()
            end
            if n > 0 then
                b.count:SetText(n)
                b.count:Show()
                -- the number sits inside the button, left of the letter, and the button grows to hold it
                local cw = b.count:GetStringWidth()
                b:SetWidth(48 + cw)
                b.fs:ClearAllPoints()
                b.fs:SetPoint("CENTER", b, "LEFT", 26 + cw, 0)
                if not b.flash:IsPlaying() then b.flash:Play() end
            else
                b.count:Hide()
                b:SetWidth(42)
                b.fs:ClearAllPoints()
                b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
                b.flash:Stop()
                b:SetAlpha(1)
            end
            self:Paint(k)
        end
    end
    self.bubble:Show()
    self.shown = (y > 0) and (y / STEP) or 1
    self:PlaceCircles()
end
