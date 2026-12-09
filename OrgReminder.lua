-- RUIN Core: no org key at login.
-- A little after login or a reload (guildmates hand the key over by
-- themselves in the first seconds), a player without an org key is told in
-- chat, and the Import org key window opens, unless they ticked
-- "Do not ask again" in it. The chat line shows either way.
local _, ns = ...

local WAIT = 20      -- seconds after login: time for a guildmate to send the key

local function check()
    if not ns.Org or ns.Org:Get() then return end
    ns:Print("|cffff6060No Active Org Key.|r Import one under Settings > Org (or type /ruin key import).")
    if ns.db and ns.db.settings and ns.db.settings.noKeyPrompt then return end
    local function open()
        if ns.Org:Get() then return end
        if ns.UI and ns.UI.PromptImport then ns.UI:PromptImport(true) end
    end
    -- never over a fight: wait until it's over
    if InCombatLockdown and InCombatLockdown() then
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); open() end)
    else
        open()
    end
end

ns:Subscribe("LOGIN", function() C_Timer.After(WAIT, function() pcall(check) end) end)

-- a key arrived while the login window was open: close it
ns:Subscribe("KEY_CHANGED", function()
    local d = rawget(_G, "RUIN_TextDialog")
    if d and d:IsShown() and d.dontAsk and d.dontAsk:IsShown() and ns.Org:Get() then d:Hide() end
end)
