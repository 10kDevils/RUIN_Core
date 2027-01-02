-- RUIN Core: update tools
-- * What's new: after RUIN updates, once per version, a short letter of what
--   changed (Settings > Options > What's new, or /ruin news, shows it again).
-- * The game's right-click menu on a player (target, party, raid, chat name,
--   friends) gets a RUIN part: their RUIN version (or "Check RUIN version"),
--   "Ask to update" for officers when they are behind, and "Report to the
--   Watch". Nothing of Blizzard's is replaced: RUIN adds lines through the
--   game's own menu API, and a client without it simply shows no RUIN lines.
local ADDON, ns = ...

local Wd = ns.Widgets
local P = Wd.PALETTE
local C = Wd.COLORS
local GREY, GREEN, RED = C.dim, C.good, C.bad

local Updates = {}
ns.Updates = Updates

Updates.DOWNLOAD = "github.com/10kDevils/RUIN_Suite/releases/latest"

-- What changed, newest first. Short, in players' words.
Updates.NOTES = {
    { "0.9.16", {
        "Sync from Discord, in Muster's Events: press Sync to App in Discord, copy the code and paste it here. Your events and sign-ups are up to date, and your RUIN passes what's new on to the whole org.",
        "Muster's Copy for Discord is now called Sync to Discord.",
        "Writing in guild chat from RUIN's chat page, recruiting whispers and party quest reports work again on WoW Forever.",
    } },
    { "0.9.15", {
        "New to RUIN in an org guild? A guildmate's RUIN now offers you the org key: accept it, and you're connected to every guild in the org.",
    } },
    { "0.9.14", {
        "Guilds stay connected: a guild that missed a change of the org key is found and reconnected by itself, without an officer logging in there.",
        "Messages sent right after connecting no longer get lost.",
    } },
    { "0.9.13", {
        "With RUIN Muster: sign up with one button per role. It shows the role's count and fills up as people join, and the event's title is always in full view.",
        "For officers: Kick + letter (Guild > Roster) removes a member and mails them a letter to apply to one of the org's other guilds.",
    } },
    { "0.9.12", {
        "Rosters of big guilds arrive: a guild of a thousand members now reaches the rest of the org.",
        "Org chat shows only the guild's short name and the player. Richer colors in the RUIN window.",
        "With RUIN Pathfinder: every route step can be done at the level you reach it, a memory leak is fixed, and the tracker wraps long steps over up to four lines.",
    } },
    { "0.9.9", {
        "New: the Technical Officer, named by the org admin to help run the org (Settings > Org). Handing over the admin makes you the Technical Officer, and if the admin is away 30 days they can take over.",
        "With RUIN Muster: sign up as Melee or Ranged instead of DPS, and events can ask for each. Make events from your org's Discord, too.",
    } },
    { "0.9.8", {
        "Fixed: the guild bank is logged again, every tab you may view. Fixed: a stutter opening or closing bags with the RUIN minimap style.",
        "Event times in your clock: 12-hour or 24-hour (Settings > Display > Clock). /ruin lag names the module behind a slow moment.",
        "With RUIN Muster: sign up for events from your org's Discord. With RUIN Exchange: no more stutter from Fill crates when opening or closing bags.",
    } },
    { "0.9.7", {
        "Fixed: org chat, org warnings, Muster events and everything else on the org channel reach other members again (RUIN now uses your full character name). /ruin net shows your connection.",
        "With RUIN Muster: Copy for Discord puts upcoming events and sign-ups in your org's Discord. Settings > Feedback > About says what leaves the game.",
    } },
    { "0.9.6", {
        "Org chat, org warnings and events reach everyone again after the org's data key changes, even members who were offline or haven't updated yet.",
        "No org key? RUIN asks at login (tick Do not ask again to stop the window). The org admin can create events on any character.",
        "With RUIN Finder: every Muster event of the activity you picked shows on the board.",
        "With RUIN Pathfinder: much less memory, and /path memcheck to see where it goes.",
    } },
    { "0.9.5", {
        "New: a recap of the org's week on your first login each Monday (/ruin recap), a guided tour of RUIN for new members (/ruin tour), and a newcomer checklist for officers (Guild > Welcome).",
        "The Planner page in RUIN's style, a tidier Options page (About is under Feedback now), and steadier auction house prices for bags and other commodities.",
        "With RUIN Muster: raid readiness (Plan > Readiness), a reminder the day before a raid, the Wishlist (Loot > Wishlist), and Most Wanted now catches you up on the whole org's kills and deaths.",
        "With RUIN Codex: raid loot wishlists from your BiS picks, shown on item tooltips.",
        "With RUIN Exchange: the lowest price that sells at no loss, and crafts that make money.",
        "With RUIN Pathfinder: the Group tab, for quests with your party.",
    } },
    { "0.9.3", {
        "The Census shows how long ago each guild master was on.",
        "With RUIN Codex: at level 60, pick BiS, 2nd BiS, 3rd BiS, 4th BiS or 5th BiS, and every slot and your character switch to that pick.",
        "With RUIN Codex: Best in Slot lists only gear you can get now. Onyxia's Lair, Barrow Deeps and Hyjal Summit join on 9 December.",
    } },
    { "0.9.2", {
        "New: chat tells you how much gold your mail brought, after Open All or when you close the mailbox. Turn it off in Settings > Options.",
        "Steadier on boats, zeppelins and portals: RUIN stays hands-off during loading screens and catches up once you arrive. The quest tracker keeps up after kills and loot, and tooltips no longer break lines at coin icons or links.",
        "With RUIN Finder: a Flags tab. Flag a Ninja, Quitter, Scrub or Toxic player for the whole org, and get a chat line, window, sound and frame glow when you group with one.",
        "With RUIN Exchange: tooltips show the average price you paid for what you hold.",
        "With RUIN Pathfinder: eight Fastest routes from 10 to 60, and no reminders for hand-in-only quests.",
    } },
    { "0.9.1", {
        "New: an Experience Bar row in Settings > Customization > Game Frames dresses the experience and reputation bars in any of RUIN's looks.",
        "With RUIN Pathfinder: reminders only for quests you can take now, with their earlier quests done.",
        "With RUIN Exchange: a Waylaid Crates category in the auction house's Buy list, sorted Apprentice to Artisan, lists everything that fills a crate and marks the cheapest. A Fill crates button beside your bags fills each crate with the cheapest bundle you carry.",
        "With RUIN Exchange: prices use the lowest listing last seen on the auction house, and the deposit follows the game's.",
    } },
    { "0.9.0", {
        "New: Settings > Customization holds the looks for the minimap, objective tracker, world map and quest log (moved from Pathfinder, so they work without it), plus Pathfinder's tracker and waypoint.",
        "New: a setup guide for guild leaders starting an org. No more \"No player named ... is currently playing\" spam when keys change, and RUIN does less work for each org message.",
        "With RUIN Pathfinder: new Alliance 1-60 levelling routes planned for the most experience an hour, Suggested for you, session time, class quests, a Group button and Follow my party leader. Route names start with their levels; quests from dropped items mark where the item drops.",
        "With RUIN Finder: Join replaces Layers. Ask a member to invite you to reach their layer, or ask anyone in your zone.",
        "With RUIN Muster: Attendance for each player, reminders before events you signed up for, and the rally point always shows on event rows.",
        "With RUIN Codex: the best quest reward for you is marked when a quest offers a choice.",
        "With RUIN Exchange: a Watch list for items you want to buy, and Waylaid Crates list each bundle with its auction house price.",
    } },
    { "0.8.10", {
        "With RUIN Exchange: the auction house tooltip no longer bounces or grows a moment after it shows.",
    } },
    { "0.8.9", {
        "RUIN's map marks (org member counts, Mark on Map) keep their size while you zoom, shadow included, and stay on their zones on OpenMap's map.",
        "Right-click a quest or waypoint mark on the map to clear it, or /ruin clearmap to clear them all.",
        "Promote, Demote and Remove work again (Remove takes two clicks), and Roster and People say how many characters your search shows.",
        "With RUIN Codex: a slider on the Best in Slot tab previews your best gear at higher levels, and a piece that's still best at 60 gets a gold check.",
        "With RUIN Exchange: the auction house is scanned the whole time it's open, crafting reagents first, and every price goes to the org.",
        "With RUIN Pathfinder: routes drop quests more than 3 levels above them, and the minimap N keeps working in dungeons.",
    } },
    { "0.8.6", {
        "After /org <message>, your chat box stays on Org for the next lines, like /g or /p, until you switch with another chat command.",
        "Org chat shows players' full names, and is the same blue as the [RUIN] tag.",
    } },
    { "0.8.5", {
        "The pop-out guild chat (/ruin chat) resizes from its corner, locks in place, and has an Opacity setting for its background.",
        "Org chat: /org <message> talks in a channel only the org's members can see, also in Guild > Chat > Org chat. It's sky blue; Settings > Options picks another color.",
        "Org announcements: officers and the org admin can put a message on every member's screen with the raid warning sound (/orgwarn or /ow, or Announce in Org chat).",
        "Map pins show on the world map again with OpenMap's stitched map, placed where they belong and drawn above its map art.",
    } },
    { "0.8.4", {
        "The RUIN window is larger: it opens at the size couch mode used to give, and couch mode makes it larger still (never bigger than your screen).",
        "With RUIN Codex: a Best in Slot tab, first in Codex, shows your character with the best piece you can wear at your level for every slot, and after a class trainer a prompt puts the new ranks you learned on your action bars.",
        "With RUIN Exchange: the AH price follows the auction house you just searched, crafting counts how many a recipe really makes, and hovering a recipe's cost per point shows how it's worked out.",
    } },
    { "0.8.2", {
        "The RUIN window is a native Blizzard window by default, built from the game's own frame, buttons, check boxes, tabs and menus, with large module buttons across the top. Settings > Options > Window style switches back to RUIN's navy look.",
        "Fewer frame stutters: long messages, the guild roster and Pathfinder's quest reminders do much less work at once. /ruin perf lists the addons with the longest frames.",
        "With RUIN Exchange: soulbound items are never sent to the auction house; the tooltip and the bag sweep weigh disenchanting, crafting and the vendor instead.",
    } },
    { "0.8.1", {
        "With RUIN Pathfinder: a quest's details on the world map are readable in every look.",
    } },
    { "0.8.0", {
        "The RUIN window can look like a Blizzard window (Settings > Options > Window style), every module keeping its color for accents. Options now comes first in Settings.",
        "Every tooltip in the suite is compact and opens beside what you point at. Drop-down lists can open past the window's edge. /ruin errors lists RUIN's own recent errors.",
        "With RUIN Pathfinder: a Customization tab with eight looks (Blizzard, RUIN, Ink and each module's color) for the minimap, objective tracker, world map and quest log, tracker and waypoint, with a Background opacity for each, or All styles at once.",
        "With RUIN Pathfinder: the waypoint's travel time follows your speed (mounted, flying, boosted), it rises over faraway spots, and View Location on the Quests page opens your map on the quest.",
        "With RUIN Codex: Scarlet Monastery is four wings, bosses stand apart, a loot filter by armor or weapon type, green arrows on upgrades, dungeons sorted by level, and rechecked stat weights.",
        "With RUIN Finder: Link in chat puts a link to your listing in chat; anyone with Finder can click it to open the board on it.",
        "With RUIN Muster: posted events go on the Guild Calendar too, Slayers counts kills on WoW Forever, and Wanted is the first tab.",
        "With RUIN Exchange: the tooltip's AH price is the low end of the last week's prices.",
    } },
    { "0.7.4", {
        "People: the search box searches what the view groups by: classes, zones, levels (60, or a range like 40-49) or professions. The Roster searches names.",
    } },
    { "0.7.3", {
        "RUIN tells you when a new version is out (in chat, and once in a window): update through CurseForge or GitHub.",
        "RUIN below the org's minimum version hears it from RUIN itself, with the update window; nobody whispers anyone.",
        "With RUIN Pathfinder: the minimap options work on WoW Forever: the map no longer goes see-through.",
    } },
    { "0.7.2", {
        "Security: the org key is signed by the admin, so nobody else can change it, and the admin can't be impersonated by taking a character's old name. Save your admin recovery code (Settings > Org).",
        "Security: once the admin raises the org's minimum version (Settings > Org), org traffic is encrypted. Only members of the org's guilds can read it, even if the key phrase leaks, and people who leave a guild are locked out.",
        "Privacy: RUIN no longer sends anything derived from your BattleTag.",
        "RUIN older than the org's minimum version can't connect, and says how to update (CurseForge or GitHub).",
    } },
    { "0.7.1", {
        "With RUIN Finder: \"Which one\" is a dropdown that follows the activity (every dungeon, raid or questing zone, PvP, Rares, Professions, Social), and the new activity Rares sits below Questing.",
        "With RUIN Finder: the Spec box starts on Auto (your spec from your talents, from Codex when it's installed), lists professions for Professions and the tone for Social.",
        "With RUIN Finder: set your group's size and it stops taking join requests once full (tick Allow Queue to keep taking them); everyone asking to join shows on your listing card with Invite and Decline.",
        "With RUIN Finder: place the guild tag around your target frame (Finder > Where); it starts on the right side.",
        "With RUIN Pathfinder: the minimap can wear the game's own look or Pathfinder's modern one, and the tracker can dock to it (Options > Minimap): it grows up, down or sideways away from the map.",
        "With RUIN Pathfinder: Mark on map opens the world map on the quest's giver, the alert window and tracker match the new look, and the edge arrow sits right on the edge of the waypoint.",
    } },
    { "0.7.0", {
        "A new look for the whole suite: flat tabs with RUIN's own icons, a drawing in each page's header, buttons that take the page's color when you use them, real check marks, slim scroll bars and cleaner menus.",
        "Security: a new officer channel goes only to officers RUIN can vouch for, and the admin can lock a demoted officer out (Settings > Org > Lock out officer). Shared prices, quest places, drop counts and crafts are checked before they count.",
        "Privacy: Settings > Display > What RUIN shares about you, to switch off each thing RUIN shares (your zone, recipes, prices, loot, quest log, quest places).",
        "The org admin can hand the admin over to another player (Settings > Org > Transfer admin). Anyone can Leave org, and the admin can Disband it (/ruin leave, /ruin disband).",
        "Community links are read however you write them, and changes reach every member online at once.",
        "With RUIN Pathfinder: the quest database is built in now, so zone and dungeon routes work with nothing else installed. If you still have a RUIN_QuestData folder, you can delete it.",
        "With RUIN Pathfinder: a new route planner walks less (quests that share targets are done in one step), and \"Quests in your log\" in the Guide plans the best order for every quest you have.",
        "With RUIN Pathfinder: reminders when you walk past a quest giver on your route, or into a quest's targets without the quest, in a small alert window with Mark on map.",
        "With RUIN Pathfinder: the Waypoint Editor holds everything about the waypoint: what it shows, its position, when it hides, and when it moves to the screen edge (10% from each side to start). Its card shows at the edge too.",
        "With RUIN Pathfinder: the atlas learns where RUIN members really pick up and hand in quests on WoW Forever. Tabs are now Quests, Guide, Routes, Record, Options, and the original key bindings are back.",
        "With RUIN Codex: Auto spec reads your talent points, so the upgrade line weighs the right spec. A one-hander is compared with your best off hand against a two-hander, and spell math shows on macros too.",
        "With RUIN Exchange: prices keep the lowest buyout, the tooltip's advice is colored (vendor green, AH gold, craft or disenchant red), and the Working Overtime talent counts in skill-up costs (Leveling page).",
    } },
    { "0.6.0", {
        "With RUIN Pathfinder: the step gets the game's waypoint, a pin in the world over the spot with the distance under it.",
        "With RUIN Pathfinder: the tracker's arrow now shows and points the way, even to the next zone over.",
        "Money everywhere shows the game's gold, silver and copper coin icons.",
        "With RUIN Pathfinder: a RUIN waypoint pin over what you're tracking, and Route and Tracked tabs on the tracker.",
    } },
    { "0.5.4", {
        "The party dungeon strip hides while you're inside a dungeon or raid.",
        "Item lookups go out a few at a time, and \"You're doing that too fast\" now says what was asked just before (/ruin toofast).",
        "RUIN waits while other addons are sending and slows down after \"too fast\", so the two don't trip the server's limit together.",
        "With RUIN Pathfinder: City of Dalaran's quest route has every quest, in order, from the attunement to the follow-ups.",
        "With RUIN Pathfinder: a route to the Cozy Sleeping Bag for each faction.",
        "With RUIN Pathfinder: a quest route for every zone, all routes in the Guide's list, and a checkbox to hide the ones you don't want there.",
        "With RUIN Exchange: opening the auction house scans every listing (once every 15 minutes), so prices fill in without searching. /ex scan asks for one.",
        "With RUIN Exchange: your profession window and profession trainers show each recipe's Price per Point, using how close it is to grey.",
        "With RUIN Exchange: vendor prices are tracked and used when they beat the auction house, marked as vendor.",
        "With RUIN Exchange: Leveling uses current RUIN prices, and the Prices list shows the newest prices with their names.",
    } },
    { "0.5.3", {
        "No more Disable / Ignore popup for RUIN Core on reload in WoW Forever.",
        "Fixed \"You're doing that too fast\" when hovering players.",
        "Settings > Org keeps the key phrase hidden, so it never shows on a stream. Show key phrase reveals it for 20 seconds.",
        "With RUIN Exchange: Find: Crafters shows one row per recipe, with the online member who has the lowest skill (they gain the most from crafting it). Click their name for everyone else who can craft it, and switch on Offline crafters to include members who are offline. Whisper now uses the full name.",
        "With RUIN Codex: click an item in the Dungeon Journal for its full tooltip. Each boss shows how often RUIN killed it and how often each listed drop dropped, and a new General list shows the greens and blues from the dungeon's mobs with their chance per mob looted.",
        "Gold accents on buttons, check boxes, tabs and section titles make every page easier to read.",
        "Buttons that open another RUIN addon wear its color: Post in Muster is orange, Quest route is Pathfinder green.",
        "With RUIN Codex: the Journal's sections fold (click a header); quests start folded.",
        "With RUIN Codex: every dungeon in the Journal shows everything that drops there, boss by boss, plus trash, read from the quest database while you play. Click an item for its tooltip.",
        "With RUIN Codex and Pathfinder: the Dungeon Journal lists every quest a dungeon has for your faction, with where it starts, the quests that unlock it and whether you've done it. Quest route opens a Pathfinder route through all of them, unlocking quests first; Pathfinder's Routes page has one for every dungeon.",
        "With RUIN Finder: the census mark on a zone's map is now just the winged R, in the corner with the member count. Continent and world maps still show a mark on each zone.",
    } },
    { "0.5.2", {
        "The party dungeon strip shows only the top dungeon now. The button under it opens the other dungeons your party could run, and Show less closes them again.",
        "With RUIN Codex, the party dungeon signal asks Codex whether a drop is an upgrade, so items whose spell damage or healing is on an \"Equip:\" line count for casters and healers.",
    } },
    { "0.5.1", {
        "Party dungeon signal: with Ruinous Forever Planner, RUIN tells your party which dungeon your planner wants. A small strip shows each dungeon, like DM, with a dot per player: filled gold needs a gear upgrade there, a gold ring could use it.",
        "The more of you need the same dungeon, the louder it gets: a toast, then a pulse, a sound and a Run it? button that says \"3 of 5 need DM\" in party chat. One player posts it automatically once it gets loud. Both switches are on the Planner page's Org tab, or /ruin party off.",
    } },
    { "0.5.0", {
        "RUIN 0.5.0: the whole suite moves to 0.5.0 together, with the RUIN emblem and a clean start on Retail.",
    } },
    { "0.4.9", {
        "The official RUIN emblem, the winged R, now marks RUIN across the app: the title bar, the Guild page and tab, the What's new window and the AddOns list.",
    } },
    { "0.4.8", {
        "Retail: the \"blocked from an action\" popup at login is gone (RUIN no longer asks for the combat log there).",
    } },
    { "0.4.7", {
        "Retail: RUIN no longer reorders your chat channels.",
    } },
    { "0.4.6", {
        "With Ruinous Forever Planner installed, the RUIN window has a Planner page: Now, Gear, Quests, Guide, Rating and more, plus Org, which shows who in RUIN needs drops from which dungeon.",
        "Pathfinder reads the quest database that comes with the planner for quest places and routes.",
        "Codex: dungeon and raid drops reach the whole org more reliably, including groupmates without RUIN, and you catch up on drops you missed while offline.",
        "Exchange: the Planner page shows who in RUIN can craft your targets and uses RUIN's auction prices for selling.",
    } },
    { "0.4.5", {
        "Security update: RUIN now checks who really sent every message. Only the org admin changes the org key, and only the admin and officers can sanction anyone.",
        "Chat: a line shows as its author's only when they sent it; a relayed line says who relayed it (via Name).",
        "Links in other players' text stay clickable; fake system lines, colors and links no longer get through.",
        "Muster, Exchange, Finder and Pathfinder check each message against its sender: nobody changes someone else's event, sign-up, listing, request or the treasury book.",
    } },
    { "0.4.4", {
        "Guild > Watch is for officers only. Members report a player by right-clicking them, from People or a chat line, or with /ruin report.",
        "Muster has five tabs: Events, Plan (Groups and Squads), Loot (Reserves and Drops), Wanted (Most Wanted and Bounties) and Sightings.",
        "Exchange: History sits right after Requests.",
        "Roster: the My note button fits its name.",
    } },
    { "0.4.3", {
        "Guild page: a census of every guild (members, online, average level, guild master), with search and 30-day history.",
        "Guild > People: the hierarchy, inactive members, members by class, zone, level or profession, and offices guild masters appoint.",
        "Guild > Watch: report a player to the officers; officers warn, mute, hide players and handle cases. Sanctions follow the BattleTag.",
        "Guild > Chat: search, pinned lines and block words. Right-click a line for more.",
        "Guild > Bank: the guild bank as a guildmate last saw it.",
        "Not in a RUIN guild yet? The Guild page helps you find members and ask to join.",
        "Right-click a player: their RUIN version, and Report to the Watch.",
        "Finder: where members are, layers and layer hops, RUIN marks on members' nameplates, and the world boss and buff timers (moved from Muster).",
        "Muster: an automatic Most Wanted list, the War Room for squads and after-action reports, and loot notes.",
        "Exchange: the guild treasury book and a crafting history both sides confirm.",
    } },
    { "0.4.2", { "Settings > Feedback opens a new issue on the Companion App's GitHub." } },
}

