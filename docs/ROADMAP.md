# Roadmap

The ten phases from the project brief, with multiplayer treated as core in every phase.
Status: ✅ done (code complete, tested), 🟡 code complete but **not yet tested in Studio**,
⬜ not started.

## Milestone 1: Phases 1–3 foundation slice — 🟡

The first milestone was scoped as "foundation + first playable", which overlaps the
first three phases:

| Phase | Scope from the brief | State |
| --- | --- | --- |
| 1. Project foundation | Environment inspection, project setup, folder structure, shared config, player controller, camera switching, basic UI, Studio sync | 🟡 All code done. Rojo sync is configured but has not been exercised (no Studio or Rojo in the build environment) |
| 2. First playable area | Downtown section, player's house, streets, small forest, basic buildings, lighting, atmosphere, environmental sounds | 🟡 Blockout done (primitive geometry). Environmental sounds wired, but **no audio assets** yet |
| 3. Player gameplay | Movement, sprint, crouch, camera switching, flashlight, health, stamina, basic interaction | 🟡 Done. Missing crouch and interaction **animations** (assets) |

## Phase 4 – Story introduction — 🟡

Chapter 1, *The Disappearance*, as a complete playable introduction. Code complete and
tested in Studio by the user: single player (Chapter 1 steps 1 to 7), multiplayer
(Local Server) and gamepad work. **Phone is not tested yet**.

