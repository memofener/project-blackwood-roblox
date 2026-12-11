# Multiplayer design

Blackwood is a co-op game for 1–4 players. **One server is one party.** Friends join each
other's server. A solo player is simply a party of one; there is no separate
single-player code path.

## Authority

| Concern | Owner | Notes |
| --- | --- | --- |
| Session phase, starting the game, joining a running game | Server (`LobbyService`) | Only the host may start; everyone may ready up; joining is a request the server grants |
| Spawning, death, respawn | Server (`PlayerService`) | `CharacterAutoLoads` is off; no character in the menu; party spawn slots in the house before the story starts, next to a teammate afterwards |
| Health, downed, revive | Server (`HealthService`) | All damage goes through `HealthService.DamagePlayer` (falls, guards); downed and party wipe follow `DownedRules`; reviving is a server-checked hold interaction |
| Melee: attacks, block, dodge | Server (`CombatService`) | Clients send intent (attack kind + aim, block held, dodge direction); the server checks state, cooldown and stamina, finds targets and applies damage |
| Enemies | Server (`EnemyService`) | Server-owned guards; perception, target choice and decisions on the server; health is one shared model attribute |
| Stamina, sprint permission | Server (`MovementService`) | Client predicts and the server confirms or rolls back |
| Flashlight on/off, battery | Server (`FlashlightService`) | Aim direction is the only client input (visual only) |
| Interactions | Server (`InteractionService`) | Range, cooldown, busy and alive checks before any handler runs |
| Quest progress, story flags, counters | Server (`QuestService`, `SessionService`) | Advanced only by server-side events (document read, zone entered, item found, conversation finished) and chapter scripts |
| Cutscenes | Server (`CutsceneService`) | The server picks the cutscene and its start time; clients only render; skipping needs every player's vote |
| Conversations, dialogue votes | Server (`DialogueService`) | Clients send continue / vote with a token; the server counts, times out and decides |
| NPCs | Server (`NPCService`) | Spawned, moved and named by the server |
| Time of day, weather | Server (`EnvironmentService`) | Clients render it locally from compact attributes; a lightning strike is one position + server time, every client flashes and plays thunder itself (Phase 8a) |
| Vehicles: who sits where, entering and leaving | Server (`VehicleService`) | Entering is an interaction; the server seats the player in the first free seat (driver first) and places leavers outside. Seats are taken in order of arrival, so two players cannot take the same seat |
| Driving | Driver's client (network owner of the vehicle) | The driver's client sets the wheel motors; the server checks speed (takes ownership back for 2 s when it is too high), brakes empty vehicles, rights flipped ones and respawns lost ones. Passengers only ride |
| Security cameras | Server (`SecurityCameraService`) | The server decides what a camera sees and raises the alarm; clients turn the heads with the same formula from the shared server time |
| Character movement | Owning client (Roblox physics ownership) | Server limits WalkSpeed per state and logs implausible speeds |

## Party state vs personal state

