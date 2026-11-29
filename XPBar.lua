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
local CONTAINERS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager" }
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
    local text = #out > 0 and table.concat(out, "; ") or "none found"
    if #XP.errors > 0 then text = text .. ". Error: " .. XP.errors[#XP.errors] end
    return text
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
    -- the fill's depth: a dark shade from its left end, fading out where it ends
    back.shade = over:CreateTexture(nil, "ARTWORK")
    back.shade:SetTexture(FLAT)
    local ok = back.shade.SetGradient and CreateColor
        and pcall(back.shade.SetGradient, back.shade, "HORIZONTAL", CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
    if not ok then back.shade:SetVertexColor(0, 0, 0, 0.25) end
    back.shade:Hide()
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
        m:SetColorTexture(0, 0, 0, 0.45)            -- dark cuts, not light lines: no white on the bar
        m:Show()
    end
end

-- the fill: the look's accent; reputation keeps the game's standing colors.
-- A status bar repaints its own texture, so the fill stays one colour and the
-- gradient comes from a shade laid over it: deeper on the left, clear where
-- the fill ends.
local painting = false
local function fill(b)
    local bar, k = b.bar, kept[b.bar]
    local t = bar:GetStatusBarTexture()
    if t and t.SetTexture then t:SetTexture(FLAT) end
    local c = b.kind == "xp" and XP.Scheme().accent or k.color
    if c then
        painting = true
        bar:SetStatusBarColor(c[1], c[2], c[3], 1)
        painting = false
    end
    local back = k.back
    if back and back.shade and t then
        back.shade:ClearAllPoints()
        back.shade:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
        back.shade:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
        back.shade:Show()
    end
    if b.rested and b.rested.SetTexture then
        local a = XP.Scheme().accent
        b.rested:SetTexture(FLAT)
        b.rested:SetVertexColor(a[1], a[2], a[3], 0.30)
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

-- The rested marker (the game's tick where rested experience runs out): its
-- art gives way to a thin line in the look's accent with a soft glow either
-- side that breathes slowly. The game still moves it and shows its tooltip.
local GLOW_W = 10
local function tickGlow(b, on)
    local tick = b.tick
    if type(tick) ~= "table" then return end
    local k = kept[b.bar]
    if on then
        k.tickArt = k.tickArt or {}
        local function off(r)
            if type(r) == "table" and r.SetAlpha and k.tickArt[r] == nil then
                k.tickArt[r] = r.GetAlpha and r:GetAlpha() or 1
                r:SetAlpha(0)
            end
        end
        if tick.GetNormalTexture then off(tick:GetNormalTexture()) end
        if tick.GetHighlightTexture then off(tick:GetHighlightTexture()) end
        if tick.GetPushedTexture then off(tick:GetPushedTexture()) end
        if tick.GetRegions then for _, r in ipairs({ tick:GetRegions() }) do off(r) end end
        local g = k.glow
        if not g then
            g = CreateFrame("Frame", nil, tick)
            if g.EnableMouse then g:EnableMouse(false) end
            if g.SetFrameLevel and tick.GetFrameLevel then g:SetFrameLevel((tick:GetFrameLevel() or 1) + 1) end
            -- as tall as the bar, centred on the tick
            g:SetPoint("TOP", tick, "CENTER", 0, ((b.bar.GetHeight and b.bar:GetHeight()) or 10) / 2 + 2)
            g:SetPoint("BOTTOM", tick, "CENTER", 0, -((b.bar.GetHeight and b.bar:GetHeight()) or 10) / 2 - 2)
            g:SetWidth(GLOW_W * 2 + 2)
            local function piece(layer)
                local t = g:CreateTexture(nil, layer)
                t:SetTexture(FLAT)
                if t.SetBlendMode then t:SetBlendMode("ADD") end
                return t
            end
            g.line = piece("OVERLAY")
            g.line:SetWidth(2)
            g.line:SetPoint("TOP", g, "TOP", 0, 0)
            g.line:SetPoint("BOTTOM", g, "BOTTOM", 0, 0)
            g.left, g.right = piece("ARTWORK"), piece("ARTWORK")
            g.left:SetPoint("TOPRIGHT", g.line, "TOPLEFT", 0, 0)
            g.left:SetPoint("BOTTOMRIGHT", g.line, "BOTTOMLEFT", 0, 0)
            g.left:SetWidth(GLOW_W)
            g.right:SetPoint("TOPLEFT", g.line, "TOPRIGHT", 0, 0)
            g.right:SetPoint("BOTTOMLEFT", g.line, "BOTTOMRIGHT", 0, 0)
            g.right:SetWidth(GLOW_W)
            -- a slow breath
            local ag = g.CreateAnimationGroup and g:CreateAnimationGroup()
            local fade = ag and ag.CreateAnimation and ag:CreateAnimation("Alpha")
            if fade then
                ag:SetLooping("BOUNCE")
                if fade.SetFromAlpha then fade:SetFromAlpha(1); fade:SetToAlpha(0.55) end
                if fade.SetDuration then fade:SetDuration(1.2) end
                if fade.SetSmoothing then fade:SetSmoothing("IN_OUT") end
                g.breath = ag
            end
            k.glow = g
        end
        local a = XP.Scheme().accent
        g.line:SetVertexColor(a[1], a[2], a[3], 1)
        local okL = g.left.SetGradient and CreateColor and pcall(g.left.SetGradient, g.left, "HORIZONTAL",
            CreateColor(a[1], a[2], a[3], 0), CreateColor(a[1], a[2], a[3], 0.7))
        local okR = g.right.SetGradient and CreateColor and pcall(g.right.SetGradient, g.right, "HORIZONTAL",
            CreateColor(a[1], a[2], a[3], 0.7), CreateColor(a[1], a[2], a[3], 0))
        if not okL then g.left:SetVertexColor(a[1], a[2], a[3], 0.3) end
        if not okR then g.right:SetVertexColor(a[1], a[2], a[3], 0.3) end
        g:Show()
        if g.breath and not (g.breath.IsPlaying and g.breath:IsPlaying()) then g.breath:Play() end
    else
        for r, alpha in pairs(k.tickArt or {}) do r:SetAlpha(alpha) end
        k.tickArt = nil
        if k.glow then
            if k.glow.breath then k.glow.breath:Stop() end
            k.glow:Hide()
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
        k = { tex = t and t.GetTexture and t:GetTexture(), atlas = t and t.GetAtlas and t:GetAtlas(), color = { r or 1, g or 1, bl or 1 }, art = {},
              rested = b.rested and b.rested.GetTexture and b.rested:GetTexture(),
              restedAtlas = b.rested and b.rested.GetAtlas and b.rested:GetAtlas() }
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
    tickGlow(b, true)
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
    if t and k.atlas and t.SetAtlas then t:SetAtlas(k.atlas)
    elseif t and t.SetTexture and k.tex then t:SetTexture(k.tex) end
    painting = true
    if k.color then bar:SetStatusBarColor(k.color[1], k.color[2], k.color[3], 1) end
    painting = false
    for r, alpha in pairs(k.art) do r:SetAlpha(alpha) end
    k.art = {}
    if b.rested then
        if k.restedAtlas and b.rested.SetAtlas then b.rested:SetAtlas(k.restedAtlas)
        elseif k.rested and b.rested.SetTexture then b.rested:SetTexture(k.rested) end
        if k.restedColor and b.rested.SetVertexColor then b.rested:SetVertexColor(unpack(k.restedColor)) end
    end
    if b.text and k.textColor and b.text.SetTextColor then b.text:SetTextColor(unpack(k.textColor)) end
    if k.back then k.back:Hide(); k.back.over:Hide() end
    tickGlow(b, false)
    -- the game repaints its own bar on its next update: ask for one now
    if b.kind == "xp" and MainMenuExpBar_Update then pcall(MainMenuExpBar_Update) end
    if b.owner and type(b.owner.Update) == "function" then pcall(b.owner.Update, b.owner) end
    if b.owner and type(b.owner.UpdateAll) == "function" then pcall(b.owner.UpdateAll, b.owner) end
end

-- A bar that trips an error is left to the game from then on, and the error
-- is reported once (not on every refresh). /ruin xpbar shows it.
local broken = {}
XP.errors = {}
function XP.Refresh()
    if not db or ns.loading then return end          -- not while a loading screen rebuilds the bars
    if XP.backstop then XP.backstop:Show() end       -- the look now and then (it stops itself in the game's look)
    local on = modern()
    for _, b in ipairs(bars()) do
        local f = b.bar or b.frame
        if not broken[f] then
            local ok, err = pcall(on and style or unstyle, b)
            if not ok then
                broken[f] = true
                XP.errors[#XP.errors + 1] = tostring(err)
                pcall(unstyle, b)                 -- hand that bar back as it was
                if ns.ReportError and #XP.errors == 1 then ns.ReportError(err) end
            end
        end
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
    -- the game swaps and lays out its bars on its own: look again now and then (cheap when styled).
    -- In the game's look and through loading screens this stops (hidden: events still come);
    -- XP.Refresh starts it again.
    local since = 0
    XP.backstop = events
    events:SetScript("OnUpdate", function(self, el)
        if ns.loading or not modern() then
            if self and self.Hide then self:Hide() end
            return
        end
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
    ns:Subscribe("WORLD_SETTLED", function() if modern() then XP.Refresh() end end)
end
