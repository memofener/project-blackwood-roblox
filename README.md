# BLACKWOOD – THE MISSING

A co-op (1–4 players) open-world action-horror story game for Roblox, written in Luau.
Something is wrong in the small town of Blackwood. Your best friend Ethan Miller has
disappeared, and the trail leads into the forest, to the power company that runs the
town, and to a research programme nobody is supposed to know about.

> **Status: Milestone 1 (Phases 1–3), Phase 4 (Chapter 1), Phase 5 (combat and
> enemies), Phase 6 (inventory and quests), Phase 7 (save system), Phase 8a (weather,
> vehicles, industrial district, Blackwood Research), Phase 8b (school, hospital, Cedar
> Lake, the abandoned camp, traffic, pedestrians) and Phase 9a (Chapters 2 and 3),
> version 0.8.0.**
> The code is complete for these phases and passes the project's static checker. It is
> written without access to Roblox Studio.
> - **Tested in Studio (by the user):** the unit tests up to Phase 4 (83 passed),
>   Chapter 1 (steps 1 to 7), Phase 5 combat, multiplayer (Local Server) and gamepad,
>   and Phase 8b ("everything runs smoothly"); from Phase 6 only that the inventory opens
>   with the gamepad and the journal with J.
> - **Not confirmed yet:** whether the Phase 8b report also covered phone, Phase 6,
>   Phase 7 (saves, the real DataStore) and Phase 8a (weather, driving, the east of the
>   map, security cameras).
> - **Not tested at all:** **Phase 9a** (Chapters 2 and 3, Arthur's workshop, the
>   Gazette, the ridge compound) and its unit tests.
>
> Run the test plan in [docs/TESTING.md](docs/TESTING.md) and see
> [docs/BUGS.md](docs/BUGS.md).

The game is **German first, English second**; players pick the language in the settings
(or "Automatic" from their Roblox locale), and players with different languages can play
together.

## What is in Phase 9a

| Area | Implemented |
| --- | --- |
| The night after Chapter 1 | Go home and sleep: the party votes on the couch, and the story moves to Friday morning |
| Chapter 2 *Der erste Hinweis* [The First Clue] | Bring Ethan's phone to Arthur; a cutscene restores the recording (a tone every 7.3 seconds: built, not natural); ask around town: the Gazette archive (Dana Whitlock), Officer Cole, Ethan's mother Laura at the hospital; report back; Arthur drives the party into the forest at night |
| Chapter 3 *Der Wald* [The Forest] | Find Ray Dawes in his hidden camp; follow Survey Line 9 to Northfield's vent compound on the ridge; watch a man in pyjamas walk through the gate into the lift; sneak in for the intake log (Ethan is alive, on Level B); meet Arthur at the lookout; free roam until Chapter 4 |
| New places | Arthur's radio and TV repair shop with workshop and antenna mast (enterable); the Gazette's newsroom and archive (enterable); the vent compound cut into the ridge (fence, gatehouse, lift house with roller door, roof stacks, guards) |
| Story content | 5 new NPCs (Dana, Cole, Laura, Dawes, the man in pyjamas), 9 party conversations with choices that set flags and Arthur's trust, 6 documents, 4 cutscenes with chapter cards, all in German and English |
| Saves | 5 new checkpoints; continuing puts the world back (open doors, the restored recording, where the party stands) |
| Studio testing | `Debug.StartAtCheckpoint` starts at any checkpoint with the flags a party has there; `Debug.SpawnAtRidge` |

Placeholders: the photo in Arthur's frame, the new sounds and the compound's ambience
(ASSETS.md). The lift goes nowhere yet (Chapter 4). Not tested in Studio (BUGS B-047 to
B-051).

## What is in Phase 8b

