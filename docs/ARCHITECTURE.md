# Architecture

## Principles

1. **The server decides, clients present.** Clients send *intent* ("I want to sprint", "I
   pressed the flashlight key"). The server validates it and publishes *results*
   (stamina, battery, door state, objective). No client value is trusted for damage,
   inventory, quest progress, rewards or position-based actions.
2. **Multiplayer is the default case.** A single player is a party of one. Shared state
   (objective, story flags, doors, pickups) lives on the server and replicates to everyone,
   including late joiners.
3. **Data and tuning live outside code.** `Shared/Config/*` holds balancing values,
   `Shared/Data/*` holds content (documents, quests, dialogues, cutscenes, NPCs, zones,
   layout). Systems read them; designers can change them without touching logic.
4. **Every player-visible text is a localization key.** Code and data reference keys such
   as `"hud.health"`; `Shared/Localization` turns them into German (primary) or English on
   each client. The server never formats text: it sends keys plus parameters, so players
   with different languages share one session.
5. **Small modules with one job each.** Pure logic (stamina, rate limiting, validation,
   clock maths, wall cutting) is separate from Roblox side effects so it can be unit tested.
6. **Streaming-aware.** `StreamingEnabled` is on. Clients never assume a world instance
   exists; tag-driven systems register instances as they stream in and forget them when
   they stream out. Party UI reads `Player` attributes, which always replicate, instead of
   characters.

## Place structure (Rojo, `default.project.json`)

```
ReplicatedFirst
  LoadingScreen (LocalScript)              src/first
ReplicatedStorage
  Shared                                   src/shared
    Config/      tuning (Game, Movement, Camera, Flashlight, Interaction, Environment, Audio, Settings, Keybinds, Combat, Inventory, Save,
                 Vehicles, Security, Traffic, Pedestrians)
    Data/        content (WorldLayout, Zones, Documents, Quests, Dialogues, Cutscenes, NPCs, Enemies, Items, Checkpoints,
                 TrafficRoutes, Walkways)
    Localization/ init (lookup, formatting, binding) + de (primary) + en
    Modules/     pure helpers (Signal, Trove, Guard, RateLimiter, StaminaModel, ZoneQuery, EnvironmentMath,
                 CombatMath, Perception, ThreatSelector, EnemyBrain, DownedRules, InventoryModel,
                 QuestLogic, SaveData, WeatherMath, VehicleMath, SecurityCameraMath, TrafficMath, WalkGraph)
    Net/Remotes  every network message, its direction, rate limit and argument validators
    Constants    tag, attribute and instance names shared by both sides
  Remotes        (created at runtime by NetServer)
  SessionState   (created at runtime by SessionService; party state as attributes)
ServerScriptService
  Server                                   src/server
    Main          bootstrap: require -> Init all -> Start all
    TestRunner    Studio only: runs ServerStorage.Tests
    Net/NetServer remote creation + security pipeline
    Services/     ZoneService, SessionService, DataService, WorldService, EnvironmentService, FocusService,
                  PlayerService, HealthService, MovementService, CombatService,
                  FlashlightService, InventoryService, QuestService, CutsceneService, NPCService,
                  DialogueService, EnemyService, VehicleService, SecurityCameraService, TrafficService,
                  PedestrianService, LobbyService, InteractionService, StoryService
    Modules/      RigBuilder (humanoid bodies and primitive props for NPCs, enemies and pedestrians)
    Interactions/ Door, LightSwitch, Pickup, Readable, StoryItem, StoryTrigger, Talk, Revive, Vehicle, Chat
                  (handlers for InteractionService)
    Story/        Chapter1, Chapter2, Chapter3 (scripted moments of each chapter)
    World/        WorldBuilder + Builder/ (primitives, walls, structures, props, nature, terrain, vehicles)
                  + Layout/ (Streets, Downtown, Residential, Forest, NorthfieldSite, Industrial, ResearchSite,
                  PineStreet, ForestLocations, Workshop, RidgeSite)
ServerStorage
  Tests          src: tests/ (TestKit + *.spec)
StarterPlayer
  StarterPlayerScripts/Client              src/client
    Main          bootstrap (same pattern as the server)
    Net/NetClient
    Modules/      ClientState (who blocks gameplay, movement, prompts, cursor, HUD),
                  KeyNames (display names of keys and mouse buttons)
    Controllers/  Settings, Input, Audio, Interaction, UI, Movement, Camera, Cinematic, Menu,
                  Dialogue, Tutorial, Flashlight, Environment, Weather, Combat, Enemy, Inventory,
                  Vehicle, SecurityCamera, Traffic, Pedestrian
    UI/           Theme, Create, Hud, Notifications, DocumentReader, PauseMenu, InventoryScreen,
                  JournalScreen, DeathScreen,
                  DownedScreen, MainMenu, DialogueBox, HintPanel, Components/
  StarterCharacterScripts/Health           src/character (disables default regeneration)
Workspace
  World          generated at runtime (or baked, see SETUP.md)
  Traffic        traffic car models (TrafficService; they stand at a depot on the server)
  Pedestrians    pedestrian figures (PedestrianService)
```

This follows the suggested structure from the brief, with a few changes for clear reasons:

- **No StarterGui ScreenGuis.** UI is built in code by `UIController`, so it is versioned,
  reviewable and themeable from one place (`UI/Theme`).
- **`Remotes` and `SessionState` are created at runtime** from `Shared/Net/Remotes` and
  `SessionService`, so there is a single source of truth.
- **The world is code-generated for now.** See "World generation" below.

## Lifecycle

Server and client both use the same bootstrap. Every service or controller is a
ModuleScript with optional `Init()` and `Start()`:

- `Init()` runs for every module first, in the listed order. It is synchronous: create
  instances, register remotes, connect signals.
- `Start()` runs afterwards, each in its own thread. It may yield: world generation,
  loops, waiting for replication.

Errors in one module's `Init` or `Start` are caught and logged without stopping the others.

Both names are reserved: the bootstrap calls them without arguments. An API function
that needs parameters gets another name (`QuestService.StartQuest(id)`,
`DialogueService.StartConversation(id, player)`). The static checker enforces this.

**Server order:** NetServer → ZoneService → SessionService → DataService → WorldService →
EnvironmentService → FocusService → PlayerService → HealthService → MovementService →
CombatService → FlashlightService → InventoryService → QuestService → CutsceneService →
NPCService →
DialogueService → EnemyService → VehicleService → SecurityCameraService → TrafficService →
PedestrianService → LobbyService → InteractionService → StoryService.

**Client order:** Settings → Input → Audio → Interaction → UI → Movement → Camera →
Cinematic → Menu → Dialogue → Tutorial → Flashlight → Environment → Weather → Combat → Enemy →
Inventory → Vehicle → SecurityCamera → Traffic → Pedestrian.

**Session flow** (`SessionState.Phase`: Lobby → Intro → Playing):

1. A joining player gets **no character**. `Player.InGame = false`; the client shows the
   loading screen, then the main menu over the looping `menu` camera flight.
   `FocusService` points the player's `ReplicationFocus` at the menu view, so that area
   streams in without a character.
   Meanwhile `DataService` loads the player's save (Phase 7) and sets
   `Player.DataLoaded`.
2. **Lobby:** the host starts the game (`LobbyStart` with "Continue" or "New"), or all
   players are ready (`LobbySetReady`) and a short countdown runs ("Continue"). The
   clock stands still at the story's start hour while the lobby is open.
3. **Intro:** `LobbyService` reads the host's save (a "New" start resets it first),
   resets the clock, puts every player in the game (`InGame = true`; once their data is
   loaded `PlayerService.EnterGame` spawns the character), and plays the `intro` cutscene
   through `CutsceneService.Play`, which yields until it ends or is skipped. A continued
   game skips the intro.
4. **Playing:** `LobbyService.GameStarted(snapshot)` fires; `StoryService` starts chapter
   1 (`QuestService.StartQuest(GameConfig.FirstQuest)`) or, with the host's saved story
   state, restores it and lets the chapter that owns the checkpoint put its world back
   (`ChapterN.Resume(checkpointId)`; each chapter calls the earlier chapters'
   `RestoreWorld`).
5. **Late join:** a player who arrives later sees a recap in the menu and presses Join
   (`RequestJoinGame`). They spawn next to a living teammate.

**Player spawn:**

1. `PlayerService` waits for `WorldService` to be ready and for the player to be in the
   game (`InGame`).
2. It streams the area around the spawn point for that player, then loads the character.
   Spawn point: the house before the story starts, next to a teammate afterwards.
3. It positions and configures the character and fires `CharacterReady`.
4. Other services subscribe to `CharacterReady`, not `CharacterAdded`, so they always
   receive a configured, placed character.

## Networking and security

All messages are declared in `Shared/Net/Remotes.luau`:

| Remote | Direction | Kind | Rate (burst, per s) | Validation |
| --- | --- | --- | --- | --- |
| RequestMovementState | client → server | RemoteEvent | 10, 8 | one of Walk / Sprint / Crouch |
| ReportJump | client → server | RemoteEvent | 3, 2 | no arguments |
| ToggleFlashlight | client → server | RemoteEvent | 4, 4 | no arguments |
| ReportLook | client → server | UnreliableRemoteEvent | 20, 15 | unit Vector3 (±0.05) |
| LobbySetReady | client → server | RemoteEvent | 4, 2 | boolean |
| LobbyStart | client → server | RemoteEvent | 2, 1 | no arguments; host only, lobby only |
| RequestJoinGame | client → server | RemoteEvent | 2, 1 | no arguments; only after the game started |
| CutsceneSkipVote | client → server | RemoteEvent | 3, 2 | no arguments; skippable cutscene, player in game |
| DialogueContinue | client → server | RemoteEvent | 6, 4 | integer token; must be the player's conversation |
| DialogueChoose | client → server | RemoteEvent | 6, 4 | integer token, choice index 1–8; one vote per choice |
| CombatAttack | client → server | RemoteEvent | 4, 4 | "Light" or "Heavy", unit Vector3 aim (±0.05); see "Combat and enemies" |
| CombatBlock | client → server | RemoteEvent | 6, 4 | boolean (held / released) |
| CombatDodge | client → server | RemoteEvent | 3, 2 | unit Vector3 direction (±0.05) |
| Notify | server → client | RemoteEvent | | key + parameters |
| OpenDocument | server → client | RemoteEvent | | |
| PlaySound | server → client | RemoteEvent | | |
| DialogueUpdate | server → client | RemoteEvent | | |
| ShowCaption | server → client | RemoteEvent | | key, duration, speaker key |
| StoryEvent | server → client | RemoteEvent | | e.g. `{ Kind = "Hint", Id }` |
| CombatEvent | server → client | RemoteEvent | | `{ Kind = "Hit" / "Blocked" / "BlockBroken" / "Dodged" / "Hurt", Amount }` for one player |

`NetServer.On(name, handler)` wraps every client → server handler in three steps:

1. **Rate limit.** A token bucket per player per remote.
2. **Argument validation.** `Guard` validators, one per argument. Extra arguments,
   NaN, infinity and wrong types are rejected.
3. **Error isolation.** The handler runs in a `pcall`.

Rejected calls are dropped and logged, throttled per player per remote, and counted per
player for future moderation.

**Interactions** go through ProximityPrompts, which Roblox triggers on the server.
`InteractionService` still re-validates:

- The player has a living character.
- The distance is within range, plus a latency tolerance.
- The player's own cooldown has passed.
- The object is not busy, for example a door mid-swing.

Handlers then do the work: door tween, battery charge, document open plus party effects.

**Where clients are trusted (by necessity) and how that is limited:**

- **Character movement.** Each client simulates its own character's physics (a Roblox
  platform constraint). The server enforces WalkSpeed per state and runs a speed
  plausibility check. That check only logs for now (see BUGS.md / TODO.md).
