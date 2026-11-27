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

-- The bars this client has, each with its art (the segmented frame and the
-- bubbles) and its text. Names differ a little between game versions, so
-- every one is looked up and any that's missing is skipped.
local function bars()
    local out = {}
    local xp = G("MainMenuExpBar")
    if type(xp) == "table" and xp.GetStatusBarTexture then
        out[#out + 1] = { bar = xp, kind = "xp", rested = G("ExhaustionLevelFillBar"), tick = G("ExhaustionTick"),
            text = G("MainMenuBarExpText"),
            art = { "MainMenuXPBarTexture0", "MainMenuXPBarTexture1", "MainMenuXPBarTexture2", "MainMenuXPBarTexture3",
                    "MainMenuBarTexture0", "MainMenuBarTexture1" } }
    end
    local rep = G("ReputationWatchStatusBar") or (G("ReputationWatchBar") and G("ReputationWatchBar").StatusBar)
    if type(rep) == "table" and rep.GetStatusBarTexture then
        out[#out + 1] = { bar = rep, kind = "rep", text = G("ReputationWatchStatusBarText") or rep.OverlayFrame and rep.OverlayFrame.Text,
            art = { "ReputationWatchBarTexture0", "ReputationWatchBarTexture1", "ReputationWatchBarTexture2", "ReputationWatchBarTexture3",
                    "ReputationXPBarTexture0", "ReputationXPBarTexture1", "ReputationXPBarTexture2", "ReputationXPBarTexture3" } }
    end
    local max = G("MainMenuBarMaxLevelBar")
    if type(max) == "table" then out[#out + 1] = { frame = max, kind = "max" } end
    return out
end
XP.Bars = bars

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
local function fill(b)
    local bar, k = b.bar, kept[b.bar]
    local t = bar:GetStatusBarTexture()
    if t and t.SetTexture then t:SetTexture(FLAT) end
    if b.kind == "xp" then
        local a = XP.Scheme().accent
        painting = true
        bar:SetStatusBarColor(a[1], a[2], a[3], 1)
        painting = false
    elseif k.color then
        painting = true
        bar:SetStatusBarColor(k.color[1], k.color[2], k.color[3], 1)
        painting = false
    end
    if b.rested and b.rested.SetTexture then
        local a = XP.Scheme().accent
        b.rested:SetTexture(FLAT)
        b.rested:SetVertexColor(a[1], a[2], a[3], 0.35)
    end
end

local function hideArt(b)
    local k = kept[b.bar or b.frame]
    for _, name in ipairs(b.art or {}) do
        local r = G(name)
        if type(r) == "table" and r.SetAlpha and k.art[r] == nil then
            k.art[r] = r.GetAlpha and r:GetAlpha() or 1
            r:SetAlpha(0)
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
    MM.Paint(back, XP.Alpha(), 0.10, -0.6, sc)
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
            if k.back and k.back:IsShown() then MM.Paint(k.back, db.xpAlpha, 0.10, -0.6, XP.Scheme()) end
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
    if db.xpStyle ~= "blizzard" and C_Timer then C_Timer.After(1, XP.Refresh) end
end