| Area | Implemented |
| --- | --- |
| Pine Street | A new street south from Main Street to a turning circle, with sidewalks, crosswalks, a stop sign and street lights |
| Blackwood High School | Main building, gym, football field with bleachers, scoreboard and light masts, flagpole, letter board ("no classes this week"), school buses, parking (outside only, locked) |
| Northfield County Hospital | Main block with rooftop letters, helipad and beacon, main entrance, emergency department with ambulance bay and ambulance, staff parking, service yard (outside only, locked) |
| Cedar Lake | Gravel road from Main Street, trailhead with kiosk (Clara's missing poster), vault toilet and trail, a terrain lake with dock and rowboat, a campsite |
| The abandoned camp | Somebody's hideout deep in the forest: locked trailer, radio mast, lean-to, trip line; reached by a faint path from the logging road (the story comes in Chapter 3) |
| Traffic | A few cars by time of day on two loops through town and out on Route 9: right-hand traffic, speed limits, stop signs and giving way, stopping for players, vehicles, pedestrians and each other, headlights at night. The server decides, every client draws the same car in the same place |
| Pedestrians | Townspeople on the sidewalks by day (almost nobody at night): they walk, stop, cross on the crosswalks, and say a line when you talk to them (speech bubble, German or English) |

Placeholders: all new places are blockout geometry, the lake ambience and the car engine
have no sound, pedestrians are colour-only figures (ASSETS.md). Tested in Studio by the
user (BUGS, "Closed by the user's Phase 8b test").

## What is in Phase 8a

| Area | Implemented |
| --- | --- |
| Weather | Rain and thunderstorms join the weather cycle: rain around the camera that stops under roofs, lightning flashes, thunder that arrives later the further away the strike was. Guards see and hear less in rain. Both effects can be switched off in the settings |
| Vehicles | A drivable pickup for four (driver + three passengers) at the house on Maple Street, downtown and the sawmill. Gas, brake, steering, horn, headlights at night, speedometer, a vehicle camera; jump to get out. The engine is loud enough for guards to hear |
| Route 9 | Main Street continues east as a county road to the washed-out bridge |
| Industrial district | The old sawmill, the substation, two warehouses, a rail siding with freight cars and the signal box (all locked) |
| Blackwood Research | Northfield Energy's fenced campus: gate checkpoint with booth, barrier and guard, two patrols round the fence, five sweeping security cameras that raise the alarm and send the guards, main building, Lab B, car park, radio mast. Outside only: the way in is Chapter 4 |

Placeholders: all new sounds are silent slots, the rain uses a stand-in texture, and the
vehicle is primitive blockout geometry (ASSETS.md). Whether the pickup drives and steers
the right way round could not be checked without Studio (BUGS B-034).

## What is in Phase 7

| Area | Implemented |
| --- | --- |
| Saving | One save per player (Roblox DataStore): settings including the language, inventory, equipped weapon, flashlight charge, rewards received, story progress. Autosave every 2 minutes, on leaving and on shutdown |
| Safety | Session lock against two servers writing the same save, versioned format with migrations, retries with backoff; a save that cannot be loaded is never overwritten (the player gets a message and can rejoin) |
| Story | Checkpoints: the end of Chapter 1 is the first. The party's progress is saved for every player who was there; players who are further along keep their own |
| Main menu | *Fortsetzen* [Continue] from the host's save (no intro, the world as the party left it) and *Neues Spiel* [New game] with a confirming second click |
| Rewards | Each side quest reward once per player, even if the quest is played again |
| Studio | An in-memory mock store by default; the real store with one setting (SETUP.md) |

Not saved yet: progress inside a chapter (the chapter restarts, items are kept) and
keybinds (there is no rebinding menu yet). See BUGS B-029 to B-032.

## What is in Phase 6

| Area | Implemented |
| --- | --- |
| Inventory | Per player: 8 slots, stacks, five categories (weapons, tools, medicine, supplies, important items), a screen of its own (I / D-pad left / touch button) with a slot grid and Use, Equip and Drop |
| Items | Flashlight and batteries (now items; an empty light loads a battery when you press F), bandages and first aid kits (timed use, cancelled by damage, quick heal on H / Y), a crowbar as a melee weapon that also pries locked doors |
| Party items | Story items (Ethan's phone, Millie's crate) belong to the whole party, take no slot and cannot be dropped |
| Quests | Side quests next to the main quest, started by places, dialogue or the story, with rewards for every player; two side quests in Chapter 1: *Millies Lieferung* and *Das Büro an Schacht 2* (a new enterable site office with a document) |
| Dialogue | Choices can depend on items and quests; dialogue can start quests and take or give items |
| UI | The journal as a screen of its own (J): a notebook with tasks, side quests and documents; use progress bar, side quests on the HUD, tips for the inventory, healing and the crowbar |

Placeholders: no item animations or icons, item models are primitive parts, the new sound
slots are empty.

## What is in Phase 5

| Area | Implemented |
| --- | --- |
| Melee | Light and heavy punches, block (frontal, costs stamina, can break), dodge with a short invulnerability window, cooldowns and stagger; every hit decided by the server |
| Guards | Three Northfield security guards at the new site *SCHACHT 2* (*Shaft 2*) near the lookout: patrols, investigating noises, alarm, chase, baton attacks, search, return, knockout |
| Stealth | Guards see less at night and crouching players later; a lit flashlight or floodlights give you away; footsteps are loud when sprinting and quiet when crouching |
| Co-op | Shared guard health, target choice among all players, downed state with hold-to-revive, bleed-out, party wipe resets the guards |
| UI | "?" / "!" markers, guard names and health bars, downed screen with countdown, "DOWN" in the party list, combat tips, combat touch buttons near guards |

Placeholders: the combat poses are code-driven (no animations yet) and combat sounds are
empty slots. Guards appear after Chapter 1 (or from the start with a Studio debug switch,
see TESTING.md).

## What is in Phase 4

| Area | Implemented |
| --- | --- |
| Main menu and lobby | Loading screen, main menu over a camera flight, party list with host and ready states, host start or all-ready countdown, settings from the menu |
| Late join | Recap of the story so far in the menu, Join button, spawn next to a teammate, joins running cutscenes and party conversations |
| Cutscenes | Data-driven camera timelines rendered in sync on every client from the server's start time; letterbox, fades, captions, chapter cards; skip by vote of all players |
| NPCs | Arthur Blackwell and Millie (placeholder looks), walking, facing players, names that change when the party learns them |
| Dialogue | Party conversations with continue-by-all and timed choice votes (tie to the host), personal conversations, effects such as flags and trust |
| Quests | QuestService v1: one party quest with multi-step objectives, events in any order, HUD, journal and recap from the same state |
| Chapter 1 | Intro cinematic, Ethan's note, the lookout, Ethan's phone, the ranger log, the signal event (radio, padlock, flicker), Arthur's arrival and conversation, ending cutscene, free roam afterwards |
| Tutorial | One-time tips for movement, flashlight, interaction, sprint, journal, crouch and camera, for keyboard, gamepad and touch |
| Localization | Every text in German and English, live language switch, checked by the static checker |

No sounds play yet (empty audio slots), and the NPCs have no faces or clothing yet
(see [docs/ASSETS.md](docs/ASSETS.md)).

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
| Story | Readable documents (note, newspaper, poster, notice, log), replaced in Phase 4 by the full Chapter 1 |
| Multiplayer | Up to 4 players, host tracking, shared objectives and flags (late-join safe), every client request rate limited and validated on the server |

Not done yet, but planned: vehicles, the rest of the map and Chapters 2–6. See [docs/ROADMAP.md](docs/ROADMAP.md).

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
| Interact / talk / revive (hold) | E | X | Tap the prompt |
| Light attack | Left mouse button | R1 | Button (near guards) |
| Heavy attack | Right mouse button | R2 | Button (near guards) |
| Block (hold) | Q | L1 | Button (near guards) |
| Dodge | R (+ direction) | L2 | Button (near guards) |
| Inventory | I | D-pad left | Button |
| Journal | J | D-pad left, then R1 | Button |
| Heal (best medical item) | H | Y | Button (when hurt) |
| Pause / settings | P | D-pad right | II button |
| Dialogue: continue | E, Space, Enter, click | A | Tap the panel |
| Dialogue: choose | 1–4, click | D-pad + A | Tap |
| Skip cutscene (vote) | Hold Space or Enter | Hold A | Tap the button |

## Repository layout

```
default.project.json   Rojo project (the place's structure)
src/shared             ReplicatedStorage.Shared: config, data, pure modules, remote definitions
src/server             ServerScriptService.Server: services, interaction handlers, world builder
src/client             StarterPlayerScripts.Client: controllers, UI, network client
src/first              ReplicatedFirst: loading screen
src/character          StarterCharacterScripts: replaces the default health regen
tests                  ServerStorage.Tests: unit specs, run automatically in Studio
tools/luau_check.py    Static checker (syntax, requires, remotes, exports, localization keys, sounds) usable without Roblox
docs/                  Architecture, setup, testing, roadmap, TODO, bugs, assets, story bible
```

## Documentation

- [docs/SETUP.md](docs/SETUP.md): toolchain, building, Studio settings, baking the world
- [docs/TESTING.md](docs/TESTING.md): the test plan (in German) for Milestone 1 and Phases 4 to 6, single and multi-client
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how the code is organised and why
- [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md): authority model, party state, limitations
- [docs/ROADMAP.md](docs/ROADMAP.md), [docs/TODO.md](docs/TODO.md), [docs/BUGS.md](docs/BUGS.md)
- [docs/ASSETS.md](docs/ASSETS.md): every placeholder and what must replace it
- [docs/STORY_BIBLE.md](docs/STORY_BIBLE.md): canon, characters, reveal schedule, endings
