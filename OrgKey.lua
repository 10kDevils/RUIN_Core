-- RUIN Core: the org key
-- The key says which guilds belong to the org, which rank counts as officer
-- in each, and the names/passwords of the hidden org and officer channels.
--
-- Distribution:
--   * The org admin creates it and offers the full key to each guild's
--     leader in-game (/ruin key send, or the button with them targeted).
--   * Or the admin gives the org a key phrase ("dragons eat at dawn"): the
--     org channel's name and password come from the phrase, so typing it
--     under Import key joins that channel, and a RUIN member already on it
--     hands over the member key (the officer channel is never derived from
--     the phrase). Easier to share than the long key; easier to guess too.
--   * Inside a guild, officers share the member key (no officer channel)
--     over guild addon messages automatically when someone lacks it.
--   * Officers whisper the officer part to other officers in their guild.
local ADDON, ns = ...

local Org = {}
ns.Org = Org
local C = ns.Crypto

-- Versions: the oldest RUIN Core an org can be set to require, and the
-- first that encrypts org traffic (see OrgSecure.lua).
ns.MIN_SUPPORTED = "0.6.0"
ns.CRYPTO_VERSION = "0.7.2"

-- Every RUIN release that can connect to an org (0.6.0 on), with when it came
-- out (server time). Add each new release here; a client also notes any newer
-- version it runs or sees online (Org:KnownReleases), so the list keeps up.
ns.RELEASES = {
    { "0.6.0", 1794427200 },   -- 2026-11-11
    { "0.7.0", 1794513600 },   -- 2026-11-12
    { "0.7.1", 1794513601 },   -- 2026-11-12
    { "0.7.2", 1794600000 },   -- 2026-11-13
    { "0.7.3", 1794600001 },   -- 2026-11-13
    { "0.7.4", 1794600002 },   -- 2026-11-13
    { "0.8.0", 1794772800 },   -- 2026-11-15
    { "0.8.1", 1794772801 },   -- 2026-11-15
    { "0.8.2", 1794859200 },   -- 2026-11-16
    { "0.8.3", 1794930051 },   -- 2026-11-17
    { "0.8.4", 1795078150 },   -- 2026-11-19
    { "0.8.5", 1795154931 },   -- 2026-11-19
    { "0.8.6", 1795212228 },   -- 2026-11-20
    { "0.8.9", 1795415512 },   -- 2026-11-22
    { "0.8.10", 1795419818 },  -- 2026-11-22
    { "0.9.0", 1795664158 },   -- 2026-11-25
    { "0.9.1", 1795915507 },   -- 2026-11-28
    { "0.9.2", 1796176567 },   -- 2026-12-01
    { "0.9.3", 1796372688 },   -- 2026-12-04
    { "0.9.5", 1796656035 },   -- 2026-12-07
    { "0.9.6", 1796792383 },   -- 2026-12-08
    { "0.9.7", 1797113580 },   -- 2026-12-12
    { "0.9.8", 1797212408 },   -- 2026-12-13
    { "0.9.9", 1797827442 },   -- 2026-12-21
    { "0.9.10", 1797832306 },  -- 2026-12-21
    { "0.9.11", 1797957768 },  -- 2026-12-22
    { "0.9.12", 1798502413 },  -- 2026-12-28
    { "0.9.13", 1798834679 },  -- 2027-01-01
    { "0.9.14", 1798836546 },  -- 2027-01-01
    { "0.9.15", 1798838693 },  -- 2027-01-01
    { "0.9.16", 1798874162 },  -- 2027-01-01
}

local KEY_HEADER = "RUIN1:"
local MAX_REV = 2147483647        -- a sane revision: a huge one would freeze the key for good
local REV_JUMP = 1000             -- an update may not run further ahead than this
local REV_SEEN_SLACK = 500        -- how far ahead a reported revision may move the admin's next one
local MAX_ADMIN_NAMES = 10
local guildShareSuppressedUntil = 0
local guildSharePending = false
local officerShareCooldown = {}   -- normalized name -> time
local lastOfferPopup = -999

---------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------
function Org:Get() return ns.db and ns.db.orgKey end
function Org:Rev() local k = Org:Get(); return k and k.rev or 0 end
function Org:HasOfficerPart() local k = Org:Get(); return k ~= nil and k.oc ~= nil end
---------------------------------------------------------------------------
-- Signed keys. The admin's account holds a secret signing seed (account-wide
-- RUIN_DB.adminSeeds); the key carries the matching public key (pk) and the
-- admin's signature over everything in it but the officer channel and the
-- key phrase (which members never get). Once a client has a signed key, it
-- takes a change only when the signature checks out, whoever passes it on:
-- officers relay keys but can't change them, and a character that takes a
-- deleted admin character's name gets nothing from the name.
---------------------------------------------------------------------------
local UNSIGNED = { sig = true, oc = true, ph = true }
local seedPk = {}         -- seed hex -> public key hex (working it out takes a moment)

local function pkOf(seed)
    local h = C.Hex(seed)
    if not seedPk[h] then seedPk[h] = C.Hex(C.SignKeyPair(seed)) end
    return seedPk[h]
end
Org.PkOf = pkOf

local function signedPart(k)
    local c = {}
    for key, v in pairs(k) do if not UNSIGNED[key] then c[key] = ns.DeepCopy(v) end end
    return ns.SanitizeTree(c)
end
local function keyMessage(k) return "RUINK1|" .. C.Canonical(signedPart(k)) end
local function xferMessage(org, to, rev) return ("RUINX1|%s|%s|%d"):format(tostring(org), tostring(to), tonumber(rev) or 0) end
Org.XferMessage = xferMessage

-- Short check value of the officer channel, signed with the key (the channel
-- itself only travels to officers).
local function ochOf(oc)
    if type(oc) ~= "table" or type(oc.n) ~= "string" or type(oc.p) ~= "string" then return nil end
    return C.SHA256Hex("RUIN oc|" .. oc.n .. "|" .. oc.p):sub(1, 16)
end
Org.OchOf = ochOf

local function seedStore()
    if not ns.db then return {} end
    ns.db.adminSeeds = type(ns.db.adminSeeds) == "table" and ns.db.adminSeeds or {}
    return ns.db.adminSeeds
end

-- This account's signing seed for the key's admin, or nil.
local function mySeed(k)
    k = k or (ns.db and ns.db.orgKey)
    if not (k and type(k.pk) == "string") then return nil end
    local h = seedStore()[k.org]
    local seed = type(h) == "string" and C.Unhex(h)
    if seed and #seed == 32 and pkOf(seed) == k.pk then return seed end
    return nil
end
Org.MySeed = mySeed

local function signKey(k, seed)
    seed = seed or mySeed(k)
    if not seed then return false end
    local spk = pkOf(seed)
    k.spk = spk ~= k.pk and spk or nil       -- only the hand-over key names another signer
    k.sig = nil
    k.sig = ns.Base64Encode(C.Sign(seed, keyMessage(k)))
    return true
end
Org.SignKey = signKey

local function verifyXfer(org, x)
    if type(x) ~= "table" or type(x.f) ~= "string" or type(x.t) ~= "string" or type(x.s) ~= "string" then return false end
    local fpk, sig = C.Unhex(x.f), C.Unhex(x.s)
    if not (fpk and sig) then return false end
    return C.VerifyCached(fpk, xferMessage(org, x.t, x.r), sig)
end

