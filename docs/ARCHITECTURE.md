# Architecture

## Principles

1. **The server decides, clients present.** Clients send *intent* ("I want to sprint", "I
   pressed the flashlight key"). The server validates it and publishes *results*
   (stamina, battery, door state, objective). No client value is trusted for damage,
   inventory, quest progress, rewards or position-based actions.
2. **Multiplayer is the default case.** A single player is a party of one. Shared state
   (objective, story flags, doors, pickups) lives on the server and replicates to everyone,
   including late joiners.
3. **Data and tuning live outside code.** `Shared/Config/*` holds balancing values,
   `Shared/Data/*` holds content (documents, objectives, zones, layout). Systems read
   them; designers can change them without touching logic.
4. **Small modules with one job each.** Pure logic (stamina, rate limiting, validation,
   clock maths, wall cutting) is separate from Roblox side effects so it can be unit tested.
5. **Streaming-aware.** `StreamingEnabled` is on. Clients never assume a world instance
   exists; tag-driven systems register instances as they stream in and forget them when
   they stream out. Party UI reads `Player` attributes, which always replicate, instead of
   characters.

## Place structure (Rojo, `default.project.json`)

```
ReplicatedFirst
  LoadingScreen (LocalScript)              src/first
ReplicatedStorage
  Shared                                   src/shared
    Config/      tuning (Game, Movement, Camera, Flashlight, Interaction, Environment, Audio, Settings, Keybinds)
    Data/        content (WorldLayout, Zones, Documents, Objectives)
    Modules/     pure helpers (Signal, Trove, Guard, RateLimiter, StaminaModel, ZoneQuery, EnvironmentMath)
    Net/Remotes  every network message, its direction, rate limit and argument validators
    Constants    tag, attribute and instance names shared by both sides
  Remotes        (created at runtime by NetServer)
  SessionState   (created at runtime by SessionService; party state as attributes)
ServerScriptService
  Server                                   src/server
    Main          bootstrap: require -> Init all -> Start all
    TestRunner    Studio only: runs ServerStorage.Tests
    Net/NetServer remote creation + security pipeline
    Services/     ZoneService, SessionService, WorldService, EnvironmentService, PlayerService,
                  MovementService, FlashlightService, InteractionService
    Interactions/ Door, LightSwitch, Pickup, Readable (handlers for InteractionService)
    World/        WorldBuilder + Builder/ (primitives, walls, structures, props, nature, terrain)
                  + Layout/ (Streets, Downtown, Residential, Forest)
ServerStorage
  Tests          src: tests/ (TestKit + *.spec)
StarterPlayer
  StarterPlayerScripts/Client              src/client
    Main          bootstrap (same pattern as the server)
    Net/NetClient
    Controllers/  Settings, Input, Audio, Interaction, UI, Movement, Camera, Flashlight, Environment
    UI/           Theme, Create, Hud, Notifications, DocumentReader, PauseMenu, DeathScreen, Components/
  StarterCharacterScripts/Health           src/character (disables default regeneration)
Workspace
  World          generated at runtime (or baked, see SETUP.md)
```

This follows the suggested structure from the brief, with a few changes for clear reasons:

- **No StarterGui ScreenGuis.** UI is built in code by `UIController`, so it is versioned,
  reviewable and themeable from one place (`UI/Theme`).
- **`Remotes` and `SessionState` are created at runtime** from `Shared/Net/Remotes` and
  `SessionService`, so there is a single source of truth.
- **The world is code-generated for now.** See "World generation" below.

## Lifecycle

Server and client both use the same bootstrap. Every service or controller is a
ModuleScript with optional `Init()` and `Start()`:

- `Init()` runs for every module first, in the listed order. It is synchronous: create
  instances, register remotes, connect signals.
- `Start()` runs afterwards, each in its own thread. It may yield: world generation,
  loops, waiting for replication.

Errors in one module's `Init` or `Start` are caught and logged without stopping the others.

**Server order:** NetServer → ZoneService → SessionService → WorldService →
EnvironmentService → PlayerService → MovementService → FlashlightService →
InteractionService.

**Player spawn:**

1. `PlayerService` waits for `WorldService` to be ready.
2. It streams the area around the spawn point for that player, then loads the character.
3. It positions and configures the character and fires `CharacterReady`.
4. Other services subscribe to `CharacterReady`, not `CharacterAdded`, so they always
   receive a configured, placed character.

## Networking and security

All messages are declared in `Shared/Net/Remotes.luau`:

| Remote | Direction | Kind | Rate (burst, per s) | Validation |
| --- | --- | --- | --- | --- |
| RequestMovementState | client → server | RemoteEvent | 10, 8 | one of Walk / Sprint / Crouch |
| ReportJump | client → server | RemoteEvent | 3, 2 | no arguments |
| ToggleFlashlight | client → server | RemoteEvent | 4, 4 | no arguments |
| ReportLook | client → server | UnreliableRemoteEvent | 20, 15 | unit Vector3 (±0.05) |
| Notify | server → client | RemoteEvent | | |
| OpenDocument | server → client | RemoteEvent | | |
| PlaySound | server → client | RemoteEvent | | |

`NetServer.On(name, handler)` wraps every client → server handler in three steps:

1. **Rate limit.** A token bucket per player per remote.
2. **Argument validation.** `Guard` validators, one per argument. Extra arguments,
   NaN, infinity and wrong types are rejected.
3. **Error isolation.** The handler runs in a `pcall`.

Rejected calls are dropped and logged, throttled per player per remote, and counted per
player for future moderation.

**Interactions** go through ProximityPrompts, which Roblox triggers on the server.
`InteractionService` still re-validates:

- The player has a living character.
- The distance is within range, plus a latency tolerance.
- The player's own cooldown has passed.
- The object is not busy, for example a door mid-swing.

Handlers then do the work: door tween, battery charge, document open plus party effects.

**Where clients are trusted (by necessity) and how that is limited:**

- **Character movement.** Each client simulates its own character's physics (a Roblox
  platform constraint). The server enforces WalkSpeed per state and runs a speed
  plausibility check. That check only logs for now (see BUGS.md / TODO.md).
