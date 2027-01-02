-- RUIN Core: public API for suite modules
--
-- A module (RUIN_Codex, RUIN_Muster, ...) declares
--   ## Dependencies: RUIN_Core
-- and then:
--
--   local M = RUIN_API:RegisterModule("Codex", { version = "0.1.0" })
--   function M:OnEnable()
--       self:Listen("DROP", "OnDrop")                -- handler by method name
--       self:AddTab("Codex", function(panel) ... end)
--   end
--   function M:OnDrop(data, sender, scope) ... end
--   M:Send("DROP", { item = 12345 }, "ORG")
--
-- Scopes: "GUILD", "ORG", "OFFICERS", "PEER" (pass a character name as target).
-- Message kinds are namespaced automatically ("Codex:DROP").
local ADDON, ns = ...

local API = {}
RUIN_API = API
API.version = ns.VERSION
API.protocol = ns.PROTOCOL
API.apiLevel = 16              -- modules check this to know which API they can use
API.PRIORITY = ns.Comms.PRIORITY
API.Widgets = ns.Widgets      -- shared widget kit (Button, Check, EditBox, Cycle, List, SubTabs, HudFrame, Toast,
                              -- from level 4 Pill, TagText, Progress, Skin, PALETTE, MARKERS, and from
                              -- level 6 page colors (SchemeOf), MarkChoice, Popover and EditBox placeholders,
                              -- from level 8 Dropdown, WhenPicker and WhenText)
API.InTransition = function() return ns.loading == true end   -- a loading screen is up, or just ended (level 15)
API.client = ns.CLIENT        -- "forever" or "retail" (level 4)
API.Items = ns.Items          -- item names and qualities that survive a cold cache (level 9)
API.Brand = ns.Brand          -- the RUIN emblem: EMBLEM, TALL, ICON textures and Draw(parent, height, kind) (level 13)
API.Map = ns.Map              -- positions, distances, and pins on the world map and minimap (level 3)

local modules, ordered = {}, {}

local Module = {}
Module.__index = Module

-- opts: { player = true } for a whisper the player chose to send (see Comms:Send)
function Module:Send(kind, data, scope, target, priority, opts)
    return ns.Comms:Send(self.name .. ":" .. kind, data, scope, target, priority, opts)
end

-- Who may reach a module at all (level 12). Messages on the org, officer and
-- guild channels come from members (the game checks the channel); a whisper
-- can come from anyone on the realm, so it reaches a module only from someone
-- RUIN knows as a member: seen on the org channel, or in your guild's roster.
-- A handler that should hear outsiders passes { anyone = true } to Listen.
local function isMember(name)
    if type(name) ~= "string" or name == "" then return false end
    if ns.roster and ns.roster[ns.NormalizeName(name)] then return true end
    return ns.Presence:IsOrgPeer(name)
end

local function deliverable(sender, scope, opts)
    if scope == "ORG" or scope == "OFFICERS" or scope == "GUILD" then return true end
    if scope == "PEER" then return (opts and opts.anyone) or isMember(sender) end
    -- the party: Comms already let it through only from someone in your group
    if scope == "PARTY" then return (opts and opts.anyone) or isMember(sender) or (ns.PartyPlan and ns.PartyPlan:InGroup(sender)) or false end
    return false
end

local function listen(mod, fullKind, handler, opts)
    ns.Comms:Register(fullKind, function(data, sender, scope)
        if not deliverable(sender, scope, opts) then return end
        if opts and opts.scopes and not opts.scopes[scope] then return end
        local fn = type(handler) == "string" and mod[handler] or handler
        if fn then fn(mod, data, sender, scope) end
    end)
end

-- opts (level 12): { anyone = true } also hears whispers from non-members;
-- { scopes = { ORG = true, ... } } hears only those scopes.
function Module:Listen(kind, handler, opts)
    listen(self, self.name .. ":" .. kind, handler, opts)
end

-- Listen for a message kind under its full name, e.g. "Intel:SPOT" (level 5).
-- Lets a module keep understanding messages from a retired addon's old versions.
function Module:ListenRaw(fullKind, handler, opts)
    listen(self, fullKind, handler, opts)
end

-- Send under a full kind name, e.g. "Muster:TIMER" (level 11). Lets a module
-- take over a feature from another and keep talking to that one's old versions.
function Module:SendRaw(fullKind, data, scope, target, priority, opts)
    return ns.Comms:Send(fullKind, data, scope, target, priority, opts)
end

-- opts (level 4): { order = n, label = "Tab text" }; by default the tab's
-- label and place come from the module's theme.
function Module:AddTab(title, builder, opts)
    self.tabTitle = title
    return ns.UI:AddTab(title, builder, self, opts)
