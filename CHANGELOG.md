# RUIN Core changelog

Versioning: the third number counts the meaningful changes made since the second number last went up.

## 0.9.16

- **Chat sent by RUIN works on WoW Forever again.** Writing in guild chat from RUIN's chat page, recruiting whispers and reporting party quest progress used a function the game has removed.
- For modules (API level 16): checking signed data from outside the game, used by RUIN Muster's Sync from Discord.

## 0.9.15

- **Guild members who never got the org key are offered it.** RUIN takes a first key by itself only from the guild master or rank 1, so members who installed RUIN while neither was online stayed cut off from the org. Now a guildmate with the key offers it, and a window asks them to accept (once every three days at most).

## 0.9.14

- **A guild left behind finds its way back.** When the org's key changed while nobody from a guild was online, that guild stayed on the old key and couldn't hear the rest of the org until someone with the new key logged in there. RUIN now whispers the members it remembers from a guild it can't hear and sends them the current key.
- **A guild away for more than three days gets the data key again.** Its roster copy now vouches for its members for two weeks.
- **Messages sent just after joining a channel aren't lost**: they're sent again a moment later.
- **/ruin net** also lists who last had an older org key.

## 0.9.13

- **Kick + letter** (Guild > Roster, for ranks that can remove members). Tick which of the org's other guilds a member can apply to, check the letter, and one click removes them. The letter goes out by itself the next time you open a mailbox (30 copper), and only if they really left.
- **Your guild's own letter.** Save as standard makes your wording and the ticked guilds the starting point for all your guild's officers.
- **Fixed: Remove, Promote and Demote could miss the click** for players whose game acts when the mouse button is released.

## 0.9.12

- **Rosters of big guilds arrive.** Sharing a roster of about a thousand members took longer than messages may wait to be sent, so it never came over. Rosters now go out a page at a time, show as they arrive, and after that only the changes are sent.
- **Shorter org chat lines.** They show the guild's short name and the player: no "RUIN·" in front, and no "via" for the member who passed the line on.
- **Richer colors in the RUIN window:** module colors, side tabs, page banners and gold.
- **No more chat line about a guild master who has been away.** The Hierarchy page still shows it in red.

## 0.9.11

