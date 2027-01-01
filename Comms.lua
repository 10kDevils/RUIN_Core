-- RUIN Core: comms layer
-- One addon prefix, five scopes (GUILD, ORG, OFFICERS, PEER, PARTY), chunking,
-- a throttled send queue and hidden password-protected org channels.
local ADDON, ns = ...

local Comms = {}
ns.Comms = Comms

local SEP = "\030"            -- record separator between frame fields
local FRAME_VERSION = "1"
local MAX_MSG = 250           -- stay under the 255-byte addon message cap
local TICK = 0.1
-- The server's addon message limit is shared by every addon on the
-- character, so RUIN keeps well under it: a small burst, under one a
-- second, and it backs off when the server says "too fast" or when other
-- addons are busy sending.
local TOKEN_CAP, TOKEN_RATE = 6, 1.0
local BULK_GAP = 1.2                         -- BULK never uses the burst: a burst of it on the org channel gets throttled
local BACKOFF_PAUSE, BACKOFF_FOR = 6, 90     -- after "too fast": silent 6 s, half speed for 90 s
local OTHERS_WINDOW, OTHERS_MAX = 3, 4       -- other addons sent this many in 3 s: wait
local QUEUE_MAX_AGE = 60
-- Catching someone up (Kill on Sight, flags, the treasury's book) queues up to
-- a few hundred BULK messages, and they leave at about one a second: they may
-- wait longer, or everything past the first minute's worth would never arrive.
local BULK_MAX_AGE = 480
local PARTIAL_MAX_AGE = 90     -- long messages (shared routes) arrive at about one part a second
local PARTIALS_PER_SENDER, PARTIALS_MAX = 8, 400

Comms.PRIORITY = { ALERT = 1, NORMAL = 2, BULK = 3 }
-- The only message kinds accepted over party or instance chat.
Comms.PARTY_KINDS = { PARTYPLAN = true, PARTYPLANQ = true, ["Pathfinder:GQLOG"] = true }   -- quest logs only: harmless from a stranger
-- Encryption (once the org's minimum version encrypts, see OrgSecure.lua):
-- everything on the org and officer channels and in whispers is sealed with
-- the org's data key, except these, which bootstrap a member who doesn't
-- have the data key yet (each is checked on its own: signed, or matched
-- against the signed org key).
Comms.PLAIN = {
    ORG = { KEYREQ = true, PKEY = true, MKEY = true, DISBAND = true, ADMINHI = true, DKREQ = true },
    OFFICERS = { DISBAND = true, ORGKEY = true, ADMINHI = true },
    PEER = { FULLKEY = true, DISBAND = true, DKEY = true, ORGKEY = true, VREQ = true, VANS = true, UPDASK = true,
             OLDVER = true },
}
local SEALED = { ORG = true, OFFICERS = true, PEER = true }
local C = ns.Crypto

local handlers = {}                       -- kind -> { fn, ... }
local queues = { {}, {}, {} }             -- by priority
local tokens = TOKEN_CAP
local wakeFlush                           -- starts the send queue's clock (see Init)
local sessionTag = ns.RandomToken(2)
local counter = 0
local partials = {}                       -- sender..id -> partial message
local channels = { ORG = {}, OFFICERS = {} }   -- scope -> { name, password, joined }
local warnedPassword = {}
local knownNames = {}   -- every channel name used this session (lowercase), for hiding notices
-- isOurChannel's answer for each text it was asked about (true or false); a
-- new known name clears it, and it starts over past 200 texts
local ourText = { list = {}, count = 0 }

---------------------------------------------------------------------------
-- Handlers
---------------------------------------------------------------------------
-- fn(data, sender, scope); data is always a table
function Comms:Register(kind, fn)
    handlers[kind] = handlers[kind] or {}
    table.insert(handlers[kind], fn)
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local function nextId()
    counter = (counter + 1) % 100000
    return sessionTag .. counter
end

-- The key a scope's messages are sealed with (data key generation r, or the current one).
-- Each scope's key is worked out from the data key on every message sent or
-- received; the cipher runs in Lua, so a worked-out key is kept (a player
-- only ever has a few; the list starts over past a dozen).
local scopeKey
do
    local derived, count = {}, 0
    local function derive(raw, label)
        local id = label .. "\0" .. raw
        local v = derived[id]
        if v then return v end
        v = C.HMAC(raw, label)
        if count >= 12 then derived, count = {}, 0 end
        derived[id], count = v, count + 1
        return v
    end
    scopeKey = function(scope, r)
        local Org = ns.Org
        if not Org then return nil end
        local raw, cur
        if r then raw, cur = Org:DataKeyFor(r), r else raw, cur = Org:DataKey() end
        if not raw then return nil end
        if scope == "ORG" then return derive(raw, "RUIN org"), cur end
        if scope == "PEER" then return derive(raw, "RUIN peer"), cur end
        if scope == "OFFICERS" then
            local k = Org:Get()
            if not (k and k.oc and type(k.oc.p) == "string") then return nil end
            return derive(raw, "RUIN off|" .. k.oc.p), cur
        end
    end
end
-- What a sealed message is bound to: who sent it, and to whom (a whisper
-- can't be passed on as someone else's, or to someone else).
-- A sealed message is bound to who sent it (and, for a whisper, to whom), by
-- the name the game shows for them ("Asterion Sumarr"). RUIN before 0.9.7
-- bound UnitName's first word only ("Asterion"), which no receiver could
-- match: a receiver tries that spelling too.
local function sealedFor(scope, from, to)
    return scope .. "|" .. from .. ">" .. to
end
local function spellings(name, extra)
    local out, seen = {}, {}
    local function add(v) if v and v ~= "" and not seen[v] then seen[v] = true; out[#out + 1] = v end end
    add(ns.NormalizeName(name or ""))
    add(extra)
    add(ns.FirstName(name))
    return out
end
-- is this sender me (the game echoes my own channel messages back)?
function Comms:IsMe(sender)
    local n = ns.NormalizeName(sender or "")
    return n ~= "" and n == ns.playerNorm
end
function Comms:Encrypting() return ns.Org ~= nil and ns.Org.Encrypted ~= nil and ns.Org:Encrypted() end

-- scope: "GUILD" | "ORG" | "OFFICERS" | "PEER" (target = character name) | "PARTY" (your 5-player group)
-- Seal (when the scope is sealed) and cut a payload into framed parts.
local function frames(kind, payload, scope, target)
    if SEALED[scope] and not Comms.PLAIN[scope][kind] and Comms:Encrypting() then
        local key, r = scopeKey(scope)
        if not key then
            ns:Debug("no data key yet: not sending " .. tostring(kind))
            return nil
        end
        local to = ns.NormalizeName(scope == "PEER" and target or scope)
        local sealed = C.Seal(key, kind .. "\031" .. payload, sealedFor(scope, ns.NormalizeName(ns.playerName), to))
        payload = tostring(r) .. ":" .. C.EncodeNul(sealed)
        kind = "E"
    end
    local id = nextId()
    local header = #FRAME_VERSION + #kind + #id + 2 + 2 + 5   -- 5 separators, up to 2-digit part counts
    local room = MAX_MSG - header
    if room < 40 then
        ns:Debug("message kind too long: " .. kind)
        return nil
    end
    local total = math.max(1, math.ceil(#payload / room))
    if total > 99 then
        ns:Debug("message too large: " .. kind)
        return nil
    end
    local out = {}
    for i = 1, total do
        out[i] = table.concat({ FRAME_VERSION, kind, id, i, total, payload:sub((i - 1) * room + 1, i * room) }, SEP)
    end
    return out
end

-- Sealing is the costly part (the cipher runs in Lua): a long message is
-- sealed when its turn to go out comes, one per tick, not all at once when
-- it's queued. Big batches (a guild roster is 30 messages) used to seal in
-- one go and stall a frame.
local LAZY_OVER = 400        -- bytes: shorter ones are sealed at once (BULK never is)
local BULK = Comms.PRIORITY.BULK
-- Two people connecting close together make every module share the same lists
-- twice: a copy still waiting gives way to the new one, which goes to the end
-- of the queue (so "on, off, on" still ends with on). One that's partly sent
-- stays: whoever just came needs the whole message.
local function dropWaiting(kind, payload, scope, target)
    local q = queues[BULK]
    for i = #q, 1, -1 do
        local it = q[i]
        if it.payload == payload and it.kind == kind and it.scope == scope and it.target == target
            and not (it.grp and it.grp.started) then table.remove(q, i) end
    end
end
-- opts (optional): { player = true } for a whisper the player chose to send
-- (a key offer, an admin hand-over, a join request they clicked). It always
-- goes out, even to someone RUIN holds as offline, and the game's
-- "No player named ..." line about it is shown (see "Whispering someone who
-- isn't online", below).
function Comms:Send(kind, data, scope, target, priority, opts)
    local ok, payload = pcall(ns.Serialize, data)
    if not ok then
        ns:Debug("could not serialize " .. tostring(kind))
        return false
    end
    local player = type(opts) == "table" and opts.player and true or nil
    -- the player asked for this one: try them again now
    if player and scope == "PEER" and target then
        Comms:PeerSeen(target)
        Comms:ForgetPlayerWhisper(target)   -- a new send: its first "No player named" line shows
    end
    local queue = queues[priority or Comms.PRIORITY.NORMAL] or queues[2]
    local now = GetTime()
    local sealed = SEALED[scope] and not Comms.PLAIN[scope][kind] and Comms:Encrypting()
    local bulk = queue == queues[BULK]
    if bulk then dropWaiting(kind, payload, scope, target) end
    local maxAge = bulk and BULK_MAX_AGE or nil
    if sealed and (bulk or #payload > LAZY_OVER) then
        if not scopeKey(scope) then
            ns:Debug("no data key yet: not sending " .. tostring(kind))
            return false
        end
        queue[#queue + 1] = { job = true, kind = kind, payload = payload, scope = scope, target = target, t = now, player = player, maxAge = maxAge }
        wakeFlush()
        return true
    end
    local list = frames(kind, payload, scope, target)
    if not list then return false end
    -- the parts of one message share grp: once one has gone out, the rest go too
    local grp = #list > 1 and {} or nil
    for _, text in ipairs(list) do
        queue[#queue + 1] = { text = text, scope = scope, target = target, t = now, player = player, grp = grp, maxAge = maxAge,
                              kind = bulk and kind or nil, payload = bulk and payload or nil }
    end
    wakeFlush()
    return true
end

-- A queued long message's turn: seal it and put its parts where it stood.
local function expand(queue, i)
    local job = table.remove(queue, i)
    local list = frames(job.kind, job.payload, job.scope, job.target)
    if not list then return end
    local grp = #list > 1 and {} or nil
    for n = #list, 1, -1 do
        table.insert(queue, i, { text = list[n], scope = job.scope, target = job.target, t = job.t, player = job.player, grp = grp, maxAge = job.maxAge, kind = job.kind })
    end
end
Comms.QueuedBulk = function() return #queues[BULK] end
-- how many parts of a kind of BULK message are still waiting to go out
function Comms:Waiting(kind)
    local n = 0
    for _, it in ipairs(queues[BULK]) do if it.kind == kind then n = n + 1 end end
    return n
end
Comms.PendingJobs = function()
    local n = 0
    for _, q in ipairs(queues) do for _, it in ipairs(q) do if it.job then n = n + 1 end end end
    return n
end

local function idForName(name)
    if not name then return nil end
    local id = GetChannelName(name)
    if id and id > 0 then return id end
    return nil
end

local function channelId(scope)
    local ch = channels[scope]
    return ch and idForName(ch.name)
end

-- Returns chatType, target, reason ("drop" | "wait" | nil)
-- For ORG/OFFICERS an explicit target is a channel name (used to announce a
-- key change on the old channel before everyone moves to the new one).
local function resolve(item)
    local scope = item.scope
    if scope == "GUILD" then
        if not IsInGuild() then return nil, nil, "drop" end
        return "GUILD", nil
    elseif scope == "ORG" or scope == "OFFICERS" then
        local name = item.target or channels[scope].name
        if not name then return nil, nil, "drop" end
        local id = idForName(name)
        if not id then return nil, nil, "wait" end
        return "CHANNEL", id
    elseif scope == "PEER" then
        if not item.target then return nil, nil, "drop" end
        -- held as offline: background traffic is dropped, the player's own sends still go
        if not item.player and Comms:PeerOffline(item.target) then return nil, nil, "drop" end
        return "WHISPER", item.target
    elseif scope == "PARTY" then
        -- a party only: never a raid, and never when not grouped
        if not (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()) then return nil, nil, "drop" end
        local instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        return instance and "INSTANCE_CHAT" or "PARTY", nil
    end
    return nil, nil, "drop"
end

local function isThrottled(result)
    local E = Enum and Enum.SendAddonMessageResult
    if type(result) ~= "number" or not E then return false end
    return result == E.AddonMessageThrottle or result == E.ChannelThrottle
end

-- Retail 12.x: addon messages are refused while the game has addon chat
-- locked (instance encounters, Mythic+ keys, PvP matches).
local function isLockdown(result)
    local E = Enum and Enum.SendAddonMessageResult
    return type(result) == "number" and E ~= nil and E.AddOnMessageLockdown ~= nil and result == E.AddOnMessageLockdown
end

function Comms:Locked()
    local CI = C_ChatInfo
    if CI and type(CI.InChatMessagingLockdown) == "function" then
        local ok, v = pcall(CI.InChatMessagingLockdown)
        if ok and v then return true end
    end
    return false
end

-- The channel isn't ready to talk on yet (just joined, or back from a loading
-- screen): the game lists it a moment before it takes messages for it.
local CHANNEL_TRIES, CHANNEL_WAIT = 5, 2
local function notReady(result)
    local E = Enum and Enum.SendAddonMessageResult
    return type(result) == "number" and result == ((E and E.InvalidChannel) or 7)
end

local function isFailure(result)
    return result == false or (type(result) == "number" and result ~= 0)
end

local pauseUntil, slowUntil, lastBulk = 0, 0, -999
-- "too fast" from the server (Throttle.lua) or a throttled send: stop a moment, then go slower
function Comms:Backoff()
    local now = GetTime()
    tokens = 0
    pauseUntil = now + BACKOFF_PAUSE
    slowUntil = now + BACKOFF_FOR
    wakeFlush()                             -- the allowance fills up again on the clock
end
function Comms:Pace()
    local now = GetTime()
    return { paused = now < pauseUntil, slow = now < slowUntil, tokens = tokens }
end

local function othersBusy()
    local T = ns.Throttle
    return T and T.OthersSending and T.OthersSending(OTHERS_WINDOW) >= OTHERS_MAX
end

local function flush()
    local now = GetTime()
    if now < pauseUntil then return end
    if tokens < TOKEN_CAP then
        local rate = now < slowUntil and TOKEN_RATE / 2 or TOKEN_RATE
        tokens = math.min(TOKEN_CAP, tokens + rate * TICK)
    end
    local any = false                       -- nothing waiting (most of the time): done
    for p = 1, #queues do if queues[p][1] then any = true; break end end
    if not any then return end
    if tokens >= 1 and othersBusy() then return end
    local expanded = false
    for p = 1, #queues do
        local queue = queues[p]
        local i = 1
        while i <= #queue do
            if tokens < 1 or (p == BULK and now - lastBulk < BULK_GAP) then return end
            local item = queue[i]
            local maxAge = item.maxAge or QUEUE_MAX_AGE
            if item.job and now - item.t <= maxAge then
                -- one long message sealed per tick at most
                if expanded then return end
                expanded = true
                expand(queue, i)
                item = queue[i]
            end
            if not item or not item.text then
                break                   -- nothing left, or the next long message's turn comes on the next tick
            elseif now - item.t > maxAge and not (item.grp and item.grp.started and now - item.t <= maxAge * 3) then
                -- too old: dropped (but a message whose first parts went out
                -- is finished, or the receiver gets nothing of it)
                table.remove(queue, i)
            elseif item.after and now < item.after then
                i = i + 1
            else
                local chatType, target, reason = resolve(item)
                -- while addon chat is locked: party news is stale by the end, the rest waits
                if not reason and Comms:Locked() then reason = item.scope == "PARTY" and "drop" or "wait" end
                if reason == "drop" then
                    table.remove(queue, i)
                elseif reason == "wait" then
                    i = i + 1
                else
                    local T = ns.Throttle
                    if T then T.selfSending = true end
                    local result = C_ChatInfo.SendAddonMessage(ns.PREFIX, item.text, chatType, target)
                    if chatType == "WHISPER" then Comms:NoteWhisper(target, item.player) end
                    if T then T.selfSending = false end
                    if ns.NetLog then
                        ns.NetLog.Note("out", item.scope, (isThrottled(result) and "throttled") or (isLockdown(result) and "locked")
                            or (isFailure(result) and ("failed " .. tostring(result))) or "ok", nil, nil)
                    end
                    if isThrottled(result) then
                        Comms:Backoff()
                        return
                    end
                    if isLockdown(result) then
                        -- keep it queued (it ages out after a minute); try again next tick
                        return
                    end
                    if chatType == "CHANNEL" and notReady(result) and (item.tries or 0) < CHANNEL_TRIES then
                        item.tries, item.after = (item.tries or 0) + 1, now + CHANNEL_WAIT
                        tokens = tokens - 1
                        return
                    end
                    if isFailure(result) then
                        ns:Debug(("send failed (%s) on %s"):format(tostring(result), chatType))
                    end
                    if item.grp then item.grp.started = true end
                    table.remove(queue, i)
                    tokens = tokens - 1
                    if p == BULK then lastBulk = now end
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Whispering someone who isn't online
-- The game answers an addon whisper to an offline player with a system line,
-- "No player named 'X' is currently playing.", once per part of the message.
-- RUIN hides that line when it's about a player RUIN whispered a moment ago,
-- drops what's still queued for them and holds further whispers to them for
-- a few minutes (they're told what they missed when they log in).
-- A whisper the player chose to send is different: the line is the only sign
-- it didn't arrive, so it is shown (once, not once per part).
---------------------------------------------------------------------------
local whispered, offlineUntil = {}, {}
local playerWhispered = {}   -- name -> { t = time, shown = true once the line was shown }
local OFFLINE_HOLD = 300
local LINE_WINDOW = 15       -- seconds: the game's line comes right after the whisper
function Comms:NoteWhisper(target, player)
    if not target then return end
    local n = ns.NormalizeName(target)
    if player then
        local p = playerWhispered[n]
        if not p or GetTime() - p.t > LINE_WINDOW then playerWhispered[n] = { t = GetTime() } else p.t = GetTime() end
    else
        whispered[n] = GetTime()
    end
end
-- the player sends again: start over, so this send's line is shown too
function Comms:ForgetPlayerWhisper(target)
    if target then playerWhispered[ns.NormalizeName(target)] = nil end
end
function Comms:PeerOffline(target)
    local u = target and offlineUntil[ns.NormalizeName(target)]
    return u ~= nil and GetTime() < u
end
-- someone just came online (a hello, a message from them): whisper them again
function Comms:PeerSeen(target)
    if target then offlineUntil[ns.NormalizeName(target)] = nil end
end

local notFoundPattern
local function notFoundName(msg)
    if not notFoundPattern then
        local fmt = ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."
        local escaped = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
        notFoundPattern = "^" .. escaped:gsub("%%s", "(.+)") .. "$"
    end
    return type(msg) == "string" and msg:match(notFoundPattern) or nil
end
Comms.NotFoundName = notFoundName

function Comms:OnSystemMessage(msg)
    local name = notFoundName(msg)
    if not name then return false end
    local n = ns.NormalizeName(name)
    local t = whispered[n]
    local p = playerWhispered[n]
    local mine = p and GetTime() - p.t <= LINE_WINDOW
    if not mine and (not t or GetTime() - t > LINE_WINDOW) then return false end    -- not ours: leave it alone
    offlineUntil[n] = GetTime() + OFFLINE_HOLD
    for _, queue in ipairs(queues) do
        for i = #queue, 1, -1 do
            local it = queue[i]
            if it.scope == "PEER" and not it.player and it.target and ns.NormalizeName(it.target) == n then table.remove(queue, i) end
        end
    end
    if mine then
        -- the player's own send: show the game's line the first time, hide the repeats
        if p.shown then return true end
        p.shown = true
        return false
    end
    return true
end

local addSystemFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if addSystemFilter then
    addSystemFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
        if Comms:OnSystemMessage(msg) then return true end
        return false
    end)
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function parseFrame(text)
    local fields, pos = {}, 1
    for n = 1, 5 do
        local s = text:find(SEP, pos, true)
        if not s then return nil end
        fields[n] = text:sub(pos, s - 1)
        pos = s + 1
    end
    fields[6] = text:sub(pos)
    return fields
end

function Comms:ScopeForChannel(...)
    for scope, ch in pairs(channels) do
        if ch.name then
            local lname = ch.name:lower()
            local id = channelId(scope)
            for i = 1, select("#", ...) do
                local v = select(i, ...)
                if type(v) == "string" and v:lower():find(lname, 1, true) then return scope end
                if type(v) == "number" and id and v == id then return scope end
            end
        end
    end
    return nil
end

-- "Someone just connected, bring them up to date": modules send ASK (Codex,
-- WASK) to the org, and every member answers with their share. With hundreds
-- online someone connects all the time, so the bigger the org online, the
-- longer the answers wait for each other: asks that come meanwhile get one
-- answer, together, at the end. Up to 25 online, every ask is answered at once.
-- Finder's is always answered at once: only members who are looking answer it,
-- and nobody should look at an empty board.
local ASK_FREE, ASK_EACH, ASK_MAX = 25, 1.5, 150
local askAnswered, askPending = {}, {}
function Comms:AskGap()
    local P = ns.Presence
    local n = P and P.OnlineCount and P:OnlineCount() or 0
    if n <= ASK_FREE then return 0 end
    return math.min(ASK_MAX, n * ASK_EACH)
end
-- true: answer now; false: this ask waits, and is answered with the others
local function answerNow(kind, again)
    if not (kind:find(":ASK$") or kind:find(":WASK$")) or kind == "Finder:ASK" then return true end
    if askPending[kind] then return false end
    local now, last = GetTime(), askAnswered[kind]
    local wait = last and (last + Comms:AskGap() - now) or 0
    if wait <= 0 then askAnswered[kind] = now; return true end
    askPending[kind] = true
    C_Timer.After(wait, function() askPending[kind] = nil; askAnswered[kind] = GetTime(); again() end)
    return false
end

function Comms:OnAddonMessage(prefix, text, chatType, sender, target, zoneChannelID, localID, channelName)
    -- Retail 12.x can hand addons "secret" values during a lockdown: they can't be compared or read
    local secret = rawget(_G, "issecretvalue")
    local NL = ns.NetLog
    if secret and (secret(prefix) or secret(text) or secret(sender) or secret(chatType)) then
        -- (can't even tell whether it's ours: counted when the prefix is readable)
        if NL and not secret(prefix) and prefix == ns.PREFIX then
            NL.Note("in", (not secret(chatType)) and chatType or "?", "secret " .. ((secret(sender) and "sender") or (secret(text) and "text") or "type"))
        end
        return
    end
    if prefix ~= ns.PREFIX or type(text) ~= "string" then return end
    if sender then Comms:PeerSeen(sender) end
    if ns.playerNorm and Comms:IsMe(sender) then return end

    local scope
    if chatType == "GUILD" then
        scope = "GUILD"
    elseif chatType == "WHISPER" then
        scope = "PEER"
    elseif chatType == "PARTY" or chatType == "INSTANCE_CHAT" then
        scope = "PARTY"
    elseif chatType == "CHANNEL" then
        scope = Comms:ScopeForChannel(channelName, target, localID)
    end
    if not scope then
        if NL then NL.Note("in", chatType, "unknown channel", sender, nil, channelName) end
        return
    end

    -- party messages count only from someone in my current group
    if scope == "PARTY" and not (ns.PartyPlan and ns.PartyPlan:InGroup(sender)) then return end

    local f = parseFrame(text)
    if not f or f[1] ~= FRAME_VERSION then return end
    local kind, id = f[2], f[3]
    -- party members can be strangers (a pick-up group): from them, only party kinds
    if scope == "PARTY" and not Comms.PARTY_KINDS[kind] then return end
    local idx, total, chunk = tonumber(f[4]), tonumber(f[5]), f[6]
    if not idx or not total or total < 1 or total > 99 or idx < 1 or idx > total then return end

    local payload
    if total == 1 then
        payload = chunk
    else
        local key = sender .. SEP .. id
        local p = partials[key]
        if not p then
            -- a few long messages in flight per sender, a few hundred in all
            local mine, all = 0, 0
            for _, q in pairs(partials) do
                all = all + 1
                if q.sender == sender then mine = mine + 1 end
            end
            if mine >= PARTIALS_PER_SENDER or all >= PARTIALS_MAX then return end
            p = { total = total, got = 0, parts = {}, t = GetTime(), sender = sender }
            partials[key] = p
        end
        if p.total ~= total then return end
        if not p.parts[idx] then
            p.parts[idx] = chunk
            p.got = p.got + 1
        end
        if p.got < p.total then return end
        partials[key] = nil
        payload = table.concat(p.parts, "", 1, p.total)
    end

    if kind == "E" then
        -- sealed: open it with the data key, bound to the sender (and to me, for a whisper)
        if not SEALED[scope] then return end
        local r, body = payload:match("^(%d+):(.*)$")
        local key = r and scopeKey(scope, tonumber(r))
        -- sealed with a newer data key than ours: we missed a change
        -- sealed with a newer data key than ours: we missed a change; an older
        -- one: they did (someone sends them the current org key)
        if not key and r and ns.OrgSecure and ns.OrgSecure.OtherRound then ns.OrgSecure.OtherRound(tonumber(r), scope) end
        if not key and NL then
            local k = ns.Org:Get()
            NL.Note("in", scope, (r and k and k.dkr and tonumber(r) < k.dkr) and "their data key is old" or "no data key for it", sender, nil, "round " .. tostring(r) .. ", ours " .. tostring(k and k.dkr))
        end
        local sealed = key and C.DecodeNul(body)
        if not sealed then return end
        local froms = spellings(sender)
        local tos = scope == "PEER" and spellings(ns.playerName, ns.NormalizeName(ns.playerShort or "")) or { ns.NormalizeName(scope) }
        local plain
        for _, from in ipairs(froms) do
            for _, to in ipairs(tos) do
                plain = C.Open(key, sealed, sealedFor(scope, from, to))
                if plain then break end
            end
            if plain then break end
        end
        if not plain then
            if NL then NL.Note("in", scope, "can't open", sender, nil, "round " .. tostring(r)) end
            return
        end
        local sep = plain:find("\031", 1, true)
        if not sep then return end
        kind, payload = plain:sub(1, sep - 1), plain:sub(sep + 1)
        -- only members of the org's guilds: a former member who kept an old
        -- data key is no longer on their guild's roster
        if ns.Org.VerifyMember and ns.Org:VerifyMember(sender) == false then
            if NL then NL.Note("in", scope, "not on a roster", sender, kind, ns.Presence and ns.Presence.GuildOfName and ns.Presence:GuildOfName(sender)) end
            return
        end
    elseif SEALED[scope] and not Comms.PLAIN[scope][kind] and Comms:Encrypting() then
        if NL then NL.Note("in", scope, "unsealed", sender, kind) end
        return      -- the org encrypts: plain messages are only the bootstrap ones
    end
    -- The Watch hid this player from the RUIN network.
    if ns.Watch and ns.Watch:AnyHidden() and kind:sub(1, 1) ~= "W" and ns.Watch:IsHidden(sender) then return end
    -- RUIN older than the org's minimum version: nothing but its hellos
    if kind ~= "HELLO" and kind ~= "OHELLO" and ns.Presence and ns.Presence.VersionOfName and ns.OrgSecure then
        local v = ns.Presence:VersionOfName(sender)
        if v and not ns.OrgSecure.VersionOk(v) then
            if NL then NL.Note("in", scope, "below minimum version", sender, kind, v) end
            return
        end
    end

    local data, err = ns.Deserialize(payload)
    if err or type(data) ~= "table" then
        ns:Debug("bad payload from " .. tostring(sender) .. ": " .. tostring(err))
        return
    end
    -- other players' text: game links stay, every other escape code goes
    data = ns.SanitizeTree(data)
    if type(data) ~= "table" then return end
    -- Only players who hold the officer channel's password can talk on it,
    -- and the game says who did: that makes them officer-grade (Presence).
    if scope == "OFFICERS" and ns.Presence and ns.Presence.NoteOfficer then
        ns.Presence:NoteOfficer(sender, nil, "channel")
    end
    if NL then NL.Note("in", scope, "ok", sender, kind) end
    local list = handlers[kind]
    if not list then return end
    local function deliver()
        for i = 1, #list do
            local ok, e
            if ns.Timed then ok, e = ns.Timed("message " .. kind, list[i], data, sender, scope)
            else ok, e = pcall(list[i], data, sender, scope) end
            if not ok then ns.ReportError(e) end
        end
    end
    if answerNow(kind, deliver) then deliver() end
end

---------------------------------------------------------------------------
-- Hidden org channels
---------------------------------------------------------------------------
function Comms:HasChannel(scope)
    return channels[scope] and channels[scope].name ~= nil
end

function Comms:IsJoined(scope)
    return channelId(scope) ~= nil
end

-- The hidden channels are kept out of chat by message filters only. RUIN
-- never edits Blizzard's chat frames (removing channels from them tainted
-- the chat UI and caused "blocked from an action" popups).
local otherChannelCount        -- defined with channel ordering, below
local loadedAt = GetTime()
local lastAnyJoin = -999       -- joins are spaced out: the server throttles quick ones
local JOIN_SPACING = 4

function Comms:JoinChannel(scope)
    local ch = channels[scope]
    if not ch or not ch.name or channelId(scope) then return end
    -- Never touch channel membership in combat or during a loading screen; the upkeep timer retries later.
    if ns.loading then return end
    if InCombatLockdown and InCombatLockdown() then return end
    -- Let the game's own channels (General, Trade...) take the low numbers
    -- first: right after login RUIN waits up to 45 seconds for one of them.
    if otherChannelCount() == 0 and GetTime() - loadedAt < 45 then return end
    -- one join every few seconds (the org and guild channels used to go back to back)
    if GetTime() - lastAnyJoin < JOIN_SPACING then
        C_Timer.After(JOIN_SPACING - (GetTime() - lastAnyJoin) + 0.1, function() Comms:JoinChannel(scope) end)
        return
    end
    lastAnyJoin = GetTime()
    ch.lastJoin = GetTime()
    if JoinTemporaryChannel then
        JoinTemporaryChannel(ch.name, ch.password)
    else
        JoinChannelByName(ch.name, ch.password)
    end
end

-- name = nil leaves the channel
function Comms:SetChannel(scope, name, password)
    local ch = channels[scope]
    if ch.name == name and ch.password == password then
        if name then Comms:JoinChannel(scope) end
        return
    end
    local oldName = ch.name
    if oldName and oldName ~= name then
        -- Linger briefly so queued announcements can still go out on the old
        -- channel, and wait until out of combat before leaving it.
        local function leaveOld()
            if channels[scope].name == oldName or not idForName(oldName) then return end
            if InCombatLockdown and InCombatLockdown() then
                C_Timer.After(5, leaveOld)
                return
            end
            LeaveChannelByName(oldName)
        end
        C_Timer.After(15, leaveOld)
    end
    ch.name, ch.password, ch.joined = name, password, false
    if name and not knownNames[name:lower()] then
        knownNames[name:lower()] = true
        ourText.list, ourText.count = {}, 0      -- a "no" may be a "yes" now
    end
    warnedPassword[scope] = nil
    if name then Comms:JoinChannel(scope) end
    ns:Fire("CHANNELS_CHANGED")
end

-- Runs for every channel chat line (the chat filter) and every channel in the
-- 5-second upkeep, always about the same few channel names, so each text is
-- checked once and the answer kept (ourText).
local function isOurChannel(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" then
            local hit = ourText.list[v]
            if hit == nil then
                hit = false
                local lv = v:lower()
                for lname in pairs(knownNames) do
                    if lv:find(lname, 1, true) then hit = true; break end
                end
                if ourText.count >= 200 then ourText.list, ourText.count = {}, 0 end
                ourText.list[v], ourText.count = hit, ourText.count + 1
            end
            if hit then return true end
        end
    end
    return false
end
Comms.IsOurChannel = isOurChannel

---------------------------------------------------------------------------
-- Channel numbers: RUIN's hidden channels always come after the player's
-- other channels (General is /1, Trade /2 ... RUIN last), never /1. The game
-- gives a new channel the lowest free number, so RUIN joins after the game's
-- channels and then moves its own to the end, one swap at a time, keeping
-- the other channels in their order. Nothing happens in combat.
---------------------------------------------------------------------------
local function byChannelId(a, b) return a.id < b.id end
local function channelList()
    local out = {}
    if not GetChannelList then return out end
    local t = { GetChannelList() }
    local step = (type(t[3]) == "number") and 2 or 3           -- id, name[, disabled]
    for i = 1, #t, step do
        if tonumber(t[i]) and type(t[i + 1]) == "string" then out[#out + 1] = { id = tonumber(t[i]), name = t[i + 1] } end
    end
    table.sort(out, byChannelId)
    return out
end
Comms.ChannelList = channelList

otherChannelCount = function()
    if not GetChannelList then return 1 end                    -- can't tell: don't wait
    local n = 0
    for _, ch in ipairs(channelList()) do if not isOurChannel(ch.name) then n = n + 1 end end
    return n
end

-- Retail (12.0+) lets only Blizzard's own UI swap channel numbers; an addon
-- calling it gets the "blocked from an action" popup (pcall can't catch it).
-- So RUIN only sorts channels on WoW Forever, and stops for the session if
-- the game ever blocks a swap anywhere else.
local swapAllowed = ns.CLIENT ~= "retail"
ns:RegisterEvent("ADDON_ACTION_BLOCKED", function(_, addon, func)
    if addon == ADDON and type(func) == "string" and func:find("SwapChatChannel", 1, true) then swapAllowed = false end
end)
ns:RegisterEvent("ADDON_ACTION_FORBIDDEN", function(_, addon, func)
    if addon == ADDON and type(func) == "string" and func:find("SwapChatChannel", 1, true) then swapAllowed = false end
end)
function Comms:CanSortChannels() return swapAllowed end

local swapPending = false
function Comms:SortChannels()
    local swap = C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex
    if not swapAllowed or not swap or (InCombatLockdown and InCombatLockdown()) then return false end
    if ns.loading then return false end      -- the game rejoins its own channels then; sorted once it's over
    local list = channelList()
    for i, ch in ipairs(list) do
        local nxt = list[i + 1]
        if nxt and isOurChannel(ch.name) and not isOurChannel(nxt.name) then
            local ok = pcall(swap, ch.id, nxt.id)
            if ok and not swapPending then
                -- the next swap once the game has moved this one
                swapPending = true
                C_Timer.After(1, function() swapPending = false; Comms:SortChannels() end)
            end
            return ok
        end
    end
    return false
end

ns:RegisterEvent("CHANNEL_UI_UPDATE", function()
    if swapPending then return end
    swapPending = true
    C_Timer.After(1, function() swapPending = false; Comms:SortChannels() end)
end)

-- Keep join/leave notices and any stray text from the hidden channels out of chat.
local function channelFilter(_, _, _, _, _, channelString, _, _, _, _, channelBaseName)
    if isOurChannel(channelString, channelBaseName) then return true end
    return false
end

local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if addFilter then
    for _, ev in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER",
                          "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE" }) do
        addFilter(ev, channelFilter)
    end
end

ns:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", function(_, notice, _, _, channelString, _, _, _, _, channelBaseName)
    if notice ~= "WRONG_PASSWORD" or not isOurChannel(channelString, channelBaseName) then return end
    for scope, ch in pairs(channels) do
        if ch.name and not warnedPassword[scope] then
            local lname = ch.name:lower()
            if (type(channelBaseName) == "string" and channelBaseName:lower():find(lname, 1, true)) or
               (type(channelString) == "string" and channelString:lower():find(lname, 1, true)) then
                warnedPassword[scope] = true
                ns:Print(("Could not join the %s channel: wrong password. Your org key may be out of date; ask an officer or the org admin."):format(scope == "ORG" and "org" or "officer"))
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Upkeep: rejoin dropped channels, notice new joins, drop stale partials
---------------------------------------------------------------------------
local function upkeep()
    if ns.loading then return end            -- not through loading screens; runs again once the world is back
    local now = GetTime()
    if not swapPending then Comms:SortChannels() end
    for key, p in pairs(partials) do
        if now - p.t > PARTIAL_MAX_AGE then partials[key] = nil end
    end
    for scope, ch in pairs(channels) do
        if ch.name then
            local joined = channelId(scope) ~= nil
            if joined ~= ch.joined then
                ch.joined = joined
                ns:Fire("CHANNELS_CHANGED")
                if joined then Comms:SortChannels() end
            end
            if not joined and not warnedPassword[scope] and now - (ch.lastJoin or 0) > 30 then
                Comms:JoinChannel(scope)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
end
ns:RegisterEvent("CHAT_MSG_ADDON", function(_, ...) Comms:OnAddonMessage(...) end)
-- The send queue runs ten times a second while something is queued or the
-- allowance is still filling up, and stops when there's nothing left to do
-- (most of the time); a new message or a back-off starts it again.
do
    local ticker
    local function tick()
        -- held through loading screens: the queue stops ticking and starts again once the world has settled
        if ns.loading then
            if ticker then ticker:Cancel() end
            ticker = nil
            return
        end
        flush()
        if tokens >= TOKEN_CAP and GetTime() >= pauseUntil
           and not queues[1][1] and not queues[2][1] and not queues[3][1] then
            if ticker then ticker:Cancel() end
            ticker = nil
        end
    end
    wakeFlush = function()
        if not ticker then ticker = C_Timer.NewTicker(TICK, tick) end
    end
end
wakeFlush()
C_Timer.NewTicker(5, upkeep)
ns:Subscribe("WORLD_SETTLED", function() wakeFlush(); upkeep() end)