| Scope from the brief | State |
| --- | --- |
| Main menu | 🟡 Menu over a camera flight, party list, host start, ready countdown, settings, late-join recap and Join. "Continue" and "New game" came with the save system (Phase 7) |
| Introductory cinematic | 🟡 34 s intro, synced for all players from the server's start time, skip by vote of all players. Camera shots unreviewed (BUGS B-009) |
| Ethan's disappearance | 🟡 Note → lookout → Ethan's phone + ranger log → signal event → stranger |
| Arthur's introduction | 🟡 Arthur walks up the logging road; party conversation with votes, name reveal, trust and flags; ending cutscene |
| Tutorial dialogue | 🟡 Contextual tips for every input device; Arthur's advice triggers the crouch tip |
| First quest | 🟡 *Wo ist Ethan?* [Where's Ethan?] on QuestService v1, then free roam until Chapter 2 |

Pulled forward to make this possible:

- From Phase 6: NPC framework, dialogue system with party votes, QuestService v1, the
  journal's objective list.
- Not in the brief's phase list but required by the user: German-first localization with
  English as the second language.

**To finish Milestone 1 and Phase 4:**

1. Test on a phone (Studio device emulation, then a real device).
2. Review the cutscene shots (BUGS B-009).
3. Tune speeds, stamina, fog and light levels by eye.
4. Then mark these phases ✅.

## Phase 5 – Combat and enemies — 🟡

Code complete and tested in Studio by the user: single player, multiplayer and gamepad
worked. **Phone is not tested yet**, and the numbers in `Config/Combat` and
`Data/Enemies` are still untuned. Weapons came with the inventory in Phase 6.

| Scope from the brief | State |
| --- | --- |
| Server-authoritative melee: light and heavy attacks, block, dodge, cooldowns, hit validation | 🟡 `CombatService` with `CombatMath`: stamina costs, windup / recovery, cone and line-of-sight checks on the server, clamped client aim, frontal block with stamina and block break, dodge with invulnerability, stagger |
| EnemyService AI state machine (idle, patrol, investigate, alert, chase, attack, search, return, dead) | 🟡 `EnemyBrain` (pure, unit tested) driven by `EnemyService` with pathfinding, stuck handling and a leash |
| Controlled update rate | 🟡 20 Hz loop, a think every 0.2 s per guard, once a second for calm guards far from players, paused during cutscenes and party conversations |
| Hearing reduced by crouching | 🟡 `Perception`: footsteps by movement state; sight also shrinks at night and when crouching, and grows with a lit flashlight or floodlights |
| Multi-target selection | 🟡 `ThreatSelector`: distance, visibility, damage dealt, hysteresis |
| Security guards first | 🟡 Three Northfield guards at the new site **SCHACHT 2** (*Shaft 2*) by the lookout, active after Chapter 1 |
| Downed and revive, party death and respawn rules | 🟡 `HealthService` + `DownedRules`: downed only when someone can help, 40 s bleed-out, hold-to-revive, party wipe resets the guards |
| Shared enemy health | 🟡 One `Health` attribute per guard; markers and health bars for everyone |

Placeholders: combat poses are code-driven, not animations (BUGS B-018); all combat
sounds are empty slots.

**To finish Phase 5:** test the combat touch buttons on a phone (BUGS B-022), tune
`Config/Combat` and `Data/Enemies` by feel.

## Phase 6 – Inventory and quests — 🟡

Code complete, **not tested in Studio**. Only the static checker
(`tools/luau_check.py`) has run; the new unit tests (`InventoryModel.spec`,
`QuestLogic.spec`, new `DataConsistency` cases) have not been run yet.

| Scope from the brief | State |
| --- | --- |
| Per-player inventory: capacity, categories, protected quest items | 🟡 `InventoryService` + `InventoryModel` (pure, unit tested): 8 slots, stacks per item, five categories, flashlight not droppable, party story items in no one's slots |
| Item use | 🟡 Timed use on the server with a progress bar, slowed walking, cancelled by damage, being downed or dying; quick heal key (H / Y / touch button) |
| Medical supplies | 🟡 Bandage (+25, 2.5 s) and first aid kit (+60, 4.5 s), placed in the house, the ranger cabin, the Corner Mart and the site office |
| Flashlight and batteries in the inventory | 🟡 The flashlight is a starter item; batteries are stackable items, used from the inventory or loaded automatically when the light is empty and F is pressed |
| Melee weapons | 🟡 Crowbar: equip / unequip, ×1.6 damage, +1 stud range, own hit sound slot, shown in the hand; also pries open locked doors with `KeyItem = "crowbar"` |
| Dropping items | 🟡 Dropped items lie in the world for anyone to pick up, then disappear after 10 minutes |
| Full QuestService: side quests next to the main quest, rewards | 🟡 One main track plus any number of side tracks; side quests start by trigger event, dialogue effect or code; rewards go to every player in the game, leftovers are dropped at their feet |
| Side missions | 🟡 *Millies Lieferung* [Millie's Delivery] (crate from the gas station, started in Millie's dialogue) and *Das Büro an Schacht 2* [The Shaft 2 Office] (Northfield site office, pried open with the crowbar, night-shift roster document) |
| Dialogue conditions on inventory and side missions | 🟡 `Item`, `NoItem`, `QuestActive`, `QuestDone`, `QuestNotStarted`; effects `GiveItem`, `TakeItem`, `StartQuest`, `RewardItems` |
| Inventory screen | 🟡 A screen of its own (I / D-pad left / touch button): slot grid with one tile per stack, item details with Use / Equip / Drop, party items, weapon line. Opening it works with a gamepad (user's test); the I key fix is untested |
| Journal and HUD | 🟡 The journal is a screen of its own too (J, L1 / R1 from the inventory, touch button): a notebook with tasks and side quests (running and finished) and the documents. Side quests also appear under the main objective on the HUD |

Placeholders: no bandaging or item animations; the crowbar, bandage, kit and crate are
primitive parts; the new sound slots are empty; items have no icons. Phase 7 saves the
inventory between sessions.

**To finish Phase 6:** run the Phase 6 parts of TESTING.md (single player and Local
Server), run the unit tests, and fix what the playtest finds.

## Phase 7 – Save system — 🟡

Code complete, **not tested in Studio**. Only the static checker
(`tools/luau_check.py`) has run; the new unit tests (`SaveData.spec`, new `Guard` and
`DataConsistency` cases) have not been run yet. The real DataStore has never been used;
in Studio the game uses an in-memory mock store by default.

| Scope | State |
| --- | --- |
| DataService: per-player keys, session locking, versioning and migrations, retries | 🟡 One key per player written only with `UpdateAsync`; the lock records the server and is taken over only after 10 minutes without a refresh; old formats are migrated, data from a newer game version is never touched; every call retries with exponential backoff |
| Autosave, `PlayerRemoving`, `BindToClose` | 🟡 Every 2 minutes, on leaving (releases the lock) and on shutdown; a rejoin on the same server waits for the previous final save |
| Load failures | 🟡 Never overwritten with defaults: the player is kicked with a message in their language (DataStore down, lock still held, newer version, unreadable data) |
| Studio mock store | 🟡 `Config/Save.StudioStore = "Mock"` (default) or `"DataStore"`; the menu tells testers when nothing is kept |
| Saved per player | 🟡 Settings (language!), inventory, equipped weapon, flashlight charge, whether the starter items were given, rewards received, story progress, play statistics |
| Idempotent rewards | 🟡 Side quest rewards have an id (`quest:<id>`) recorded in the player's data before the items are given; a player gets each reward once |
| Story progress | 🟡 Checkpoints (`Data/Checkpoints`): the end of Chapter 1 is the first. The party's flags, counters, side quests and event history are saved into every player's data (unless they are further along); in free play after a checkpoint they keep being saved as they change |
| "Continue" and "New game" | 🟡 The party starts from the host's save: Continue skips the intro and puts the world back (padlock broken, guards active, collected story items gone, free roam); New game (with a confirming second click) resets the host's story, items and rewards |
| Keybinds | ⬜ Not saved: there is no rebinding menu yet, so nothing can change them. They get saved together with that menu |

Limits (see BUGS B-029 to B-032): progress inside a chapter is not saved (the chapter
restarts; items and rewards are kept), doors opened before a save are closed again
after Continue, and the language arrives a moment after joining (German first).

**To finish Phase 7:** run the Phase 7 part of TESTING.md with the mock store, then once
with the real DataStore in a published place (two servers for the lock).

## Phase 8 – Expansion

Split in two parts. The Underground Facility moves to Phase 9: it is Chapter 4's level
and needs that chapter's story to make sense.

### Phase 8a – Weather, vehicles, industrial district, Blackwood Research — 🟡

Code complete, **not tested in Studio**. Only the static checker (`tools/luau_check.py`)
has run; the new unit tests (`WeatherMath.spec`, `VehicleMath.spec`,
`SecurityCameraMath.spec`, new `Perception`, `DataConsistency` and `ZoneQuery` cases)
have not been run yet. Version 0.6.0.

| Scope from the brief | State |
| --- | --- |
| Rain and thunderstorms | 🟡 Two new weather states (Rain, Storm) in the server's weather cycle; rain particles around the camera that stop under roofs and indoors, a rain sound loop, lightning flashes and thunder delayed by distance. Weather dims the light, and guards see and hear less in rain (Sight/Hearing factors). Rain texture and all sounds are placeholders (ASSETS.md). Settings: rain effects and lightning flashes can be switched off |
| Vehicle system: drive, brake, steer, enter and exit, camera | 🟡 Drivable pickup (4 seats) at three places; physical wheels with motors and steering, the driver's client drives (network owner), the server checks speed, handbrakes empty vehicles, rights flipped ones, respawns lost or abandoned ones; horn, headlights at night, speedometer, vehicle camera with speed FOV; engine noise alerts guards. **Motor and steering direction are untested assumptions** (`Config/Vehicles` DriveSign/SteerSign, BUGS B-034) |
| Industrial District | 🟡 Route 9 continues Main Street east: old sawmill (hall, office, log piles, burner), fenced substation, two warehouses, rail siding with freight cars and a signal box, scattered forest, the closed road at the washed-out bridge. Every building is locked and explains itself |
| Blackwood Research Site (checkpoints, cameras, patrols) | 🟡 Fenced campus (fence cannot be climbed), gate checkpoint with booth, barrier and a gate guard, two perimeter patrols, five sweeping security cameras that raise an alarm and send the guards; main building, Lab B, car park, radio mast, floodlights. Outside only: the interior is Phase 9 (Chapter 4) |

**To finish Phase 8a:** run the Phase 8a part of TESTING.md (Studio, Local Server with
2 players, gamepad), especially the vehicle directions, and run the unit tests.

### Phase 8b – More town and forest — ✅

Code complete and tested in Studio by the user, who reported that everything works
("alles läuft wie butter"). Version 0.7.0.

| Scope from the brief | State |
| --- | --- |
| Hospital and school exteriors | ✅ Pine Street (new dead-end street south of Main Street with a turning circle, sidewalks, crosswalks, stop sign, street lights). Blackwood High School: main building with portico, gym, football field with bleachers, scoreboard and light masts, flagpole, letter board, parking with two school buses. Northfield County Hospital: main block with rooftop letters, helipad and blinking beacon, main entrance canopy, emergency department with ambulance bay and ambulance, staff parking, service yard with generator. All doors locked and explained |
| More forest locations | ✅ Cedar Lake: gravel road from Main Street with a gate, trailhead (kiosk with map and Clara's missing poster, vault toilet, bear bin, register), trail with markers, terrain lake of two basins, dock with rowboat, campsite. The abandoned camp: a locked trailer, lean-to, radio mast, clothes line, trip line, reached by a faint flagged path from the logging road (Dawes' hideout, Chapter 3). New zones with location cards for Pine Street, the school, the hospital, Cedar Lake and the camp; the forest keeps every tree and hill elsewhere |
| Pedestrians and traffic where appropriate | ✅ Traffic: up to 6 cars by time of day on two loops (Main Street + Route 9; Maple, Main and Pine Street), right-hand traffic, speed limits, stop signs, a give-way left turn, stopping for players, vehicles, pedestrians and each other, headlights at night, server-decided and client-drawn. Pedestrians: up to 7 townspeople by time of day on the sidewalks and crosswalks, idle stops, talk to them for a line (10 lines, German and English), flashlights at night. Both only while the game runs and only appear out of sight |

Not in 8b: the Underground Facility (Phase 9). Interiors of the new buildings come with
the chapters that need them.

## Phase 9 – Remaining story

Split in three parts, one or two chapters each:

| Part | Chapters | Status |
| --- | --- | --- |
| 9a | 2 *Der erste Hinweis* [The First Clue], 3 *Der Wald* [The Forest] | 🟡 |
| 9b | 4 *ECHO*: the Underground Facility (moved here from Phase 8) and the inside of the Blackwood Research main building | ⬜ |
| 9c | 5 *Verrat* [Betrayal], 6 *Die Wahrheit* [The Truth], the endings | ⬜ |

Also cutscenes, plot twists, party decisions and multiple endings (STORY_BIBLE.md).

### Phase 9a – Chapters 2 and 3 — 🟡

Nothing in 9a has run in Studio yet. Only the static checker ran (0 errors).

| Item | Status |
| --- | --- |
| The night after Chapter 1 | 🟡 A main quest instead of free roam: go home and sleep. A story trigger on the living-room couch starts a party vote (narration without an NPC). Chapter 2 starts when the party sleeps |
| Arthur's workshop | 🟡 *Blackwell Radio & TV* at the west end of Main Street (south side), enterable: shop at the front, workshop at the back (bench with oscilloscope, tape deck, the photo frame), back door, yard with an antenna mast (blinking beacon, guy wires), old pickup. Locked until Chapter 2 |
| The Gazette | 🟡 Now enterable: newsroom with Dana's desk, archive behind a door Dana unlocks (two readable documents), upper floor as a shell. Officer Cole's patrol car at the police department |
| Chapter 2 script | 🟡 Morning cutscene with a chapter card; the party brings Ethan's phone to Arthur; a short cutscene restores the recording (scope lights up, interference); Arthur sends the party into town; Dana, Officer Cole and Laura Miller (three new NPCs, party conversations with choices and flags); back to Arthur; ending cutscene (Arthur and the photo; Arthur drives the party to the logging road at night). Three checkpoints |
| The vent compound on the ridge | 🟡 A new Northfield site north-east of the lookout, cut into the edge hills with stepped terrain cuts (`TerrainBuilder.Cut`): fence with a chained gate, gatehouse with the intake log, lift house with a roller door in an alcove, roof stacks with beacons and smoke, floodlights, yard props, a fallen tree that tore a gap into the east fence, survey stakes from the lookout. Two guards (group `ridge`, active from Chapter 3) |
| Chapter 3 script | 🟡 Find Dawes' camp; Dawes steps out (new NPC, name revealed in the conversation, notebook); follow the survey line; a scripted scene: a man in pyjamas walks past the party, the gate and the roller door open for him and close behind him; sneak in for the intake log; Arthur waits at the lookout; ending cutscene; free roam until Chapter 4. Two checkpoints |
| Story texts | 🟡 9 conversations, 6 documents, cutscene and quest texts in German and English |
| Studio test shortcuts | 🟡 `Debug.StartAtCheckpoint` (start at any checkpoint with the flags a party has there), `Debug.SpawnAtRidge` |
| Tests | 🟡 `TerrainCut` (new), new cases in `DataConsistency` and `ZoneQuery`; written, never run |

Placeholders in 9a: the photo in Arthur's frame is a coloured plane, and the three new
sounds (`RestoredSignal`, `TinCans`, `GateMotor`) and the compound's ambience have no
sound ids yet (ASSETS.md). The lift house is an alcove behind the roller door; the shaft
itself comes with Chapter 4.

## Phase 10 – Polish and release ⬜

- Mesh and art pass.
- Animations, audio pass.
- Performance profiling on low-end PC and mobile.
- Balancing, accessibility, save-system soak tests, QA, release.
