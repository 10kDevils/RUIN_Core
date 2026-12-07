-- RUIN Core: welcoming new members
-- The tour: the first time you open the RUIN window, a short guided tour
-- walks through its pages, one at a time (Next, or Skip). /ruin tour, or
-- Guild > Welcome, takes it again.
-- Newcomers: when someone joins a guild of the org, its officers get them on
-- a checklist (Guild > Welcome): RUIN installed, rank set, introduced. RUIN
-- and rank tick by themselves; any officer ticks Introduced, for all officers.
local ADDON, ns = ...
local Wd = ns.Widgets
local C = Wd.COLORS

local Welcome = {}
ns.Welcome = Welcome

local KEEP = 30 * 86400
local function now() return GetServerTime and GetServerTime() or time() end
local function short(n) return ns.ShortName(n or "?") end
local function key(n) return short(n):lower() end
local function store()
    ns.db.newcomers = type(ns.db.newcomers) == "table" and ns.db.newcomers or {}
    return ns.db.newcomers
end
local function officer() return ns.Watch and ns.Watch:IsModerator() end

---------------------------------------------------------------------------
-- The tour
---------------------------------------------------------------------------
Welcome.ABOUT = {
    Guild = "Everyone in the org, across its guilds: who's online, the Census, the roster, People, guild chat, and the guild bank.",
    Finder = "Find groups with RUIN: the Board of who's looking, Flags on players to avoid, Where everyone is, and world boss Timers.",
    Muster = "Events and sign-ups, raid groups and readiness, loot and wishlists, and the Most Wanted list of who's been killing us.",
    Pathfinder = "Levelling routes, step by step, with the quests on your map. Pick one, or the Fastest Route for your levels.",
    Planner = "Ruinous Forever Planner's next steps for your character, in RUIN's window.",
    Codex = "Your Best in Slot gear (now and at 60), the dungeon and raid journal with boss loot, and class macros.",
    Exchange = "Auction house prices from the whole org, who can craft what, what's worth crafting, and the treasury.",
    Settings = "Your options: how RUIN looks (RUIN or Blizzard style), what it shows and shares, and the tab order.",
}

local tour = { i = 0 }
function Welcome.Steps()
    local out = {}
    for _, label in ipairs(ns.UI:TabLabels()) do
        local base = label:gsub("%s*%(.*%)$", "")
        out[#out + 1] = { tab = base, text = Welcome.ABOUT[base] or ("The " .. base .. " page.") }
    end
    return out
end

local function tourFrame()
    if tour.f then return tour.f end
    local f = CreateFrame("Frame", "RUIN_TourFrame", UIParent)
    f:SetSize(460, 136)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    -- the same solid panel as the What's New letter: text stays readable over anything
    Wd.Skin(f, "panel", 0.97, "glow")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.step = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.step:SetPoint("TOPRIGHT", -14, -14)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 14, -38)
    f.text:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetJustifyV("TOP")
    f.next = Wd.Button(f, "Next", 90, function() Welcome.Next() end)
    f.next:SetPoint("BOTTOMRIGHT", -12, 10)
    f.skip = Wd.Button(f, "Skip the tour", 110, function() Welcome.EndTour() end)
    f.skip:SetPoint("RIGHT", f.next, "LEFT", -6, 0)
    f:Hide()
    tour.f = f
    return f
end