- **Flashlight aim.** Only a unit direction is accepted. It is purely visual.
- **Attack aim.** The client sends its camera direction. The server replaces it with the
  character's facing if the two differ by more than 80°, and checks range, cone and line
  of sight itself.
- **Dodge dash.** The client moves its own character at once (physics ownership); the
  server only grants the invulnerability window and pauses the speed check for the dash.

## Replication model

| State | Where it lives | Why |
| --- | --- | --- |
| Health, stamina, battery, movement state, zone | `Player` attributes | Replicate to everyone even when the character is streamed out, so the party UI keeps working |
| Flashlight on, look direction | Character attributes | Only meaningful while the character is visible |
| Clock, weather, world ready | `Workspace` attributes | Global; clients extrapolate the clock, so there is no per-frame traffic |
| Phase, host, quest step and progress, story flags and counters, running cutscene and its start time, skip votes | `ReplicatedStorage.SessionState` attributes | Party-wide and late-join safe |
| In game, ready | `Player` attributes | The menu and party list show everyone's state |
| Downed, bleed-out time, respawn time | `Player` attributes (`Downed`, `BleedOutEndsAt`, `RespawnAt`, server time) | Party list, downed and death screens; countdowns match the server |
| Combat action and its start, blocking, speed multiplier | Character attributes (`CombatAction`, `CombatActionAt`, `Blocking`, `SpeedMultiplier`) | Every client poses every fighter from them; the local speed prediction follows the multiplier |
| Enemy type, AI state, awareness, health, name | Enemy model attributes (`EnemyType`, `AIState`, `Awareness`, `Health`, `MaxHealth`, `NameKey`) | "?" / "!" markers and health bars; shared enemy health for all players |
| NPC name shown, conversation available | NPC model attributes (`NameKey`, `DialogueId`) | The Talk prompt follows them |
| Running conversation | `DialogueUpdate` messages per participant | Contains the player's own vote; late joiners of a party conversation get the current state |
| Inventory counts, equipped weapon | `Player` attributes (`Inv_<itemId>` = count, `EquippedItem`) | Only the server writes them; the inventory screen, the quick heal button and every client's weapon display read them |
| Item being used and its timing | Character attributes (`UsingItem`, `UseStartedAt`, `UseEndsAt`, server time) | Progress bar; the client blocks combat input while it is set |
| Party story items | SessionState flags (`Flag_Item_<itemId>`) | Belong to the whole party, late-join safe, usable as dialogue conditions |
| Side quests | SessionState attributes (`Side_<id>` = step, `SideProgress_<id>`, `SideTotal_<id>`, `SideDone_<id>`) | Journal, HUD and recap for everyone, including late joiners |
| Dropped items | Parts in `Workspace.Drops` with `DropExpiresAt` | Normal replication; anyone can pick them up |
| Doors, pickups, lights | The instances themselves | Normal replication |

