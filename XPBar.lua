-- RUIN Core: the game's experience bar (and the reputation bar above it when
-- you watch a faction), in the game's own look or the suite's modern one,
-- in the same design language as the other game frames: the bar's art and
-- bubbles give way to a flat fill in the look's accent on a panel in the
-- suite's HUD look (its edge, an accent line along the top, the look's
-- gradient at the opacity you pick), with faint marks every tenth, rested
-- experience as a softer band ahead of the fill, and the bar's text in the
-- suite's white. Only the look changes: the game still places the bars,
-- fills them and shows their tooltips.
local ADDON, ns = ...
local R = RUIN_API
if not R then return end
local W = R.Widgets
local MM = ns.Minimap

local XP = {}
ns.XPBar = XP

local L = ns.Looks
XP.STYLES = L.KEYS
XP.STYLE_LABEL = L.LABEL

local FLAT = "Interface\\Buttons\\WHITE8X8"
local MARKS = 10                     -- a faint mark every tenth
-- How much of the look's colour the panel takes: well into it at the top,
-- still tinted at the bottom (RUIN's navy reads as blue, each module's as its colour)
XP.TOP_TINT, XP.BOTTOM_TINT = 0.62, 0.22
local TEXT = { 1, 1, 1 }

local db
local kept = {}      -- bar -> what we changed, to give back: { tex =, color =, art = { region = alpha } }

function XP.Style()
    local s = db and db.xpStyle
    return (s and L.Valid(s)) and s or "blizzard"
end
local function modern() return XP.Style() ~= "blizzard" end
XP.Modern = modern
function XP.Scheme() local s = XP.Style(); return L.Scheme(s ~= "blizzard" and s or "pathfinder") end
function XP.Theme() local s = XP.Style(); return L.Theme(s ~= "blizzard" and s or "pathfinder") end
function XP.Alpha() return (db and db.xpAlpha) or 0.85 end

local function G(name) return rawget(_G, name) end

-- The bars this client has. The classic main menu bar has MainMenuExpBar
-- and ReputationWatchBar; newer clients (WoW Forever's included) keep them
-- in status tracking containers, each bar a frame holding a StatusBar, with
-- the container's frame art around them. Every place is looked in and any
-- status bar found there is taken, with its art, rested band and text.
local CONTAINERS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager",
                     "MainMenuBarArtFrame", "MainMenuBar" }
local function kindOf(owner, sb)
    local name = (sb.GetName and sb:GetName()) or (owner and owner.GetName and owner:GetName()) or ""
    if owner and (owner.ExhaustionLevelFillBar or owner.ExhaustionTick) then return "xp" end
    if name:find("Exp") or name:find("XP") then return "xp" end
    return "rep"