- **Members who just logged in get everything.** RUIN sends about one message a second and used to drop whatever had waited a minute, so long lists (Kill on Sight, flags, loot notes, the treasury's book, craft requests) reached them cut off, always at the same place. Catch-up messages now wait their turn, and the same list isn't queued twice.
- **Lighter in a big org.** Someone connects all the time in a large org, and each time every member answered at once. With more than 25 online, members who connect close together are answered together.
- **Settings > Org: the admin's buttons fit.** Transfer admin, Technical Officer and Disband org have their own row; Disband ran out of the window.
- 0.9.9 and later can be picked as the org's minimum version right away.

## 0.9.10

- **Overview's Overlord Forever box** says what RUIN Warfront adds beside Overlord (radar, Kill on Sight, bounties and Most Wanted), instead of Muster.

## 0.9.9

- **Melee and Ranged role icons** beside Tank, Healer and DPS, for RUIN Muster's split of DPS into melee and ranged: Melee wears the DPS icon, and Ranged has a bow and arrow in the same style.
- **The Technical Officer.** The org admin can name one player (Settings > Org > Technical Officer, or `/ruin key tech <name>`; they accept) to help run the org with nearly all the admin's tools: adding guilds and changing their officer ranks and tags, a new key or key phrase, locking someone out of the officer channel, the data key, the minimum version, community links and block words, and moderation across the org. Only the admin hands over the admin, names or removes the Technical Officer, removes or renames guilds, and disbands the org; every member's RUIN refuses a change from the Technical Officer that goes further. The Technical Officer has a recovery code of their own.
- **Handing over the admin keeps you on.** Whoever hands the admin over becomes the Technical Officer, unless the org has one already. The new admin can replace or remove them.
- The Technical Officer moderates org-wide like the admin (sanctions, and deleting any Muster event).
- **Fixed: the org key could split.** When the admin and the Technical Officer changed the org key at the same moment, both changes got the same number, and some members kept one while others kept the other until the next change. Every member now keeps the same one (the admin's), and whoever's change lost is told to make it again.
- **Tabs down the side.** RUIN's window has its module tabs down its left side, standing out from the window's edge; the open one is longer and joins the page. Tab order moves up and down (Settings > Options > Tab order). The default order is Guild, Finder, Warfront, Muster, Exchange, Pathfinder, Planner, Codex, Settings. The Blizzard window style's module tiles stand down its left side too, under the portrait. The band under its title bar names the page and says what it's for, washed in the module's color with a rule under it and the module's drawing on the right; the title bar names the app. Sub-tabs line up with the page's text.
- **Warfront has RUIN's own art:** a crossed-swords badge and tab icon, and a header drawing of the front with a radar whose beam sweeps round and lights up the enemies on it.
- **Officers no longer lose the officer channel when it changes during busy traffic.** A long org message (a new org key is about ten parts) that had started going out could have its last parts dropped after a minute in a busy queue, so the officer got nothing; now a message whose first part went out always goes out whole. And an officer whose new officer channel arrived after a newer edit of the key kept the key but stayed off the officer channel until the next change; they now take the channel from it.
- **RUIN Warfront is back** in the RUIN window, as the home for world PvP; Muster's page is now events, rallies, loot and world sightings. The weekly recap's Top Slayers and Most Wanted come from Warfront (or Muster, for members who haven't updated).
- **If the admin disappears.** When the org admin hasn't been on for 30 days, the Technical Officer can take the admin over (Settings > Org > Take over admin, or `/ruin key claim`), and every member is told. The admin's RUIN keeps the org key saying they're active, so this can't happen while they play.

## 0.9.8

- **`/ruin lag`: RUIN's slowest moments.** Every module's game events run through RUIN Core, so the game's profiler (`/ruin perf`) counts all of their time as Core. `/ruin lag` names which module and which event or message took the time: the longest, when, and how often over 50 ms, for today. `/ruin lag reset` starts the list over.
- **Fixed: a stutter when opening or closing bags.** With the RUIN minimap style on, each time the game resized the minimap area (it does when bag windows open and close) RUIN restyled the minimap and walked through every frame in the game looking for the day/night dial, a few hundred milliseconds with a big UI. It now restyles only when the size really changes, once things settle, and looks for the dial only until it's found.
- **Org rosters carry character IDs.** Every guild's roster that RUIN shares across the org (and the one it saves for the RUIN Scribe) now includes each member's character ID, so anything built on rosters, in game or in the org's Discord, can match members exactly instead of by name. Works alongside older RUIN versions: they ignore the IDs, and their rosters simply arrive without them.
- **Fixed: the guild bank wasn't logged.** The game sends a bank tab's items only after RUIN asks for that tab, so snapshots came out empty. RUIN now asks for each tab you may view in turn and reads it once its items arrive. Each tab keeps its newest look, so a member who may view fewer tabs no longer wipes the others.
- **Your guild's roster is saved for the RUIN Scribe.** At logout and on a reload, RUIN saves your own guild's roster (name, level, class, zone, rank, public note, last online: what the org already sees, never officer notes) next to the other guilds' rosters, so the RUIN Scribe can post every guild's roster to your org's Discord.

## 0.9.7

- **Fixed: the org channel carried almost nothing between players.** On WoW Forever the game names a message's sender "Asterion Sumarr", but RUIN signed and addressed everything with just "Asterion" (all the game gives for your own name). No other player could open a sealed org message, so org chat, org warnings, Muster events, rosters and everything else on the org channel was lost, and the admin's own characters weren't recognized. RUIN now uses your full name, read from your guild roster, and still reads messages from players who haven't updated yet.
- **`/ruin net`: connection check.** Shows whether you're on the org channel, your data key against the org's, what arrived and was sent today (and why anything was dropped), and who you heard from in the last day. The counts are kept with your saved data for a few days.
- **About RUIN says what leaves the game:** your org in game, and Muster events in your org's Discord when a member posts them.

## 0.9.6

- **Minimum version: every release since your org began.** The admin's Minimum version list now offers each RUIN release from the one current when the org was made through the one you run, instead of a few fixed versions. New versions join the list as members run them.
- **The org admin can create events on any character.** The admin no longer needs an officer rank to post events or to choose which ranks can (Settings > Org > Guild settings).
- **No org key? RUIN asks.** Shortly after login or a reload, players without an org key see "No Active Org Key" in chat and the Import org key window opens. Tick "Do not ask again" to stop the window; the chat line still shows.
- **Fixed: members cut off after a new data key.** When the org's data key changed (a member left), anyone offline at the time came back unable to read org chat, org warnings, Muster events and the rest until one of their guild's officers logged in. Now any guildmate passes on the updated key, a member alone from their guild asks the org channel, and members on older RUIN versions are brought up to date by any updated member online.

## 0.9.5

- **Tidier Options page.** "Say in chat what the mail paid me" no longer runs into Window style (the card fits its rows), and About RUIN moved to Settings > Feedback, where its lines have room.
- **Readable tour.** The tour's window is now a solid panel with larger text, and it sits over the bottom of the RUIN window so it never runs off screen.
- **Weekly recap.** Your first login of the week brings a short letter about the org's last week: levels gained and new level 60s, who joined, gold into the bank, the top Slayers and the Most Wanted, and the bosses RUIN brought down. `/ruin recap` shows the week so far; `/ruin recap off` turns the letter off.
- **Welcome for new members.** The first time you open the RUIN window, a short tour walks through its pages (`/ruin tour`, or Guild > Welcome, shows it again). Officers get each newcomer on a checklist in Guild > Welcome: RUIN installed, rank set, introduced; Introduced is shared between officers.
- **The Planner page in the RUIN style.** Ruinous Forever Planner's pages now sit on a card with section headings and the accent rule, labels like "Suggested:" leading their text, warnings on an amber strip and the gear candidate you're on marked; in the Blizzard style they take the game's look. Works with Ruinous Forever Planner 0.23.5.

## 0.9.3

- **Guild master's last-on is right.** The Census showed guild masters as seen thousands of days ago; it now reads how long since they were on.

## 0.9.2

- **Tidier tooltips.** Lines with coin icons or item links are measured by what you see, so a short line like "One craft: 36s 58c" no longer breaks after every coin, and a link is never split across lines.
- **The objective tracker keeps up.** After a kill, a loot or a finished objective, RUIN checks what your watched quests say against what it saw last and, when they moved on, asks the game to redraw its tracker (once per burst, in any look; never in combat, so right after it). A RUIN error while restyling the tracker can no longer interrupt the game's own update.
- **Lighter minimap pins and arrow.** Pins are redrawn only when they change, and the arrow's position maths reuses its working data instead of making new data every frame.
- **What the mail paid you.** Chat says how much gold, silver and copper your letters brought: once Open All has finished (the game's button or a mail addon's), or when you close the mailbox after taking letters one at a time. Postage and cash on delivery aren't counted. Turn it off in Settings > Options.
- **Hands off during loading screens.** From the moment a boat, zeppelin, portal or instance loading screen starts until a couple of seconds after you arrive, the suite leaves the minimap, the experience bar, the quest tracker and map pins alone and holds its messages; it catches up once you're there. The minimap is only rescaled when its size has actually changed, and timers that had nothing to do (the world map's with the map closed, the minimap's and the bars' in the game's own look) stop instead of ticking.
- **Chat channels stay put through loading screens.** RUIN no longer reorders or rejoins its chat channels while a boat, zeppelin or portal loading screen is up; it tidies them once you've arrived.
- **Nothing stays on hold after an odd loading screen.** If the game never says a loading screen has ended, RUIN stops holding its messages, minimap and reminders after two minutes instead of until the next loading screen.

## 0.9.1

- **Experience bar looks.** Settings > Customization > Game Frames has an Experience Bar row: the game's own look, or any of the suite's looks, with a bar in the look's color that deepens toward its start, on a panel rich in the look's color (RUIN's in blue), a mark every tenth, rested experience as a softer band ahead with its marker glowing in the look's color, and the reputation bar to match. All styles includes it.

## 0.9.0

- **Lighter while RUIN talks to the org.** Encrypted org messages no longer redo the same key checks for every message sent or received (these sometimes stalled a frame for a moment with the RUIN window open), and the send queue rests when there's nothing to send.
- **Distances say "here" when you're there.** Within 5 yards a distance reads "here" instead of "0 yd N" (Muster rally points and other places that show how far something is).
- **Settings > Customization.** The Customization tab moved here from Pathfinder, after Options: the looks for the minimap, the objective tracker, the world map and quest log (Style and Background for each, All styles at once, and where addons' minimap buttons sit), with Pathfinder's Tracker and Waypoint sections when Pathfinder is installed. The looks now come with Core, so they work without Pathfinder; your settings carry over, still per character.
- **No more "No player named ... is currently playing" spam.** When the org key changed, RUIN whispered the new key to every officer in your guild roster, online or not, and the game answered each part of that message for every offline officer. It now goes to online officers only (the others get it when they log in, as before). And if RUIN whispers someone who has just logged off, it hides the game's line about it, drops the rest of that message and holds further whispers to them until they're back.
- **Key offers you send always go out.** Sending the org key, handing over the admin, asking for a group invite or a version check now always reaches the player, even right after RUIN found them offline, and if they aren't online you see the game's "No player named ..." line once for each send (a quick retry too) instead of nothing.

- **Setup guide for guild leaders.** A guild leader with RUIN and no org key gets a short guide a moment after logging in (once): start a new org (name it, add each guild with its officer rank and tag, send the key to each guild's leader) or join one (ask the admin for the key, or type the key phrase). Each step says why if it can't be done. `/ruin setup` or Settings > *Setup guide* opens it any time; *Don't show again* hides it.

- **Chat scope line has room to read**: the line that says which chat you're seeing (e.g. *every RUIN guild*, *org chat*) now sits on its own row under the chat buttons, on the Guild > Chat page and in the pop-out, so it is no longer cut to "RUIN: ...".

## 0.8.10

- Version matched to the rest of the RUIN suite; no changes.

## 0.8.9

- **Promote, Demote and Remove work again.** The game now lets only its own UI call promoting, demoting and removing, so RUIN's buttons were blocked ("RUIN_Core has been blocked from an action..."). Secure buttons laid over them now run the game's own /gpromote, /gdemote and /gremove for the member you picked. Removing takes two clicks (a confirm window can't run the protected removal): the first turns the button to Confirm for five seconds, the second removes them, in Roster and in People's Inactive view.
- **Searches say how many they show.** Roster leads its count with how many characters your search, guild choice and Show offline leave ("312 shown · 267/989 online"); People says how many characters each view shows, and how many match your search ('14 characters match "mage"').
- **Map marks keep one size on OpenMap's map, for real.** Marks drawn on the map's canvas took on its zoom, and OpenMap rescales that canvas (and swaps the map under it) as you zoom, so a mark kept changing size, then vanished zoomed in. Marks now sit on the map's window above the canvas, at a fixed size on screen, placed at their spot on the canvas and moved with it; marks panned out of the window are hidden.
- **New data keys for leavers far less often.** When players leave an org guild, the admin's client changes the org's data key at most every six hours (it was every half hour, and a login or reload reset even that, so in practice it changed almost every session). Leavers in between are counted and covered by one new key, and the count and the time of the last change are kept across logouts. The weekly new key is unchanged.
- **Clear map marks easily.** Right-click one of RUIN's quest or waypoint marks (on the world map or the minimap) to clear it, or type `/ruin clearmap` to clear them all; the tooltip says so. Marks that show where org members are or where an event rallies aren't cleared.
- **The shadow under a mark stays its size.** It sat a fixed few units outside the mark, which on a map zoomed far in (OpenMap's) became a huge dark disc; it's a share of the mark's size now, as is the colored ring.
- **Map marks behave on OpenMap's map.** RUIN's marks (the org member counts on each zone, Mark on Map, waypoints) sit on the map's canvas, which zooming scales; they were only resized on the next redraw, so they grew with OpenMap's smooth zoom. They're redrawn as soon as the map's scale moves now, keeping their size on screen. On OpenMap's stitched map a zone's member count stays on its zone (the map under it turns into the zone as you zoom in, which used to send the count to the corner, under OpenMap's art); on Blizzard's own map it's in the corner of the zone's map as before.

## 0.8.6

- **Org chat stays on Org.** After `/org <message>`, the chat box keeps "Org:" on the next lines you type, as it does after /g, /p, /1, /2 or /raid, until you switch with another chat command.
- **Org chat shows full names**, as guild chat does ("Saint Timothy", not just "Saint"). A name a line carries must start with the sender's own character name, so nobody can show up as someone else.
- **Org chat is the [RUIN] tag's blue** by default. A color you picked in Settings > Options stays.

## 0.8.5

- **The pop-out guild chat window resizes, locks and fades.** Drag its bottom-right corner to resize it (420×220 up to 1200×900); the size is remembered along with where you put it. **Lock** pins it in place at its size (no moving or resizing) until you click **Unlock**. **Opacity** (100% down to 0%) fades the window's background and edges; the text, buttons and the line to type in stay fully readable.
- **Org chat.** `/org <message>` talks in the org's own channel, which only members of the org's guilds who run RUIN can see or talk in. `/org` on its own opens it in Guild > Chat, which has a new **Org chat** view beside All RUIN guilds and My guild, with its own line to type in. Lines show as `[Org·Tag] Name: text` in sky blue (well lighter than party chat); Settings > Options > Org chat color picks another (right-click for the default). Every line is the sender's own: one in someone else's name, or claiming another guild, is dropped. Block words, Watch mutes and line deletes apply as in guild chat.
- **Org announcements.** Officers and the org admin can send an org-wide raid warning with `/orgwarn <message>` (or `/ow`), or the Announce button in Org chat. It shows in the middle of every member's screen with the raid warning sound, and in chat. At most one every 10 seconds; an announcement from anyone RUIN can't vouch for as an officer shows as a plain org line. Settings > Options > "Org announcements on screen, with sound" turns the screen and sound off (they still show in chat).
- **Map pins show on the world map with OpenMap.** OpenMap's stitched world map drew its zone art over RUIN's pins (Mark on Map, waypoints), so only the minimap pin was visible. Pins are now placed by OpenMap's own coordinates, including zones next to the one you're viewing, sit above its art, and redraw when it pans or switches between its map and Blizzard's.

## 0.8.4

- **The RUIN window is larger.** It opens at 1.15 times its old size (what couch mode used to give), and couch mode now takes it to 1.35. Either way it's never bigger than fits your screen.

## 0.8.3

- **Tooltips read as even blocks.** Long tooltip text is broken onto the fewest lines it needs, each about as long as the others, never with one word left alone on the last line, and the tooltip is made just wide enough that the game doesn't break the lines again.
- **Pathfinder's looks for the game's frames are the same in either window style.** The Blizzard window style recolors the app, but no longer reaches the game frames: the RUIN look keeps RUIN's softer gold and navy (it turned the game's bright yellow), and every look keeps its own edges and panels.

## 0.8.2 — 2026-11-16

- **The Blizzard window is the default style.** Everyone starts there once with this update; Settings > Options > Window style switches back to RUIN's navy look, and that choice stays.
- **Fewer frame stutters**:
  - Long encrypted messages (a guild roster is 30 of them) are sealed one per tick as they go out, not all at once when they're queued.
  - Your guild's roster is only built and checked when it's actually time to share it again, not on every roster update.
  - The roster is read once per burst of updates (3 seconds), not after each one.
- **/ruin perf** lists the addons with the longest frames since login (the game's addon profiler), RUIN's in gold, to find what's stuttering.
- **The Blizzard window style is a native WoW window**, built from the game's own parts:
  - The window is the game's portrait window: its frame, title bar and close button. The open module's badge sits in the portrait, and its name is in the title.
  - The modules are large tiles across the top, like the Looking for Group window's Dungeons and Battlegrounds buttons: a dark bevelled box edged in bronze, the module's drawing glowing in its color on the right, and its icon and name in gold. The open one is edged in gold. The pages inside a module use the game's top tabs.
  - The connection state sits in the title bar.
  - The game's red panel buttons, gold check boxes, input boxes and scroll bars, and its inset panels for cards.
  - Dropdowns are the game's dark box with the gold arrow, and their lists are the game's menus, with a radio dot for the current choice and the gold highlight.
  - No module tint anywhere, and no page banner. Only RUIN's own icons keep each module's color.

## 0.8.1 — 2026-11-15

- Goes with RUIN Pathfinder 0.8.1 (quest details readable in every look).

## 0.8.0 — 2026-11-15

- Map pins on the minimap are back to round-only (Pathfinder no longer offers a square minimap).
- **The RUIN window can look like a Blizzard window** (Settings > Chat and display > Window style): WoW Forever's colors (warm near-black panels, bronze edges and the game's dialog border, the game's gold for headings), for every module's page, each keeping its own color for its accents (toned down to sit in a Blizzard window). A Reload now button beside it puts it on; it doesn't change Pathfinder's minimap, tracker or map styles.
- **Drop-down lists can open past the edge of the RUIN window** (and past a scrolling page), instead of being cut off.
- **Pins on the world map keep their size on screen** at any zoom (they could shrink to a few pixels on a zoomed-out map), so a quest Pathfinder marks shows on the big map as well as the minimap.
- **Tooltips are compact and sit beside what you point at**: long lines break onto several short ones, and the tooltip opens to the side of the button with more room. This goes for every tooltip in the suite.
- **Options comes first in Settings**: the sub-tabs are now Options, Org, Feedback.
- **/ruin errors** lists the suite's own recent Lua errors (with counts), even with Lua errors hidden in the game's options; `/ruin errors clear` empties it.
- **Lighter and safer in combat**: map pin positions and facing that Retail 12 hides (instances, combat) are skipped instead of used; minimap pins aren't drawn while the minimap is hidden; the message queue does nothing when there's nothing to send (it checked ten times a second).

## 0.7.4 — 2026-11-13

- **People: the search box searches what the view groups by.** By class finds classes ("paladin"), By zone finds zones ("stormwind"), By level takes a level ("60") or a range ("40-49"), By profession finds professions. The hint in the box says which, and changing the view clears it. (The Roster tab searches names.)

## 0.7.3 — 2026-11-13

- **New-version prompts.** When RUIN hears (from anyone's hello) that a newer version is out, it says so in chat and, once per version, in a window: update through CurseForge or GitHub.
- **Lock-out notices come from the app, not from players.** RUIN below the org's minimum version is told by RUIN itself (an addon message from its guild's roster sender, once a day), which shows the update window. No character whispers anyone any more. (RUIN before 0.7.3 can't hear it; it still gets no keys and sees newer versions in its own hellos.)

## 0.7.2 — 2026-11-13

- **Security review.** What changed, and why:
  - **Signed org keys.** The admin's account now holds a secret signing seed, and every org key carries the admin's public key and signature. Clients only take key changes the admin signed, whoever passes them on. Officers relay keys but can no longer alter them (before, a rogue officer could whisper other guilds a key with a changed Discord link, channels or guild list). Keys from before this version are signed the next time the admin logs in.
  - **The admin is no longer recognized by character name alone.** The admin's client signs, a week at a time, that each of its characters is the admin's. Before, someone who later took a deleted or renamed admin character's name would have been the admin to everyone. Disbanding needs the admin's signature too.
  - **Admin hand-over** names the new admin's public key, signed by the old admin, so every client can follow the chain.
  - **Recovery code** (Settings > Org > Recovery code, /ruin key recover): the signing seed in letters and digits. Losing your saved variables (new PC, reinstall) no longer loses you the org; keep the code private.
  - **Encrypted org traffic.** Everything on the org and officer channels and every RUIN whisper is sealed (ChaCha20 + HMAC-SHA256) with the org's **data key**. The data key never comes from the key phrase and never travels inside the org key: it goes only to members of the org's guilds, over their own guild chat (which the game delivers to that guild only), to officers with the key, and by whisper to members a guild roster vouches for. So a leaked key phrase lets someone onto the channel, but they read nothing and can't post. Messages are bound to who sent them (and, for whispers, to whom), so they can't be replayed as someone else's.
  - **Former members are locked out.** The data key changes weekly, when officers see members leave a guild (at most every half hour), when a guild is removed, with every new key, and with /ruin key datakey. Messages from players who are no longer on any org guild's roster are dropped.
  - **Org minimum version** (Settings > Org, admin; /ruin key minversion). It starts at 0.6.0, so nobody is locked out. Encryption starts once the admin raises it to 0.7.2. A RUIN below the minimum gets a window saying it can't connect until it updates (CurseForge or GitHub) and doesn't connect. Older RUINs that can't show that window get a whisper from their guild, are given no keys, and their messages are dropped. Everyone below the admin's version is told in chat that a newer version is available.
  - **Privacy: the Watch no longer sends a hash of your BattleTag.** It was a short hash that a list of likely BattleTags could undo, which would have tied your characters to your Battle.net account. Sanctions now follow a random token for your account (per org) and character names.
  - **Stronger random numbers** for channel passwords, keys and seeds: a SHA-256 pool stirred with the game's timers, instead of `math.random` alone.
- New file `Crypto.lua`: SHA-256, HMAC-SHA256, ChaCha20, signatures on the Ed25519 curve (with a SHA-256-based hash), all in Lua 5.1, checked against independent reference values. `OrgSecure.lua`: the data key, attestations, minimum version and recovery code.

## 0.7.1 — 2026-11-12

- Small windows (Pathfinder's tracker and alerts, the party strip and other HUD panels) match the new look: a deeper navy with a soft light along the top, and their band in the page's color. For module authors: `W.CloseButton(parent, onClick, size)` (the window's close x, red under the mouse) and `W.HudHeader(frame, title)` (a glyph, a title and a hairline at the top of a small window).
- Map pins on a square minimap (Pathfinder's new option, or another addon's) reach its corners and sit on its square edge when the spot is off the map, instead of stopping at a circle inside it.

## 0.7.0 — 2026-11-12

- The What's new letter scrolls when the notes are long, so they never run under its footer and the Got it button; 0.7.0's letter sums up everything since 0.6.0.
- **A redesign of the whole suite's interface**, for a cleaner, more modern and easier-to-read look. Layouts are where they were; what changed is how everything is drawn.
  - **Tabs.** The pages along the top are a flat row on a hairline, no boxes: each has its own icon in its page's color, and the open one is bright, underlined in that color and washed with it. The tabs inside a page (Overview, Census, Roster...) work the same way.
  - **Icons.** RUIN has its own icon set: a magnifying glass for Finder, a rally flag for Muster, a compass for Pathfinder, an open book for Codex, a merchant's scales for Exchange, a gear for Settings and a checklist for the Planner, with the RUIN emblem for Guild. Each also comes as a badge (the icon on a dark tile edged in the page's color) for page headers and the game's AddOns list.
  - **Page headers.** Each header is washed in its page's color and carries its badge and a line drawing of what the page is about (banners, a web of players, rally pennants, a route over contour lines, an arcane circle, a price chart, gears), with a little motion on it where it fits; Settings > Options > Animated page headers still turns the motion off.
  - **Each page in its own color.** Buttons are quiet navy with a steel edge until you use them: under the mouse they take the page's color, and a picked one fills with it. Check boxes fill with the color and show a check mark, the row under the mouse gets a bar of it, and focus rings and scroll bars use it too. Gold stays RUIN's own: the mark, section titles, and the accent in dialogs and menus. Guild is gold, Settings teal.
  - **Scroll bars** are slim, with no arrow buttons, and the thumb's length shows how much there is to scroll.
  - **Menus** (dropdown lists, right-click menus) are plain rows that light up under the mouse, with a bar beside the current choice; dropdowns have a proper chevron.
  - **Window.** The connection state sits in a small pill, the close button turns red under the mouse, dialogs have a gold line along the top, and the palette is a little deeper with quieter edges, so text and controls stand out more.
- For module authors: `W.MenuRow`, `W.StyleScrollBar(scrollFrame)`, `W.Themed(frame, "Module")` (a module's own window in its colors) and `W.Sheen`; themes take `glyph` (a white icon, tinted), `art` (the header drawing) and `tabIcon`. A module that brings its own theme with a game icon still gets a header from it. The art is drawn by `tools/art/make_art.py`.
- Community links are read however you write them: `Discord = url`, `Discord: url`, `Discord - url`, or just the address (the name then comes from the site). Before, only `Name = url` counted, so other lines were dropped and the links were cleared; now nothing changes when no line has an address, RUIN says how many links it saved and which lines it skipped, and the card redraws at once.
- Guild Overview: the "RUIN unites us" text is gone; the links card takes the room down to the Overlord card, which lines up with the bottom of the online list.
- **Security: officer channel.** A new officer channel is never sent over the old one any more (anyone still listening there, like a demoted officer or a removed guild, used to hear the new password): the old channel gets the key without it, and the new one goes by whisper to the officers RUIN can vouch for, who pass it to their guild's officers. **Lock out officer** (Settings > Org, or /ruin key lockout <name>): a new officer channel without the characters you name. When an officer is demoted or leaves the guild, their guild's officers' RUIN notices it and the admin is asked to lock them out.
- **Security:** only the admin's key offer carries the officer channel and key phrase; an officer offering the key sends the member key.
- **Privacy: What RUIN shares about you** (Settings > Display): switch off your zone in the online list, your recipes, the prices you see, your dungeon loot and kills, your quest log, or your quest places. Each addon checks before it sends.
- Org key edits (community links, guilds, block words, admin hand-over) reach every member online at once: the admin also sends the member copy on the org channel. Before, members waited for an officer of their own guild to pass the change on, which took up to half a minute, or never happened with no such officer online, so the Guild page's community links card didn't change.
- **Leave org** (Settings > Org, or /ruin leave): anyone but the admin can leave. RUIN drops the org key on the account and leaves the org's channels, and your guild's officers no longer hand it back on their own; importing the key or phrase again (or accepting an offered key) brings you back.
- **Disband org** (Settings > Org, or /ruin disband; the admin only, typing the org's name to confirm): every member's RUIN drops the key. Members online get it at once on the org and officer channels; anyone offline hears it from the first guildmate who did, and officers stop sharing that key.
- The org admin can hand the admin over: Settings > Org > Transfer admin (or /ruin key transfer <name>). The other player must be online, with RUIN, in one of the org's guilds, and accept. Then their character is the admin, the old admin's characters no longer are, and the new key reaches officers at once and members through them. A key from anyone else naming a new admin is still ignored, and the admin's own account never loses the admin to a key from outside.
- RUIN no longer watches the game's quest data requests for its "too fast" report: the objective tracker makes them constantly, and the hook ran on every one, in combat too.
- With Ruinous Forever Planner: its stat estimate shows once on an item tooltip. It could be added a second time below RUIN Exchange's and Codex's lines.
- RUIN no longer names any other quest addon: the Quests page and the What's new notes talk about the quest database, and the toc no longer lists one as an optional dependency.

## 0.6.0 — 2026-11-11

- Map and minimap pins are properly round (the colored ring could show as a square) and sit on a soft shadow.
- Money is shown with the game's gold, silver and copper coin icons instead of the letters g, s and c, everywhere RUIN shows an amount.
- Looking up a zone by name no longer gives up for the session when it's first asked before the game's map data is ready.
- Distances and directions to map points use the game's world positions, so they work on WoW Forever's client (they came out blank before) and between neighbouring zones on the same continent. Pathfinder's arrow and distance, and Muster's rally distances, use them.

## 0.5.4 — 2026-11-08

- Item names and details come from C_Item when the old global item functions aren't there (the Retail 12 client WoW Forever runs on), so items stop showing as "Loading item...".
- The party dungeon strip hides while you're inside a dungeon or raid and comes back when you leave.
- A list tooltip that shows "Loading item..." fills in the name as soon as the game sends it.
- Item lookups go to the server 4 a second instead of all at once, and 1 a second for a minute and a half after "too fast" (Forever answers "too fast" at about a dozen a second). An item RUIN already knows the name of isn't looked up again. A dungeon's loot list or a full price list used to ask for hundreds of items in one go. Codex and Exchange use the same queue.
- RUIN's messages leave more room for other addons. The server's limit on addon messages is shared by every addon on the character, and the "too fast" messages came when RUIN and another addon sent at the same moment. RUIN now sends at most 6 at once (was 10), waits while other addons have sent 4 or more in the last 3 seconds, and when the server says "too fast" goes quiet for 6 seconds and then sends at half speed for 90.
- An officer who joins the guild gets the officer part of the key even if your roster hadn't caught up with them yet (RUIN refreshes the roster and looks again), and a guildmate asking for the key just after a share gets it once the 30-second gap is over instead of waiting for their next hello.
- When the server says "You're doing that too fast", RUIN prints which requests were made in the 4 seconds before and which addon made them (RUIN's or any other), so the cause can be found. `/ruin toofast` lists the last ten.

## 0.5.3 — 2026-11-06

- No more "blocked from an action" (Disable / Ignore) popup for RUIN Core on every reload in WoW Forever. Forever runs on the Retail engine and keeps the combat log for Blizzard's UI, so Core now skips those events there too (Codex and Muster asked for them).
- Fixed "You're doing that too fast" when hovering players. The game looks up the guild of every player you hover, and Core asked the server for the whole guild roster each time. It now asks only when your own guild changes, and never more than once every 15 seconds. Joining RUIN's channels is spaced 4 seconds apart as well.
- A dropdown's hint tooltip opens to the left of the button, beside its list instead of over it.
- Every button with the down arrow is a real dropdown: clicking it opens the list of choices under it (the current one highlighted) instead of stepping to the next choice. `W.Cycle` now opens the same list as `W.Dropdown` (Finder's listing, activity, filter and level pickers, Muster's type and size, Codex's weights, raid size, class and tag, Exchange's mode, Pathfinder's note type). Long lists show 14 at a time and scroll with the mouse wheel, starting with the current choice in view. `W.AttachMenu(button, spec)` gives any button the list.
- Party dungeon strip: about a third narrower (it was sized for a button that rarely shows). *Run it?* / *Let's go* now sits in a short bar under each dungeon worth running, as wide as its name, dots and count; rows without it stay compact.
- Floating windows (the party dungeon strip, guild chat, Finder's badge, Pathfinder's tracker) move the moment you press the left button, with no drag threshold to wait out, and the party strip moves from anywhere on it, its dungeon rows included (their tooltips still show). `hud:DragBy(child)` lets a child pass the press on; `hud.justMoved` tells a drag from a click.
- Gold accents across every RUIN page, so controls stand out from the navy: buttons and dropdowns wear a gold edge (bright gold on hover, a gold fill when picked, like the selected dungeon), check boxes have a gold edge and a gold check, the open sub-tab is gold with a gold underline, and section titles (`W.Header`) are gold. Each page keeps its addon's color for its banner, cards and section rules, and buttons into another addon keep that addon's color.
- Map: a zone mark (`corner` pin) seen on a continent or world map is drawn smaller and clicks through into its zone's map (its tooltip says so); right-click zooms out as anywhere on the map.
- `W.SmoothScroll(scrollFrame, step)`: the mouse wheel glides instead of jumping. `W.ScrollDressing(scrollFrame, child)`: a faint weave on the content that moves as you scroll (Media/Weave.tga) and soft fades at the top and bottom edges while there's more to see (Media/Fade.tga).
- `W.LinkTo(button, addon)`: a button that opens another addon wears that addon's color (Codex's *Post in Muster* in Muster orange, *Quest route* in Pathfinder green); `W.AddonHex(addon)` gives text the same color.
- Settings > Org hides the key phrase (it lets anyone join, and Settings may be on a stream). *Show key phrase* shows it; it hides again after 20 seconds, with *Hide key phrase*, or when you leave the page.
- Setting a new key phrase no longer prints it in chat.
- Map pins: `plain` pins draw their art alone (no ring or round mask) at its own aspect, and `corner` pins sit in the bottom-right corner of their own zone's map with a `label` to their left, while continent maps still place them on the zone. New `Brand.MARK` (Media/EmblemMark.tga): the winged R with no disc or ring, for map marks.

## 0.5.2 — 2026-11-05

- Party dungeon strip: only the top dungeon shows; a button under it ("3 more dungeons") opens the rest, up to six, and *Show less* closes them. Open or closed is remembered (settings.partyStripOpen).
- Party dungeon signal: with RUIN Codex installed, Codex decides whether a planner drop is an upgrade for your spec (`Codex:IsUpgrade`), counting the "Equip:" spell damage and healing lines the item API, and so the planner's own estimate, can miss. Without Codex, or while Codex can't read an item yet, the planner's estimate decides as before.

## 0.5.1 — 2026-11-04

Party dungeon signal (new, PartyPlan.lua). With Ruinous Forever Planner installed, Core tells the people you are grouped with which dungeons your planner wants, and how much.
- Scoring per player and dungeon, gear first: a current-level group target from the planner (priority 35 or better) is a Need; a later drop (future level, a quest step first, near the end of a level window) is a Could use; a drop the planner measured as no better than what you wear doesn't count. Open quests in your quest log there are a Could use; open quests plus a gear drop are a Need. Heat = 2 x Need + 1 x Could use over the party; open quests break ties at 0.5 each and never change the tier. A solo profile in a party is judged as a group.
- Plan steps are matched to the planner's own dungeon list ("Cookie, The Deadmines" is the Deadmines; the longest name wins, so Scarlet Monastery wings stay apart). Quests are counted with the planner's own quest rules (faction, class and race, completed, exclusive and blocked quests, level).
- Every dungeon has one fixed key on the wire (DM, SMGY, HT ...), the same for everyone whatever addons they have; what you see is RUIN Codex's own short name when Codex knows it.
- Tiers: Quiet 1-2, Noticed 3-4, Loud 5-7 (pulses, sound, Run it?), Full party 8+ (gold, Let's go). Toasts and the party chat post wait until the tally settles, and one player (the first name among those who allow it) posts once per dungeon per 5 minutes; a post someone already made is heard and not repeated.
- The strip: up to two dungeons, a dot per party member (filled gold needs it, gold ring could use it, grey ring nothing there, faint ring no RUIN report), movable, fades in combat. Its tooltip names everyone with up to three items as links, their open quests and the entrance (Codex).
- Planner page, Org tab: two new switches, both on: *Show my party which dungeons I need* and *Say it in party chat when most of us need it*. Also `/ruin party`, `/ruin party on|off`, `/ruin party post on|off`.
- Comms: a PARTY scope (party chat, or instance chat in a dungeon finder group). Party messages count only from members of your current group, only the party signal's own message kinds are accepted over it (pick-up group members can be strangers), at most four reports per player every 20 seconds, one entry per dungeon, strict parsing. A report is about 60-120 bytes, one addon message.
- Retail 12.x: nothing is said or sent while the game has chat locked (encounters, Mythic+ keys, PvP matches: C_ChatInfo.InChatMessagingLockdown and C_RestrictedActions). Party messages queued during a lockdown are dropped, others wait; a send refused with AddOnMessageLockdown is retried. Messages carrying secret values are ignored. Inside an instance there are no toasts or automatic posts. No restricted event is registered.
- A player without the planner only listens: they see the strip and count as "no report".

## 0.5.0 — 2026-11-02

RUIN 0.5.0: every addon in the suite moves to 0.5.0 together. Since 0.4.6 (the last release on the site): no chat channel reordering on Retail (0.4.7), no "blocked from an action" popup on Retail because RUIN never asks for the combat log there (0.4.8), and the official RUIN emblem across the app (0.4.9).

## 0.4.9 — 2026-11-02

1 change since 0.4.8:

1. **The official RUIN emblem.** The winged "R" medallion now marks RUIN everywhere in the app, replacing the ring-and-sword mark and the banner icon:
   - the window's title bar, next to the RUIN wordmark;
   - the Guild page header and its tab;
   - the center banner of the Guild header's banner scene;
   - the What's new window;
   - the AddOns list and the addon compartment (Retail).
   - Three textures ship in `Media/` (wide, tall and a round icon), and modules can use them through `RUIN_API.Brand` (API level 13): `Brand.Draw(parent, height, "wide" or "tall")`, or `Brand.ICON` for an icon.

## 0.4.8 — 2026-11-01

1 change since 0.4.7:

1. **The real cause of the Retail "blocked from an action" popup.** The game's taint log showed it: RUIN Muster registered the combat log event, which Retail (12.0+) keeps for Blizzard's own UI. Core now refuses to register any event Retail reserves (the combat log events and the ping events) for RUIN or any module, so no module can raise that popup this way. 0.4.7's channel change wasn't the cause, but it stays: it's harmless and keeps RUIN off that function on Retail.

## 0.4.7 — 2026-11-01

1 change since 0.4.6:

1. **No more "blocked from an action" popup on Retail.** Right after joining its hidden channels, RUIN moved them behind General and Trade with `C_ChatInfo.SwapChatChannelsByChannelIndex`, which Retail now lets only Blizzard's own UI call. RUIN now sorts channels only on WoW Forever, and if the game ever blocks a channel swap it stops trying for the rest of the session. On Retail RUIN still waits for General and Trade before joining, so its channels normally come after them anyway.

## 0.4.6 — 2026-11-01

1 change since 0.4.5:

1. **Planner page for Ruinous Forever Planner.** When the planner addon is installed, the RUIN window gets a Planner page that shows and drives it: *Now*, *Gear*, *Quests*, *Guide*, *Rating*, *More* (class quests, professions, sell advisor, group objectives, inventory, preparation, priorities, help) and *Org*. The class, spec, PvE/PvP and solo/group it plans for, Scan gear, pinning the top action or upgrade, task checkboxes, and the planner's own windows (targets, quest catalogue, settings, sell estimates, dungeon/XP, route import, map waypoint) are all on the page. Everything comes from the planner itself; its own /rfp window keeps working. Settings → Options can hide the page.
   - **Org:** your planner's group goals (the dungeon drops you still need) are shared with the org, and the Org tab lists who needs what from which dungeon, with *Find group* (RUIN Finder) and *Whisper*. Untick *Share my group goals* to keep yours to yourself.
   - **Gear and Rating** show who in RUIN can craft a target item (RUIN Exchange).
   - **Sell:** *Use RUIN price* takes the auction price RUIN Exchange knows as the planner's estimate.

## 0.4.5 — 2026-10-28

Security update. For every addon message the game vouches for one thing only, the name of whoever sent it, so RUIN now decides what to accept from that name and never from a name, GUID, officer flag or time written inside the message. 7 changes since 0.4.4:

1. **Only the org admin changes the org key.** The key lists the admin's characters by name. A changed key is taken only from one of them, or passed on by an officer to someone who was offline, and nobody passing it on can make someone else the admin. A key that jumps more than 1,000 revisions ahead, or carries an absurd revision, is refused. Keys made before this version add the admin's name the first time the admin logs in.
2. **The Watch only obeys moderators.** Sanctions, deleted chat lines and cases count only from the org admin and verified officers. Only the admin can sanction an officer (checked by every client, not only the sender's), nobody can hide or mute the admin, a lift always wins over any copy, a lifted sanction stays lifted, and only moderators pass sanctions on to people who log in.
3. **Verified officers.** An officer of another guild counts as one when they've talked on the officer channel (only officers hold its password) or when an officer of your own guild vouches for them, never because their own RUIN says so. Officers say hello on the officer channel and pass the list on to their guild.
4. **Chat shows who really sent each line.** A line counts as its author's only when the author sent it; a line relayed for someone else always reads `Name (via Bridge)`, and a line can't wear another guild's tag. The old "(unverified)" mark, which could be faked, is gone.
5. **Text from other players is cleaned where it arrives.** Item, spell and quest links stay clickable; colors, textures, fake links and line breaks become plain characters, so nobody can dress text up as a system message. Pasted keys and export strings are cleaned the same way.
6. **No more faked identities or far-future times.** Hellos can't borrow another member's GUID, guild settings and offices are taken only from that guild's officers (by sender), a forged roster can't crown a new guild master, and a time more than five minutes in the future, infinity or NaN is refused, so nobody can freeze a setting by dating it far ahead. Org key offers to someone who already has a key come only from the admin or an officer.
7. **Modules only hear members.** A whisper from a player RUIN doesn't know as a member (guild roster, or seen on the org channel) never reaches a module. API level 12 gives modules sender checks (`IsAdminName`, `IsModeratorName`, `GUIDOf`, `SaneTime`...). Half-sent long messages are capped per player, and stored join requests at 50.

## 0.4.4 — 2026-10-27

2 changes since 0.4.3:

1. Guild → Roster: the *My note* button under a selected member (yourself) is wide enough for its name.
2. Guild → Watch shows only for officers and the org admin. Members report a player by right-clicking them, from Guild → People or a chat line, or with `/ruin report <name>`: a small box asks what happened (start with a reason like *spam* to pick it) and the report goes to an officer as before.

## 0.4.3 — 2026-10-27

The Guild page grows from three sub-tabs to seven: Overview, Census, Roster, People, Chat, Watch and Bank.

1. **Census.** Every guild of the org on one page: members, online, average level, guild master (online or last seen), RUIN users and free slots, sortable, with the org's totals, today's peak, a 30-day graph of characters and a 24-hour graph of who's online (kept on your computer), and where members are by continent and zone.
2. **Census search.** One box finds a guild or its tag, a guild master, a player or a zone; look-alike letters match (l, I, 1 and 0, O). `recruiting` or `free 50` lists guilds with room.
3. **People.** The hierarchy (guild masters, officers and office holders of every guild), inactive members (7, 14 or 30 days and more), and members by class, zone, level or profession (professions from RUIN Exchange). Officers are told once when their guild master has been away 3 days or more.
4. **Appointed offices.** Guild masters (and the org admin) appoint Treasurer, Recruiter, Raid leader, Quartermaster and other offices; every RUIN member sees them, and modules can ask who holds one.
5. **The Watch.** Report a player to the officers (Guild > Watch, `/ruin report`, or right-click a player); the report goes to an officer online, or waits until one is, and becomes a case every officer of the org sees. Officers note, warn (a mute that climbs 5 minutes, 30 minutes, 24 hours within a day), mute, hide from the RUIN network, resolve or dismiss, and delete chat lines for everyone, under a cover name if they like. Every client keeps a log of what it saw done.
6. **Sanctions follow the BattleTag.** Each RUIN shares a salted hash of its BattleTag (it can't be read back or matched across orgs), so a mute or hide covers every character of that player. Only the org admin can sanction an officer.
7. **Chat tools.** Search the chat, pin lines (Pins), click a line to pin, whisper, report, copy, or (officers) delete it for everyone or mute its author. Block words hide lines with words you choose; the org admin can set block words for the whole org (Settings → Org).
8. **Join screen.** Players who aren't in an org guild get a Join card on the Overview: type the key phrase to see the guilds, find a guild's members online with /who, and ask one of them to join. The request reaches that guild's members who can invite: on their Overview, with Invite and Decline.
9. **Update tools.** A *What's new* letter once after each update (Settings → Options → What's new, `/ruin news`). Right-clicking a player adds a RUIN part to the game's menu: their RUIN version (or Check RUIN version), Ask to update (officers, when they're behind) and Report to the RUIN Watch.
10. **Guild bank snapshots.** When a guildmate with RUIN opens the guild bank, RUIN shares what its tabs hold (the tabs their rank can see) and its gold; Guild > Bank shows it with search, per tab, and how old it is.
11. Settings → Options → *Count my characters as one player*: the census counts your characters once (RUIN shares a random token only your characters send). Off by default.
12. API level 11 for modules: `GetOrgMembers`, `GetCensus`, `GetWhere`, `GetOffices`, `HasOffice`, `IsSanctioned`, `AddProfessionSource`, `OpenGuildTab`, `PromptReport`, `GetVersionOf`, `GetGuildBank`, `Module:SendRaw`, and the events `CENSUS_SAMPLED`, `OFFICES_CHANGED`, `WATCH_CHANGED` and `BANK_CHANGED`. Buttons take a `tip`; `Widgets.ContextMenu` opens a small menu at the cursor.
13. New commands: `/ruin census | people | watch | bank`, `/ruin report [name]`, `/ruin news`.

## 0.4.2 — 2026-10-26

1 change since 0.4.1:

1. Settings → Feedback says feedback goes to the Companion App's GitHub.

## 0.4.1 — 2026-10-25

1 change since 0.4.0:

1. RUIN's text boxes (Choose new key, Import key, Export key and the others) grow to fit their explanation, so the text box always sits below it instead of covering it.

## 0.4.0 — 2026-10-23 · Beta 1

The RUIN Gaming Companion App enters beta: every addon is now 0.4.0. Nothing changed since 0.3.19 apart from the version number. Report what you find under Settings → Feedback.

## 0.3.19 — 2026-10-23

1 change since 0.3.18:

1. **Feedback goes through GitHub only.** Settings → Feedback no longer sends feedback to the org admin inside the game (the admin's inbox is gone): *Copy GitHub link* gives a link that opens a new GitHub issue with the text, its type and the RUIN version filled in.

## 0.3.18 — 2026-10-23

3 changes since 0.3.17:

1. **Options is now Settings**, with sub-tabs *Org*, *Options* (chat and display options and the tab order, with *About RUIN* at the bottom) and *Feedback*. `/ruin options` and modules opening "Options" still work.
2. **Feedback.** Settings → Feedback has a box to write a bug, idea or question. *Send to RUIN* sends it inside the game to the org admin (any of the admin's characters), and RUIN keeps it and tries again until the admin's RUIN confirms it; *Copy GitHub link* opens a new GitHub issue with the text filled in. The org admin gets a *Feedback inbox* (copy new feedback as Markdown, mark it posted, clear it); `tools/feedback_to_github.py` in the suite repo posts it as GitHub issues.
3. Lists show their scroll bar only when there is something to scroll (`Widgets.FitScrollBar` for modules).

## 0.3.17 — 2026-10-23

5 changes since 0.3.16:

1. **Roster shows every guild in the org.** One RUIN member online in each guild shares its roster (name, level, class, zone, rank and rank name, public note, online state, last online; never officer notes) on the org channel when it changes, at most every five minutes, and on request. Everyone keeps the last copy, so other guilds show even when nobody from them is online. New *Guild* column and guild filter; moderation stays for your own guild. RUIN turns on the game's "show offline members" so offline guildmates are listed.
2. **Overview lists only players connected through RUIN**, across every guild, with level, zone and guild tag.
3. **Edit your own note.** *My note* on the Roster (and *My note* when you pick yourself) edits your note in the guild roster for every rank; the game still decides, and RUIN says so if your rank can't.
4. **Key phrases.** The org can have a key phrase members type under Import key (or `/ruin key join <phrase>`) instead of pasting the long key: the phrase leads to the org channel, and a member online there hands over the member key. *Rotate key* is now *Choose new key*: a new phrase, or a new random key. Create org key asks for an optional phrase. Officers and the admin see the phrase under Options; members' keys don't carry it.
5. **Guild settings: who can create events.** Under Options → Org, officers and up choose the lowest rank of their guild that can create RUIN Muster events; the setting reaches the whole guild (and guildmates who log in later). For modules, API level 10: `RUIN_API:CanCreateEvents()`, `GetEventRank()`.

## 0.3.16 — 2026-10-22

4 changes since 0.3.15:

1. **The Guild page has the game's guild window.** New sub-tabs: *Overview* (as before, plus *Edit* for the message of the day), *Roster* (name, level, zone, rank, public note, officer note and last online as the game shows them, with search, *Show offline* and column sorting; pick a member to whisper or group-invite them and, as your guild rank allows, promote, demote, remove (asks first), edit notes, or *Invite to guild*), and *Chat* (your guild's chat or every RUIN guild's, a line to type to your guild, and *Pop out* into a movable window). `/ruin roster` and `/ruin chat`.
2. **Options for the org admin.** Options now has *Org*, *Display* and *About* sub-tabs. *Org* lists the org's guilds for the admin: rename a guild, change its tag and which ranks count as officers (with your guild's rank names), or remove it. `/ruin key editguild` does the same from chat. The admin is now every character on the admin's WoW account (noted in the account-wide RUIN_DB), so the org can be run from an alt; the admin stays connected to the org channels on every character. *Export key* is for the org admin only.
3. **RUIN's channels are always the last channel numbers, never /1.** RUIN joins after the game's channels and then moves its two channels behind the others, keeping your other channels' order (not in combat).
4. For modules (API level 9): `RUIN_API.Items` shows items by name, never as a bare ID: it asks the game for missing items, remembers names and qualities it has seen, and fires `ITEMS_LOADED` when names arrive.

## 0.3.15 — 2026-10-21

1 change since 0.3.14:

1. For modules (API level 8): `Widgets.Dropdown` (a button that opens a list of choices underneath), `Widgets.WhenPicker` (a day list showing the weekday and a short date such as *Wed 10/21*, with separate hour and minute boxes and AM / PM) and `Widgets.WhenText` (writes a time as *Wed 10/21 8:00 PM*). RUIN Muster's New event form and the Codex Journal's run planning use them. The Codex and Pathfinder page lines now describe what those pages do.

## 0.3.14 — 2026-10-21

1 change since 0.3.13:

1. For modules: `RUIN_API:IsOfficerName(name)` (API level 7) tells whether another player is an officer: guildmates are checked against your guild roster, members of other RUIN guilds by what their RUIN reports. Long messages (such as shared routes) now have 90 seconds to arrive in full instead of 30. RUIN Pathfinder uses both for officer routes.

## 0.3.13 — 2026-10-19

2 changes since 0.3.12:

1. **Arrange the tabs your way.** Options has a new *Tab order* card: pick a tab, then *Move left* or *Move right*. Guild and every module can go anywhere; Options always stays last so you can find it. Your order is saved in RUIN Core (RUIN_DB). *Reset*, or `/ruin tabs reset`, puts them back, and a newly installed module joins at the end until you place it.
2. **Fixed: the Overlord Forever card on the Guild page.** Its text ran out of the card and the button read "Open /ov s...". The button is now *Open Overlord* on the card's title line, the text is shorter and has the full width, and the card is a little taller.

## 0.3.12 — 2026-10-19

3 changes since 0.3.11:

1. **Each page in its addon's color.** Guild and Options keep RUIN's navy, teal and gold. A module's page (and its tab) now takes that addon's color throughout: the selected tab, sub-tabs, edges, button and row highlights, section rules, check marks and a faint tint in the panels. Each tab along the top also shows a thin line in its addon's color.
2. **Tidier controls that match the RUIN look.** Check boxes and text boxes are drawn in RUIN's style instead of Blizzard's (you can click a check box's label too). Text boxes show a grey hint of what goes in them while empty. Buttons that step through choices have a small arrow and say on hover how they work.
3. **Options is simpler.** Members see only the org-key buttons they can use (Import, Export); the org admin's tools sit on their own row, shown only to the admin. Officer chat appears only for officers, every option explains itself on hover, and the guild relay option now says what it does ("Share chat from guildmates without RUIN"). Page subtitles say plainly what each page is for. API level 6.

## 0.3.11 — 2026-10-19

1 change since 0.3.10:

1. **Original module names kept.** The tab order stays Guild, Finder, Muster, Pathfinder, Codex, Exchange, Options (Settings is now called Options; `/ruin options` and `/ruin settings` both work). Tabs, page headers, chat lines and the addon list use the original names again.

## 0.3.10 — 2026-10-19

1 change since 0.3.9:

1. **Tabs reordered and renamed.** Guild, Groups, Events, Leveling, Gear, Market, Options (was Settings; `/ruin options` works as well as `/ruin settings`). Page headers read Group Finder, Events & Rallies, Leveling & Quest Guide, Gear & Dungeons, Market and Options, and RUIN's chat lines use the same names. The tabs now read in the brief's plain language. Only what players see changed: the addon folder, repository, command and saved-data names stay the same, so nothing needs reinstalling or re-setting.

## 0.3.9 — 2026-10-19

2 changes since 0.3.8:

1. New `Module:ListenRaw(fullKind, handler)` and API level 5, so a module can keep understanding messages sent under a retired addon's name. RUIN Muster uses it for old RUIN Intel versions still in the org.
2. RUIN Intel is retired (its sightings and timers moved to RUIN Muster), so it no longer has its own tab. The theme entry stays, labelled retired, for chat lines.

## 0.3.8 — 2026-10-19

1. **Fixed: Overlord Forever showing as "not installed" when it is.** RUIN only looked for Overlord's /ov chat command, and a miss was remembered for 30 seconds. It now finds Overlord in the game's AddOns list (any addon with "Overlord" in its folder name or title) and checks whether it is loaded, so it no longer depends on when or how Overlord registers /ov. The Guild page and Muster now tell "installed but switched off" apart from "not installed". Open uses Overlord's /ov handler when it can find it, and otherwise sends "/ov show" like a typed command. New `/ruin overlord` prints what RUIN can see (AddOns list entry, loaded or not, /ov found or not).

## 0.3.7 — 2026-10-18

7 changes since 0.3.0, bringing the suite in line with the RUIN Companion brief from the head of RUIN:

1. The RUIN look: a new RUIN window in dark navy with steel-blue edges, the gold RUIN mark and "Guide · Gear · Quests · Guild" in the title bar, connection state, and page tabs across the top named after each module: Codex, Pathfinder, Guild, Finder, Muster, Intel, Exchange, Settings. Buttons, sub-tabs, lists, cards, dialogs, on-screen frames and page headers all use it, so every module changes with it. Chat lines start with a teal [RUIN].
2. Guild page (replaces the Org page): who's online in your guild with level, class and status, RUIN members of the other guilds with their tag, the guild message of the day, and RUIN's community links with Copy buttons. RUIN's world PvP now runs on Overlord Forever: the page says whether it is installed and opens it (/ov show).
3. Community links travel inside the org key: the org admin sets Discord, website, Twitch and the like (Settings → Community links, or /ruin key links) and every member gets them. Older RUIN versions carry the field along untouched.
4. Settings page: the org key tools, chat and display options (couch mode included) and an About box that says what RUIN shares (only with RUIN, never outside the game).
5. Retail and WoW Forever from one codebase: the TOC lists both interface numbers (16001 and 120105), and Core reports which game it runs in so data written for one game can stay out of the other. Each game keeps its own saved settings.
6. Module API level 4: pills (Quick / Medium / Long and evidence tags), progress bars, the RUIN palette and one set of map-marker colors for the suite, tab label and order options, RUIN_API:GetClient(), RUIN_API:GetLinks(), and RUIN_API:HasOverlord() / OpenOverlord().
7. The suite is now the **RUIN Gaming Companion App**: RUIN Core shows that name in the AddOns list and the window's title bar, every RUIN addon sits in one "RUIN Gaming Companion App" category on clients that group addons, and pages carry the app name above their title. RUIN Warfront is retired (see Muster 0.3.3).

## 0.3.0 — 2026-10-18

- Suite release: every RUIN addon moves to 0.3.0 together, bringing everything from the 0.2.x entries below. No further code changes.
- From now on a RUIN addon's 0.3.x number counts its own changes since this release.

## 0.2.6 — 2026-10-18

5 changes since 0.2.1 (0.2.1 fixed the window title on the Org page; this release counts from there.):

1. Map pins: modules can put markers on the world map and minimap (RUIN_API.Map), shown on a zone and the continent around it, with distance and direction on hover.
2. Module API level 3: modules react to each other locally (Publish / Subscribe), share copy-paste strings (RUIN_API.Util.Encode / Decode), and use RUIN's text and confirm dialogs.
3. Widget kit: themed sub-tabs for module pages, tinted cards for grouping controls, on-screen frames in each module's colours that follow couch mode, role and class icons, and countdown text.
4. Lists show an item's tooltip when you hover a row, extra row tooltips, and a line of help when a list is empty.
5. Alerts and chat lines show the module's name in that module's colour.

## 0.2.1 — 2026-10-18

- Fixed: the window title read "RUIN - RUIN Core" on the Org page. It now reads "RUIN Core"; module pages still read "RUIN - Finder" and so on.

## 0.2.0 — 2026-10-18

- Suite milestone: every RUIN addon moves to 0.2.0 together. This release is the new Blizzard-style RUIN window from 0.1.3; no further code changes.
- From now on a RUIN addon's 0.2.x number counts its own changes since this release.

## 0.1.3 — 2026-10-18

- New RUIN window built on Blizzard's own portrait window, the same frame the Character and Collections windows use: stone border, portrait in the corner, close button, and tabs along the bottom edge. It falls back to the old plain frame if a client lacks the template.
- Window title and portrait follow the open page (for example "RUIN  -  Warfront" with the PvP banner).
- Blizzard's open, close and tab-switch sounds.
- Each page gets a themed header in its own colour, with title, tagline, gold rule and a small animated scene:
  - Org: hanging Alliance banners.
  - Finder: notes pinned to a board.
  - Warfront: crossed swords over drifting embers.
  - Pathfinder: a walker on a dotted trail.
  - Codex: a tome with pulsing runes.
  - Exchange: ledger lines and coins.
  - Muster: flickering torches and pennants.
  - Intel: a sweeping radar.
- Section headings and list rows in every module pick up that page's colour (underlined headings, tinted zebra rows and hover).
- New setting "Animated page headers" on the Org page (on by default). Turn it off for a still header.
- Window is 724 px wide so all eight pages' tabs fit in one row; extra tabs wrap onto a second row.
- Couch mode scale raised to 1.15.
- Modules can pass their own `theme` in `RegisterModule`'s info table.

## 0.1.2 — 2026-10-18

- RUIN window now lists pages down a sidebar, so any number of modules fit and the list is easy to step through with a controller. Window is wider (724 px).
- New shared widget kit for modules (`RUIN_API.Widgets`: Button, Check, EditBox, Cycle, List, Label, Money, Ago, ClassName) and toast alerts (`RUIN_API:Toast`, `Module:Toast`).
- Module API level 2: `RUIN_API.apiLevel`, `RUIN_API:OpenTab`, `RUIN_API:GetModule`, `RUIN_API:GetPlayer`, `Module:OpenTab`, `Module:RegisterEvent`.
- Org page lists installed modules and their versions.
- Fixed: a key offer, or an officer-attestation reply, could be ignored during the first 30 seconds after the game started.
- Fixed: a Lua error on login ("Attempt to register unknown event AUCTION_ITEM_LIST_UPDATE") that also stopped RUIN Exchange from finishing its setup. Events the client doesn't have are now skipped quietly.

## 0.1.1 — 2026-10-17

- Fixed "RUIN_Core has been blocked from an action only available to the Blizzard UI" popups. RUIN no longer reassigns Blizzard's `StaticPopupDialogs` table or removes channels from Blizzard's chat frames, both of which tainted Blizzard UI code.
- The org key offer now uses RUIN's own Accept/Decline dialog instead of a Blizzard popup.
- Hidden channels are only joined or left out of combat.

## 0.1.0 — 2026-10-17

First test build for the WoW Forever beta.

- Comms layer: one `RUIN` addon prefix, GUILD / ORG / OFFICERS / PEER scopes, chunking for long messages, a throttled send queue, hidden password-protected org and officer channels.
- Org key: create, add/remove guilds, rotate, import/export as a copyable string, offer to another guild's leader in-game, automatic sharing to guild members, officer channel whispered between officers, edits announced to other guilds' officers.
- Unified guild chat: `/g` lines mirror to the other RUIN guilds as `[RUIN·Tag] Name: text`.
- Cross-guild officer chat: `/o` lines mirror to the other guilds' officers, with officer attestation and an "(unverified)" mark.
- Bridge election so guildmates without the addon are still relayed.
- Presence and version check: online list across the org, notice when a newer RUIN Core is in use.
- RUIN window with an Org tab, couch mode and a key binding; module API (`RUIN_API`) for future suite addons.
