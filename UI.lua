-- RUIN Core: the RUIN window, the Guild and Settings pages, and text dialogs
-- Modules add their own pages through RUIN_API (Module:AddTab).
--
-- The RUIN Gaming Companion App. The look follows the RUIN Companion brief:
-- a dark navy window with thin steel-blue edges, the gold RUIN mark top left,
-- page tabs across the top named after each module (Guild, Finder, ...
-- Options). Guild and Options use RUIN's teal and gold; each module's page
-- and tab use that addon's own color. Everything is drawn from plain
-- textures, so no art can go missing.
local ADDON, ns = ...

local UI = {}
ns.UI = UI

local Wd = ns.Widgets
local P = Wd.PALETTE
local C = Wd.COLORS

local GREEN, RED, YELLOW, GREY = C.good, C.bad, C.warn, C.dim

local tabs = {}         -- { title, label, order, builder, module, button, panel }
local main, content, dialog, tabStrip
local selectedTab
local guild, settings = {}, {}   -- page widgets
function UI.Widgets_() return guild, settings end

local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local TITLE_FONT = "Fonts\\MORPHEUS.TTF"

-- Dialogs: the window's navy with a steel edge and RUIN's gold along the top.
local function styleBox(f)
    Wd.Skin(f, "bg", 0.97, "border")
    if not f.topLine then
        f.topLine = f:CreateTexture(nil, "ARTWORK")
        f.topLine:SetColorTexture(P.gold[1], P.gold[2], P.gold[3], 0.9)
        f.topLine:SetHeight(2)
        f.topLine:SetPoint("TOPLEFT", 0, 0)
        f.topLine:SetPoint("TOPRIGHT", 0, 0)
    end
end

UI.StyleBox = styleBox

local function sound(kit)
    if PlaySound and SOUNDKIT and SOUNDKIT[kit] then pcall(PlaySound, SOUNDKIT[kit]) end
end

-- A small X drawn from two bars, for close buttons.
local function closeButton(parent, onClick) return Wd.CloseButton(parent, onClick, 22) end

-- The RUIN mark: the winged emblem, then the wordmark.
local function drawMark(parent, size)
    return ns.Brand.Draw(parent, size, "wide", "OVERLAY")
end

---------------------------------------------------------------------------
-- Generic text dialog (import, export, prompts)
---------------------------------------------------------------------------
local function dialogTitle(d)
    d.title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    d.title:SetPoint("TOP", 0, -14)
    d.title:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
end

local function getDialog()
    if dialog then return dialog end
    local d = CreateFrame("Frame", "RUIN_TextDialog", UIParent)
    d:SetSize(500, 250)
    d:SetPoint("CENTER", 0, 80)
    d:SetFrameStrata("DIALOG")
    d:SetClampedToScreen(true)
    styleBox(d)
    d:EnableMouse(true)
    d:SetMovable(true)
    d:RegisterForDrag("LeftButton")
    d:SetScript("OnDragStart", d.StartMoving)
    d:SetScript("OnDragStop", d.StopMovingOrSizing)
    d:Hide()

    dialogTitle(d)
    d.hint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    d.hint:SetPoint("TOPLEFT", 18, -40)
    d.hint:SetPoint("TOPRIGHT", -18, -40)
    d.hint:SetJustifyH("LEFT")
    d.hint:SetTextColor(P.sub[1], P.sub[2], P.sub[3])

    -- the text box sits under the hint, however many lines the hint takes
    local inset = CreateFrame("Frame", nil, d)
    inset:SetPoint("TOPLEFT", d.hint, "BOTTOMLEFT", -4, -10)
    inset:SetPoint("BOTTOMRIGHT", -14, 50)
    Wd.Skin(inset, "panel", 1, "border")
    d.inset = inset

    local sf = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", -38, 56)
    d.sf = sf
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(420)
    eb:SetHeight(100)
    eb:SetMaxLetters(0)
    eb:SetScript("OnEscapePressed", function() d:Hide() end)
    sf:SetScrollChild(eb)
    Wd.StyleScrollBar(sf)
    sf:EnableMouse(true)
    sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
    d.edit = eb

    local ok = Wd.Button(d, OKAY or "OK", 110, function()
        local cb, text = d.onAccept, eb:GetText()
        d:Hide()
        if cb then cb(text) end
    end)
    ok:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 16)
    local cancel = Wd.Button(d, CANCEL or "Cancel", 110, function() d:Hide() end)
    cancel:SetPoint("BOTTOMLEFT", d, "BOTTOM", 6, 16)

    -- "Do not ask again" (only on the login prompt for an org key)
    d.dontAsk = Wd.Check(d, "Do not ask again", function() return ns.db and ns.db.settings.noKeyPrompt end,
        function(on) if ns.db then ns.db.settings.noKeyPrompt = on or nil end end)
    d.dontAsk:SetPoint("BOTTOMLEFT", 16, 44)
    d.dontAsk.tip = "Stop opening this window at login. Chat still says when you have no org key, and you can import one any time under Settings > Org."
    d.dontAsk:Hide()

    tinsert(UISpecialFrames, "RUIN_TextDialog")
    dialog = d
    UI:ApplyScale()
    return d
end

-- The dialog's height follows the hint: title, hint, a text box of at
-- least BOX_H, and the buttons.
local DIALOG_TOP, BOX_H, DIALOG_BOTTOM = 40, 120, 50
function UI:ShowText(title, hint, text, onAccept, selectAll, dontAsk)
    local d = getDialog()
    d.title:SetText(title)
    d.hint:SetText(hint or "")
    local hintH = (hint and hint ~= "") and math.ceil(d.hint:GetStringHeight() or 14) or 0
    local extra = dontAsk and 28 or 0
    if dontAsk then d.dontAsk:Refresh(); d.dontAsk:Show() else d.dontAsk:Hide() end
    d.inset:SetPoint("BOTTOMRIGHT", -14, 50 + extra)
    d.sf:SetPoint("BOTTOMRIGHT", -38, 56 + extra)
    d:SetHeight(DIALOG_TOP + hintH + 10 + BOX_H + DIALOG_BOTTOM + extra)
    d.edit:SetText(text or "")
    d.onAccept = onAccept
    d:Show()
    d.edit:SetFocus()
    if selectAll then d.edit:HighlightText() end
end

---------------------------------------------------------------------------
-- Yes/no dialog (RUIN's own, instead of Blizzard's StaticPopup)
---------------------------------------------------------------------------
local confirm
local function getConfirm()
    if confirm then return confirm end
    local d = CreateFrame("Frame", "RUIN_ConfirmDialog", UIParent)
    d:SetSize(430, 170)
    d:SetPoint("TOP", 0, -160)
    d:SetFrameStrata("DIALOG")
    d:SetClampedToScreen(true)
    styleBox(d)
    d:EnableMouse(true)
    d:Hide()
    dialogTitle(d)
    d.text = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    d.text:SetPoint("TOPLEFT", 18, -42)
    d.text:SetPoint("TOPRIGHT", -18, -42)
    d.text:SetJustifyH("LEFT")
    local yes = Wd.Button(d, ACCEPT or "Accept", 120, function()
        local cb = d.onAccept
        d:Hide()
        if cb then cb() end
    end)
    yes:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 16)
    local no = Wd.Button(d, DECLINE or "Decline", 120, function() d:Hide() end)
    no:SetPoint("BOTTOMLEFT", d, "BOTTOM", 6, 16)
    d.yes, d.no = yes, no
    tinsert(UISpecialFrames, "RUIN_ConfirmDialog")
    confirm = d
    UI:ApplyScale()
    return d
end

function UI:ShowConfirm(title, text, onAccept)
    local d = getConfirm()
    d.title:SetText(title)
    d.text:SetText(text)
    d.onAccept = onAccept
    d.yes:SetText(ACCEPT or "Accept")
    d.yes:ClearAllPoints(); d.yes:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 16)
    d.no:Show()
    d:SetHeight(math.max(170, 42 + math.ceil(d.text:GetStringHeight() or 60) + 70))
    d:Show()
end

-- A notice with one button (OK).
function UI:ShowNotice(title, text)
    UI:ShowConfirm(title, text, nil)
    local d = getConfirm()
    d.no:Hide()
    d.yes:SetText(OKAY or "OK")
    d.yes:ClearAllPoints(); d.yes:SetPoint("BOTTOM", d, "BOTTOM", 0, 16)
end

-- The admin's recovery code: shown to the admin, typed in on another PC.
function UI:PromptRecovery()
    local code = ns.Org:RecoveryCode()
    if code and ns.Org:IsTech() then
        UI:ShowText("Technical Officer recovery code", "Your Technical Officer signing code. Keep it somewhere safe and private (never on stream or in chat): typed in under Settings > Org > Recovery code on another PC or after a reinstall, it makes that account the Technical Officer again. Anyone who has it can help run your org.",
            code, nil, true)
        return
    end
    if code then
        UI:ShowText("Admin recovery code", "Your org admin signing code. Keep it somewhere safe and private (never on stream or in chat): typed in under Settings > Org > Recovery code on another PC or after a reinstall, it makes that account the org admin again. Anyone who has it can run your org.",
            code, nil, true)
        return
    end
    UI:ShowText("Recover the org admin", "Type the org admin's (or the Technical Officer's) recovery code (RUIN-XXXX-...). It makes this account the org admin (or Technical Officer) again.", "", function(text)
        local ok, err = ns.Org:Recover(text)
        ns:Print(ok and (err == "tech" and "Recovered: this account is the org's Technical Officer." or "Recovered: this account is the org admin.") or err)
    end)
end

---------------------------------------------------------------------------
-- Key actions
---------------------------------------------------------------------------
-- atLogin: the reminder at login when you have no org key (with "Do not ask again")
function UI:PromptImport(atLogin)
    UI:ShowText("Import org key", (atLogin and "You're not in a RUIN org yet. " or "") .. "Paste the RUIN key, or type the org's key phrase, then press OK.", "", function(text)
        text = text or ""
        -- not a full key: treat it as a key phrase
        if not ns.Trim(text):upper():find("^RUIN1:") then
            local ok, err = ns.Org:JoinWithPhrase(text)
            ns:Print(ok and "Joining with the key phrase; a RUIN member online will send the key (this takes a few seconds)." or ("Import failed: " .. err))
            return
        end
        local k, err = ns.Org.Decode(text)
        if not k then
            ns:Print("Import failed: " .. err .. ".")
            return
        end
        local ok, why = ns.Org:Apply(k, "import")
        if ok then
            ns:Print(("Imported the %s org key (rev %d)."):format(k.org, k.rev))
            if not ns.Org:MyGuildInOrg() then
                ns:Print("Your guild is not listed in this key yet. Ask the org admin to add it.")
            end
        else
            ns:Print("Did not import: " .. tostring(why) .. ".")
        end
    end, nil, atLogin)
end

-- Only the org admin exports the key: a pasted key is how a new guild joins.
function UI:ShowExport()
    local k = ns.Org:Get()
    if not k then
        ns:Print("No org key to export.")
        return
    end
    if not ns.Org:CanManage() then
        ns:Print("Only the org admin can export the org key. Inside your guild, officers share it automatically.")
        return
    end
    local hint = k.oc
        and "Copy with Ctrl+C. This key includes the officer channel: give it only to guild leaders."
        or "Copy with Ctrl+C. This is a member key (no officer channel)."
    UI:ShowText("Export org key", hint, ns.Org.Encode(k), nil, true)
end

function UI:SendKeyToTarget()
    local name = UnitExists("target") and UnitIsPlayer("target") and GetUnitName("target", true)
    if name then
        local ok, err = ns.Org:SendFullKey(name)
        ns:Print(ok and ("Offered the org key to " .. ns.ShortName(name) .. ".") or err)
        return
    end
    UI:ShowText("Send org key", "Target the player and press the button again, or type their full character name.", "", function(text)
        text = ns.Trim(text)
        if text == "" then return end
        local ok, err = ns.Org:SendFullKey(text)
        ns:Print(ok and ("Offered the org key to " .. text .. ".") or err)
    end)
end

function UI:PromptCreate()
    UI:ShowText("Create org key", "Name of the organization. You become the org admin; your guild is added with rank 1 as officer.", "RUIN", function(name)
        UI:ShowText("Key phrase (optional)", "A word or phrase members type under Import key to join (6 to 40 characters), like  dragons eat at dawn.\nLeave it empty for a random key (safer; shared with Export key or Send key to target).", "", function(phrase)
            local ok, err = ns.Org:Create(name, phrase)
            ns:Print(ok and "Org key created. Add the other guilds next." or err)
        end)
    end, true)
end

function UI:PromptAddGuild()
    UI:ShowText("Add guild", "Guild name, lowest officer rank, short tag. Example:  Ashen Order, 1, Ashen\nRank 0 is the guild master, 1 the next rank down, and so on.", "", function(text)
        local name, rank, tag = ns.ParseGuildSpec(text)
        local ok, err = ns.Org:AddGuild(name, rank, tag)
        ns:Print(ok and ("Added " .. name .. ".") or err)
    end)
end

-- The admin's "Choose new key": a new key phrase, or a random key.
function UI:PromptNewKey()
    if not ns.Org:CanManage() then return ns:Print("Only the org admin can choose a new key.") end
    UI:ShowText("Choose new key", "Type a new key phrase (6 to 40 characters) that members type under Import key to join, or leave it empty for a new random key.\nEveryone gets new channels: officers online get the new key at once and pass it on; members offline right now need the new phrase or key.",
        ns.Org:Phrase() or "", function(text)
        local ph, err
        if ns.Trim(text or "") ~= "" then
            ph, err = ns.Org.CheckPhrase(text)
            if not ph then return ns:Print(err) end
        end
        UI:ShowConfirm("Choose new key", ph and ("Change the org's key to the phrase\n\n%s\n\nThe old key and phrase stop working."):format(ns.Escape(ph))
            or "Change the org's key to a new random key?\n\nThe old key and phrase stop working.", function()
            local ok, e = ns.Org:ChooseNewKey(ph)
            -- the phrase itself stays off chat (someone may be streaming); Settings > Org shows it on request
            ns:Print(ok and (ph and "New key phrase set. See it under Settings > Org with Show key phrase." or "New random org key set.") or e)
            UI:Refresh()
        end)
    end, true)
end
UI.PromptRotate = UI.PromptNewKey

