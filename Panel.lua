-- Panel.lua
-- Message pills, the scrolling chat, the typing oval, pop-out pills and the whisper lists.
local _, ns = ...
local P = {}
ns.Panel = P
local C = ns.COLORS

local GAP = 8
local STEP = 46                -- distance between letters (same as the Dock)
local PX = 102            -- panel x offset from the dock (past the bubble and the column of letters)
local LOG_MAX = 40         -- messages drawn when a channel is opened

P.open = nil               -- open channel key
P.target = nil             -- open whisper conversation
P.listKind = nil           -- "friends" / "guild" while a whisper list is showing
P.typing = false
P.rows = {}
P.toasts = {}
P.pool = {}
P.stick = true
P.newCount = 0
P.last = "general"

local function tween(frame, dur, fn, done)
    local t = 0
    frame:SetScript("OnUpdate", function(self, e)
        t = t + e
        local x = math.min(t / dur, 1)
        fn(x)
        if x >= 1 then
            self:SetScript("OnUpdate", nil)
            if done then done() end
        end
    end)
end

------------------------------------------------------------------ pill building
local function over(frame)
    if frame.IsMouseOver then return frame:IsMouseOver() end
    if MouseIsOver then return MouseIsOver(frame) end
    return false
end

-- Hide the hover buttons once the mouse is on neither the pill nor one of its buttons.
function P.hideActs(p)
    if over(p) or over(p.copy) then return end
    -- wait a moment so the mouse can cross the gap to the copy button
    p.hideToken = (p.hideToken or 0) + 1
    local token = p.hideToken
    C_Timer.After(0.8, function()
        if p.hideToken ~= token or over(p) or over(p.copy) then return end
        p.copy:Hide()
    end)
end

local function newPill()
    local p = CreateFrame("Frame", nil, UIParent)
    p.shape = ns.Shape(p, 25)
    p.shape:SetColors(C.bg, C.line)

    p.avatar = CreateFrame("Frame", nil, p)
    p.avatar:SetSize(34, 34)
    p.avatar:SetPoint("LEFT", p, "LEFT", 8, 0)
    p.avOuter = ns.RoundRect(p.avatar, 3, 17, 0)   -- the ring
    p.av = ns.RoundRect(p.avatar, 4, 15, 2)        -- the fill inside it
    p.avText = p.avatar:CreateFontString(nil, "OVERLAY")
    p.avText:SetPoint("CENTER")

    p.chip = CreateFrame("Frame", nil, p)
    p.chip:SetHeight(16)
    p.chipShape = ns.Shape(p.chip, 8)
    p.chipText = p.chip:CreateFontString(nil, "OVERLAY")
    p.chipText:SetPoint("CENTER", p.chip, "CENTER", 0, 0)

    p.name = p:CreateFontString(nil, "OVERLAY")
    p.cls = p:CreateFontString(nil, "OVERLAY")
    p.ts = p:CreateFontString(nil, "OVERLAY")
    p.tx = p:CreateFontString(nil, "OVERLAY")
    p.tx:SetJustifyH("LEFT")
    p.tx:SetJustifyV("TOP")
    if p.tx.SetNonSpaceWrap then p.tx:SetNonSpaceWrap(true) end

    -- hover copy button (sits inside the pill, top right corner)
    p.copy = CreateFrame("Button", nil, p)
    p.copy:SetSize(24, 24)
    p.copy:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -6)
    p.copy:SetFrameLevel(p:GetFrameLevel() + 5)
    p.copyShape = ns.Shape(p.copy, 12)
    p.copyShape:SetColors(C.bg, C.line)
    p.copyIcon = p.copy:CreateTexture(nil, "OVERLAY")
    p.copyIcon:SetTexture(ns.MEDIA .. "Copy")
    p.copyIcon:SetSize(14, 14)
    p.copyIcon:SetPoint("CENTER")
    p.copy:Hide()
    p.copy:SetScript("OnEnter", function(self)
        local pill = self:GetParent()
        pill.hideToken = (pill.hideToken or 0) + 1
        pill.copyShape:SetColors(C.bgOn, C.acc)
    end)
    p.copy:SetScript("OnLeave", function(self)
        local pill = self:GetParent()
        pill.copyShape:SetColors(C.bg, C.line)
        P.hideActs(pill)
    end)
    p.copy:SetScript("OnClick", function(self)
        local pill = self:GetParent()
        if pill.copyText then P:ShowCopy(pill, pill.copyText) end
    end)

    -- every other player's line ends with [whisper] [invite] links inside the bubble, always showing
    local function actBtn(text, w, onClick)
        local b = CreateFrame("Button", nil, p)
        b:SetSize(w, 16)
        b.fs = b:CreateFontString(nil, "OVERLAY")
        b.fs:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 12, "")
        b.fs:SetPoint("LEFT")
        b.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
        b.fs:SetText("[" .. text .. "]")
        b:Hide()
        b:SetScript("OnEnter", function(self) self.fs:SetTextColor(1, 1, 1) end)
        b:SetScript("OnLeave", function(self) self.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3]) end)
        b:SetScript("OnClick", onClick)
        return b
    end
    p.wBtn = actBtn("w", 22, function(self) P:WhisperFromPill(self:GetParent()) end)
    p.invBtn = actBtn("inv", 34, function(self) P:InviteFromPill(self:GetParent()) end)

    -- watches the mouse while it is over a bubble that holds links, to show the link's tooltip
    p.hov = CreateFrame("Frame", nil, p)
    p.hov:Hide()
    p.hov:SetScript("OnUpdate", function(self) P.HoverLinks(self:GetParent()) end)

    p:EnableMouse(true)
    p:SetScript("OnEnter", function(self)
        self.hideToken = (self.hideToken or 0) + 1
        if self.copyText then self.copy:Show() end
        if self.linkBody then self.hov:Show() end
    end)
    p:SetScript("OnLeave", function(self)
        P.hideActs(self)
        if not over(self) then P.StopHover(self) end
    end)
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) P:Scroll(d) end)
    return p
end

local function acquire()
    local p = table.remove(P.pool)
    if not p then p = newPill() end
    return p
end

