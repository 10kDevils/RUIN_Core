-- RUIN Core: moving a member on to one of the org's other guilds
-- Kick + letter (Guild > Roster) opens a window with the org's other guilds
-- to tick and a letter that tells the member to apply to one of them. The
-- kick runs the game's own /gremove on your click. The game sends mail only
-- while you stand at a mailbox, so the letter waits, saved with your
-- character, and goes out by itself the next time you open one. Nothing is
-- sent to a member who is still in the guild, or back in it.
-- Which guilds are ticked and the standard letter are shared among the
-- guild's officers (newest wins).
local ADDON, ns = ...

local Wd = ns.Widgets
local P = Wd.PALETTE
local C = Wd.COLORS
local GREY, GREEN, RED = C.dim, C.good, C.bad

local OG = {}
ns.OffGuild = OG

OG.MAX_BODY, OG.MAX_SUBJECT = 500, 60     -- the game's limits for a letter (64 for the subject)
local GUILD_CAP = 1000
local MAX_WAITING = 100
local GIVE_UP = 40                        -- seconds a kick may take to show in the roster
local TRIES = 3
local POSTAGE = 30                        -- copper

OG.SUBJECT = "A place for you in {org}"
OG.LETTER = [[Hi {name},

You're no longer in {guild}, but we'd like to keep you in {org}. Please apply to one of our other guilds:

{guilds}

Whisper any of their members for an invite. With the RUIN addon, Guild > Overview shows who is online there.

{officer}, {guild}]]

local function now() return GetServerTime and GetServerTime() or time() end
local function norm(n) return ns.NormalizeName(n or "") end
local function orgName() local k = ns.Org:Get(); return k and k.org or "RUIN" end

---------------------------------------------------------------------------
-- What the officers share: the ticked guilds and the standard letter
---------------------------------------------------------------------------
local function store()
    if not (ns.db and ns.guildName) then return nil end
    ns.db.offGuilds = type(ns.db.offGuilds) == "table" and ns.db.offGuilds or {}
    local s = ns.db.offGuilds[ns.guildName]
    if type(s) ~= "table" then s = {}; ns.db.offGuilds[ns.guildName] = s end
    return s
end

local function runsGuild() return ns.Org:AmOfficer() or ns.Org:CanManage() end

-- how new this officer's copy is (nil for members: they don't keep one)
function OG.Stamp()
    if not runsGuild() then return nil end
    local s = store()
    return s and s.t or 0
end

local function share(priority)
    local s = store()
    if not (s and s.t) then return end
    ns.Comms:Send("OFFG", { gu = ns.guildName, g = s.guilds, m = s.letter and s.letter:gsub("\n", "\\n") or nil, t = s.t }, "GUILD", nil,
        priority or ns.Comms.PRIORITY.NORMAL)
end

local function sameList(a, b)
    if type(a) ~= "table" or #a ~= #b then return false end
    for i = 1, #b do if a[i] ~= b[i] then return false end end
    return true
end

-- guilds: a sorted list of names; letter: a new standard letter, or nil to keep it
function OG.Save(guilds, letter)
    local s = store()
    if not s then return false end
    if sameList(s.guilds, guilds) and (letter == nil or letter == s.letter) then return true end
    s.guilds, s.letter = guilds, letter or s.letter
    s.t = math.max(now(), (s.t or 0) + 1)
    if runsGuild() then share() end
    return true
end

