-- RUIN Core: guild bank snapshots
-- Whoever of the guild opens the guild bank with RUIN on takes a snapshot of
-- what it holds (each tab they may view: items and counts) and its gold, and
-- shares it with the guild, so every member can see on the Guild page's Bank
-- tab what's there and how old the picture is. Only what that member's rank
-- can see is in it. Clients without a guild bank show nothing.
local ADDON, ns = ...

local Wd = ns.Widgets
local C = Wd.COLORS
local GREY, GREEN = C.dim, C.good

local Bank = {}
ns.Bank = Bank

local SLOTS = 98
local function now() return GetServerTime and GetServerTime() or time() end
local function norm(n) return ns.NormalizeName(n or "") end

function Bank:Available() return type(GetNumGuildBankTabs) == "function" and type(GetGuildBankItemInfo) == "function" end

local function store()
    if not ns.db then return {} end
    ns.db.bank = type(ns.db.bank) == "table" and ns.db.bank or {}
    return ns.db.bank
end

-- The latest snapshot of your guild's bank, or nil.
function Bank:Snapshot() return ns.guildName and store()[ns.guildName] or nil end

-- The game sends a guild bank tab's items only after it is asked for that
-- tab, one tab at a time. So the tabs you may view are asked for one after
-- another, and each is read only once its items have arrived: a tab that
-- hasn't loaded is never taken for an empty one.
local function readTab(tab)
    local name, _, viewable = GetGuildBankTabInfo(tab)
    if not viewable then return nil end
    local items, order = {}, {}
    for slot = 1, SLOTS do
        local _, count = GetGuildBankItemInfo(tab, slot)
        local link = GetGuildBankItemLink and GetGuildBankItemLink(tab, slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then
            if not items[id] then items[id] = 0; order[#order + 1] = id end
            items[id] = items[id] + (tonumber(count) or 1)
            if ns.Items then ns.Items.RememberLinks(link) end
        end
    end
    local list = {}
    for _, id in ipairs(order) do list[#list + 1] = { id, items[id] } end
    return { n = tostring(name or ("Tab " .. tab)):sub(1, 24), x = tab, i = list, t = now(), by = ns.playerName }
end

-- Put tabs into the stored snapshot: each tab is kept as its newest look, so
-- a member who may view fewer tabs doesn't wipe the ones they can't see.
-- (Tabs are matched by number, or by name from older RUIN that sent none.)
local function merge(snap, tabs, money, t, by)
    snap.tabs = type(snap.tabs) == "table" and snap.tabs or {}
    for _, tab in ipairs(tabs) do
        local at
        for i, old in ipairs(snap.tabs) do
            if (tab.x and old.x == tab.x) or (not (tab.x and old.x) and old.n == tab.n) then at = i; break end
        end
        if not at then snap.tabs[#snap.tabs + 1] = tab
        elseif (snap.tabs[at].t or 0) <= (tab.t or t) then snap.tabs[at] = tab end
    end
    table.sort(snap.tabs, function(a, b) return (a.x or 99) < (b.x or 99) end)
    if t >= (snap.t or 0) then snap.t, snap.by, snap.money = t, by, money end
    return snap
end

local session                 -- the bank visit under way: { tabs = {}, queue = {} }
local function finish()
    if not (session and ns.guildName) then return end
    local s = session
    session = nil
    local tabs = {}
    for _, tab in pairs(s.tabs) do tabs[#tabs + 1] = tab end
    if #tabs == 0 then return end
    table.sort(tabs, function(a, b) return a.x < b.x end)
    local money = GetGuildBankMoney and (tonumber(GetGuildBankMoney()) or 0) or 0
    local snap = merge(store()[ns.guildName] or {}, tabs, money, now(), ns.playerName)
    store()[ns.guildName] = snap
    ns.Comms:Send("BANKSNAP", { t = now(), by = ns.playerName, money = money, tabs = tabs }, "GUILD", nil, ns.Comms.PRIORITY.BULK)
    ns:Fire("BANK_CHANGED")
end

local function askNext()
    if not session then return end
    local tab = table.remove(session.queue, 1)
    if not tab then
        C_Timer.After(0.5, finish)
        return
    end
    session.asking = tab
    if QueryGuildBankTab then pcall(QueryGuildBankTab, tab) end
    -- no answer in 3 seconds: read what there is and go on
    local mine = session
    C_Timer.After(3, function()
        if session == mine and session.asking == tab then
            session.tabs[tab] = readTab(tab)
            askNext()
        end
    end)
end

local function opened()
    if not (Bank:Available() and ns.guildName) then return end
    session = { tabs = {}, queue = {} }
    for tab = 1, GetNumGuildBankTabs() or 0 do
        local _, _, viewable = GetGuildBankTabInfo(tab)
        if viewable then session.queue[#session.queue + 1] = tab end
    end
    askNext()
end

-- a tab's items arrived (or changed while you're at the bank)
local reread = false
local function slotsChanged()
    if session and session.asking then
        local tab = session.asking
        session.asking = nil
        C_Timer.After(0.2, function()
            if session then session.tabs[tab] = readTab(tab); askNext() end
        end)
    elseif not session and not reread and GetCurrentGuildBankTab then
        -- something moved after the visit's snapshot: take the tab on show again
        reread = true
        C_Timer.After(2, function()
            reread = false
            local tab = GetCurrentGuildBankTab()
            local t = tab and readTab(tab)
            if t and ns.guildName and GuildBankFrame and GuildBankFrame:IsShown() then
                session = { tabs = { [tab] = t }, queue = {} }
                finish()
            end
        end)
    end
end

local function closed()
    if session then finish() end
end

-- (GUILDBANKFRAME_OPENED on older clients; the interaction events on newer)
pcall(ns.RegisterEvent, ns, "GUILDBANKFRAME_OPENED", opened)
pcall(ns.RegisterEvent, ns, "GUILDBANKFRAME_CLOSED", closed)
ns:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED", slotsChanged)
ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
    local banker = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
    if banker and kind == banker then opened() end
end)
ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
    local banker = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
    if banker and kind == banker then closed() end
end)

ns.Comms:Register("BANKSNAP", function(d, sender, scope)
    if scope ~= "GUILD" or not ns.guildName or type(d.tabs) ~= "table" then return end
    if not (ns.roster and ns.roster[norm(sender)]) then return end
    local t = ns.SaneTime(d.t)
    if not t then return end
    local tabs = {}
    for i, tab in ipairs(d.tabs) do
        if i > 12 or type(tab) ~= "table" then break end
        local list = {}
        for j, it in ipairs(type(tab.i) == "table" and tab.i or {}) do
            if j > SLOTS then break end
            if type(it) == "table" and tonumber(it[1]) then list[#list + 1] = { tonumber(it[1]), tonumber(it[2]) or 1 } end
        end
        local x = tonumber(tab.x)
        tabs[#tabs + 1] = { n = tostring(tab.n or ("Tab " .. i)):sub(1, 24), x = (x and x >= 1 and x <= 12) and x or nil,
            i = list, t = ns.SaneTime(tab.t) or t, by = sender }
    end
    store()[ns.guildName] = merge(store()[ns.guildName] or {}, tabs, tonumber(d.money) or 0, t, sender)
    ns:Fire("BANK_CHANGED")
end)

---------------------------------------------------------------------------
-- The Bank tab
---------------------------------------------------------------------------
local ui = { tab = 0, query = "" }

function ns.GuildUI.BuildBank(page)
    ui.page = page
    ui.info = Wd.Label(page, "", "GameFontHighlightSmall")
    ui.info:SetPoint("TOPLEFT", 2, -4)
    ui.info:SetPoint("RIGHT", page, "RIGHT", -330, 0)
    ui.info:SetWordWrap(false)
    ui.tabBtn = Wd.Dropdown(page, 150, function()
        local out = { 0 }
        local s = Bank:Snapshot()
        for i in ipairs(s and s.tabs or {}) do out[#out + 1] = i end
        return out
    end, function() return ui.tab end, function(v) ui.tab = v; Bank:Refresh() end)
    ui.tabBtn.format = function(v)
        if v == 0 then return "All tabs" end
        local s = Bank:Snapshot()
        return s and s.tabs[v] and s.tabs[v].n or ("Tab " .. v)
    end
    ui.tabBtn:SetPoint("TOPRIGHT", page, "TOPRIGHT", -170, 0)
    ui.search = Wd.EditBox(page, 160, function(t) ui.query = t or ""; Bank:Refresh() end, "Search items")
    ui.search:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -2)
    ui.search:SetScript("OnTextChanged", function(self, user) if user then ui.query = self:GetText() or ""; Bank:Refresh() end end)
    ui.list = Wd.List(page, 22, function(row)
        row.text = Wd.Label(row, "")
        row.text:SetPoint("LEFT", 6, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -200, 0)
        row.text:SetWordWrap(false)
        row.count = Wd.Label(row, "", "GameFontHighlightSmall")
        row.count:SetPoint("RIGHT", -120, 0)
        row.tabName = Wd.Label(row, "", "GameFontHighlightSmall")
        row.tabName:SetPoint("RIGHT", -6, 0)
        row.tabName:SetWidth(110)
        row.tabName:SetJustifyH("RIGHT")
    end, function(row, e)
        row.text:SetText(ns.Items.Text(e.id))
        row.count:SetText(C.white .. "x" .. e.count .. "|r")
        row.tabName:SetText(GREY .. ns.Escape(e.tab) .. "|r")
        row.link = select(2, ns.Items.Info(e.id))
    end)
    ui.list.frame:SetPoint("TOPLEFT", 0, -32)
    ui.list.frame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -24, 0)
    page:SetScript("OnShow", function() Bank:Refresh() end)
end

function Bank:Rows()
    local s, out, q = Bank:Snapshot(), {}, (ui.query or ""):lower()
    for i, tab in ipairs(s and s.tabs or {}) do
        if ui.tab == 0 or ui.tab == i then
            for _, it in ipairs(tab.i) do
                local name = ns.Items.Info(it[1])
                if q == "" or (name and name:lower():find(q, 1, true)) then
                    out[#out + 1] = { id = it[1], count = it[2], tab = tab.n, name = name or "" }
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.tab < b.tab end)
    return out
end

function Bank:Refresh()
    if not (ui.page and ui.page:IsVisible()) then return end
    local s = Bank:Snapshot()
    if not Bank:Available() and not s then
        ui.info:SetText(GREY .. "This game client has no guild bank.|r")
    elseif not s then
        ui.info:SetText(GREY .. "No snapshot yet. It appears when someone of your guild opens the guild bank with RUIN on.|r")
    else
        ui.info:SetText(("%s  ·  %sseen by %s %s ago|r"):format(Wd.Money(s.money or 0), GREY, ns.Escape(ns.ShortName(s.by or "?")),
            Wd.Duration(math.max(60, now() - (s.t or now())))))
    end
    ui.tabBtn:Refresh()
    ui.list:SetEmptyText(s and "Nothing matches." or "")
    ui.list:SetItems(Bank:Rows())
end

ns:Subscribe("BANK_CHANGED", function() Bank:Refresh() end)
ns:Subscribe("ITEMS_LOADED", function() Bank:Refresh() end)
