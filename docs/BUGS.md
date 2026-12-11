# Bug list and known issues

Add new findings at the top of "Open". Give each the steps to reproduce, expected and
actual behaviour, and the place file or commit.

## Open

### B-047 Phase 9a: Chapters 2 and 3 have never run

- **Severity:** blocker for marking Phase 9a done.
- **Description:** Everything in Phase 9a was written and read, never run: the two chapter
  scripts, the workshop, the Gazette interior, the ridge compound and its terrain cuts,
  the five new NPCs, the four new cutscenes, the new tests. Only the static checker ran
  (0 errors). Most likely to go wrong on the first run: NPCs standing in furniture or
  facing the wrong way, NPC walks (Dawes, the man in pyjamas) getting stuck, cutscene
  shots looking at walls or terrain, the roller door and the gate moving the wrong way.
- **To check:** docs/TESTING.md, "Kapitel 2 und 3 (Phase 9a, ein Spieler)" and the Phase
  9a part of the multiplayer section.

### B-048 Ridge compound: terrain cuts and the analytic ground height

- **Severity:** unknown (untested).
- **Description:** The compound is cut into the edge hills with stepped cuts
  (`TerrainBuilder.Cut`). Like `Flatten`, a cut does not change the analytic
  `GroundHeight` the world builder uses for grass, footprints and tree placement. Trees
  that stand on cut ground are removed (`RidgeSite.clearForest`), but grass tufts or
  other decorations placed from `GroundHeight` near the cut could float in the air, and
  the steps could look blocky.
- **To check:** TESTING.md, Phase 9a, step 22 and "Bitte melden".

### B-049 The man in pyjamas and the gate guard

- **Severity:** unknown (untested).
- **Description:** The man in a trance walks through the gate past the gate guard's post
  (`WorldLayout.RidgeSite.Guards[1]`). Guards are pathfinding characters with collision;
  the guard could stand in his way. `NPCService.WalkTo` teleports an NPC to the next
  point when it is stuck, so the scene should still finish, but it may look wrong. The
  guards only look for players, so they should ignore him.
- **Action:** if it happens, move the guard post or let the scene pause the guard.

### B-050 Phase 9a placeholders

- **Severity:** cosmetic (placeholders, see ASSETS.md).
- **Description:**
  - The photo in Arthur's frame is a coloured plane, not a picture of Clara.
  - `RestoredSignal`, `TinCans`, `GateMotor` and the `RidgeSite` ambience have no sound ids,
    so the restoration, Dawes' trip line, the gate and the roller door are silent.
  - The lift house is an alcove behind the roller door with a red light; there is no
    shaft yet (Chapter 4, Phase 9b).
  - The radio Arthur gives the party ("channel 3") is only in the dialogue, not an item;
    his call in Chapter 3 is a caption.
- **Action:** ASSETS.md; the shaft comes with Phase 9b.

### B-051 Only one party conversation at a time

- **Severity:** low (design, untested).
- **Description:** Every Chapter 2 and 3 conversation is a party conversation. If one
  player talks to Dana while another tries to talk to Officer Cole, the second attempt
  does nothing until the first conversation ends (`DialogueService.StartConversation`
  refuses a second party conversation). Nothing tells the second player why.
