-- RUIN Core: connection log (/ruin net)
-- Counts what happens to every RUIN message, in and out, by guild/org/officer
-- channel: what arrived and from whom, and why anything was dropped (a hidden
-- "secret" value from the game, an unknown channel, a data key we don't have,
-- a sender who isn't on a roster, an old version...). Kept with your saved
-- data (the last few days, a few hundred lines at most), so a problem can be
-- looked at after the session. Nothing here is sent anywhere.
local _, ns = ...

local NL = {}
ns.NetLog = NL

local KEEP_DAYS = 3
local MAX_EVENTS = 200

local function day() return date("%Y-%m-%d") end
local function store()
    if not ns.db then return nil end
    local s = ns.db.netLog
    if type(s) ~= "table" or s.v ~= 1 then s = { v = 1, days = {}, events = {}, senders = {} }; ns.db.netLog = s end
    return s
end

-- out = "in"/"out", scope (GUILD/ORG/OFFICERS/PEER/PARTY/?), result ("ok" or why it stopped)
function NL.Note(dir, scope, result, sender, kind, extra)
    local s = store()
    if not s then return end
    local d = day()
    local t = s.days[d]
    if not t then
        t = {}; s.days[d] = t
        local cut = date("%Y-%m-%d", time() - KEEP_DAYS * 86400)
        for k in pairs(s.days) do if k < cut then s.days[k] = nil end end
    end
    local key = dir .. " " .. tostring(scope or "?") .. " " .. tostring(result)
    t[key] = (t[key] or 0) + 1
    if dir == "in" and sender and type(sender) == "string" then
        local n = ns.NormalizeName(sender)
        local e = s.senders[n]
        if not e then
            local c = 0
            for _ in pairs(s.senders) do c = c + 1 end
            if c >= 300 then s.senders = {}; end
            e = { n = sender, c = 0 }; s.senders[n] = e
        end
        e.c, e.t, e.s, e.r = e.c + 1, time(), scope, result
    end
    -- the unusual ones, with details
    if result ~= "ok" then
        local ev = s.events
        ev[#ev + 1] = ("%s %s %s %s %s %s%s"):format(date("%m-%d %H:%M:%S"), dir, tostring(scope or "?"), tostring(result),
            tostring(kind or "-"), type(sender) == "string" and sender or "?", extra and (" " .. tostring(extra)) or "")
        while #ev > MAX_EVENTS do table.remove(ev, 1) end
    end
end

-- What each RUIN user last said about themselves: which org key (rev) and data
-- key they hold. Somebody who can't connect usually holds an older one.
function NL.Peer(name, guild, v, kr, dr)
    local s = store()
    if not s or type(name) ~= "string" then return end
    s.peers = type(s.peers) == "table" and s.peers or {}
    local n = ns.NormalizeName(name)
    local e = s.peers[n]
    if not e then
        local c = 0
        for _ in pairs(s.peers) do c = c + 1 end
        if c >= 300 then s.peers = {} end
        e = {}; s.peers[n] = e
    end
    e.n, e.g, e.v, e.kr, e.dr, e.t = name, guild, type(v) == "string" and v:sub(1, 12) or nil, tonumber(kr), tonumber(dr) or e.dr, time()
end

function NL.Report()
    local s = store()
    if not s then return end
    local P = function(t) ns:Print(t) end
    local k = ns.Org and ns.Org:Get()
    local hex, r
    if ns.Org and ns.Org.DataKeyHex then hex, r = ns.Org:DataKeyHex() end
    P(("Connection: org %s, key rev %s, data key %s (org says %s), channels: org %s, officers %s."):format(
        k and k.org or "none", k and k.rev or "-", r and tostring(r) or "none", k and tostring(k.dkr) or "-",
        ns.Comms:IsJoined("ORG") and "joined" or "NOT joined", ns.Comms:IsJoined("OFFICERS") and "joined" or "not joined"))
    local d = s.days[day()] or {}
    local keys = {}
    for key in pairs(d) do keys[#keys + 1] = key end
    table.sort(keys)
    P("Today: " .. (#keys == 0 and "nothing yet" or ""))
    for _, key in ipairs(keys) do P(("   %s: %d"):format(key, d[key])) end
    local list = {}
    for _, e in pairs(s.senders) do if e.t and time() - e.t < 86400 then list[#list + 1] = e end end
    table.sort(list, function(a, b) return a.t > b.t end)
    P(("Heard from %d player(s) in the last day:"):format(#list))
    for i = 1, math.min(12, #list) do
        local e = list[i]
        P(("   %s (%s, last %s ago, %s)"):format(e.n, e.s or "?", SecondsToTime and SecondsToTime(time() - e.t) or (time() - e.t) .. "s", e.r))
    end
    local behind = {}
    for _, e in pairs(type(s.peers) == "table" and s.peers or {}) do
        if k and e.t and time() - e.t < 86400 and (e.kr or 0) < k.rev then behind[#behind + 1] = e end
    end
    table.sort(behind, function(a, b) return a.t > b.t end)
    if #behind > 0 then P(("%d of them last had an older org key:"):format(#behind)) end
    for i = 1, math.min(8, #behind) do
        local e = behind[i]
        P(("   %s (%s, RUIN %s): org key %s"):format(e.n, e.g or "?", e.v or "?", e.kr and ("rev " .. e.kr) or "none"))
    end
end

---------------------------------------------------------------------------
-- /ruin lag: RUIN's slowest moments
-- Every game event, RUIN callback and RUIN message handler is timed; the
-- ones over 5 ms are counted by name (which module, which event), with the
-- longest and when, since login and kept for a day. The game's profiler
-- (/ruin perf) counts all of them as RUIN Core, since they run from Core.
---------------------------------------------------------------------------
local slow = {}             -- label -> { n, over50, max, at, total }
local function lagStore()
    if not ns.db then return slow end
    local s = ns.db.lagLog
    if type(s) ~= "table" or (s.day ~= date("%Y-%m-%d")) then s = { day = date("%Y-%m-%d"), list = {} }; ns.db.lagLog = s end
    return s.list
end

function ns.NoteSlow(label, ms)
    local list = lagStore()
    local e = list[label]
    if not e then
        local n = 0
        for _ in pairs(list) do n = n + 1 end
        if n >= 200 then return end
        e = { n = 0, over50 = 0, max = 0, total = 0 }; list[label] = e
    end
    e.n, e.total = e.n + 1, e.total + ms
    if ms >= 50 then e.over50 = e.over50 + 1 end
    if ms > e.max then e.max, e.at = ms, date("%H:%M:%S") end
end

function ns.LagReport(rest)
    if tostring(rest or ""):lower() == "reset" then
        if ns.db then ns.db.lagLog = nil end
        ns:Print("RUIN's slow list is cleared. Do what lags, then /ruin lag.")
        return
    end
    local rows = {}
    for label, e in pairs(lagStore()) do rows[#rows + 1] = { label = label, e = e } end
    table.sort(rows, function(a, b) return a.e.max > b.e.max end)
    if #rows == 0 then
        ns:Print("Nothing of RUIN's has taken over 5 ms today. (/ruin lag reset clears the list.)")
        return
    end
    ns:Print("RUIN's slowest today (longest ms, when, times over 50 ms, times over 5 ms):")
    for i = 1, math.min(10, #rows) do
        local r = rows[i]
        ns:Print(("   %s  %.0f ms at %s  ·  %d  ·  %d"):format(r.label, r.e.max, r.e.at or "?", r.e.over50, r.e.n))
    end
    ns:Print("/ruin lag reset clears it: then do what lags and look again.")
end