- **Party (shared):** the main quest and the side quests with their steps, story flags
  and counters (e.g. Arthur's trust), story items (Ethan's phone, Millie's crate), shared
  clues in the journal, cutscenes, party conversations and world state such as doors and
  pickups. It lives on the server and in
  `ReplicatedStorage.SessionState`. When one player reads Ethan's note, the objective
  advances for the **whole party** and the others get a notification.
- **Personal:** health, stamina, downed state, flashlight battery, the inventory (8
  slots: batteries, medical supplies, the crowbar) and the equipped weapon, settings
  (including the language), conversations with side characters (Millie) and the tutorial
  tips. These live per player and are never merged into another player's data; Phase 7
  saves them per player (below).

A pickup such as a battery is a shared world object: whoever takes it removes it for
everyone and gets it in their own inventory. A player can hand items on by dropping
them; the drop lies in the world for anyone (10 minutes). Story items belong to the
**party**: they take no slot, every player (late joiners too) has them, and nobody can
drop or use them up, so nobody can "steal" progress from the others.

## Items and side quests in co-op (Phase 6)

- **Side quests are shared** like the main quest: when one player enters the Northfield
  site, the side quest starts for everyone; any player can complete any step.
- **Rewards go to everyone** who is in the game when a side quest finishes, each into
  their own inventory. What does not fit is dropped at that player's feet.
- **Dialogue choices with item conditions** check the player who talks for personal
  items, and the party for story items: any player can hand Millie the crate the party
  found, not only the one who picked it up.
- **A door opened with a key item** (the crowbar) stays unlocked for everyone.
- **Item use is visible to all:** the bandaging player is slowed and cannot fight; the
  progress bar is local, the attributes behind it replicate.

## Lobby and game start

- Every player arrives in the main menu without a character (`Player.InGame = false`).
- **Before the game starts** (phase Lobby): the host can start at once; otherwise the
  game starts after a short countdown when everyone is ready. Un-readying cancels it.
- **Start:** everyone in the menu enters the game together; the intro plays for all of
  them in sync.

## Story moments in co-op

- **Cutscenes** are seen by everyone in the game at the same moment. Skipping needs a vote
  from every player in the game, so nobody misses a scene because someone else was
  impatient. Leaving players are removed from the count.
- **Party conversations** (Arthur): everyone in the game takes part, wherever they stand.
  A line advances when all pressed continue, or after its reading time, so one AFK player
  never blocks the party. Choices are a vote with a 30 s timer: majority wins, a tie goes
  to the host's vote if the host voted for one of the tied options, otherwise to the first
  option. Consequences (flags, trust) apply to the party.
- **Personal conversations** (Millie) belong to one player and change nothing for the
  others, except shared flags they may set.
- **Scripted events** (the signal event, Arthur's arrival) run on the server and are seen
  by everyone. Each scripted step completes even if something inside fails, so the party
  can never get stuck.
- Every player sees texts in their own language.

**Chapters 2 and 3 (Phase 9a)** follow the same rules:

- **Every conversation is a party conversation** (Arthur, Dana, Cole, Laura, Dawes), and
  so is the vote to go to sleep on the couch. Only one party conversation runs at a time:
  while the party talks to Dana, nobody can start one with Cole (B-051).
- **Documents** Arthur or Dana hand over, and Dawes' notebook, go into every player's
  journal at once (`ShareDocument`). Readable documents in the world count for the party
  when any player reads them.
- **Scene changes during cutscenes** (moving the party home, to the logging road, setting
  the clock) run on the server at their time in the cutscene, or right after it when the
  party skips it, so every player ends up in the same place either way.
- **NPC scenes** (Dawes stepping out, the man in pyjamas walking to the lift) start when
  the first player comes close and are seen by everyone in the game. A player who joins
  during such a scene sees the NPC where it is at that moment.
- **Checkpoints** inside the chapters: Friday morning, the town investigation, the start
  and the end of Chapter 3. Continuing from the start of Chapter 3 moves the party to the
  logging road once their characters are there.

## Combat in co-op (Phase 5)

- **Downed instead of dead.** A lethal hit downs a player while at least one other
  player in the game is standing. Teammates revive by holding the prompt on the downed
  player (3.5 s); without help the player passes out after 40 s. Alone, a lethal hit
  kills at once.
- **Party wipe.** When nobody is standing, every downed player dies. All guards return to
  their posts with full health, and everyone respawns (in the house, because nobody alive
  is left to spawn next to).
- **Respawn** after death is next to a living teammate, as for late joiners.
- **Shared enemies.** Every player fights the same guards: one health value, one state,
  one target. A guard picks its target from all standing players by distance, visibility
  and the damage each dealt to it, and keeps it unless another is clearly more threatening.
- **Downed players are ignored** by guards. Downed players cannot interact, fight,
  sprint or jump, but they can crawl.
- **Everyone sees the same combat:** attack, block and stagger poses, "?" / "!" markers and
  health bars all come from replicated attributes.

## Late join

Everything a joining player needs is replicated state, not a one-off event:

- **Quest step, flags, host, phase:** attributes on `SessionState`, read on join. The menu
  shows the quest title and a recap of the current step, then *Join*.
- **A running cutscene:** its id and server start time; the new player jumps in at the
  current moment. Nobody else re-watches or skips anything because of them.
- **A running party conversation:** the new player is added and sees the current line or
  vote.
- **NPCs:** replicated models with their current name (`NameKey`).
- **Shared clues:** journal entries come from party flags, so the new player has them too.
- **Time and weather:** `Workspace` attributes, extrapolated on join.
- **Doors and removed pickups:** the instances themselves.
- **Spawn:** next to a living teammate (raycast to find the ground), or the house if
  nobody is alive.
- **Enemies and downed teammates:** enemy models and their attributes, and the `Downed`
  attributes of other players (with the revive prompt on their characters).
- **Items and side quests:** a late joiner gets the starter items (flashlight, one
  battery), has the party's story items through the party flags, and sees the running
  and finished side quests from `SessionState`. Rewards handed out before they joined
  are not given again. Dropped items still lying around can be picked up.

## Host

The host is the earliest-joined player still present (`SessionState.HostUserId`). It
moves automatically when the host leaves. Host powers today: starting the game from the
lobby, and breaking ties in dialogue votes. Reserved for later: kicking idle players.

## Rate limiting and validation

Every client → server remote has a token bucket and argument validators (see
ARCHITECTURE.md). Dropped calls are logged (throttled) and counted per player. Teleports,
damage, inventory changes, quest completion and rewards are never accepted from a client.
No remote for them exists. The inventory remotes carry intent only ("use this item",
"equip", "drop one"); item ids are checked against `Data/Items`, counts are clamped, and
the server decides whether the player has the item and may use it now.

## Persistence (Phase 7, not tested in Studio yet)

- **Per-player DataStore keys** (`DataService`, format in `Shared/Modules/SaveData`):
  each player's settings, inventory, equipped weapon, flashlight charge, rewards
  received, story progress and play statistics. Every write is an `UpdateAsync` that
  checks the **session lock** (the server's JobId and a time): another server waits while
  a player switches servers, and takes the lock over only after 10 minutes without a
  refresh (a crashed server). A server that finds its lock taken stops writing and sends
  the player back with a message. Data is **versioned** with migrations; data from a
  newer game version is never touched. Every call **retries with backoff**. Saves:
  every 2 minutes, when the player leaves (releasing the lock) and on shutdown
  (`BindToClose`). A **load failure never overwrites stored data with defaults**: the
  player is kicked with an explanation in their language. Studio uses an in-memory
  **mock store** by default (`Config/Save.StudioStore`).
- **Nobody enters the world before their data is loaded**, so the saved inventory is in
  place when the first character spawns; the menu shows "Spielstand wird geladen …".
- **Party progress is reconstructed, not stored as a shared blob.** At a checkpoint
  (`Data/Checkpoints`; the first is the end of Chapter 1) the party's state – flags,
  counters, side quests and the event history – is written into the data of **every
  player in the game**. Players who are further along keep their own state for their
  own sessions. After a "Live" checkpoint (free play) the state keeps being written as
  it changes, and players who join later get it when they enter.
- **The party starts from the host's save.** If the host has a checkpoint, the start
  button reads *Fortsetzen* [Continue] and every menu shows where the host continues;
  the intro is skipped and the chapter puts its world back. *Neues Spiel* [New game]
  (with a confirming second click) resets the host's story, items and rewards; the
  other members keep theirs. There is no catch-up summary for members who are behind
  yet; they see the same recap as any late joiner.
- **Rewards are idempotent.** A side quest reward has the id `quest:<questId>`, recorded
  in each player's data before their items are given. Both are saved together, so a
  crash loses both or neither, and a player receives each reward once (a repeated side
  quest gives "Diese Belohnung hast du schon erhalten.").
- **Settings** go from the client to the server (`SaveSettings`, every value checked
  against `Config/Settings`, sent once per change burst) and come back on join
  (`SaveDataSync`). Keybinds are not saved yet: nothing can change them without the
  rebinding menu.

## Traffic and pedestrians (Phase 8b)

- **Traffic** is decided on the server only. Each car's motion is a small plan (start
  time, distance, speed, acceleration) in a model attribute; every client computes the
  car's position from it and the shared server clock (`workspace:GetServerTimeNow()`), so
  all players see the same car in the same place, and a late joiner gets the current
  plans with the models (Persistent streaming). Players never own a traffic car.
- Cars stop for every player in their lane, for player-driven vehicles, pedestrians,
  NPCs and enemies; they appear and vanish only far from **every** player.
- **Pedestrians** are server-owned humanoids (like the NPCs). Talking to one is a normal
  interaction: the line appears for everybody nearby, each in their own language.

## Known limitations (Milestone 1, Phases 4 to 9a)

- **Phase 9a untested.** Chapters 2 and 3 have not run at all, alone or with several
  clients (B-047).
- **Phase 8b** was tested by the user ("everything runs smoothly"). On the server the
  traffic cars stand at a depot, so physics between a player's car and a traffic car
  happens only on the driver's client (B-042).
- **Phase 8a untested.** Weather, vehicles (especially ownership hand-over between
  drivers, passengers on other clients, and a driver leaving the game while driving) and
  the security cameras have not run with several clients. A driver with a slow
  connection is seen by the others with a delay (normal Roblox physics replication).

- **Phases 6 and 7 untested.** Multiplayer up to Phase 5 was tested by the user with a
  Local Server and worked. Inventory, item use, rewards and side quests (Phase 6) and
  the save system (Phase 7) have not run in Studio yet, neither alone nor with several
  clients. The real DataStore and the lock between servers have never run (BUGS B-032).
- **Checkpoints only.** Progress inside a chapter is not saved; a party that leaves in
  the middle of Chapter 1 starts it again (items and rewards are kept, BUGS B-029).
  There is no chapter select; "New game" restarts the story for the host.
- **A player in a personal conversation** when a party conversation starts is not added
  to it; the party conversation runs without them.
- **Movement exploits.** Speed and fly exploits are detected only as log output. There is
  no correction or kick yet.
- **Flashlight look reports.** Throttled and visual only, but a hostile client could aim
  its own beam anywhere. This is harmless.
- **No lag compensation in melee.** Hits are checked against the server's current
  positions (BUGS B-023).
- **Revive hold time** is verified only when the server sees the hold start (BUGS B-021).
- **Leaving takes your items with you.** A player who leaves keeps their inventory in
  their save; it is not dropped for the others.
- **No trading.** Items change hands only by dropping and picking up.
- **No matchmaking or party UI.** Players join via Roblox's normal join-friend flow.
  Max Players must be set to 4 in Game Settings.