ns.Comms:Register("OFFG", function(d, sender, scope)
    if scope ~= "GUILD" or d.gu ~= ns.guildName or not runsGuild() then return end
    if not (ns.Presence:IsOfficerName(sender) or ns.Org:RunsOrgName(sender)) then return end
    if ns.roster and not ns.roster[norm(sender)] then return end
    local t, s = ns.SaneTime(d.t), store()
    if not (t and s) or (s.t or 0) >= t then return end
    local list = {}
    if type(d.g) == "table" then
        for i = 1, math.min(#d.g, 60) do if type(d.g[i]) == "string" and #d.g[i] <= 48 then list[#list + 1] = d.g[i] end end
    end
    local letter = type(d.m) == "string" and d.m:gsub("\\n", "\n"):gsub("|", "/") or nil
    if letter and (#letter > OG.MAX_BODY or ns.Trim(letter) == "") then letter = nil end
    s.guilds, s.letter, s.t = type(d.g) == "table" and list or nil, letter, t
    ns:Fire("OFFGUILD_CHANGED")
end)

-- A fellow officer's HELLO says how new their copy is; pass ours on if it's newer.
local cooldown = 0
function OG.OnPeer(stamp)
    if tonumber(stamp) == nil or not runsGuild() then return end
    if OG.Stamp() <= tonumber(stamp) or GetTime() < cooldown then return end
    cooldown = GetTime() + 60
    C_Timer.After(1 + math.random() * 5, function() share(ns.Comms.PRIORITY.BULK) end)
end

---------------------------------------------------------------------------
-- The org's other guilds, and the letter
---------------------------------------------------------------------------
-- { name, members, online, leader, full, known } for each guild but yours
function OG.Guilds()
    local out = {}
    for _, r in ipairs(ns.Census:SortedRows("guild")) do
        if not r.own and r.name ~= ns.guildName then
            out[#out + 1] = { name = r.name, members = r.members, online = r.online, leader = r.leader,
                              known = r.members > 0, full = r.members >= GUILD_CAP }
        end
    end
    return out
end

-- The guild list as it goes in the letter: with guild masters when that fits.
local function guildBlock(names, room)
    local master = {}
    for _, g in ipairs(OG.Guilds()) do master[g.name] = g.leader end
    local long, short = {}, {}
    for i, n in ipairs(names) do
        long[i] = "- " .. n .. (master[n] and (" (guild master: " .. ns.ShortName(master[n]) .. ")") or "")
        short[i] = "- " .. n
    end
    local text = table.concat(long, "\n")
    if #text <= room then return text end
    text = table.concat(short, "\n")
    while #text > room and #short > 1 do table.remove(short); text = table.concat(short, "\n") end
    return text
end

local function fill(text, words)
    return (text:gsub("{(%a+)}", function(k) return words[k] end))
end

-- The letter for a member; returns subject, body, and the words it filled in.
function OG.Compose(entry, names)
    local s = store()
    local words = { name = ns.ShortName(entry.name), guild = ns.guildName or "the guild", org = orgName(),
                    officer = ns.ShortName(ns.playerName or ""), guilds = "" }
    local template = s and s.letter or OG.LETTER
    words.guilds = guildBlock(names, OG.MAX_BODY - #fill(template, words))
    return fill(OG.SUBJECT, words):sub(1, OG.MAX_SUBJECT), fill(template, words), words
end

-- A letter turned back into a standard one: this member's name, the guild
-- list and so on become {name}, {guilds}...
function OG.ToStandard(body, words)
    for _, k in ipairs({ "guilds", "name", "officer", "guild", "org" }) do
        local w = words[k]
        if w and w ~= "" then
            local plain = w:gsub("%p", "%%%0")
            -- whole words only: "Al" isn't replaced inside "Also"
            local out, from = {}, 1
            while true do
                local a, b = body:find(plain, from)
                if not a then break end
                local before, behind = body:sub(a - 1, a - 1), body:sub(b + 1, b + 1)
                local whole = not (a > 1 and before:find("[%w{]")) and not behind:find("[%w}]")
                out[#out + 1] = body:sub(from, a - 1) .. (whole and ("{" .. k .. "}") or body:sub(a, b))
                from = b + 1
            end
            body = table.concat(out) .. body:sub(from)
        end
    end
    return body
end

---------------------------------------------------------------------------
-- Letters waiting for a mailbox (kept per character)
---------------------------------------------------------------------------
local function letters()
    if type(RUIN_CoreCharDB) ~= "table" then RUIN_CoreCharDB = {} end
    if type(RUIN_CoreCharDB.offLetters) ~= "table" then RUIN_CoreCharDB.offLetters = {} end
    return RUIN_CoreCharDB.offLetters
end

local function drop(l)
    local list = letters()
    for i = #list, 1, -1 do if list[i] == l then table.remove(list, i) end end
    ns:Fire("OFFGUILD_CHANGED")
end

-- Letters whose member has left the guild (the rest are still being kicked).
function OG.Waiting()
    local out = {}
    for _, l in ipairs(letters()) do if l.gone then out[#out + 1] = l end end
    return out
end

function OG.Discard()
    local list = letters()
    for i = #list, 1, -1 do if list[i].gone then table.remove(list, i) end end
    ns:Fire("OFFGUILD_CHANGED")
end

local pump

-- Your guild's roster decides who has left; false until it has loaded.
local function inGuild(l)
    if ns.guildName ~= l.guild then return nil end
    local r = ns.roster
    if not (r and ns.playerNorm and r[ns.playerNorm]) then return nil end
    return r[norm(l.to)] ~= nil
end

local function checkKicks()
    for _, l in ipairs({ unpack(letters()) }) do
        local there = inGuild(l)
        if not l.gone then
            if there == false then
                l.gone = true
                if not OG.atMailbox then
                    ns:Print(("%s was removed from %s. Your letter goes out the next time you open a mailbox."):format(ns.ShortName(l.to), l.guild))
                end
                ns:Fire("OFFGUILD_CHANGED")
            elseif there and now() - (l.t or 0) >= GIVE_UP then
                drop(l)
                ns:Print(("%s is still in %s, so no letter will be sent."):format(ns.ShortName(l.to), l.guild))
            end
        end
    end
    if OG.atMailbox then pump() end
end
OG.CheckKicks = checkKicks

-- Called as the kick goes to the game: the letter counts once they've left.
function OG.Queue(name, subject, body)
    local list = letters()
    for i = #list, 1, -1 do if norm(list[i].to) == norm(name) then table.remove(list, i) end end
    if #list >= MAX_WAITING then table.remove(list, 1) end
    list[#list + 1] = { to = name, s = subject, b = body, guild = ns.guildName, t = now() }
    C_Timer.After(GIVE_UP / 2, function() ns:RequestRoster() end)
    C_Timer.After(GIVE_UP + 1, checkKicks)
end

---------------------------------------------------------------------------
-- At a mailbox: one letter at a time
---------------------------------------------------------------------------
local inFlight, sentNow, pumpDue = nil, 0, false

-- Something of yours is on the send page: a letter now would take it along.
local function composing()
    local f = rawget(_G, "SendMailFrame")
    if type(f) == "table" and f.IsVisible and f:IsVisible() then return true end
    if (GetSendMailMoney and GetSendMailMoney() or 0) > 0 or (GetSendMailCOD and GetSendMailCOD() or 0) > 0 then return true end
    for i = 1, ATTACHMENTS_MAX_SEND or 12 do
        if HasSendMailItem and HasSendMailItem(i) or (not HasSendMailItem and GetSendMailItem and GetSendMailItem(i)) then return true end
    end
    return false
end

local function pumpIn(sec)
    if pumpDue then return end
    pumpDue = true
    C_Timer.After(sec, function() pumpDue = false; pump() end)
end

local function finish()
    if sentNow > 0 then ns:Print(("%d letter%s sent about the other guilds."):format(sentNow, sentNow == 1 and "" or "s")) end
    sentNow = 0
end

function pump()
    if not OG.atMailbox or inFlight or not SendMail then return end
    local l
    for _, x in ipairs(OG.Waiting()) do
        if inGuild(x) then drop(x)                             -- back in the guild: no letter
        elseif not l and not x.skip then l = x end
    end
    if not l then return finish() end
    if composing() then return pumpIn(3) end
    if (GetMoney and GetMoney() or POSTAGE) < POSTAGE then
        ns:Print("You can't pay the postage (30 copper), so your letters keep waiting.")
        return
    end
    inFlight = l
    l.tries = (l.tries or 0) + 1
    SendMail(l.to, l.s, l.b)
    -- no answer from the game: let the others go; this one waits for the next visit
    C_Timer.After(15, function() if inFlight == l then inFlight = nil; l.skip = true; pump() end end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "PLAYER_REGEN_DISABLED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        OG.atMailbox = true
        for _, l in ipairs(letters()) do l.skip = nil end
        if #letters() > 0 then pumpIn(1) end
    elseif event == "MAIL_CLOSED" then
        if OG.atMailbox then OG.atMailbox = false; finish() end
    elseif event == "MAIL_SEND_SUCCESS" and inFlight then
        local l = inFlight
        inFlight, sentNow = nil, sentNow + 1
        drop(l)
        pumpIn(1)
    elseif event == "MAIL_FAILED" and inFlight then
        local l = inFlight
        inFlight = nil
        l.skip = true
        if l.tries >= TRIES then
            drop(l)
            ns:Print(("The game wouldn't deliver your letter to %s, so RUIN stopped trying."):format(ns.ShortName(l.to)))
        end
        pumpIn(1)
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- the window holds a secure button, which can't change in combat
        OG.Close()
    end
end)
OG.frame = ev

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local ui
local cur                 -- { entry, ticked = { guild -> true }, words, subject, edited }

local function tickedNames()
    local out = {}
    for _, g in ipairs(OG.Guilds()) do if cur.ticked[g.name] and not g.full then out[#out + 1] = g.name end end
    return out
end

-- every ticked guild, full ones too (they may have room next time)
local function tickedToSave()
    local out = {}
    for _, g in ipairs(OG.Guilds()) do if cur.ticked[g.name] then out[#out + 1] = g.name end end
    return out
end

local function refresh()
    if not (ui and cur and ui:IsShown()) then return end
    local e = cur.entry
    local names = tickedNames()
    if not cur.edited then
        cur.subject, cur.body, cur.words = OG.Compose(e, names)
        if ui.edit:GetText() ~= cur.body then ui.edit:SetText(cur.body) end
    end
    ui.list:SetItems(OG.Guilds())
    local body = ui.edit:GetText() or ""
    local long, empty = #body > OG.MAX_BODY, ns.Trim(body) == ""
    ui.count:SetText((long and RED or GREY) .. ("%d / %d|r"):format(#body, OG.MAX_BODY))
    local why
    if #names == 0 and not cur.edited then why = "Tick a guild first."
    elseif empty then why = "Write a letter first."
    elseif long then why = "The letter is too long for the game's mail."
    else local ok, no = ns.Guild:CanOn("remove", e); if not ok then why = no end end
    ui.kick.tip = why or ("Removes %s from %s and queues the letter. They'd need a new invite to come back."):format(ns.ShortName(e.name), ns.guildName or "the guild")
    ui.kick:SetEnabled(why == nil)
    ns.Guild.AimSecure(ui.kick, e, why == nil)
    ui.reset:SetShown(cur.edited == true)
    ui.standard:SetShown(cur.edited == true and not (long or empty))
    local waiting = OG.Waiting()
    local who = {}
    for i = 1, math.min(3, #waiting) do who[i] = ns.ShortName(waiting[i].to) end
    ui.foot:SetText(#waiting == 0 and (GREY .. "The game sends mail only at a mailbox: the letter goes out by itself the next time you open one.|r")
        or (GREY .. ("Waiting for a mailbox: %s%s|r"):format(ns.Escape(table.concat(who, ", ")), #waiting > 3 and (" and " .. (#waiting - 3) .. " more") or "")))
    ui.discard:SetShown(#waiting > 0)
end
OG.Refresh = refresh

local function build()
    if ui then return ui end
    local d = CreateFrame("Frame", "RUIN_OffGuildDialog", UIParent)
    ui = d
    d:SetSize(560, 470)
    d:SetPoint("CENTER", 0, 20)
    d:SetFrameStrata("DIALOG")
    d:SetClampedToScreen(true)
    ns.UI.StyleBox(d)
    d:EnableMouse(true)
    d:SetMovable(true)
    d:RegisterForDrag("LeftButton")
    d:SetScript("OnDragStart", d.StartMoving)
    d:SetScript("OnDragStop", d.StopMovingOrSizing)
    d:Hide()
    d.title = Wd.Label(d, "Kick with a letter", "GameFontNormalLarge")
    d.title:SetPoint("TOP", 0, -14)
    d.title:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
    local x = Wd.CloseButton(d, function() OG.Close() end, 22)
    x:SetPoint("TOPRIGHT", -8, -8)
    d.who = Wd.Label(d, "", "GameFontHighlight")
    d.who:SetPoint("TOPLEFT", 18, -42)
    d.who:SetPoint("RIGHT", d, "RIGHT", -18, 0)
    d.who:SetWordWrap(false)

    local gh = Wd.Header(d, "Guilds they can apply to")
    gh:SetPoint("TOPLEFT", 18, -66)
    d.list = Wd.List(d, 24, function(row)
        row.check = Wd.Check(row, "", function() return cur and row.g and cur.ticked[row.g.name] end, function(on)
            if not (cur and row.g) then return end
            cur.ticked[row.g.name] = on or nil
            refresh()
        end)
        row.check:SetPoint("LEFT", 2, 0)
        row.name = Wd.Label(row, "", "GameFontHighlight")
        row.name:SetPoint("LEFT", 32, 0)
        row.name:SetWidth(210)
        row.name:SetWordWrap(false)
        row.info = Wd.Label(row, "", "GameFontHighlightSmall")
        row.info:SetPoint("LEFT", 250, 0)
        row.info:SetPoint("RIGHT", -6, 0)
        row.info:SetWordWrap(false)
    end, function(row, g)
        row.g = g
        row.check:Refresh()
        row.name:SetText(ns.Escape(g.name))
        row.info:SetText(g.full and (RED .. "Full, so the letter leaves it out|r")
            or g.known and (GREY .. ("%d members  ·  %d online"):format(g.members, g.online) .. "|r")
            or (GREY .. "Roster not shared yet|r"))
    end)
    d.list:SetEmptyText("The org has no other guild yet. The org admin adds guilds under Settings > Org.")
    d.list.frame:SetPoint("TOPLEFT", 14, -86)
    d.list.frame:SetPoint("BOTTOMRIGHT", d, "TOPRIGHT", -38, -184)

    local lh = Wd.Header(d, "Letter")
    lh:SetPoint("TOPLEFT", 18, -194)
    d.count = Wd.Label(d, "", "GameFontHighlightSmall")
    d.count:SetPoint("LEFT", lh, "RIGHT", 10, 0)
    d.standard = Wd.Button(d, "Save as standard", 128, function()
        if not cur then return end
        OG.Save(tickedToSave(), OG.ToStandard(ui.edit:GetText() or "", cur.words))
        cur.edited = false
        refresh()
        ns:Print("Saved. Your guild's officers start from this letter now; names and the guild list fill in for each member.")
    end)
    d.standard.tip = "Every officer of your guild starts from this letter. The member's name, your name and the guild list are filled in each time."
    d.standard:SetPoint("TOPRIGHT", -14, -188)
    d.reset = Wd.Button(d, "Undo changes", 104, function() if cur then cur.edited = false; refresh() end end)
    d.reset:SetPoint("RIGHT", d.standard, "LEFT", -4, 0)

    local inset = CreateFrame("Frame", nil, d)
    inset:SetPoint("TOPLEFT", 14, -214)
    inset:SetPoint("BOTTOMRIGHT", -14, 80)
    Wd.Skin(inset, "panel", 1, "border")
    local sf = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -24, 6)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(490)
    eb:SetHeight(100)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnTextChanged", function(_, user)
        if user and cur then cur.edited = true; refresh() end
    end)
    sf:SetScrollChild(eb)
    Wd.StyleScrollBar(sf)
    sf:EnableMouse(true)
    sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
    d.edit = eb

    d.foot = Wd.Label(d, "", "GameFontHighlightSmall")
    d.foot:SetPoint("BOTTOMLEFT", 18, 56)
    d.foot:SetPoint("RIGHT", d, "RIGHT", -120, 0)
    d.foot:SetWordWrap(false)
    d.discard = Wd.Button(d, "Discard", 80, function() OG.Discard(); refresh() end)
    d.discard.tip = "Throw away the letters still waiting for a mailbox."
    d.discard:SetPoint("BOTTOMRIGHT", -14, 50)

    d.kick = Wd.Button(d, "Kick and send letter", 160, function() end)
    d.kick:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 14)
    ns.Guild.SecureOverlay(d.kick, "/gremove")
    d.kick.afterSecure = function()
        if not cur then return end
        OG.Save(tickedToSave())
        OG.Queue(cur.entry.name, cur.subject, (ui.edit:GetText() or ""):gsub("|", "/"):sub(1, OG.MAX_BODY))
        OG.Close()
    end
    local cancel = Wd.Button(d, CANCEL or "Cancel", 110, function() OG.Close() end)
    cancel:SetPoint("BOTTOMLEFT", d, "BOTTOM", 6, 14)
    d:SetScript("OnHide", function() ns.Guild.AimSecure(d.kick, nil, false); cur = nil end)
    tinsert(UISpecialFrames, "RUIN_OffGuildDialog")
    OG.ui = d
    ns.UI:ApplyScale()
    return d
end

function OG.Close() if ui and ui:IsShown() then ui:Hide() end end

-- entry: a member of your guild, from the roster
function OG.Open(entry)
    local ok, why = ns.Guild:CanOn("remove", entry)
    if not ok then ns:Print(why); return false end
    if InCombatLockdown and InCombatLockdown() then ns:Print("Not in combat."); return false end
    local d = build()
    local s = store()
    local ticked = {}
    if s and s.guilds then for _, n in ipairs(s.guilds) do ticked[n] = true end
    else for _, g in ipairs(OG.Guilds()) do ticked[g.name] = true end end
    cur = { entry = entry, ticked = ticked }
    d.who:SetText(Wd.ClassName(entry.name, entry.class) .. GREY .. ("   %s  ·  level %s|r"):format(ns.Escape(entry.rankName or ""), tostring(entry.level or "?")))
    d:Show()
    refresh()
    return true
end

ns:Subscribe("ROSTER_UPDATED", function() if #letters() > 0 then checkKicks() end end)
ns:Subscribe("OFFGUILD_CHANGED", refresh)