end
local function bars()
    local out, seen = {}, {}
    local function add(sb, owner, art)
        if seen[sb] or not (sb.GetStatusBarTexture) then return end
        seen[sb] = true
        owner = owner or (sb.GetParent and sb:GetParent())
        local text = owner and ((owner.OverlayFrame and owner.OverlayFrame.Text) or owner.Text or owner.OverlayText)
        out[#out + 1] = { bar = sb, kind = kindOf(owner, sb), owner = owner, artRegions = art or {},
            rested = owner and owner.ExhaustionLevelFillBar, tick = owner and owner.ExhaustionTick, text = text }
    end
    -- classic
    local xp = G("MainMenuExpBar")
    if type(xp) == "table" and xp.GetStatusBarTexture then
        local art = {}
        for _, n in ipairs({ "MainMenuXPBarTexture0", "MainMenuXPBarTexture1", "MainMenuXPBarTexture2", "MainMenuXPBarTexture3" }) do
            if G(n) then art[#art + 1] = G(n) end
        end
        seen[xp] = true
        out[#out + 1] = { bar = xp, kind = "xp", rested = G("ExhaustionLevelFillBar"), tick = G("ExhaustionTick"),
            text = G("MainMenuBarExpText"), artRegions = art }
    end
    local rep = G("ReputationWatchStatusBar")
    if type(rep) == "table" and rep.GetStatusBarTexture then
        local art = {}
        for _, n in ipairs({ "ReputationWatchBarTexture0", "ReputationWatchBarTexture1", "ReputationWatchBarTexture2", "ReputationWatchBarTexture3",
                             "ReputationXPBarTexture0", "ReputationXPBarTexture1", "ReputationXPBarTexture2", "ReputationXPBarTexture3" }) do
            if G(n) then art[#art + 1] = G(n) end
        end
        seen[rep] = true
        out[#out + 1] = { bar = rep, kind = "rep", text = G("ReputationWatchStatusBarText"), artRegions = art }
    end
    -- status tracking containers: walk them for status bars
    local function walk(f, depth, art)
        if type(f) ~= "table" or depth > 4 then return end
        if f.GetObjectType and f:GetObjectType() == "StatusBar" then add(f, f.GetParent and f:GetParent(), art); return end
        if f.StatusBar and type(f.StatusBar) == "table" and f.StatusBar.GetStatusBarTexture then add(f.StatusBar, f, art) end
        if type(f.bars) == "table" then for _, x in pairs(f.bars) do walk(x, depth + 1, art) end end
        if f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do walk(c, depth + 1, art) end end
    end
    for _, n in ipairs(CONTAINERS) do
        local c = G(n)
        if type(c) == "table" then
            local art = {}
            for _, k in ipairs({ "BarFrameTexture", "BarFrame", "Border", "Overlay" }) do
                if type(c[k]) == "table" and c[k].SetAlpha then art[#art + 1] = c[k] end
            end
            walk(c, 1, art)
        end
    end
    local max = G("MainMenuBarMaxLevelBar")
    if type(max) == "table" then out[#out + 1] = { frame = max, kind = "max" } end
    return out
end
XP.Bars = bars

-- What /ruin xpbar prints: the bars found, so a client that hides them
-- somewhere new can be added.
function XP.Report()
    local found = bars()
    local out = {}
    for _, b in ipairs(found) do
        local f = b.bar or b.frame
        local name = (f.GetName and f:GetName()) or (b.owner and b.owner.GetName and b.owner:GetName() and (b.owner:GetName() .. ".StatusBar")) or "?"
        out[#out + 1] = ("%s (%s, %d art%s)"):format(name, b.kind, #(b.artRegions or {}), f.IsShown and (f:IsShown() and "" or ", hidden") or "")
    end
    return #out > 0 and table.concat(out, "; ") or "none found"
end

-- The panel behind a bar, with its accent line and the tenth marks.
local function panel(b)
    local bar = b.bar
    local k = kept[bar]
    if k.back then return k.back end
    local back = CreateFrame("Frame", nil, bar)
    if back.SetFrameLevel and bar.GetFrameLevel then back:SetFrameLevel(math.max(0, (bar:GetFrameLevel() or 1) - 1)) end
    if back.EnableMouse then back:EnableMouse(false) end
    back:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    back.ruinTheme = XP.Theme()
    if W.Skin then W.Skin(back, "bg", 0.9, "border") end
    back.band = back:CreateTexture(nil, "ARTWORK")
    back.band:SetHeight(1)
    back.band:SetPoint("TOPLEFT", 1, -1)
    back.band:SetPoint("TOPRIGHT", -1, -1)
    -- the marks sit over the fill, so they're on a frame above the bar
    local over = CreateFrame("Frame", nil, bar)
    if over.SetFrameLevel and bar.GetFrameLevel then over:SetFrameLevel((bar:GetFrameLevel() or 1) + 2) end
    if over.EnableMouse then over:EnableMouse(false) end
    over:SetAllPoints(bar)
    back.marks = {}
    for i = 1, MARKS - 1 do
        local m = over:CreateTexture(nil, "OVERLAY")
        m:SetWidth(1)
        back.marks[i] = m
    end
    -- a soft light along the top of the bar
    back.gloss = over:CreateTexture(nil, "OVERLAY", nil, -1)
    back.gloss:SetTexture(FLAT)
    back.gloss:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    back.gloss:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    back.gloss:SetHeight(math.max(2, ((bar.GetHeight and bar:GetHeight()) or 10) * 0.5))
    if not gradient(back.gloss, { 1, 1, 1 }, { 1, 1, 1 }, 0) then back.gloss:SetVertexColor(1, 1, 1, 0.08) end
    if back.gloss.SetGradient and CreateColor then
        pcall(back.gloss.SetGradient, back.gloss, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.16))
    end
    back.over = over
    k.back = back
    return back
end

local function placeMarks(b, back)
    local bar = b.bar
    local w = bar.GetWidth and bar:GetWidth() or 0
    local sc = XP.Scheme()
    local e = sc.edge or { 0.3, 0.3, 0.3 }
    for i, m in ipairs(back.marks) do
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", bar, "TOPLEFT", math.floor(w * i / MARKS + 0.5), 0)
        m:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", math.floor(w * i / MARKS + 0.5), 0)
        m:SetColorTexture(e[1], e[2], e[3], 0.55)
        m:Show()
    end
end

-- the fill: the look's accent; reputation keeps the game's standing colors
local painting = false
-- A colour from a to b: the fill runs from a deeper shade of its colour on
-- the left to a bright one where it ends, like a modern progress bar.
local function shade(c, t) return { c[1] * t, c[2] * t, c[3] * t } end
local function lift(c, t) return { c[1] + (1 - c[1]) * t, c[2] + (1 - c[2]) * t, c[3] + (1 - c[3]) * t } end
local function gradient(tex, from, to, alpha)
    if not (tex and tex.SetGradient and CreateColor) then return false end
    return pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(from[1], from[2], from[3], alpha or 1),
        CreateColor(to[1], to[2], to[3], alpha or 1))
end

-- the fill: the look's accent; reputation keeps the game's standing colors
local painting = false
local function fill(b)
    local bar, k = b.bar, kept[b.bar]
    local t = bar:GetStatusBarTexture()
    if t and t.SetTexture then t:SetTexture(FLAT) end
    local c = b.kind == "xp" and XP.Scheme().accent or k.color
    if c then
        painting = true
        -- white under the gradient, so the gradient's colours show true
        if gradient(t, shade(c, 0.55), lift(c, 0.25), 1) then bar:SetStatusBarColor(1, 1, 1, 1)
        else bar:SetStatusBarColor(c[1], c[2], c[3], 1) end
        painting = false
    end
    if b.rested and b.rested.SetTexture then
        local a = XP.Scheme().accent
        b.rested:SetTexture(FLAT)
        b.rested:SetVertexColor(1, 1, 1, 1)
        if not gradient(b.rested, shade(a, 0.7), lift(a, 0.35), 0.38) then b.rested:SetVertexColor(a[1], a[2], a[3], 0.35) end
    end
end

local function hideArt(b)
    local k = kept[b.bar or b.frame]
    local function off(r)
        if type(r) == "table" and r.SetAlpha and k.art[r] == nil then
            k.art[r] = r.GetAlpha and r:GetAlpha() or 1
            r:SetAlpha(0)
        end
    end
    for _, r in ipairs(b.artRegions or {}) do off(r) end
    -- the bar's own background and frame textures (not its fill, nor the rested band)
    local fillT = b.bar.GetStatusBarTexture and b.bar:GetStatusBarTexture()
    if b.bar.GetRegions then
        for _, r in ipairs({ b.bar:GetRegions() }) do
            if r ~= fillT and r ~= b.rested and r.GetObjectType and r:GetObjectType() == "Texture" then off(r) end
        end
    end
end

local function style(b)
    if b.kind == "max" then
        -- at the level cap the game shows its art in the bar's place: just the art, faded out
        local k = kept[b.frame] or { art = {} }
        kept[b.frame] = k
        if k.alpha == nil then k.alpha = b.frame.GetAlpha and b.frame:GetAlpha() or 1 end
        if b.frame.SetAlpha then b.frame:SetAlpha(0) end
        return
    end
    local bar = b.bar
    local k = kept[bar]
    if not k then
        local t = bar:GetStatusBarTexture()
        local r, g, bl = 1, 1, 1
        if bar.GetStatusBarColor then r, g, bl = bar:GetStatusBarColor() end
        k = { tex = t and t.GetTexture and t:GetTexture(), color = { r or 1, g or 1, bl or 1 }, art = {},
              rested = b.rested and b.rested.GetTexture and b.rested:GetTexture() }
        if b.rested and b.rested.GetVertexColor then k.restedColor = { b.rested:GetVertexColor() } end
        if b.text and b.text.GetTextColor then k.textColor = { b.text:GetTextColor() } end
        kept[bar] = k
        -- the game recolors the bar (rested or not, a new faction): keep the look's
        if hooksecurefunc and not k.hooked then
            k.hooked = true
            hooksecurefunc(bar, "SetStatusBarColor", function(self, cr, cg, cb)
                if painting or not modern() then return end
                local kk = kept[self]
                if kk and b.kind == "rep" then kk.color = { cr, cg, cb } end
                fill(b)
            end)
        end
    end
    hideArt(b)
    fill(b)
    local back = panel(b)
    local sc, a = XP.Scheme(), XP.Scheme().accent
    back.band:SetColorTexture(a[1], a[2], a[3], 0.9)
    MM.Paint(back, XP.Alpha(), XP.TOP_TINT, XP.BOTTOM_TINT, sc)
    back:Show()
    back.over:Show()
    placeMarks(b, back)
    if b.text and b.text.SetTextColor then b.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3]) end
end

local function unstyle(b)
    if b.kind == "max" then
        local k = kept[b.frame]
        if k and k.alpha ~= nil and b.frame.SetAlpha then b.frame:SetAlpha(k.alpha) end
        return
    end
    local bar, k = b.bar, kept[b.bar]
    if not k then return end
    local t = bar:GetStatusBarTexture()
    if t and t.SetTexture and k.tex then t:SetTexture(k.tex) end
    painting = true
    if k.color then bar:SetStatusBarColor(k.color[1], k.color[2], k.color[3], 1) end
    painting = false
    for r, alpha in pairs(k.art) do r:SetAlpha(alpha) end
    k.art = {}
    if b.rested then
        if k.rested and b.rested.SetTexture then b.rested:SetTexture(k.rested) end
        if k.restedColor and b.rested.SetVertexColor then b.rested:SetVertexColor(unpack(k.restedColor)) end
    end
    if b.text and k.textColor and b.text.SetTextColor then b.text:SetTextColor(unpack(k.textColor)) end
    if k.back then k.back:Hide(); k.back.over:Hide() end
    -- the game repaints its own colors on its next update: ask for one now
    if b.kind == "xp" and MainMenuExpBar_Update then pcall(MainMenuExpBar_Update) end
end

function XP.Refresh()
    if not db then return end
    local on = modern()
    for _, b in ipairs(bars()) do
        local ok, err = pcall(on and style or unstyle, b)
        if not ok and ns.ReportError then ns.ReportError(err) end
    end
end
XP.Apply = XP.Refresh

function XP.SetStyle(s)
    if not L.Valid(s) then return false end
    db.xpStyle = s
    for _, k in pairs(kept) do
        if k.back then
            k.back.ruinTheme, k.back.ruinThemeFound = XP.Theme(), nil
            if W.Skin and s ~= "blizzard" then W.Skin(k.back, "bg", 0.9, "border") end
        end
    end
    XP.Refresh()
    return true
end

function XP.SetAlpha(a)
    if type(a) ~= "number" then return false end
    db.xpAlpha = math.max(0, math.min(1, a))
    if modern() then
        for _, k in pairs(kept) do
            if k.back and k.back:IsShown() then MM.Paint(k.back, db.xpAlpha, XP.TOP_TINT, XP.BOTTOM_TINT, XP.Scheme()) end
        end
    end
    return true
end

-- Leveling, rested changes, a newly watched faction or a resized bar: look again.
local events
function XP.Init(cdb)
    db = cdb
    if db.xpStyle == nil then db.xpStyle = "blizzard" end
    if type(db.xpAlpha) ~= "number" then db.xpAlpha = 0.85 end
    events = events or CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "UPDATE_FACTION", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
        pcall(events.RegisterEvent, events, e)
    end
    events:SetScript("OnEvent", function() if modern() then XP.Refresh() end end)
    -- the game swaps and lays out its bars on its own: look again now and then (cheap when styled)
    local since = 0
    events:SetScript("OnUpdate", function(_, el)
        since = since + (el or 0)
        if since < 2 then return end
        since = 0
        if modern() then XP.Refresh() end
    end)
    for _, n in ipairs(CONTAINERS) do
        local c = G(n)
        if type(c) == "table" and hooksecurefunc then
            for _, fn in ipairs({ "UpdateBarsShown", "LayoutBars", "UpdateBarVisibility", "SetShownBars" }) do
                if type(c[fn]) == "function" then pcall(hooksecurefunc, c, fn, function() if modern() then XP.Refresh() end end) end
            end
        end
    end
    if db.xpStyle ~= "blizzard" and C_Timer then C_Timer.After(1, XP.Refresh) end
end
