# RUIN Core: the RUIN Gaming Companion App

The hub addon of the **RUIN Gaming Companion App** on WoW Forever (and Retail). It draws the RUIN window that every module lives in, holds the Guild page with RUIN's community links, links the guild chats of every RUIN guild, links their officer chats, shows who is online with RUIN across the org, and gives the RUIN addons (Codex, Pathfinder, Finder, Muster, Exchange) one shared way to talk to each other.

## The RUIN window

Dark navy with the gold RUIN mark, as in the RUIN Companion brief. Tabs run across the top in this order, shown only when the module is installed: **Guild**, **Finder**, **Muster**, **Pathfinder**, **Codex**, **Exchange** and **Settings**. The title bar shows whether you're connected to RUIN and which game you're in. Each page has its own icon, a header with a line drawing of what it's about, and its own color for whatever is selected, hovered or switched on: Guild is RUIN's gold, Settings teal, and each module its own. Buttons are quiet navy until you use them, check boxes show a check mark, and scroll bars are slim.

- **Guild → Overview:** everyone connected through RUIN right now, across every guild of the org (level, zone and guild tag; away or busy shows by the name), the guild message of the day (with *Edit* for ranks allowed to change it), RUIN's community links with Copy buttons, and Overlord Forever, which runs RUIN's world PvP (the page opens it with `/ov show` when it's installed; RUIN's old Warfront addon is retired).
- **Guild → Census:** every guild of the org at a glance: members, online, average level, guild master (online or last seen), RUIN users and free slots, sortable; the org's totals and today's peak; a 30-day graph of characters and a 24-hour graph of who's online (kept on your computer); and where members are by continent and zone. The search box finds a guild or its tag, a guild master, a player or a zone (look-alike letters match: l, I, 1 and 0, O); `recruiting` or `free 50` lists guilds with room. Other guilds' numbers come from the rosters their members share. If you tick *Count my characters as one player* (Settings → Options), your characters count once.
- **Guild → Roster:** every member of every guild in the org, online and offline: name, level, zone, guild, rank, public note, officer note (your own guild's, for ranks allowed to see it) and last online, with search, *Show offline*, a guild filter and sorting by any column. Your own guild comes live from the game; each other guild's roster is shared by one of its members running RUIN (when it changes, at most every five minutes) and kept, so it shows even when nobody from that guild is online. Officer notes never leave their guild. Click a member to whisper them or invite them to your group; for your own guild, and as far as your guild rank allows in the game, promote, demote or remove them (removing asks first) and edit their notes. *My note* edits your own note (if the game refuses, your rank can't edit notes; RUIN says so). *Invite to guild* invites a new member. `/ruin roster` opens it.
- **Kick + letter** (Roster, for ranks that can remove members): tick which of the org's other guilds a member can apply to, check the letter, and one click removes them. The game sends mail only at a mailbox, so the letter goes out by itself the next time you open one (30 copper), and only if they really left. *Save as standard* shares your guild's letter and ticked guilds with its other officers.
- **Guild → People:** the same people seen other ways: the *Hierarchy* (guild masters, officers and office holders of every guild, and how long since they were online), *Offices*, *Inactive* (7, 14 or 30 days and more), and members *By class*, *By zone*, *By level* or *By profession* (professions from RUIN Exchange). Click someone to whisper them, report them, or (as far as your rank allows) remove them from your guild. Guild masters, and the org admin, appoint **offices** (Treasurer, Recruiter, Raid leader, Quartermaster... or any title) for their guild; every RUIN member sees them.
- **Guild → Chat:** your guild's chat, or every RUIN guild's (*All RUIN guilds* / *My guild*), with a line to type to your guild. *Search chat* filters the log; click a line to pin it, whisper or report its author, copy it, or (officers) delete it for everyone or mute its author; *Pins* shows the lines you pinned. *Block words* hides lines with words you choose, and the org admin can set block words for the whole org (Settings → Org). *Pop out* (or `/ruin chat`) opens the chat in its own small window you can move anywhere and resize from its corner; *Lock* keeps it in place at its size, *Opacity* fades its background, and Escape closes it. The log covers this session.
- **Org chat (`/org`):** the org's own channel, which only members of the org's guilds see. `/org <message>` talks in it; `/org` opens it in Guild → Chat → *Org chat*. Lines are sky blue (pick another color under Settings → Options). Officers and the org admin can send an **org announcement** with `/orgwarn <message>` or `/ow` (or *Announce* in Org chat): it shows in the middle of every member's screen with the raid warning sound.
- **Guild → Watch (officers and the org admin only):** RUIN's moderation. Members report a player (harassment, spam, cheating, scams...) with `/ruin report <name>`, by right-clicking them, or from Guild → People or a chat line: a small box asks what happened; the report goes to an officer online (or waits until one is) and opens a case every officer of the org sees. Officers and the org admin note cases, warn (a mute that climbs: 5 minutes, then 30 minutes, then 24 hours within a day), mute in RUIN chat, hide a player from the RUIN network (every RUIN client ignores their RUIN messages), delete chat lines for everyone, resolve or dismiss, and lift sanctions, under a *cover name* if they like. Sanctions follow the player's BattleTag: each RUIN shares a salted hash of its BattleTag that can't be read back or matched across orgs, so every character of that player is covered. Only the org admin can sanction an officer. Every client keeps a *Log* of what it saw done. RUIN can't change what the game itself shows (guild chat, whispers): the Watch works inside RUIN.
- **Guild → Bank:** your guild bank as a guildmate last saw it: when someone of your guild opens the guild bank with RUIN on, RUIN shares what the tabs their rank can see hold, and the gold. Search items, pick a tab, and see how old the snapshot is.
- **Not in a RUIN guild yet?** The Overview shows a *Join a RUIN guild* card: type the org's key phrase to see its guilds, *Find members online* (the game's /who, one search per click), and *Ask to join* whispers one of them and sends a request that reaches that guild's members who can invite. They see it at the top of their Overview with *Invite* and *Decline*.
- **What's new and the right-click menu:** after an update RUIN shows a short letter of what changed, once (Settings → Options → *What's new* or `/ruin news` shows it again). Right-clicking a player (target, party, raid, chat name, friends) adds a RUIN part to the game's menu: their RUIN version or *Check RUIN version*, *Ask to update RUIN* for officers when they're behind, and *Report to the RUIN Watch*.
- **Planner (with Ruinous Forever Planner installed):** the planner inside the RUIN window: *Now*, *Gear*, *Quests*, *Guide*, *Rating*, *More* (class quests, professions, sell advisor, group objectives, inventory, preparation, priorities, help) and *Org*, with its class/spec, PvE/PvP and solo/group choices, Scan gear, pin buttons and its own windows (targets, quest catalogue, settings, sell estimates, dungeon/XP, route import). Every line comes from the planner; `/rfp` still opens its own window. *Org* lists who in RUIN needs drops from which dungeon (members share their planner's group goals; untick *Share my group goals* to keep yours private), with *Find group* in RUIN Finder. Gear and Rating show who in RUIN can craft a target (RUIN Exchange); Sell's *Use RUIN price* takes RUIN Exchange's auction price as your estimate. Settings → Options can hide the page.
- **Party dungeon signal (with Ruinous Forever Planner):** when you're in a party, RUIN tells everyone which dungeon each planner wants. A small movable strip shows the top dungeon by short name (DM, SFK, SMGY ...), with a button under it to open the others, with a dot per player: filled gold needs a gear upgrade there, a gold ring could use it (a later drop, or open quests there), a grey ring has nothing there, a faint ring has no RUIN report. Heat = 2 x Need + 1 x Could use: Quiet, Noticed (a toast), Loud (pulse, sound and a *Run it?* button that says "3 of 5 need DM" in party chat) and Full party. One player posts it once automatically when it gets loud. Hover a dungeon for who needs what, with item links, quests and the entrance. With RUIN Codex, Codex decides whether a drop is an upgrade (it counts "Equip:" spell damage and healing the planner's estimate can miss). Switches on the Planner page's Org tab or `/ruin party`. Quiet inside instances and during Retail's chat lockdowns.
- **Settings → Org:** the org key. Everyone can *Import key*: paste the key, or type the org's **key phrase**. Only the org admin can *Export key*, since a pasted key is how a new guild joins. The admin's *Choose new key* sets a new key phrase (or a new random key); officers and the admin can see the phrase on this page with *Show key phrase* (it stays hidden otherwise, so it never shows on a stream, and hides again after 20 seconds). *Guild settings* (with RUIN Muster installed) sets which ranks of your guild can create events; officers and up change it, and it reaches the whole guild. The org admin also sees *Guilds in the org*: pick a guild to change its name (it must match the in-game guild name exactly), its tag, and which ranks count as officers (your own guild's rank names are shown), or press *Remove guild*. The org admin is every character on the admin's WoW account, so the org can be run from an alt. The admin can name a **Technical Officer** (*Technical Officer*, or `/ruin key tech <name>`) who sees the same page and helps run the org: everything above except handing over the admin, naming the Technical Officer, removing or renaming guilds and disbanding the org. Handing the admin over makes you the Technical Officer, unless the org has one. If the admin hasn't been on for 30 days, the Technical Officer can *Take over admin* (`/ruin key claim`).
- **Settings → Options:** chat and display options (couch mode for Steam Deck and TV), the tab order, and at the bottom *About RUIN*: versions, modules and what RUIN shares: with your org in game, and RUIN Muster events in the org's Discord when a member posts them (Copy for Discord or the RUIN Scribe).
- **Settings → Feedback:** write a bug report, idea or question and press *Copy GitHub link*. Addons can't reach the internet, so RUIN gives you a link that opens a new issue on the Companion App's GitHub with your text, its type and your RUIN version filled in: copy it into your browser and press Submit (a free GitHub account is needed). Nothing is sent inside the game. Issues are public.
- **Community links:** the org admin sets them once (Settings → Org → Community links, or `/ruin key links`) as `Name = address` lines, and they reach every member inside the org key. Keep donation links such as Patreon on the website: Blizzard's add-on rules forbid them in game.

## Install

Copy the `RUIN_Core` folder into your WoW Forever `Interface/AddOns` folder (during the beta that is `_classic_beta_/Interface/AddOns`), or Retail's `_retail_/Interface/AddOns`. Each game keeps its own RUIN settings. Enable "RUIN Core" at character select. Open it with `/ruin`, the addon compartment button, or bind a key under Key Bindings → AddOns → RUIN (handy on a Steam Deck).

## Setting up the org (once)

All RUIN guilds must be on the same ruleset and faction.

1. **Org admin** (the main guild master): open `/ruin` → Settings → **Create org key**. You become the admin and your guild is added. Give it a **key phrase** if you like (or set one later with *Choose new key*).
2. Click **Add guild** for each other guild: `Guild Name, officer rank, tag`. Rank 0 is the guild master, 1 the next rank down. Everyone at or above the officer rank counts as an officer.
3. Target each other guild's leader (or an officer) and click **Send key to target**. They get an "accept org key" prompt. No copy-paste needed. **Export key** (org admin only) gives a text string instead, for leaders who are offline.
4. That's it. Inside each guild, officers share the member key with everyone automatically when they log in, and pass the officer channel to other officers.

**Key phrase.** Instead of the long key, members can type the org's key phrase (for example *dragons eat at dawn*) under Settings → Org → Import key, or `/ruin key join <phrase>`. The phrase decides the org channel's name and password, so RUIN joins that channel and a RUIN member already on it hands over the member key within seconds (someone from the org must be online). Capitals and extra spaces don't matter. The officer channel never comes from the phrase. A phrase is easier to pass around and easier to guess than the random key: anyone who knows it can join the org channel, so change it with *Choose new key* when people leave. Their guild still has to be in the org for them to stay connected.

Admin changes (adding or removing a guild, choosing a new key) are announced to every guild's online officers automatically. Officers who were offline catch up from other guilds' officers when they log in, unless the key was changed; after *Choose new key*, give the new phrase (or send the key again) to anyone who was offline.

## Day to day

- Type in `/g` as usual. Other RUIN guilds see `[YourTag] Name: message`, and you see theirs.
- Officers type in `/o` as usual; other guilds' officers see `[Officer·Tag]`.
- A line relayed for someone else (the bridge, for a guildmate without RUIN) shows under the author's name. It's only accepted from a member of the author's guild, and who relayed a guild line is kept in the chat history.
- Guildmates without the addon are relayed by an automatically chosen "bridge" (an online member with RUIN). They will not *see* other guilds' chat until they install RUIN.

## Commands

| Command | What it does |
| --- | --- |
| `/ruin` | Open or close the window |
| `/ruin guild` / `/ruin settings` | Open the Guild or Settings page (`/ruin options` works too) |
| `/ruin tabs reset` | Put the tabs back in their usual order (change the order under Settings → Options → Tab order) |
| `/ruin key links` | Admin: edit the community links |
| `/ruin status` | Print connection status |
| `/ruin versions` | RUIN versions seen online |
| `/ruin key import` / `join <key phrase>` / `send [name]` / `forget`, and `export` (org admin) | Key handling |
| `/ruin key editguild <guild>, <new name>, <officer rank>[, <tag>]` | Org admin: change a guild's entry |
| `/ruin roster` / `/ruin chat` | The guild roster, or guild chat in its own window |
| `/org <message>` / `/org` | Talk in org chat, or open it |
| `/orgwarn <message>` / `/ow` | An org announcement on every member's screen (officers, org admin) |
| `/ruin census` / `people` / `watch` / `bank` | Open that part of the Guild page |
| `/ruin report [name]` | Report a player to the Watch (your target if no name) |
| `/ruin news` | What's new in this version |
| `/ruin party` / `on\|off` / `post on\|off` | The party dungeon signal: what your party needs, switch it off or on, or stop the automatic party chat post |
| `/ruin key create <org>` | Create an org key (you become admin) |
| `/ruin key addguild <guild>, <rank>[, <tag>]` | Admin: add a guild |
| `/ruin key removeguild <guild>` | Admin: remove a guild (new officer channel; with a random key, a new org channel too) |
| `/ruin leave` | Leave the org: this account drops the key and leaves its channels, and won't take the key back from guild officers until you import it again (also Settings > Org > Leave org). The admin hands the admin over or disbands instead |
| `/ruin disband` | Admin: end the org for everyone (type the org's name to confirm). Members online drop the key at once; anyone offline hears it from the first guildmate who did (also Settings > Org > Disband org) |
| `/ruin key lockout <name>` | Admin: a new officer channel without the named characters (demoted officers, people who left) |
| `/ruin key transfer <name>` | Admin: hand the org admin over to another player (online, with RUIN, in an org guild); it changes hands when they accept. Also Settings > Org > Transfer admin |
| `/ruin key tech <name>` / `tech remove` | Admin: name (or replace, or remove) the org's Technical Officer; they accept. Also Settings > Org > Technical Officer |
| `/ruin key claim` | Technical Officer: take over the org admin once the admin hasn't been on for 30 days |
| `/ruin key newkey [key phrase]` | Admin: a new key phrase, or without one the Choose new key box (empty for a random key) |
| `/ruin bridge on\|off` | Allow or stop relaying for guildmates without RUIN |
| `/ruin chatframe <n>` | Which chat window shows RUIN lines |
| `/ruin couch` | Couch mode (larger window) |
| `/ruin debug` | Debug messages |
| `/ruin overlord` | Check whether RUIN can see Overlord Forever |

## Beta test checklist

Two characters in two different guilds (or a friend) are enough:

1. Create the key on character A, add B's guild, send the key to B. Does B get the prompt?
2. `/ruin status` on both: do both channels say "connected"? Do you see any "Joined channel" spam? (It should be hidden.)
3. Say something in `/g` on A. Does B see `[Tag]`?
4. With a guildmate of A who does **not** have RUIN: does their `/g` line reach B?
5. Officer chat the same way, if both characters are officers.
6. `/reload` and log out/in: is the key still there? (Tests the beta SavedVariables bug.)
7. Turn on `/ruin debug` and report any "send failed" lines with the number shown.

## Who RUIN trusts (0.4.5)

For every addon message the game vouches for exactly one thing: the name of the character who sent it. RUIN authorizes on that name and never on a name, GUID, officer flag or time written inside a message.

- **The org admin** is recognized by name: the org key lists the admin's characters. Only they can change the key; an officer may pass the current key on to someone who was offline, but nobody passing it on can change who the admin is. A key that jumps too far ahead (or carries an absurd revision) is refused.
- **Officers** of your own guild are checked against your guild roster. An officer of another guild counts as one when they talked on the officer channel (only officers hold its password, and the game says who talked), or when an officer of your guild vouches for them.
- **The Watch** takes sanctions, deleted lines and cases only from the admin and verified officers. Only the admin can sanction an officer, nobody can sanction the admin, a lift always wins, and only moderators pass sanctions on.
- **Modules** never hear whispers from players RUIN doesn't know as members. Events, sign-ups, loot notes, bounties, the treasury book, official routes and listings are each checked against their sender (author, officer, keeper).
- **Text** from other players keeps its item, spell and quest links; every other escape code becomes a plain character and line breaks become spaces.
- **Times** from other players can't be in the future, so nobody can freeze a setting by stamping it with a far-future date.

## Known limits

- Addons cannot do real encryption. Anyone with a channel's password and a modified client can read RUIN traffic on it. Choosing a new key locks out people who left; keep truly sensitive officer talk in Discord.
- Officers are trusted: anyone holding the officer channel's password counts as an officer to other guilds. When an officer is demoted or leaves, their guild's officers' RUIN notices it in the roster and asks the admin to lock them out (or the admin uses Settings > Org > Lock out officer, `/ruin key lockout <name>`): a new officer channel goes by whisper to the officers RUIN can vouch for, never over the old channel, so whoever still listens there doesn't hear it. An officer can pass on a key with other channels in it (never a new admin); the admin's next edit always lands above it.
- Only the admin's key offer carries the officer channel and the key phrase; an officer's offer is the member key.
- What others share is checked before it counts: auction and vendor prices from others never replace what you saw yourself lately and a price far off a recent one is ignored; quest-place sightings count once per player; dungeon drop and kill reports are de-duplicated and budgeted per player, and catch-up totals can't make a count jump; a craft counts as confirmed only when its crafter logged it and its customer confirmed it.
- What RUIN shares about you can be switched off piece by piece: Settings > Display > What RUIN shares about you (zone, recipes, prices, loot, quest log, quest places).
- Joining by key phrase takes the member key from whoever answers first on the phrase's channel. Someone who knows the phrase can answer with a forged key; give phrases only to people you trust and change them when people leave.
- Keys from before 0.4.5 don't list the admin by name until the admin logs in with 0.4.5 (RUIN adds the name then). Until that happens, a key on the officer channel that keeps the admin and names its sender as the admin is accepted.
- Members verify other guilds' officers through their own guild's officers. In a guild where no officer runs RUIN, members won't apply other guilds' sanctions or bounties until one does.
- Each guild's roster comes from one of its members and can't be proven; RUIN only keeps a stranger from crowning a new guild master in it.
- Hidden channels use one of your 10 chat channel slots each (two for officers).
- If someone outside RUIN learns a channel name and joins it first with a different password, RUIN cannot join it. The org admin fixes this with *Choose new key*.
- Unverified on the live game: the addon-message results, channel scoping by ruleset/faction, and First Last name formats are from Retail behavior and beta notes. Please report what you see.

## For module authors
RUIN modules use `RUIN_API` (see Modules.lua). API level 3 adds:
- `RUIN_API.Map`: positions, distances, and pins on the world map and minimap (`SetPin`, `RemovePin`, `ClearPins`, `Offset`, `DistanceText`).
- `Module:Publish(event, ...)` and `RUIN_API:Subscribe("Module:EVENT", fn)` so modules react to each other locally.
- `RUIN_API.Util.Encode(kind, table)` / `Decode(kind, text)` for copy-paste strings, plus `RUIN_API:ShowText` and `RUIN_API:Confirm` dialogs.
- Widgets: `SubTabs`, `Card`, `HudFrame` (themed, couch-scaled on-screen frames), `RoleIcon`, `ClassIcon`, `Duration`; list rows show item tooltips (`row.link`) and empty-state text.

API level 4 (Core 0.3.6) adds:
- The RUIN look for module pages: `W.PALETTE` (navy, steel, teal, gold), `W.Skin(frame, bg, alpha, border)`, `W.MenuRow(parent, width)` (a flat row for menus), `W.StyleScrollBar(scrollFrame)` (the slim scroll bar; `W.List` has it already), `W.Themed(frame, "Module")` (a module's own window in its colors; call it before adding controls), `W.Pill(parent, width)` with `:SetTag("Quick" | "Medium" | "Long" | "Verified" | "Unverified" | "Sample" | "Solo" | "Group", label)`, `W.TagText(tag)`, `W.Progress(parent, w, h)` with `:SetValue(0..1)`, and `W.MARKERS`, one map-marker color per kind (quest, turn-in, dungeon, class, trainer, flight, waypoint, event, enemy, objective).
- `Module:AddTab(title, builder, { order = n, label = "Tab" })`; by default a module's tab label and place come from its theme.
- `RUIN_API:GetClient()` returns `"forever"` or `"retail"`, and `RUIN_API:GetLinks()` the org's community links.
- `RUIN_API:HasOverlord()` and `RUIN_API:OpenOverlord()`: RUIN's world PvP runs on Overlord Forever, so modules can point to it. `RUIN_API.appName` is "RUIN Gaming Companion App".

API level 8 (Core 0.3.15) adds:
- `W.Dropdown(parent, width, options, getter, setter, prefix)`: a button showing the current choice that opens the list of choices underneath; `d.format(value)` sets the shown text, `d:Refresh()` re-reads the value.
- `W.WhenPicker(parent)`: a day list (today and the next two weeks, as *Wed 10/21*), hour and minute boxes and AM / PM, in the player's own time; `:GetTime()` returns epoch seconds (or nil and why), `:GetText()` gives "2026-10-21 20:00", `:SetTime(t)`.
- `W.WhenText(t)`: "Wed 10/21 8:00 PM".

API level 10 (Core 0.3.17; 0.3.18 adds `Widgets.FitScrollBar(scrollFrame)`, which shows a scroll bar only when there is something to scroll) adds `RUIN_API:CanCreateEvents()` and `GetEventRank()` (which ranks of your guild may create events, set by its officers), and the `GUILD_SETTINGS_CHANGED` and `ORG_ROSTER_UPDATED` callbacks.

API level 9 (Core 0.3.16) adds `RUIN_API.Items`: `Items.Text(id, fallbackName, fallbackQuality)` gives an item's link, else its remembered name in quality color, else the fallback, else "Loading item..." (never a bare ID); `Items.Info(id)` gives name, link, quality; `Items.RememberLinks(text)`, `Items.QualityHex(q)`, `Items.QualityName(q)`. Pages redraw on the `ITEMS_LOADED` callback (`RUIN_API:Subscribe("ITEMS_LOADED", fn)`).

API level 12 (Core 0.4.5) is about checking who sent a message. Authorize on the `sender` argument, never on fields inside `data`:
- `Module:Listen(kind, handler, opts)` no longer delivers whispers from players RUIN doesn't know as members (guild roster, or seen on the org channel); pass `{ anyone = true }` for a message meant for outsiders, `{ scopes = { ORG = true } }` to hear only some scopes.
- `RUIN_API:IsAdminName(name)`, `IsModeratorName(name)` (the admin or a verified officer), `IsMember(name)`, `SameName(a, b)`.
- `RUIN_API:GUIDOf(name)` (from the guild roster, else the member's org hello) and `GUIDMatches(sender, guid)` (true when it can't be checked).
- `RUIN_API:GuildRankOf(name)` for guildmates, `RUIN_API:SaneTime(t)` (nil for a time in the future), and `RUIN_API.Util.SafeText(s)`. Everything a module receives and every `Util.Decode` result is already passed through `SafeText`.

## Chat channel numbers
RUIN's two hidden channels (org and officers) always sit after your other channels: General, Trade and the rest keep the low numbers, RUIN's come last and are never /1. Right after login RUIN waits (up to 45 seconds) for the game's own channels to join first, then moves its channels to the end of the list one swap at a time, keeping your other channels in their order. Nothing is moved during combat. If you have left every other channel, RUIN's has to be /1 until you join one.
