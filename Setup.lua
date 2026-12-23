-- Setup.lua
-- The drop-down and font pickers, and the first-start setup walkthrough.
local _, ns = ...
local C = ns.COLORS
local Setup = {}
ns.Setup = Setup

local FIRA = ns.FONTS .. "FiraSans-Medium.ttf"

local function setFont(fs, file, size)
    if not fs:SetFont(file or FIRA, size, "") then fs:SetFont(FIRA, size, "") end
end

------------------------------------------------------------------ drop-down (always opens downward)
local list, catcher
local ROW_H, MAX_ROWS = 24, 8

local function closeList()
    if list then list:Hide() list.owner = nil end
    if catcher then catcher:Hide() end
end

local function openList(owner, items, current, onPick)
    if not list then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN_DIALOG")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", closeList)
        catcher:Hide()
        list = CreateFrame("Frame", nil, UIParent)
        list:SetFrameStrata("FULLSCREEN_DIALOG")
        list:SetFrameLevel(catcher:GetFrameLevel() + 3)
        list:EnableMouse(true)
        list.shape = ns.Shape(list, 10)
        list.shape:SetColors(C.bgOn, C.acc)
        list.sf = CreateFrame("ScrollFrame", nil, list)
        list.sf:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4)
        list.sf:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -4, 4)
        list.ct = CreateFrame("Frame", nil, list.sf)
        list.sf:SetScrollChild(list.ct)
        list.sf:EnableMouseWheel(true)
        list.sf:SetScript("OnMouseWheel", function(s, d)
            local range = s:GetVerticalScrollRange() or 0
            s:SetVerticalScroll(math.max(0, math.min(range, (s:GetVerticalScroll() or 0) - d * ROW_H * 2)))
        end)
        list.rows = {}
        list:Hide()
    end
    local w = owner:GetWidth()
    local n = #items
    local viewH = math.min(n, MAX_ROWS) * ROW_H
    list:SetSize(w, viewH + 8)
    list.ct:SetSize(w - 8, math.max(1, n * ROW_H))
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    local pos
    for i, it in ipairs(items) do
        local row = list.rows[i]
        if not row then
            row = CreateFrame("Button", nil, list.ct)
            row.fs = row:CreateFontString(nil, "OVERLAY")
            row.fs:SetPoint("LEFT", 10, 0)
            row.fs:SetPoint("RIGHT", -6, 0)
            row.fs:SetJustifyH("LEFT")
            row.fs:SetWordWrap(false)
            row.hl = row:CreateTexture(nil, "BACKGROUND")
            row.hl:SetAllPoints()
            row.hl:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 0.18)
            row.hl:Hide()
            row:SetScript("OnEnter", function(s) s.hl:Show() end)
            row:SetScript("OnLeave", function(s) s.hl:Hide() end)
            row:SetScript("OnClick", function(s)
                local pick = list.onPick
                closeList()
                if pick and s.item then pick(s.item) end
            end)
            list.rows[i] = row
        end
        row.item = it
        row:SetSize(w - 8, ROW_H)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", list.ct, "TOPLEFT", 0, -(i - 1) * ROW_H)
        setFont(row.fs, it.font, 13)
        row.fs:SetText(it.text)
        if it.value == current then
            row.fs:SetTextColor(1, 0.86, 0.5)
            pos = (i - 1) * ROW_H
        else
            row.fs:SetTextColor(0.9, 0.88, 0.82)
        end
        row:Show()
    end
    for i = n + 1, #list.rows do list.rows[i]:Hide() end
    list.onPick, list.owner = onPick, owner
    catcher:Show()
    list:Show()
    local range = math.max(0, n * ROW_H - viewH)
    list.sf:SetVerticalScroll(pos and math.min(range, math.max(0, pos - ROW_H)) or 0)
end

