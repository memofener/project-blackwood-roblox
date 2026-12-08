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
partly tested in Studio: single player, Chapter 1 steps 1 to 7 work. Multiplayer, phone
and gamepad are not tested yet.

| Scope from the brief | State |
| --- | --- |
| Main menu | 🟡 Menu over a camera flight, party list, host start, ready countdown, settings, late-join recap and Join. "Continue" waits for saves (Phase 7) |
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

1. Run docs/TESTING.md in Studio, single player and 2–4 clients.
2. Fix what the playtest finds; review the cutscene shots.
3. Tune speeds, stamina, fog and light levels by eye.
4. Then mark these phases ✅.

## Phase 5 – Combat and enemies — 🟡

Code complete, **not tested in Studio**. Unarmed player combat (weapons and items come
with the inventory in Phase 6).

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

**To finish Phase 5:** run the Phase 5 parts of TESTING.md (single player and Local
Server), tune `Config/Combat` and `Data/Enemies`, and fix what the playtest finds.

## Phase 6 – Inventory and quests ⬜

- Per-player inventory: capacity, categories, protected quest items, item use.
- Medical supplies; the flashlight and batteries move into the inventory.
- Full QuestService: side quests next to the main quest, rewards. (v1 with multi-step
  party objectives and the journal list exists since Phase 4.)
- More dialogue features on the Phase 4 system: conditions on inventory, side missions.

## Phase 7 – Save system ⬜

DataService as designed in MULTIPLAYER.md:

- Per-player keys, session locking, versioning and migrations, retries.
- Autosave, plus saving on `PlayerRemoving` and `BindToClose`.
- A Studio mock store.
- Settings and keybinds persisted.

## Phase 8 – Expansion ⬜

- Industrial District, more forest locations, Blackwood Research Site (checkpoints,
  cameras, patrols), Underground Facility.
- Hospital and school exteriors.
- Pedestrians and traffic where appropriate.
- Vehicle system: drive, brake, steer, enter and exit, camera.
- Rain and thunderstorms.

## Phase 9 – Remaining story ⬜

Chapters 2–6:

- *The First Clue*
- *The Forest*
- *ECHO*
- *Betrayal*
- *The Truth*

Also cutscenes, plot twists, party decisions and multiple endings (STORY_BIBLE.md).

## Phase 10 – Polish and release ⬜

- Mesh and art pass.
- Animations, audio pass.
- Performance profiling on low-end PC and mobile.
- Balancing, accessibility, save-system soak tests, QA, release.
