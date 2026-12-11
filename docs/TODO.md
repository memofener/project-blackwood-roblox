# TODO

## Now: playtest Phases 6 and 7

- [ ] Phase 7 playtest (TESTING.md "Spielstände"):
  - [ ] Unit tests: all 17 test files pass (new: `SaveData`, more `Guard` and
        `DataConsistency` cases).
  - [ ] Mock store: loading note, checkpoint message, settings without dropped messages.
  - [ ] Real DataStore (published place, API access, `StudioStore = "DataStore"`):
        language, inventory, equipped crowbar, battery, starter items only once.
  - [ ] Continue after Chapter 1: world restored, phone in the inventory and journal,
        Millie's delivery stays done, crate gone.
  - [ ] New game (two clicks), a reward not given twice, load failure kicks without
        overwriting.
  - [ ] Local Server: host continues, members keep their own items, late join in free
        roam gets the party's state, New game resets only the host.
  - [ ] Published game, two servers: switching servers with the lock (B-032).

- [ ] Phase 6 playtest (TESTING.md "Inventar, Gegenstände und Nebenaufgaben" and
      "Inventar und Nebenaufgaben in der Gruppe"):
  - [ ] Unit tests: all 16 test files pass (new: `InventoryModel`, `QuestLogic`, more
        `DataConsistency` cases).
  - [x] Inventory opens with the gamepad (user's test).
  - [ ] Inventory screen with I (fix for the camera's zoom key), slot grid, Use / Equip /
        Drop, party items (B-028 on phone and gamepad).
  - [ ] Journal screen: J, L1 / R1, touch button, documents open above it and return.
  - [ ] Healing with H / Y and the touch button; interruption by damage.
  - [ ] Loading batteries with F when the light is empty.
  - [ ] Crowbar: in the hand, damage, prying the site office open.
  - [ ] Both side quests, their rewards, the journal and the HUD; Millie's crate in
        both orders.
  - [ ] Dropped items in awkward places (B-026).
  - [ ] Two clients: party items, shared side quests, rewards for everyone, late join.
- [ ] Tune `Config/Inventory` (slots, use speed) and `Data/Items` (heal amounts, use
      times, crowbar damage) by feel.

## Still open from earlier phases

- [x] Chapter 1 in single player (steps 1 to 7), world, flashlight, unit tests (83/83).
- [x] Phase 5 combat and guards, multiplayer (Local Server) and gamepad (user's test).
- [ ] Phone (Studio device emulation): touch buttons for combat (B-022), inventory and
      healing, all layouts in German (B-014).
- [ ] Install the toolchain (`rokit install`), build, and open in Studio (SETUP.md).
- [ ] Run `selene src tests` and `stylua --check src tests`, and fix findings.
- [ ] Review and adjust the cutscene shots (menu, intro, chapter 1 ending) (B-009).
- [ ] Check NPC rigs and animations (B-010); Arthur's walk up the logging road.
- [ ] Tuning pass in Studio:
  - [ ] Night brightness and fog density (navigable, not pitch black).
  - [ ] Flashlight range and angle.
  - [ ] Walk, sprint and crouch speeds; stamina drain and regen.
  - [ ] Camera shoulder offset; bobbing amplitude.
  - [ ] Dialogue reading times and the signal event's pacing.
  - [ ] Guards: vision and hearing (`Data/Enemies`), punch / block / dodge timing
        (`Config/Combat`); watch for stuck guards with `Debug.TraceEnemies` (B-019).
- [ ] Check part count and frame time in the forest (MicroProfiler). Reduce the tree grid
      density or switch trees to meshes if needed.
- [ ] Verify StreamingEnabled behaviour: walk to the lookout and back. Lights, prompts
      and doors must work after streaming in again. Menu streaming without a character
      (B-015).
- [ ] Choose and verify audio assets (ASSETS.md) and fill in `Config/Audio`, especially
      the signal event.
- [ ] Clothing, faces and hair for Arthur and Millie (ASSETS.md).

## Phase 7 follow-ups

- [x] DataService: per-player keys, session locking, versioning and migrations, retries
      with backoff, autosave, `PlayerRemoving` and `BindToClose`, a Studio mock store
      (code complete, untested).
- [x] Save the inventory (B-027), the equipped weapon, battery charge and settings
      (language!). Idempotent rewards. "Continue" and "New game" in the main menu.
- [ ] Save keybinds together with the rebinding menu (nothing can change them yet).
- [ ] A catch-up summary for party members who are behind the host's checkpoint.
- [ ] Save opened doors if Continue confuses players (B-030).
- [ ] More checkpoints once Chapters 2 to 6 exist (B-029).

## Phase 8a follow-ups (weather, vehicles, industrial district, Blackwood Research)

- [x] Rain and thunderstorms, weather affects guards (code complete, untested).
- [x] Drivable pickup with seats, camera, horn, headlights, supervision (untested).
- [x] Route 9, industrial district, Blackwood Research outside with checkpoint, patrols
      and security cameras (untested).
- [ ] Studio test of everything above (TESTING.md, Phase 8a). Fix the vehicle's
      DriveSign/SteerSign if it drives or steers the wrong way (B-034).
- [ ] Rain texture, thunder, rain, engine, horn, door, camera beep and siren sounds
      (ASSETS.md).
- [ ] Vehicle mesh and suspension (B-035).
- [ ] Interiors for the sawmill, warehouses and signal box if a chapter needs them.

## Phase 8b follow-ups (Pine Street, school, hospital, forest locations, traffic, pedestrians)

- [x] Pine Street with Blackwood High School and Northfield County Hospital (outside,
      code complete, untested).
- [x] Cedar Lake (road, trailhead, lake, dock, campsite) and the abandoned camp
      (untested).
- [x] Traffic on two loops with stop signs and give-way, pedestrians with speech bubbles
      (untested; the traffic rules were re-run in Python only, B-041).
- [x] Studio test of everything above (user's report: everything works).
- [ ] Decide on the traffic limits in B-042 (guards' view, yielding to players).
- [ ] Lake ambience, car engine, pedestrian footsteps and voices (ASSETS.md).

## Phase 9a follow-ups (Chapters 2 and 3)

- [x] The night after Chapter 1, Chapter 2 and Chapter 3 with their places, NPCs,
      conversations, documents, cutscenes and checkpoints (code complete, untested).
- [ ] Studio test: TESTING.md "Kapitel 2 und 3", single player and multiplayer (B-047).
- [ ] Check the ridge terrain cuts and decorations near them (B-048), the man in pyjamas
      and the gate guard (B-049).
- [ ] Decide whether a second player needs a notice while the party talks to someone
      else (B-051).
- [ ] A photo of Clara for Arthur's frame; sounds `RestoredSignal`, `TinCans`,
      `GateMotor` and the `RidgeSite` ambience (ASSETS.md, B-050).
- [ ] Confirm whether the user's "everything works" also covered Phases 6, 7 and 8a (B-001).

## Next: Phase 9b (Chapter 4: ECHO)

- [ ] The Underground Facility under the ridge (the lift at Vent 1, Levels B and C) and
      the inside of Blackwood Research.
- [ ] Chapter 4: the ECHO archive, Hayes on the PA, Arthur's name on the design documents.
- [ ] Server position correction once there is playtest data (BUGS B-002, B-004).
- [ ] B-013: add players to a running party conversation when their personal one ends.

## Then: Phase 9c (Chapters 5 and 6, endings)

- [ ] Betrayal, the truth, the final vote and the four endings (STORY_BIBLE.md).

## Later

- [ ] Real combat and item animations and sounds (B-018, B-025, ASSETS.md).
- [ ] Item icons for the inventory (ASSETS.md).
- [ ] Sound occlusion and hiding spots for stealth, if playtests ask for them (B-020).
- [ ] Controls menu with rebinding (`InputController.Rebind` exists).
- [ ] Map UI (needs a map render or illustrated map asset).
- [ ] Replace blockout primitives with meshes (ASSETS.md), then bake the world.