- **Flashlight aim.** Only a unit direction is accepted. It is purely visual.

## Replication model

| State | Where it lives | Why |
| --- | --- | --- |
| Health, stamina, battery, movement state, zone | `Player` attributes | Replicate to everyone even when the character is streamed out, so the party UI keeps working |
| Flashlight on, look direction | Character attributes | Only meaningful while the character is visible |
| Clock, weather, world ready | `Workspace` attributes | Global; clients extrapolate the clock, so there is no per-frame traffic |
| Objective, story flags, host | `ReplicatedStorage.SessionState` attributes | Party-wide and late-join safe |
| Doors, pickups, lights | The instances themselves | Normal replication |

## World generation

`World/WorldBuilder.Build()` builds the blockout from the layout modules:

1. Terrain comes first: grass base, forest floor, logging road, mounds and edge hills.
   `TerrainBuilder` records mounds analytically, so trees are placed on the surface
   without raycasts.
2. Parts are built into an **unparented** folder, which is parented to Workspace once at
   the end. That gives one replication burst, and tag signals fire only when the world is
   complete.
3. Each area has its own seeded `Random` stream. The same world appears on every server,
   and editing one area does not reshuffle the others.

Builders are layered:

- `Primitives` provides parts with performance defaults: anchored, `CanTouch` off, and
  decorative parts with no collision, queries or shadows.
- `Wall` cuts openings out of walls with tested maths.
- `Structures` builds solid or enterable buildings.
- `Props`, `Nature` and `Interactive` add furniture, vegetation and tagged interactables.
- `Layout` modules describe places.

`WorldLayout` holds the anchor coordinates that both the builder and `Zones` use, so a
moved building keeps its zone.

This is a **blockout**: real meshes replace primitives over time (ASSETS.md). The bake
workflow in SETUP.md lets designers move to hand-built geometry without code changes.

## Client presentation

| Controller | Responsibility |
| --- | --- |
| `SettingsController` | Validated live settings and a `Changed` signal |
| `InputController` | Named actions via ContextActionService: keyboard, gamepad and touch buttons; gameplay input is suspended while menus are open |
| `CameraController` | Wraps the default camera (keeps its input, occlusion and zoom). Adds first / third person, shoulder offset, crouch, FOV, bobbing, shake and first-person body visibility. Render order: Camera−1 undo, Camera default, Camera+1 effects, Camera+2 flashlight aim |
| `MovementController` | Sprint and crouch with prediction and server reconciliation; jump reporting |
| `FlashlightController` | Local aim, throttled look reports, remote beam smoothing, low-battery flicker |
| `InteractionController` | Custom prompt UI and touch / click forwarding |
| `EnvironmentController` | Lighting from the clock and weather, zone fog, night, flicker and blink lights |
| `AudioController` | One-shots, zone ambience crossfades, volumes (asset IDs pending) |
| `UIController` | ScreenGui, HUD wiring, notifications, document reader, pause menu, death screen, modal handling |

## Conventions

- **Names:** Services are `*Service` (server), controllers are `*Controller` (client).
  Attribute and tag names come from `Shared/Constants`, never string literals.
- **Config values** are named with units in comments (studs, seconds, studs/s).
- **Files:** `*.server.luau` is a Script, `*.client.luau` a LocalScript, `*.luau` a ModuleScript.
- **Statements:** never start a statement with `(`. Luau may read it as a call on the
  previous line; the checker enforces this.
- **Tests:** a spec is `tests/<Name>.spec.luau` returning `function(t)`
  (`t.describe`, `t.it`, `t.expect`).
