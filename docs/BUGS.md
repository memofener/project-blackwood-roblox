# Bug list and known issues

Add new findings at the top of "Open". Give each the steps to reproduce, expected and
actual behaviour, and the place file or commit.

## Open

### B-016 Flashlight does not switch on

- **Severity:** high (core mechanic). Cause not found yet.
- **Reported:** first and second Studio playtest after Phase 4: pressing F does nothing.
  The second test was after the pause-menu fix, so the lobby explanation (gameplay input
  blocked in the main menu) no longer covers it.
- **Reviewed without finding a fault:** key binding (F, no other binding on F), input
  blocking (every state that blocks game input also blocks movement), remote definition
  and rate limit, server checks, light creation, replication of `Enabled`, the client's
  aiming and brightness code.
- **Changes in the meantime (not confirmed as the cause):**
  - The beam starts in front of the face according to the head's real size
    (`Config/Flashlight.Mount`). Before, a fixed offset could end up inside a large head;
    the light casts shadows, so the head would have blocked it completely.
  - Accessories (hair, hats, glasses) no longer cast shadows, so they cannot block the
    beam either.
  - If the light is missing from the character when F is pressed, the server attaches a
    new one and warns `[FlashlightService] … flashlight was missing`.
  - Diagnostics: `Debug.TraceFlashlight` (on for now, Studio only) logs every step with
    `[Flashlight]`, see docs/TESTING.md.
- **Action:** play, press F a few times, and copy every `[Flashlight]` line from the
  Output window. The lines show where the chain breaks. Switch the trace off when fixed.

### B-017 Cars and lamp posts seem invisible at night

- **Severity:** medium, cause not confirmed.
- **Reported:** second Studio playtest: some lamp posts and cars are invisible; only the
  lights can be seen.
- **Likely cause:** night (outdoor ambient 44/50/66) with dense fog (Atmosphere density
  0.44 to 0.52, haze 2.4). Dark-gray poles and the darker cars disappear in it, while
  the lamp lenses (Neon at night) and the light-colored headlight parts stay visible. With
  the flashlight not working (B-016), the player has no light of their own. No code was
  found that hides or removes parts.
- **Action:** play with `Debug.ForceDaylight = true`. If cars and poles are complete in
  daylight, this is a lighting/fog tuning issue (lighter night, thinner fog near the
  player); if parts are missing in daylight too, report which ones and where.

### B-001 Milestone 1 and Phase 4 only partly tested in Roblox Studio

- **Severity:** blocker for marking Milestone 1 and Phase 4 done.
- **Status:** first Studio run: the unit tests ran (83 passed, 0 failed) and the
  server started; the manual playtest in docs/TESTING.md has not been completed.
- **Description:** The project was written without access to Studio or Rojo. Runtime API mistakes, visual
  problems and tuning issues are expected on the first playtest, especially in the new
  Phase 4 systems (menu without a character, cutscene camera, NPC rigs, dialogue UI).
- **Action:** run docs/TESTING.md and log results here.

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
  flashlight flicker and camera shake alone.
- **Action:** fill the audio slots once suitable assets are cleared.

### B-012 Arthur's advice is not a game mechanic yet

- **Severity:** low (expectation).
- **Description:** Arthur tells the party to turn off the light and get down when they
  hear the hum. Crouching and the flashlight work, but nothing hears or sees the players
  yet; stealth arrives with enemies in Phase 5. The crouch tip itself only promises what
  exists (smaller and slower).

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
- **Action:** collect logs during playtests, then add position correction (Phase 5).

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
- **Action:** the server could detect jumps from vertical velocity changes (Phase 5,
  together with B-002).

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

## Fixed after the first playtest (not yet re-tested in Studio)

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
