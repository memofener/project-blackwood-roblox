# Bug list and known issues

Add new findings at the top of "Open". Give each the steps to reproduce, expected and
actual behaviour, and the place file or commit.

## Open

### B-001 Whole milestone untested in Roblox Studio

- **Severity:** blocker for marking Milestone 1 done.
- **Description:** The project was written without access to Studio or Rojo. Only the
  static checker ran. Runtime API mistakes, visual problems and tuning issues are
  expected on the first playtest.
- **Action:** run docs/TESTING.md and log results here.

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
- **Description:** Characters always spawn at the party spawn points in the house, by
  design. "Play Here" in Studio does not place you at the camera.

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