local function newer(a, b) return ns.CompareVersions(a, b) > 0 end

-- Notes for versions after `since` (nil = all), newest first.
function Updates:NotesSince(since)
    local out = {}
    for _, v in ipairs(Updates.NOTES) do
        if not since or newer(v[1], since) then out[#out + 1] = v end
    end
    return out
end

---------------------------------------------------------------------------
-- The What's new letter
---------------------------------------------------------------------------
local letter
local LETTER_W = 560
local BODY_W = LETTER_W - 56
local function getLetter()
    if letter then return letter end
    local f = CreateFrame("Frame", "RUIN_WhatsNew", UIParent)
    f:SetSize(LETTER_W, 340)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    Wd.Skin(f, "panel", 0.97, "glow")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.emblem = ns.Brand.Draw(f, 40, "wide", "ARTWORK")
    f.emblem:SetPoint("TOP", 0, -12)
    f.title = Wd.Label(f, "", "GameFontNormalLarge")
    f.title:SetPoint("TOP", f.emblem, "BOTTOM", 0, -6)
    -- the notes scroll between the title and the footer, however long they are
    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 20, -86)
    sf:SetPoint("BOTTOMRIGHT", -30, 50)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(BODY_W, 10)
    sf:SetScrollChild(child)
    if Wd.SmoothScroll then Wd.SmoothScroll(sf, 48) end
    f.scroll, f.child = sf, child
    f.body = Wd.Label(child, "", "GameFontHighlight")
    f.body:SetPoint("TOPLEFT", 0, 0)
    f.body:SetWidth(BODY_W)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")
    if f.body.SetSpacing then f.body:SetSpacing(4) end
    f.ok = Wd.Button(f, "Got it", 96, function() f:Hide() end)
    f.ok:SetPoint("BOTTOMRIGHT", -16, 14)
    f.foot = Wd.Label(f, "", "GameFontHighlightSmall")
    f.foot:SetPoint("LEFT", f, "BOTTOMLEFT", 20, 26)
    f.foot:SetPoint("RIGHT", f.ok, "LEFT", -12, 0)
    f.foot:SetWordWrap(false)
    if UISpecialFrames then tinsert(UISpecialFrames, "RUIN_WhatsNew") end
    f:Hide()
    letter = f
    return f