-- getItems() -> { { text=, value=, font=(file, optional) } }, getCurrent() -> value, onPick(item)
function ns.Dropdown(parent, w, getItems, getCurrent, onPick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 26)
    b.shape = ns.Shape(b, 13)
    b.shape:SetColors(C.bg, C.line)
    b.fs = b:CreateFontString(nil, "OVERLAY")
    b.fs:SetFont(FIRA, 13, "")
    b.fs:SetPoint("LEFT", 12, 0)
    b.fs:SetPoint("RIGHT", -26, 0)
    b.fs:SetJustifyH("LEFT")
    b.fs:SetWordWrap(false)
    b.fs:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetTexture(ns.MEDIA .. "Chevron")
    b.arrow:SetSize(14, 14)
    b.arrow:SetPoint("RIGHT", -8, 0)
    b.arrow:SetVertexColor(C.acc[1], C.acc[2], C.acc[3])
    function b:SetLabel(text, file)
        setFont(self.fs, file, 13)
        self.fs:SetText(text)
    end
    b:SetScript("OnEnter", function(s) s.shape:SetColors(C.bg, C.acc) end)
    b:SetScript("OnLeave", function(s) s.shape:SetColors(C.bg, C.line) end)
    b:SetScript("OnClick", function(s)
        if list and list:IsShown() and list.owner == s then closeList() return end
        openList(s, getItems(), getCurrent(), onPick)
    end)
    b:SetScript("OnHide", closeList)
    return b
end

