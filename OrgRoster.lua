-- RUIN Core: every connected guild's roster
-- The game only shows you your own guild's roster. So one RUIN member online
-- in each guild (the lowest GUID among them, the same answer for everyone)
-- sends their guild's roster to the org channel: name, level, class, zone,
-- rank, public note, online state and last online. Officer notes never leave
-- the guild. A guild's roster is sent when it changes, at most every few
-- minutes, and when someone asks for it; everyone keeps the last copy of each
-- guild's roster (account-wide), so the Roster tab shows every guild even
-- when nobody from that guild is online.
--
-- The game allows about one message a second, so a guild of 1000 takes some
-- ten minutes to send. Its pages go out one at a time, each kept as it
-- arrives (nobody has to catch them all in one go), and after that only the
-- members who changed are sent; the whole roster goes again when asked for.
local ADDON, ns = ...

local OR = {}
ns.OrgRoster = OR

local PAGE = 30                 -- members per message
local MAX_MEMBERS = 1000
local MIN_GAP = 300             -- seconds between two sends of your guild's roster
local REFRESH = 900             -- resend even when nothing changed
local ANSWER_GAP = 60           -- answer requests at most this often
local ASK_GAP = 60
local BIG = 4                   -- pages: a bigger roster is sent whole only when asked for, then as changes
local FULL_PER_PAGE = 30        -- seconds per page between two whole sends of a big roster
local STALLED = 120             -- a roster that was arriving and stopped this long ago has stalled
local AUTO_ASK = 300            -- unprompted requests for one guild (by anyone) are at least this far apart

local lastSent, lastSig, lastAnswer, lastAsk = -9999, nil, -999, -999
local lastFull = -9999          -- when my guild's whole roster last started going out
local sendPending, sendForced = false, false
local run                       -- what's being sent: { msgs = {}, i, full }
local wantFull = false          -- someone asked for the whole roster while one was going out
local base, baseReady = {}, false  -- normalized name -> the line the org has for them (see brief)
local inbound = {}              -- guild -> { s, n, pages = {}, got, ranks, cover = {} }
local askedFor = {}             -- guild -> when someone last asked for its roster
local TAB = "\t"

---------------------------------------------------------------------------
-- The stored rosters of the other guilds
---------------------------------------------------------------------------
local function store()
    local k = ns.Org:Get()
    if not (k and ns.db) then return nil end
    local s = ns.db.orgRosters
    if type(s) ~= "table" or s.org ~= k.org or type(s.guilds) ~= "table" then
        s = { org = k.org, guilds = {} }
        ns.db.orgRosters = s
    end
    for name in pairs(s.guilds) do                       -- guilds that left the org
        if not k.guilds[name] then s.guilds[name] = nil end
    end
    return s.guilds
end

local function clean(v, n)
    return (tostring(v or ""):gsub("[\t\r\n|]", " ")):sub(1, n)
end