## Story systems

All of them run on the server; clients only display.

- **QuestService** runs the party's quests (`Data/Quests`) on two kinds of track: one
  main quest (the story) and any number of side quests next to it, each once per
  session. A step completes when all of its required events happened (`DocumentRead`,
  `ZoneEntered`, `ItemFound`, `DoorOpened`, `DialogueFinished`, `Story`), in any order
  and including events from before the step started; or, for `Scripted` steps, when the
  chapter script says so. A side quest starts through its `Trigger` event, the
  `StartQuest` effect (from a dialogue choice) or code. Finishing one applies its
  `OnComplete` effects and gives its `Rewards` to every player in the game. Progress
  replicates through SessionState, so the HUD, the journal and the late-join recap all
  read it. The rules are pure functions in `Shared/Modules/QuestLogic` (unit tested).
  `Notify` evaluates only the quests that were running before the event; a side quest
  that the event starts checks the history itself, so one event never counts twice.
- **Effects** are small data tables (`{ SetFlag = "MetArthur", AddCounter = { ArthurTrust = 1 } }`)
  applied by `SessionService.ApplyEffects`. Flags and counters are built in; other services
  register their own effect names (`QuestEvent`, `StartQuest`, `RevealName`, `Hint`,
  `GiveItem`, `TakeItem`, `RewardItems`; Phase 9a: `ShareDocument` puts a document into
  everyone's journal, `UnlockDoor` unlocks a door tagged as a story prop), so data files
  can trigger them without code.
- **Conditions** work the same way (`SessionService.CheckCondition`, every entry must
  hold): `Flag`, `NotFlag` and `MinCounter` are built in; `InventoryService` registers
  `Item` / `NoItem` (checked for the player who chose, or the party for story items) and
  `QuestService` registers `QuestActive`, `QuestDone` and `QuestNotStarted`. Dialogue
  choices use them in `Requires`; an unknown condition warns and counts as false.
- **CutsceneService** publishes the cutscene id and its server start time. Each client
  renders the timeline (`Data/Cutscenes`: shots, fades, captions, cards) from that time,
  so everyone sees the same moment and late joiners jump in at the right place. Skipping
  is a vote of every player in the game. `FocusService` moves each viewer's streaming
  focus along with the camera.
- **NPCService** builds R15 NPCs from `HumanoidDescription` values with primitive props,
  walks them along paths (with a teleport fallback when stuck) and turns them towards
  players. Their name is a key that changes when the party learns it.
- **DialogueService** runs conversations (`Data/Dialogues`). Party mode: everyone in the
  game takes part; lines advance when all pressed continue or after a reading time;
  choices are a timed vote (majority, tie to the host's vote). Personal mode: one player,
  no timers on lines, ends when they walk away or idle.
- **StoryService** and `Story/Chapter1` to `Chapter3` script the chapters' moments
  (captions, the signal event with `Workspace.SignalInterference`, NPC arrivals and walks,
  doors, the endings). Each scripted step completes even if something inside it fails, so
  a party can never get stuck. A chapter reacts to `QuestService.StepStarted` and checks
  that its step is still the current one (a step can complete the moment it starts, from
  the event history). Tools the chapters share (Phase 9a):
  - `StoryService.PlayCutscene(id, changes)` plays a cutscene and runs world changes
    (`{ At, Run }`) at their time, normally while the screen is black. If the cutscene is
    skipped, the remaining changes run right after it, so the world is always in the
    state the cutscene left it in.
  - `WaitForPartyConversation(seconds)`, `BeginChapter(n)` (a chapter starts the next one
    without requiring it), `MoveParty(feet CFrames)` / `MovePartyHome()`,
    `SetDoorLocked(propId)`, `SetTrigger(propId)`, `ShareDocument(id)`, `GetProp(propId)`.
  - `QuestService.Forget(event, id)` removes one entry from the event history, for a
    chapter that needs an event to happen again (Chapter 3 forgets earlier visits to the
    camp and the ridge).
  - Story props: parts tagged `StoryProp` with a `PropId` (`Interactive.StoryProp`). A
    `StoryTrigger` (`Interactive.StoryTrigger`, `Interactions/StoryTrigger`) shows its
    prompt only while the story switches it on, and then starts a party conversation or
    reports a `Story` quest event (the couch in the house).
  - Dialogues without an NPC (party narration, e.g. the vote to sleep) and lines without a
    speaker are allowed.
  - Studio only: `Debug.StartAtCheckpoint` starts the story at any checkpoint with the flags
    a party normally has there (`Data/Checkpoints` `TestFlags`).

## Combat and enemies (Phase 5)

Everything is decided on the server. The pure rules live in `Shared/Modules` and are unit
tested; the services only gather facts and apply results.

**Health and downed (`HealthService`).** All damage to players goes through
`HealthService.DamagePlayer`. A lethal hit downs the player instead when another party
member is standing (`DownedRules`). A downed player:

- keeps 1 health, crawls (`MovementState.Downed`) and cannot fight or interact;
- carries the `Interactable` tag with `InteractionType = "Revive"`, so teammates get a
  hold prompt (`Interactions/Revive`);
- dies after `BleedOutSeconds`, or at once when nobody is left standing.

A party wipe fires `PartyWiped`: the enemies reset and everyone respawns.

**Melee (`CombatService`).** For each attack request:

1. **Checks:** the player is standing and not blocking, the action may start
   (`CombatMath.CanStart`: busy, cooldown, stagger, with 0.1 s latency slack), and there is
   enough stamina (`MovementService.SpendStamina`).
2. **Start:** the action attribute is set (clients animate), the player is slowed by the
   attack's speed multiplier, and a noise is emitted (`NoiseMade`, heard by enemies).
3. **After the windup:** the server takes the clamped aim, selects the targets in the cone
   (`CombatMath.SelectTargets`) from every registered target provider (enemies today),
   checks line of sight, and applies damage.

Players are hit through `CombatService.HitPlayer`. `CombatMath.ResolveHit` decides
between hit, block (frontal arc, costs stamina), block broken and dodged
(invulnerability window).

**Enemies (`EnemyService`).** Guards are spawned per group from `WorldLayout` (group
`northfield`, activated by Chapter 1's ending or `Debug.EnemiesFromStart`). One loop steps
at 20 Hz, and each guard thinks every 0.2 s. A calm guard far from every player (more
than 220 studs) thinks only once a second. Each think:

1. **Perceive:** sight per player (`Perception`: range by daylight, flashlight, floodlit
   areas, crouching; vision cone; raycast line of sight), awareness rising and decaying,
   and hearing of noises (footsteps by movement state, attacks).
2. **Choose a target** among standing players (`ThreatSelector`: distance, visibility,
   damage dealt, hysteresis).
3. **Decide** the next state (`EnemyBrain.Next`) from the facts.
4. **Act:** walk (direct or `PathfindingService`, throttled, with stuck handling), turn
   (`AlignOrientation`), attack (windup, cone check, `CombatService.HitPlayer`).

Enemy health is a model attribute shared by all players. An alerted guard calls nearby
guards to investigate. Guards are server-owned (`SetNetworkOwner(nil)`).
`CombatService` and `EnemyService` do not require each other in a cycle: enemies register
themselves as targets through `CombatService.RegisterTargets`.

**Client.** `CombatController` sends input, dashes for dodges, poses every nearby fighter
from the attributes (placeholder poses, BUGS B-018) and shows the combat touch buttons
near enemies. `EnemyController` draws the "?" / "!" markers, names and health bars.
`UIController` shows the downed screen.

## Inventory and items (Phase 6)

**Items** (`Data/Items`) have a category (Weapon, Tool, Medical, Supply, Quest), a stack
size, and optionally a `Use` (Heal or Battery, with a duration) or a `Weapon` block.
Texts follow the id (`item.<id>`, `item.<id>.desc`). The slot and stack rules
(`InventoryModel`: free slots, how much fits, sorting, which medical item to use) are
pure and unit tested.

**InventoryService** owns every player's inventory in server memory and publishes it as
player attributes. Clients only send requests (`InventoryUse`, `InventoryEquip`,
`InventoryDrop`, `QuickUseMedical`), validated by `Guard` and rate limits; the server
re-checks everything (alive, standing, not in combat, item count).

- **Personal items** fill the 8 slots (`Config/Inventory`). Picking up more than fits
  takes what fits and leaves the rest lying (`Interactions/Pickup`).
- **Party story items** (`Party = true`: Ethan's phone, Millie's crate) take no slot.
  They are a party flag, so every player has them, late joiners included, and nobody can
  drop or use them up; only the story takes them (`TakeItem`).
- **Timed use:** starting a use sets `UsingItem` / `UseStartedAt` / `UseEndsAt` on the
  character and slows the player through a movement speed source. Taking damage, going
  down, dying or respawning cancels it. At the end the server checks again and applies
  the effect, then takes the item.
- **Weapons:** the equipped item is the `EquippedItem` attribute. `CombatService` reads it
  (no require cycle) and scales damage and range; `RigBuilder` shows the prop in the
  hand. A door with `KeyItem` opens for a player carrying that item (the crowbar pries
  the site office open) and stays unlocked for everyone.
- **Flashlight batteries:** `FlashlightService` stays free of inventory code. It asks a
  recharge provider that `InventoryService` registers: when the light is empty and the
  player switches it on, one battery from the inventory is loaded at once.
- **Drops** are anchored parts in `Workspace.Drops`, set up as pickups for everyone, and
  removed after `DropDespawnSeconds`.

**Movement speed sources.** `MovementService.SetSpeedMultiplier(player, source, value)`
keeps one multiplier per source (`"Combat"`, `"Item"`) and publishes their product as the
character's `SpeedMultiplier`. Sources are cleared on respawn and when going down.

**Client.** The inventory and the journal are screens of their own, not pause menu tabs
(`InventoryScreen`: slot grid and item details; `JournalScreen`: a notebook with tasks
and documents; both fed by `UIController` from the replicated state, with a shared header
`Components/ScreenTabs`). Only one is open at a time; L1 / R1 switch on a gamepad, I / J
on a keyboard. A document opened from the journal lies above it (overlay ZIndex) and
hands the gamepad selection back when closed. The inventory key I is bound above Roblox's
defaults (`Keybinds` `HighPriority`): the default camera binds I for zooming every time
its controller restarts (camera type changes), and would otherwise swallow the key. `InventoryController` adds the quick heal key and
its touch button (shown only when hurt, standing and carrying medicine) and the
inventory, heal and weapon tips. The HUD shows the use progress bar and the side quests
under the main objective.

## Save system (Phase 7)

**Format and rules** live in the pure module `Shared/Modules/SaveData` (unit tested):
defaults, migrations between format versions, cleaning every loaded or client-sent value
against the current content (`Data/Items`, `Config/Settings`, `Data/Quests`,
`Data/Checkpoints`), the checkpoint ranking, idempotent reward ids and the lock status.
Tuning is in `Config/Save`.

**DataService** (server) owns one record per player under `player_<UserId>`:
`{ Data = <SaveData>, Lock = { JobId, Time } }`, written only with `UpdateAsync`.

- **Load** (on `PlayerAdded`, guarded against a second load): migrate, sanitize, take the
  lock, write back, fire `DataService.Loaded(player, data, isNew)`, set
  `Player.DataLoaded`, send the settings (`SaveDataSync`). A lock held by another server
  is retried (`LockRetries` × `LockRetryDelay`) and taken over only when it is older than
  `LockTimeout`. Any failure kicks the player with a translated message instead of
  playing on with data that would be lost; stored data is never overwritten with
  defaults.
- **Save:** autosave every `AutosaveInterval`, a final save that releases the lock on
  `PlayerRemoving`, and on `BindToClose`. Each save writes only while the lock is still
  this server's; otherwise the profile is marked lost and never written again.
- **How services feed it.** Values that change rarely are pushed when they change:
  `InventoryService` writes the inventory, the equipped weapon and "starter items given"
  into the data on every change (`DataService.Update`). Values that change all the time
  are read just before each save by **collectors**: `FlashlightService` reads
  `Player.FlashlightBattery`, `StoryService` writes a pending story state. Collectors
  read from the Player, never from tables another service clears in `PlayerRemoving`
  (the order of `PlayerRemoving` handlers is not defined).
- **Settings:** the client sends all values a moment after the last change
  (`SaveSettings`, a flat table checked by `Guard.Table` and then per setting); the
  server keeps only valid ones.
- **Studio** uses an in-memory mock store with the same interface unless
  `Config/Save.StudioStore = "DataStore"`. `SessionState.SaveStore` tells the menu which
  store is active.

**Story progress** is saved at checkpoints (`Data/Checkpoints`, in story order).
`StoryService.ReachCheckpoint(id)` builds a snapshot – flags and counters
(`SessionService.GetFlags/GetCounters`), side quests and the event history
(`QuestService.ExportState`) – and stores it in the data of every player in the game
whose own checkpoint is not further (`SaveData.ApplySnapshot`), then saves. After a
`Live` checkpoint the snapshot is refreshed after every change (debounced) and before
every save. **Continue:** `LobbyService` passes the host's snapshot with `GameStarted`;
`StoryService` restores flags (`SessionService.RestoreFlags`) and quests
(`QuestService.RestoreState`, finished side quests are only marked, no effects or
rewards), removes story items the party has or handed over (`ItemUsed_<id>` flag), and
calls each chapter's `Resume(checkpointId)`.

**Rewards** with an id (`RewardItems = { Id, Items }`, side quests use `quest:<id>`) are
recorded with `DataService.MarkReward` before the items are given.

## Weather, vehicles and security cameras (Phase 8a)

**Weather.** `EnvironmentService` owns the weather cycle (`Config/Environment` Weather:
Clear, Mist, Fog, Rain, Storm, picked by weight and held for a random duration,
`WeatherMath`). It publishes `Workspace.Weather`, and during a storm the latest strike as
`LightningPosition` + `LightningAt` (server time, near a random player). Clients blend fog
and dimming between states and draw rain, flash and thunder themselves; nothing else is
sent. Guards read `EnvironmentService.GetWeatherFactor("Sight" | "Hearing")`, blended the
same way, and `Perception` scales sight range and noise radii with it. Studio:
`Debug.ForceWeather` locks one state.

**Vehicles.** `VehicleService` spawns the vehicles of `WorldLayout.Vehicles`
(`Builder/Vehicles`: chassis, welded massless body, `VehicleSeat` + `Seat`s, four wheels
on motor hinges, servo-steered front knuckles, collision group `Vehicles`). Entering is an
interaction (prompt on the model) that seats the player server-side; jumping gets you out
and the server places you beside the vehicle. The driver's client becomes network owner
of the whole assembly and sets the hinges from `VehicleSeat.ThrottleFloat/SteerFloat`
(`VehicleMath`), so driving has no input lag. The server stays authoritative where it
matters: it checks the speed against the type's maximum and takes ownership back for a
moment when it is exceeded, puts the parking brake on empty vehicles, rights flipped ones,
respawns vehicles that fell or were left far away, ejects players who may not ride
(downed, cutscene, not playing), turns headlights on at night and makes engine noise for
the guards (`CombatService.MakeNoise`). Movement modes, attacks and fall damage are off
while seated.

**Security cameras.** `Layout/ResearchSite` builds one model per
`WorldLayout.ResearchSite.Cameras` entry (tag `SecurityCamera`, sweep attributes, pivot at
the turning point). `SecurityCameraService` looks with every camera a few times a second:
direction from `SecurityCameraMath.Yaw(serverTime)`, sight from `Perception` (with
`Config/Security` Vision), a line-of-sight ray. Awareness rises and decays like a guard's;
the state (`CameraState`: Off, Scan, Suspicious, Alarm) drives the lamp colour on the
clients. An alarm calls `EnemyService.AlertGroup`: calm guards of the `research` group
nearby investigate the spot. Clients turn the heads with the same formula and the same
server time, so no positions are streamed. Cameras only run while their guard group is
active; `StoryService` activates `research` when the game starts.

## Traffic and pedestrians (Phase 8b)

**Traffic.** `Data/TrafficRoutes` builds closed loops from `WorldLayout` (Main Street and
Route 9 with U-turns before the barricades; Maple Street, Main Street, Pine Street round
its turning circle and back), each point with the speed limit of the segment that ends
there, plus stop signs and a give-way point. `TrafficService` keeps a few logical cars
(number by hour, `Config/Traffic` Density). Five times a second each car looks ahead along
its route (`TrafficMath.DistanceAhead`) for players, vehicles, pedestrians, NPCs, enemies
and other traffic (oncoming cars ignored, crossing and same-way cars counted), for slower
limits (`AllowedSpeed`) and for its stops, and picks a plan (`TrafficMath.Choose`: from
server time T0, distance S0 and speed V0, constant acceleration A until VEnd). A plan is
published as the model attribute `TrafficPlan` only when it really differs
(`TrafficMath.Differs`), a few times a second at most while braking, otherwise seldom.
Clients evaluate the plan with `workspace:GetServerTimeNow()` every frame and move the
model locally (`TrafficController`), like the security camera heads: no positions are
streamed. The car models are `Persistent` and stand at a depot below the map on the
server, so the server never overwrites what the clients draw. Junctions: at a stop sign
the car stands for `StopTime` and goes when no other car is in or heading into the
junction; at the give-way point it only stops while the junction is busy. Cars that block
each other in a circle are untangled after `DeadlockSeconds`. Cars appear and vanish only
`SpawnMinDistance` from every player.

**Pedestrians.** `Data/Walkways` is a `WalkGraph` along the middle of every sidewalk, joined
at the corners and by the crosswalks; `Spots` are the nodes on the sidewalks.
`PedestrianService` builds R15 figures with random colours (`RigBuilder`), walks them with
`Humanoid:MoveTo` from spot to spot (shortest path, `WalkGraph.Path`), lets them stand for
a few seconds and walks on; stuck ones wait and turn away, or are moved on when nobody is
near. They appear and leave only out of sight; at night few are out and they carry a
flashlight. Each has a "Sprechen" prompt (`Interactions/Chat`): the person stops, faces
the player and sets `BarkKey` + `BarkAt`; every client shows the line in its own language
(`PedestrianController`, a BillboardGui in the PlayerGui). Traffic stops for them.

## Localization

- `Shared/Localization/de.luau` is the primary table and contains every key; `en.luau`
  mirrors it. Missing English text falls back to German; an unknown key shows as written.
- Keys are lower-case dotted identifiers (`doc.ethan_note.body`). Placeholders are
  `{name}`; a parameter that is itself a key is translated too (an item name inside a
  notification).
- `Localization.Bind(label, key, params)` keeps a label translated when the language
  changes; `Button` and `Bar` bind automatically when given a key.
- The Language setting (Deutsch, English, Automatisch = Roblox locale) is applied on the
  client only.
- `tools/luau_check.py` fails on a key that is used but missing, on keys that differ
  between the languages and on mismatched placeholders.

## World generation

`World/WorldBuilder.Build()` builds the blockout from the layout modules:

1. Terrain comes first: grass base, forest floor, logging road, mounds and edge hills.
   `TerrainBuilder` records mounds analytically, so trees are placed on the surface
   without raycasts.
2. Parts are built into an **unparented** folder, which is parented to Workspace once at
   the end. That gives one replication burst, and tag signals fire only when the world is
   complete.
3. Each area has its own seeded `Random` stream. The same world appears on every server,
   and editing one area does not reshuffle the others.
4. The east land (Phase 8a: Route 9, `Layout/Industrial`, `Layout/ResearchSite`) is
   added after the forest without changing it: the forest skips its east edge hills
   where the east land opens (drawing the same random numbers), `Industrial.Terrain`
   flattens forest hills out of the built areas and `Industrial.Build` removes forest
   trees standing in them. The town's invisible east wall has an opening there; the east
   land has its own walls (`WorldLayout.EastBounds`).
5. Phase 8b adds Pine Street with the school and the hospital (`Layout/PineStreet`) and
   the forest locations Cedar Lake and the abandoned camp (`Layout/ForestLocations`) the
   same way: the forest keeps every random draw, but builds no hill where a location is
   (`WorldLayout.ForestKeepClear`, the hill is drawn and skipped) and the location
   modules remove the trees inside their shapes afterwards. `TerrainBuilder.Lake` carves
   the lake as stepped discs of water over a mud bed.
6. Phase 9a adds Arthur's workshop (`Layout/Workshop`), the Gazette interior
   (`Layout/Downtown`) and the vent compound on the ridge (`Layout/RidgeSite`). The ridge
   site keeps the edge hills (it is not in `ForestKeepClear`) and is cut into them instead:
   `TerrainBuilder.Cut` removes the terrain above a level rectangle and, around it, a
   stepped slope (every `rise` studs up the cut is `run` studs wider), so its sides are
   slopes, not cliffs. Like `Flatten`, a cut does not change the analytic ground height;
   `TerrainBuilder.CutSurface` gives the highest the ground can be near the cut, and
   `RidgeSite` removes the trees that would stand on cut ground.

Builders are layered:

- `Primitives` provides parts with performance defaults: anchored, `CanTouch` off, and
  decorative parts with no collision, queries or shadows.
- `Wall` cuts openings out of walls with tested maths.
- `Structures` builds solid or enterable buildings.
- `Props`, `Nature` and `Interactive` add furniture, vegetation and tagged interactables.
- `Layout` modules describe places.

`WorldLayout` holds the anchor coordinates that both the builder and `Zones` use, so a
moved building keeps its zone.

This is a **blockout**: real meshes replace primitives over time (ASSETS.md). The bake
workflow in SETUP.md lets designers move to hand-built geometry without code changes.

## Client presentation

| Controller | Responsibility |
| --- | --- |
| `SettingsController` | Validated live settings and a `Changed` signal |
| `InputController` | Named actions via ContextActionService: keyboard, gamepad and touch buttons; gameplay input is suspended while anything blocks "Gameplay" in `ClientState` |
| `CameraController` | Wraps the default camera (keeps its input, occlusion and zoom). Adds first / third person, shoulder offset, crouch, FOV, bobbing, shake and first-person body visibility. Render order: Camera−1 undo, Camera default, Camera+1 effects, Camera+2 flashlight aim |
| `MovementController` | Sprint and crouch with prediction and server reconciliation; jump reporting |
| `FlashlightController` | Local aim, throttled look reports, remote beam smoothing, low-battery flicker |
| `InteractionController` | Custom prompt UI and touch / click forwarding |
| `EnvironmentController` | Lighting from the clock and weather (fog and dimming blended between weather states), zone fog, night, flicker and blink lights |
| `WeatherController` | Rain particles around the camera (stopped by roofs and interiors), rain loop, lightning flash and thunder delayed by distance (Phase 8a) |
| `AudioController` | One-shots, zone ambience crossfades, volumes (asset IDs pending) |
| `UIController` | ScreenGuis, HUD wiring (objective from the quest state), notifications, document reader, inventory and journal screens, pause menu, downed and death screens, modal handling |
| `CinematicController` | Story cutscenes and the menu camera flight, letterbox, fades, captions, chapter cards, hold-to-skip vote |
| `MenuController` | Main menu and lobby: party list, ready / start, late-join recap and Join |
| `DialogueController` | Conversation panel, continue and choice input, vote display |
| `TutorialController` | One-time contextual tips, adapted to the input device |
| `CombatController` | Attack, block and dodge input, the local dodge dash, placeholder poses for every fighter, combat touch buttons near enemies, combat tips |
| `EnemyController` | "?" / "!" markers, names and health bars above enemies |
| `VehicleController` | While seated: drives the wheels of the vehicle this client owns, vehicle camera, speedometer, horn, engine loops, tips; blocks prompts and combat input (Phase 8a) |
| `SecurityCameraController` | Turns the security camera heads from the server time and colours their lamps (Phase 8a) |

`ClientState` decides what is allowed on the client. Each system sets a *reason* with the
kinds it blocks (`Gameplay`, `Movement`, `Prompts`, `Cursor`, `Hud`): `Menu`, `Cutscene`,
`Dialogue`, modal windows and `Downed` (prompts only). Controllers ask `ClientState.IsBlocked(kind)` instead of
knowing about each other.

## Conventions

- **Names:** Services are `*Service` (server), controllers are `*Controller` (client).
  Attribute and tag names come from `Shared/Constants`, never string literals.
- **Texts:** never write player-visible text in code or data: add a key to `de.luau` and
  `en.luau`. Proper names (Pine Hardware, Millie's Diner) may stay literal.
- **Threads:** cancel only threads whose `coroutine.status` is `"suspended"`. A signal
  can resume a waiting thread from inside the thread you would cancel.
- **Config values** are named with units in comments (studs, seconds, studs/s).
- **Files:** `*.server.luau` is a Script, `*.client.luau` a LocalScript, `*.luau` a ModuleScript.
- **Statements:** never start a statement with `(`. Luau may read it as a call on the
  previous line; the checker enforces this.
- **Tests:** a spec is `tests/<Name>.spec.luau` returning `function(t)`
  (`t.describe`, `t.it`, `t.expect`). Test names and the messages in the Output window
  are German, like the game; `describe` may use a module name (`Guard.Number`).
