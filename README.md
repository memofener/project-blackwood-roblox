# BLACKWOOD – THE MISSING

A co-op (1–4 players) open-world action-horror story game for Roblox, written in Luau.
Something is wrong in the small town of Blackwood. Your best friend Ethan Miller has
disappeared, and the trail leads into the forest, to the power company that runs the
town, and to a research programme nobody is supposed to know about.

> **Status: Milestone 1 (Phase 1 foundation + first playable slice).**
> The code is complete for this milestone and passes the project's static checker.
> **It has not yet been run in Roblox Studio.** Studio was not available in the
> environment where it was written. Run the test plan in [docs/TESTING.md](docs/TESTING.md)
> first. Expect a short round of fixes after the first real playtest; see
> [docs/BUGS.md](docs/BUGS.md).

## What is in Milestone 1

| Area | Implemented |
| --- | --- |
| Player | Your own avatar, walk / sprint (hold) / crouch (toggle), jump with stamina cost, health, fall damage, death and respawn |
| Camera | First person / third person toggle (V), over-the-shoulder offset with wall collision, sensitivity, sprint FOV, view bobbing, camera shake, own body visible in first person |
| Flashlight | Server-owned light that every player sees, aimed at the camera centre, battery drain, low-battery flicker, battery pickups |
| Interaction | Server-validated ProximityPrompts with custom UI: doors (locked or unlocked), light switches, readable documents, pickups |
| World | Generated blockout of Blackwood: Main Street (diner, corner store, 9 storefronts, gas station, parking lot), Maple Street (9 neighbour houses plus the player's furnished, enterable home), the logging road, a dense forest and Ranger Station 4 (lookout tower and cabin) |
| Atmosphere | Synced day/night cycle, weather fog, per-zone fog, street lights that come on at night, glowing windows, flickering and blinking lights |
| UI | Loading screen, HUD (health, stamina, flashlight battery, objective, party list, crosshair), location titles, chapter card, notifications, document reader, pause menu (settings, controls, journal), death screen, damage vignette, mobile buttons |
| Story | First objective chain: find Ethan's note at home, go to the lookout, find it empty. 5 readable documents |
| Multiplayer | Up to 4 players, host tracking, shared objectives and flags (late-join safe), every client request rate limited and validated on the server |

Not in this milestone, but planned: combat, enemies, inventory, quests, NPCs and dialogue,
saving, vehicles, the rest of the map and story. See [docs/ROADMAP.md](docs/ROADMAP.md).

## Quick start

You need Roblox Studio and [Rokit](https://github.com/rojo-rbx/rokit), which installs Rojo.

```bash
rokit install
```

```bash
rojo build -o Blackwood.rbxl
```

Open `Blackwood.rbxl` in Studio. Set **Game Settings > Places > Max Players** to 4 and press **Play**.
For live sync while editing, run `rojo serve` and connect the Rojo Studio plugin.
Full instructions, including a workflow without Rojo, are in [docs/SETUP.md](docs/SETUP.md).

## Controls

| Action | Keyboard / mouse | Gamepad | Touch |
| --- | --- | --- | --- |
| Move / look | WASD / mouse | Sticks | Thumbstick / drag |
| Sprint (hold) | Left Shift | L3 | Button |
| Crouch (toggle) | C or Left Ctrl | B | Button |
| Flashlight | F | D-pad up | Button |
| Switch camera | V | D-pad down | Button |
| Interact | E | X | Tap the prompt |
| Pause / settings | P | D-pad right | II button |

## Repository layout

```
default.project.json   Rojo project (the place's structure)
src/shared             ReplicatedStorage.Shared: config, data, pure modules, remote definitions
src/server             ServerScriptService.Server: services, interaction handlers, world builder
src/client             StarterPlayerScripts.Client: controllers, UI, network client
src/first              ReplicatedFirst: loading screen
src/character          StarterCharacterScripts: replaces the default health regen
tests                  ServerStorage.Tests: unit specs, run automatically in Studio
tools/luau_check.py    Static checker (syntax, requires, remotes, exports) usable without Roblox
docs/                  Architecture, setup, testing, roadmap, TODO, bugs, assets, story bible
```

## Documentation

- [docs/SETUP.md](docs/SETUP.md): toolchain, building, Studio settings, baking the world
- [docs/TESTING.md](docs/TESTING.md): the Milestone 1 test plan, single and multi-client
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how the code is organised and why
- [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md): authority model, party state, limitations
- [docs/ROADMAP.md](docs/ROADMAP.md), [docs/TODO.md](docs/TODO.md), [docs/BUGS.md](docs/BUGS.md)
- [docs/ASSETS.md](docs/ASSETS.md): every placeholder and what must replace it
- [docs/STORY_BIBLE.md](docs/STORY_BIBLE.md): canon, characters, reveal schedule, endings