-- One member as a short line: name, level, class, zone, rank, note, state, hours offline.
-- state: 0 offline, 1 online, 2 away, 3 busy
-- A character's ID, as the game writes it ("Player-6926-000512FC"), or "".
local function guidOf(g)
    return (type(g) == "string" and g:match("^Player%-%d+%-%x+$") and #g <= 32) and g or ""
end

-- One member per line: name, level, class, zone, rank, public note, state,
-- hours offline, character ID. The ID (added later) lets everything that
-- uses rosters match members exactly, org-wide; older RUIN versions read the
-- first eight fields and ignore it, and lines from them simply have none.
local function encode(e)
    local state = e.online and (1 + (tonumber(e.status) or 0)) or 0
    local hours = (not e.online and e.lastOnline) and math.floor(e.lastOnline / 3600) or ""
    return table.concat({ clean(e.name, 48), tonumber(e.level) or 0, clean(e.class, 12), clean(e.zone, 40),
        tonumber(e.rank) or 9, clean(e.note, 31), state, hours, guidOf(e.guid) }, TAB)
end

local function decode(line)
    if type(line) ~= "string" then return nil end
    local f = {}
    for part in (line .. TAB):gmatch("(.-)" .. TAB) do f[#f + 1] = part end
    if not f[1] or f[1] == "" then return nil end
    local state = tonumber(f[7]) or 0
    local guid = guidOf(f[9])
    return { name = f[1], level = tonumber(f[2]), class = f[3] ~= "" and f[3] or nil, zone = f[4],
             rank = tonumber(f[5]) or 9, note = f[6], online = state > 0, status = state > 1 and (state - 1) or 0,
             hours = tonumber(f[8]), guid = guid ~= "" and guid or nil }
end
OR.Encode, OR.Decode = encode, decode

---------------------------------------------------------------------------
-- Sending your guild's roster
---------------------------------------------------------------------------
local function myLines()
    local lines = {}
    for _, e in pairs(ns.roster or {}) do lines[#lines + 1] = encode(e) end
    table.sort(lines)
    while #lines > MAX_MEMBERS do table.remove(lines) end
    return lines
end

-- Your own guild's roster isn't kept with the others (the game always has
-- it), but the RUIN Scribe reads saved data to post the org's rosters to its
-- Discord. So it's saved when the game saves: at logout and on a reload. The
-- same lines the org already receives (never officer notes).
local saver = CreateFrame("Frame")
saver:RegisterEvent("PLAYER_LOGOUT")
saver:SetScript("OnEvent", function()
    if not ns.db then return end
    local k = ns.Org and ns.Org:Get()
    if not (k and ns.guildName and ns.roster and next(ns.roster) and ns.Org:MyGuildInOrg()) then
        ns.db.ownRoster = nil
        return
    end
    ns.db.ownRoster = { org = k.org, guild = ns.guildName, t = GetServerTime and GetServerTime() or time(), lines = myLines() }
end)

-- The guild's rank names by rank (index 1 = rank 0), from the roster itself
-- and, for ranks nobody holds, the game's rank list.
local function rankNames()
    local out = {}
    for _, e in pairs(ns.roster or {}) do
        local r = tonumber(e.rank)
        if r and r >= 0 and r <= 9 and type(e.rankName) == "string" and e.rankName ~= "" then out[r + 1] = e.rankName:sub(1, 20) end
    end
    if GuildControlGetNumRanks and GuildControlGetRankName then
        for i = 1, math.min(10, GuildControlGetNumRanks() or 0) do
            if not out[i] then
                local ok, n = pcall(GuildControlGetRankName, i)
                if ok and type(n) == "string" and n ~= "" then out[i] = n:sub(1, 20) end
            end
        end
    end
    for i = 1, 10 do if not out[i] then out[i] = "" end end
    return out
end

-- Am I the one who sends this guild's roster?
local function amSender()
    return ns.Comms:IsJoined("ORG") and ns.Org:MyGuildInOrg() and ns.Presence:IsRosterSender()
end

-- A line without the hours offline (they pass by themselves: no reason to send it again), and its key.
local function brief(line)
    local a, b = line:match("^([^\t]*\t[^\t]*\t[^\t]*\t[^\t]*\t[^\t]*\t[^\t]*\t[^\t]*\t)[^\t]*(.*)$")
    return ns.NormalizeName(line:match("^[^\t]*")), a and (a .. b) or line
end

local function finished()
    ns:Fire("ORG_ROSTER_SENT")
    if wantFull then
        wantFull = false
        OR:Schedule(5, true)
    end
end

-- One message at a time: the next is queued once the one before is out, so
-- nothing waits so long that it's dropped, and other traffic gets its turn.
local function pump()
    local r = run
    if not r then return end
    if not amSender() then run = nil; return end      -- someone else took over
    if ns.Comms:Waiting("OROSTER") == 0 then
        r.i = r.i + 1
        local d = r.msgs[r.i]
        if ns.Comms:Send("OROSTER", d, "ORG", nil, ns.Comms.PRIORITY.BULK) then
            for _, line in ipairs(d.m or {}) do local k, v = brief(line); base[k] = v end
            for _, name in ipairs(d.x or {}) do base[ns.NormalizeName(name)] = nil end
        end
        if r.i >= #r.msgs then
            run = nil
            if r.full then baseReady = true end
            finished()
            return
        end
    end
    C_Timer.After(1, pump)
end

local function start(msgs, full)
    run = { msgs = msgs, i = 0, full = full }
    pump()
end

local function page(lines, p)
    local m = {}
    for i = (p - 1) * PAGE + 1, math.min(#lines, p * PAGE) do m[#m + 1] = lines[i] end
    return m
end

-- What changed since the org last heard from this guild (an empty one says "still the same").
local function changes(lines)
    local stamp = GetServerTime and GetServerTime() or time()
    local changed, gone, here, msgs = {}, {}, {}, {}
    for _, line in ipairs(lines) do
        local k, v = brief(line)
        here[k] = true
        if base[k] ~= v then changed[#changed + 1] = line end
    end
    for k in pairs(base) do if not here[k] then gone[#gone + 1] = k end end
    table.sort(gone)
    for p = 1, math.max(1, math.ceil(#changed / PAGE), math.ceil(#gone / PAGE)) do
        msgs[p] = { gu = ns.guildName, u = 1, t = stamp, r = p == 1 and rankNames() or nil, m = page(changed, p), x = page(gone, p) }
    end
    return msgs, #changed + #gone
end

function OR:Send(force)
    if not amSender() or not ns.roster or not next(ns.roster) then return false end
    if run then
        if force and not (run.full and run.i <= 1) then wantFull = true end
        return false
    end
    local now = GetTime()
    local count = 0
    for _ in pairs(ns.roster) do count = count + 1 end
    local pages = math.max(1, math.ceil(math.min(count, MAX_MEMBERS) / PAGE))
    local big = pages > BIG
    if big and force then
        local wait = lastFull + math.max(MIN_GAP, pages * FULL_PER_PAGE) - now
        if wait > 0 then OR:Schedule(wait + 1, true); return false end
    -- too soon to send again: say so before building and hashing the whole roster
    elseif now - lastSent < (force and ANSWER_GAP or MIN_GAP) then
        OR:Schedule(lastSent + (force and ANSWER_GAP or MIN_GAP) - now + 1, force)
        return false
    end
    -- a big roster nobody asked for yet: whoever needs it asks when they hear from this guild
    if big and not force and not baseReady then return false end
    local lines = myLines()
    if big and not force then
        local msgs, n = changes(lines)
        if n == 0 and now - lastSent < REFRESH * 0.7 then return false end
        lastSent = now
        start(msgs, false)
        return true
    end
    local sig = ns.Hash(table.concat(lines, "\n"))
    if not force and sig == lastSig and now - lastSent < REFRESH then return false end
    lastSent, lastFull, lastSig = now, now, sig
    local id = ns.RandomToken(4)
    local stamp = GetServerTime and GetServerTime() or time()
    local msgs = {}
    for p = 1, pages do
        msgs[p] = { gu = ns.guildName, s = id, p = p, n = pages, t = stamp, r = p == 1 and rankNames() or nil, m = page(lines, p) }
    end
    base, baseReady = {}, false
    start(msgs, true)
    return true
end

function OR:Schedule(delay, force)
    if force then sendForced = true end
    if sendPending then return end
    sendPending = true
    C_Timer.After(math.max(5, delay or 10), function()
        local f = sendForced
        sendPending, sendForced = false, false
        OR:Send(f)
    end)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function serverNow() return GetServerTime and GetServerTime() or time() end

-- Members on their way in: add or update them in the copy we have. Only
-- someone already on the roster can change who its guild master is (offices
-- and the hierarchy trust the guild master).
local function merge(rec, members, gone, sn, vouched)
    local at, index, known, gm = serverNow(), {}, vouched, nil
    for i, e in ipairs(rec.members) do
        local n = ns.NormalizeName(e.name)
        index[n] = i
        if n == sn then known = true end
        if e.rank == 0 then gm = n end
    end
    for _, e in ipairs(members) do
        local n = ns.NormalizeName(e.name)
        local crown = (e.rank == 0) ~= (gm == n)          -- it makes or unmakes a guild master
        if known or not crown then
            e.at = at
            if index[n] then rec.members[index[n]] = e
            elseif #rec.members < MAX_MEMBERS then
                rec.members[#rec.members + 1] = e
                index[n] = #rec.members
            end
        end
    end
    if #gone > 0 then
        local out = {}
        for _, name in ipairs(gone) do
            local n = type(name) == "string" and ns.NormalizeName(name)
            if n and (known or n ~= gm) then out[n] = true end
        end
        for i = #rec.members, 1, -1 do
            if out[ns.NormalizeName(rec.members[i].name)] then table.remove(rec.members, i) end
        end
    end
end

local function decodeAll(list)
    local out = {}
    for _, line in ipairs(type(list) == "table" and list or {}) do
        local e = decode(line)
        if e and #out < MAX_MEMBERS then out[#out + 1] = e end
    end
    return out
end

-- My own guild's roster, sent by a guildmate: what the org has now, if I take over.
local function heardOwn(d, sender)
    if not ns.roster[ns.NormalizeName(sender)] then return end
    for _, line in ipairs(type(d.m) == "table" and d.m or {}) do
        if type(line) == "string" then local k, v = brief(line); base[k] = v end
    end
    for _, name in ipairs(type(d.x) == "table" and d.x or {}) do
        if type(name) == "string" then base[ns.NormalizeName(name)] = nil end
    end
    lastSent = GetTime()
    if d.u then return end
    if d.p == 1 then lastFull = GetTime() end
    if d.p == d.n and GetTime() - lastFull < 3600 then baseReady = true end
end

ns.Comms:Register("OROSTER", function(d, sender, scope)
    if scope ~= "ORG" or type(d.gu) ~= "string" then return end
    if d.gu == ns.guildName then heardOwn(d, sender); return end
    if not ns.Org:GuildInfo(d.gu) then return end
    -- only a member of that guild may send its roster
    if ns.Presence:GuildOfName(sender) ~= d.gu then return end
    if type(d.m) ~= "table" then return end
    local s = store()
    if not s then return end
    local sn = ns.NormalizeName(sender)
    local rec = s[d.gu]
    if not (rec and type(rec.members) == "table") then rec = { members = {}, ranks = {}, partial = true, f = 0 } end
    local function keep(ranks)
        if type(ranks) == "table" then
            rec.ranks = {}
            for i, r in ipairs(ranks) do rec.ranks[i] = clean(r, 20) end
        end
        rec.f = rec.f or rec.t or 0
        rec.t, rec.by = serverNow(), ns.ShortName(sender)
        s[d.gu] = rec
        ns:Fire("ORG_ROSTER_UPDATED", d.gu)
    end
    -- only what changed
    if d.u then
        merge(rec, decodeAll(d.m), type(d.x) == "table" and d.x or {}, sn, false)
        keep(d.r)
        return
    end
    local p, n = tonumber(d.p), tonumber(d.n)
    if not (p and n and p >= 1 and p <= n and n <= 40) then return end
    local box = inbound[d.gu]
    if not box or box.s ~= d.s then
        -- pages missed in the last round count when this one brings them
        box = { s = d.s, n = n, pages = {}, got = 0, cover = box and box.n == n and box.cover or {} }
        inbound[d.gu] = box
    end
    if type(d.r) == "table" then box.ranks = d.r end
    if not box.pages[p] then box.pages[p] = decodeAll(d.m); box.got = box.got + 1 end
    box.cover[p] = true
    if box.got < box.n then
        for _, e in ipairs(box.pages[p]) do if ns.NormalizeName(e.name) == sn then box.self = true end end
        merge(rec, box.pages[p], {}, sn, rec.partial and box.self)
        local all = true
        for i = 1, n do if not box.cover[i] then all = false; break end end
        if all then rec.partial = nil end
        keep(d.r)
        return
    end
    inbound[d.gu] = nil
    local members = {}
    for i = 1, box.n do
        for _, e in ipairs(box.pages[i]) do
            if #members < MAX_MEMBERS then members[#members + 1] = e end
        end
    end
    -- The sender must be on the roster they send, and (as above) on the one
    -- we had to change its guild master.
    local inNew, gmNew = false, nil
    for _, e in ipairs(members) do
        e.at = nil
        if ns.NormalizeName(e.name) == sn then inNew = true end
        if e.rank == 0 then gmNew = ns.NormalizeName(e.name) end
    end
    if not inNew then return end
    local inOld, gmOld = false, nil
    for _, e in ipairs(rec.members) do
        if ns.NormalizeName(e.name) == sn then inOld = true end
        if e.rank == 0 then gmOld = ns.NormalizeName(e.name) end
    end
    if not inOld and gmOld and gmNew ~= gmOld then return end
    rec.members, rec.partial, rec.f = members, nil, serverNow()
    keep(box.ranks)
end)

-- Another of your characters is in that guild: this computer already has its
-- roster, from when you last logged out of them (see saver).
local function seedOwn()
    local o, s = ns.db and ns.db.ownRoster, store()
    if not (s and type(o) == "table" and type(o.lines) == "table" and type(o.guild) == "string") then return end
    local k = ns.Org:Get()
    if o.org ~= k.org or not ns.guildName or o.guild == ns.guildName or not k.guilds[o.guild] then return end
    local rec, t = s[o.guild], tonumber(o.t) or 0
    if rec and not rec.partial and (rec.t or 0) >= t then return end
    s[o.guild] = { t = t, f = t, members = decodeAll(o.lines), ranks = rec and rec.ranks or {}, by = ns.ShortName(ns.playerName) }
    ns:Fire("ORG_ROSTER_UPDATED", o.guild)
end

-- Someone asks for rosters (some are missing or old for them).
ns.Comms:Register("ORREQ", function(d, sender, scope)
    if scope ~= "ORG" then return end
    if type(d.gu) == "table" then
        local wanted = false
        for _, g in ipairs(d.gu) do
            if type(g) == "string" and ns.Org:GuildInfo(g) then askedFor[g] = GetTime() end
            if g == ns.guildName then wanted = true end
        end
        if not wanted then return end
    end
    if not amSender() or GetTime() - lastAnswer < ANSWER_GAP then return end
    lastAnswer = GetTime()
    C_Timer.After(1 + math.random() * 4, function() OR:Send(true) end)
end)

-- The guilds whose roster we don't have, only have part of (and no more is
-- coming), or that's older than REFRESH.
local function missing()
    local k, s = ns.Org:Get(), store()
    local want = {}
    if not (k and s) then return want end
    local now = serverNow()
    for name in pairs(k.guilds) do
        local rec = s[name]
        local age = rec and now - (rec.t or 0)
        if name ~= ns.guildName and (not rec or age > REFRESH or (rec.partial and age > STALLED)) then want[#want + 1] = name end
    end
    return want
end

function OR:AskMissing()
    if not ns.Comms:IsJoined("ORG") or GetTime() - lastAsk < ASK_GAP then return end
    local want = missing()
    if #want == 0 then return end
    lastAsk = GetTime()
    for _, g in ipairs(want) do askedFor[g] = lastAsk end
    ns.Comms:Send("ORREQ", { gu = want }, "ORG", nil, ns.Comms.PRIORITY.BULK)
end

-- Someone of a guild we need the roster of is online: ask, once for everyone
-- who hears it (a random wait first, and not when somebody just asked).
local autoPending = false
local function autoAsk()
    if autoPending or not ns.Comms:IsJoined("ORG") then return end
    local function need()
        for _, g in ipairs(missing()) do
            if GetTime() - (askedFor[g] or -9999) >= AUTO_ASK and ns.Presence:GuildOnline(g) then return true end
        end
        return false
    end
    if not need() then return end
    autoPending = true
    C_Timer.After(5 + math.random() * 40, function()
        autoPending = false
        if need() then OR:AskMissing() end
    end)
end

---------------------------------------------------------------------------
-- Lists for the Roster tab
---------------------------------------------------------------------------
-- Every member of every guild in the org: your own guild live from the game,
-- the others from their last shared roster. RUIN members seen online on the
-- org channel count as online even if their roster is older.
function OR:Members()
    local out = {}
    for _, e in pairs(ns.roster or {}) do
        local c = {}
        for key, v in pairs(e) do c[key] = v end
        c.guild, c.own = ns.guildName, true
        out[#out + 1] = c
    end
    local s, k = store(), ns.Org:Get()
    local now = GetServerTime and GetServerTime() or time()
    for gname, g in pairs(s or {}) do
        if gname ~= ns.guildName and k and k.guilds[gname] then
            local age = math.max(0, now - (g.t or now))
            for _, m in ipairs(g.members or {}) do
                local c = { name = m.name, level = m.level, class = m.class, zone = m.zone, rank = m.rank,
                            rankName = g.ranks and g.ranks[(m.rank or 9) + 1] or nil, note = m.note,
                            online = m.online, status = m.status, guild = gname, shared = true, age = age }
                if m.hours then c.lastOnline = m.hours * 3600 + math.max(0, now - (m.at or g.f or g.t or now)) end
                local live = ns.Presence:OrgPeerByName(m.name)
                if live then
                    c.online, c.status = true, 0
                    if live.l then c.level = live.l end
                    if live.z and live.z ~= "" then c.zone = live.z end
                elseif m.online and age > 1800 then
                    c.online, c.lastOnline = false, age      -- the shared copy is too old to trust "online"
                end
                out[#out + 1] = c
            end
        end
    end
    return out
end

-- { name, members, online, updated (seconds ago or nil for your own guild), by } for each guild in the org
function OR:Guilds()
    local k, s = ns.Org:Get(), store()
    local now = GetServerTime and GetServerTime() or time()
    local list = {}
    if not k then
        if ns.guildName then list[1] = { name = ns.guildName, own = true } end
        return list
    end
    for name in pairs(k.guilds) do
        local g = { name = name, tag = k.guilds[name].tag, own = name == ns.guildName }
        if not g.own and s and s[name] then g.updated = now - (s[name].t or now); g.by = s[name].by; g.partial = s[name].partial end
        list[#list + 1] = g
    end
    if ns.guildName and not k.guilds[ns.guildName] then list[#list + 1] = { name = ns.guildName, own = true } end
    table.sort(list, function(a, b)
        if a.own ~= b.own then return a.own end
        return a.name < b.name
    end)
    return list
end

ns:Subscribe("ROSTER_UPDATED", function() OR:Schedule(10) end)
ns:Subscribe("CHANNELS_CHANGED", function()
    if ns.Comms:IsJoined("ORG") then
        C_Timer.After(20, function() seedOwn(); OR:Send(false); OR:AskMissing() end)
    end
end)
ns:Subscribe("PEERS_CHANGED", autoAsk)
ns:Subscribe("KEY_CHANGED", function() store() end)