end

function Updates:ShowLetter(since)
    local notes = Updates:NotesSince(since)
    if #notes == 0 then notes = { Updates.NOTES[1] } end
    local lines = {}
    for i, v in ipairs(notes) do
        if i > 3 then break end
        lines[#lines + 1] = C.gold .. "RUIN " .. v[1] .. "|r"
        for _, l in ipairs(v[2]) do lines[#lines + 1] = "  •  " .. l end
        lines[#lines + 1] = " "
    end
    local f = getLetter()
    f.title:SetText(C.gold .. "What's new in RUIN|r")
    f.body:SetText(table.concat(lines, "\n"))
    local textH = f.body:GetStringHeight() or 200
    f.child:SetHeight(math.max(10, textH + 4))
    f:SetHeight(math.max(220, math.min(560, textH + 150)))
    f.scroll:SetVerticalScroll(0)
    if Wd.FitScrollBar then Wd.FitScrollBar(f.scroll) end
    f.foot:SetText(GREY .. "Shown once per update. Settings > Options > What's new, or /ruin news, shows it again.|r")
    f:Show()
end

-- The same letter window for other news (the weekly recap): a title, lines and a footnote.
function Updates:ShowText(title, lines, foot)
    local f = getLetter()
    f.title:SetText(C.gold .. title .. "|r")
    f.body:SetText(table.concat(lines, "\n"))
    local textH = f.body:GetStringHeight() or 200
    f.child:SetHeight(math.max(10, textH + 4))
    f:SetHeight(math.max(220, math.min(560, textH + 150)))
    f.scroll:SetVerticalScroll(0)
    if Wd.FitScrollBar then Wd.FitScrollBar(f.scroll) end
    f.foot:SetText(GREY .. (foot or "") .. "|r")
    f:Show()
    return f
end

-- After an update (not a first install), once, out of combat.
ns:Subscribe("LOGIN", function()
    C_Timer.After(12, function()
        if not ns.db then return end
        local seen = ns.db.lastSeenVersion
        ns.db.lastSeenVersion = ns.VERSION
        if seen and newer(ns.VERSION, seen) and #Updates:NotesSince(seen) > 0 then
            local function show()
                if InCombatLockdown and InCombatLockdown() then return C_Timer.After(10, show) end
                Updates:ShowLetter(seen)
            end
            show()
        end
    end)
end)

---------------------------------------------------------------------------
-- Versions of other players
---------------------------------------------------------------------------
local known = {}          -- normalized name -> { v, t }
local asked = {}          -- normalized name -> time asked

function Updates:VersionOf(name)
    local n = ns.NormalizeName(name or "")
    local p = ns.Presence:OrgPeerByName(name)
    if p and p.v then return p.v, "online now" end
    if known[n] then return known[n].v, "asked" end
    return nil
end

function Updates:Newest()
    local best = ns.VERSION
    for _, p in ipairs(ns.Presence:GetOnlineList()) do
        if p.version and newer(p.version, best) then best = p.version end
    end
    for _, k in pairs(known) do if k.v and newer(k.v, best) then best = k.v end end
    return best
end

function Updates:Check(name)
    local n = ns.NormalizeName(name or "")
    if asked[n] and GetTime() - asked[n] < 120 then return false, "Asked a moment ago." end
    asked[n] = GetTime()
    ns.Comms:Send("VREQ", {}, "PEER", name, ns.Comms.PRIORITY.NORMAL, { player = true })
    C_Timer.After(10, function()
        if not known[n] or known[n].t < GetTime() - 15 then ns:Print(ns.ShortName(name) .. " didn't answer: no RUIN, an older one, or they're busy.") end
    end)
    return true
end

-- (RUIN also asks by itself, to find a guild with an out-of-date org key: OrgSecure.lua)
ns.Comms:Register("VREQ", function(d, sender, scope)
    if scope ~= "PEER" then return end
    local a = { v = ns.VERSION }
    if ns.OrgSecure and ns.OrgSecure.OnHail then ns.OrgSecure.OnHail(d, sender, a) end
    ns.Comms:Send("VANS", a, "PEER", sender, ns.Comms.PRIORITY.NORMAL)
end)

ns.Comms:Register("VANS", function(d, sender, scope)
    if scope ~= "PEER" or type(d.v) ~= "string" then return end
    local n = ns.NormalizeName(sender)
    known[n] = { v = d.v:sub(1, 12), t = GetTime() }
    if ns.OrgSecure and ns.OrgSecure.OnHailAnswer then ns.OrgSecure.OnHailAnswer(d, sender) end
    if not asked[n] or GetTime() - asked[n] > 120 then return end      -- you didn't ask
    ns:Print(("%s runs RUIN %s%s."):format(ns.ShortName(sender), d.v, newer(Updates:Newest(), d.v) and (" (newest: " .. Updates:Newest() .. ")") or ""))
end)

-- Officers ask a player who is behind to update; they see it once a day.
function Updates:AskToUpdate(name)
    if not (ns.Watch and ns.Watch:IsModerator()) then return false, "Only officers can ask." end
    ns.Comms:Send("UPDASK", { v = Updates:Newest() }, "PEER", name, ns.Comms.PRIORITY.NORMAL)
    return true
end

ns.Comms:Register("UPDASK", function(d, sender, scope)
    if scope ~= "PEER" or type(d.v) ~= "string" or not newer(d.v, ns.VERSION) then return end
    if not (ns.Watch and ns.Watch.SenderIsModerator(sender)) then return end
    local today = date("%Y-%m-%d")
    if ns.db.updAskDay == today then return end
    ns.db.updAskDay = today
    ns:Print(("%s asks you to update RUIN: you have %s, %s is out. Get it at %s"):format(ns.ShortName(sender), ns.VERSION, d.v, Updates.DOWNLOAD))
end)

---------------------------------------------------------------------------
-- The right-click menu
---------------------------------------------------------------------------
local MENUS = { "PLAYER", "TARGET", "FOCUS", "PARTY", "RAID_PLAYER", "FRIEND", "CHAT_ROSTER", "COMMUNITIES_WOW_MEMBER" }

local function nameFrom(ctx)
    if type(ctx) ~= "table" then return nil end
    local name = ctx.name
    if (not name or name == "") and ctx.unit and UnitName then
        local n, realm = UnitName(ctx.unit)
        name = n and (realm and realm ~= "" and (n .. "-" .. realm) or n)
    end
    if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
    if ctx.server and ctx.server ~= "" and not name:find("-", 1, true) then name = name .. "-" .. ctx.server end
    return name
end

function Updates:MenuLines(name)
    local lines = {}
    if not name or ns.NormalizeName(name) == ns.NormalizeName(ns.playerName or "") then return lines end
    local v, src = Updates:VersionOf(name)
    if v then
        lines[#lines + 1] = { title = ("RUIN %s%s"):format(v, newer(Updates:Newest(), v) and " (out of date)" or " (up to date)") }
        if newer(Updates:Newest(), v) and ns.Watch and ns.Watch:IsModerator() then
            lines[#lines + 1] = { text = "Ask to update RUIN", fn = function() local ok, e = Updates:AskToUpdate(name); ns:Print(ok and ("Asked " .. ns.ShortName(name) .. " to update.") or e) end }
        end
    else
        lines[#lines + 1] = { text = "Check RUIN version", fn = function() local ok, e = Updates:Check(name); if not ok then ns:Print(e) end end }
    end
    if ns.Watch and ns.Org:Get() then
        lines[#lines + 1] = { text = "Report to the RUIN Watch", fn = function() ns.Watch:PromptReport(name) end }
    end
    return lines
end

local hooked = false
function Updates:HookMenus()
    if hooked or not (Menu and type(Menu.ModifyMenu) == "function") then return end
    hooked = true
    for _, which in ipairs(MENUS) do
        pcall(Menu.ModifyMenu, "MENU_UNIT_" .. which, function(_, root, ctx)
            if not ns.db or (InCombatLockdown and InCombatLockdown()) then return end
            local lines = Updates:MenuLines(nameFrom(ctx))
            if #lines == 0 then return end
            root:CreateDivider()
            root:CreateTitle("RUIN")
            for _, l in ipairs(lines) do
                if l.title then root:CreateTitle(l.title) else root:CreateButton(l.text, l.fn) end
            end
        end)
    end
end

ns:Subscribe("LOGIN", function() Updates:HookMenus() end)