end

-- Open the RUIN window on this module's page.
function Module:OpenTab()
    return ns.UI:OpenTab(self.tabTitle or self.name)
end

-- Module events, for other modules to react to (level 3). Another module
-- listens with RUIN_API:Subscribe("Muster:SPOT", fn); nothing is sent over
-- the network, so modules work alone and integrate when both are installed.
function Module:Publish(event, ...)
    ns:Fire(self.name .. ":" .. event, ...)
end

-- The module's name in its page color, for chat lines and alerts.
local function tag(mod)
    if not mod.tagText then
        local t = ns.ThemeFor and ns.ThemeFor(mod.name, mod)
        local c = t and t.color or { 0.67, 0.67, 0.67 }
        -- lift dark colors a little so they stay readable on chat backgrounds
        local r, g, b = math.min(1, c[1] + 0.15), math.min(1, c[2] + 0.15), math.min(1, c[3] + 0.15)
        mod.tagText = ("|cff%02x%02x%02x%s:|r "):format(r * 255, g * 255, b * 255, (t and t.tab) or mod.name)
    end
    return mod.tagText
end

function Module:Print(msg)
    ns:Print(tag(self) .. tostring(msg))
end

function Module:Toast(msg, opts)
    ns.Widgets.Toast(tag(self) .. tostring(msg), opts)
end

-- Core callbacks (KEY_CHANGED, PEERS_CHANGED, ...)
function Module:On(eventName, fn)
    if ns.handlerOwner and type(fn) == "function" then ns.handlerOwner[fn] = self.name end
    ns:Subscribe(eventName, fn)
end

-- Game events, with errors reported instead of breaking other handlers.
function Module:RegisterEvent(event, fn)
    local mod = self
    local h = function(_, ...) fn(mod, ...) end
    if ns.handlerOwner then ns.handlerOwner[h] = mod.name end
    return ns:RegisterEvent(event, h)
end

local function enable(m)
    if m.enabled then return end
    m.enabled = true
    if m.OnEnable then
        local ok, err = pcall(m.OnEnable, m)
        if not ok then ns.ReportError(err) end
    end
end