------------------------------------------------------------------ font pickers: a style list, then the fonts in it
function ns.MakeFontPickers(parent, wStyle, wFont, onChange)
    local pick = {}
    local sections = ns.FontSections()
    local sec = 1
    local function locate()
        for i, s in ipairs(sections) do
            for _, f in ipairs(s.fonts) do
                if f.key == ns.db.font then return i end
            end
        end
        return 1
    end
    pick.style = ns.Dropdown(parent, wStyle, function()
        sections = ns.FontSections()
        local out = {}
        for i, s in ipairs(sections) do out[i] = { text = s.name .. " (" .. #s.fonts .. ")", value = i } end
        return out
    end, function() return sec end, function(it)
        sec = it.value
        local first = sections[sec] and sections[sec].fonts[1]
        if first then ns.db.font = first.key end
        pick.Refresh()
        if onChange then onChange() end
    end)
    pick.font = ns.Dropdown(parent, wFont, function()
        local s = sections[sec] or sections[1]
        local out = {}
        for i, f in ipairs(s.fonts) do out[i] = { text = f.name, font = f.file, value = f.key } end
        return out
    end, function() return ns.db.font end, function(it)
        ns.db.font = it.value
        pick.Refresh()
        if onChange then onChange() end
    end)
    function pick.Refresh()
        sections = ns.FontSections()
        sec = locate()
        pick.style:SetLabel(sections[sec].name .. " (" .. #sections[sec].fonts .. ")")
        pick.font:SetLabel(ns.FontName(), ns.MsgFontFile())
    end
    pick.Refresh()
    return pick
end

------------------------------------------------------------------ the walkthrough
local PAGES

local function applyLook()
    if ns.Panel then ns.Panel:Rebuild() end
    if Setup.UpdatePreview then Setup:UpdatePreview() end
end

local function pageText(page, text)
    local fs = ns.UI.desc(page, text, 0, 0, 440)
    fs:SetTextColor(0.9, 0.88, 0.82)
    setFont(fs, FIRA, 13)
    return fs
end

PAGES = {
    { title = "Where it sits", build = function(page)
        pageText(page, "The chat bubble starts in the bottom-left corner of your screen. Look for the glowing circle there. Drag it wherever you want it, then tick Locked so it cannot be moved by accident.")
        local cb = ns.UI.check(page, function() return ns.db.locked end, function(v) ns.Dock:SetLocked(v) end)
        cb:SetPoint("TOPLEFT", 0, -90)
        cb:HookScript("OnShow", function(s) s:SetChecked(ns.db.locked) end)
        ns.UI.label(page, "Locked", 13):SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end, glow = true },

    { title = "The Blizzard chat window", build = function(page)
        pageText(page, "Mumblings replaces the Blizzard chat window. You can hide the Blizzard chat window so it is not in the way.")
        local cb = ns.UI.check(page, function() return ns.db.hideBlizzard end, function(v)
            ns.db.hideBlizzard = v
            ns.ApplyBlizzardChat()
        end)
        cb:SetPoint("TOPLEFT", 0, -64)
        cb:HookScript("OnShow", function(s) s:SetChecked(ns.db.hideBlizzard) end)
        ns.UI.label(page, "Hide the Blizzard chat window", 13):SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end },

    { title = "Your channels", build = function(page)
        pageText(page, "Tick the letters you want showing all the time. The ones you untick fade out but are still there: they light up when a message arrives and you can still click them. Nothing is lost.")
        local names = { party = "Party / Raid" }
        for i, k in ipairs(ns.ORDER) do
            local ch = ns.CH[k]
            local cb = ns.UI.check(page, function() return not (ns.db.faded and ns.db.faded[k]) end, function(v)
                ns.db.faded = ns.db.faded or {}
                ns.db.faded[k] = (not v) or nil
                ns.Dock:Refresh()
            end)
            cb:SetPoint("TOPLEFT", ((i - 1) % 2) * 220, -86 - math.floor((i - 1) / 2) * 30)
            cb:HookScript("OnShow", function(s) s:SetChecked(not (ns.db.faded and ns.db.faded[k])) end)
            ns.UI.label(page, names[k] or ch.name, 13, ch.c[1], ch.c[2], ch.c[3]):SetPoint("LEFT", cb, "RIGHT", 4, 0)
        end
    end },

    { title = "Text", build = function(page)
        pageText(page, "Pick the text size and font for your messages.")
        ns.UI.label(page, "Text size", 13):SetPoint("TOPLEFT", 0, -46)
        ns.UI.slider(page, 10, 24, 1, function() return ns.db.size end, function(v) ns.db.size = v applyLook() end,
            function(v) return v .. " pt" end):SetPoint("TOPLEFT", 130, -48)
        ns.UI.label(page, "Font style", 13):SetPoint("TOPLEFT", 0, -86)
        ns.UI.label(page, "Font", 13):SetPoint("TOPLEFT", 0, -122)
        local pick = ns.MakeFontPickers(page, 230, 230, applyLook)
        pick.style:SetPoint("TOPLEFT", 130, -80)
        pick.font:SetPoint("TOPLEFT", 130, -116)
        page:HookScript("OnShow", function() pick.Refresh() Setup:UpdatePreview() end)
        -- a sample message in the chosen font and size
        ns.UI.label(page, "Preview", 11, 0.54, 0.54, 0.60):SetPoint("TOPLEFT", 0, -158)
        local pv = CreateFrame("Frame", nil, page)
        pv:SetSize(440, 70)
        pv:SetPoint("TOPLEFT", 0, -174)
        pv.shape = ns.Shape(pv, 18)
        pv.shape:SetColors(C.bg, { C.acc[1], C.acc[2], C.acc[3], 0.4 })
        pv.name = pv:CreateFontString(nil, "OVERLAY")
        pv.name:SetPoint("TOPLEFT", 16, -10)
        pv.cls = pv:CreateFontString(nil, "OVERLAY")
        pv.cls:SetPoint("LEFT", pv.name, "RIGHT", 7, 0)
        pv.tx = pv:CreateFontString(nil, "OVERLAY")
        pv.tx:SetPoint("TOPLEFT", pv.name, "BOTTOMLEFT", 0, -4)
        pv.tx:SetWidth(408)
        pv.tx:SetJustifyH("LEFT")
        pv.tx:SetWordWrap(true)
        Setup.preview = pv
    end },

    { title = "Timing", build = function(page)
        pageText(page, "These only apply when your tabs are tucked into the bubble. With tabs out, chat stays open.")
        ns.UI.label(page, "Pop-up stays for", 13):SetPoint("TOPLEFT", 0, -64)
        ns.UI.slider(page, 0.5, 10, 0.5, function() return ns.db.pillSeconds end, function(v) ns.db.pillSeconds = v end,
            function(v) return v .. " s" end):SetPoint("TOPLEFT", 150, -66)
        ns.UI.label(page, "Chat closes after", 13):SetPoint("TOPLEFT", 0, -104)
        ns.UI.slider(page, 3, 30, 1, function() return ns.db.retractSeconds end, function(v) ns.db.retractSeconds = v end,
            function(v) return v .. " s" end):SetPoint("TOPLEFT", 150, -106)
    end },

    { title = "Loot", loot = true, build = function(page)
        pageText(page, "The Loot tab starts out collecting everything you pick up. Open the Loot settings and untick what you do not want to see or have pop up. The choices are saved separately for each character, so open this on each one.")
    end },

    { title = "All set", build = function(page)
        pageText(page, "That is the setup. Type |cffc8a85a/mum|r any time to open the settings and change any of this again.")
    end },
}

function Setup:UpdatePreview()
    local pv = self.preview
    if not pv then return end
    local file, size = ns.MsgFontFile(), ns.db.size
    setFont(pv.name, file, math.floor(size * 0.96 + 0.5))
    pv.name:SetTextColor(0, 0.44, 0.87)
    pv.name:SetText("Thrallbro")
    setFont(pv.cls, file, math.max(8, math.floor(size * 0.81 + 0.5)))
    pv.cls:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
    pv.cls:SetText("Shaman <24>")
    setFont(pv.tx, file, size)
    pv.tx:SetTextColor(C.acc[1], C.acc[2], C.acc[3])
    pv.tx:SetText("anyone doing the Deadmines run? LFM, need a healer.")
end

function Setup:Finish()
    ns.db.setupDone = true
    if self.frame then self.frame:Hide() end
    if ns.Dock then ns.Dock:GlowBubble(false) end
end

function Setup:Show(i)
    local f = self.frame
    self.i = math.max(1, math.min(#PAGES, i))
    for n, p in ipairs(PAGES) do
        if p.frame then p.frame:SetShown(n == self.i) end
    end
    local g = PAGES[self.i]
    f.title:SetText(g.title)
    f.step:SetText("Step " .. self.i .. " of " .. #PAGES)
    for n, d in ipairs(f.dots) do
        if n == self.i then d:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1) else d:SetVertexColor(0.25, 0.2, 0.1, 1) end
    end
    f.back:SetShown(self.i > 1)
    f.skip:SetShown(self.i < #PAGES)
    f.lootBtn:SetShown(g.loot and true or false)
    f.nextBtn.fs:SetText(self.i == #PAGES and "Finish" or "Next")
    if ns.Dock then ns.Dock:GlowBubble(g.glow and true or false) end
end

function Setup:Open(i)
    local f = self.frame
    if not f then
        f = CreateFrame("Frame", "XalsMumblingsSetup", UIParent)
        f:SetSize(540, 384)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(s) s:StartMoving() end)
        f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)
        f.shape = ns.Shape(f, 16)
        f.shape:SetColors({ 0.035, 0.035, 0.04, 0.98 }, C.acc)
        f.title = ns.UI.label(f, "", 18, C.acc[1], C.acc[2], C.acc[3])
        f.title:SetPoint("TOPLEFT", 24, -20)
        f.step = ns.UI.label(f, "", 11, 0.54, 0.54, 0.60)
        f.step:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)

        for _, p in ipairs(PAGES) do
            p.frame = CreateFrame("Frame", nil, f)
            p.frame:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -72)
            p.frame:SetSize(470, 250)
            p.build(p.frame)
            p.frame:Hide()
        end

        f.skip = ns.UI.button(f, "Skip setup", 90, function() Setup:Finish() end)
        f.skip:SetPoint("BOTTOMLEFT", 20, 20)
        f.dots = {}
        for n = 1, #PAGES do
            local d = f:CreateTexture(nil, "OVERLAY")
            d:SetTexture(ns.MEDIA .. "Disc")
            d:SetSize(8, 8)
            d:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 124 + (n - 1) * 14, 29)
            f.dots[n] = d
        end
        f.lootBtn = ns.UI.button(f, "Open Loot settings", 138, function() ns.OpenTabSettings("loot") end)
        f.lootBtn:SetPoint("BOTTOMLEFT", 232, 20)
        f.nextBtn = ns.UI.button(f, "Next", 66, function()
            if Setup.i >= #PAGES then Setup:Finish() else Setup:Show(Setup.i + 1) end
        end)
        f.nextBtn:SetPoint("BOTTOMRIGHT", -20, 20)
        f.back = ns.UI.button(f, "Back", 60, function() Setup:Show(Setup.i - 1) end)
        f.back:SetPoint("RIGHT", f.nextBtn, "LEFT", -8, 0)
        self.frame = f
    end
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, -math.floor(UIParent:GetHeight() * 0.2))
    f:Show()
    f:Raise()
    self:Show(i or 1)
end