local function release(p)
    P.StopHover(p)
    p.hov:Hide()
    p:SetScript("OnUpdate", nil)
    p:SetScript("OnMouseUp", nil)
    p:Hide()
    p:SetAlpha(1)
    p:ClearAllPoints()
    p.copy:Hide()
    p.wBtn:Hide()
    p.invBtn:Hide()
    p.copyText, p.lfg, p.who, p.whoCls, p.whoLvl, p.linkBody = nil, nil, nil, nil, nil, nil
    p.isToast, p.retracting, p.k, p.conv = nil, nil, nil, nil
    P.pool[#P.pool + 1] = p
end

-- A line that is someone looking for a group: "LFM", "LFG", "LF tank", "looking for", "need a healer".
function P.LooksLikeGroupPost(text)
    if type(text) ~= "string" then return false end
    local s = text:lower()
    if s:find("%f[%w]lf%d*m%f[%W]") or s:find("%f[%w]lfg%f[%W]") or s:find("%f[%w]lf%f[%W]") or s:find("looking for") then return true end
    return s:find("%f[%w]need%f[%W]") and (s:find("tank") or s:find("heal") or s:find("%f[%w]dps%f[%W]")) and true or false
end

-- Three or more of the same movement key, or four or more characters made only of W A S D.
function P.LooksLikeRunning(text)
    local s = (text or ""):lower()
    if #s < 3 then return false end
    if s:find("^[wasd]+$") then
        if #s >= 4 then return true end
        return s:sub(1, 1) == s:sub(2, 2) and s:sub(2, 2) == s:sub(3, 3)
    end
    return false
end

function P:WhisperFromPill(p)
    if not p.who then return end
    local c = ns.GetConvo("w:" .. p.whoShort, { name = p.whoShort, cls = p.whoCls, lvl = p.whoLvl })
    self:OpenConvo(c)
end

function P:InviteFromPill(p)
    if not p.who then return end
    if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(p.who) elseif InviteUnit then InviteUnit(p.who) end
end

-- Width of a line of text as it will look, measured on a spare text object that never has a width set,
-- with colour codes and link markup taken out.
local function plainText(text)
    local s = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", "")
    return s
end

local function measureText(font, size, text)
    local M = P.meas
    if not M then
        M = UIParent:CreateFontString(nil, "OVERLAY")
        M:Hide()
        P.meas = M
    end
    M:SetFont(font, size, "")
    M:SetWordWrap(false)
    M:SetText(plainText(text))
    return M:GetStringWidth(), M
end

-- Web addresses become clickable. The game can't open a browser, so a click puts the address in the copy box.
local URL_TYPE = "xmurl:"
local URL_STARTS = { "https?://", "www%.", "discord%.gg/", "discord%.com/invite/" }

local function linkifyPlain(s)
    local out, pos = "", 1
    while true do
        local first
        for _, pat in ipairs(URL_STARTS) do
            local a = s:find(pat, pos)
            if a and (not first or a < first) then first = a end
        end
        if not first then return out .. s:sub(pos) end
        local url = s:match("^[^%s|<>\"]+", first) or ""
        url = url:gsub("[%.,;:!%?%)%]}']+$", "")
        -- "www." on its own is not an address
        if url:find("%.[%w%-]") then
            out = out .. s:sub(pos, first - 1) .. "|cff66ccff|H" .. URL_TYPE .. url .. "|h" .. url .. "|h|r"
            pos = first + #url
        else
            out = out .. s:sub(pos, first)
            pos = first + 1
        end
    end
end

-- Links the game already made (items, quests...) are left exactly as they are.
local function linkify(body)
    local out, pos = "", 1
    while true do
        local a, b = body:find("|H.-|h.-|h", pos)
        if not a then return out .. linkifyPlain(body:sub(pos)) end
        out = out .. linkifyPlain(body:sub(pos, a - 1)) .. body:sub(a, b)
        pos = b + 1
    end
end

-- Which link (quest, item, spell...) sits under the mouse in a pill's text. Works out where the words fall
-- line by line, the same way the text wraps, then finds the letter under the cursor.
local function linkUnderMouse(p)
    local body = p.linkBody
    if not body then return end
    local s = body:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    local plain, ranges, pos = "", {}, 1
    while true do
        local a, b, link, txt = s:find("|H(.-)|h(.-)|h", pos)
        if not a then plain = plain .. s:sub(pos) break end
        plain = plain .. s:sub(pos, a - 1)
        ranges[#ranges + 1] = { from = #plain + 1, to = #plain + #txt, link = link, text = txt }
        plain = plain .. txt
        pos = b + 1
    end
    if #ranges == 0 then return end

    local scale = p.tx:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local x, y = cx / scale - p.tx:GetLeft(), p.tx:GetTop() - cy / scale
    if x < 0 or y < 0 then return end

    local _, M = measureText(ns.MsgFontFile(), ns.db.size, "Ag")
    local lineH = math.max(M:GetStringHeight(), 1) + ns.MsgSpacing(ns.db.size)
    local lineNo = math.floor(y / lineH) + 1
    local limit = p.tx:GetWidth()

    -- break the text into lines, word by word
    local lines, cur = {}, nil
    for ws, word, we in plain:gmatch("()(%S+)()") do
        if not cur then
            cur = { s = ws, e = we - 1 }
        else
            M:SetText(plain:sub(cur.s, we - 1))
            if M:GetStringWidth() > limit then
                lines[#lines + 1] = cur
                cur = { s = ws, e = we - 1 }
            else
                cur.e = we - 1
            end
        end
        -- a word wider than the pill (a long web address) runs on over the next lines
        M:SetText(plain:sub(cur.s, cur.e))
        while M:GetStringWidth() > limit and cur.e > cur.s do
            local cut = cur.s
            for c = cur.s + 1, cur.e do
                M:SetText(plain:sub(cur.s, c))
                if M:GetStringWidth() > limit then break end
                cut = c
            end
            lines[#lines + 1] = { s = cur.s, e = cut }
            cur = { s = cut + 1, e = cur.e }
            M:SetText(plain:sub(cur.s, cur.e))
        end
    end
    if cur then lines[#lines + 1] = cur end
    local line = lines[lineNo]
    if not line then return end

    local idx = line.e
    for c = line.s, line.e do
        M:SetText(plain:sub(line.s, c))
        if M:GetStringWidth() >= x then idx = c break end
    end
    if x > 0 then
        M:SetText(plain:sub(line.s, line.e))
        if x > M:GetStringWidth() then return end
    end
    for _, r in ipairs(ranges) do
        if idx >= r.from and idx <= r.to then return r end
    end
end

function P.StopHover(p)
    if p.hovLink then
        p.hovLink = nil
        if GameTooltip:GetOwner() == p then GameTooltip:Hide() end
    end
end

-- Show the link's tooltip while the mouse rests on it, hide it when the mouse moves off.
function P.HoverLinks(p)
    if not over(p) then P.StopHover(p) return end
    local r = linkUnderMouse(p)
    local link = r and r.link or nil
    if link == p.hovLink then return end
    if p.hovLink and GameTooltip:GetOwner() == p then GameTooltip:Hide() end
    p.hovLink = link
    if link then
        GameTooltip:SetOwner(p, "ANCHOR_CURSOR")
        if link:sub(1, #URL_TYPE) == URL_TYPE then
            GameTooltip:SetText("Click to copy")
            GameTooltip:Show()
            return
        end
        local ok, err = pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        if not ok then
            GameTooltip:ClearLines()
            GameTooltip:AddLine(r.text)
            GameTooltip:AddLine(tostring(err), 1, 0.3, 0.3, true)
        end
        GameTooltip:Show()
    end
end

-- Click on a pill: if a link is under the mouse, open it the way the normal chat would.
function P.ClickLink(p, button)
    local r = linkUnderMouse(p)
    if not r then return false end
    if r.link:sub(1, #URL_TYPE) == URL_TYPE then
        P:ShowCopy(p, r.link:sub(#URL_TYPE + 1))
        return true
    end
    SetItemRef(r.link, "|H" .. r.link .. "|h" .. r.text .. "|h", button or "LeftButton")
    return true
end

-- Fill a pill with a message (or a person entry) and size it from the player's settings.
local function fillPill(p, k, m, opts)
    opts = opts or {}
    local db = ns.db
    local size = db.size
    local font = ns.MsgFontFile()
    local ch = ns.CH[k] or ns.CH.whisper
    local nr, ng, nb
    if m.bn then nr, ng, nb = ns.BNET_BLUE[1], ns.BNET_BLUE[2], ns.BNET_BLUE[3] else nr, ng, nb = ns.ClassColor(m.cls) end

    -- the circle shows the channel's letter in the channel's colour, with a ring and a faint pill edge to match.
    -- (Lists of people have no channel: they keep the class-coloured initial.)
    if opts.person then
        p.shape:SetColors(C.bg, C.line)
        p.avOuter:SetColor(nr, ng, nb, 1)
        p.av:SetColor(nr, ng, nb, 1)
        p.avText:SetFont(font, size + 1, "")
        p.avText:SetTextColor(0.04, 0.04, 0.04)
        p.avText:SetText((m.w or "?"):sub(1, 1):upper())
    else
        p.shape:SetColors(C.bg, { ch.c[1], ch.c[2], ch.c[3], 0.4 })
        p.avOuter:SetColor(ch.c[1], ch.c[2], ch.c[3], 1)
        p.av:SetColor(0.043, 0.043, 0.043, 1)
        p.avText:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 16, "")
        p.avText:SetTextColor(ch.c[1], ch.c[2], ch.c[3])
        p.avText:SetText(ch.l)
    end

    p.name:SetFont(font, math.floor(size * 0.96 + 0.5), "")
    p.name:SetTextColor(nr, ng, nb)
    p.name:SetText(m.w or "?")

    p.cls:SetFont(font, math.max(8, math.floor(size * 0.81 + 0.5)), "")
    p.cls:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
    local ctext = ""
    if m.bnchar then ctext = m.bnchar .. " · " end
    if m.cls then ctext = ctext .. ns.ClassName(m.cls) end
    if m.lvl and m.lvl > 0 then ctext = ctext .. " <" .. m.lvl .. ">" end
    p.cls:SetText(ctext)

    p.ts:SetFont(font, math.max(8, math.floor(size * 0.78 + 0.5)), "")
    p.ts:SetTextColor(0.40, 0.40, 0.46)
    p.ts:SetText(m.ts and date("%H:%M", m.ts) or "")

    local showChip = opts.chip ~= false and not opts.person
    local chipW = 0
    if showChip then
        p.chipText:SetFont(font, math.max(8, math.floor(size * 0.74 + 0.5)), "")
        p.chipText:SetTextColor(nr, ng, nb)   -- the small channel tag takes the sender's class colour
        p.chipText:SetText(ch.name:upper())
        chipW = math.ceil(p.chipText:GetStringWidth()) + 16
        p.chip:SetWidth(chipW)
        p.chipShape:SetColors(C.bg, { nr, ng, nb, 1 })
        p.chip:Show()
    else
        p.chip:Hide()
    end

    local bodyColor = opts.person and C.dim or ch.c
    p.tx:SetFont(font, size, "")
    p.tx:SetSpacing(ns.MsgSpacing(size))
    p.tx:SetTextColor(bodyColor[1], bodyColor[2], bodyColor[3])
    local body = opts.person and (m.body or "") or linkify(m.t or "")
    if p.tx.SetNonSpaceWrap then p.tx:SetNonSpaceWrap(true) end
    p.tx:SetText(body)
    p.linkBody = (not opts.person and body:find("|H", 1, true)) and body or nil
    if p.linkBody then
        p:SetScript("OnMouseUp", function(self, button) P.ClickLink(self, button) end)
        p.hov:Show()
    else
        p.hov:Hide()
    end

    -- measure
    local nameW, clsW, tsW = p.name:GetStringWidth(), p.cls:GetStringWidth(), p.ts:GetStringWidth()
    local headerW = (showChip and chipW + 6 or 0) + nameW + (clsW > 0 and clsW + 7 or 0) + (tsW > 0 and tsW + 7 or 0)
    local contentW
    -- [whisper] [invite] go on the end of every other player's line
    local hasLinks = db.lfgButtons ~= false and not opts.person and not m.me and not m.sys and not m.bn and m.w and true or false
    local LINKS_W, LINKS_GAP = 22 + 5 + 34, 8
    do
        -- the width you drag the corner to is only the widest a pill gets: it hugs its text (and links), then wraps
        local maxW = math.max(60, db.fixedWidth - 71)
        local natural = measureText(font, size, body)
        local want = natural + (hasLinks and (LINKS_GAP + LINKS_W) or 0)
        contentW = math.min(maxW, math.max(headerW, want))
        p.tx:SetWordWrap(true)
        p.tx:SetWidth(math.max(contentW, 20))
    end
    -- a very long message is cut so one pill can never be taller than the chat area (the copy button keeps all of it)
    if p.tx.SetMaxLines then
        local _, probe = measureText(font, size, "Ag")
        local lineH = math.max(probe:GetStringHeight(), 1) + ns.MsgSpacing(size)
        p.tx:SetMaxLines(math.max(1, math.floor((P:Total() - 46 - 80) / lineH)))
    end
    local textH = math.max(p.tx:GetStringHeight(), size)

    -- find where the last line of text ends, so the links can sit right after it
    local linkX, linkY, linkRow = 0, 0, false
    if hasLinks then
        local _, M = measureText(font, size, "Ag")
        local lineH = math.max(M:GetStringHeight(), 1) + ns.MsgSpacing(size)
        local limit = p.tx:GetWidth()
        local lines, line, lastW = 1, "", 0
        for word in plainText(body):gmatch("%S+") do
            local try = line == "" and word or (line .. " " .. word)
            M:SetText(try)
            local tw = M:GetStringWidth()
            if tw > limit and line ~= "" then
                lines = lines + 1
                line = word
                M:SetText(word)
                tw = M:GetStringWidth()
            else
                line = try
            end
            lastW = tw
        end
        local engineLines = math.floor(p.tx:GetStringHeight() / lineH + 0.5)
        if lines == engineLines and lastW + LINKS_GAP + LINKS_W <= limit then
            linkX, linkY = lastW + LINKS_GAP, -(textH - lineH)
        else
            linkRow = true
        end
    end
    local headH = math.max(16, p.name:GetStringHeight())

    local x0 = 8 + 34 + 11
    if showChip then
        p.chip:ClearAllPoints()
        p.chip:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -7)
    end
    p.name:ClearAllPoints()
    p.name:SetPoint("TOPLEFT", p, "TOPLEFT", x0 + (showChip and chipW + 6 or 0), -7 - (headH - p.name:GetStringHeight()) / 2)
    p.cls:ClearAllPoints()
    p.cls:SetPoint("LEFT", p.name, "RIGHT", 7, 0)
    p.ts:ClearAllPoints()
    p.ts:SetPoint("LEFT", p.cls, "RIGHT", 7, 0)
    p.tx:ClearAllPoints()
    p.tx:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -(7 + headH + 2))

    local w = x0 + contentW + 18
    p.copyText = (not opts.person and not opts.noCopy) and ((m.w or "?") .. ": " .. (m.t or "")) or nil
    p.lfg = nil
    p.wBtn:Hide()
    p.invBtn:Hide()
    local linkH = 0
    if hasLinks then
        p.lfg = true
        p.who, p.whoCls, p.whoLvl = m.full or m.w, m.cls, m.lvl
        p.whoShort = m.w
        if linkRow then linkH = 18 end
    end
    local h = math.max(50, 7 + headH + 2 + textH + linkH + 8)
    if p.lfg then
        p.wBtn:ClearAllPoints()
        if linkRow then
            p.wBtn:SetPoint("TOPLEFT", p.tx, "BOTTOMLEFT", 0, -2)
        else
            p.wBtn:SetPoint("TOPLEFT", p.tx, "TOPLEFT", linkX, linkY)
        end
        p.invBtn:ClearAllPoints()
        p.invBtn:SetPoint("LEFT", p.wBtn, "RIGHT", 5, 0)
        p.wBtn:Show()
        p.invBtn:Show()
        w = math.max(w, x0 + LINKS_W + 18)
    end
    p:SetSize(w, h)
    return w, h
end

------------------------------------------------------------------ frame setup
function P:Init()
    local f = CreateFrame("Frame", "XalsMumblingsPanel", UIParent)
    f:SetSize(10, 10)
    f:SetPoint("BOTTOMLEFT", ns.Dock.anchor, "BOTTOMLEFT", PX, 0)
    f:SetFrameStrata("MEDIUM")
    self.frame = f

    -- (the log has no scroll frame: only whole pills are ever drawn, and scrolling steps one pill at a time)

    -- typing oval
    local edit = CreateFrame("Frame", nil, f)
    edit:SetHeight(38)
    edit.shape = ns.Shape(edit, 19)
    edit.shape:SetColors(C.bg, { 0.165, 0.133, 0.063, 1 })
    edit.label = edit:CreateFontString(nil, "OVERLAY")
    edit.label:SetFont(ns.MsgFontFile(), 13, "")
    edit.label:SetPoint("LEFT", edit, "LEFT", 16, 0)
    edit.box = CreateFrame("EditBox", nil, edit)
    edit.box:SetAutoFocus(false)
    edit.box:SetFont(ns.MsgFontFile(), 13, "")
    edit.box:SetTextColor(0.92, 0.9, 0.85)
    edit.box:SetPoint("LEFT", edit.label, "RIGHT", 8, 0)
    edit.box:SetPoint("RIGHT", edit, "RIGHT", -16, 0)
    edit.box:SetHeight(30)
    edit.box:SetAltArrowKeyMode(false)
    edit.box:SetScript("OnArrowPressed", function(b, key)
        local hist = ns.db.history
        if not hist or #hist == 0 then return end
        if key == "UP" then
            if not P.hIdx then P.hIdx, P.draft = #hist + 1, b:GetText() end
            if P.hIdx > 1 then P.hIdx = P.hIdx - 1 end
            b:SetText(hist[P.hIdx])
        elseif key == "DOWN" and P.hIdx then
            if P.hIdx < #hist then
                P.hIdx = P.hIdx + 1
                b:SetText(hist[P.hIdx])
            else
                P.hIdx = nil
                b:SetText(P.draft or "")
            end
        else
            return
        end
        b:SetCursorPosition(#b:GetText())
        P:Touch()
    end)
    edit.box:SetScript("OnEnterPressed", function(b)
        local text = b:GetText()
        if text ~= "" then
            local hist = ns.db.history
            if not hist then hist = {} ns.db.history = hist end
            if hist[#hist] ~= text then hist[#hist + 1] = text end
            while #hist > 50 do table.remove(hist, 1) end
        end
        P.hIdx, P.draft = nil, nil
        ns.Send(P.open, text, P.target)
        b:SetText("")
        P:StopTyping()
    end)
    edit.box:SetScript("OnEscapePressed", function() P:StopTyping() end)
    edit.box:SetScript("OnTextChanged", function(b, user)
        if not user then return end
        -- "www" / "wwaa": you meant to run, not chat. Drop the text and close the bar.
        if ns.db.moveGuard ~= false and P.LooksLikeRunning(b:GetText()) then
            b:SetText("")
            P:StopTyping()
            return
        end
        P:Touch()
    end)
    -- width grip: the round handle at the end of the typing oval. Drag it to set the widest a pill can get.
    local grip = CreateFrame("Button", nil, edit)
    grip:SetSize(22, 22)
    grip:SetFrameLevel(edit:GetFrameLevel() + 6)
    grip:SetPoint("LEFT", edit, "RIGHT", 8, 0)
    grip.shape = ns.Shape(grip, 11)
    grip.shape:SetColors({ 0.035, 0.035, 0.035, 1 }, C.acc)
    grip.strokes = {}
    if grip.CreateLine then
        -- two short diagonal strokes, as in the mockup
        for _, p in ipairs({ { -3, -3, 3, 3 }, { 0.5, -3.5, 3.5, -0.5 } }) do
            local ln = grip:CreateLine(nil, "OVERLAY")
            ln:SetThickness(1.5)
            ln:SetStartPoint("CENTER", grip, p[1], p[2])
            ln:SetEndPoint("CENTER", grip, p[3], p[4])
            ln:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 1)
            grip.strokes[#grip.strokes + 1] = ln
        end
    end
    grip:SetScript("OnEnter", function(s)
        if GameTooltip then
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText("Drag to set the widest the chat can be")
            GameTooltip:Show()
        end
    end)
    grip:SetScript("OnLeave", function(s)
        if GameTooltip then GameTooltip:Hide() end
    end)
    -- if the box closes while the mouse is on the button, OnLeave never fires: don't leave the tooltip stuck on screen
    grip:SetScript("OnHide", function(s)
        if GameTooltip and GameTooltip:GetOwner() == s then GameTooltip:Hide() end
    end)
    grip:SetScript("OnMouseDown", function(s)
        s:SetScript("OnUpdate", function()
            local scale = f:GetEffectiveScale()
            local left = f:GetLeft()
            if not left or scale == 0 then return end
            local cx = GetCursorPosition() / scale
            local w = math.max(220, math.min(600, math.floor((cx - left - 19) / 10 + 0.5) * 10))
            if w ~= ns.db.fixedWidth then
                ns.db.fixedWidth = w
                edit:SetWidth(w)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function(s)
        s:SetScript("OnUpdate", nil)
        P:Rebuild()
    end)
    edit.grip = grip
    edit:Hide()
    self.edit = edit

    -- jump-to-latest arrow
    local jump = CreateFrame("Button", nil, f)
    jump:SetSize(40, 40)
    jump.shape = ns.Shape(jump, 20)
    jump.shape:SetColors(C.bg, C.line)
    local ic = jump:CreateTexture(nil, "OVERLAY")
    ic:SetTexture(ns.MEDIA .. "Chevron")
    ic:SetSize(22, 22)
    ic:SetPoint("CENTER")
    jump.badge = jump:CreateFontString(nil, "OVERLAY")
    jump.badge:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 12, "OUTLINE")
    jump.badge:SetPoint("BOTTOMRIGHT", jump, "TOPRIGHT", 2, -6)
    jump.badge:SetTextColor(1, 0.86, 0.5)
    jump:SetScript("OnEnter", function(s) s.shape:SetColors(C.bg, C.acc) end)
    jump:SetScript("OnLeave", function(s) s.shape:SetColors(C.bg, C.line) end)
    jump:SetScript("OnClick", function() P:ToPresent() end)
    jump:Hide()
    self.jump = jump

    -- copy popup (addons cannot write to the clipboard, so the text is selected for Ctrl+C)
    local cp = CreateFrame("Frame", nil, UIParent)
    cp:SetFrameStrata("DIALOG")
    cp:SetSize(380, 56)
    cp.shape = ns.Shape(cp, 18)
    cp.shape:SetColors(C.bg, C.acc)
    cp.hint = cp:CreateFontString(nil, "OVERLAY")
    cp.hint:SetFont(ns.FONTS .. "FiraSans-Medium.ttf", 11, "")
    cp.hint:SetPoint("TOPLEFT", cp, "TOPLEFT", 16, -8)
    cp.hint:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
    cp.hint:SetText("Press Ctrl+C to copy, then Esc")
    cp.box = CreateFrame("EditBox", nil, cp)
    cp.box:SetAutoFocus(false)
    cp.box:SetFont(ns.MsgFontFile(), 13, "")
    cp.box:SetTextColor(0.92, 0.9, 0.85)
    cp.box:SetPoint("TOPLEFT", cp, "TOPLEFT", 16, -24)
    cp.box:SetPoint("BOTTOMRIGHT", cp, "BOTTOMRIGHT", -16, 8)
    cp.box:SetScript("OnEscapePressed", function() cp:Hide() end)
    cp.box:SetScript("OnEditFocusLost", function() cp:Hide() end)
    cp.box:SetScript("OnKeyDown", function(_, key)
        if key == "C" and IsControlKeyDown() then C_Timer.After(0.15, function() cp:Hide() end) end
    end)
    cp:Hide()
    self.copyPop = cp

    -- whisper pop-outs (F = friends, G = guild)
    self.subs = {}
    for i, def in ipairs({ { "F", ns.BNET_BLUE, "friends", "Friends" }, { "G", { 0.25, 1, 0.25 }, "guild", "Guild" } }) do
        local b = CreateFrame("Button", nil, UIParent)
        b:SetSize(36, 36)
        b:SetFrameStrata("MEDIUM")
        b.shape = ns.Shape(b, 18)
        b.shape:SetColors(C.bg, def[2])
        b.fs = b:CreateTexture(nil, "OVERLAY")
        b.fs:SetTexture(ns.MEDIA .. "Letter_" .. def[4])
        b.fs:SetSize(28, 28)
        b.fs:SetPoint("CENTER")
        b:SetScript("OnClick", function() P:OpenList(def[3]) end)
        b:Hide()
        b.idx = i
        self.subs[i] = b
    end

    self:HookEnterKey()
end

------------------------------------------------------------------ layout
-- The chat and its pop-ups never rise past the top of the top letter. That is the height of the letter column.
function P:Total()
    return math.max(1, #ns.ORDER) * STEP - (STEP - 40)
end

function P:MaxLogHeight()
    return self:Total() - 38 - GAP   -- what is left above the typing oval
end

-- How many whole pills, counted up from the first one, fit in `room`.
local function fitFromTop(rows, room)
    local used, n = 0, 0
    for i = 1, #rows do
        local add = rows[i]:GetHeight() + (n > 0 and GAP or 0)
        if used + add > room then break end
        used, n = used + add, n + 1
    end
    return math.max(n, math.min(1, #rows))
end

function P:Layout()
    local f = self.frame
    if not f then return end
    local total = self:Total()
    local base = 0
    if self.typing then
        local w = ns.db.fixedWidth
        self.edit:SetWidth(w)
        self.edit:ClearAllPoints()
        self.edit:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
        self.edit:Show()
        base = 38 + GAP
    else
        self.edit:Hide()
    end

    -- pop-out pills: newest sits lowest, right above the chat box. Only whole pills show, so the oldest go first.
    local function toastHeight()
        local h = 0
        for _, t in ipairs(self.toasts) do h = h + t:GetHeight() + GAP end
        return h
    end
    while #self.toasts > 1 and base + toastHeight() - GAP > total do
        release(table.remove(self.toasts, 1))
    end
    local y = base
    for i = #self.toasts, 1, -1 do
        local t = self.toasts[i]
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, y)
        y = y + t:GetHeight() + GAP
    end

    -- the chat you are reading: a window of whole pills that ends at row `bottom` and goes up while they fit
    local rows = self.rows
    local room = total - y
    self.room = room
    local shown = {}
    if self.open and #rows > 0 and room >= 50 then
        if self.toTop then
            self.toTop = false
            self.bottom = fitFromTop(rows, room)
        end
        if self.stick or not self.bottom then self.bottom = #rows end
        self.bottom = math.max(1, math.min(#rows, self.bottom))
        local used, first = 0, self.bottom
        for i = self.bottom, 1, -1 do
            local add = rows[i]:GetHeight() + (used > 0 and GAP or 0)
            if used + add > room and used > 0 then break end
            used, first = used + add, i
        end
        local maxW, cy = 0, y
        for i = self.bottom, first, -1 do
            local row = rows[i]
            row:ClearAllPoints()
            row:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, cy)
            row:Show()
            shown[row] = true
            cy = cy + row:GetHeight() + GAP
            if row:GetWidth() > maxW then maxW = row:GetWidth() end
        end
        self.rowW = maxW
        self.logBottom = y
        self.logTop = cy - GAP
    else
        self.rowW = 0
    end
    for _, row in ipairs(rows) do
        if not shown[row] then row:Hide() end
    end
    self:UpdateJump()
end

function P:UpdateJump()
    if not self.jump then return end
    local away = self.open and #self.rows > 0 and not self.stick
    if away then
        self.jump:ClearAllPoints()
        self.jump:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", (self.rowW or 0) + 12, self.logBottom or 0)
        self.jump.badge:SetText(self.newCount > 0 and self.newCount or "")
        self.jump:Show()
    else
        self.jump:Hide()
    end
end

-- One wheel tick moves one pill, so the window always holds whole pills.
function P:Scroll(delta)
    local n = #self.rows
    if not self.open or n == 0 then return end
    local cur = self.stick and n or (self.bottom or n)
    local lowest = fitFromTop(self.rows, self.room or self:MaxLogHeight())
    local want = math.max(math.min(lowest, n), math.min(n, cur - (delta > 0 and 1 or -1)))
    self.bottom = want
    self.stick = (want >= n)
    if self.stick then self.newCount = 0 end
    self:Layout()
    self:Touch()
end

function P:ToPresent()
    self.stick = true
    self.newCount = 0
    self:Layout()
end

------------------------------------------------------------------ rows (the log)
function P:ClearRows()
    for _, row in ipairs(self.rows) do release(row) end
    wipe(self.rows)
end

function P:AddRow(k, m)
    local p = acquire()
    p:SetParent(self.frame)
    fillPill(p, k, m, { chip = true })
    p:Hide()   -- Layout shows only the pills that fit
    self.rows[#self.rows + 1] = p
    while #self.rows > 60 do
        release(table.remove(self.rows, 1))
        if self.bottom and self.bottom > 1 then self.bottom = self.bottom - 1 end
    end
    return p
end

function P:Render()
    self:ClearRows()
    if self.listKind then return end
    local k = self.open
    local list = k and ns.log[k]
    if not list then return end
    local picked = {}
    for i = #list, 1, -1 do
        local m = list[i]
        if (k ~= "whisper" or (self.target and m.conv == self.target.key)) and ns.SourceOn(k, m) then
            picked[#picked + 1] = m
            if #picked >= LOG_MAX then break end
        end
    end
    for i = #picked, 1, -1 do self:AddRow(k, picked[i]) end
    self.stick = true
    self.newCount = 0
    self:Layout()
end

function P:ShowsMessage(k, m)
    if self.open ~= k or self.listKind then return false end
    if k == "whisper" then return self.target ~= nil and m.conv == self.target.key end
    return true
end

function P:Append(k, m)
    self:AddRow(k, m)
    if not self.stick and not m.me then self.newCount = self.newCount + 1 end
    if m.me then self.stick = true end
    self:Layout()
    self:Touch()
end

------------------------------------------------------------------ pop-out pills
function P:Toast(k, m)
    local p = acquire()
    p:SetParent(self.frame)
    fillPill(p, k, m, { chip = true, noCopy = true })
    p.k, p.conv, p.isToast = k, m.conv, true
    p.tok = (p.tok or 0) + 1
    local tok = p.tok
    p:SetScript("OnMouseUp", function(pill, button)
        if P.ClickLink(pill, button) then return end
        if k == "whisper" and m.conv and ns.convos[m.conv] then P:OpenConvo(ns.convos[m.conv]) else P:ClickLetter(k) end
    end)
    p:SetAlpha(0)
    p:Show()
    tween(p, 0.2, function(x) p:SetAlpha(x) end)
    self.toasts[#self.toasts + 1] = p
    self:Layout()
    C_Timer.After(ns.db.pillSeconds, function() P:RetractToast(p, tok) end)
end

function P:RemoveToast(p)
    for i, t in ipairs(self.toasts) do
        if t == p then table.remove(self.toasts, i) break end
    end
    release(p)
    self:Layout()
end

function P:RetractToast(p, tok)
    if p.tok ~= tok or not p.isToast or p.retracting then return end
    p.retracting = true
    tween(p, 0.35, function(x) p:SetAlpha(1 - x) end, function()
        if p.tok == tok and p.isToast then P:RemoveToast(p) end
    end)
end

function P:ClearToasts(k, conv)
    for i = #self.toasts, 1, -1 do
        local t = self.toasts[i]
        if t.k == k and (not conv or t.conv == conv) then
            table.remove(self.toasts, i)
            release(t)
        end
    end
end

------------------------------------------------------------------ copy popup
function P:ShowCopy(pill, text)
    local cp = self.copyPop
    cp:ClearAllPoints()
    -- placed where the pill is now rather than tied to it, so the box stays put if the pill fades away
    local left, top = pill:GetLeft(), pill:GetTop()
    if left and top then
        local s = pill:GetEffectiveScale() / cp:GetEffectiveScale()
        cp:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * s, top * s + 6)
    else
        cp:SetPoint("BOTTOMLEFT", pill, "TOPLEFT", 0, 6)
    end
    cp.box:SetText(text)
    cp:Show()
    cp.box:SetFocus()
    cp.box:HighlightText()
end

------------------------------------------------------------------ opening and closing
function P:Touch()
    self.idleTok = (self.idleTok or 0) + 1
    local tok = self.idleTok
    if not ns.db.tucked then return end   -- letters out: the chat you opened stays open
    C_Timer.After(ns.db.retractSeconds, function()
        if self.idleTok ~= tok or not self.open then return end
        self:Close()
    end)
end

function P:HideSubs()
    for _, b in ipairs(self.subs) do b:Hide() end
    self.subsTok = (self.subsTok or 0) + 1
end

function P:ShowSubs()
    local w = ns.Dock.letters.whisper
    local prev = w
    for i, b in ipairs(self.subs) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", prev, "RIGHT", i == 1 and 8 or 6, 0)
        b:Show()
        prev = b
    end
    self.subsTok = (self.subsTok or 0) + 1
    local tok = self.subsTok
    if not ns.db.tucked then return end
    C_Timer.After(6, function() if self.subsTok == tok then P:HideSubs() end end)
end

function P:StartTyping()
    if self.listKind or not self.open then return end
    if self.open == "whisper" and not self.target then return end
    if not ns.CanSend(self.open) then return end
    self.typing = true
    self.edit.label:SetFont(ns.MsgFontFile(), 13, "")
    local ch = ns.CH[self.open]
    self.edit.label:SetTextColor(ch.c[1], ch.c[2], ch.c[3])
    self.edit.label:SetText(ns.ToLabel(self.open, self.target))
    self.edit.box:SetFont(ns.MsgFontFile(), 13, "")
    self.edit.box:SetText("")
    self.hIdx, self.draft = nil, nil
    self:Layout()
    self.edit.box:SetFocus()
end

function P:StopTyping()
    self.typing = false
    self.edit.box:ClearFocus()
    self:Layout()
end

function P:Close()
    self:HideSubs()
    self:StopTyping()
    self.copyPop:Hide()
    self.open, self.target, self.listKind = nil, nil, nil
    self:ClearRows()
    self:Layout()
    ns.Dock.menu = false
    ns.Dock:Refresh()
end

local function openCommon(self, k)
    self:HideSubs()
    self.copyPop:Hide()
    self.open = k
    self.last = (k ~= "whisper" and ns.CanSend(k)) and k or self.last
    ns.Dock.menu = false
end

function P:OpenChannel(k)
    if ns.Dock and ns.Dock.circles then ns.Dock:ClearWhisper("n:" .. k) end
    openCommon(self, k)
    self.target, self.listKind = nil, nil
    ns.unread[k] = 0
    self:ClearToasts(k)
    self:Render()
    self:StartTyping()
    ns.Dock:Refresh()
    self:Touch()
end

function P:OpenConvo(c)
    openCommon(self, "whisper")
    self.target, self.listKind = c, nil
    ns.unread.whisper = math.max(0, ns.unread.whisper - (c.unread or 0))
    c.unread = 0
    if ns.Dock then ns.Dock:WhisperCircle({ conv = c.key }) end
    if ns.lastUnreadConvo == c.key then
        ns.lastUnreadConvo = nil
        for key, cv in pairs(ns.convos) do if (cv.unread or 0) > 0 then ns.lastUnreadConvo = key end end
    end
    self:ClearToasts("whisper", c.key)
    self:Render()
    self:StartTyping()
    ns.Dock:Refresh()
    self:Touch()
end

function P:ClickLetter(k)
    if k == "whisper" then
        if ns.unread.whisper > 0 and ns.lastUnreadConvo and ns.convos[ns.lastUnreadConvo] then
            self:OpenConvo(ns.convos[ns.lastUnreadConvo])
        else
            -- leaving whatever chat was open (General, Trade...) so its pills don't sit over the F / G buttons
            -- the letters are left exactly as they were and collapse on their own when idle
            self:StopTyping()
            openCommon(self, "whisper")
            self.target, self.listKind = nil, nil
            self:ClearRows()
            self:Layout()
            ns.Dock:Refresh()
            self:ShowSubs()
            self:Touch()
        end
        return
    end
    self:OpenChannel(k)
end

------------------------------------------------------------------ whisper lists
local function collectFriends()
    local out = {}
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i = 1, (BNGetNumFriends() or 0) do
            local ok, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
            local g = ok and info and info.gameAccountInfo
            if ok and info and info.bnetAccountID then
                local on = g and g.isOnline and g.characterName and g.characterName ~= ""
                out[#out + 1] = { bnid = info.bnetAccountID, bnName = info.accountName or info.battleTag or "?",
                                  charName = on and g.characterName or nil, cls = on and ns.ClassFileFromName(g.className) or nil,
                                  lvl = on and tonumber(g.characterLevel) or nil, zone = on and g.areaName or "Offline",
                                  offline = not on, fav = info.isFavorite and true or false }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.fav or false) ~= (b.fav or false) then return a.fav or false end
        if (a.offline or false) ~= (b.offline or false) then return not a.offline end
        return (a.bnName or "") < (b.bnName or "")
    end)
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, (C_FriendList.GetNumFriends() or 0) do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.connected and info.name then
                out[#out + 1] = { name = ns.Short(info.name), cls = ns.ClassFileFromName(info.className),
                                  lvl = info.level, zone = info.area }
            end
        end
    end
    return out
end

local function collectGuild()
    local out = {}
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, (GetNumGuildMembers() or 0) do
            local n, _, _, lvl, _, zone, _, _, online, _, classFile = GetGuildRosterInfo(i)
            if n and online and ns.Short(n) ~= UnitName("player") then
                out[#out + 1] = { name = ns.Short(n), cls = classFile, lvl = lvl, zone = zone }
            end
            if #out >= 60 then break end
        end
    end
    return out
end

function P:OpenList(kind)
    openCommon(self, "whisper")
    self.target, self.listKind = nil, kind
    self:StopTyping()
    self:ClearRows()
    local entries = (kind == "friends") and collectFriends() or collectGuild()
    if kind == "friends" then
        local onlyOn = ns.db.friendsOnline
        if onlyOn then
            local keep = {}
            for _, e in ipairs(entries) do if not e.offline then keep[#keep + 1] = e end end
            entries = keep
        end
        local tg = acquire()
        tg:SetParent(self.frame)
        fillPill(tg, "whisper", { w = onlyOn and "Showing: online friends only" or "Showing: all friends",
            body = "Click to switch. Favorites stay on top." }, { person = true })
        tg:SetScript("OnMouseUp", function()
            ns.db.friendsOnline = not ns.db.friendsOnline
            P:OpenList("friends")
        end)
        tg:Hide()
        self.rows[#self.rows + 1] = tg
    end
    if #entries == 0 then
        local p = acquire()
        p:SetParent(self.frame)
        fillPill(p, "whisper", { w = "Nobody here", body = kind == "friends" and (ns.db.friendsOnline and "None of your friends are online." or "You have no Battle.net friends yet.") or "No guild members are online." },
            { person = true })
        p:Hide()
        self.rows[#self.rows + 1] = p
    end
    for _, e in ipairs(entries) do
        local p = acquire()
        p:SetParent(self.frame)
        local m = { w = (e.fav and "* " or "") .. (e.bnName or e.name), bn = e.bnid ~= nil, cls = e.cls, lvl = e.lvl, bnchar = e.charName, body = e.zone or "" }
        fillPill(p, "whisper", m, { person = true })
        p:SetScript("OnMouseUp", function()
            local c
            if e.bnid then
                c = ns.GetConvo("b:" .. e.bnid, { bnid = e.bnid, bnName = e.bnName, charName = e.charName, cls = e.cls, lvl = e.lvl, zone = e.zone })
            else
                c = ns.GetConvo("w:" .. e.name, { name = e.name, cls = e.cls, lvl = e.lvl })
            end
            P:OpenConvo(c)
        end)
        p:Hide()
        self.rows[#self.rows + 1] = p
    end
    self.stick = false
    self.toTop = true   -- a list starts at its first entry
    self:Layout()
    ns.Dock:Refresh()
    self:Touch()
end

-- Rebuild what is on screen after a setting changed.
function P:Rebuild()
    if not self.frame then return end
    if self.open and self.listKind then self:OpenList(self.listKind)
    elseif self.open then self:Render() end
    for _, t in ipairs(self.toasts) do release(t) end
    wipe(self.toasts)
    self:Layout()
end

------------------------------------------------------------------ Enter key and the default chat window
-- How other chat addons do it (Chattynator, Pigeon, EllesmereUIChat, WhisperMessenger, read 2026-12-10):
--  * No hooksecurefunc / HookScript on Blizzard's chat edit boxes. Our code must never run inside Blizzard's
--    own open/close of the box: it taints the box and breaks sending (EllesmereUIChat documents this).
--  * Blizzard keeps an idle box on screen in its default "IM" chat style; the "classic" style only shows it while typing.
--  * WhisperMessenger takes the player's real chat keys with an override binding on the OPENCHAT action.
local lastTake = 0
local loginAt = GetTime()   -- Blizzard shows its box while the game loads; that is not you pressing Enter
local function takeOver(eb)
    if not ns.db or not ns.db.hideBlizzard or not P.frame or P.typing then return end
    if GetTime() - loginAt < 6 then
        -- still loading in: close Blizzard's box and stay out of the way
        C_Timer.After(0, function()
            if ChatFrameUtil and ChatFrameUtil.DeactivateChat then pcall(ChatFrameUtil.DeactivateChat, eb)
            elseif ChatEdit_DeactivateChat then pcall(ChatEdit_DeactivateChat, eb) end
        end)
        return
    end
    if type(eb) ~= "table" or not eb.GetName then return end
    local name = eb:GetName()
    if not name or not name:find("^ChatFrame%d+EditBox$") then return end
    local now = GetTime()
    if now - lastTake < 0.15 then return end
    lastTake = now
    C_Timer.After(0, function()   -- next frame, outside Blizzard's own call
        -- only when you really opened it: a box that is shown but not waiting for typing is just closed
        if eb.HasFocus and not eb:HasFocus() then
            if ChatFrameUtil and ChatFrameUtil.DeactivateChat then pcall(ChatFrameUtil.DeactivateChat, eb)
            elseif ChatEdit_DeactivateChat then pcall(ChatEdit_DeactivateChat, eb) end
            return
        end
        local chatType = eb.GetAttribute and eb:GetAttribute("chatType")
        local tell = eb.GetAttribute and eb:GetAttribute("tellTarget")
        local typed = eb:GetText()
        if type(typed) ~= "string" or (issecretvalue and issecretvalue(typed)) then typed = "" end
        if issecretvalue and (issecretvalue(tell) or issecretvalue(chatType)) then tell, chatType = nil, nil end
        if ChatFrameUtil and ChatFrameUtil.DeactivateChat then pcall(ChatFrameUtil.DeactivateChat, eb)
        elseif ChatEdit_DeactivateChat then pcall(ChatEdit_DeactivateChat, eb) end
        if chatType == "WHISPER" and tell and tell ~= "" then
            local n = ns.Short(tell) or tell
            P:OpenConvo(ns.GetConvo("w:" .. n, { name = n }))
        else
            P:OpenChannel(P.last or "general")
        end
        if typed ~= "" and P.typing then
            P.edit.box:SetText(typed)
            P.edit.box:SetCursorPosition(#typed)
        end
    end)
end

local function openOurs(prefill)
    if not (ns.db and ns.db.hideBlizzard and P.frame) then return end
    if P.typing then
        -- the oval is still open but lost the keyboard (you tabbed away and back): Enter gives it back
        if P.edit and P.edit.box and not P.edit.box:HasFocus() then
            P.edit.box:SetFocus()
            P:Touch()
        end
        return
    end
    P:OpenChannel(P.last or "general")
    if prefill and P.typing then
        P.edit.box:SetText(prefill)
        P.edit.box:SetCursorPosition(#prefill)
    end
end

function ns.ApplyEnterKeys()
    -- Blizzard's "classic" chat style shows its typing box only while typing, so it is not left sitting on screen.
    if SetCVar and GetCVar then
        if ns.db and ns.db.hideBlizzard then
            local cur = GetCVar("chatStyle")
            if cur and cur ~= "classic" then
                ns.db.savedChatStyle = ns.db.savedChatStyle or cur
                SetCVar("chatStyle", "classic")
            end
        elseif ns.db and ns.db.savedChatStyle then
            SetCVar("chatStyle", ns.db.savedChatStyle)
            ns.db.savedChatStyle = nil
        end
    end
    if InCombatLockdown and InCombatLockdown() then return end
    if not P.enterBtn then return end
    ClearOverrideBindings(P.enterBtn)
    if ns.db and ns.db.hideBlizzard then
        for _, k in ipairs({ GetBindingKey("OPENCHAT") }) do
            SetOverrideBindingClick(P.enterBtn, true, k, "XalsMumblingsEnterButton")
        end
        for _, k in ipairs({ GetBindingKey("OPENCHATSLASH") }) do
            SetOverrideBindingClick(P.enterBtn, true, k, "XalsMumblingsSlashButton")
        end
    end
end

function P:HookEnterKey()
    if self.hooked then return end
    self.hooked = true
    self.enterBtn = CreateFrame("Button", "XalsMumblingsEnterButton", UIParent)
    self.enterBtn:SetScript("OnClick", function() openOurs() end)
    local slashBtn = CreateFrame("Button", "XalsMumblingsSlashButton", UIParent)
    slashBtn:SetScript("OnClick", function() openOurs("/") end)
    -- Other ways Blizzard's box can open (whisper reply key, clicking a name): Blizzard tells everyone through
    -- EventRegistry, which keeps our code out of its secure call. We then hand over to our oval next frame.
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("ChatFrame.OnEditBoxShow", function(_, eb) takeOver(eb) end, "XalsMumblings_OnEditBoxShow")
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("UPDATE_BINDINGS")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" then loginAt = GetTime() end
        ns.ApplyEnterKeys()
    end)
    ns.ApplyEnterKeys()
end
------------------------------------------------------------------ hiding the default chat window
local hider
local saved = {}
local function targets()
    local list = {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        list[#list + 1] = _G["ChatFrame" .. i]
        list[#list + 1] = _G["ChatFrame" .. i .. "Tab"]
    end
    for _, n in ipairs({ "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton" }) do
        list[#list + 1] = _G[n]
    end
    return list
end

function ns.ApplyBlizzardChat()
    if ns.ApplyEnterKeys then ns.ApplyEnterKeys() end
    if not hider then
        hider = CreateFrame("Frame")
        hider:Hide()
    end
    for _, fr in ipairs(targets()) do
        if ns.db.hideBlizzard then
            if fr.GetParent and fr:GetParent() ~= hider then
                saved[fr] = fr:GetParent()
                pcall(fr.SetParent, fr, hider)
            end
        elseif saved[fr] then
            pcall(fr.SetParent, fr, saved[fr])
            saved[fr] = nil
        end
    end
end