function API:RegisterModule(name, info)
    assert(type(name) == "string" and name:match("^%w+$"), "RUIN module names must be letters and digits")
    if modules[name] then return modules[name] end
    local m = setmetatable({ name = name, info = info or {} }, Module)
    modules[name] = m
    ordered[#ordered + 1] = m
    -- OnEnable is usually defined right after this call returns, so defer.
    if ns.loggedIn then C_Timer.After(0, function() enable(m) end) end
    return m
end

ns:Subscribe("LOGIN", function()
    -- the game frames' looks first, so modules find them ready (Customize.lua)
    if ns.Customize then
        local ok, err = pcall(ns.Customize.Init)
        if not ok then ns.ReportError(err) end
    end
    for _, m in ipairs(ordered) do enable(m) end
end)

---------------------------------------------------------------------------
-- Read-only views for modules
---------------------------------------------------------------------------
-- Another installed module, or nil. Lets modules integrate when both are
-- present (e.g. Muster offering open slots to Finder) without depending on each other.
function API:GetModule(name) return modules[name] end

function API:GetModules()
    local list = {}
    for _, m in ipairs(ordered) do
        list[#list + 1] = { name = m.name, version = m.info.version, enabled = m.enabled }
    end
    return list
end

-- Org summary without channel passwords.
function API:GetOrg()
    local k = ns.Org:Get()
    if not k then return nil end
    local guilds = {}
    for name, g in pairs(k.guilds) do
        guilds[#guilds + 1] = { name = name, tag = g.tag, officerRank = g.o }
    end
    table.sort(guilds, function(a, b) return a.name < b.name end)
    return { name = k.org, rev = k.rev, guilds = guilds, myGuild = ns.guildName,
             inOrg = ns.Org:MyGuildInOrg(), isOfficer = ns.Org:AmOfficer(), isAdmin = ns.Org:IsAdmin(), isTech = ns.Org:IsTech() }
end

function API:IsOfficer() return ns.Org:AmOfficer() end
-- Level 10: can you create events (RUIN Muster)? Officers always; other ranks
-- when their guild's officers allow it (Settings > Org > Guild settings).
function API:CanCreateEvents() return ns.Guild:CanCreateEvents() end
function API:GetEventRank() return ns.Guild:EventRank() end
-- Is another player an officer (level 7)? Guildmates are checked against the
-- guild roster; members of other RUIN guilds by what their RUIN reports.
function API:IsOfficerName(name) return ns.Presence:IsOfficerName(name) end

-- RUIN's own dialogs (level 3), so modules don't need Blizzard popups.
-- ShowText: a box to copy from or paste into; onAccept(text) runs on OK.
function API:ShowText(title, hint, text, onAccept, selectAll) ns.UI:ShowText(title, hint, text, onAccept, selectAll) end
function API:Confirm(title, text, onAccept) ns.UI:ShowConfirm(title, text, onAccept) end
function API:Toast(msg, opts) ns.Widgets.Toast(msg, opts) end
function API:OpenTab(which) return ns.UI:OpenTab(which) end

function API:GetPlayer()
    local _, classFile = UnitClass("player")
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    return { guid = ns.playerGUID, name = ns.playerName, guild = ns.guildName,
             class = classFile, level = UnitLevel("player"), faction = faction }
end
function API:IsConnected() return ns.Comms:IsJoined("ORG") end
-- "forever" or "retail" (level 4). Data written for one game checks this.
function API:GetClient() return ns.CLIENT, ns.CLIENT_NAME end
-- The org's community links, { { label, url }, ... } (level 4).
function API:GetLinks() return ns.Org:GetLinks() end
-- Overlord Forever runs RUIN's world PvP (level 4): is it installed, and open it.
function API:HasOverlord() return ns.UI:FindOverlord() ~= nil end
function API:OpenOverlord() return ns.UI:OpenOverlord() end
API.appName = "RUIN Gaming Companion App"
function API:GetOnlineMembers() return ns.Presence:GetOnlineList() end
function API:GetPlayerGUID() return ns.playerGUID end

---------------------------------------------------------------------------
-- Level 11: the census, people and the Watch
---------------------------------------------------------------------------
-- Every member of every org guild RUIN knows of: { name, guild, rank, rankName, level, class, zone, online, lastOnline, note }.
function API:GetOrgMembers() return ns.OrgRoster:Members() end
-- Per-guild numbers: { name, tag, own, members, online, avg, leader, ruin, free }.
function API:GetCensus() return ns.Census:Rows(), ns.Census:Totals() end
-- Where online members are: { zones = { { zone, count, guilds } }, continents, total }.
function API:GetWhere() return ns.Census:Where() end
-- Offices guild masters appoint ("Treasurer", "Recruiter"...): { { title, name } } for a guild (yours by default).
function API:GetOffices(guild) return ns.People:Offices(guild) end
function API:HasOffice(name, title) return ns.People:HasOffice(name, title) end
-- Is the player muted or hidden by the Watch? Modules skip a hidden player's messages anyway.
function API:IsSanctioned(name) return ns.Watch:IsMuted(name), ns.Watch:IsHidden(name) end
-- Guild > People "By profession" asks each source fn(name) -> { "Tailoring 225", ... } or nil.
function API:AddProfessionSource(fn) ns.People:AddProfessionSource(fn) end
-- Open a Guild sub-tab ("Census", "People", "Watch"...).
function API:OpenGuildTab(name) ns.UI:OpenGuildTab(name) end
-- Report a player to the Watch (opens the form).
function API:PromptReport(name) ns.Watch:PromptReport(name) end
-- Your guild's bank as a guildmate last saw it: { t, by, money, tabs = { { n, i = { { itemID, count } } } } } or nil.
function API:GetGuildBank() return ns.Bank:Snapshot() end
-- A right-click on a player: their RUIN version (nil if unknown).
function API:GetVersionOf(name) return ns.Updates:VersionOf(name) end

---------------------------------------------------------------------------
-- Level 12: checking who sent a message
-- The game vouches for the sender's name and nothing in the message itself,
-- so handlers authorize on `sender`, never on a name, GUID or flag inside `data`.
---------------------------------------------------------------------------
-- Is this name the org admin (one of the admin's characters)?
function API:IsAdminName(name) return ns.Watch.IsAdminName(name) end
-- The org's Technical Officer (helps the admin run the org), by name.
function API:IsTechName(name) return ns.Org:IsTechName(name) == true end
-- Is this name a member RUIN knows (seen on the org channel, or a guildmate)?
function API:IsMember(name) return isMember(name) end
-- Is this name a moderator (the admin or a verified officer)?
function API:IsModeratorName(name) return ns.Watch.SenderIsModerator(name) end
-- A player's GUID: a guildmate's from the guild roster (the game's), anyone
-- else's from their org hello (first come; nobody can take a GUID another
-- member is using). nil when RUIN doesn't know it.
function API:GUIDOf(name)
    local e = name and ns.roster and ns.roster[ns.NormalizeName(name)]
    if e and e.guid then return e.guid end
    local p = name and ns.Presence:OrgPeerByName(name)
    return p and p.guid or nil
end
-- Is `guid` this sender's own? True when it can't be checked (not a guildmate).
function API:GUIDMatches(sender, guid)
    local g = API:GUIDOf(sender)
    return g == nil or g == guid
end
-- Same name, any spelling of realm and spaces?
-- (on WoW Forever UnitName("player") gives only the first word of the name
-- everyone else sees: "Asterion" for "Asterion Sumarr")
function API:SameName(a, b)
    return type(a) == "string" and type(b) == "string" and (ns.SameName(a, b) or ns.SameName(b, a))
end
-- The player's name as other players see it ("Asterion Sumarr" on WoW Forever).
function API:PlayerName() return ns.playerName or UnitName("player") end
-- A timestamp from another player, or nil if it's not one (or in the future).
function API:SaneTime(t) return ns.SaneTime(t) end
-- Does the player let RUIN share this about them? ("recipes", "prices", "loot", "quests", "atlas", "zone")
function API:Shares(kind) return ns:Shares(kind) end
-- A guildmate's rank index from the guild roster (0 = guild master), or nil.
function API:GuildRankOf(name)
    local e = name and ns.roster and ns.roster[ns.NormalizeName(name)]
    return e and tonumber(e.rank) or nil
end

-- Events: "KEY_CHANGED", "PEERS_CHANGED", "ROSTER_UPDATED", "GUILD_CHANGED", "CHANNELS_CHANGED",
-- "ITEMS_LOADED" (level 9), "GUILD_SETTINGS_CHANGED" and "ORG_ROSTER_UPDATED" (level 10),
-- "CENSUS_SAMPLED", "OFFICES_CHANGED", "WATCH_CHANGED" and "BANK_CHANGED" (level 11)
function API:Subscribe(eventName, fn)
    if ns.handlerOwner and type(fn) == "function" and not ns.handlerOwner[fn] then ns.handlerOwner[fn] = "a module" end
    ns:Subscribe(eventName, fn)
end

-- Module events (see Module:Publish), e.g. "Muster:SPOT" or "Muster:EVENTS".
function API:Publish(eventName, ...) ns:Fire(eventName, ...) end

---------------------------------------------------------------------------
-- Export strings (level 3): copy-paste safe text for sharing a route, a
-- best-in-slot list and so on.  RUIN_API.Util.Encode("ROUTE", tbl) gives
-- "RUIN-ROUTE1:...", and Decode("ROUTE", text) returns the table or nil, err.
---------------------------------------------------------------------------
API.Util = {}

function API.Util.Encode(kind, value)
    local body = ns.Base64Encode(ns.Serialize(value))
    return ("RUIN-%s1:%s.%s"):format(kind, body, ns.Hash(body))
end

function API.Util.Decode(kind, text)
    if type(text) ~= "string" then return nil, "empty" end
    local body, hash = text:gsub("%s", ""):match("^RUIN%-" .. kind .. "1:([%w%+/=]+)%.(%x+)$")
    if not body then return nil, "not a RUIN " .. kind:lower() .. " string" end
    if ns.Hash(body) ~= hash then return nil, "the string is damaged or incomplete" end
    local raw = ns.Base64Decode(body)
    if not raw then return nil, "the string is damaged" end
    local v, err = ns.Deserialize(raw)
    if err then return nil, err end
    return ns.SanitizeTree(v)
end

-- Signed data from outside the game (level 16; RUIN Muster's Sync from Discord).
-- VerifySignature takes the signer's public key in hex; it costs a tenth of a
-- second or so, so check something once and not in combat. Unpack reads what
-- ns.Serialize wrote, with other players' text made safe.
function API.Util.VerifySignature(keyHex, message, signature)
    if type(keyHex) ~= "string" or not keyHex:match("^%x+$") or #keyHex ~= 64 then return false end
    if type(message) ~= "string" or type(signature) ~= "string" or #signature ~= 64 then return false end
    return ns.Crypto.Verify(ns.Crypto.Unhex(keyHex), message, signature) == true
end
API.Util.SHA256 = ns.Crypto.SHA256
API.Util.FromBase64 = ns.Base64Decode
function API.Util.Unpack(text)
    local v, err = ns.Deserialize(text)
    if err then return nil, err end
    return ns.SanitizeTree(v)
end

API.Util.DeepCopy = ns.DeepCopy
API.Util.SafeText = ns.SafeText
API.Util.SaneTime = ns.SaneTime
API.Util.Trim = ns.Trim
API.Util.ShortName = ns.ShortName