-- The admin: lock characters out of the officer channel (new officer channel
-- for everyone else).
function UI:PromptLockOut()
    if not ns.Org:CanManage() then return ns:Print("Only the org admin can lock someone out of the officer channel.") end
    UI:ShowText("Lock out of the officer channel", "The characters to lock out (one per line or comma separated): demoted officers, people who left. A new officer channel goes by whisper to every other officer RUIN knows; offline officers get it from an officer of their guild.",
        "", function(text)
            local names = {}
            for n in tostring(text or ""):gmatch("[^,\n]+") do
                n = ns.Trim(n)
                if n ~= "" then names[#names + 1] = n end
            end
            if #names == 0 then return end
            local ok, err = ns.Org:RotateOfficerChannel(names)
            ns:Print(ok and ("New officer channel made without " .. table.concat(names, ", ") .. ".") or err)
        end, true)
end

-- Anyone: leave the org (this account drops the key and won't take it back
-- from guild officers until you import it again).
function UI:PromptLeaveOrg()
    local k = ns.Org:Get()
    if not k then return ns:Print("You're not in an org.") end
    if ns.Org:IsAdmin() then
        return ns:Print("You're the org admin: hand the admin over first (Settings > Org > Transfer admin), or disband the org (/ruin disband).")
    end
    UI:ShowConfirm("Leave the org", ("Leave %s?\n\nRUIN drops the org key on every character of this account and leaves the org's channels. Your guild's officers won't hand it back on their own: to return, import the key or the key phrase again.")
        :format(ns.Escape(k.org)), function()
        local ok, res = ns.Org:Leave()
        ns:Print(ok and ("You left " .. res .. ". Import a key to join again.") or res)
        UI:Refresh()
    end)
end

-- The admin: disband the org for everyone.
function UI:PromptDisbandOrg()
    local k = ns.Org:Get()
    if not k then return ns:Print("You're not in an org.") end
    if not ns.Org:IsAdmin() then return ns:Print("Only the org admin can disband the org. To leave it yourself: /ruin leave.") end
    UI:ShowText("Disband the org", ("This ends %s for everyone: every member's RUIN drops the org key and leaves its channels, and nobody can undo it (a new org needs a new key).\nType the org's name to confirm."):format(k.org),
        "", function(text)
            if ns.Trim(text or "") ~= k.org then return ns:Print("The name didn't match; the org stays.") end
            local ok, res = ns.Org:Disband()
            ns:Print(ok and ("Disbanded " .. res .. ". Members online drop the key now; the rest when they next meet one who did.") or res)
            UI:Refresh()
        end, true)
end

-- The admin hands the org admin over to another player (they must accept).
function UI:PromptTransferAdmin()
    if not ns.Org:IsAdmin() then return ns:Print("Only the org admin can hand the admin over.") end
    local suggest = ""
    if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then
        local n, realm = UnitName("target")
        suggest = (realm and realm ~= "") and (n .. "-" .. realm) or (n or "")
    end
    UI:ShowText("Transfer admin", "The character to become the org admin. They must be online, with RUIN, in one of the org's guilds, and accept.\nYou stop being the admin once they do.",
        suggest, function(text)
            local name = ns.Trim(text or "")
            if name == "" then return end
            UI:ShowConfirm("Transfer admin", ("Hand the org admin over to %s?\n\nWhen they accept, they manage the org key and you no longer can.")
                :format(ns.Escape(name)), function()
                local ok, err = ns.Org:OfferAdmin(name)
                ns:Print(ok and ("Asked " .. name .. " to take over the org admin. It changes hands when they accept.") or err)
            end)
        end, true)
end

-- The admin names (or replaces, or removes) the Technical Officer.
function UI:PromptTech()
    if not ns.Org:IsAdmin() then return ns:Print("Only the org admin can name the Technical Officer.") end
    local cur = ns.Org:TechNames()[1]
    local suggest = ""
    if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then
        local n, realm = UnitName("target")
        suggest = (realm and realm ~= "") and (n .. "-" .. realm) or (n or "")
    end
    UI:ShowText("Technical Officer", "The character to be the org's Technical Officer: they help run the org with nearly all the admin's tools, but can't hand over the admin, remove guilds or disband the org. If you're away 30 days, they can take the admin over.\nThey must be online, with RUIN, in one of the org's guilds, and accept."
        .. (cur and ("\n" .. ns.ShortName(cur) .. " is the Technical Officer now: a new name replaces them; type  remove  to remove them.") or ""),
        suggest, function(text)
            local name = ns.Trim(text or "")
            if name == "" then return end
            if cur and name:lower() == "remove" then
                UI:ShowConfirm("Remove the Technical Officer", ("Remove %s as the org's Technical Officer?\n\nThey lose the org's settings at once."):format(ns.ShortName(cur)), function()
                    local ok, res = ns.Org:RemoveTech()
                    ns:Print(ok and (ns.ShortName(res or cur) .. " is no longer the org's Technical Officer.") or res)
                    UI:Refresh()
                end)
                return
            end
            local ok, err = ns.Org:OfferTech(name)
            ns:Print(ok and ("Asked " .. name .. " to be the org's Technical Officer.") or err)
        end, true)
end

-- The Technical Officer takes the admin over (the admin away 30 days).
function UI:PromptClaimAdmin()
    if not ns.Org:IsTech() then return ns:Print("Only the Technical Officer can take over the org admin.") end
    if not ns.Org:CanClaimAdmin() then
        local _, err = ns.Org:ClaimAdmin()
        return ns:Print(err)
    end
    local k = ns.Org:Get()
    UI:ShowConfirm("Take over the org admin", ("The %s org admin hasn't been on for %d days.\n\nBecome the org admin? Every member's RUIN follows you, and the org has no Technical Officer until you name one.")
        :format(k.org, ns.Org:AdminAwayDays() or 30), function()
        local ok, err = ns.Org:ClaimAdmin()
        ns:Print(ok and "You are now the org admin. Save your recovery code: Settings > Org > Recovery code." or err)
        UI:Refresh()
    end)
end

function UI:PromptLinks()
    if not ns.Org:CanManage() then
        ns:Print("Only the org admin sets the community links. They reach everyone with the org key.")
        return
    end
    UI:ShowText("RUIN community links", "One link per line as  Name = address  (up to 8). Example:\nDiscord = https://discord.gg/yourcode     Keep donation links (Patreon) on the website: Blizzard's add-on rules forbid them in game.",
        ns.Org.LinksText(), function(text)
            local list, bad = ns.Org.ParseLinks(text)
            if #list == 0 and #bad > 0 then
                return ns:Print("Couldn't find an address on any line, so the links weren't changed. Write each as  Name = https://...")
            end
            local ok, err = ns.Org:SetLinks(list)
            if not ok then return ns:Print(err) end
            ns:Print(#list == 0 and "Community links cleared for the whole org."
                or ("Community links updated for the whole org (%d)."):format(#list))
            if #bad > 0 then ns:Print("Skipped (no address found): " .. table.concat(bad, " / ")) end
            UI:Refresh()
        end)
end

function UI:CopyLink(label, url)
    UI:ShowText(label, "Press Ctrl+C to copy, then paste it into your browser or Discord.", url, nil, true)
end

---------------------------------------------------------------------------
-- Overlord Forever: RUIN works beside it rather than duplicating its
-- campaign. It is found in the game's AddOns list (any addon whose folder
-- or title says "Overlord"), so it counts as installed however and whenever
-- it registers its chat command. /ov is only needed to open it.
---------------------------------------------------------------------------
local ovIndex, ovListAt -- where it sits in the AddOns list; when the list was last read
local ovSlash           -- its /ov handler, once found

local function plainTitle(t)
    t = tostring(t or "")
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|T.-|t", "")
    return t
end

local function addonApi()
    local C = C_AddOns
    return (C and C.GetNumAddOns) or GetNumAddOns, (C and C.GetAddOnInfo) or GetAddOnInfo,
        (C and C.IsAddOnLoaded) or IsAddOnLoaded
end

-- Returns the AddOns-list entry for Overlord: { index, name, title, loaded, reason } or nil.
local function overlordEntry()
    local num, info, loaded = addonApi()
    if not (num and info) then return nil end
    local function entry(i)
        local ok, name, title, _, _, reason = pcall(info, i)
        if not ok or type(name) ~= "string" then return nil end
        local t = plainTitle(title)
        if not (name:lower():find("overlord", 1, true) or t:lower():find("overlord", 1, true)) then return nil end
        local isLoaded = false
        if loaded then
            local ok2, l = pcall(loaded, i)
            isLoaded = ok2 and l and true or false
        end
        return { index = i, name = name, title = t, loaded = isLoaded, reason = reason }
    end
    if ovIndex then
        local e = entry(ovIndex)
        if e then return e end
        ovIndex = nil
    end
    -- not found yet: read the list at most every 5 seconds (and straight after any addon loads)
    if ovListAt and GetTime() - ovListAt < 5 then return nil end
    ovListAt = GetTime()
    local ok, n = pcall(num)
    if not ok or type(n) ~= "number" then return nil end
    for i = 1, n do
        local e = entry(i)
        if e then
            ovIndex = i
            return e
        end
    end
    return nil
end
ns:RegisterEvent("ADDON_LOADED", function() ovListAt = nil end)

-- Overlord's chat-command handler (/ov or /overlord), or nil.
local function overlordSlash()
    if ovSlash then return ovSlash end
    if type(SlashCmdList) ~= "table" then return nil end
    -- the game remembers commands it has already run
    if type(hash_SlashCmdList) == "table" then
        local fn = hash_SlashCmdList["/OV"] or hash_SlashCmdList["/OVERLORD"]
        if type(fn) == "function" then ovSlash = fn; return fn end
    end
    for key, fn in pairs(SlashCmdList) do
        local i = 1
        while type(key) == "string" do
            local cmd = _G["SLASH_" .. key .. i]
            if type(cmd) ~= "string" then break end
            local c = cmd:lower()
            if c == "/ov" or c == "/overlord" then
                if type(fn) == "function" then ovSlash = fn; return fn end
                break
            end
            i = i + 1
        end
    end
    return nil
end

-- "loaded", "off" (in the AddOns list but not running: switched off, or waiting to load) or nil.
function UI:OverlordState()
    local e = overlordEntry()
    if e and e.loaded then return "loaded", e end
    if overlordSlash() then return "loaded", e end
    if e then return "off", e end
    return nil
end

-- Kept for modules and tests: something non-nil when Overlord is running.
function UI:FindOverlord()
    local state = UI:OverlordState()
    if state == "loaded" then return overlordSlash() or true end
    return nil
end

-- Runs "/ov show": through Overlord's handler when it can be found, otherwise
-- by sending the command through the chat box like a typed command.
local function sendTyped(text)
    local eb = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
        or (ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend())
        or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    local send = ChatEdit_SendText or (ChatFrameUtil and ChatFrameUtil.SendText)
    if not (eb and eb.SetText and send) then return false end
    local ok = pcall(function()
        eb:SetText(text)
        send(eb, 0)
    end)
    return ok
end

function UI:OpenOverlord()
    local state, e = UI:OverlordState()
    if state == "off" then
        return ns:Print("Overlord Forever is in your AddOns list but not loaded" ..
            (e and e.reason and e.reason ~= "" and (" (" .. tostring(e.reason):lower():gsub("_", " ") .. ")") or "") ..
            ". Turn it on in the AddOns list and reload.")
    elseif not state then
        return ns:Print("Overlord Forever isn't installed.")
    end
    if InCombatLockdown and InCombatLockdown() then return ns:Print("Open Overlord after combat.") end
    local fn = overlordSlash()
    if fn then
        local ok, err = pcall(fn, "show")
        if ok then return end
        ns:Debug("Overlord /ov show failed: " .. tostring(err))
    end
    if not sendTyped("/ov show") then ns:Print("Type /ov show to open Overlord.") end
end

-- /ruin overlord: what RUIN can see of it.
function UI:PrintOverlord()
    ovListAt = nil
    local state, e = UI:OverlordState()
    if e then
        ns:Print(("Overlord: AddOns list entry %q (%s), %s%s."):format(e.name, e.title ~= "" and e.title or "no title",
            e.loaded and "loaded" or "not loaded", (not e.loaded and e.reason) and (", " .. tostring(e.reason)) or ""))
    else
        ns:Print("Overlord: no addon with \"Overlord\" in its folder name or title is in the AddOns list.")
    end
    ns:Print("Overlord /ov command: " .. (overlordSlash() and "found." or "not found."))
    ns:Print("RUIN treats it as: " .. (state == "loaded" and "installed and running." or state == "off" and "installed, not loaded." or "not installed."))
end

---------------------------------------------------------------------------
-- Guild page: who's online, the message of the day, community links
---------------------------------------------------------------------------
local STATUS = { [0] = { "Online", "good" }, [1] = { "Away", "warn" }, [2] = { "Busy", "bad" } }

local function className(class, fallback)
    if fallback and fallback ~= "" then return fallback end
    local names = LOCALIZED_CLASS_NAMES_MALE
    if names and class and names[class] then return names[class] end
    return class and (class:sub(1, 1) .. class:sub(2):lower()) or ""
end

-- Everyone online with RUIN across the org (you, your guildmates and the
-- other guilds' members), for the Overview. The full rosters are on Roster.
function UI:GuildRows()
    local rows, guilds = {}, {}
    local k = ns.Org:Get()
    for _, p in ipairs(ns.Presence:GetOnlineList()) do
        local gi = k and p.guild and k.guilds[p.guild]
        rows[#rows + 1] = { name = p.name, class = p.class, level = p.level, zone = p.zone, status = tonumber(p.status) or 0,
                            guild = p.guild, own = p.guild == ns.guildName, tag = (gi and gi.tag) or p.guild,
                            version = p.version, self = p.self }
        if p.guild then guilds[p.guild] = true end
    end
    table.sort(rows, function(a, b)
        if a.own ~= b.own then return a.own == true end
        if (a.guild or "") ~= (b.guild or "") then return (a.guild or "") < (b.guild or "") end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    local ng = 0
    for _ in pairs(guilds) do ng = ng + 1 end
    return rows, { ruin = #rows, guilds = ng }
end

local function channelDot(scope)
    if ns.Comms:IsJoined(scope) then return GREEN .. "connected|r" end
    if ns.Comms:HasChannel(scope) then return YELLOW .. "joining|r" end
    return GREY .. "off|r"
end

local buildGuildOverview

-- Guild page: Overview (who's online, join requests, MOTD, links, Overlord),
-- Census (every guild's numbers), Roster (every guild's members), People
-- (hierarchy, offices, inactive...), Chat, the Watch (reports and
-- moderation) and Bank. They live in Census.lua, Guild.lua, People.lua,
-- Watch.lua and Bank.lua.
local GUILD_TABS = { "Overview", "Census", "Roster", "People", "Chat", "Watch", "Bank", "Welcome" }
local function buildGuildPanel(p)
    guild.tabs = Wd.SubTabs(p, GUILD_TABS, function(i, name)
        if name == "Roster" then ns.GuildUI.RefreshRoster()
        elseif name == "Chat" then ns.GuildUI.RefreshChat()
        elseif name == "Census" then ns.Census:Refresh()
        elseif name == "People" then ns.People:Refresh()
        elseif name == "Watch" then ns.Watch:Refresh()
        elseif name == "Bank" then ns.Bank:Refresh()
        elseif name == "Welcome" then if ns.Welcome then ns.Welcome.Refresh() end
        else UI:Refresh() end
    end)
    buildGuildOverview(guild.tabs.pages[1])
    ns.GuildUI.BuildCensus(guild.tabs.pages[2])
    ns.GuildUI.BuildRoster(guild.tabs.pages[3])
    ns.GuildUI.BuildPeople(guild.tabs.pages[4])
    guild.chat = ns.GuildUI.BuildChatView(guild.tabs.pages[5], false)
    ns.GuildUI.BuildWatch(guild.tabs.pages[6])
    ns.GuildUI.BuildBank(guild.tabs.pages[7])
    if ns.Welcome then ns.Welcome.Build(guild.tabs.pages[8]) end
    guild.tabs:Select(1)
    UI:UpdateGuildTabs()
end

-- The Watch tab is for officers and the org admin only; members report
-- through the right-click menu, People, chat lines or /ruin report.
function UI:UpdateGuildTabs()
    if guild.tabs then guild.tabs:SetTabShown(6, ns.Watch:IsModerator()) end
end
ns:Subscribe("KEY_CHANGED", function() UI:UpdateGuildTabs() end)
ns:Subscribe("ROSTER_UPDATED", function() UI:UpdateGuildTabs() end)
ns:Subscribe("GUILD_CHANGED", function() UI:UpdateGuildTabs() end)

-- By index or name ("Roster", "Watch"...).
function UI:SelectGuildTab(i)
    if type(i) == "string" then
        local want = i:lower()
        for j, n in ipairs(GUILD_TABS) do if n:lower() == want then i = j end end
    end
    if guild.tabs and not (guild.tabs.hidden and guild.tabs.hidden[i]) then guild.tabs:Select(i) end
end

-- Open the RUIN window on a Guild sub-tab.
function UI:OpenGuildTab(name)
    UI:OpenTab("Guild")
    UI:SelectGuildTab(name)
end

buildGuildOverview = function(p)
    guild.page = p
    guild.orgLine = Wd.Label(p, "", "GameFontHighlightSmall")
    guild.orgLine:SetPoint("TOPLEFT", 2, 0)
    guild.orgLine:SetPoint("RIGHT", p, "RIGHT", -2, 0)
    guild.orgLine:SetWordWrap(false)

    -- Left: who's online
    local left = Wd.Card(p)
    left:SetPoint("TOPLEFT", 0, -20)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(392)
    guild.rosterHeader = Wd.Header(left, "Online with RUIN")
    guild.rosterHeader:SetPoint("TOPLEFT", 10, -8)
    guild.rosterCount = Wd.Label(left, "", "GameFontHighlightSmall")
    guild.rosterCount:SetPoint("LEFT", guild.rosterHeader, "RIGHT", 8, 0)
    guild.rosterCount:SetTextColor(P.sub[1], P.sub[2], P.sub[3])
    guild.roster = Wd.List(left, 24, function(row)
        row.icon = Wd.Label(row, "")
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = Wd.Label(row, "")
        row.name:SetPoint("LEFT", 26, 0)
        row.name:SetWidth(112)
        row.name:SetWordWrap(false)
        row.level = Wd.Label(row, "", "GameFontHighlightSmall")
        row.level:SetPoint("LEFT", 140, 0)
        row.level:SetWidth(22)
        row.zone = Wd.Label(row, "", "GameFontHighlightSmall")
        row.zone:SetPoint("LEFT", 166, 0)
        row.zone:SetWidth(120)
        row.zone:SetWordWrap(false)
        row.badge = Wd.Label(row, "", "GameFontHighlightSmall")
        row.badge:SetPoint("RIGHT", -6, 0)
        row.badge:SetWidth(70)
        row.badge:SetJustifyH("RIGHT")
        row.badge:SetWordWrap(false)
        row.decline = Wd.Button(row, "Decline", 60)
        row.decline:SetPoint("RIGHT", -2, 0)
        row.invite = Wd.Button(row, "Invite", 56)
        row.invite:SetPoint("RIGHT", row.decline, "LEFT", -4, 0)
    end, function(row, r)
        row.invite:SetShown(r.ask == true); row.decline:SetShown(r.ask == true); row.badge:SetShown(not r.ask)
        if r.ask then
            row.icon:SetText(Wd.ClassIcon(r.class, 16))
            row.name:SetText(Wd.ClassName(r.name, r.class))
            row.level:SetText(r.level and tostring(r.level) or "")
            row.zone:SetText(C.gold .. "asks to join|r")
            row.invite:SetScript("OnClick", function() local ok, e = ns.Recruit:Invite(r.name); if not ok then ns:Print(e) end end)
            row.decline:SetScript("OnClick", function() ns.Recruit:Decline(r.name) end)
            row.tip = function(tt)
                tt:AddLine(ns.Escape(ns.ShortName(r.name)) .. " asks to join")
                if r.m and r.m ~= "" then tt:AddLine(ns.Escape(r.m), 0.9, 0.9, 0.9, true) end
                tt:AddLine("Asked " .. Wd.Ago(math.max(60, (GetServerTime and GetServerTime() or time()) - (r.t or 0))) .. " ago.", 0.6, 0.7, 0.8)
            end
            return
        end
        row.icon:SetText(Wd.ClassIcon(r.class, 16))
        local st = STATUS[r.status or 0]
        row.name:SetText(Wd.ClassName(r.name, r.class) .. ((r.status or 0) > 0 and st and (" " .. Wd.Hex(st[2]) .. "(" .. st[1] .. ")|r") or ""))
        row.level:SetText(r.level and tostring(r.level) or "")
        row.zone:SetText(GREY .. ns.Escape(r.zone or "") .. "|r")
        row.badge:SetText((r.own and GREEN or C.gold) .. "[" .. ns.Escape(r.tag or "?") .. "]|r")
        row.tip = function(tt)
            tt:AddLine(ns.Escape(ns.ShortName(r.name)) .. (r.self and "  (you)" or ""))
            tt:AddLine(("Level %s %s"):format(tostring(r.level or "?"), className(r.class)), 0.8, 0.8, 0.8)
            if r.zone and r.zone ~= "" then tt:AddLine(r.zone, 0.8, 0.8, 0.8) end
            tt:AddLine(ns.Escape(r.guild or "?") .. (r.version and ("  ·  RUIN " .. r.version) or ""), 0.6, 0.7, 0.8)
        end
    end)
    guild.roster:SetEmptyText("Nobody is connected with RUIN yet.")
    guild.roster.frame:SetPoint("TOPLEFT", left, "TOPLEFT", 6, -30)
    guild.roster.frame:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -26, 24)
    guild.leftCard = left
    -- not in one of the org's guilds yet: the Join screen takes this card's place
    guild.join = Wd.Card(p)
    guild.join:SetAllPoints(left)
    guild.join:SetFrameLevel(left:GetFrameLevel() + 5)
    ns.GuildUI.BuildJoin(guild.join)
    guild.join:Hide()
    local together = Wd.Label(left, "Because great games are better together.", "GameFontHighlightSmall")
    together:SetPoint("BOTTOM", left, "BOTTOM", 0, 7)
    together:SetTextColor(P.glow[1], P.glow[2], P.glow[3])

    -- Right column
    local motd = Wd.Card(p)
    motd:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    motd:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    motd:SetHeight(112)
    local mh = Wd.Header(motd, "Guild message of the day")
    mh:SetPoint("TOPLEFT", 10, -8)
    guild.editMotd = Wd.Button(motd, "Edit", 56, function()
        local cur = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
        UI:ShowText("Guild message of the day", "Everyone in the guild sees it when they log in (up to 128 characters).", cur, function(text)
            ns.Guild:SetMOTD(text)
        end)
    end)
    guild.editMotd:SetPoint("TOPRIGHT", -8, -6)
    guild.motd = Wd.Label(motd, "", "GameFontHighlightSmall")
    guild.motd:SetPoint("TOPLEFT", 12, -30)
    guild.motd:SetPoint("RIGHT", motd, "RIGHT", -12, 0)
    guild.motd:SetJustifyV("TOP")
    guild.motd:SetHeight(58)
    if guild.motd.SetSpacing then guild.motd:SetSpacing(2) end
    local sig = Wd.Label(motd, "- Leadership", "GameFontHighlightSmall")
    sig:SetPoint("BOTTOMRIGHT", -12, 8)
    sig:SetTextColor(P.sub[1], P.sub[2], P.sub[3])

    local links = Wd.Card(p)
    links:SetPoint("TOPLEFT", motd, "BOTTOMLEFT", 0, -10)
    links:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 88)     -- down to the Overlord card (78 tall, 10 apart)
    local lh = Wd.Header(links, "RUIN community links")
    lh:SetPoint("TOPLEFT", 10, -8)
    guild.editLinks = Wd.Button(links, "Edit", 56, function() UI:PromptLinks() end)
    guild.editLinks:SetPoint("TOPRIGHT", -8, -6)
    guild.linkRows = {}
    for i = 1, 6 do
        local row = CreateFrame("Frame", nil, links)
        row:SetHeight(24)
        row:SetPoint("TOPLEFT", 10, -30 - (i - 1) * 26)
        row:SetPoint("RIGHT", links, "RIGHT", -10, 0)
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetSize(8, 8)
        row.dot:SetPoint("LEFT", 2, 0)
        row.dot:SetColorTexture(P.glow[1], P.glow[2], P.glow[3], 1)
        row.dot:SetRotation(math.pi / 4)
        row.label = Wd.Label(row, "")
        row.label:SetPoint("LEFT", 18, 0)
        row.label:SetWidth(110)
        row.label:SetWordWrap(false)
        row.url = Wd.Label(row, "", "GameFontHighlightSmall")
        row.url:SetPoint("LEFT", 130, 0)
        row.url:SetPoint("RIGHT", row, "RIGHT", -60, 0)
        row.url:SetWordWrap(false)
        row.url:SetTextColor(P.sub[1], P.sub[2], P.sub[3])
        row.copy = Wd.Button(row, "Copy", 52)
        row.copy:SetPoint("RIGHT", 0, 0)
        row:Hide()
        guild.linkRows[i] = row
    end
    guild.linksEmpty = Wd.Label(links, "", "GameFontDisableSmall")
    guild.linksEmpty:SetPoint("TOPLEFT", 12, -34)
    guild.linksEmpty:SetPoint("RIGHT", links, "RIGHT", -12, 0)

    -- Overlord Forever: one short line of state; the button sits on the header line.
    -- Overlord at the bottom of the right column (level with the online
    -- list); the links card takes the room between it and the message
    local ov = Wd.Card(p)
    ov:SetPoint("TOPLEFT", links, "BOTTOMLEFT", 0, -10)
    ov:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    ov:SetHeight(78)
    local oh = Wd.Header(ov, "Overlord Forever")
    oh:SetPoint("TOPLEFT", 10, -8)
    guild.ovButton = Wd.Button(ov, "Open Overlord", 112, function() UI:OpenOverlord() end)
    guild.ovButton:SetPoint("TOPRIGHT", -8, -6)
    guild.ovText = Wd.Label(ov, "", "GameFontHighlightSmall")
    guild.ovText:SetPoint("TOPLEFT", 12, -32)
    guild.ovText:SetPoint("RIGHT", ov, "RIGHT", -12, 0)
    guild.ovText:SetJustifyV("TOP")
    if guild.ovText.SetSpacing then guild.ovText:SetSpacing(2) end


    p:SetScript("OnShow", function() UI:Refresh() end)
    UI:Refresh()
end

local function refreshGuild()
    if not (guild.page and guild.page:IsVisible()) then return end
    local k = ns.Org:Get()
    local parts = {}
    if k then
        local n = 0
        for _ in pairs(k.guilds) do n = n + 1 end
        parts[#parts + 1] = C.gold .. ns.Escape(k.org) .. "|r"
        parts[#parts + 1] = ("%d guild%s"):format(n, n == 1 and "" or "s")
        parts[#parts + 1] = "Org chat " .. channelDot("ORG")
        if ns.Org:AmOfficer() then parts[#parts + 1] = "Officer chat " .. channelDot("OFFICERS") end
    else
        parts[#parts + 1] = RED .. "No org key yet.|r An officer shares it automatically, or import it under Settings."
    end
    guild.orgLine:SetText(table.concat(parts, GREY .. "   ·   |r"))

    local rows, counts = UI:GuildRows()
    local asks = ns.Recruit:Asks()
    for i = #asks, 1, -1 do
        local a = asks[i]
        table.insert(rows, 1, { ask = true, name = a.name, class = a.c, level = a.l, m = a.m, t = a.t })
    end
    guild.rosterCount:SetText(("%d in %d guild%s%s"):format(counts.ruin, counts.guilds, counts.guilds == 1 and "" or "s",
        #asks > 0 and (C.gold .. "  ·  " .. #asks .. " asking to join|r") or "  ·  everyone: Roster tab"))
    guild.roster:SetItems(rows)
    local needJoin = ns.Recruit:Needed()
    guild.join:SetShown(needJoin)
    guild.leftCard:SetShown(not needJoin)
    if needJoin then ns.Recruit:RefreshJoin() end

    local text = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
    guild.motd:SetText((text and text ~= "") and ns.Escape(text) or (GREY .. "No message of the day.|r"))
    guild.editMotd:SetShown(ns.Guild:Can("motd"))

    local list = ns.Org:GetLinks()
    for i, row in ipairs(guild.linkRows) do
        local l = list[i]
        if l then
            row.label:SetText(ns.Escape(l.label))
            row.url:SetText(ns.Escape(l.url))
            row.copy:SetScript("OnClick", function() UI:CopyLink(l.label, l.url) end)
            row:Show()
        else
            row:Hide()
        end
    end
    guild.linksEmpty:SetText(#list == 0 and "No links yet. The org admin adds Discord, the website and streams with Edit (or /ruin key links)." or "")
    guild.editLinks:SetShown(ns.Org:CanManage())

    local ovState = UI:OverlordState()
    if ovState == "loaded" then
        guild.ovText:SetText("Installed. The faction-wide campaign and keeps run on Overlord; RUIN Warfront adds RUIN's radar, Kill on Sight, bounties and Most Wanted.")
        guild.ovButton:Show()
    elseif ovState == "off" then
        guild.ovText:SetText(GREY .. "Installed but switched off. Turn it on in the AddOns list and reload; RUIN uses it for the faction-wide campaign and keeps.|r")
        guild.ovButton:Hide()
    else
        guild.ovText:SetText(GREY .. "Not installed. RUIN uses it for the faction-wide campaign and keeps; get it on CurseForge.|r")
        guild.ovButton:Hide()
    end
end

---------------------------------------------------------------------------
-- Settings page: the org key, display options, about
---------------------------------------------------------------------------
local refreshSettings

-- Rank names of your own guild ("0  Guild Master"); numbers for other guilds.
local function rankLabel(guildName, rank)
    rank = tonumber(rank) or 0
    local name
    if guildName == ns.guildName and GuildControlGetRankName then
        local ok, n = pcall(GuildControlGetRankName, rank + 1)
        if ok and type(n) == "string" and n ~= "" then name = n end
    end
    return name and (rank .. "  " .. name) or ("Rank " .. rank)
end

-- The org admin's list of guilds: pick one to rename it, change which ranks
-- count as officers, change its tag, or remove it from the org.
local function buildGuildAdmin(parent, anchor)
    local card = Wd.Card(parent)
    card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
    settings.guildCardAnchor = anchor
    card:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    local h = Wd.Header(card, "Guilds in the org")
    h:SetPoint("TOPLEFT", 10, -8)
    local hint = Wd.Label(card, GREY .. "Org admin only. Pick a guild to change it.|r", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", h, "RIGHT", 10, 0)
    settings.guildList = Wd.List(card, 26, function(row)
        row.name = Wd.Label(row, "")
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetWidth(170)
        row.name:SetWordWrap(false)
        row.info = Wd.Label(row, "", "GameFontHighlightSmall")
        row.info:SetPoint("LEFT", 182, 0)
        row.info:SetWidth(120)
        row.info:SetWordWrap(false)
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function(self)
            if self.g then settings.gSel = self.g.name; settings.gEdit = nil; refreshSettings() end
        end)
    end, function(row, g)
        row.g = g
        local on = settings.gSel == g.name
        row.name:SetText((on and C.gold or C.white) .. ns.Escape(g.name) .. "|r" .. (g.name == ns.guildName and (GREY .. "  (yours)|r") or ""))
        row.info:SetText(GREY .. "[" .. ns.Escape(g.tag or "") .. "]  officers 0-" .. tostring(g.o) .. "|r")
    end)
    settings.guildList.frame:SetPoint("TOPLEFT", 6, -30)
    settings.guildList.frame:SetPoint("BOTTOMLEFT", 6, 8)
    settings.guildList.frame:SetWidth(320)

    local ed = CreateFrame("Frame", nil, card)
    ed:SetPoint("TOPLEFT", 352, -30)
    ed:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 8)
    local function label(text, y)
        local l = Wd.Label(ed, GREY .. text .. "|r", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 0, y)
        return l
    end
    label("Guild name (exactly as in game)", 0)
    settings.gName = Wd.EditBox(ed, 220)
    settings.gName:SetPoint("TOPLEFT", 0, -14)
    label("Short tag shown in chat", -44)
    settings.gTag = Wd.EditBox(ed, 120)
    settings.gTag:SetPoint("TOPLEFT", 0, -58)
    label("Officers are ranks 0 to", -88)
    settings.gRank = Wd.Dropdown(ed, 200, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 },
        function() return settings.gRankValue end, function(v) settings.gRankValue = v end)
    settings.gRank.format = function(v) return rankLabel(settings.gSel, v) end
    settings.gRank.tipTitle = "The lowest guild rank that counts as officer (0 is the guild master)"
    settings.gRank:SetPoint("TOPLEFT", 0, -102)
    settings.gSave = Wd.Button(ed, "Save changes", 116, function()
        local old = settings.gSel
        if not old then return end
        local new = ns.Trim(settings.gName:GetText() or "")
        local function save()
            local ok, err = ns.Org:EditGuild(old, new, settings.gRankValue, settings.gTag:GetText())
            if ok then
                settings.gSel = new
                ns:Print(("Saved %s. Every RUIN member gets the change with the org key."):format(new))
            else
                ns:Print(err)
            end
            refreshSettings()
        end
        if new ~= old then
            UI:ShowConfirm("Rename guild", ("Rename %s to %s in the org key?\n\nThe name must match the in-game guild name exactly, or that guild's members lose the org connection.")
                :format(ns.Escape(old), ns.Escape(new)), save)
        else
            save()
        end
    end)
    settings.gSave:SetPoint("TOPLEFT", 0, -140)
    settings.gRemove = Wd.Button(ed, "Remove guild", 116, function()
        local name = settings.gSel
        if not name then return end
        UI:ShowConfirm("Remove guild from the org", (ns.Org:Phrase()
            and "Remove %s from the RUIN org?\n\nIts members lose the org chat and modules' sharing. The officer channel gets a new password. They still know the key phrase: choose a new key phrase if they shouldn't be able to listen in."
            or "Remove %s from the RUIN org?\n\nIts members lose the org chat and modules' sharing. The org's channels get new passwords; officers online get the new key automatically, offline guild leaders need it sent again.")
            :format(ns.Escape(name)), function()
            local ok, err = ns.Org:RemoveGuild(name)
            ns:Print(ok and ("Removed " .. name .. " from the org.") or err)
            settings.gSel = nil
            refreshSettings()
        end)
    end)
    settings.gRemove:SetPoint("LEFT", settings.gSave, "RIGHT", 6, 0)
    settings.gEditor = ed
    settings.guildCard = card
end

-- Feedback: a box to write in, and a link that opens a new GitHub issue
-- with the text filled in (addons can't reach the internet themselves).
local function buildFeedback(page)
    local FB = ns.Feedback
    local card = Wd.Card(page)
    card:SetPoint("TOPLEFT", 0, 0)
    card:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    card:SetHeight(264)
    settings.fbCard = card
    local h = Wd.Header(card, "Send feedback")
    h:SetPoint("TOPLEFT", 10, -8)
    local hint = Wd.Label(card, GREY .. "Bugs, ideas, questions: they go to the Companion App's GitHub as an issue.|r", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", h, "RIGHT", 10, 0)
    settings.fbCat = "Bug"
    local cat = Wd.Dropdown(card, 140, FB.CATEGORIES, function() return settings.fbCat end, function(v) settings.fbCat = v end, "Type: ")
    cat:SetPoint("TOPLEFT", 10, -32)
    cat.tipTitle = "What kind of feedback this is"

    -- a multi-line box
    local box = CreateFrame("Frame", nil, card)
    box:SetPoint("TOPLEFT", 10, -62)
    box:SetPoint("RIGHT", card, "RIGHT", -10, 0)
    box:SetHeight(124)
    Wd.Skin(box, "panel", 1, "border")
    local sf = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", -26, 6)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(600)
    eb:SetHeight(110)
    eb:SetMaxLetters(FB.MAX)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    Wd.StyleScrollBar(sf)
    sf:EnableMouse(true)
    sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() eb:SetFocus() end)
    local ph = Wd.Label(box, GREY .. "Type your feedback here: what happened, what you expected, or your idea.|r", "GameFontHighlightSmall")
    ph:SetPoint("TOPLEFT", 10, -10)
    settings.fbCount = Wd.Label(box, "", "GameFontDisableSmall")
    settings.fbCount:SetPoint("BOTTOMRIGHT", -30, 6)
    eb:SetScript("OnTextChanged", function(self)
        local n = #(self:GetText() or "")
        ph:SetShown(n == 0)
        settings.fbCount:SetText(n .. " / " .. FB.MAX)
        if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
    end)
    settings.fbEdit = eb

    settings.fbLink = Wd.Button(card, "Copy GitHub link", 140, function()
        local text = eb:GetText() or ""
        if #ns.Trim(text) < FB.MIN then return ns:Print("Write your feedback first; the link fills it in.") end
        UI:ShowText("Open on GitHub", "Copy this link (Ctrl+C) and open it in your browser. GitHub opens a new issue with your feedback filled in; press Submit there (you need a free GitHub account).",
            FB.IssueLink(settings.fbCat, text), nil, true)
    end)
    settings.fbLink.tip = "A link that opens a new GitHub issue with your feedback filled in"
    settings.fbLink:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -10)
    local how = Wd.Label(card, GREY .. "The game can't open web pages, so copy the link into your browser. Issues on GitHub are public: keep anything private for Discord.|r", "GameFontHighlightSmall")
    how:SetPoint("TOPLEFT", settings.fbLink, "BOTTOMLEFT", 2, -10)
    how:SetPoint("RIGHT", card, "RIGHT", -10, 0)
    how:SetJustifyH("LEFT")
end

local function buildSettingsPanel(p)
    settings.page = p
    -- Org (key and, for the admin, the guild list), Display (chat, window and
    -- tab order) and About.
    settings.tabs = Wd.SubTabs(p, { "Options", "Customization", "Org", "Feedback" }, function() refreshSettings() end)
    local dispPage, orgPage, fbPage = settings.tabs.pages[1], settings.tabs.pages[3], settings.tabs.pages[4]
    -- the game frames' looks and the modules' sections (Customize.lua)
    if ns.Customize then ns.Customize.Build(settings.tabs.pages[2]) end
    local keyCard = Wd.Card(orgPage)
    keyCard:SetPoint("TOPLEFT", 0, 0)
    keyCard:SetPoint("RIGHT", orgPage, "RIGHT", 0, 0)
    keyCard:SetHeight(176)
    local kh = Wd.Header(keyCard, "Org key")
    kh:SetPoint("TOPLEFT", 10, -8)
    settings.status = Wd.Label(keyCard, "", "GameFontHighlightSmall")
    settings.status:SetPoint("TOPLEFT", 12, -30)
    settings.status:SetPoint("RIGHT", keyCard, "RIGHT", -12, 0)
    settings.status:SetJustifyV("TOP")
    if settings.status.SetSpacing then settings.status:SetSpacing(3) end

    -- Everyone's key actions, then the org admin's (shown only to the admin).
    settings.import = Wd.Button(keyCard, "Import key", 120, function() UI:PromptImport() end)
    settings.export = Wd.Button(keyCard, "Export key", 120, function() UI:ShowExport() end)
    settings.send = Wd.Button(keyCard, "Send key to target", 160, function() UI:SendKeyToTarget() end)
    settings.create = Wd.Button(keyCard, "Create org key", 130, function() UI:PromptCreate() end)
    settings.adminLabel = Wd.Label(keyCard, C.gold .. "Org admin|r", "GameFontNormalSmall")
    settings.addGuild = Wd.Button(keyCard, "Add guild", 110, function() UI:PromptAddGuild() end)
    settings.rotate = Wd.Button(keyCard, "Choose new key", 130, function() UI:PromptNewKey() end)
    settings.rotate.tip = "Set a new key phrase members type to join, or a new random key"
    settings.links = Wd.Button(keyCard, "Community links", 140, function() UI:PromptLinks() end)
    settings.transfer = Wd.Button(keyCard, "Transfer admin", 120, function() UI:PromptTransferAdmin() end)
    settings.transfer.tip = "Hand the org admin over to another player; they must accept"
    settings.tech = Wd.Button(keyCard, "Technical Officer", 140, function() UI:PromptTech() end)
    settings.tech.tip = "Name, replace or remove the player who helps you run the org"
    settings.claim = Wd.Button(keyCard, "Take over admin", 130, function() UI:PromptClaimAdmin() end)
    settings.claim.tip = "The org admin has been away 30 days: become the org admin"
    settings.lockout = Wd.Button(keyCard, "Lock out officer", 130, function() UI:PromptLockOut() end)
    settings.lockout.tip = "A new officer channel without the characters you name (demoted officers, people who left)"
    settings.leave = Wd.Button(keyCard, "Leave org", 100, function() UI:PromptLeaveOrg() end)
    settings.leave.tip = "Leave the org: this account drops the org key"
    settings.disband = Wd.Button(keyCard, "Disband org", 110, function() UI:PromptDisbandOrg() end)
    settings.disband.tip = "End the org for everyone"
    settings.blockWords = Wd.Button(keyCard, "Block words", 110, function()
        local k = ns.Org:Get()
        UI:ShowText("Org block words", "Lines with these words are hidden from RUIN chat for every member. Separate them with commas.",
            table.concat(k and type(k.bw) == "table" and k.bw or {}, ", "), function(text)
                local ok, err = ns.Org:SetBlockWords(ns.Chat.ParseWords(text))
                ns:Print(ok and "The org's block words are set; they travel with the org key." or err)
            end)
    end)
    settings.blockWords.tip = "Words hidden from RUIN chat for the whole org"
    settings.recovery = Wd.Button(keyCard, "Recovery code", 120, function() UI:PromptRecovery() end)
    settings.recovery.tip = "The admin's recovery code: keeps you the org admin on a new PC or after a reinstall"
    settings.minVersion = Wd.Dropdown(keyCard, 200, function() return ns.Org:MinVersionChoices() end,
        function() return ns.Org:MinVersion() end, function(v)
            local function set()
                local ok, err = ns.Org:SetMinVersion(v)
                ns:Print(ok and ("The org now needs RUIN %s or newer%s."):format(v,
                    ns.CompareVersions(v, ns.CRYPTO_VERSION) >= 0 and "; org traffic is encrypted" or "") or err)
                refreshSettings()
            end
            if ns.CompareVersions(v, ns.Org:MinVersion()) > 0 then
                UI:ShowConfirm("Raise the minimum version", ("Members with a RUIN older than %s can't connect to the org until they update (they're told how).%s\n\nRaise it?")
                    :format(v, ns.CompareVersions(v, ns.CRYPTO_VERSION) >= 0 and "\n\nFrom this version on, org traffic is encrypted: only members of the org's guilds can read it, even with the key phrase." or ""), set)
            else
                set()
            end
        end, "Minimum version: ")
    settings.minVersion.tipTitle = "The oldest RUIN that can connect to the org. From " .. ns.CRYPTO_VERSION .. " on, org traffic is encrypted."
    settings.keyCard = keyCard
    -- The key phrase lets anyone join, so it stays hidden (someone may be streaming)
    -- until you ask to see it, and hides again after 20 seconds or when you leave the page.
    settings.reveal = Wd.Button(keyCard, "Show key phrase", 130, function()
        settings.showPhrase = not settings.showPhrase
        settings.phraseShownAt = GetTime()
        if settings.showPhrase and C_Timer then
            local at = settings.phraseShownAt
            C_Timer.After(20, function()
                if settings.showPhrase and settings.phraseShownAt == at then settings.showPhrase = false; refreshSettings() end
            end)
        end
        refreshSettings()
    end)
    settings.reveal:SetPoint("TOPRIGHT", keyCard, "TOPRIGHT", -10, -6)
    settings.reveal:SetHeight(20)
    settings.reveal.tip = "The key phrase lets anyone join RUIN. It stays hidden so it never shows on stream; it hides again by itself."
    keyCard:HookScript("OnHide", function() settings.showPhrase = false end)

    -- Your guild's settings (officers change them): who can create events.
    local gs = Wd.Card(orgPage)
    gs:SetPoint("TOPLEFT", keyCard, "BOTTOMLEFT", 0, -10)
    gs:SetPoint("RIGHT", orgPage, "RIGHT", 0, 0)
    gs:SetHeight(58)
    local gsh = Wd.Header(gs, "Guild settings")
    gsh:SetPoint("TOPLEFT", 10, -8)
    settings.gsHint = Wd.Label(gs, "", "GameFontHighlightSmall")
    settings.gsHint:SetPoint("LEFT", gsh, "RIGHT", 10, 0)
    local evl = Wd.Label(gs, "Can create events (RUIN Muster): ranks 0 to", "GameFontHighlightSmall")
    evl:SetPoint("TOPLEFT", 12, -34)
    settings.eventRank = Wd.Dropdown(gs, 200, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 },
        function() return ns.Guild:EventRank() end, function(v)
            local ok, err = ns.Guild:SetEventRank(v)
            ns:Print(ok and ("Ranks 0 to %d of %s can now create events."):format(v, ns.guildName or "your guild") or err)
            refreshSettings()
        end)
    settings.eventRank.format = function(v) return rankLabel(ns.guildName, v) end
    settings.eventRank.tipTitle = "The lowest guild rank that can create events, rallies included (officers always can)"
    settings.eventRank:SetPoint("LEFT", evl, "RIGHT", 10, 0)
    settings.eventRankText = Wd.Label(gs, "", "GameFontHighlightSmall")
    settings.eventRankText:SetPoint("LEFT", evl, "RIGHT", 10, 0)
    settings.gsCard = gs
    buildGuildAdmin(orgPage, gs)

    local disp = Wd.Card(dispPage)
    disp:SetPoint("TOPLEFT", 0, 0)
    disp:SetPoint("RIGHT", dispPage, "RIGHT", 0, 0)
    disp:SetHeight(230)            -- five rows of checks, then Clock, then Window style and Org chat color (refreshSettings fits it)
    settings.dispCard = disp
    local dh = Wd.Header(disp, "Chat and display")
    dh:SetPoint("TOPLEFT", 10, -8)
    local s = function() return ns.db.settings end
    settings.checks = {
        Wd.Check(disp, "Show other guilds' chat", function() return s().showOrgChat end,
            function(v) s().showOrgChat = v end),
        Wd.Check(disp, "Show other guilds' officer chat", function() return s().showOfficerChat end,
            function(v) s().showOfficerChat = v end),
        Wd.Check(disp, "Share chat from guildmates without RUIN", function() return s().allowBridge end,
            function(v) s().allowBridge = v; ns:Fire("SETTINGS_CHANGED") end),
        Wd.Check(disp, "Couch mode (larger window, for Steam Deck and TV)", function() return s().couchMode end,
            function(v) s().couchMode = v; UI:ApplyScale() end),
        Wd.Check(disp, "Animated page headers", function() return s().animations end,
            function(v) s().animations = v end),
        Wd.Check(disp, "Count my characters as one player", function() return s().linkAlts end,
            function(v) s().linkAlts = v; ns:Fire("SETTINGS_CHANGED") end),
    }
    settings.checks[7] = Wd.Check(disp, "Planner page (Ruinous Forever Planner)", function() return s().plannerTab ~= false end,
        function(v) s().plannerTab = v; if v then ns.Planner:AddPage() else ns:Print("The Planner page goes away after /reload.") end end)
    settings.checks[7].tip = "Show Ruinous Forever Planner as a page in the RUIN window when it's installed."
    settings.checks[7]:SetPoint("TOPLEFT", settings.checks[5], "BOTTOMLEFT", 0, -2)
    settings.checks[9] = Wd.Check(disp, "Say in chat what the mail paid me", function() return s().mailMoney ~= false end,
        function(v) s().mailMoney = v end)
    settings.checks[9].tip = "After Open All, or when you close the mailbox, chat says how much gold, silver and copper the letters brought."
    settings.checks[9]:SetPoint("TOPLEFT", settings.checks[7], "BOTTOMLEFT", 0, -2)
    -- the window's style, on its own row at the foot of the card; it takes a
    -- reload, so a Reload button shows while the choice isn't on yet
    local wl = Wd.Label(disp, Wd.COLORS.dim .. "Window style|r", "GameFontHighlightSmall")
    wl:SetPoint("BOTTOMLEFT", disp, "BOTTOMLEFT", 12, 14)
    -- the clock for event times, on its own row above Window style
    local cl = Wd.Label(disp, Wd.COLORS.dim .. "Clock|r", "GameFontHighlightSmall")
    cl:SetPoint("BOTTOMLEFT", wl, "TOPLEFT", 0, 16)
    settings.clock = Wd.Dropdown(disp, 190, { "auto", "12", "24" }, function() return s().clock or "auto" end, function(v)
        s().clock = (v ~= "auto") and v or nil
        ns:Fire("SETTINGS_CHANGED")
    end)
    settings.clock.format = function(v)
        if v == "12" then return "12-hour (6:00 PM)" elseif v == "24" then return "24-hour (18:00)" end
        return "Like WoW's clock (" .. (Wd.Use24h() and "18:00" or "6:00 PM") .. ")"
    end
    settings.clock:SetPoint("LEFT", cl, "RIGHT", 10, 0)
    settings.clock.tipTitle = "How event times show in RUIN. Times can be typed any way: 18:00, 6pm, 6:30 PM."
    settings.clock:Refresh()
    local function reload() if C_UI and C_UI.Reload then C_UI.Reload() elseif ReloadUI then ReloadUI() end end
    local pending = Wd.Label(disp, "", "GameFontHighlightSmall")
    local rb = Wd.Button(disp, "Reload now", 110, reload)
    rb.tip = "Reload the interface so the RUIN window takes its new style."
    local function showPending()
        local want = s().appStyle or "blizzard"
        local on = want ~= (Wd.APP_STYLE or "ruin")
        pending:SetText(on and (Wd.COLORS.warn .. "Takes effect after a reload.|r") or "")
        rb:SetShown(on)
    end
    settings.appStyle = Wd.Dropdown(disp, 140, { "blizzard", "ruin" }, function() return s().appStyle or "blizzard" end, function(v)
        s().appStyle = v
        showPending()
    end)
    settings.appStyle.format = function(v) return v == "blizzard" and "Blizzard" or "RUIN" end
    settings.appStyle:SetPoint("LEFT", wl, "RIGHT", 10, 0)
    settings.appStyle.tipTitle = "A Blizzard window, built from the game's own frames, buttons and tabs (the default), or RUIN's own navy look. Takes a reload."
    rb:SetPoint("LEFT", settings.appStyle, "RIGHT", 12, 0)
    pending:SetPoint("LEFT", rb, "RIGHT", 10, 0)
    settings.appStyle:Refresh()
    showPending()
    settings.checks[6].tip = "In the Guild census, your characters count as one player. RUIN shares a random token only your characters send; nothing else about you."
    settings.checks[6]:SetPoint("TOPLEFT", settings.checks[4], "BOTTOMLEFT", 0, -2)
    settings.checks[8] = Wd.Check(disp, "Org announcements on screen, with sound", function() return s().orgWarnings ~= false end,
        function(v) s().orgWarnings = v end)
    settings.checks[8].tip = "Officers' org announcements (/orgwarn) show in the middle of your screen with the raid warning sound. Off: they still show in chat."
    settings.checks[8]:SetPoint("TOPLEFT", settings.checks[6], "BOTTOMLEFT", 0, -2)
    -- org chat's color, at the foot of the card on the right
    local sw, paint
    local function pickColor(_, button)
        if button == "RightButton" then ns.Chat:SetOrgColor(nil); paint(); return end
        local c = ns.Chat:OrgColor()
        local old = { r = c.r, g = c.g, b = c.b }
        local function apply()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            ns.Chat:SetOrgColor(r, g, b); paint()
        end
        local function cancel() ns.Chat:SetOrgColor(old.r, old.g, old.b); paint() end
        if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({ r = c.r, g = c.g, b = c.b, hasOpacity = false,
                swatchFunc = apply, cancelFunc = cancel })
        elseif ColorPickerFrame then
            ColorPickerFrame.func, ColorPickerFrame.cancelFunc, ColorPickerFrame.hasOpacity = apply, cancel, false
            ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
            ColorPickerFrame:Show()
        end
    end
    local swatch = Wd.Button(disp, "", 30, pickColor)
    swatch:SetHeight(20)
    swatch:SetPoint("BOTTOMRIGHT", disp, "BOTTOMRIGHT", -12, 12)
    sw = swatch:CreateTexture(nil, "OVERLAY")
    sw:SetPoint("TOPLEFT", 5, -4)
    sw:SetPoint("BOTTOMRIGHT", -5, 4)
    paint = function() local c = ns.Chat:OrgColor(); sw:SetColorTexture(c.r, c.g, c.b) end
    paint()
    local swl = Wd.Label(disp, Wd.COLORS.dim .. "Org chat color|r", "GameFontHighlightSmall")
    swl:SetPoint("RIGHT", swatch, "LEFT", -8, 0)
    swatch.tip = "Click to pick org chat's color. Right-click: back to RUIN's sky blue."
    settings.news = Wd.Button(disp, "What's new", 100, function() ns.Updates:ShowLetter(nil) end)
    settings.news:SetPoint("TOPRIGHT", -8, -6)
    settings.setup = Wd.Button(disp, "Setup guide", 100, function() ns.Setup.Open() end)
    settings.setup:SetPoint("RIGHT", settings.news, "LEFT", -6, 0)
    settings.setup.tip = "Start an org or join one, step by step (for guild leaders)."
    settings.checks[1].tip = "Show guild chat from the other RUIN guilds in your guild chat."
    settings.checks[2].tip = "Show officer chat from the other RUIN guilds in your officer chat."
    settings.checks[3].tip = "Guildmates who don't run RUIN can't send to the other guilds. When this is on, one RUIN member online passes their guild chat along."
    settings.checks[4].tip = "Bigger window and on-screen frames, easier to read on a Steam Deck or a TV."
    settings.checks[5].tip = "The small moving scene in each page's header."
    settings.checks[1]:SetPoint("TOPLEFT", 8, -28)
    settings.checks[2]:SetPoint("TOPLEFT", settings.checks[1], "BOTTOMLEFT", 0, -2)
    settings.checks[5]:SetPoint("TOPLEFT", settings.checks[2], "BOTTOMLEFT", 0, -2)
    settings.checks[3]:SetPoint("TOPLEFT", settings.checks[1], "TOPLEFT", 330, 0)
    settings.checks[4]:SetPoint("TOPLEFT", settings.checks[3], "BOTTOMLEFT", 0, -2)

    -- What RUIN shares about you with the org. Each is on unless you turn it
    -- off; each addon checks it before sending (RUIN_API:Shares(kind)).
    local priv = Wd.Card(dispPage)
    priv:SetPoint("TOPLEFT", disp, "BOTTOMLEFT", 0, -10)
    priv:SetPoint("RIGHT", dispPage, "RIGHT", 0, 0)
    priv:SetHeight(116)            -- three rows of checks (28 + 3 x 24 + 2 x 2) and a margin
    local ph = Wd.Header(priv, "What RUIN shares about you")
    ph:SetPoint("TOPLEFT", 10, -8)
    local function share(kind) return function() return ns:Shares(kind) end end
    local function setShare(kind) return function(v)
        ns.db.settings.share = type(ns.db.settings.share) == "table" and ns.db.settings.share or {}
        ns.db.settings.share[kind] = v and true or false
        ns:Fire("SETTINGS_CHANGED")
    end end
    local PRIV = {
        { "zone", "My zone (online list)", "Your zone in the org's online list. Off: other guilds see you online without a zone." },
        { "recipes", "Recipes I know (Exchange)", "The recipes you know, so members can ask you to craft." },
        { "prices", "Auction and vendor prices I see (Exchange)", "Prices you see at the auction house and merchants, so everyone's prices stay current." },
        { "loot", "My loot and boss kills (Codex)", "Drops and kills inside dungeons, for the Journal's drop counts." },
        { "quests", "My quest log (Pathfinder)", "Your quests, so party members see what you share and Pathfinder can plan together." },
        { "atlas", "Where I pick up and hand in quests (Pathfinder)", "Quest givers and hand-in places as you do them, to fill the quest map." },
    }
    settings.privacy = {}
    for i, e in ipairs(PRIV) do
        local c = Wd.Check(priv, e[2], share(e[1]), setShare(e[1]))
        c.tip = e[3]
        if i == 1 then c:SetPoint("TOPLEFT", 8, -28)
        elseif i == 4 then c:SetPoint("TOPLEFT", settings.privacy[1], "TOPLEFT", 330, 0)
        else c:SetPoint("TOPLEFT", settings.privacy[i - 1], "BOTTOMLEFT", 0, -2) end
        settings.privacy[i] = c
    end

    -- Tab order: pick a tab, then move it left or right. Saved for you in
    -- RUIN Core; Options always stays last.
    local order = Wd.Card(dispPage)
    order:SetPoint("TOPLEFT", priv, "BOTTOMLEFT", 0, -10)
    order:SetPoint("RIGHT", dispPage, "RIGHT", 0, 0)
    order:SetHeight(64)
    local oh = Wd.Header(order, "Tab order")
    oh:SetPoint("TOPLEFT", 10, -8)
    local ohint = Wd.Label(order, GREY .. "Pick a tab, then move it.|r", "GameFontHighlightSmall")
    ohint:SetPoint("LEFT", oh, "RIGHT", 10, 0)
    settings.orderReset = Wd.Button(order, "Reset", 64, function() settings.orderPick = nil; UI:ResetTabOrder() end)
    settings.orderReset:SetPoint("TOPRIGHT", -8, -6)
    local across = false        -- the tabs run down the window's side, in either style
    settings.orderRight = Wd.Button(order, across and "Move right" or "Move down", 92, function()
        if settings.orderPick then UI:MoveTab(settings.orderPick, 1) end
    end)
    settings.orderRight:SetPoint("RIGHT", settings.orderReset, "LEFT", -6, 0)
    settings.orderLeft = Wd.Button(order, across and "Move left" or "Move up", 92, function()
        if settings.orderPick then UI:MoveTab(settings.orderPick, -1) end
    end)
    settings.orderLeft:SetPoint("RIGHT", settings.orderRight, "LEFT", -4, 0)
    settings.orderChips = {}
    for i = 1, 12 do
        local b = Wd.Button(order, "", 80)
        b:SetHeight(22)
        b:Hide()
        settings.orderChips[i] = b
    end

    buildFeedback(fbPage)

    -- About, under Send feedback (the Options page has no room left for it)
    local about = Wd.Card(fbPage)
    about:SetPoint("TOPLEFT", settings.fbCard, "BOTTOMLEFT", 0, -10)
    about:SetPoint("RIGHT", fbPage, "RIGHT", 0, 0)
    about:SetHeight(116)   -- room for a wrapped line
    local ah = Wd.Header(about, "About RUIN")
    ah:SetPoint("TOPLEFT", 10, -8)
    settings.about = Wd.Label(about, "", "GameFontHighlightSmall")
    settings.about:SetPoint("TOPLEFT", 12, -32)
    settings.about:SetPoint("RIGHT", about, "RIGHT", -12, 0)
    settings.about:SetJustifyH("LEFT")
    settings.about:SetJustifyV("TOP")
    if settings.about.SetSpacing then settings.about:SetSpacing(4) end

    p:SetScript("OnShow", function() UI:Refresh() end)
    settings.tabs:Select(1)
    UI:Refresh()
end

-- i: 1 Options, 2 Customization, 3 Org, 4 Feedback (or the tab's name)
function UI:SelectSettingsTab(i)
    if type(i) == "string" then i = ({ Options = 1, Customization = 2, Org = 3, Feedback = 4 })[i] end
    if settings.tabs and i then settings.tabs:Select(i) end
end
UI.settings = settings   -- for tests

local function setEnabled(button, on)
    if on then button:Enable() else button:Disable() end
end

refreshSettings = function()
    if not (settings.page and settings.page:IsVisible()) then return end
    local k = ns.Org:Get()
    local lines = {}
    if k then
        lines[#lines + 1] = ("Org: |cffffffff%s|r   key rev %d%s%s"):format(ns.Escape(k.org), k.rev,
            ns.Org:IsAdmin() and ("   " .. C.gold .. "you are the org admin|r")
                or (ns.Org:IsTech() and ("   " .. C.gold .. "you are the Technical Officer|r"))
                or (ns.Org:TechNames(k)[1] and ("   Technical Officer: |cffffffff" .. ns.Escape(ns.ShortName(ns.Org:TechNames(k)[1])) .. "|r")) or "",
            k.ph and ("   key phrase: " .. (settings.showPhrase and (C.gold .. ns.Escape(k.ph) .. "|r") or (GREY .. "hidden|r"))) or "")
    else
        lines[#lines + 1] = ns.Org:IsJoining() and (YELLOW .. "Joining with the key phrase...|r waiting for a RUIN member online to send the key.")
            or (RED .. "No org key yet.|r An officer shares it automatically, or use Import key (the key or the org's key phrase).")
    end
    if ns.guildName then
        lines[#lines + 1] = ("Guild: |cffffffff%s|r   %s%s"):format(ns.Escape(ns.guildName),
            ns.Org:MyGuildInOrg() and (GREEN .. "in org|r") or (RED .. "not in org key|r"),
            ns.Org:AmOfficer() and "   (officer)" or "")
    else
        lines[#lines + 1] = RED .. "You are not in a guild.|r"
    end
    lines[#lines + 1] = ("Org channel: %s     Officer channel: %s%s"):format(channelDot("ORG"), channelDot("OFFICERS"),
        k and ("     Encryption: " .. (ns.Org:Encrypted() and (ns.Org:DataKey() and (GREEN .. "on|r") or (YELLOW .. "waiting for the data key|r"))
            or (GREY .. "off (minimum version " .. ns.Escape(ns.Org:MinVersion()) .. ")|r"))) or "")
    local bridge = ns.Presence:BridgeGUID()
    lines[#lines + 1] = "Guild bridge: " .. (bridge and (bridge == ns.playerGUID and "you"
        or ns.ShortName(ns.Presence:NameForGUID(bridge) or "?")) or GREY .. "none|r")
    settings.status:SetText(table.concat(lines, "\n"))
    if settings.reveal then
        settings.reveal:SetShown(k ~= nil and k.ph ~= nil)
        settings.reveal:SetText(settings.showPhrase and "Hide key phrase" or "Show key phrase")
    end

    -- Only the buttons that do something for you, in one to three rows.
    local admin = ns.Org:IsAdmin()
    local tech = not admin and ns.Org:IsTech()
    local runs = admin or tech
    local row1 = { settings.import }
    if k and runs then row1[#row1 + 1] = settings.export end
    if k and (admin or (k.oc ~= nil and ns.Org:AmOfficer())) then row1[#row1 + 1] = settings.send end
    if not k then row1[#row1 + 1] = settings.create end
    if k and not admin then row1[#row1 + 1] = settings.leave end
    if k and tech and ns.Org:CanClaimAdmin() then row1[#row1 + 1] = settings.claim end
    -- the admin's (or Technical Officer's) own character on a PC without the signing seed can recover it
    if k and not runs and k.pk and ns.playerGUID and (k.admin == ns.playerGUID or (type(k.tc) == "table" and k.tc.g == ns.playerGUID)) then row1[#row1 + 1] = settings.recovery end
    local row2 = runs and { settings.addGuild, settings.rotate, settings.lockout, settings.links, settings.blockWords } or {}
    -- who runs the org: a row of their own (on the first row, Disband ran out of the window)
    local row3 = k and admin and { settings.transfer, settings.tech, settings.disband } or {}
    settings.adminLabel:SetText(C.gold .. (tech and "Technical|r" or "Org admin|r"))
    local all = { settings.import, settings.export, settings.send, settings.create, settings.transfer, settings.tech, settings.claim, settings.leave, settings.disband, settings.lockout, settings.addGuild, settings.rotate, settings.links, settings.blockWords, settings.recovery, settings.minVersion }
    for _, b in ipairs(all) do b:Hide() end
    local function place(list, y, x0)
        local prev
        for _, b in ipairs(list) do
            b:ClearAllPoints()
            if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", settings.keyCard, "TOPLEFT", x0, y) end
            b:Show()
            prev = b
        end
    end
    place(row1, -98, 10)
    settings.adminLabel:ClearAllPoints()
    settings.adminLabel:SetPoint("TOPLEFT", settings.keyCard, "TOPLEFT", 12, -136)
    settings.adminLabel:SetShown(#row2 > 0)
    place(row2, -130, 82)
    place(row3, -162, 82)
    -- the admin's recovery code and the org minimum version, in the card's top right
    if runs and k and k.pk then
        settings.minVersion:ClearAllPoints()
        settings.minVersion:SetPoint("TOPRIGHT", settings.keyCard, "TOPRIGHT", -10, -32)
        settings.minVersion:SetWidth(200)
        settings.minVersion:Show()
        settings.minVersion:Refresh()
        settings.recovery:ClearAllPoints()
        settings.recovery:SetPoint("TOPRIGHT", settings.minVersion, "BOTTOMLEFT", 196, -6)
        settings.recovery:Show()
    end
    settings.keyCard:SetHeight(#row3 > 0 and 196 or #row2 > 0 and 164 or 132)
    -- your guild's settings (only with RUIN Muster installed, and in a guild)
    local muster = RUIN_API and RUIN_API.GetModule and RUIN_API:GetModule("Muster")
    local showGS = ns.guildName ~= nil and muster ~= nil
    settings.gsCard:SetShown(showGS)
    if showGS then
        local officer = ns.Guild:CanChangeSettings()
        settings.eventRank:SetShown(officer)
        settings.eventRank:Refresh()
        settings.eventRankText:SetShown(not officer)
        settings.eventRankText:SetText(C.white .. rankLabel(ns.guildName, ns.Guild:EventRank()) .. "|r")
        settings.gsHint:SetText(GREY .. (officer and ("For %s. Officers and up, and the org admin, can change this."):format(ns.Escape(ns.guildName))
            or ("For %s. Your guild's officers set this."):format(ns.Escape(ns.guildName))) .. "|r")
    end
    settings.guildCard:ClearAllPoints()
    settings.guildCard:SetPoint("TOPLEFT", showGS and settings.gsCard or settings.keyCard, "BOTTOMLEFT", 0, -10)
    settings.guildCard:SetPoint("BOTTOMRIGHT", settings.guildCard:GetParent(), "BOTTOMRIGHT", 0, 0)
    -- the admin's guild list (the Technical Officer's too: only the admin removes or renames)
    settings.guildCard:SetShown(runs)
    if runs then
        local list = {}
        for _, name in ipairs(ns.Org:GuildNames()) do
            local g = k.guilds[name]
            list[#list + 1] = { name = name, tag = g.tag, o = tonumber(g.o) or 1 }
        end
        local found
        for _, g in ipairs(list) do if g.name == settings.gSel then found = g end end
        if not found then settings.gSel = list[1] and list[1].name; found = list[1] end
        settings.guildList:SetItems(list)
        settings.gEditor:SetShown(found ~= nil)
        if found and settings.gEdit ~= found.name then        -- fill the editor once per pick
            settings.gEdit = found.name
            settings.gName:SetText(found.name)
            settings.gTag:SetText(found.tag or "")
            settings.gRankValue = found.o
        end
        settings.gRank:Refresh()
        setEnabled(settings.gRemove, admin and #list > 1)
    end
    for _, c in ipairs(settings.checks) do c:Refresh() end
    -- Officer chat only matters to officers.
    local officer = ns.Org:AmOfficer()
    settings.checks[2]:SetShown(officer)
    settings.checks[5]:ClearAllPoints()
    settings.checks[5]:SetPoint("TOPLEFT", officer and settings.checks[2] or settings.checks[1], "BOTTOMLEFT", 0, -2)
    -- the card fits its rows (the left column: four, or five for officers) and the window style below them
    if settings.dispCard then settings.dispCard:SetHeight(officer and 230 or 202) end

    -- tab order chips, in the order the tabs are now
    local movable = UI:MovableTabs()
    local prevChip
    for i, chip in ipairs(settings.orderChips) do
        local e = movable[i]
        if e then
            chip:SetText(e.label)
            chip:SetWidth(math.max(56, (chip.label:GetStringWidth() or 40) + 20))
            chip:ClearAllPoints()
            if prevChip then chip:SetPoint("LEFT", prevChip, "RIGHT", 4, 0)
            else chip:SetPoint("TOPLEFT", settings.orderLeft:GetParent(), "TOPLEFT", 10, -34) end
            chip:SetScript("OnClick", function() settings.orderPick = e.title; refreshSettings() end)
            if settings.orderPick == e.title then chip:LockHighlight() else chip:UnlockHighlight() end
            chip:Show()
            prevChip = chip
        else
            chip:Hide()
        end
    end
    local picked = false
    for _, e in ipairs(movable) do if e.title == settings.orderPick then picked = true end end
    if not picked then settings.orderPick = nil end
    setEnabled(settings.orderLeft, picked and movable[1].title ~= settings.orderPick)
    setEnabled(settings.orderRight, picked and movable[#movable].title ~= settings.orderPick)
    setEnabled(settings.orderReset, UI:HasCustomTabOrder())

    local mods = {}
    for _, m in ipairs(RUIN_API:GetModules()) do mods[#mods + 1] = m.name .. " " .. tostring(m.version or "") end
    local members, guilds = ns.Presence:CountOnline()
    settings.about:SetText(table.concat({
        ("%s, RUIN Core %s, on %s.   Online with RUIN: %d in %d guild(s)."):format(ns.APP_NAME or "RUIN Gaming Companion App", ns.VERSION, ns.CLIENT_NAME, members, guilds),
        "Modules: " .. (#mods > 0 and table.concat(mods, ", ") or (GREY .. "none installed|r")),
        GREY .. "RUIN shares with your org in game, and Muster events in your org's Discord when a member posts them. No ads.|r",
        GREY .. "Commands: /ruin help.   Key binding: Key Bindings > AddOns > RUIN.|r",
    }, "\n"))
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local WINDOW_W, WINDOW_H = 780, 660
local TITLE_H, TAB_H, TAB_GAP = 50, 26, 4
-- RUIN's own window: the modules are tabs down its left side, standing out
-- from the window's edge; the open one is longer and joins the window
local SIDE_W, SIDE_H, SIDE_GAP, SIDE_IN = 136, 34, 4, 10
-- the Blizzard window's module tiles, down its left side under the portrait
local NSIDE_W, NSIDE_H, NSIDE_GAP, NSIDE_IN, NSIDE_TOP = 150, 40, 4, 10, 70

local function themeForTab(t)
    if t.module then return ns.ThemeFor(t.module.name, t.module) end
    return ns.ThemeFor(t.title)
end

-- Tabs show the job ("Gear Path", "Leveling") and sort the way the brief
-- lays them out; Settings is always last.
local function tabLabel(t)
    local theme = themeForTab(t)
    return t.label or theme.tab or t.title
end

-- Your own order (Settings > Options > Tab order) wins; Settings always stays last. Pages
-- that aren't in your saved order yet (a newly installed module) come after
-- the ones that are, in their usual order.
local function savedOrder()
    local s = ns.db and ns.db.settings
    local list = s and s.tabOrder
    return type(list) == "table" and #list > 0 and list or nil
end

local function tabOrder(t)
    local theme = themeForTab(t)
    local base = t.order or theme.order or 50
    if t.title == "Settings" then return 10000 end
    local list = savedOrder()
    if list then
        for i, title in ipairs(list) do if title == t.title then return i end end
        return 1000 + base
    end
    return base
end

local function sortedTabs()
    local sorted = {}
    -- each tab's place worked out once, not twice per comparison
    for i, t in ipairs(tabs) do sorted[#sorted + 1] = { t = t, i = i, o = tabOrder(t) } end
    table.sort(sorted, function(a, b)
        local oa, ob = a.o, b.o
        if oa ~= ob then return oa < ob end
        return a.i < b.i
    end)
    return sorted
end

-- The tabs are a flat row standing on a hairline. Each carries its page's
-- glyph in that page's color; the open one is bright, underlined in the
-- color and washed with it, the rest stay quiet until the mouse is on them.
local function paintTab(t)
    local b = t.button
    if not b then return end
    local on = selectedTab ~= nil and tabs[selectedTab] == t
    if b.tile then
        -- the open module's tile is lit: a gold edge, its scene brighter,
        -- its name white; the rest sit back until the mouse is on them
        local lit = on or b.hover
        if b.SetBackdropBorderColor then
            if on then b:SetBackdropBorderColor(1, 0.82, 0, 1)
            elseif b.hover then b:SetBackdropBorderColor(0.86, 0.70, 0.40, 1)
            else b:SetBackdropBorderColor(0.50, 0.42, 0.29, 1) end
        end
        b.wash:SetAlpha(on and 1 or (b.hover and 0.8 or 0.55))
        if b.art then b.art:SetAlpha(on and 0.55 or (b.hover and 0.42 or 0.28)) end
        b.glow:SetShown(on)
        b.icon:SetAlpha(lit and 1 or 0.8)
        if b.sideY then
            -- the open tile reaches into the window's edge; the rest stand back
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", tabStrip, "TOPRIGHT", on and 0 or -4, b.sideY)
            b:SetWidth(on and NSIDE_W or (b.hover and NSIDE_W - NSIDE_IN + 4 or NSIDE_W - NSIDE_IN))
        end
        if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(1, 0.82, 0) end
        return
    end
    if b.native then
        pcall(on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab, b)
        return
    end
    if b.side then
        -- the open tab reaches the window and takes its color, its edge on
        -- that side gone, so the page runs out into it; the rest stand back
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", tabStrip, "TOPRIGHT", on and 0 or -2, b.sideY or 0)
        b:SetWidth(on and SIDE_W or (b.hover and SIDE_W - SIDE_IN + 4 or SIDE_W - SIDE_IN))
        Wd.Skin(b, on and "bg" or "panel", on and 0.97 or 0.94, on and (b.edgeKey or "border") or "line")
        b.skinEdges.RIGHT:SetShown(not on)
        b.text:SetTextColor(on and 1 or (b.hover and P.text[1] or P.sub[1]), on and 1 or (b.hover and P.text[2] or P.sub[2]),
            on and 1 or (b.hover and P.text[3] or P.sub[3]))
        -- a resting tab keeps some of its module's color
        b.wash:SetShown(true)
        b.wash:SetAlpha(on and 1 or (b.hover and 0.6 or 0.24))
        b.line:SetShown(on or b.hover and true or false)
        b.line:SetAlpha(on and 1 or 0.45)
        b.icon:SetAlpha((on or b.hover) and 1 or 0.86)
        return
    end
    if on then
        b.text:SetTextColor(1, 1, 1)
    elseif b.hover then
        b.text:SetTextColor(P.text[1], P.text[2], P.text[3])
    else
        b.text:SetTextColor(P.sub[1], P.sub[2], P.sub[3])
    end
    b.wash:SetShown(on)
    b.line:SetShown(on or b.hover and true or false)
    b.line:SetAlpha(on and 1 or 0.45)
    b.icon:SetAlpha((on or b.hover) and 1 or 0.72)
end

-- The content area takes the selected page's edge color and tint.
local function paintContent(theme)
    if main and main.native then return end
    local s = Wd.SchemeFor(theme)
    Wd.Skin(content, s.panel, 0.55, s.edge)
end

local function updateChrome()
    if not main then return end
    local connected = ns.Comms:IsJoined("ORG")
    main.state:SetText((connected and (GREEN .. "connected to RUIN|r") or (GREY .. "not connected|r"))
        .. GREY .. "   ·   " .. ns.CLIENT_NAME .. "|r")
    local c = connected and P.good or P.sub
    main.stateDot:SetColorTexture(c[1], c[2], c[3], 1)
end

-- the native window's portrait and title follow the open module
local function nativeChrome(t)
    if not (main and main.native and t) then return end
    local theme = themeForTab(t)
    local label = tabLabel(t)
    -- the band names the page, so the title bar names the app
    main.SetNativeTitle("RUIN Gaming Companion App")
    main.SetNativePortrait(theme.icon or "Interface\\AddOns\\RUIN_Core\\Media\\EmblemIcon")
    -- the band under the title bar: the page's name and what it's for, its
    -- drawing glowing in its color on the right
    local band = main.band
    if band then
        band.title:SetText(theme.title or label)
        band.tag:SetText(theme.tagline or "")
        local ic = Wd.SchemeFor(theme).icon or theme.color or { 1, 0.82, 0 }
        if theme.art then
            band.art:SetTexture(theme.art)
            band.art:SetVertexColor(ic[1], ic[2], ic[3], 0.95)
            band.art:Show()
        else
            band.art:Hide()
        end
        local c = theme.color or ic
        band.wash:SetColorTexture(1, 1, 1, 1)
        if not (CreateColor and band.wash.SetGradient and pcall(band.wash.SetGradient, band.wash, "HORIZONTAL",
            CreateColor(c[1] * 0.5, c[2] * 0.5, c[3] * 0.5, 0.10), CreateColor(c[1], c[2], c[3], 0.30))) then
            band.wash:SetColorTexture(c[1], c[2], c[3], 0.12)
        end
        band.accent:SetColorTexture(c[1], c[2], c[3], 1)
        band.rule:SetColorTexture(c[1], c[2], c[3], 0.35)
    end
end

function UI:SelectTab(index)
    local changed = selectedTab ~= index
    selectedTab = index
    for i, t in ipairs(tabs) do
        if i == index then
            local theme = themeForTab(t)
            paintContent(theme)
            nativeChrome(t)
            if not t.panel then
                t.panel = CreateFrame("Frame", nil, content)
                t.panel.ruinTheme = theme
                t.panel:SetAllPoints(content)
                local headerHeight = Wd.PageHeader(t.panel, theme)
                t.body = CreateFrame("Frame", nil, t.panel)
                t.body:SetPoint("TOPLEFT", 10, -(headerHeight + 10))
                t.body:SetPoint("BOTTOMRIGHT", -10, 10)
                Wd.currentTheme = theme
                local ok, err = pcall(t.builder, t.body, t.module)
                Wd.currentTheme = nil
                if not ok then ns.ReportError(err) end
            end
            t.panel:Show()
        elseif t.panel then
            t.panel:Hide()
        end
    end
    for _, t in ipairs(tabs) do paintTab(t) end
    if changed and main:IsShown() then sound("IG_CHARACTER_INFO_TAB") end
end

-- The Blizzard window's modules are tiles, like the Looking for Group
-- window's Dungeons, Quests and Battlegrounds buttons: a dark bevelled box
-- edged in bronze, the module's drawing glowing in its color on the right,
-- its icon and name in gold on the left. The open one is edged in gold.
local TILE_H, TILE_GAP, TILE_PER_ROW = 44, 5, 8
local function makeTile(t, i)
    local theme = themeForTab(t)
    local b = CreateFrame("Button", nil, tabStrip, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b.tile, b.ruinTheme = true, theme
    b:SetHeight(TILE_H)
    if b.SetBackdrop then
        pcall(b.SetBackdrop, b, { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        if b.SetBackdropColor then b:SetBackdropColor(0.03, 0.025, 0.02, 0.96) end
    end
    local s = Wd.SchemeFor(theme)
    local ic = s.icon or s.accent
    local c = theme.color or ic
    -- the scene: the module's color rising from the dark left to the right
    b.wash = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.wash:SetPoint("TOPLEFT", 4, -4)
    b.wash:SetPoint("BOTTOMRIGHT", -4, 4)
    b.wash:SetColorTexture(1, 1, 1, 1)
    if not (CreateColor and b.wash.SetGradient and pcall(b.wash.SetGradient, b.wash, "HORIZONTAL",
        CreateColor(c[1] * 0.25, c[2] * 0.25, c[3] * 0.25, 0.25), CreateColor(c[1] * 0.7, c[2] * 0.7, c[3] * 0.7, 0.75))) then
        b.wash:SetColorTexture(c[1] * 0.5, c[2] * 0.5, c[3] * 0.5, 0.45)
    end
    -- and its drawing over that, faint, on the right
    if theme.art then
        b.art = b:CreateTexture(nil, "BACKGROUND", nil, 2)
        b.art:SetPoint("TOPRIGHT", -4, -4)
        b.art:SetPoint("BOTTOMLEFT", b, "BOTTOM", 0, 4)
        b.art:SetTexture(theme.art)
        if b.art.SetTexCoord then b.art:SetTexCoord(0.5, 1, 0, 1) end
        b.art:SetVertexColor(ic[1], ic[2], ic[3], 1)
    end
    -- a gold glow inside the open tile's edge
    b.glow = b:CreateTexture(nil, "BORDER")
    b.glow:SetPoint("TOPLEFT", 4, -4)
    b.glow:SetPoint("BOTTOMRIGHT", -4, 4)
    b.glow:SetTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1, 0.82, 0.3, 0.30)
    b.glow:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 4, -4)
    hl:SetPoint("BOTTOMRIGHT", -4, 4)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    hl:SetAlpha(0.35)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("LEFT", 10, 0)
    if theme.glyph then
        b.icon:SetTexture(theme.glyph)
        b.icon:SetVertexColor(ic[1], ic[2], ic[3], 1)
    else
        b.icon:SetTexture(theme.tabIcon or theme.icon)
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    b.text:SetJustifyH("LEFT")
    if b.text.SetWordWrap then b.text:SetWordWrap(false) end
    if b.text.SetShadowOffset then b.text:SetShadowOffset(1, -1) end
    b.text:SetText(tabLabel(t))
    b:SetScript("OnClick", function() UI:SelectTab(i) end)
    b:SetScript("OnEnter", function(self) self.hover = true; paintTab(t) end)
    b:SetScript("OnLeave", function(self) self.hover = false; paintTab(t) end)
    return b
end

-- the tiles stand down the window's left side, top to bottom in tab order;
-- a long name drops to the smaller font
local function layoutTiles(sorted)
    for k, e in ipairs(sorted) do
        local b = e.t.button
        b:SetHeight(NSIDE_H)
        b.sideY = -(k - 1) * (NSIDE_H + NSIDE_GAP)
        b.text:SetFontObject(GameFontNormal)
        local sw = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth() or b.text:GetStringWidth() or 0
        if sw > NSIDE_W - NSIDE_IN - 46 then b.text:SetFontObject(GameFontNormalSmall) end
        paintTab(e.t)
    end
    tabStrip:SetHeight(math.max(NSIDE_H, #sorted * (NSIDE_H + NSIDE_GAP) - NSIDE_GAP))
end

function UI:LayoutTabs()
    if not main then return end
    for i, t in ipairs(tabs) do
        if not t.button and main.native then t.button = makeTile(t, i) end
        local nb = (not t.button and main and main.native and type(PanelTemplates_SelectTab) == "function")
            and Wd.FromTemplate("Button", tabStrip, "PanelTopTabButtonTemplate") or nil
        if nb then
            -- the game's top tab, with RUIN's icon (in its module's color) before the name
            local theme = themeForTab(t)
            nb.native = true
            nb.ruinTheme = theme
            -- the icon rides in the tab's text, so the game's own sizing and
            -- placement of tab text keep it in place
            local ic = Wd.SchemeFor(theme).icon or Wd.SchemeFor(theme).accent
            local mark
            if theme.glyph then
                mark = ("|T%s:14:14:0:0:64:64:0:64:0:64:%d:%d:%d|t "):format(theme.glyph,
                    math.floor(ic[1] * 255), math.floor(ic[2] * 255), math.floor(ic[3] * 255))
            else
                mark = ("|T%s:14:14|t "):format(tostring(theme.tabIcon or theme.icon))
            end
            nb:SetText(mark .. tabLabel(t))
            nb.text = Wd.TemplateText(nb)
            pcall(PanelTemplates_TabResize, nb, 0)
            nb:HookScript("OnShow", function(self) pcall(PanelTemplates_TabResize, self, 0) end)
            nb:SetScript("OnClick", function() UI:SelectTab(i) end)
            nb:HookScript("OnEnter", function(self) self.hover = true; paintTab(t) end)
            nb:HookScript("OnLeave", function(self) self.hover = false; paintTab(t) end)
            t.button = nb
        end
        if not t.button and main.side then
            local theme = themeForTab(t)
            local s2 = Wd.SchemeFor(theme)
            local ac = s2.accent
            local b = CreateFrame("Button", nil, tabStrip)
            b.ruinTheme, b.side, b.edgeKey = theme, true, s2.edge
            b:SetHeight(SIDE_H)
            b:SetWidth(SIDE_W - SIDE_IN)
            Wd.Skin(b, "panel", 0.94, "line")
            b.wash = b:CreateTexture(nil, "BACKGROUND", nil, -6)
            b.wash:SetAllPoints()
            b.wash:SetColorTexture(1, 1, 1, 1)
            if not (CreateColor and b.wash.SetGradient and pcall(b.wash.SetGradient, b.wash, "HORIZONTAL",
                CreateColor(ac[1], ac[2], ac[3], 0.28), CreateColor(ac[1], ac[2], ac[3], 0.03))) then
                b.wash:SetColorTexture(ac[1], ac[2], ac[3], 0.12)
            end
            b.wash:Hide()
            b.line = b:CreateTexture(nil, "OVERLAY")
            b.line:SetColorTexture(ac[1], ac[2], ac[3], 1)
            b.line:SetWidth(3)
            b.line:SetPoint("TOPLEFT", 0, 0)
            b.line:SetPoint("BOTTOMLEFT", 0, 0)
            b.line:Hide()
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(17, 17)
            b.icon:SetPoint("LEFT", 12, 0)
            if theme.glyph then
                local ic = s2.icon or ac
                b.icon:SetTexture(theme.glyph)
                b.icon:SetVertexColor(ic[1], ic[2], ic[3], 1)
            else
                b.icon:SetTexture(theme.tabIcon or theme.icon)
                if not (type(theme.tabIcon or theme.icon) == "string" and (theme.tabIcon or theme.icon):find("RUIN_Core", 1, true)) then
                    pcall(b.icon.SetMask, b.icon, ROUND_MASK)
                end
            end
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
            b.text:SetPoint("RIGHT", b, "RIGHT", -8, 0)
            b.text:SetJustifyH("LEFT")
            if b.text.SetWordWrap then b.text:SetWordWrap(false) end
            b.text:SetText(tabLabel(t))
            b:SetScript("OnClick", function() UI:SelectTab(i) end)
            b:SetScript("OnEnter", function(self) self.hover = true; paintTab(t) end)
            b:SetScript("OnLeave", function(self) self.hover = false; paintTab(t) end)
            t.button = b
        end
        if not t.button then
            local theme = themeForTab(t)
            local b = CreateFrame("Button", nil, tabStrip)
            b.ruinTheme = theme
            b:SetHeight(TAB_H)
            local ac = Wd.SchemeFor(theme).accent
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(15, 15)
            b.icon:SetPoint("LEFT", 7, 0)
            if theme.glyph then
                -- RUIN's own glyph, in the module's color (in either window style)
                local ic = Wd.SchemeFor(theme).icon or ac
                b.icon:SetTexture(theme.glyph)
                b.icon:SetVertexColor(ic[1], ic[2], ic[3], 1)
            else
                b.icon:SetTexture(theme.tabIcon or theme.icon)
                if not (type(theme.tabIcon or theme.icon) == "string" and (theme.tabIcon or theme.icon):find("RUIN_Core", 1, true)) then
                    pcall(b.icon.SetMask, b.icon, ROUND_MASK)
                end
            end
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
            b.text:SetText(tabLabel(t))
            b.wash = b:CreateTexture(nil, "BACKGROUND")
            b.wash:SetAllPoints()
            b.wash:SetColorTexture(1, 1, 1, 1)
            if not (CreateColor and b.wash.SetGradient and pcall(b.wash.SetGradient, b.wash, "VERTICAL",
                CreateColor(ac[1], ac[2], ac[3], 0.22), CreateColor(ac[1], ac[2], ac[3], 0.02))) then
                b.wash:SetColorTexture(ac[1], ac[2], ac[3], 0.12)
            end
            b.wash:Hide()
            b.line = b:CreateTexture(nil, "OVERLAY")
            b.line:SetColorTexture(ac[1], ac[2], ac[3], 1)
            b.line:SetHeight(2)
            b.line:SetPoint("BOTTOMLEFT", 0, 0)
            b.line:SetPoint("BOTTOMRIGHT", 0, 0)
            b:SetWidth(math.max(60, (b.text:GetStringWidth() or 50) + 36))
            b:SetScript("OnClick", function() UI:SelectTab(i) end)
            b:SetScript("OnEnter", function(self) self.hover = true; paintTab(t) end)
            b:SetScript("OnLeave", function(self) self.hover = false; paintTab(t) end)
            t.button = b
        end
    end
    -- Sorted by order; extras wrap onto a second row.
    local sorted = sortedTabs()
    if main.native then
        layoutTiles(sorted)
        if not selectedTab and sorted[1] then UI:SelectTab(sorted[1].i) end
        return
    end
    if main.side then
        -- down the left side, top to bottom in tab order
        for k, e in ipairs(sorted) do
            e.t.button.sideY = -(k - 1) * (SIDE_H + SIDE_GAP)
            paintTab(e.t)
        end
        tabStrip:SetHeight(math.max(SIDE_H, #sorted * (SIDE_H + SIDE_GAP) - SIDE_GAP))
        if not selectedTab and sorted[1] then UI:SelectTab(sorted[1].i) end
        return
    end
    local x, row = 0, 0
    local width = WINDOW_W - 24
    for _, e in ipairs(sorted) do
        local b = e.t.button
        local w = b:GetWidth() or 90
        if x > 0 and x + w > width then x, row = 0, row + 1 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", tabStrip, "TOPLEFT", x, -row * (TAB_H + TAB_GAP))
        x = x + w + TAB_GAP
        paintTab(e.t)
    end
    local rows = row + 1
    tabStrip:SetHeight(rows * (TAB_H + TAB_GAP) - TAB_GAP)
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", main, "TOPLEFT", 10, -(TITLE_H + 8 + rows * (TAB_H + TAB_GAP) + 2))
    content:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -10, 10)
    if not selectedTab and sorted[1] then UI:SelectTab(sorted[1].i) end
end

-- Tab labels in the order they appear (down the side, or along the top).
function UI:TabLabels()
    local sorted = sortedTabs()
    local out = {}
    for _, e in ipairs(sorted) do out[#out + 1] = tabLabel(e.t) end
    return out
end

-- Tabs you can move (everything but Options), in their current order.
function UI:MovableTabs()
    local out = {}
    for _, e in ipairs(sortedTabs()) do
        if e.t.title ~= "Settings" then out[#out + 1] = { title = e.t.title, label = tabLabel(e.t) } end
    end
    return out
end

-- Move a page's tab left (-1) or right (+1); saved in RUIN_CoreDB.
function UI:MoveTab(title, delta)
    local list = UI:MovableTabs()
    local idx
    for i, e in ipairs(list) do if e.title == title then idx = i end end
    if not idx then return false end
    local to = idx + delta
    if to < 1 or to > #list then return false end
    list[idx], list[to] = list[to], list[idx]
    local order = {}
    for i, e in ipairs(list) do order[i] = e.title end
    ns.db.settings.tabOrder = order
    UI:LayoutTabs()
    UI:Refresh()
    return true
end

function UI:HasCustomTabOrder() return savedOrder() ~= nil end

function UI:ResetTabOrder()
    ns.db.settings.tabOrder = nil
    UI:LayoutTabs()
    UI:Refresh()
end

-- opts: { order = n, label = "Tab text", alias = "Other name" }
function UI:AddTab(title, builder, module, opts)
    opts = opts or {}
    tabs[#tabs + 1] = { title = title, builder = builder, module = module,
                        order = opts.order, label = opts.label, alias = opts.alias }
    if main then UI:LayoutTabs() end
    return #tabs
end

-- Open the window on a page, by title, tab label, module name or index.
function UI:OpenTab(which)
    if not ns.db then return end
    if not main then UI:CreateMain() end
    for i, t in ipairs(tabs) do
        if i == which or t.title == which or t.alias == which or tabLabel(t) == which
            or (t.module and t.module.name == which) then
            main:Show()
            UI:SelectTab(i)
            return true
        end
    end
    return false
end

-- The Blizzard window style: the game's own portrait window (its frame,
-- title bar, close button and portrait), the open module's badge in the
-- portrait and its name in the title, the game's top tabs and an inset panel.
local function createNativeMain()
    local f = Wd.FromTemplate and Wd.FromTemplate("Frame", UIParent, "PortraitFrameTemplate", "RUIN_MainFrame")
    if not (f and type(f.NineSlice) == "table") then return nil end
    main = f
    main.native = true
    main:SetSize(WINDOW_W, WINDOW_H)
    local function setTitle(text)
        if not (main.SetTitle and pcall(main.SetTitle, main, text)) then
            local tc = type(main.TitleContainer) == "table" and main.TitleContainer or nil
            local tt = tc and tc.TitleText or main.TitleText
            if type(tt) == "table" and tt.SetText then tt:SetText(text) end
        end
    end
    local function setPortrait(path)
        if main.SetPortraitToAsset and pcall(main.SetPortraitToAsset, main, path) then return end
        local pc = type(main.PortraitContainer) == "table" and main.PortraitContainer or nil
        local p = pc and pc.portrait or main.portrait
        if type(p) == "table" and p.SetTexture then
            if SetPortraitToTexture then pcall(SetPortraitToTexture, p, path) else p:SetTexture(path) end
        end
    end
    main.SetNativeTitle, main.SetNativePortrait = setTitle, setPortrait
    setTitle("RUIN Gaming Companion App")
    setPortrait("Interface\\AddOns\\RUIN_Core\\Media\\EmblemIcon")
    if type(main.CloseButton) == "table" and main.CloseButton.SetScript then
        main.CloseButton:SetScript("OnClick", function() main:Hide() end)
    end
    -- the connection state, quietly in the title bar on the right
    main.state = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    main.state:SetPoint("TOPRIGHT", main, "TOPRIGHT", -34, -6)
    main.stateDot = main:CreateTexture(nil, "OVERLAY")
    main.stateDot:SetSize(7, 7)
    main.stateDot:SetRotation(math.pi / 4)
    main.stateDot:SetPoint("RIGHT", main.state, "LEFT", -7, 0)

    -- the band between the title bar and the page: the page's name, its
    -- tagline and its drawing (filled in by nativeChrome)
    local band = CreateFrame("Frame", nil, main)
    band:SetPoint("TOPLEFT", main, "TOPLEFT", 78, -24)   -- clear of the portrait's ring
    band:SetPoint("BOTTOMRIGHT", main, "TOPRIGHT", -10, -61)
    -- the module's color, rising toward the drawing on the right
    band.wash = band:CreateTexture(nil, "BACKGROUND", nil, 1)
    band.wash:SetAllPoints()
    band.wash:SetColorTexture(1, 1, 1, 0)
    -- a short rule in the module's color under the name, a faint one the rest of the way
    band.rule = band:CreateTexture(nil, "ARTWORK")
    band.rule:SetHeight(1)
    band.rule:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 0, 0)
    band.rule:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", 0, 0)
    band.accent = band:CreateTexture(nil, "OVERLAY")
    band.accent:SetSize(150, 2)
    band.accent:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 0, 0)
    band.art = band:CreateTexture(nil, "ARTWORK")
    band.art:SetSize(148, 37)
    band.art:SetPoint("RIGHT", band, "RIGHT", -14, 0)
    band.art:Hide()
    band.title = band:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    band.title:SetPoint("TOPLEFT", band, "TOPLEFT", 6, -4)
    band.title:SetTextColor(1, 0.82, 0)
    if band.title.SetShadowOffset then band.title:SetShadowOffset(1, -1) end
    band.tag = band:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    band.tag:SetPoint("TOPLEFT", band.title, "BOTTOMLEFT", 1, -4)
    band.tag:SetPoint("RIGHT", band.art, "LEFT", -12, 0)
    band.tag:SetJustifyH("LEFT")
    if band.tag.SetWordWrap then band.tag:SetWordWrap(false) end
    band.tag:SetTextColor(0.92, 0.88, 0.78)
    main.band = band

    -- the module tiles stand out from the window's left side, under the portrait
    main.sideW = NSIDE_W
    tabStrip = CreateFrame("Frame", nil, main)
    tabStrip:SetPoint("TOPRIGHT", main, "TOPLEFT", 4, -NSIDE_TOP)
    tabStrip:SetWidth(NSIDE_W)
    tabStrip:SetHeight(NSIDE_H)
    -- under the window's frame, so the open tile looks tucked into its edge
    tabStrip:SetFrameLevel(math.max(0, (main:GetFrameLevel() or 1) - 1))
    if main.SetClampRectInsets then main:SetClampRectInsets(-NSIDE_W, 0, 0, 0) end
    content = CreateFrame("Frame", nil, main)
    content:SetPoint("TOPLEFT", main, "TOPLEFT", 10, -62)
    content:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -10, 10)
    local inset = Wd.FromTemplate("Frame", main, "InsetFrameTemplate")
    if inset then
        inset:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        inset:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)
        inset:SetFrameLevel(math.max(0, (content:GetFrameLevel() or 2) - 1))
        main.inset = inset
    end
    return main
end

function UI:MainFrame() return main end

function UI:CreateMain()
    if not createNativeMain() then
    main = CreateFrame("Frame", "RUIN_MainFrame", UIParent)
    main:SetSize(WINDOW_W, WINDOW_H)
    Wd.Skin(main, "bg", 0.97, "border")
    if Wd.GameWindowEdge then Wd.GameWindowEdge(main) end
    local shade = main:CreateTexture(nil, "BACKGROUND", nil, -8)
    shade:SetPoint("TOPLEFT", -4, 4)
    shade:SetPoint("BOTTOMRIGHT", 4, -4)
    shade:SetColorTexture(0, 0, 0, 0.55)

    -- Title bar: the RUIN mark, the brief's tagline, connection state, close.
    local bar = CreateFrame("Frame", nil, main)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(TITLE_H)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and barBg.SetGradient and pcall(barBg.SetGradient, barBg, "VERTICAL",
        CreateColor(P.bg[1], P.bg[2], P.bg[3], 1), CreateColor(P.panelHi[1], P.panelHi[2], P.panelHi[3], 1))
    if not ok then barBg:SetColorTexture(P.panel[1], P.panel[2], P.panel[3], 1) end
    local rule = bar:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(P.border[1], P.border[2], P.border[3], 1)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", 0, 0)

    local ring = drawMark(bar, 34)
    ring:SetPoint("LEFT", 10, 0)
    local word = bar:CreateFontString(nil, "OVERLAY")
    word:SetFontObject(GameFontNormalHuge)
    word:SetFont(TITLE_FONT, 28, "")
    word:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
    word:SetShadowOffset(1, -1)
    word:SetShadowColor(0, 0, 0, 1)
    word:SetText("RUIN")
    word:SetPoint("LEFT", ring, "RIGHT", 8, 1)
    local divider = bar:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(P.border[1], P.border[2], P.border[3], 1)
    divider:SetSize(1, 28)
    divider:SetPoint("LEFT", word, "RIGHT", 14, -1)
    local tagline = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tagline:SetText("GAMING COMPANION APP")
    tagline:SetTextColor(P.gold[1] * 0.9, P.gold[2] * 0.9, P.gold[3] * 0.9)
    tagline:SetPoint("BOTTOMLEFT", divider, "RIGHT", 14, 1)
    local motto = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    motto:SetText("Guide  ·  Gear  ·  Quests  ·  Guild")
    motto:SetTextColor(P.sub[1], P.sub[2], P.sub[3])
    motto:SetPoint("TOPLEFT", divider, "RIGHT", 14, -2)

    local close = closeButton(bar, function() main:Hide() end)
    close:SetPoint("RIGHT", -10, 0)
    -- the connection state, in a quiet pill
    local pill = CreateFrame("Frame", nil, bar)
    pill:SetHeight(22)
    Wd.Skin(pill, "bg", 0.55, "line")
    main.statePill = pill
    main.state = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    main.state:SetPoint("RIGHT", close, "LEFT", -20, 0)
    main.stateDot = pill:CreateTexture(nil, "OVERLAY")
    main.stateDot:SetSize(7, 7)
    main.stateDot:SetRotation(math.pi / 4)
    main.stateDot:SetPoint("RIGHT", main.state, "LEFT", -7, 0)
    pill:SetPoint("LEFT", main.stateDot, "LEFT", -9, 0)
    pill:SetPoint("RIGHT", main.state, "RIGHT", 10, 0)

    -- the module tabs, standing out from the window's left edge (past the
    -- game-style border, when the window has one)
    main.side = true
    tabStrip = CreateFrame("Frame", nil, main)
    local out = main.ruinWindowEdge and 6 or 0
    tabStrip:SetPoint("TOPRIGHT", main, "TOPLEFT", 2 - out, -(TITLE_H + 12))
    tabStrip:SetWidth(SIDE_W)
    tabStrip:SetHeight(SIDE_H)
    tabStrip:SetFrameLevel((main:GetFrameLevel() or 1) + 25)
    -- the window stays on screen with its tabs
    if main.SetClampRectInsets then main:SetClampRectInsets(-(SIDE_W + out), 0, 0, 0) end
    content = CreateFrame("Frame", nil, main)
    content:SetPoint("TOPLEFT", main, "TOPLEFT", 10, -(TITLE_H + 10))
    content:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -10, 10)
    Wd.Skin(content, "panel", 0.55, "border")
    end

    main:SetFrameStrata("HIGH")
    if main.SetToplevel then main:SetToplevel(true) end
    main:SetClampedToScreen(true)
    local pos = ns.db.window
    main:ClearAllPoints()
    if type(pos) == "table" and pos.point then
        main:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
    else
        main:SetPoint("CENTER")
    end
    main:EnableMouse(true)
    main:SetMovable(true)
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", main.StartMoving)
    main:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db.window = { point = point, rel = rel, x = x, y = y }
    end)
    main:Hide()
    tinsert(UISpecialFrames, "RUIN_MainFrame")
    main:SetScript("OnShow", function()
        sound("IG_CHARACTER_INFO_OPEN")
        UI:Refresh()
    end)
    main:SetScript("OnHide", function() sound("IG_CHARACTER_INFO_CLOSE") end)
    UI:ApplyScale()
    UI:LayoutTabs()
    updateChrome()
end

function UI:Refresh()
    if not main or not main:IsShown() then return end
    updateChrome()
    refreshGuild()
    refreshSettings()
end

-- The window opens at 1.15 times its drawn size (what couch mode used to
-- give), couch mode at 1.35; either way never bigger than fits the screen.
local BASE_SCALE, COUCH_SCALE = 1.15, 1.35
function UI:ApplyScale()
    local scale = (ns.db and ns.db.settings.couchMode) and COUCH_SCALE or BASE_SCALE
    if main and UIParent and UIParent.GetHeight then
        local sh, sw = UIParent:GetHeight() or 0, UIParent:GetWidth() or 0
        local h, w = main:GetHeight() or 0, (main:GetWidth() or 0) + (main.side and SIDE_W or main.sideW or 0)
        if h > 0 and w > 0 and sh > 0 and sw > 0 then
            scale = math.min(scale, (sh * 0.94) / h, (sw * 0.96) / w)
        end
        scale = math.max(scale, 0.75)
    end
    if main then main:SetScale(scale) end
    if dialog then dialog:SetScale(scale) end
    if confirm then confirm:SetScale(scale) end
    if ns.OffGuild and ns.OffGuild.ui then ns.OffGuild.ui:SetScale(scale) end
    if ns.Widgets.ApplyHudScale then ns.Widgets.ApplyHudScale() end
end

function RUIN_ToggleWindow()
    if not ns.db then return end
    if not main then UI:CreateMain() end
    if main:IsShown() then main:Hide() else main:Show() end
end

function RUIN_OnAddonCompartmentClick()
    RUIN_ToggleWindow()
end

BINDING_HEADER_RUIN = "RUIN"
BINDING_NAME_RUIN_TOGGLE = "Toggle RUIN window"

UI:AddTab("Guild", buildGuildPanel, nil, { alias = "Org" })
UI:AddTab("Settings", buildSettingsPanel, nil, { alias = "Options" })

for _, ev in ipairs({ "KEY_CHANGED", "PEERS_CHANGED", "ROSTER_UPDATED", "CHANNELS_CHANGED", "GUILD_CHANGED", "KEY_JOIN_CHANGED", "GUILD_SETTINGS_CHANGED" }) do
    ns:Subscribe(ev, function() UI:Refresh() end)
end
