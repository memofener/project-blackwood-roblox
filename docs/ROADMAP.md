# Roadmap

The ten phases from the project brief, with multiplayer treated as core in every phase.
Status: ✅ done (code complete, tested), 🟡 code complete but **not yet tested in Studio**,
⬜ not started.

## Milestone 1 (current): Phases 1–3 foundation slice — 🟡

The first milestone was scoped as "foundation + first playable", which overlaps the
first three phases:

| Phase | Scope from the brief | State |
| --- | --- | --- |
| 1. Project foundation | Environment inspection, project setup, folder structure, shared config, player controller, camera switching, basic UI, Studio sync | 🟡 All code done. Rojo sync is configured but has not been exercised (no Studio or Rojo in the build environment) |
| 2. First playable area | Downtown section, player's house, streets, small forest, basic buildings, lighting, atmosphere, environmental sounds | 🟡 Blockout done (primitive geometry). Environmental sounds wired, but **no audio assets** yet |
| 3. Player gameplay | Movement, sprint, crouch, camera switching, flashlight, health, stamina, basic interaction | 🟡 Done. Missing crouch and interaction **animations** (assets) |

**To finish Milestone 1:**

1. Run docs/TESTING.md in Studio, single player and 2–4 clients.
2. Fix what the playtest finds.
3. Tune speeds, stamina, fog and light levels by eye.
4. Then mark these phases ✅.

## Phase 4 – Story introduction ⬜

Chapter 1, *The Disappearance*, as a complete playable introduction.

- Main menu: party lobby state on the server; "Continue" once saves exist.
- Introductory cinematic: synchronised server-driven cutscene system with a late-join
  recap card.
- Investigation at the lookout: Ethan's phone, his recording, the first signal.
- Arthur Blackwell's introduction. Requires the NPC and dialogue system, which is pulled
  forward from Phase 6. Arthur teaches the controls.
- First quest *Find Ethan* on a first version of the party-aware QuestService, replacing
  the minimal objective rules.

## Phase 5 – Combat and enemies ⬜

- Server-authoritative melee: light and heavy attacks, block, dodge, cooldowns and
  hit validation.
- EnemyService with an AI state machine: idle, patrol, investigate, alert, chase, attack,
  search, return, dead. Uses a controlled update rate, hearing that crouching reduces,
  and multi-target selection.
- Security guards first.
- Downed and revive state, death and respawn rules for parties, and shared enemy health.

## Phase 6 – Inventory and quests ⬜

- Per-player inventory: capacity, categories, protected quest items, item use.
- Medical supplies; the flashlight and batteries move into the inventory.
- Full QuestService: main and side quests, multi-step objectives, rewards, journal UI.
- Dialogue trees with choices and party dialogue voting. Side missions.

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
