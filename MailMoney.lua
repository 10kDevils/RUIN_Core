-- RUIN Core: what the mail paid you. While the mailbox is open, money coming
-- in is added up and said once in chat: when Open All has finished (the
-- game's button, or a mail addon's), or when you close the mailbox after
-- taking mail one at a time. Money going out (postage, cash on delivery) is
-- left out.
local ADDON, ns = ...
local R = RUIN_API
if not R then return end
local W = R.Widgets

local MM = {}
ns.MailMoney = MM

MM.QUIET = 3                -- seconds with nothing new before Open All counts as done
-- Open All buttons: the game's and the common mail addons'
MM.OPEN_ALL = { "OpenAllMail", "PostalOpenAllButton", "TSM_OpenAllMail", "BulkMailInboxFrameOpenAll" }

local open, last, total, letters = false, nil, 0, 0
local bulk, bulkAt, hooked = false, 0, {}

local function on() return not (ns.db and ns.db.settings and ns.db.settings.mailMoney == false) end

-- says the total so far, once, and starts over
function MM.Report()
    if total > 0 and on() then
        ns:Print(("You received %s from %d %s."):format(W.Money(total), letters, letters == 1 and "letter" or "letters"))
    end
    local said = total
    total, letters, bulk = 0, 0, false
    return said
end

function MM.Total() return total, letters end

-- Open All: wait until the opening stops, then say the total
local function quietCheck()
    if not bulk then return end
    if GetTime() - bulkAt >= MM.QUIET - 0.05 then
        MM.Report()
    else
        C_Timer.After(MM.QUIET - (GetTime() - bulkAt), quietCheck)
    end
end

local function busy()
    if not bulk then return end
    bulkAt = GetTime()
end

function MM.StartBulk()
    bulk, bulkAt = true, GetTime()
    C_Timer.After(MM.QUIET, quietCheck)
end

local function hookButtons()
    for _, n in ipairs(MM.OPEN_ALL) do
        local b = rawget(_G, n)
        if type(b) == "table" and not hooked[n] and b.HookScript then
            hooked[n] = true
            b:HookScript("OnClick", MM.StartBulk)
            -- the game's own button says when it has finished
            if type(b.StopOpening) == "function" and hooksecurefunc then
                pcall(hooksecurefunc, b, "StopOpening", function() if bulk then C_Timer.After(0.5, MM.Report) end end)
            end
        end
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "PLAYER_MONEY", "MAIL_INBOX_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        hookButtons()
        if not open then open, last, total, letters, bulk = true, GetMoney(), 0, 0, false end
    elseif event == "MAIL_CLOSED" then
        if open then
            open = false
            MM.Report()
        end
    elseif event == "PLAYER_MONEY" then
        local now = GetMoney()
        if open and last and now > last then
            total = total + (now - last)
            letters = letters + 1
            busy()
        end
        last = now
    elseif event == "MAIL_INBOX_UPDATE" then
        busy()
    end
end)
MM.frame = ev