---------------------------------------------------------------------------
-- The Technical Officer: one player the admin names to help run the org.
-- Their account holds a signing seed of its own (RUIN_DB.techSeeds); the key
-- carries the admin's signed appointment (tc: the officer's public key, by
-- the admin's) and their characters' names (tn). A key they sign is taken
-- like the admin's, except that it may not change what only the admin
-- decides: the admin and their names, the appointment, the hand-overs, when
-- the admin was last active (at), or drop a guild the admin didn't remove
-- (the admin's signed removal records, rg). After 30 days without the admin
-- (by at), the Technical Officer may take the admin over (a claim in xc).
---------------------------------------------------------------------------
local TECH_CLAIM_AFTER = 30 * 86400
local MAX_TECH_NAMES = 10
local MAX_REMOVED = 12
Org.TECH_CLAIM_AFTER = TECH_CLAIM_AFTER

local function techMessage(org, t, f) return ("RUINT1|%s|%s|%s"):format(tostring(org), tostring(t), tostring(f)) end
local function removedMessage(org, name) return ("RUINR1|%s|%s"):format(tostring(org), tostring(name)) end
local function claimMessage(org, to, rev, a, w)
    return ("RUINC1|%s|%s|%d|%d|%d"):format(tostring(org), tostring(to), tonumber(rev) or 0, tonumber(a) or 0, tonumber(w) or 0)
end
local function hex64(v) return type(v) == "string" and #v == 64 and not v:find("[^0-9a-f]") end
local function verifySig(pkHex, msg, sigHex)
    local pk, sig = hex64(pkHex) and C.Unhex(pkHex), type(sigHex) == "string" and C.Unhex(sigHex)
    return (pk and sig and C.VerifyCached(pk, msg, sig)) and true or false
end

-- The Technical Officer's public key, when the key names one an admin
-- appointed: signed by the key's admin, or by the admin who handed over to
-- them (until the new admin signs it again).
local function techPk(k)
    local tc = k and k.tc
    if type(tc) ~= "table" or not hex64(tc.t) or not hex64(tc.f) or type(k.pk) ~= "string" then return nil end
    local signerOk = tc.f == k.pk
    if not signerOk then
        for _, x in ipairs(type(k.xc) == "table" and k.xc or {}) do
            if type(x) == "table" and not x.c and x.f == tc.f and x.t == k.pk and verifyXfer(k.org, x) then signerOk = true end
        end
    end
    if signerOk and verifySig(tc.f, techMessage(k.org, tc.t, tc.f), tc.s) then return tc.t end
    return nil
end
Org.TechPk = techPk

-- A Technical Officer's takeover of the admin: their appointment by the
-- admin they take over from (x.f), signed with their own key, at least 30
-- days after that admin was last active (x.a).
local function verifyClaim(org, x)
    local tc = x.tc
    if type(tc) ~= "table" or not hex64(tc.t) or tc.t ~= x.t then return false end
    if tc.f ~= x.f then
        -- appointed by the admin before: with that admin's hand-over to x.f
        local h = x.h
        if not (type(h) == "table" and h.f == tc.f and h.t == x.f and verifyXfer(org, h)) then return false end
    end
    if not verifySig(tc.f, techMessage(org, tc.t, tc.f), tc.s) then return false end
    local a, w = tonumber(x.a), tonumber(x.w)
    if not (a and w) or w - a < TECH_CLAIM_AFTER or w > ns.Now() + 86400 then return false end
    return verifySig(x.t, claimMessage(org, x.t, x.r, a, w), x.s)
end

local function same(a, b)
    if a == nil or b == nil or type(a) ~= "table" or type(b) ~= "table" then return a == b end
    return C.Canonical(ns.SanitizeTree(ns.DeepCopy(a))) == C.Canonical(ns.SanitizeTree(ns.DeepCopy(b)))
end

-- A removal record the admin signed (rg) for this guild name?
local function removedByAdmin(k, name)
    for _, r in ipairs(type(k.rg) == "table" and k.rg or {}) do
        if type(r) == "table" and r.n == name and type(r.s) == "string" then
            local sig = ns.Base64Decode(r.s)
            if sig and C.VerifyCached(C.Unhex(k.pk), removedMessage(k.org, name), sig) then return true end
        end
    end
    return false
end

-- Only while the org has a Technical Officer, and for a week (members that
-- far behind get the admin's own key soon enough): every byte here travels
-- with every key message.
local REMOVED_KEEP = 7 * 86400
local function pruneRemoved(k)
    if type(k.rg) ~= "table" then k.rg = nil; return end
    for i = #k.rg, 1, -1 do
        local r = k.rg[i]
        if type(r) ~= "table" or ns.Now() - (tonumber(r.t) or 0) > REMOVED_KEEP then table.remove(k.rg, i) end
    end
    while #k.rg > MAX_REMOVED do table.remove(k.rg, 1) end
    if not techPk(k) or #k.rg == 0 then k.rg = nil end
end
-- What a key the Technical Officer signed may not change (cur: the key this
-- client has, with the same admin key).
local function techAllowed(k, cur)
    if not (cur and cur.org == k.org and cur.pk == k.pk) then return true end
    for _, f in ipairs({ "admin", "an", "tc", "at", "xc", "xt" }) do
        if not same(k[f], cur[f]) then return false, "changes what only the org admin decides" end
    end
    for name in pairs(cur.guilds or {}) do
        if not k.guilds[name] and not removedByAdmin(k, name) then return false, "removes a guild (only the org admin can)" end
    end
    return true
end

-- Is k signed by its admin (or its Technical Officer), and (trusted = the
-- admin public key this client already knows) handed over from that admin?
-- cur: the key this client has. Returns ok, why, signed by the officer.
local function verifyKey(k, trusted, cur)
    if type(k.pk) ~= "string" or type(k.sig) ~= "string" then return false, "isn't signed by the org admin" end
    local spkHex = k.spk or k.pk
    local xc = type(k.xc) == "table" and k.xc or {}
    local at, hops = trusted or k.pk, 0
    while at ~= k.pk do
        local nextHop
        for _, x in ipairs(xc) do
            if type(x) == "table" and x.f == at then
                if x.c then
                    -- a takeover: not when this client saw the admin active since
                    local seenLater = cur and cur.pk == at and (tonumber(cur.at) or 0) > (tonumber(x.a) or 0)
                    if not seenLater and verifyClaim(k.org, x) then nextHop = x; break end
                elseif verifyXfer(k.org, x) then
                    nextHop = x; break
                end
            end
        end
        if not nextHop then return false, "names an admin your org never handed over to" end
        at, hops = nextHop.t, hops + 1
        if hops > 6 then return false, "names an admin your org never handed over to" end
    end
    local signerOk, byTech = spkHex == k.pk, false
    if not signerOk then
        -- the hand-over key itself is signed by the admin handing over
        for _, x in ipairs(xc) do
            if type(x) == "table" and not x.c and x.t == k.pk and x.f == spkHex and tonumber(x.r) == k.rev and verifyXfer(k.org, x) then signerOk = true end
        end
    end
    if not signerOk and spkHex == techPk(k) then signerOk, byTech = true, true end
    if not signerOk then return false, "isn't signed by the org admin" end
    local spk, sig = C.Unhex(spkHex), ns.Base64Decode(k.sig)
    if not (spk and sig and C.VerifyCached(spk, keyMessage(k), sig)) then return false, "has a signature that doesn't check out" end
    if byTech then
        local ok, why = techAllowed(k, cur)
        if not ok then return false, why end
    end
    return true, nil, byTech
end
Org.VerifyKey = verifyKey

function Org:Signed() local k = Org:Get(); return k ~= nil and type(k.pk) == "string" end

-- The org admin is the character that created the key, and every other
-- character on the same WoW account: the first time the admin character
-- logs in, RUIN notes in the account-wide RUIN_DB that this account holds the
-- admin. A key imported on another account never carries that note.
local function accountIsAdmin(k)
    if not (k and ns.db) then return false end
    -- a signed key: the admin is whoever holds its signing seed
    if type(k.pk) == "string" then return mySeed(k) ~= nil end
    if ns.playerGUID ~= nil and k.admin == ns.playerGUID then
        ns.db.adminOf = type(ns.db.adminOf) == "table" and ns.db.adminOf or {}
        ns.db.adminOf[k.org] = k.admin
        return true
    end
    return type(ns.db.adminOf) == "table" and k.admin ~= nil and ns.db.adminOf[k.org] == k.admin
end
Org.AccountIsAdmin = accountIsAdmin

function Org:IsAdmin() return accountIsAdmin(Org:Get()) end

local function techStore()
    if not ns.db then return {} end
    ns.db.techSeeds = type(ns.db.techSeeds) == "table" and ns.db.techSeeds or {}
    return ns.db.techSeeds
end

-- This account's signing seed as the key's Technical Officer, or nil.
local function myTechSeed(k)
    k = k or (ns.db and ns.db.orgKey)
    local tpk = k and techPk(k)
    if not tpk then return nil end
    local h = techStore()[k.org]
    local seed = type(h) == "string" and C.Unhex(h)
    if seed and #seed == 32 and pkOf(seed) == tpk then return seed end
    return nil
end
Org.MyTechSeed = myTechSeed
local function accountIsTech(k) return k ~= nil and not accountIsAdmin(k) and myTechSeed(k) ~= nil end
Org.AccountIsTech = accountIsTech

-- The Technical Officer (this account), and either of the two who run the org.
function Org:IsTech() return accountIsTech(Org:Get()) end
function Org:CanManage() return Org:IsAdmin() or Org:IsTech() end
-- The seed this account signs the org key with: the admin's, else the officer's.
function Org.SignerSeed(k)
    k = k or Org:Get()
    return mySeed(k) or myTechSeed(k)
end

-- The admin's characters by name (key field `an`). The game vouches for the
-- name a message comes from and nothing else, so this list (not a GUID a
-- message claims) is how every client recognizes the org admin.
function Org:AdminNames(k)
    k = k or Org:Get()
    return (k and type(k.an) == "table") and k.an or {}
end

-- exact: only the full name counts. Otherwise a first name alone (as RUIN
-- before 0.9.7 wrote the admin's names) matches too, until the list has that
-- character's full name.
local function inNames(list, name, exact)
    if type(name) ~= "string" or name == "" then return false end
    local n, first = ns.NormalizeName(name), ns.FirstName(name)
    local bare, full = false, false
    for _, a in ipairs(type(list) == "table" and list or {}) do
        if type(a) == "string" then
            if ns.NormalizeName(a) == n then return true end
            if a:find("[%s%-]") then
                if ns.FirstName(a) == first then full = true end
            elseif ns.NormalizeName(a) == first then
                bare = true
            end
        end
    end
    return bare and not full and not exact
end
local function nameListed(name, k, exact) return inNames(Org:AdminNames(k), name, exact) end
Org.NameListed = nameListed

-- The Technical Officer's characters by name (key field tn), while the key
-- names an officer the admin appointed.
function Org:TechNames(k)
    k = k or Org:Get()
    return (k and techPk(k) and type(k.tn) == "table") and k.tn or {}
end
local function techListed(name, k, exact) return inNames(Org:TechNames(k), name, exact) end
Org.TechListed = techListed

-- Is this player the Technical Officer? Their client vouches for each of
-- their characters (like the admin's), so a name taken later counts for nothing.
function Org:IsTechName(name, k)
    k = k or Org:Get()
    if not (k and techListed(name, k)) then return false end
    local n = ns.NormalizeName(name)
    if ns.playerNorm and n == ns.playerNorm then return accountIsTech(k) end
    return Org.TechAttested ~= nil and Org.TechAttested(n, k) or false
end

-- The admin or the Technical Officer, by name.
function Org:RunsOrgName(name, k) return Org:IsAdminName(name, k) or Org:IsTechName(name, k) end

-- With a signed key a listed name counts only while the admin vouches for it:
-- the admin's client signs "this character is mine" for a week at a time
-- (OrgSecure.lua), so whoever later takes a deleted or renamed admin
-- character's name isn't the admin.
function Org:IsAdminName(name, k)
    if not nameListed(name, k) then return false end
    k = k or Org:Get()
    if k and type(k.pk) == "string" then
        local n = ns.NormalizeName(name)
        if ns.playerNorm and n == ns.playerNorm then return accountIsAdmin(k) end
        return Org.Attested ~= nil and Org.Attested(n, k) or false
    end
    return true
end

local function addAdminName(k, name)
    if not (k and name) or nameListed(name, k, true) then return false end
    k.an = type(k.an) == "table" and k.an or {}
    table.insert(k.an, 1, name)
    while #k.an > MAX_ADMIN_NAMES do table.remove(k.an) end
    return true
end

local function addTechName(k, name)
    if not (k and name) or techListed(name, k, true) then return false end
    k.tn = type(k.tn) == "table" and k.tn or {}
    table.insert(k.tn, 1, name)
    while #k.tn > MAX_TECH_NAMES do table.remove(k.tn) end
    return true
end

-- The highest key revision others report (hellos, keys passed on), so the
-- admin's next edit always lands above any copy in circulation.
local revSeen = 0
function Org:NoteRev(rev)
    rev = tonumber(rev)
    local k = Org:Get()
    if not (rev and k) or rev ~= math.floor(rev) then return end
    if rev > k.rev and rev <= k.rev + REV_SEEN_SLACK and rev > revSeen then revSeen = rev end
end

local function nextRev(k)
    return math.max(k.rev, revSeen) + 1
end
Org.NextRev = nextRev

-- Two different signed keys with the same rev (the admin and the Technical
-- Officer editing at the same moment): every client keeps the same one, so
-- the org doesn't split. The admin's beats the officer's; between two from
-- the same signer, the larger signature.
local function sameRevWins(k, cur)
    if not (k and cur and k.org == cur.org and k.rev == cur.rev) then return false end
    if type(k.sig) ~= "string" or type(cur.sig) ~= "string" or k.sig == cur.sig then return false end
    if type(cur.pk) ~= "string" or k.pk ~= cur.pk then return false end
    local kAdmin = (k.spk or k.pk) == k.pk
    local cAdmin = (cur.spk or cur.pk) == cur.pk
    if kAdmin ~= cAdmin then return kAdmin end
    return k.sig > cur.sig
end
Org.SameRevWins = sameRevWins
-- The admin character itself (rather than an alt on the same account).
function Org:IsAdminCharacter() local k = Org:Get(); return k ~= nil and ns.playerGUID ~= nil and k.admin == ns.playerGUID end

function Org:GuildInfo(name)
    local k = Org:Get()
    return k and name and k.guilds[name] or nil
end

function Org:MyGuildInOrg()
    return ns.guildName ~= nil and Org:GuildInfo(ns.guildName) ~= nil
end

function Org:OfficerRank(guildName)
    local g = Org:GuildInfo(guildName or ns.guildName)
    return (g and tonumber(g.o)) or 1
end

function Org:IsOfficerRank(rankIndex, guildName)
    return type(rankIndex) == "number" and rankIndex <= Org:OfficerRank(guildName)
end

function Org:AmOfficer()
    return Org:IsOfficerRank(ns.guildRank)
end

---------------------------------------------------------------------------
-- Validation and encoding
---------------------------------------------------------------------------
local function validChannel(c)
    return type(c) == "table" and type(c.n) == "string" and c.n ~= "" and type(c.p) == "string"
end

local function validKey(k)
    if type(k) ~= "table" or k.v ~= 1 then return false end
    if type(k.org) ~= "string" or k.org == "" then return false end
    if type(k.rev) ~= "number" or type(k.guilds) ~= "table" then return false end
    if k.rev < 1 or k.rev > MAX_REV or k.rev ~= math.floor(k.rev) then return false end
    if k.an ~= nil then
        if type(k.an) ~= "table" or #k.an > MAX_ADMIN_NAMES then return false end
        for _, a in pairs(k.an) do if type(a) ~= "string" or a == "" or #a > 48 then return false end end
    end
    for name, g in pairs(k.guilds) do
        if type(name) ~= "string" or type(g) ~= "table" then return false end
    end
    if not validChannel(k.c) then return false end
    if k.oc ~= nil and not validChannel(k.oc) then return false end
    if k.links ~= nil and type(k.links) ~= "table" then return false end
    if k.ph ~= nil and type(k.ph) ~= "string" then return false end
    if k.bw ~= nil and type(k.bw) ~= "table" then return false end
    if k.xt ~= nil and (type(k.xt) ~= "table" or type(k.xt.f) ~= "string" or type(k.xt.t) ~= "string") then return false end
    if k.ocr ~= nil and type(k.ocr) ~= "number" then return false end
    for _, f in ipairs({ "pk", "spk", "sig", "dkh", "och", "mv", "av" }) do
        if k[f] ~= nil and (type(k[f]) ~= "string" or #k[f] > 200) then return false end
    end
    if k.pk ~= nil and not (#k.pk == 64 and not k.pk:find("[^0-9a-f]")) then return false end
    if k.spk ~= nil and not (#k.spk == 64 and not k.spk:find("[^0-9a-f]")) then return false end
    if k.dkr ~= nil and (type(k.dkr) ~= "number" or k.dkr < 0 or k.dkr ~= math.floor(k.dkr)) then return false end
    if k.xc ~= nil and (type(k.xc) ~= "table" or #k.xc > 6) then return false end
    if k.tc ~= nil and type(k.tc) ~= "table" then return false end
    if k.tn ~= nil then
        if type(k.tn) ~= "table" or #k.tn > MAX_TECH_NAMES then return false end
        for _, a in pairs(k.tn) do if type(a) ~= "string" or a == "" or #a > 48 then return false end end
    end
    if k.rg ~= nil and (type(k.rg) ~= "table" or #k.rg > MAX_REMOVED) then return false end
    if k.at ~= nil and type(k.at) ~= "number" then return false end
    return true
end
Org.ValidKey = validKey

-- Members get neither the officer channel nor the key phrase (officers and
-- the admin hand the phrase out).
local function memberCopy(k)
    local copy = ns.DeepCopy(k)
    copy.oc, copy.ph = nil, nil
    return copy
end

---------------------------------------------------------------------------
-- Key phrases
---------------------------------------------------------------------------
local PHRASE_MIN, PHRASE_MAX = 6, 40

function Org.NormalizePhrase(text)
    text = tostring(text or ""):lower():gsub("%s+", " ")
    return ns.Trim(text)
end

-- Returns the normalized phrase, or nil and why.
function Org.CheckPhrase(text)
    local p = Org.NormalizePhrase(text)
    if #p < PHRASE_MIN then return nil, ("A key phrase needs at least %d characters."):format(PHRASE_MIN) end
    if #p > PHRASE_MAX then return nil, ("A key phrase can be at most %d characters."):format(PHRASE_MAX) end
    if p:find("|", 1, true) then return nil, "A key phrase can't contain the | character." end
    if p:sub(1, #KEY_HEADER):lower() == KEY_HEADER:lower() then return nil, "That looks like a full key, not a phrase." end
    return p
end

-- The org channel a phrase leads to (the same for everyone who types it).
function Org.PhraseChannel(phrase)
    local p = Org.NormalizePhrase(phrase)
    return { n = ("ruin" .. ns.Hash("RUIN channel|" .. p) .. ns.Hash("RUIN name|" .. p):sub(1, 4)):lower(),
             p = (ns.Hash("RUIN pass|" .. p) .. ns.Hash("RUIN word|" .. p)):lower() }
end

function Org:Phrase()
    local k = Org:Get()
    return k and k.ph or nil
end

function Org.Encode(k)
    local body = ns.Base64Encode(ns.Serialize(k))
    return KEY_HEADER .. body .. "." .. ns.Hash(body)
end

-- Returns key, err
function Org.Decode(text)
    if type(text) ~= "string" then return nil, "no text" end
    text = text:gsub("%s+", "")
    if text:sub(1, #KEY_HEADER) ~= KEY_HEADER then return nil, "that is not a RUIN key" end
    local body, sum = text:sub(#KEY_HEADER + 1):match("^(.+)%.(%x+)$")
    if not body then return nil, "the key is incomplete" end
    if ns.Hash(body) ~= sum then return nil, "the key is damaged (checksum mismatch)" end
    local raw = ns.Base64Decode(body)
    if not raw then return nil, "the key is damaged (encoding)" end
    local k, err = ns.Deserialize(raw)
    if err then return nil, "the key contents are invalid" end
    k = ns.SanitizeTree(k)
    if not validKey(k) then return nil, "the key contents are invalid" end
    return k
end

---------------------------------------------------------------------------
-- Applying a key
---------------------------------------------------------------------------
-- source: "import" (user consented), "admin" (from the admin, by name),
-- "guild" (an officer of your guild), "officer" (an officer passing it on),
-- "create", "edit"
function Org:Apply(k, source)
    if not validKey(k) then return false, "invalid key" end
    k = ns.DeepCopy(k)
    local cur = Org:Get()

    -- Signatures first: a client that knows the admin's public key takes only
    -- keys that admin signed (or handed over); a first signed key is checked
    -- against its own public key.
    local signed = false
    local sameOrg = cur and cur.org == k.org
    if sameOrg and type(cur.pk) == "string" and source ~= "create" and source ~= "edit" then
        local ok, why = verifyKey(k, cur.pk, cur)
        if not ok then return false, why end
        signed = true
    elseif type(k.pk) == "string" and source ~= "create" and source ~= "edit" then
        -- the first signed key of an org you're in comes from its admin (or
        -- your guild's officers), never from another guild's officer
        if sameOrg and source == "officer" then return false, "a first signed key comes from the admin" end
        local ok, why = verifyKey(k, nil)
        if not ok then return false, why end
        signed = true
    end
    if k.oc and k.och and ochOf(k.oc) ~= k.och then k.oc = nil end

    if cur then
        if cur.org ~= k.org and source ~= "import" then return false, "belongs to a different org" end
        if cur.org == k.org then
            if k.rev < cur.rev then return false, "older than the key you have" end
            if source ~= "import" then
                -- A new admin comes only from the admin handing it over: the
                -- key from the admin itself, or passed on by an officer with
                -- the hand-over's record (from the admin you know, to the new
                -- one). The admin's own account loses it only by handing it
                -- over itself (Org:TransferAdmin), never by a key from outside.
                local newAdmin = cur.admin ~= nil and k.admin ~= cur.admin
                if signed and type(cur.pk) == "string" then newAdmin = false end   -- the signature chain vouches for it
                if newAdmin then
                    if accountIsAdmin(cur) then return false, "names a different org admin" end
                    local handedOver = type(k.xt) == "table" and k.xt.f == cur.admin and k.xt.t == k.admin
                    if not (source == "admin" or ((source == "officer" or source == "guild") and handedOver)) then
                        return false, "names a different org admin"
                    end
                end
                if k.rev > cur.rev + REV_JUMP then return false, "jumps too far ahead" end
                -- Who counts as the admin changes only when the admin says so
                -- (or, for a key from before admin names, the first time).
                if not signed and source ~= "admin" and not newAdmin and type(cur.an) == "table" then k.an = ns.DeepCopy(cur.an) end
            end
            if k.rev == cur.rev and not (signed and sameRevWins(k, cur)) then
                if k.oc and not cur.oc and (accountIsAdmin(cur) or Org:AmOfficer()) then
                    cur.oc, cur.ocr, cur.ph = k.oc, k.ocr, k.ph or cur.ph
                    ns:Fire("KEY_CHANGED", source)
                    return true
                end
                return false, "same as the key you have"
            end
        end
    end

    -- A key without the officer channel (the member copy): an officer keeps
    -- theirs while it's still the current one (same generation).
    if not k.oc and cur and cur.oc and cur.org == k.org and (k.ocr or 0) == (cur.ocr or 0)
        and (not k.och or ochOf(cur.oc) == k.och) then k.oc = cur.oc end
    -- Only officers of their own guild (or the admin) keep the officer channel.
    if k.oc and not accountIsAdmin(k) and not accountIsTech(k) then
        local g = ns.guildName and k.guilds[ns.guildName]
        local officerRank = (g and tonumber(g.o)) or 1
        if not (type(ns.guildRank) == "number" and ns.guildRank <= officerRank) then
            k.oc = nil
        end
    end

    local claimed = signed and cur and cur.org == k.org and cur.pk ~= k.pk and type(k.xc) == "table"
        and type(k.xc[#k.xc]) == "table" and k.xc[#k.xc].c and k.xc[#k.xc].t == k.pk
    -- our own edit lost a same-rev tie to someone else's
    local lostTie = cur and cur.org == k.org and cur.rev == k.rev and cur.sig ~= k.sig
        and type(cur.sig) == "string" and (function()
            local mine = Org.SignerSeed(cur)
            return mine ~= nil and pkOf(mine) == (cur.spk or cur.pk)
        end)()
    ns.db.orgKey = k
    if lostTie then
        ns:Print("Your change to the org key crossed with another made at the same moment, and theirs was kept. Please make your change again.")
    end
    if claimed then
        local who = type(k.an) == "table" and k.an[1]
        ns:Print(("%s, the Technical Officer, took over the %s org admin: the admin hadn't been on for 30 days."):format(ns.ShortName(who or "?"), k.org))
    end
    if source == "import" and type(ns.db.leftOrgs) == "table" then ns.db.leftOrgs[k.org] = nil end
    if source == "import" and type(ns.db.disbanded) == "table" then ns.db.disbanded[k.org] = nil end
    ns:Fire("KEY_CHANGED", source)
    return true
end

-- Orgs you left, or that were disbanded: their key isn't taken back on its
-- own (an officer of your guild shares it automatically otherwise); only
-- importing it again (a key, a phrase, an offered key you accept) does.
local function refused(org)
    if type(org) ~= "string" then return false end
    return (type(ns.db.leftOrgs) == "table" and ns.db.leftOrgs[org] ~= nil)
        or (type(ns.db.disbanded) == "table" and ns.db.disbanded[org] ~= nil)
end
Org.Refused = refused

function Org:Forget()
    if ns.db then ns.db.orgKey = nil end
    ns:Fire("KEY_CHANGED", "forget")
end

---------------------------------------------------------------------------
-- Admin actions
---------------------------------------------------------------------------
local function newChannel()
    return { n = "ruin" .. C.Token(10), p = C.Token(16) }
end

local function defaultTag(name)
    if #name <= 14 then return name end
    return name:sub(1, 12)
end

-- phrase (optional): the org's key phrase; without one the key is random.
function Org:Create(orgName, phrase)
    if not ns.guildName then return false, "You need to be in a guild to create an org key." end
    if Org:Get() then return false, "You already have an org key. Use /ruin key forget first if you really want a new org." end
    orgName = ns.Trim(orgName or "")
    if orgName == "" then orgName = "RUIN" end
    local ph
    if phrase and ns.Trim(phrase) ~= "" then
        local err
        ph, err = Org.CheckPhrase(phrase)
        if not ph then return false, err end
    end
    local k = {
        v = 1, org = orgName, rev = 1, admin = ns.playerGUID, t = ns.Now(),
        guilds = { [ns.guildName] = { o = 1, tag = defaultTag(ns.guildName) } },
        c = ph and Org.PhraseChannel(ph) or newChannel(), oc = newChannel(), ph = ph,
        an = { ns.playerName },
    }
    -- the admin's signing seed (account-wide), the key's public key, and the
    -- org's first data key
    local seed = C.Random(32)
    seedStore()[orgName] = C.Hex(seed)
    k.pk = pkOf(seed)
    k.och = ochOf(k.oc)
    k.mv, k.av = ns.MIN_SUPPORTED, ns.VERSION
    k.at = ns.Now()
    if Org.NewDataKey then Org.NewDataKey(k) end
    signKey(k, seed)
    ns.db.orgKey = k
    ns.db.recoveryShown = type(ns.db.recoveryShown) == "table" and ns.db.recoveryShown or {}
    ns:Fire("KEY_CHANGED", "create")
    if Org.SendAttestation then Org:SendAttestation(true) end
    return true
end

-- adminOnly: what the Technical Officer may not do.
local function editableKey(adminOnly)
    local k = Org:Get()
    if not k then return nil, "No org key loaded." end
    if Org:IsAdmin() then
        -- the character making the edit counts as the admin from now on
        addAdminName(k, ns.playerName)
        return k
    end
    if not adminOnly and accountIsTech(k) then
        addTechName(k, ns.playerName)
        return k
    end
    if adminOnly and accountIsTech(k) then return nil, "Only the org admin can do that." end
    return nil, "Only the org admin (or the Technical Officer) can change the org key."
end

-- After an admin edit, announce the new key to every guild's officers on the
-- officer channel they are on *now* (it may be about to change), then switch.
-- An edit reaches officers in full (officer channel) and every member online
-- at once (the member copy on the org channel): members used to wait for an
-- officer of their own guild to pass it on, which could take a while or,
-- with no officer online, never happen.
--
-- When the officer channel itself changes, the new one is never sent on the
-- old one: whoever still listens there (an officer since demoted, a removed
-- guild) would hear it. The old channel gets the key without it; the new one
-- goes by whisper to the officers RUIN can vouch for (your guild's roster,
-- other guilds' officers seen lately), minus anyone locked out, and each
-- guild's officers pass it to their own officer-rank guildmates (OKEY).
local function officerMessage(k)
    local m = { k = ns.DeepCopy(k) }
    if Org.DataKeyHex then
        local hex, r = Org:DataKeyHex()
        if hex then m.dk = { r = r, k = hex } end
    end
    return m
end
Org.OfficerMessage = officerMessage

local function deliverOfficerChannel(k, exclude, removedGuild)
    exclude = exclude or {}
    local sent = 0
    for _, o in ipairs(ns.Presence:KnownOfficers()) do
        local n = ns.NormalizeName(o.name)
        local guildOk = not o.guild or (k.guilds[o.guild] and o.guild ~= removedGuild)
        -- online only: an offline officer gets the new key when they log in (guild share, OKEY and
        -- DKREQ); whispering them now only fills chat with "No player named ... is currently playing."
        if guildOk and not exclude[n] and n ~= ns.playerNorm and o.online then
            ns.Comms:Send("ORGKEY", officerMessage(k), "PEER", o.name, ns.Comms.PRIORITY.ALERT)
            sent = sent + 1
            exclude[n] = true
        end
    end
    -- the admin and the Technical Officer, who may not be officers of a guild
    local runners = {}
    for _, a in ipairs(type(k.an) == "table" and k.an or {}) do runners[#runners + 1] = a end
    for _, a in ipairs(Org:TechNames(k)) do runners[#runners + 1] = a end
    for _, a in ipairs(runners) do
        local n = ns.NormalizeName(a)
        if not exclude[n] and n ~= ns.playerNorm and ns.Presence:OrgPeerByName(a) then
            ns.Comms:Send("ORGKEY", officerMessage(k), "PEER", a, ns.Comms.PRIORITY.ALERT)
            sent = sent + 1
            exclude[n] = true
        end
    end
    return sent
end

-- presigned: the key is signed already (a hand-over, a takeover).
local function publishEdit(k, oldOfficerChannel, exclude, removedGuild, presigned)
    k.och = ochOf(k.oc) or k.och
    local seed = not presigned and mySeed(k)
    if seed then
        k.at = ns.Now()          -- the admin was active (the Technical Officer's 30 days count from here)
        pruneRemoved(k)
        -- an appointment signed by the admin before a hand-over: this admin signs it again
        if type(k.tc) == "table" and k.tc.f ~= k.pk and techPk(k) then
            k.tc = { t = k.tc.t, f = k.pk, g = k.tc.g, s = C.Hex(C.Sign(seed, techMessage(k.org, k.tc.t, k.pk))) }
        end
        signKey(k, seed)
    elseif not presigned then
        local ts = myTechSeed(k)
        if ts then signKey(k, ts) end
    end
    if oldOfficerChannel then
        if k.oc and k.oc.n ~= oldOfficerChannel then
            ns.Comms:Send("ORGKEY", { k = memberCopy(k) }, "OFFICERS", oldOfficerChannel, ns.Comms.PRIORITY.ALERT)
            deliverOfficerChannel(k, exclude, removedGuild)
        else
            ns.Comms:Send("ORGKEY", officerMessage(k), "OFFICERS", oldOfficerChannel, ns.Comms.PRIORITY.ALERT)
        end
    end
    ns.Comms:Send("MKEY", { k = memberCopy(k) }, "ORG", nil, ns.Comms.PRIORITY.ALERT)
    ns:Fire("KEY_CHANGED", "edit")
end

-- A new officer channel: the generation number moves on, so a key without
-- the officer channel tells an officer theirs is out of date.
local function newOfficerChannel(k)
    k.oc = newChannel()
    k.ocr = (tonumber(k.ocr) or 0) + 1
    k.och = ochOf(k.oc)
end
Org.PublishEdit = function(k) publishEdit(k, k.oc and k.oc.n) end
Org.MemberCopy = function(k) return memberCopy(k) end

-- The admin's signed record that a guild left the org, so a key the
-- Technical Officer signs later may leave it out (see techAllowed).
local function noteRemoved(k, name)
    local seed = mySeed(k)
    if not (seed and techPk(k)) then return end
    k.rg = type(k.rg) == "table" and k.rg or {}
    for i = #k.rg, 1, -1 do if type(k.rg[i]) == "table" and k.rg[i].n == name then table.remove(k.rg, i) end end
    table.insert(k.rg, { n = name, t = ns.Now(), s = ns.Base64Encode(C.Sign(seed, removedMessage(k.org, name))) })
    pruneRemoved(k)
end

function Org:AddGuild(name, rank, tag)
    local k, err = editableKey()
    if not k then return false, err end
    name = ns.Trim(name or "")
    if name == "" then return false, "Usage: /ruin key addguild <guild>, <officer rank>[, <tag>]" end
    local oldOC = k.oc and k.oc.n
    k.guilds[name] = { o = tonumber(rank) or 1, tag = (tag and tag ~= "") and tag or defaultTag(name) }
    k.rev = nextRev(k)
    publishEdit(k, oldOC)
    return true
end

-- Change a guild's entry: its name (must match the in-game guild name
-- exactly), the lowest rank that counts as officer, and its short tag.
function Org:EditGuild(oldName, newName, rank, tag)
    local k, err = editableKey()
    if not k then return false, err end
    oldName = ns.Trim(oldName or "")
    local g = k.guilds[oldName]
    if not g then return false, "That guild is not in the org key." end
    newName = ns.Trim(newName or oldName)
    if newName == "" then return false, "The guild needs a name." end
    if newName ~= oldName and k.guilds[newName] then return false, "Another guild already has that name." end
    rank = tonumber(rank)
    if rank and (rank < 0 or rank > 9 or rank ~= math.floor(rank)) then return false, "The officer rank is 0 (guild master) to 9." end
    tag = tag and ns.Trim(tag) or nil
    local entry = { o = rank or g.o, tag = (tag and tag ~= "") and tag:sub(1, 14) or g.tag }
    local unchanged = newName == oldName and entry.o == g.o and entry.tag == g.tag
    if unchanged then return true end
    -- a new name drops the old one from the org: only the admin renames
    if newName ~= oldName and not Org:IsAdmin() then return false, "Only the org admin can rename a guild." end
    local oldOC = k.oc and k.oc.n
    k.guilds[oldName] = nil
    k.guilds[newName] = entry
    if newName ~= oldName then noteRemoved(k, oldName) end
    k.rev = nextRev(k)
    publishEdit(k, oldOC)
    return true
end

function Org:GuildNames()
    local k = Org:Get()
    local list = {}
    for name in pairs(k and k.guilds or {}) do list[#list + 1] = name end
    table.sort(list)
    return list
end

function Org:RemoveGuild(name)
    local k, err = editableKey(true)
    if not k then return false, err end
    name = ns.Trim(name or "")
    if not k.guilds[name] then return false, "That guild is not in the org key." end
    local oldOC = k.oc and k.oc.n
    k.guilds[name] = nil
    noteRemoved(k, name)
    k.rev = nextRev(k)
    -- A removed guild still knows the old passwords, so rotate them too.
    -- Honest clients of the removed guild ignore the announcement because
    -- their guild is no longer listed; see README for the limits of this.
    -- With a key phrase the org channel stays the phrase's (the admin
    -- chooses a new phrase to lock them out of it).
    if not k.ph then k.c = newChannel() end
    newOfficerChannel(k)
    if Org.NewDataKey then Org.NewDataKey(k) end
    publishEdit(k, oldOC, nil, name)
    return true
end

-- A new key for everyone: a new key phrase (phrase given) or a random key
-- (phrase nil or ""). The org and officer channels both change; officers
-- online get the new key at once and pass it to their guilds.
function Org:ChooseNewKey(phrase)
    local k, err = editableKey()
    if not k then return false, err end
    local ph
    if phrase and ns.Trim(phrase) ~= "" then
        ph, err = Org.CheckPhrase(phrase)
        if not ph then return false, err end
    end
    local oldOC = k.oc and k.oc.n
    k.c, k.ph = ph and Org.PhraseChannel(ph) or newChannel(), ph
    newOfficerChannel(k)
    if Org.NewDataKey then Org.NewDataKey(k) end
    k.rev = nextRev(k)
    publishEdit(k, oldOC)
    return true
end

function Org:Rotate() return Org:ChooseNewKey(Org:Phrase()) end

-- Lock someone out of the officer channel (an officer demoted, kicked or
-- gone): a new officer channel, delivered to every other officer RUIN can
-- vouch for. `names` are the characters to leave out.
function Org:RotateOfficerChannel(names)
    local k, err = editableKey()
    if not k then return false, err end
    local exclude = {}
    for _, n in ipairs(type(names) == "table" and names or {}) do
        if type(n) == "string" and ns.Trim(n) ~= "" then
            exclude[ns.NormalizeName(ns.Trim(n))] = true
            ns.Presence:ForgetOfficer(ns.Trim(n))
        end
    end
    local oldOC = k.oc and k.oc.n
    newOfficerChannel(k)
    if Org.NewDataKey then Org.NewDataKey(k) end
    k.rev = nextRev(k)
    publishEdit(k, oldOC, exclude)
    return true
end

---------------------------------------------------------------------------
-- Leaving the org (anyone) and disbanding it (the admin)
---------------------------------------------------------------------------
-- Leave: this account drops the key, and won't take it back from your
-- guild's officers until you import it again yourself.
function Org:Leave()
    local k = Org:Get()
    if not k then return false, "You're not in an org." end
    if Org:IsAdmin() then
        return false, "You're the org admin: hand the admin over first (Transfer admin), or disband the org."
    end
    ns.db.leftOrgs = type(ns.db.leftOrgs) == "table" and ns.db.leftOrgs or {}
    ns.db.leftOrgs[k.org] = ns.Now()
    Org:Forget()
    return true, k.org
end

-- Disband: every member's RUIN drops the key. Members online get it at once
-- (org and officer channels); anyone offline hears it later from a member
-- who did (see relayDisband), and their guild's officers stop sharing it.
local function markDisbanded(k)
    ns.db.disbanded = type(ns.db.disbanded) == "table" and ns.db.disbanded or {}
    ns.db.disbanded[k.org] = { admin = k.admin, an = ns.DeepCopy(k.an or {}), t = ns.Now(), pk = k.pk, s = k._dsig }
end

function Org:Disband()
    local k, err = editableKey(true)
    if not k then return false, err end
    local note = { org = k.org, admin = k.admin }
    local seed = mySeed(k)
    if seed then note.s = C.Hex(C.Sign(seed, "RUIND1|" .. k.org .. "|" .. k.pk)); k._dsig = note.s end
    ns.Comms:Send("DISBAND", note, "ORG", nil, ns.Comms.PRIORITY.ALERT)
    if k.oc then ns.Comms:Send("DISBAND", note, "OFFICERS", nil, ns.Comms.PRIORITY.ALERT) end
    markDisbanded(k)
    if type(ns.db.adminOf) == "table" then ns.db.adminOf[k.org] = nil end
    -- leave the channels after the message has gone out
    local org = k.org
    C_Timer.After(3, function()
        local cur = Org:Get()
        if cur and cur.org == org then Org:Forget() end
    end)
    return true, org
end

local relayed = {}       -- name -> time: tell each straggler once in a while
local function relayDisband(org, name)
    if type(name) ~= "string" or name == "" then return end
    local n = ns.NormalizeName(name)
    if relayed[n] and GetTime() < relayed[n] then return end
    relayed[n] = GetTime() + 300
    local rec = ns.db.disbanded and ns.db.disbanded[org]
    if not rec then return end
    ns.Comms:Send("DISBAND", { org = org, admin = rec.admin, relay = 1, s = rec.s }, "PEER", name, ns.Comms.PRIORITY.BULK)
end
Org.RelayDisband = relayDisband

ns.Comms:Register("DISBAND", function(d, sender, scope)
    local k = Org:Get()
    if not (k and type(d) == "table" and d.org == k.org and d.admin == k.admin) then return end
    local fromAdmin = Org:IsAdminName(sender, k)
    if type(k.pk) == "string" then
        -- a signed org ends only with its admin's signature, whoever brings it
        local sig = type(d.s) == "string" and C.Unhex(d.s)
        if not (sig and C.VerifyCached(C.Unhex(k.pk), "RUIND1|" .. k.org .. "|" .. k.pk, sig)) then return end
        if Org:IsAdmin() then return end
        k._dsig = d.s
        markDisbanded(k)
        ns:Print(("The %s org was disbanded by its admin. RUIN dropped the org key; import a new one to join another org."):format(k.org))
        Org:Forget()
        return
    end
    if not fromAdmin then
        -- passed on: from an officer, or someone in your own guild
        if not (d.relay and scope == "PEER") then return end
        local entry = ns.roster[ns.NormalizeName(sender)]
        if not (ns.Presence:IsOfficerName(sender) or entry) then return end
    end
    if Org:IsAdmin() and not fromAdmin then return end      -- the admin's own org only ends by its own hand
    markDisbanded(k)
    ns:Print(("The %s org was disbanded by its admin%s. RUIN dropped the org key; import a new one to join another org.")
        :format(k.org, fromAdmin and (" (" .. ns.ShortName(sender) .. ")") or ""))
    Org:Forget()
end)

---------------------------------------------------------------------------
-- Officers who stop being officers
-- An officer's RUIN watches its own guild's roster. When someone who was at
-- officer rank is demoted, or leaves or is removed from the guild, it tells
-- the admin (on the officer channel), and the admin is asked to lock them out
-- of the officer channel (Org:RotateOfficerChannel).
---------------------------------------------------------------------------
local lostQueue, lostPrompted, lostTimer = {}, {}, false
local function promptLost()
    lostTimer = false
    local names, label = {}, {}
    for n, e in pairs(lostQueue) do
        if not lostPrompted[n] then
            lostPrompted[n] = true
            names[#names + 1] = e.name
            label[#label + 1] = ns.ShortName(e.name) .. (e.guild and (" (" .. e.guild .. ")") or "")
        end
    end
    lostQueue = {}
    if #names == 0 or not Org:CanManage() then return end
    table.sort(label)
    ns.UI:ShowConfirm("Lock out of the officer channel?",
        ("%s %s no longer an officer.\n\nThey still know the officer channel's password. Make a new officer channel and give it to every other officer?")
            :format(table.concat(label, ", "), #names == 1 and "is" or "are"),
        function()
            local ok, err = Org:RotateOfficerChannel(names)
            ns:Print(ok and "New officer channel made; the other officers get it now." or err)
        end)
end
local function noteLost(name, guild)
    local n = ns.NormalizeName(name)
    if lostPrompted[n] then return end
    lostQueue[n] = { name = name, guild = guild }
    if not lostTimer then
        lostTimer = true
        C_Timer.After(8, promptLost)
    end
end
Org.NoteLostOfficer = noteLost

ns:Subscribe("ROSTER_UPDATED", function()
    local k = Org:Get()
    if not (k and ns.guildName and k.guilds[ns.guildName] and (Org:AmOfficer() or Org:CanManage())) then return end
    local roster = ns.roster or {}
    local count, now = 0, {}
    for norm, e in pairs(roster) do
        count = count + 1
        if Org:IsOfficerRank(e.rank) then now[norm] = e.name end
    end
    if count == 0 then return end
    ns.db.guildOfficers = type(ns.db.guildOfficers) == "table" and ns.db.guildOfficers or {}
    local key = k.org .. "/" .. ns.guildName
    local before = ns.db.guildOfficers[key]
    -- a roster much smaller than last time is a partial one: wait for the full one
    if type(before) == "table" and (before._n or 0) > 0 and count < (before._n or 0) * 0.8 then return end
    if type(before) == "table" then
        for norm, name in pairs(before) do
            if norm ~= "_n" and not now[norm] and norm ~= ns.playerNorm then
                if Org:CanManage() then noteLost(name, ns.guildName)
                elseif k.oc then
                    ns.Comms:Send("OCLOST", { n = name, g = ns.guildName }, "OFFICERS", nil, ns.Comms.PRIORITY.ALERT)
                end
            end
        end
    end
    now._n = count
    ns.db.guildOfficers[key] = now
end)

ns.Comms:Register("OCLOST", function(d, sender, scope)
    if scope ~= "OFFICERS" or type(d.n) ~= "string" or not Org:CanManage() then return end
    local k = Org:Get()
    if not (k and type(d.g) == "string" and k.guilds[d.g]) then return end
    noteLost(d.n:sub(1, 48), d.g)
end)

---------------------------------------------------------------------------
-- Handing the org admin over to someone else
--   1. The admin offers it (Settings > Org > Transfer admin, or
--      /ruin key transfer <name>); the other player must be online, with
--      RUIN, in one of the org's guilds.
--   2. They accept (RUIN's own dialog) and answer with their character.
--   3. The admin's client makes the new key: that character is the admin,
--      only their name counts as the admin's, and the key records the
--      hand-over so officers can pass it on. It goes to every officer on
--      the officer channel and to the new admin directly; this account
--      stops being the admin.
---------------------------------------------------------------------------
local OFFER_WAIT = 120
local adminOffer                     -- { name, untilT } while waiting for an answer
local adminOfferSeen = -999

function Org:OfferAdmin(name)
    local k = Org:Get()
    if not k then return false, "No org key loaded." end
    if not Org:IsAdmin() then return false, "Only the org admin can hand the admin over." end
    name = ns.Trim(name or "")
    if name == "" then return false, "Whom should the admin go to? Type their character name." end
    if ns.NormalizeName(name) == ns.NormalizeName(ns.playerName or "") or Org:IsAdminName(name, k) then
        return false, "That character is already the org admin."
    end
    adminOffer = { name = ns.NormalizeName(name), untilT = GetTime() + OFFER_WAIT }
    ns.Comms:Send("ADMINOFFER", { org = k.org, rev = k.rev }, "PEER", name, ns.Comms.PRIORITY.ALERT, { player = true })
    return true
end

function Org:PendingAdminOffer()
    if adminOffer and GetTime() < adminOffer.untilT then return adminOffer.name end
end

-- Makes `name` (character GUID `guid`) the org admin. Called when they accept.
function Org:TransferAdmin(name, guid, newPk)
    local k, err = editableKey(true)
    if not k then return false, err end
    if type(guid) ~= "string" or not guid:find("^Player%-") then return false, "That answer didn't name a character." end
    if guid == k.admin then return false, "That character is already the org admin." end
    local seed = mySeed(k)
    if seed and not (type(newPk) == "string" and #newPk == 64 and not newPk:find("[^0-9a-f]")) then
        return false, "they need a newer RUIN to take over a signed org"
    end
    local oldOC = k.oc and k.oc.n
    local oldAn = ns.DeepCopy(type(k.an) == "table" and k.an or {})
    -- the outgoing admin becomes the Technical Officer, unless the org has
    -- one already (other than the new admin)
    local makeTech = seed ~= nil and (not techPk(k) or (type(k.tc) == "table" and k.tc.g == guid))
    if makeTech then k.tc, k.tn = nil, nil end
    k.xt = { f = k.admin, t = guid }
    k.admin = guid
    k.an = { name }
    k.rg = nil                       -- the removal records are this admin's signatures
    k.rev = nextRev(k)
    if seed then
        k.at = ns.Now()
        if makeTech then
            local ts = C.Random(32)
            techStore()[k.org] = C.Hex(ts)
            local tpk = pkOf(ts)
            k.tc = { t = tpk, f = k.pk, g = ns.playerGUID, s = C.Hex(C.Sign(seed, techMessage(k.org, tpk, k.pk))) }
            k.tn = oldAn
            while #k.tn > MAX_TECH_NAMES do table.remove(k.tn) end
        end
        -- the hand-over: signed by this admin, naming the new admin's public key
        local x = { f = k.pk, t = newPk, r = k.rev }
        x.s = C.Hex(C.Sign(seed, xferMessage(k.org, newPk, k.rev)))
        k.xc = type(k.xc) == "table" and k.xc or {}
        table.insert(k.xc, x)
        while #k.xc > 5 do table.remove(k.xc, 1) end
        k.pk = newPk
        signKey(k, seed)
    end
    if type(ns.db.adminOf) == "table" then ns.db.adminOf[k.org] = nil end
    -- the new admin first (they may not be on the officer channel yet), then every officer
    ns.Comms:Send("ORGKEY", officerMessage(k), "PEER", name, ns.Comms.PRIORITY.ALERT)
    publishEdit(k, oldOC, nil, nil, seed ~= nil)
    adminOffer = nil
    return true, makeTech
end

ns.Comms:Register("ADMINOFFER", function(d, sender, scope)
    if scope ~= "PEER" then return end
    local k = Org:Get()
    if not (k and d.org == k.org and Org:IsAdminName(sender, k)) then return end
    if not Org:MyGuildInOrg() then
        ns:Print(ns.ShortName(sender) .. " offered you the org admin, but your guild isn't in the org.")
        return
    end
    if GetTime() - adminOfferSeen < 10 then return end
    adminOfferSeen = GetTime()
    ns.UI:ShowConfirm("Become the RUIN org admin?",
        ("%s wants to hand the %s org admin over to you.\n\nYou would manage the org key: its guilds, key phrase, links and block words. %s would no longer be the admin.\n\nAccept?")
            :format(ns.ShortName(sender), k.org, ns.ShortName(sender)),
        function()
            -- a signing seed for this account; the old admin names its public key
            local seed = C.Random(32)
            seedStore()[k.org] = C.Hex(seed)
            ns.Comms:Send("ADMINACCEPT", { org = k.org, g = ns.playerGUID, pk = pkOf(seed) }, "PEER", sender, ns.Comms.PRIORITY.ALERT)
            ns:Print("You accepted the org admin. The new key arrives in a moment.")
        end)
end)

ns.Comms:Register("ADMINACCEPT", function(d, sender, scope)
    if scope ~= "PEER" then return end
    local k = Org:Get()
    if not (k and d.org == k.org and Org:IsAdmin()) then return end
    if not (adminOffer and GetTime() < adminOffer.untilT and adminOffer.name == ns.NormalizeName(sender)) then return end
    local ok, res = Org:TransferAdmin(sender, d.g, d.pk)
    if not ok then return ns:Print("Didn't hand the admin over: " .. tostring(res)) end
    ns:Print(ns.ShortName(sender) .. " is now the org admin. Everyone gets the new key from the officers.")
    if res then ns:Print("You are the org's Technical Officer now: you can still help run the org (Settings > Org). The new admin can name someone else.") end
end)

---------------------------------------------------------------------------
-- The Technical Officer
--   * The admin names one (Settings > Org > Technical Officer, or
--     /ruin key tech <name>): they must be online, with RUIN, in one of the
--     org's guilds, and accept. Their account makes a signing seed of its
--     own; the admin signs the appointment into the key. Naming someone else
--     replaces them; the admin can also remove them.
--   * They can do nearly all the admin can (see editableKey); members check
--     every key they sign against what only the admin decides.
--   * If the admin hasn't been active for 30 days (the key's at, which the
--     admin's client keeps fresh), they can take the admin over.
---------------------------------------------------------------------------
local techOffer                      -- { name, untilT } while waiting for an answer
local techOfferSeen = -999

function Org:OfferTech(name)
    local k = Org:Get()
    if not k then return false, "No org key loaded." end
    if not Org:IsAdmin() then return false, "Only the org admin can name the Technical Officer." end
    if not mySeed(k) then return false, "The org key isn't signed yet: log in on the admin's character first." end
    name = ns.Trim(name or "")
    if name == "" then return false, "Who should be the Technical Officer? Type their character name." end
    if ns.NormalizeName(name) == ns.NormalizeName(ns.playerName or "") or Org:IsAdminName(name, k) then
        return false, "The org admin can't also be the Technical Officer."
    end
    techOffer = { name = ns.NormalizeName(name), untilT = GetTime() + OFFER_WAIT }
    ns.Comms:Send("TECHOFFER", { org = k.org, rev = k.rev }, "PEER", name, ns.Comms.PRIORITY.ALERT, { player = true })
    return true
end

function Org:PendingTechOffer()
    if techOffer and GetTime() < techOffer.untilT then return techOffer.name end
end

-- Makes `name` (character GUID `guid`, public key `pk`) the Technical
-- Officer. Called when they accept.
function Org:SetTech(name, guid, pk)
    local k, err = editableKey(true)
    if not k then return false, err end
    local seed = mySeed(k)
    if not seed then return false, "The org key isn't signed yet." end
    if not (type(guid) == "string" and guid:find("^Player%-")) then return false, "That answer didn't name a character." end
    if guid == k.admin then return false, "The org admin can't also be the Technical Officer." end
    if not hex64(pk) then return false, "they need a newer RUIN to be the Technical Officer" end
    k.tc = { t = pk, f = k.pk, g = guid, s = C.Hex(C.Sign(seed, techMessage(k.org, pk, k.pk))) }
    k.tn = { name }
    k.rev = nextRev(k)
    -- them first, with the officer channel (they may not be on it yet)
    ns.Comms:Send("ORGKEY", officerMessage(k), "PEER", name, ns.Comms.PRIORITY.ALERT)
    publishEdit(k, k.oc and k.oc.n)
    techOffer = nil
    return true
end

function Org:RemoveTech()
    local k, err = editableKey(true)
    if not k then return false, err end
    if not k.tc then return false, "The org has no Technical Officer." end
    local who = Org:TechNames(k)[1]
    k.tc, k.tn, k.rg = nil, nil, nil
    k.rev = nextRev(k)
    publishEdit(k, k.oc and k.oc.n)
    return true, who
end

-- When the admin was last active: the key's at, or (a key from before at)
-- when this client first saw this admin's key.
local function adminLastActive(k)
    if tonumber(k.at) then return tonumber(k.at) end
    ns.db.adminKeySeen = type(ns.db.adminKeySeen) == "table" and ns.db.adminKeySeen or {}
    local key = k.org .. "/" .. tostring(k.pk)
    ns.db.adminKeySeen[key] = tonumber(ns.db.adminKeySeen[key]) or ns.Now()
    return ns.db.adminKeySeen[key]
end
Org.AdminLastActive = function(k) k = k or Org:Get(); return k and adminLastActive(k) end

-- Days since the admin was last active, and whether the Technical Officer
-- (this account) can take over now.
function Org:AdminAwayDays()
    local k = Org:Get()
    if not (k and type(k.pk) == "string") then return nil end
    return math.floor((ns.Now() - adminLastActive(k)) / 86400)
end
function Org:CanClaimAdmin()
    local k = Org:Get()
    return k ~= nil and accountIsTech(k) and ns.Now() - adminLastActive(k) >= TECH_CLAIM_AFTER
end

function Org:ClaimAdmin()
    local k = Org:Get()
    local ts = k and myTechSeed(k)
    if not ts or Org:IsAdmin() then return false, "Only the Technical Officer can take over the org admin." end
    local a, w = adminLastActive(k), ns.Now()
    if w - a < TECH_CLAIM_AFTER then
        return false, ("The org admin was last active %d days ago. The Technical Officer can take over after 30."):format(math.floor((w - a) / 86400))
    end
    if not ns.playerGUID then return false, "Try again in a moment." end
    local oldOC = k.oc and k.oc.n
    local tpk = pkOf(ts)
    k.rev = nextRev(k)
    local x = { f = k.pk, t = tpk, r = k.rev, c = 1, a = a, w = w, tc = ns.DeepCopy(k.tc) }
    if k.tc.f ~= k.pk then
        -- appointed by the admin before: bring that admin's hand-over along
        for _, h in ipairs(type(k.xc) == "table" and k.xc or {}) do
            if type(h) == "table" and not h.c and h.f == k.tc.f and h.t == k.pk then x.h = ns.DeepCopy(h) end
        end
    end
    x.s = C.Hex(C.Sign(ts, claimMessage(k.org, tpk, k.rev, a, w)))
    k.xc = type(k.xc) == "table" and k.xc or {}
    table.insert(k.xc, x)
    while #k.xc > 5 do table.remove(k.xc, 1) end
    k.xt = { f = k.admin, t = ns.playerGUID }
    k.admin = ns.playerGUID
    k.an = ns.DeepCopy(type(k.tn) == "table" and k.tn or {})
    addAdminName(k, ns.playerName)
    k.tc, k.tn, k.rg = nil, nil, nil
    k.pk = tpk
    k.at = w
    seedStore()[k.org] = C.Hex(ts)
    techStore()[k.org] = nil
    if type(ns.db.adminOf) == "table" then ns.db.adminOf[k.org] = nil end
    signKey(k, ts)
    publishEdit(k, oldOC, nil, nil, true)
    return true
end

-- Tell the Technical Officer, once a day at login, when the admin has been
-- away long enough to take over (or will be soon).
ns:Subscribe("LOGIN", function()
    C_Timer.After(40, function()
        local k = Org:Get()
        if not (k and accountIsTech(k)) then return end
        local days = Org:AdminAwayDays() or 0
        if days < 23 then return end
        ns.db.techAwayNote = type(ns.db.techAwayNote) == "table" and ns.db.techAwayNote or {}
        local today = date("%Y-%m-%d")
        if ns.db.techAwayNote[k.org] == today then return end
        ns.db.techAwayNote[k.org] = today
        if Org:CanClaimAdmin() then
            ns:Print(("The %s org admin hasn't been on for %d days. As the Technical Officer you can take over the org admin: Settings > Org > Take over admin (or /ruin key claim)."):format(k.org, days))
        else
            ns:Print(("The %s org admin hasn't been on for %d days. After 30 you, the Technical Officer, can take over the org admin."):format(k.org, days))
        end
    end)
end)

ns.Comms:Register("TECHOFFER", function(d, sender, scope)
    if scope ~= "PEER" then return end
    local k = Org:Get()
    if not (k and d.org == k.org and Org:IsAdminName(sender, k)) then return end
    if not Org:MyGuildInOrg() then
        ns:Print(ns.ShortName(sender) .. " asked you to be the org's Technical Officer, but your guild isn't in the org.")
        return
    end
    if GetTime() - techOfferSeen < 10 then return end
    techOfferSeen = GetTime()
    ns.UI:ShowConfirm("Become the RUIN Technical Officer?",
        ("%s wants you to be the %s org's Technical Officer.\n\nYou would help run the org: add guilds, change the key and the officer channel, set links, block words and the minimum version. Only the admin can hand the admin over, remove guilds or disband the org. If the admin is ever away 30 days, you can take the admin over.\n\nAccept?")
            :format(ns.ShortName(sender), k.org),
        function()
            local seed = C.Random(32)
            techStore()[k.org] = C.Hex(seed)
            ns.Comms:Send("TECHACCEPT", { org = k.org, g = ns.playerGUID, pk = pkOf(seed) }, "PEER", sender, ns.Comms.PRIORITY.ALERT)
            ns:Print("You accepted. The new key arrives in a moment.")
        end)
end)

ns.Comms:Register("TECHACCEPT", function(d, sender, scope)
    if scope ~= "PEER" then return end
    local k = Org:Get()
    if not (k and d.org == k.org and Org:IsAdmin()) then return end
    if not (techOffer and GetTime() < techOffer.untilT and techOffer.name == ns.NormalizeName(sender)) then return end
    local ok, err = Org:SetTech(sender, d.g, d.pk)
    if not ok then return ns:Print("Didn't name the Technical Officer: " .. tostring(err)) end
    ns:Print(ns.ShortName(sender) .. " is now the org's Technical Officer.")
    -- older RUIN versions don't take the officer's changes: offer to require this one
    if ns.CompareVersions(Org:MinVersion(), ns.VERSION) < 0 and Org.MinVersionChoices then
        local offered = false
        for _, v in ipairs(Org:MinVersionChoices()) do if v == ns.VERSION then offered = true end end
        if offered then
            ns.UI:ShowConfirm("Require this RUIN version?",
                ("Members on RUIN older than %s ignore changes the Technical Officer makes (yours still reach everyone).\n\nMake %s the org's minimum version? Members on older versions are asked to update."):format(ns.VERSION, ns.VERSION),
                function()
                    local ok2, err2 = Org:SetMinVersion(ns.VERSION)
                    ns:Print(ok2 and ("The org now needs RUIN " .. ns.VERSION .. " or newer.") or err2)
                end)
        end
    end
end)

-- A Technical Officer who was removed or replaced hears it once.
local wasTech
ns:Subscribe("KEY_CHANGED", function()
    local k = Org:Get()
    local now = k ~= nil and accountIsTech(k)
    if wasTech and not now and k and not Org:IsAdmin() then
        ns:Print("You are no longer the org's Technical Officer.")
    elseif now and wasTech == false then
        ns:Print("You are the org's Technical Officer: Settings > Org has the org's settings.")
    end
    wasTech = now
end)

---------------------------------------------------------------------------
-- Community links (Discord, website, streams...) travel inside the org key,
-- so every member gets them the same way they get the key. Old RUIN versions
-- simply carry the extra field along.
---------------------------------------------------------------------------
local MAX_LINKS = 8

function Org:GetLinks()
    local k = Org:Get()
    local out = {}
    if not (k and type(k.links) == "table") then return out end
    for _, l in ipairs(k.links) do
        if #out >= MAX_LINKS then break end
        if type(l) == "table" and type(l.l) == "string" and type(l.u) == "string" and l.l ~= "" and l.u ~= "" then
            out[#out + 1] = { label = l.l:sub(1, 24), url = l.u:sub(1, 160) }
        end
    end
    return out
end

-- "Discord = https://discord.gg/..." one per line.
-- One link per line, written however people write them: "Discord = url",
-- "Discord: url", "Discord - url", "Discord url", or just the address (the
-- name then comes from the site). Returns the list and the lines it couldn't read.
local SITE_NAMES = { discord = "Discord", twitch = "Twitch", youtube = "YouTube", youtu = "YouTube", twitter = "Twitter",
                     x = "X", reddit = "Reddit", patreon = "Patreon", kick = "Kick", tiktok = "TikTok", instagram = "Instagram" }
local function siteName(url)
    local host = url:gsub("^%a+://", ""):gsub("^www%.", ""):match("^([^/%.]+)")
    if not host or host == "" then return "Link" end
    return SITE_NAMES[host:lower()] or (host:sub(1, 1):upper() .. host:sub(2))
end
function Org.ParseLinks(text)
    local list, bad = {}, {}
    for line in tostring(text or ""):gmatch("[^\r\n]+") do
        line = ns.Trim(line)
        if line ~= "" then
            local label, url = line:match("^(.-)%s*=%s*(%S+)$")
            if not url then
                -- the address: the first word that looks like one
                local before, u = line:match("^(.-)(%a+://%S+)$")
                if not u then before, u = line:match("^(.-)(www%.%S+)$") end
                if not u then before, u = line:match("^(.-)(%S+%.%a%a+/?%S*)$") end
                if u then label, url = before, u end
            end
            if url then
                label = ns.Trim((label or ""):gsub("[%s:=|%-]+$", ""))
                if label == "" then label = siteName(url) end
                if #list < MAX_LINKS then list[#list + 1] = { label = label, url = url } end
            else
                bad[#bad + 1] = line
            end
        end
    end
    return list, bad
end

function Org.LinksText()
    local lines = {}
    for _, l in ipairs(Org:GetLinks()) do lines[#lines + 1] = l.label .. " = " .. l.url end
    return table.concat(lines, "\n")
end

function Org:SetLinks(list)
    local k, err = editableKey()
    if not k then return false, err end
    local clean = {}
    for _, l in ipairs(list or {}) do
        local label, url = ns.Trim(l.label or l.l or ""), ns.Trim(l.url or l.u or "")
        if label ~= "" and url ~= "" and #clean < MAX_LINKS then
            clean[#clean + 1] = { l = label:sub(1, 24), u = url:sub(1, 160) }
        end
    end
    k.links = #clean > 0 and clean or nil
    k.rev = nextRev(k)
    publishEdit(k, k.oc and k.oc.n)
    return true
end

-- The org's shared block words (Chat.lua hides lines with them), set by the admin.
function Org:SetBlockWords(list)
    local k, err = editableKey()
    if not k then return false, err end
    k.bw = (type(list) == "table" and #list > 0) and list or nil
    k.rev = nextRev(k)
    publishEdit(k, k.oc and k.oc.n)
    return true
end

-- An updated key from the admin (officer channel or a whisper), or passed on
-- by an officer to someone who was offline during the edit.
-- source: "admin" (from the admin, by name) or "officer"
local function acceptOrgKey(d, sender, source)
    if not validKey(d.k) then return end
    local cur = Org:Get()
    if not cur or cur.org ~= d.k.org then return end
    -- An older key carrying the officer channel that the current key still
    -- names (its hash, och): it arrived after a newer edit (a member copy,
    -- without the channel). Take the channel from it, or this officer is
    -- left off the officer channel until someone changes it again.
    if d.k.rev < cur.rev then
        if d.k.oc and not cur.oc and cur.och and ochOf(d.k.oc) == cur.och
            and (Org:AmOfficer() or accountIsAdmin(cur) or accountIsTech(cur)) then
            cur.oc, cur.ocr = ns.DeepCopy(d.k.oc), cur.ocr or d.k.ocr
            ns:Print("Received the officer channel from " .. ns.ShortName(sender) .. ".")
            ns:Fire("KEY_CHANGED", "officer-part")
        end
        return
    end
    -- the same rev again only to hand an officer the new officer channel (or
    -- a same-rev edit that wins the tie)
    if d.k.rev == cur.rev and not (d.k.oc and not cur.oc) and not sameRevWins(d.k, cur) then
        if type(d.dk) == "table" and Org.SetDataKey then Org:SetDataKey(d.dk.r, d.dk.k) end
        return
    end
    if not ns.guildName or not d.k.guilds[ns.guildName] then
        if not Org:IsAdmin() then
            ns:Print("The org key was updated, but your guild is no longer listed in it.")
            return
        end
    end
    local ok, why = Org:Apply(d.k, source)
    if type(d.dk) == "table" and Org.SetDataKey then Org:SetDataKey(d.dk.r, d.dk.k) end
    if ok then
        ns:Print(("Org key updated to rev %d (from %s)."):format(d.k.rev, ns.ShortName(sender)))
    else
        ns:Debug(("ignored an org key from %s: %s"):format(tostring(sender), tostring(why)))
    end
end

local function nameInList(list, name)
    local n = ns.NormalizeName(name)
    for _, a in ipairs(type(list) == "table" and list or {}) do
        if type(a) == "string" and ns.NormalizeName(a) == n then return true end
    end
    return false
end

-- Is the sender (the name the game reports) the org admin?
local function senderIsAdmin(sender, d, scope)
    local cur = Org:Get()
    if not cur then return false end
    if type(cur.pk) == "string" then return Org:IsAdminName(sender, cur) end
    if type(cur.an) == "table" then return Org:IsAdminName(sender, cur) end
    -- A key from before admin names (RUIN 0.4.4 and older): the game may know
    -- the admin character's name from its GUID; if not, a key on the officer
    -- channel, where only officers can talk, that keeps the admin and names
    -- its sender among the admin's characters is taken as the admin's.
    if cur.admin and GetPlayerInfoByGUID then
        local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, cur.admin)
        if ok and type(name) == "string" and name ~= "" then
            return ns.NormalizeName(name) == ns.NormalizeName(sender)
        end
    end
    return scope == "OFFICERS" and type(d.k) == "table" and d.k.admin == cur.admin and nameInList(d.k.an, sender)
end
Org.SenderIsAdmin = function(sender) return senderIsAdmin(sender, {}, "PEER") end

ns.Comms:Register("ORGKEY", function(d, sender, scope)
    if (scope ~= "OFFICERS" and scope ~= "PEER") or type(d.k) ~= "table" then return end
    local cur = Org:Get()
    if cur and type(cur.pk) == "string" and cur.org == d.k.org then
        -- a signed org: the signature decides, whoever passes the key on
        if type(d.k.rev) == "number" then Org:NoteRev(d.k.rev) end
        acceptOrgKey(d, sender, "signed")
        return
    end
    if senderIsAdmin(sender, d, scope) then
        acceptOrgKey(d, sender, "admin")
    elseif ns.Presence:IsOfficerName(sender) then
        if type(d.k.rev) == "number" then Org:NoteRev(d.k.rev) end
        -- an officer can pass the key on; Apply keeps the admin as it is
        acceptOrgKey(d, sender, "officer")
    else
        ns:Debug("ignored an org key from " .. tostring(sender) .. " (not the admin or an officer)")
    end
end)

-- The member copy of an edit, from the admin on the org channel. It has no
-- officer channel: an officer keeps theirs (a new one comes in full on the
-- officer channel).
ns.Comms:Register("MKEY", function(d, sender, scope)
    if scope ~= "ORG" or type(d.k) ~= "table" or not validKey(d.k) then return end
    if ns.OrgSecure and ns.OrgSecure.NoteMemberKey then ns.OrgSecure.NoteMemberKey() end
    local cur = Org:Get()
    if cur and type(cur.pk) == "string" and cur.org == d.k.org then
        if d.k.rev < cur.rev or (d.k.rev == cur.rev and not sameRevWins(d.k, cur)) then return end
        acceptOrgKey(d, sender, "signed")
        return
    end
    if not senderIsAdmin(sender, d, scope) then return end
    if not cur or cur.org ~= d.k.org or d.k.rev <= cur.rev then return end
    acceptOrgKey(d, sender, "admin")
end)

-- Keys made before admin names: the admin's characters add themselves the
-- first time they log in with this version (and any alt the first time it
-- logs in), so every client can tell the admin by name.
ns:Subscribe("LOGIN", function()
    C_Timer.After(20, function()
        local k = Org:Get()
        if not (k and Org:IsAdmin() and ns.playerName) or nameListed(ns.playerName, k, true) then return end
        local oldOC = k.oc and k.oc.n
        addAdminName(k, ns.playerName)
        k.rev = nextRev(k)
        if mySeed(k) then
            publishEdit(k, oldOC)
            return
        end
        if oldOC then
            ns.Comms:Send("ORGKEY", { k = ns.DeepCopy(k) }, "OFFICERS", oldOC, ns.Comms.PRIORITY.ALERT)
        end
        ns:Fire("KEY_CHANGED", "edit")
    end)
end)

-- The Technical Officer's characters add themselves the first time they log
-- in, so every client can tell them by name.
ns:Subscribe("LOGIN", function()
    C_Timer.After(22, function()
        local k = Org:Get()
        if not (k and ns.playerName and accountIsTech(k)) or techListed(ns.playerName, k, true) then return end
        addTechName(k, ns.playerName)
        k.rev = nextRev(k)
        publishEdit(k, k.oc and k.oc.n)
    end)
end)

-- Called by Presence for each OHELLO on the org channel: if an officer of
-- another guild is behind on the key (they were offline during an edit that
-- kept the same channels), whisper them the current one.
local orgCatchUpCooldown = {}
function Org:OnOrgPeer(peer)
    local k = Org:Get()
    if not (k and k.oc and (Org:AmOfficer() or Org:CanManage())) then return end
    if peer.o ~= 1 or (peer.kr or 0) >= k.rev or peer.guild == ns.guildName then return end
    local norm = ns.NormalizeName(peer.name)
    if orgCatchUpCooldown[norm] and GetTime() < orgCatchUpCooldown[norm] then return end
    orgCatchUpCooldown[norm] = GetTime() + 300
    C_Timer.After(2 + math.random() * 8, function()
        local cur = Org:Get()
        if cur and peer.kr < cur.rev then
            ns.Comms:Send("ORGKEY", officerMessage(cur), "PEER", peer.name, ns.Comms.PRIORITY.BULK)
        end
    end)
end

---------------------------------------------------------------------------
-- Channels follow the key
---------------------------------------------------------------------------
local joining      -- { n, p, phrase, untilT } while joining by key phrase

function Org:ApplyChannels()
    if not ns.loggedIn then return end
    local k = Org:Get()
    if joining and GetTime() < joining.untilT and not (k and k.c.n == joining.n) then
        ns.Comms:SetChannel("ORG", joining.n, joining.p)
        ns.Comms:SetChannel("OFFICERS", nil)
        return
    end
    -- the admin stays connected on every character of the account, so the
    -- org can be run from an alt in another guild
    local admin = Org:IsAdmin()
    -- RUIN older than the org's minimum version doesn't connect (OrgSecure)
    if k and not admin and Org.TooOld and Org:TooOld() then k = nil end
    if k and (Org:MyGuildInOrg() or admin) then
        ns.Comms:SetChannel("ORG", k.c.n, k.c.p)
        if k.oc and (Org:AmOfficer() or admin) then
            ns.Comms:SetChannel("OFFICERS", k.oc.n, k.oc.p)
        else
            ns.Comms:SetChannel("OFFICERS", nil)
        end
    else
        ns.Comms:SetChannel("ORG", nil)
        ns.Comms:SetChannel("OFFICERS", nil)
    end
end

ns:Subscribe("KEY_CHANGED", function() Org:ApplyChannels() end)
ns:Subscribe("GUILD_CHANGED", function() Org:ApplyChannels() end)
ns:Subscribe("LOGIN", function() C_Timer.After(3, function() Org:ApplyChannels() end) end)

---------------------------------------------------------------------------
-- Sharing inside a guild
---------------------------------------------------------------------------
local function scheduleGuildShare()
    if guildSharePending then return end
    guildSharePending = true
    -- shared in the last 30 s: wait until then (a late joiner asking right
    -- after a share used to be dropped until their next hello)
    -- members (a signed key: the signature vouches for it) wait a little
    -- longer, so an officer online answers first
    local wait = math.max(0, guildShareSuppressedUntil - GetTime())
    local officer = Org:AmOfficer()
    C_Timer.After(wait + (officer and 2 or 12) + math.random() * 6, function()
        guildSharePending = false
        local k = Org:Get()
        if not k then return end
        if GetTime() < guildShareSuppressedUntil then return end   -- someone else shared meanwhile
        if not (Org:MyGuildInOrg() and (Org:AmOfficer() or type(k.pk) == "string")) then return end
        ns.Comms:Send("KEY", { k = memberCopy(k) }, "GUILD", nil, ns.Comms.PRIORITY.NORMAL)   -- before any BULK: who logs in briefly still hands it on
        guildShareSuppressedUntil = GetTime() + 30
    end)
end

local function scheduleOfficerShare(name, tries)
    local norm = ns.NormalizeName(name)
    if not tries and officerShareCooldown[norm] and GetTime() < officerShareCooldown[norm] then return end
    officerShareCooldown[norm] = GetTime() + 120
    C_Timer.After(1 + math.random() * 3, function()
        local k = Org:Get()
        if not (k and k.oc and Org:AmOfficer()) then return end
        local entry = ns.roster[norm]
        if not entry then
            -- someone new to the guild isn't in our roster yet: refresh it and
            -- look again (the roster is asked for at most every 15 seconds)
            if (tries or 0) < 3 then
                ns:RequestRoster()
                C_Timer.After(16, function() scheduleOfficerShare(name, (tries or 0) + 1) end)
            end
            return
        end
        if not Org:IsOfficerRank(entry.rank) then return end
        ns.Comms:Send("OKEY", { org = k.org, rev = k.rev, oc = k.oc }, "PEER", name, ns.Comms.PRIORITY.BULK)
    end)
end

-- A guildmate who runs RUIN but never got the org key can't hear the org at
-- all. Their RUIN takes a first key by itself only from the guild master or
-- rank 1, who may not be on for days: so they're offered it instead, in a
-- window where they say yes or no (every RUIN version shows it). Once in
-- three days at most, by the admin or one member with the key.
local OFFER_AFTER, OFFER_AGAIN = 25, 3 * 86400
local offering = {}
local function offerKey(peer)
    local k, norm = Org:Get(), ns.NormalizeName(peer.name)
    if type(k.pk) ~= "string" or offering[norm] or not (Org:IsAdmin() or ns.Presence:IsRosterSender()) then return end
    if ns.OrgSecure and not ns.OrgSecure.VersionOk(peer.v) then return end
    ns.db.keyOffers = type(ns.db.keyOffers) == "table" and ns.db.keyOffers or {}
    local offers = ns.db.keyOffers
    if offers[norm] and ns.Now() - offers[norm] < OFFER_AGAIN then return end
    offering[norm] = true
    -- an officer whose key they take by themselves goes first
    C_Timer.After(OFFER_AFTER + math.random() * 10, function()
        offering[norm] = nil
        local cur = Org:Get()
        if not (cur and Org:MyGuildInOrg()) or (peer.kr or 0) > 0 or (peer.org or "") ~= "" then return end
        if not ns.roster[norm] then return end                 -- guildmates only
        local t = ns.Now()
        for n, at in pairs(offers) do if t - at >= OFFER_AGAIN then offers[n] = nil end end
        offers[norm] = t
        local m = { k = memberCopy(cur) }
        if (Org:CanManage() or Org:AmOfficer()) and Org.DataKeyHex then
            local hex, r = Org:DataKeyHex()
            if hex then m.dk = { r = r, k = hex } end
        end
        ns.Comms:Send("FULLKEY", m, "PEER", peer.name, ns.Comms.PRIORITY.NORMAL)
    end)
end

-- Called by Presence whenever a guildmate's HELLO arrives.
function Org:OnPeerKeyState(peer)
    if type(peer.org) == "string" and peer.org ~= "" and ns.db and type(ns.db.disbanded) == "table" and ns.db.disbanded[peer.org] then
        relayDisband(peer.org, peer.name)
    end
    local k = Org:Get()
    if not k or not Org:MyGuildInOrg() then return end
    if peer.org and peer.org ~= "" and peer.org ~= k.org then return end
    if (peer.kr or 0) == 0 and (peer.org or "") == "" then offerKey(peer) end
    -- a guildmate behind on the key (offline during an edit or a new data
    -- key): officers share it, and so does anyone holding a signed key
    if (peer.kr or 0) < k.rev and peer.org == k.org and (Org:AmOfficer() or type(k.pk) == "string") then
        scheduleGuildShare()
        return
    end
    if not Org:AmOfficer() then return end
    if (peer.kr or 0) < k.rev then
        scheduleGuildShare()
    elseif peer.o == 1 and peer.ko ~= 1 and k.oc and peer.kr == k.rev then
        scheduleOfficerShare(peer.name)
    end
end

-- An officer whose key just changed (created, edited, accepted, updated)
-- shares it with the guild right away instead of waiting for HELLOs.
ns:Subscribe("KEY_CHANGED", function(source)
    if source == "guild" or source == "forget" or source == "officer-part" then return end
    if Org:Get() and Org:MyGuildInOrg() and Org:AmOfficer() then scheduleGuildShare() end
end)

ns.Comms:Register("KEY", function(d, sender, scope)
    if scope ~= "GUILD" or not validKey(d.k) then return end
    if refused(d.k.org) then
        -- tell an officer still sharing a disbanded org's key
        if ns.db.disbanded and ns.db.disbanded[d.k.org] then relayDisband(d.k.org, sender) end
        return
    end
    local cur = Org:Get()
    if cur and cur.org == d.k.org and d.k.rev <= cur.rev and not sameRevWins(d.k, cur) then
        guildShareSuppressedUntil = GetTime() + 30   -- someone else already shared
        return
    end
    if not ns.guildName or not d.k.guilds[ns.guildName] then return end

    -- Only accept from someone at or above the officer rank we already trust.
    local entry = ns.roster[ns.NormalizeName(sender)]
    if not entry then
        ns:RequestRoster()
        return
    end
    local trustedRank = (cur and cur.org == d.k.org and Org:OfficerRank()) or 1
    -- a newer key of a signed org you're in: the signature decides (Apply
    -- checks it), so any guildmate may pass it on
    local signedUpdate = cur and cur.org == d.k.org and type(cur.pk) == "string"
    if not signedUpdate and (type(entry.rank) ~= "number" or entry.rank > trustedRank) then
        ns:Debug("ignored an org key from non-officer " .. tostring(sender))
        return
    end

    local k = memberCopy(d.k)
    if cur and cur.org == k.org and cur.oc then k.oc = nil end
    local ok = Org:Apply(k, "guild")
    if ok then
        ns:Print(("Received the %s org key (rev %d) from %s."):format(k.org, k.rev, ns.ShortName(sender)))
    end
end)

ns.Comms:Register("OKEY", function(d, sender, scope)
    if scope ~= "PEER" or not validChannel(d.oc) then return end
    local cur = Org:Get()
    if not cur or cur.org ~= d.org or cur.rev ~= d.rev or cur.oc then return end
    if not Org:AmOfficer() then return end
    local entry = ns.roster[ns.NormalizeName(sender)]
    if not (entry and Org:IsOfficerRank(entry.rank)) then return end
    if cur.och and ochOf(d.oc) ~= cur.och then return end
    cur.oc = ns.DeepCopy(d.oc)
    ns:Print("Received the officer channel from " .. ns.ShortName(sender) .. ".")
    ns:Fire("KEY_CHANGED", "officer-part")
end)

---------------------------------------------------------------------------
-- Offering the full key to another guild's leader
---------------------------------------------------------------------------
function Org:SendFullKey(target)
    local k = Org:Get()
    if not k then return false, "No org key loaded." end
    if not (Org:CanManage() or (k.oc and Org:AmOfficer())) then
        return false, "Only the org admin or an officer with the officer channel can send the full key."
    end
    target = ns.Trim(target or "")
    if target == "" then return false, "No target." end
    -- only the admin hands out the officer channel and key phrase this way
    -- (to a new guild's leader); an officer's offer is the member key, and
    -- their guild's officers pass the officer channel on once they're in
    local send = Org:CanManage() and k or memberCopy(k)
    local m = { k = send }
    -- the admin's offer to a new guild's leader carries the data key too
    if Org:CanManage() and Org.DataKeyHex then
        local hex, r = Org:DataKeyHex()
        if hex then m.dk = { r = r, k = hex } end
    end
    ns.Comms:Send("FULLKEY", m, "PEER", target, ns.Comms.PRIORITY.ALERT, { player = true })
    return true
end

-- The offer uses RUIN's own dialog, not Blizzard's StaticPopup system, so
-- nothing RUIN does can taint popups Blizzard shows later.

function Org:AcceptOffered(k, dk)
    if not validKey(k) then return end
    local ok, err = Org:Apply(k, "import")
    if ok and type(dk) == "table" and Org.SetDataKey then Org:SetDataKey(dk.r, dk.k) end
    if not ok then
        ns:Print("Did not apply the key: " .. tostring(err) .. ".")
        return
    end
    ns:Print(("Org key for %s (rev %d) accepted."):format(k.org, k.rev))
    if not Org:MyGuildInOrg() then
        ns:Print("Your guild is not listed in this key yet. Ask the org admin to add it with /ruin key addguild.")
    end
end

ns.Comms:Register("FULLKEY", function(d, sender, scope)
    if scope ~= "PEER" or not validKey(d.k) then return end
    local cur = Org:Get()
    -- With a key already, only the org admin or a verified officer may offer
    -- one (nobody talks you into swapping orgs); without one, anyone may.
    if cur and not (Org:IsAdminName(sender) or ns.Presence:IsOfficerName(sender)) then return end
    if cur and cur.org == d.k.org and d.k.rev <= cur.rev and (cur.oc or not d.k.oc) then return end
    if GetTime() - lastOfferPopup < 30 then return end
    lastOfferPopup = GetTime()
    local offered, offeredDk = d.k, d.dk
    ns.UI:ShowConfirm("RUIN org key offered",
        ("%s is offering you the RUIN org key for \"%s\".\n\nAccept it? Your guild's members will receive it from you automatically.")
            :format(ns.ShortName(sender), offered.org),
        function() Org:AcceptOffered(offered, offeredDk) end)
end)

---------------------------------------------------------------------------
-- Joining with a key phrase: join the phrase's channel, ask for the key,
-- and take the first member key whose org channel is that channel.
---------------------------------------------------------------------------
local JOIN_WAIT = 90
local lastKeyAnswerSeen = -999
local joinTicker

local function stopJoining(msg)
    joining = nil
    if joinTicker then joinTicker:Cancel(); joinTicker = nil end
    if msg then ns:Print(msg) end
    Org:ApplyChannels()
    ns:Fire("KEY_JOIN_CHANGED")
end

function Org:IsJoining() return joining ~= nil end

function Org:JoinWithPhrase(text)
    local ph, err = Org.CheckPhrase(text)
    if not ph then return false, err end
    if not ns.loggedIn then return false, "Log in first." end
    local ch = Org.PhraseChannel(ph)
    local k = Org:Get()
    if k and k.c.n == ch.n then return false, "You already have this org's key." end
    joining = { n = ch.n, p = ch.p, phrase = ph, untilT = GetTime() + JOIN_WAIT }
    Org:ApplyChannels()
    local asked = -999
    if joinTicker then joinTicker:Cancel() end
    joinTicker = C_Timer.NewTicker(3, function()
        if not joining then return end
        if GetTime() >= joining.untilT then
            stopJoining("No RUIN member answered on that key phrase. Check the phrase, or try again when someone from the org is online.")
            return
        end
        if ns.Comms:IsJoined("ORG") and GetTime() - asked >= 15 then
            asked = GetTime()
            ns.Comms:Send("KEYREQ", { gu = ns.guildName, v = ns.VERSION }, "ORG", nil, ns.Comms.PRIORITY.ALERT)
        end
    end)
    ns:Fire("KEY_JOIN_CHANGED")
    return true
end

-- A member on the org channel hands over the member key.
ns.Comms:Register("KEYREQ", function(d, sender, scope)
    if scope ~= "ORG" or joining then return end
    local k = Org:Get()
    if not (k and (Org:MyGuildInOrg() or Org:IsAdmin())) then return end
    -- RUIN older than the org's minimum version gets no key
    if ns.OrgSecure and not ns.OrgSecure.VersionOk(d.v) then return end
    C_Timer.After(1 + math.random() * 4, function()
        if GetTime() - lastKeyAnswerSeen < 10 then return end    -- someone else answered
        local cur = Org:Get()
        if not cur then return end
        lastKeyAnswerSeen = GetTime()
        ns.Comms:Send("PKEY", { k = memberCopy(cur) }, "ORG", nil, ns.Comms.PRIORITY.ALERT)
    end)
end)

ns.Comms:Register("PKEY", function(d, sender, scope)
    if scope ~= "ORG" then return end
    lastKeyAnswerSeen = GetTime()
    if not joining or not validKey(d.k) then return end
    if type(ns.db.disbanded) == "table" and ns.db.disbanded[d.k.org] and d.k.admin == ns.db.disbanded[d.k.org].admin then return end
    if d.k.c.n ~= joining.n or d.k.c.p ~= joining.p then return end
    local k = memberCopy(d.k)
    local ok, why = Org:Apply(k, "import")
    if not ok and why ~= "same as the key you have" then
        stopJoining("Did not apply the key: " .. tostring(why) .. ".")
        return
    end
    local msg = ("Joined the %s org with its key phrase (from %s)."):format(k.org, ns.ShortName(sender))
    if not ns.guildName then
        msg = msg .. " You are not in a guild: RUIN connects members of the org's guilds."
    elseif not Org:MyGuildInOrg() then
        msg = msg .. (" Your guild, %s, is not in the org yet: ask the org admin to add it (Settings > Org > Add guild)."):format(ns.guildName)
    end
    stopJoining(msg)
end)