- **Action:** after the multiplayer test decide whether a notice ("Die Gruppe spricht
  gerade mit …") is needed.

### B-001 Phases 6 to 8a: test status unclear; phone not tested at all

- **Severity:** blocker for marking Milestone 1 and Phases 4 to 7 done.
- **Status:** unit tests run in Studio before Phase 5 (83 passed, 0 failed). Playtests by
  the user: Chapter 1 steps 1 to 7 in single player, the world, **Phase 5 combat,
  multiplayer (Local Server) and gamepad all worked**. Not tested yet: phone (touch
  buttons, layouts), `Debug.ForceDaylight`, the Phase 5 unit test files (not reported),
  and **almost all of Phase 6** (item use, crowbar, side quests, the new unit tests
  `InventoryModel.spec` and `QuestLogic.spec`). First Phase 6 report: the inventory
  opened with the gamepad, not with I; the journal opened with J. The I key has had a
  second fix (not re-tested). The inventory and the journal are screens of their own
  (not tested yet). **Phase 7 (save system) has not run at all**: neither the mock store
  nor the real DataStore, nor the new unit tests (`SaveData.spec`). **Phase 8a (weather,
  vehicles, Route 9, industrial district, Blackwood Research, security cameras) has not
  run at all**, nor its unit tests (`WeatherMath.spec`, `VehicleMath.spec`,
  `SecurityCameraMath.spec` and the new cases in `Perception`, `DataConsistency`,
  `ZoneQuery`). **Phase 8b (Pine Street, school, hospital, Cedar Lake, the abandoned camp,
  traffic, pedestrians) has not run at all**, nor its unit tests (`TrafficMath.spec`,
  `WalkGraph.spec` and the new cases in `Forest`, `DataConsistency`, `ZoneQuery`).
  **User report after Phase 8b:** "ich hab alles getestet, alles läuft wie butter" (I
  tested everything, it all runs smoothly). Phase 8b counts as tested from that report
  (B-041, B-043, B-044 and B-045 closed, see "Closed by the user's Phase 8b test"). It
  is not clear whether "everything" also covered the open parts of Phases 6, 7 and 8a
  listed above, so they stay open until confirmed. **Phase 9a (Chapters 2 and 3) has not
  run at all.**
- **Description:** The project is written without access to Studio or Rojo. Runtime API
  mistakes, layout problems and tuning issues are expected on the first Phase 6
  playtest, especially in the inventory tab, the use bar, dropped items and the new site
  office.
- **Action:** confirm Phases 6, 7 and 8a; run the Phase 9a part of docs/TESTING.md and log results here.

### B-042 Traffic: what the cars do not do

- **Severity:** medium (known limits of the first version).
- **Description:**
  - On the server the car models stand at a depot 400 studs below the map; only the
    clients move them. So guards, security cameras and anything else that casts rays on
    the server do not see traffic cars, and a player's car collides with a traffic car
    only where the driver's own client draws it.
  - Cars give way at the two stop signs and before turning left into Maple Street. Main
    Street traffic does not give way to a player who drives out of a side street, it just
    stops when something is in its lane.
  - Where routes cross, two cars that block each other wait 6 s, then one of them drives
    on through the other for up to 3 s (rare; the Python run never needed it).
  - A car that stands for 40 s (a vehicle left across the road) is removed once nobody
    is within about 100 studs.
  - No engine sound (no asset yet), wheels do not turn, no indicators or brake lights.
  - Cars appear at least 170 studs from every player; on a clear day down a straight
    street that may still be visible.
- **Action:** after the first playtest decide which of these matter.

### B-046 New places are exteriors only

- **Severity:** design (expected).
- **Description:** The school, the gym, the hospital (main entrance and emergency), the
  vault toilet at the trailhead and the trailer in the abandoned camp are locked and say
  why. Their insides and their story come with the chapters that use them (Phase 9: the
  camp is Dawes' hideout in Chapter 3).
- **Action:** Phase 9. Phase 9a opened the Gazette and Arthur's workshop and uses the
  abandoned camp (Dawes, outside only); the rest is still locked.

### B-034 Vehicle drive and steering directions are assumptions

- **Severity:** high until tested (the pickup could drive backwards or steer the wrong way).
- **Description:** The wheel motors spin around the chassis' right axis and the front
  knuckles turn around the up axis. Which sign of `AngularVelocity` and `TargetAngle`
  means "forward" and "left" depends on how Roblox orients the hinge attachments; it
  could not be checked without Studio. `Config/Vehicles` has `DriveSign = -1` and
  `SteerSign = -1` as the best guess.
- **To check:** TESTING.md, Phase 8a, "Fahrzeug: Richtung". If W drives backwards, set
  `DriveSign = 1`; if A steers right, set `SteerSign = 1`. Nothing else has to change.

### B-035 Vehicle: no suspension, blockout body, tuning untested

- **Severity:** medium.
- **Description:** The wheels hang on rigid hinges (no springs), so the pickup is stiff
  and may hop over kerbs (sidewalks are 0.8 studs high, the wheels 1.5 studs in radius)
  and bump over rails. Speed, torque, steering and the speed check's tolerance
  (`Config/Vehicles` Supervision.SpeedCheck) are first guesses: a correct driver on a
  bad connection might be reclaimed by the server for a moment (the car brakes for 2 s).
  Touch steering uses Roblox's default vehicle controls (the thumbstick); not tried.
- **Action:** tune after the first drive; add SpringConstraints if it feels too stiff.

### B-036 Cutscenes empty the vehicles

- **Severity:** low.
- **Description:** When a cutscene starts, everybody is taken out of every vehicle
  (placed next to it) so the cinematic camera and character teleports work. The vehicle
  stays where it was, with the parking brake on.
- **Action:** none planned; revisit if a chapter needs a cutscene while driving.

### B-037 Security cameras and guards cannot see into a vehicle

- **Severity:** low (could be an exploit for sneaking past the gate).
- **Description:** Sight is a single ray to the player's head. The pickup's glass is a
  normal part, so it blocks the ray: a player sitting in a vehicle is invisible to
  cameras and guards. They still hear the engine (noise radius by speed) and the horn.
- **Action:** decide after the playtest whether glass should be CanQuery off.

### B-038 Blackwood Research guards are there from the very start

- **Severity:** design question.
- **Description:** The research group (three guards and the five cameras) is activated
  when the game starts, new or continued, so a party that drives east during Chapter 1
  meets armed guards. This is intended (the campus is "off limits"), but Chapter 4 may
  want to change who is on duty.
- **Action:** revisit when Chapter 4 is written (Phase 9).

### B-039 East terrain: flattened areas may cut forest hills

- **Severity:** low (visual).
- **Description:** To keep the forest generation unchanged, the built areas of the east
  land remove all terrain above ground level inside their rectangles
  (`TerrainBuilder.Flatten`). Where an old forest hill reached into such a rectangle it is
  cut off with a vertical face. The town's east edge hills between Z -330 and 260 are no
  longer built (the land is open to Route 9), so the eastern tree line of the town forest
  now looks into the east land.
- **Action:** look at the edges of the sawmill and the substation in Studio; move or
  shrink a rectangle (`Layout/Industrial` KEEP_CLEAR) if a cliff is visible.

### B-040 Weather and vehicle sounds and the rain texture are placeholders

- **Severity:** medium (no audio feedback).
- **Description:** Rain, thunder, engine, horn, door, camera beep and siren have empty
  SoundIds (silent), and the rain particles use a built-in sparkle texture. Lightning
  flashes and the camera lamps work without them.
- **Action:** ASSETS.md, Phase 8a.

### B-029 Progress inside a chapter is not saved

- **Severity:** medium (design limit of Phase 7).
- **Description:** The story is saved at checkpoints (`Data/Checkpoints`); the first is
  the end of Chapter 1. A party that leaves in the middle of Chapter 1 starts it again
  from the intro. Items, the flashlight charge and rewards are kept (they are saved all
  the time), so a side quest finished before the checkpoint can be done again but its
  reward is not given twice ("Diese Belohnung hast du schon erhalten."). Tutorial tips
  appear again in every session.
- **Action:** add a checkpoint for each chapter's major beat once Chapters 2 to 6
  exist; decide then whether mid-chapter checkpoints are worth their world restore code.

### B-030 Continue puts back only part of the world

- **Severity:** low.
- **Description:** `Chapter1.Resume` restores what the story needs after Chapter 1: the
  broken padlock and open cab door at the lookout, the faint radio, the active guards,
  free roam, and it removes story items the party already has or handed over. Doors the
  party opened (the Northfield site office) are closed and locked again and need the
  crowbar again; dropped items and knocked-out guards are gone or back.
- **Action:** save opened doors as flags (`DoorOpened` events are already in the saved
  history) if playtests find this confusing.

### B-031 Settings arrive a moment after joining

- **Severity:** low.
- **Description:** The server sends the saved settings once the player's data is loaded
  (normally within a second; with the real DataStore it can take longer). Until then
  the loading screen and the menu use the defaults, so a player who chose English sees
  German first. A setting changed in that moment is kept and saved, not overwritten.
- **Action:** none planned; check how long it takes with the real DataStore.

### B-032 Real DataStore and the session lock are untested

- **Severity:** unknown (untested).
- **Description:** Studio uses the mock store by default, which never fails and has no
  second server. Not verified: the lock handover when a player switches servers (the new
  server waits up to about 25 seconds, `Config/Save` LockRetries × LockRetryDelay, and
  then kicks with "still in use"), BindToClose finishing in time, the DataStore request
  budget with four players, and what happens when the final save fails (the lock stays
  until LockTimeout, 10 minutes, so the player cannot join another server until then).
- **Action:** test in a published place with Studio API access, then with two servers
  (TESTING.md).

### B-025 Item use has no animation, item props are primitive

- **Severity:** low (presentation).
- **Description:** Bandaging, using a first aid kit and loading a battery only show the
  progress bar and slow the player down; the character does not move its arms. The
  crowbar in the hand, the bandage, the first aid kit, the crowbar on the ground and
  Millie's crate are built from plain parts. Dropped items are a coloured block, not a
  model of the item. Items have no icons in the inventory.
- **Action:** animations and meshes in the art pass (ASSETS.md).

### B-026 Dropped item placement untested

- **Severity:** unknown (untested).
- **Description:** A dropped item is placed 3 studs in front of the player, or at their
  feet when a wall is in the way, on the first collidable surface below. On stairs,
  furniture or the edge of a roof it may land in an awkward spot, and a thin wall the
  ray misses could put it on the other side. Drops are anchored and never fall.
- **Action:** drop items indoors, on stairs and next to walls (TESTING.md).

### B-028 Inventory and journal screens untested on phone and with a gamepad

- **Severity:** unknown (untested).
- **Description:** Both screens were laid out without seeing them: the inventory as a
  820 × 500 panel (slot grid and item details), the journal as an 860 × 520 notebook.
  At the smallest UI scale (phones) they should fit, but long German item names may be
  cut off in the slot tiles (the full name is in the details), and the notebook pages
  may need scrolling. Gamepad: moving onto a tile shows its details, A jumps to its
  buttons, L1 / R1 switch screens. The tiles are rebuilt on every inventory change;
  the selection is put back on the same item, but this has not been seen working.
- **Action:** check in the phone emulator and with a gamepad (TESTING.md).

### B-018 Combat and downed poses are placeholders

- **Severity:** medium (presentation).
- **Description:** There are no combat animations. `CombatController` bends the arm,
  waist and root joints (`Motor6D.Transform`) each frame for punches, the guard's baton
  swing, blocking, dodging, staggering and lying downed. Expect stiff or odd poses. A
  downed character may sink into or float above the ground, and its legs keep playing the
  walk animation while crawling. Block-figure NPC fallbacks (B-010) get no poses.
- **Action:** make real animations (ASSETS.md) and replace the procedural poses.

### B-019 Guard behaviour is untuned and may get stuck

- **Severity:** medium (unverified).
- **Description:** Guards walk with `PathfindingService` around the Northfield site.
  Sight, hearing and reaction values were picked on paper. When a guard makes no progress
  it jumps and recomputes its path. After 3 failures it gives up investigating. After 6
  failures on the way home, it is teleported to its post if no player is within 80 studs.
  Expect guards that are too sharp or too blind at night, and spots where they hang.
- **Action:** watch the patrols with `Debug.TraceEnemies`, then tune `Data/Enemies`.

### B-020 What blocks a guard's view and hearing

- **Severity:** low (design limitation).
- **Description:**
  - Sound is not blocked by walls: a guard hears footsteps through the office container.
  - Leaves, bushes and other decoration without collision do not block a guard's view, so
    hiding in undergrowth does not work.
  - The chain-link fence does not block sight or punches.
  - Floodlit areas count as lit on the server whether or not the lights are visible.
- **Action:** decide in Phase 8 whether sound occlusion and hiding spots are needed.

### B-021 Revive hold time is checked loosely

- **Severity:** low (security).
- **Description:** `Interactions/Revive` measures the hold time from the server's
  `PromptButtonHoldBegan`. If that event never reaches the server for some input, the
  revive is still allowed (with one warning `[Revive] the server saw no hold start …`), so
  a modified client could revive instantly.
- **Action:** check in a playtest whether the warning appears; tighten the rule if not.

### B-022 Combat touch buttons untested

- **Severity:** unknown (untested).
- **Description:** The four combat buttons appear only while a guard is within about
  45 studs. Their positions were set without seeing them and may overlap the jump button
  or other action buttons.
- **Action:** check in the phone emulator (TESTING.md) and adjust `TouchPosition` in
  `Config/Keybinds`.

### B-023 Melee has no lag compensation

- **Severity:** low.
- **Description:** Hits are checked against the server's current positions at the end of
  the windup. With high latency, a punch that looks like a hit on the attacker's screen
  can miss, and a dodge pressed just in time on the client can arrive too late. The server
  forgives 0.1 s on cooldowns and 2 studs on range.

### B-024 Forest layout changed near the new Northfield site

- **Severity:** low (expectation).
- **Description:** Trees, undergrowth and mounds are no longer placed on the Northfield
  site and its trail. This changes the random sequence for the forest, so most trees
  stand somewhere else than in the last playtest. Cutscene shots over the forest may now
  have a tree in the way (B-009).

### B-009 Cutscene camera shots not reviewed

- **Severity:** medium (presentation).
- **Description:** The shots in `Shared/Data/Cutscenes.luau` (menu flight, intro, chapter 1
  ending) were placed from layout coordinates without seeing them. Expect cameras inside
  trees or walls, odd framing, or the house door missing from the frame.
- **Action:** watch each cutscene in Studio and adjust positions and timings.

### B-010 NPC animation IDs unverified

- **Severity:** low.
- **Description:** NPCs use the default `Animate` IDs (idle 507766388, walk 507777826).
  If they do not load for this place, NPCs slide without animation. The NPC body falls
  back to a block figure if `Players:CreateHumanoidModelFromDescription` fails.
- **Action:** check in Studio; if needed, load the IDs from a fresh R15 `Animate` script.

### B-011 Story beats are silent

- **Severity:** medium (atmosphere).
- **Description:** The signal event, the phone pickup, chapter cards and dialogue blips
  call sounds whose slots are empty (ASSETS.md). The signal event is carried by captions,
  flashlight flicker and camera shake alone. Phase 5 adds more empty slots: punches,
  hits, blocks, dodges, the guards' "?" / "!" / knockout, going down and being revived.
  Phase 6 adds four more: crowbar hit, prying a door open, equipping and using medical
  items (bandaging plays the empty `UseMedical` slot).
- **Action:** fill the audio slots once suitable assets are cleared.

### B-013 Personal conversation blocks joining a party conversation

- **Severity:** low.
- **Description:** A player who is talking to Millie when Arthur's party conversation
  starts is not added to it, and is not added later either.
- **Action:** add them when their personal conversation ends (DialogueService).

### B-014 Long German texts may not fit

- **Severity:** low (unverified).
- **Description:** Layouts were sized with English lengths in mind. German labels such as
  *Kameraempfindlichkeit* or long party-list states may be truncated or wrap on small
  screens.
- **Action:** check every screen in German at phone size.

### B-015 Main menu streaming without a character

- **Severity:** unknown (untested).
- **Description:** In the menu the player has no character; the menu area streams in
  through `Player.ReplicationFocus` (FocusService). If that does not stream the tower
  area in time, the menu flight shows empty terrain at first. The loading screen waits up
  to 8 s for ground at the menu view, then continues anyway.

### B-002 Speed check only logs

- **Severity:** medium (security).
- **Description:** `MovementService`'s plausibility check warns about implausible
  horizontal speed but does not correct or kick. There is no vertical (fly) or teleport
  check yet. Thresholds need real playtest data first.
- **Action:** collect logs during playtests, then add position correction. Not done in
  Phase 5: there is still no playtest data. Dodges pause the check for about 1.3 s.

### B-003 Fall damage sampled at 10 Hz

- **Severity:** low.
- **Description:** The server reads fall speed on its 10 Hz movement tick, so the peak
  impact speed can be underestimated by up to about 20 studs/s. Short falls near the
  threshold may deal no damage.
- **Action:** if playtests show it matters, measure via `Humanoid.StateChanged`
  (Freefall → Landed) on the server.

### B-004 Jump stamina is reported by the client

- **Severity:** low.
- **Description:** A modified client could skip `ReportJump` and jump for free. Jumping
  is also disabled locally below the jump cost; a hostile client could ignore that too.
- **Action:** the server could detect jumps from vertical velocity changes (together
  with B-002, once there is playtest data).

### B-005 Prompt touch input on some devices

- **Severity:** unknown (untested).
- **Description:** The custom prompt `BillboardGui` uses `Active = true` and forwards
  presses with `InputHoldBegin` / `InputHoldEnd`. Touch interaction with billboards should
  be verified on a phone emulator and on a real device.

### B-006 Strafing animation

- **Severity:** cosmetic.
- **Description:** In third person the character faces the camera direction (shoulder
  camera), so sideways movement plays the forward walk animation. Needs strafe
  animations (ASSETS.md).

### B-007 Shoulder camera can clip at outside corners

- **Severity:** low.
- **Description:** The shoulder offset is collision-checked from the camera position
  sideways, but not from the head to the offset camera. At an outside corner the camera
  can see slightly around it.
- **Action:** add a second head → camera ray if it shows up in playtests.

### B-008 Studio "Play Here" / non-house spawns

- **Severity:** low.
- **Description:** Characters spawn at the party spawn points in the house before the
  story starts and next to a teammate afterwards, by design. "Play Here" in Studio does
  not place you at the camera. With `Debug.SkipLobby` the game still starts in the house.

## Closed by the user's Phase 8b test

The user tested Phase 8b in Studio and reported that everything works. These entries were
"untested" notes and are closed by that report:

- **B-041** Traffic, which before had only been checked as a Python copy of the algorithm.
- **B-043** Pedestrians walking, their rigs and the speech bubbles.
- **B-044** The Cedar Lake terrain water.
- **B-045** The flattened ground around Pine Street, the school and the hospital.

## Fixed after the first playtests (re-tested unless noted)

- **Inventory did not open with I** (first Phase 6 report; the gamepad's D-pad left
  worked). I is also the zoom key of Roblox's default camera. The camera module binds
  it through ContextActionService at the same priority as ours, and binds it again
  every time its controller restarts (our camera switches between Scriptable and
  Custom), so the most recent binding, the camera's, swallowed the key. Bindings can
  now be marked `HighPriority` in `Config/Keybinds`; I (inventory) and J (journal) use
  it. **First fix failed** (second report: J worked, I still did not), so something
  binds I at High priority or above. Second fix: `HighPriority` now binds at High + 1000,
  and the keyboard keys of these actions have a fallback through
  `UserInputService.InputBegan` that fires the action if our ContextActionService
  handler never saw the press; it warns once
  `[Input] Inventory: key I did not reach ContextActionService … using the fallback`.
  `[UI] the Inventory screen is not available …` would mean the screen failed to build
  instead. **Not re-tested.**
  At the same time, the inventory and the journal moved out of the pause menu into
  screens of their own (user's request).
- **Pause and settings menu would not open.** Phase 4 changed the settings row
  `UI/Components/Toggle.luau` to use `Localization`, but its `require` was missing. Building
  the pause menu errored, which stopped `UIController.Start` halfway: P and the
  "Settings" button did nothing, and the notifications, document handler, HUD value
  updates and the objective/party watcher were never connected. Fixes:
  - `Toggle.luau` requires `Shared.Localization`.
  - `UIController` builds the pause menu inside `pcall` and warns
    `[UI] pause menu failed to build ...`. A broken settings row now only disables that
    menu. `OpenPause` returns whether the menu is open.
  - The main menu hides itself for the settings only when they really opened, so the
    player is never left without any menu.
  - `tools/luau_check.py` now reports capitalized names used like a module
    (`Name.member`, `Name:Method()`) that are neither declared in the file nor Roblox
    globals. It would have caught this bug (4 errors in `Toggle.luau`).
- **`[Server] QuestService.Start failed: … unknown quest 'nil'`** and
  **`[DialogueService] unknown dialogue 'nil'`** at server start. Both services named
  their API function `Start(id)`, which is also the lifecycle function the bootstrap calls
  without arguments. Both calls stopped before changing anything, so the story itself was
  not affected, but the error lines would hide real problems. Renamed to
  `QuestService.StartQuest` and `DialogueService.StartConversation`; the checker now
  rejects `Init`/`Start` with parameters in bootstrapped modules.
- **Flashlight did not switch on (B-016)** (first to third playtest). The diagnostics
  showed `character ready; no FlashlightAttachment in the Head`: no light was attached
  when the character spawned, and neither a warning nor `light attached` appeared.
  Probable cause, matching that silent stop: `Player.CharacterAdded` fires before the
  character is parented to the Workspace, and `PlayerService` returned silently when
  `character.Parent == nil`. Then `CharacterReady` never fired. That affected more than
  the flashlight: the spawn position in the house, health mirroring, death and respawn,
  and stamina setup all hang on it. `PlayerService` now waits until the character is in
  the Workspace and warns if it never arrives. Not proven: death and respawn were
  reported as working in the same build, which this explanation does not cover. The
  flashlight still re-attaches a missing light on toggle and warns
  `[FlashlightService] … flashlight was missing`. If that warning still appears, the
  cause is elsewhere: reopen B-016 and switch `Debug.TraceFlashlight` on again.
  The trace line "typing in a text box" was wrong: ContextActionService marks its own
  keys as processed, so the check now asks for a focused text box instead.
- **Cars and lamp posts seemed invisible at night (B-017).** Not seen again once the
  flashlight worked ("the world looks right"); most likely night and fog without a
  light of one's own. No change to lighting or fog.
- **Grass blades inside houses and on roads** (second playtest, after `Terrain.Decoration`
  was switched on). The whole map is Grass terrain with its surface at Y = 0. House
  foundations end at Y 0.85 and the road surface is at Y 0.2, so the animated blades
  grew through floors, roads and sidewalks. `TerrainBuilder.ClearGrassUnder` now repaints
  the Grass under every level part resting on the ground with LeafyGrass (no blades;
  already used in the forest). `ReplaceMaterial` keeps the ground's shape. Regions snap
  to the 4-stud voxel grid, so a narrow LeafyGrass edge can show around houses and roads.
- **`Player:Move called, but player currently has no character.`** (Studio warning).
  `MovementController` disabled the PlayerModule controls in the main menu, and
  `Disable()` calls `Player:Move` although no character exists yet. The block is now applied
  only while a character exists and again when a character is added.

## Fixed in Phase 8b (found by review, the Python re-run or the static checker, before any playtest)

- Traffic: the route round Pine Street's turning circle went the wrong way round the
  circle, so cars would have come out on the west side heading into oncoming traffic. It
  is now a "light bulb" loop with tangential joins.
- Traffic: on curves built from short segments a car could "see" the car just behind it
  as an obstacle ahead (the point was clamped onto the next segment), so two following
  cars could have stopped each other for good. Points before a segment's start are now
  left to the segment before.
- Pedestrians could have chosen a point in the middle of a crosswalk as their place to
  stand. Only sidewalk points are destinations now (`Walkways.Spots`).
- A passer-by's line talked about Ethan being missing, but nobody knows that yet when the
  game starts (STORY_BIBLE). It is about Clara now.
- Parking stalls were half as deep as the cars; stalls are 18 studs deep, and the
  hospital's stalls stop short of its exit drive.
- Street lights stood in driveways and lamps in a parking aisle; the hospital's roof unit
  stood on the helipad (`NoRoofUnit`); the tents' roof wedges faced the wrong way; in the
  abandoned camp the clothes line, the jerry cans and the antenna wire went through the
  trailer; the dock posts came up through the deck; the camp was close enough to the
  north edge hills that one would have had to go. All moved.

## Fixed in Phase 8a (found by review or the static checker, before any playtest)

- Vehicle speed check: a reclaimed vehicle would have gone back to the driver while the
  server still held it. The reclaim now has its own flag and only ends after
  `ReclaimSeconds`.
- `VehicleSeat` is not a `Seat`: the seat list is typed loosely, and tags go through
  CollectionService.
- The speedometer used `{Speed}` but placeholders are lowercase (`{speed}`).
- The town's invisible east wall ran right across Route 9; it now has an opening where the
  east land joins (the east land has its own walls).
- The forest's east edge hills would have buried Route 9 and the sawmill. They are skipped
  there, drawing the same random numbers, so every other hill and tree stays where it was.

## Fixed in Phase 7 (not tested in Studio yet)

- **B-027 Inventory is lost when a player leaves.** The inventory, the equipped weapon
  and the flashlight charge are now saved per player (DataService) and come back when
  the player joins again, on any server. Starter items are given only once.
- Found by review while writing the save system:
  - `PlayerAdded` and the start-up loop over existing players could both load the same
    player; a second load would have fired `Loaded` twice. Loads are now guarded.
  - A player who left and rejoined the same server within a second could load the data
    before the previous session's final save had written it. The new load waits for
    that save.
  - Millie's crate, once handed over, would have been back at the gas station in a
    continued game. Story items the story took set the party flag `ItemUsed_<id>`, and
    Continue removes them from the world.

## Fixed in Phase 6 (found by review or the static checker, before any playtest)

- `SessionService.SetFlag(name, nil)` sets the flag to **true** (nil means "no value
  given"), so a party story item could never have been taken away again. New
  `SessionService.ClearFlag(name)`; `InventoryService.Take` uses it.
- The inventory key had Tab as a second key; Roblox opens the player list with Tab, so
  only I remains.
- A side quest started by an event could also be advanced by that same event a second
  time. `QuestService.Notify` now evaluates only the quests that were running before the
  event; quests it starts check the history themselves, and a deferred step advance
  checks that its step is still the current one.
- Millie still explained where her crate was, and asked the party to fetch it, when they
  were already carrying it. Her menu now offers *"An der Tankstelle stand eine Kiste mit
  Ihrem Namen drauf."* [There was a crate with your name on it at the gas station.]
  instead, which starts and completes the side quest in one go.
- Item and category texts are built from ids at run time; the static checker now knows
  those keys (`item.<id>`, `item.<id>.desc`, `inv.category.<category>`) and reports
  missing ones as errors.

## Fixed in Phase 5 (found by review or the static checker, before any playtest)

- **B-012 Arthur's advice is now a game mechanic.** Guards see crouching players later
  and hear them only very close; a lit flashlight makes a player visible from much
  further away at night.
- A guard's target root was read with a Luau if-expression around a function that returns
  several values. The if-expression keeps only the first value, so the guard would never
  have found its target's position. A helper now reads it with plain statements.
- The guard update loop iterated the live enemy table while thinking could remove
  enemies; it now works on a snapshot.
- The "stuck" timeout of walking guards could never fire (its timestamp was refreshed by
  every new path). It now counts failed attempts.
- A guard on its way home stopped every few seconds to look around; it now only looks
  around once it is at its post.
- A crate stood on the inner patrol route; it was moved.
- The speed multiplier of an attack or block stayed on a player who went down mid-swing;
  going down now resets it.
- The unit test "movement states match what the server accepts" would have failed with
  the new server-only state `Downed`; the test now expects clients to be refused it.

## Fixed in Phase 4 (found by review or the static checker, before any playtest)

- `CutsceneService.Play` cancelled its end timer after the cutscene finished. When the
  timer itself ended the cutscene, the waiting thread resumed inside the timer thread, and
  cancelling a thread that is not suspended can raise an error. The intro would then
  never have returned, and the game would not have started. All `task.cancel` calls now check
  `coroutine.status(thread) == "suspended"` first.
- The story clock ran from server start, so a long lobby could start chapter 1 at dawn.
  The clock now stands still in the lobby and is reset to 20:51 when the game starts; a
  day lasts 120 real minutes instead of 48.
- Text contradictions found while writing the German texts: the gas station shop said
  "Closed at 11" although it is open until 11 PM and the story starts before 9 PM (now:
  locked though it should be open, nobody at the register); Millie said the kitchen was
  closed while her notice says 10 PM (now: about to close).

## Fixed (before first commit, found by review or the static checker)

- Statements starting with `(` in NetServer and TerrainBuilder were ambiguous for the
  Luau parser. They were rewritten, and the checker now enforces the rule.
- `CharacterReady` fired before the character was moved to its spawn point. The spawn
  is now applied in `CharacterAdded` before configuration.
- Power line sag pointed the wrong way: Beam curve sizes now follow attachment X axes
  that point down.
- Flat roofs z-fought with ceilings; buildings floated over uneven ground. The roof deck
  is now raised and foundations extend 2 studs below grade.
- Furniture overlapped the bedroom doorway and spawn points in the player's house. The
  layout and spawn points were adjusted.
- The newspaper was dated "Tuesday, October 14" in a 2024 story, but that date was a
  Monday. It is now October 15.
