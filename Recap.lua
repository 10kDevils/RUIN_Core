-- RUIN Core: the weekly recap
-- On your first login of the week (from Monday), a short letter about the
-- org's last week: levels gained and new level 60s, who joined, gold put in
-- the bank (RUIN Exchange's treasury), the top Slayers and the Most Wanted
-- (RUIN Warfront, or Muster before it), and the bosses RUIN brought down (RUIN Codex). Each part
-- shows when its addon is installed. /ruin recap shows the week so far.
local ADDON, ns = ...
local Wd = ns.Widgets
local C = Wd.COLORS

local Recap = {}
ns.Recap = Recap

local DAY = 86400

local function now() return GetServerTime and GetServerTime() or time() end
local function short(n) return ns.ShortName(n or "?") end
local function key(n) return short(n):lower() end
local function store()
    ns.db.recap = type(ns.db.recap) == "table" and ns.db.recap or {}
    return ns.db.recap
end

-- midnight starting this week's Monday (local time)
function Recap.WeekStart(t)
    t = t or now()
    local d = date("*t", t)
    local back = (d.wday + 5) % 7                -- Monday 0, Tuesday 1 ... Sunday 6
    return time({ year = d.year, month = d.month, day = d.day - back, hour = 0, min = 0, sec = 0 })
end

-- everyone in the org: key -> { name, level, class, guild }
local function members()
    local out, n = {}, 0
    for _, m in ipairs(ns.OrgRoster and ns.OrgRoster:Members() or {}) do
        if m.name then
            out[key(m.name)] = { name = short(m.name), level = tonumber(m.level) or 0, class = m.class, guild = m.guild }
            n = n + 1
        end
    end
    return out, n
end

-- a picture of the org now, to compare against next week
function Recap.Snapshot(at)
    local list, n = members()
    if n == 0 then return false end
    local levels = {}
    for k, m in pairs(list) do levels[k] = m.level end
    local s = store()
    s.at, s.levels = at or Recap.WeekStart(), levels
    return true
end

local function module(name)
    local api = rawget(_G, "RUIN_API")
    return api and api.GetModule and api:GetModule(name)
end

-- the recap since the snapshot: a table of what happened
function Recap.Build()
    local s = store()
    local since = s.at or (now() - 7 * DAY)
    local before = s.levels or {}
    local cur = members()
    local r = { since = since, gained = 0, sixties = {}, joined = {}, levelers = {} }
    for k, m in pairs(cur) do
        local b = before[k]
        if b == nil then
            if next(before) then r.joined[#r.joined + 1] = m end
        elseif m.level > b then
            r.gained = r.gained + (m.level - b)
            r.levelers[#r.levelers + 1] = { m = m, n = m.level - b }
            if m.level >= 60 and b < 60 then r.sixties[#r.sixties + 1] = m end
        end
    end
    table.sort(r.levelers, function(a, b) return a.n > b.n end)
    table.sort(r.joined, function(a, b) return a.name < b.name end)
    table.sort(r.sixties, function(a, b) return a.name < b.name end)
    -- Exchange: gold into the bank this week
    local ex = module("Exchange")
    if ex and ex.Treasury and ex.Treasury.Totals then
        local ok, t = pcall(ex.Treasury.Totals)
        if ok and t then r.bankIn, r.bankOut, r.givers = t.weekIn, t.weekOut, t.givers end
    end
    -- Warfront (before it, Muster): the top Slayers and the Most Wanted
    local wf, mu = module("Warfront"), module("Muster")
    local wl = (wf and wf.WantedList) or (mu and mu.WantedList)
    if wl then
        local ok, sl = pcall(wl.Slayers)
        if ok then r.slayers = sl end
        local ok2, mw = pcall(wl.MostWanted, false)
        if ok2 then r.wanted = mw end
    end
    -- Codex: bosses down
    local cx = module("Codex")
    if cx and cx.WeekKills then
        local ok, total, by = pcall(cx.WeekKills, since)
        if ok then r.kills, r.killsBy = total, by end
    end
    return r
end

local function names(list, max, f)
    local out = {}
    for i, x in ipairs(list) do
        if i > max then out[#out + 1] = "and " .. (#list - max) .. " more"; break end
        out[#out + 1] = f(x)
    end
    return table.concat(out, ", ")
end

-- the letter's lines
function Recap.Lines(r)
    r = r or Recap.Build()
    local L = {}
    local function add(head, text) L[#L + 1] = C.gold .. head .. "|r  " .. text end
    add("Levels", r.gained > 0 and (r.gained .. " levels gained" .. (r.levelers[1] and (", most by " .. Wd.ClassName(r.levelers[1].m.name, r.levelers[1].m.class)
        .. " (" .. r.levelers[1].n .. ")") or "")) or (C.dim .. "no levels gained|r"))
    if #r.sixties > 0 then
        add("New level 60s", names(r.sixties, 8, function(m) return Wd.ClassName(m.name, m.class) end))
    end
    add("Joined", #r.joined > 0 and (#r.joined .. ": " .. names(r.joined, 8, function(m) return Wd.ClassName(m.name, m.class) end)) or (C.dim .. "nobody new|r"))
    if r.bankIn then
        local top = r.givers and r.givers[1]
        add("Bank", Wd.Money(r.bankIn) .. " in" .. ((r.bankOut or 0) > 0 and (", " .. Wd.Money(r.bankOut) .. " out") or "")
            .. (top and (top.week or 0) > 0 and (C.dim .. "  ·  most from " .. short(top.name) .. "|r") or ""))
    end
    if r.slayers then
        local wk = {}
        for _, s in ipairs(r.slayers) do if (s.week or 0) > 0 then wk[#wk + 1] = s end end
        add("Top Slayers", #wk > 0 and names(wk, 3, function(s) return Wd.ClassName(s.name) .. C.dim .. " (" .. s.week .. ")|r" end) or (C.dim .. "no kills|r"))
    end
    if r.wanted then
        add("Most Wanted", #r.wanted > 0 and names(r.wanted, 3, function(w) return C.bad .. short(w.name) .. "|r" .. C.dim .. " (" .. w.week .. ")|r" end) or (C.dim .. "nobody|r"))
    end
    if r.kills then
        local places = {}
        for inst, n in pairs(r.killsBy or {}) do places[#places + 1] = { inst = inst, n = n } end
        table.sort(places, function(a, b) return a.n > b.n end)
        add("Bosses down", r.kills > 0 and (r.kills .. " across " .. #places .. (#places == 1 and " dungeon or raid" or " dungeons and raids")
            .. (places[1] and (C.dim .. "  ·  most in " .. places[1].inst .. "|r") or "")) or (C.dim .. "none heard|r"))
    end
    return L
end

function Recap.Show(title)
    local lines = Recap.Lines()
    if ns.Updates and ns.Updates.ShowText then
        ns.Updates:ShowText(title or "RUIN this week", lines, "Since " .. date("%a %b %d", store().at or (now() - 7 * DAY))
            .. ". Every Monday on your first login; /ruin recap shows the week so far.")
    else
        for _, l in ipairs(lines) do ns:Print(l) end
    end
end

-- First login of the week: last week's letter, then a new picture for the week ahead.
function Recap.Check()
    if not ns.db then return false end
    local s = store()
    local week = Recap.WeekStart()
    if not s.at then return Recap.Snapshot(week) and false end
    if s.at >= week or s.shown == week then return false end
    if ns.db.settings and ns.db.settings.recap == false then
        Recap.Snapshot(week); return false
    end
    s.shown = week
    Recap.Show("RUIN last week")
    Recap.Snapshot(week)
    return true
end

ns:Subscribe("LOGIN", function()
    local tries = 0
    local function go()
        tries = tries + 1
        local _, n = members()
        if n == 0 and tries < 6 then return C_Timer.After(20, go) end
        if InCombatLockdown and InCombatLockdown() then return C_Timer.After(15, go) end
        pcall(Recap.Check)
    end
    C_Timer.After(40, go)
end)
