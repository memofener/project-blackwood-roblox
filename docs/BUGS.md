# Bug list and known issues

Add new findings at the top of "Open". Give each the steps to reproduce, expected and
actual behaviour, and the place file or commit.

## Open

### B-001 Milestone 1 and Phase 4 only partly tested, Phase 5 not tested in Roblox Studio

- **Severity:** blocker for marking Milestone 1, Phase 4 and Phase 5 done.
- **Status:** unit tests run in Studio before Phase 5 (83 passed, 0 failed). Third
  playtest: single player story steps 1 to 7 of Chapter 1 work, the world looks right.
  Not tested yet: multiplayer (Local Server), phone and gamepad, `Debug.ForceDaylight`.
  **Phase 5 (combat, guards, downed and revive) has not run at all**, including its five
  new unit test files.
- **Description:** The project was written without access to Studio or Rojo. Runtime API mistakes, visual
  problems and tuning issues are expected on the first playtest, especially in the new
  Phase 4 systems (menu without a character, cutscene camera, NPC rigs, dialogue UI).
- **Action:** run docs/TESTING.md and log results here.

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

## Fixed after the first playtests (re-tested unless noted)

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
