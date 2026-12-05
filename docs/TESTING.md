# Milestone 1 test plan

**Status:** none of these tests have been run yet. The project was written without access
to Roblox Studio. Only the static checker (`python3 tools/luau_check.py`) and the unit
specs' logic (by review) were checked. Please run this plan and record failures in
[BUGS.md](BUGS.md).

## Automated (Studio)

The unit specs in `tests/` run when you press Play in Studio. This is controlled by
`Config/Game.RunTestsInStudio`, and they never run on live servers.

**Expected output:** `[Tests] N passed, 0 failed (8 specs)`.

| Spec | Covers |
| --- | --- |
| RateLimiter | Burst, refill, per-key buckets, reset |
| Guard | Every validator, NaN / infinity / wrong types, extra and missing remote arguments |
| StaminaModel | Drain, regen delay, exhaustion and recovery, spend clamping |
| EnvironmentMath | Clock extrapolation, night window across midnight, preset interpolation |
| ZoneQuery | Priority resolution; spawns inside Home; lookout inside its zone |
| Wall | Wall cutting maths: areas, no overlaps, overlap detection |
| Forest | Logging road distance maths |
| DataConsistency | Objectives ↔ documents ↔ zones ↔ audio ↔ settings ↔ remotes cross-references |

## Manual, single player (Play)

**Startup:**

1. The loading screen shows **BLACKWOOD / THE MISSING**, a status line and a tip. It fades
   out once you are standing in the living room of the player's house.
2. The **CHAPTER ONE / The Disappearance** card fades in and out, then the **HOME** title shows.
3. The HUD shows HEALTH, STAMINA and LIGHT at the bottom left. The objective at the top left
   reads *Get your bearings*.

**Movement and camera:**

1. Walk (WASD). Hold Shift to sprint: you get faster, the FOV widens slightly and the
   stamina bar drains. Sprint until empty: the bar turns orange and you drop to walking.
   You cannot sprint again until it refills to about a third.
2. C toggles crouch: you move slower and the camera lowers. Jumping costs stamina; with
   very low stamina you cannot jump.
3. V switches to first person: the cursor stays locked, your body (not your head) is
   visible when you look down. V again returns to the shoulder camera at default
   distance. Mouse wheel zooms between 6 and 13 studs.
4. Walk along a wall with the camera on the right: the shoulder offset shrinks and the
   camera never goes inside the wall.

**Flashlight:**

1. Press F: a click (silent, since there is no asset), then a beam that points where the
   crosshair points, in both camera modes.
2. The LIGHT bar drains slowly (about 8 minutes from full). Below 18 % the beam flickers. At 0
   it turns off with *"The batteries are dead."*

**Interaction (in the house):**

1. Doors show a custom prompt (key E, verb and object name). Front and back doors open
   away from you and close again.
2. Light switches near the living room and kitchen doorways turn the ceiling lights on and off.
3. Kitchen counter: **Batteries** → *Batteries: flashlight +35%* (or *already fully
   charged* if full). The pickup disappears.
4. Bedroom desk: the yellow note → the document reader opens (handwritten style). Close it
   with E, Backspace, gamepad B or the button. The objective changes to *Meet Ethan at the
   old lookout* with a **NEW OBJECTIVE** highlight.

**World:**

1. Maple Street: neighbour doors are locked with a different message each.
2. Main Street: Millie's Diner (enter it, read the notice at the register and the
   newspaper in a booth), the Corner Mart (battery on the counter), the bulletin board
   with the missing poster, the gas station, a blinking amber signal at Maple and Main.
3. Location titles appear when entering named areas (each at most once per 45 s).
4. East end of Main Street → logging road gate and sign → about 600 studs north through
   the forest to **RANGER STATION 4**. Entering the clearing changes the objective to
   *Ethan isn't here*.
5. The lookout tower's ladder is climbable, the cab door is padlocked with a message,
   and the red beacon on top blinks slowly. In the ranger cabin are the logbook and
   batteries.
6. The map edges are closed by hills and invisible walls. The road ends are barricaded.

**Time of day:** the session starts at about 20:24 (night).

1. Street lights, gas station canopy and lit windows glow.
2. To check the day transition quickly, run this in the **server** command bar:

   ```lua
   require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(6, false)
   ```

**Settings (P):**

1. Change sensitivity, FOV, perspective, shake, bobbing, body visibility, volumes,
   post-processing and flashlight shadows. Each applies immediately.
2. The Controls tab lists bindings. The Journal tab lists documents you have read and
   re-opens them.

**Death:**

1. Jump from the lookout platform (about 34 studs). Fall damage should take a clear
   chunk of health (roughly 30–60; the server samples fall speed at 10 Hz) and flash the
   damage vignette. Health does not regenerate (by design,
   see `src/character/Health.server.luau`), so a second fall kills you.
2. Below 30 % health a red vignette pulses. On death *YOU BLACKED OUT* shows a countdown
   and you respawn in the house after 6 s with full health.

## Manual, multiplayer (Local Server, 2–4 players)

1. Each player spawns at a different spawn point in the living room.
2. The party list shows the other players with health bars, and the host is marked
   *(host)*. Close the host's window: host moves to the next player and the
   *left the session* notification appears for the others.
3. One player reads Ethan's note: **every** player's objective changes. The others get
   *"X found something: Sticky note"*.
4. Doors opened by one player are open for everyone. Batteries picked up by one player
   disappear for everyone, but only charge that player's flashlight.
5. Everyone sees every flashlight beam pointing where its owner looks. Beams of players
   with low batteries flicker for everyone.
6. **Late join:** with the objective already at *Meet Ethan...*, start an extra client.
   It shows the current objective, the open or closed state of doors and the time of day.
7. Abuse check (optional): in a client's command bar, fire a remote in a tight loop, for
   example `game.ReplicatedStorage.Remotes.ToggleFlashlight:FireServer()` 100 times. The
   server should drop most calls and log a throttled `[NetServer] dropped` warning.
   Gameplay for the others should be unaffected.

## Mobile and gamepad (Studio device emulator)

1. Phone emulation: on-screen buttons for sprint, crouch, flashlight and camera, plus the
   **II** pause button. Prompts can be tapped. The HUD scales down.
2. Gamepad: all bindings in the Controls tab work. Menus can be navigated with the
   d-pad, and B closes the reader.