local function showStep()
    local s = tour.steps[tour.i]
    if not s then return Welcome.EndTour() end
    ns.UI:OpenTab(s.tab)
    local f = tourFrame()
    local main = ns.UI.MainFrame and ns.UI:MainFrame()
    f:ClearAllPoints()
    -- over the bottom of the RUIN window, so it stays on screen however big the window is
    if main and main.IsShown and main:IsShown() then f:SetPoint("BOTTOM", main, "BOTTOM", 0, 18) else f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 160) end
    f.title:SetText(C.gold .. s.tab .. "|r")
    f.step:SetText(C.dim .. tour.i .. " of " .. #tour.steps .. "|r")
    f.text:SetText(C.white .. s.text .. "|r")
    f.next:SetText(tour.i == #tour.steps and "Done" or "Next")
    f:Show()
end

function Welcome.StartTour()
    if not ns.db then return end
    tour.steps, tour.i = Welcome.Steps(), 1
    ns.db.toured = true
    if #tour.steps == 0 then return end
    showStep()
end
function Welcome.Next()
    tour.i = tour.i + 1
    if tour.i > #(tour.steps or {}) then return Welcome.EndTour() end
    showStep()
end
function Welcome.EndTour()
    if tour.f then tour.f:Hide() end
    tour.i = 0
    if ns.db and not ns.db.tourEndSaid then
        ns.db.tourEndSaid = true
        ns:Print("That's the tour. /ruin tour, or Guild > Welcome, shows it again.")
    end
end
function Welcome.TourStep() return tour.i, tour.steps and #tour.steps or 0 end

-- the first time the window opens, once per account
local hooked = false
local function hookWindow()
    local main = ns.UI.MainFrame and ns.UI:MainFrame()
    if hooked or not main then return end
    hooked = true
    main:HookScript("OnShow", function()
        if ns.db and not ns.db.toured and ns.Org and ns.Org.Get and ns.Org:Get() then
            C_Timer.After(0.3, Welcome.StartTour)
        end
    end)
end
Welcome.HookWindow = hookWindow

---------------------------------------------------------------------------
-- Newcomers
---------------------------------------------------------------------------
local joinPattern
local function joinedName(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    if not joinPattern then
        local g = rawget(_G, "ERR_GUILD_JOIN_S") or "%s has joined the guild."
        local esc = g:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1")
        joinPattern = "^" .. esc:gsub("%%s", "(.+)") .. "$"
    end
    return text:match(joinPattern)
end
Welcome.JoinedName = joinedName

function Welcome.Add(name, guild, t)
    if type(name) ~= "string" or name == "" then return end
    local k = key(name)
    local e = store()[k]
    if not e then
        store()[k] = { n = short(name), g = type(guild) == "string" and guild:sub(1, 48) or nil, t = tonumber(t) or now(), intro = false }
    end
    for kk, x in pairs(store()) do if now() - (x.t or 0) > KEEP then store()[kk] = nil end end
    Welcome.Refresh()
end

function Welcome.SetIntroduced(name, on, quiet)
    local e = store()[key(name)]
    if not e then return false end
    e.intro = on and true or false
    if not quiet and officer() then ns.Comms:Send("NEWINTRO", { n = e.n, on = e.intro }, "OFFICERS", nil, ns.Comms.PRIORITY.NORMAL) end
    Welcome.Refresh()
    return true
end

-- RUIN installed, rank set (above your guild's lowest rank; other guilds: unknown)
function Welcome.Checks(e)
    local hasRUIN = (ns.Presence and ns.Presence.IsOrgPeer and ns.Presence:IsOrgPeer(e.n))
        or (ns.Updates and ns.Updates.VersionOf and ns.Updates:VersionOf(e.n) ~= nil) or false
    local rank
    local r = ns.roster and ns.roster[ns.NormalizeName(e.n)]
    if r and GuildControlGetNumRanks then
        local lowest = (GuildControlGetNumRanks() or 1) - 1
        rank = (tonumber(r.rank) or lowest) < lowest
    end
    return hasRUIN and true or false, rank, e.intro
end

function Welcome.List()
    local out = {}
    for _, e in pairs(store()) do out[#out + 1] = e end
    table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
    return out
end

local function onSystem(_, _, text)
    local name = joinedName(text)
    if not name then return end
    Welcome.Add(name, ns.guildName)
    if officer() then ns.Comms:Send("NEWBIE", { n = name, g = ns.guildName, t = now() }, "OFFICERS", nil, ns.Comms.PRIORITY.NORMAL) end
end

ns.Comms:Register("NEWBIE", function(d, sender, scope)
    if scope ~= "OFFICERS" or not officer() or type(d) ~= "table" then return end
    if not (ns.Watch.SenderIsModerator and ns.Watch.SenderIsModerator(sender)) then return end
    Welcome.Add(d.n, d.g, d.t)
end)
ns.Comms:Register("NEWINTRO", function(d, sender, scope)
    if scope ~= "OFFICERS" or not officer() or type(d) ~= "table" then return end
    if not (ns.Watch.SenderIsModerator and ns.Watch.SenderIsModerator(sender)) then return end
    if type(d.n) == "string" and not store()[key(d.n)] then Welcome.Add(d.n) end
    Welcome.SetIntroduced(d.n, d.on, true)
end)

---------------------------------------------------------------------------
-- Guild > Welcome
---------------------------------------------------------------------------
local ui = {}
local function tick(v)
    if v == nil then return C.dim .. "?|r" end
    return v and (C.good .. "yes|r") or (C.warn .. "no|r")
end

function Welcome.Build(page)
    ui.page = page
    local h = Wd.Header(page, "Welcome to RUIN")
    h:SetPoint("TOPLEFT", 0, -2)
    ui.tour = Wd.Button(page, "Take the tour", 120, function() Welcome.StartTour() end)
    ui.tour:SetPoint("TOPRIGHT", page, "TOPRIGHT", -4, 2)
    ui.about = Wd.Label(page, C.dim .. "A short walk through RUIN's pages, one at a time.|r", "GameFontHighlightSmall")
    ui.about:SetPoint("TOPLEFT", 0, -26)
    ui.head = Wd.Header(page, "Newcomers this month")
    ui.head:SetPoint("TOPLEFT", 0, -54)
    ui.note = Wd.Label(page, "", "GameFontHighlightSmall")
    ui.note:SetPoint("TOPLEFT", 0, -78)
    ui.note:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    ui.note:SetJustifyH("LEFT")
    ui.list = Wd.List(page, 24, function(row)
        row.name = Wd.Label(row, ""); row.name:SetPoint("LEFT", 6, 0); row.name:SetWidth(200); row.name:SetWordWrap(false)
        row.when = Wd.Label(row, "", "GameFontHighlightSmall"); row.when:SetPoint("LEFT", 210, 0); row.when:SetWidth(90)
        row.checks = Wd.Label(row, "", "GameFontHighlightSmall"); row.checks:SetPoint("LEFT", 305, 0); row.checks:SetWidth(330)
        row.btn = Wd.Button(row, "Introduced", 100)
        row.btn:SetPoint("RIGHT", -2, 0)
    end, function(row, e)
        row.name:SetText(C.white .. e.n .. "|r" .. (e.g and (C.dim .. "  <" .. e.g .. ">|r") or ""))
        row.when:SetText(C.dim .. Wd.Ago(math.max(60, now() - (e.t or now()))) .. "|r")
        local hasRUIN, rank, intro = Welcome.Checks(e)
        row.checks:SetText("RUIN " .. tick(hasRUIN) .. "   ·   Rank set " .. tick(rank) .. "   ·   Introduced " .. tick(intro))
        row.btn:SetText(intro and "Not yet" or "Introduced")
        row.btn:SetScript("OnClick", function() Welcome.SetIntroduced(e.n, not e.intro) end)
        row.btn:SetShown(officer() and true or false)
    end)
    ui.list.frame:SetPoint("TOPLEFT", 0, -100)
    ui.list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -24, 0)
    page:HookScript("OnShow", Welcome.Refresh)
end

function Welcome.Refresh()
    if not (ui.page and ui.page:IsVisible()) then return end
    local off = officer()
    ui.head:SetShown(off and true or false)
    ui.note:SetShown(off and true or false)
    ui.list.frame:SetShown(off and true or false)
    if not off then return end
    ui.note:SetText(C.dim .. "Who joined a guild of the org lately. RUIN and rank tick by themselves; Introduced is shared with the other officers.|r")
    ui.list:SetEmptyText("Nobody has joined in the last month.")
    ui.list:SetItems(Welcome.List())
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_SYSTEM")
ev:SetScript("OnEvent", function(...) pcall(onSystem, ...) end)
Welcome.frame = ev

ns:Subscribe("LOGIN", function()
    hookWindow()
    if ns.UI and not hooked and hooksecurefunc then
        pcall(hooksecurefunc, ns.UI, "CreateMain", function() hookWindow() end)
    end
end)
