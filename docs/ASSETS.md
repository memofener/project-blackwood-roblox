# Assets and placeholders

**Rule:** no external asset is used until its availability, permissions and
compatibility have been checked. Everything below is either generated from Roblox
primitives, terrain and built-in fonts, or an **empty slot** that the game handles safely.

## Audio — all slots empty

`src/shared/Config/Audio.luau` lists every sound. Every `SoundId` is `""`. The audio
system runs and stays silent until IDs are filled in. Every sound must be one we own or
are licensed to use (Roblox-uploaded or Creator Store, with distribution allowed).

| Slot | What it should be |
| --- | --- |
| UIClick, UIOpen | Soft, low click; a menu "whoosh" no longer than 0.3 s |
| Notification | Subtle tick |
| ObjectiveUpdated | Short, low, ominous sting (1–2 s) |
| FlashlightClick | Mechanical switch click |
| PaperPickup | Paper rustle |
| BatteryPickup | Batteries rattling, a plastic click |
| DoorOpen, DoorClose, DoorLocked | Wooden door creak, latch, a locked handle rattle |
| LightSwitch | Wall switch |
| HeavyBreathing, Heartbeat | Exhaustion and fear layers (not yet triggered; Phase 5) |
| Ambience: Default, Downtown, MapleStreet | Night town: distant traffic, buzzing lights, a dog far away |
| Ambience: Forest, LoggingRoad | Wind in conifers, crickets, owl, branches |
| Ambience: RangerLookout | Wind, creaking tower, a faint electrical hum (story signal) |
| Ambience: Interior | Room tone, fridge hum, clock |

## Geometry — blockout primitives

Everything in `src/server/World` is built from Parts, WedgeParts, cylinders and
sphere-mesh ellipsoids. Proportions, placement and lighting are intended to be final; the
geometry itself is meant to be replaced.

| Placeholder | Replace with |
| --- | --- |
| Pine and dead trees (`Nature.luau`) | MeshPart conifers in 3–4 variants with LODs. This is the largest part-count saving |
| Bushes, rocks, logs | MeshParts |
| Cars (`Props.ParkedCar`) | Vehicle meshes (also used for drivable cars in Phase 8) |
| Furniture, appliances, shelves | MeshPart furniture kit |
| Building facades (`Structures.Solid`) | Modular facade kit (wall, window and door modules) |
| Street lights, poles, signs, hydrants | MeshParts |
| Lookout tower | Proper timber tower mesh |

## Textures and materials

Roblox built-in materials are used: Brick, Concrete, WoodPlanks, Asphalt, Slate,
Fabric, Metal, Glass, Neon, plus terrain Grass, LeafyGrass, Ground, Mud and Rock. A
`MaterialVariant` pack for asphalt, siding and wet concrete would add a lot of realism.

## Animations — none custom yet

| Needed | Used by | Current behaviour |
| --- | --- | --- |
| Crouch idle and walk | MovementController | Camera lowers; the avatar stands upright |
| Strafe left and right (third person) | Shoulder camera | Forward walk animation (BUGS B-006) |
| Flashlight hold (arm raised) | FlashlightController | Light comes from the head, no arm pose |
| Interact (reach, open door, pick up) | InteractionService | None |
| Combat set, hit reactions, downed and revive | Phase 5 | n/a |

## UI

- **Fonts:** Roblox built-in fonts only: SpecialElite, Gotham, PatrickHand and Merriweather
  in the UI, plus Garamond on some shop signs.
- **Icons:** none yet. The HUD uses text labels. The inventory and map (Phase 6+) need
  an icon set.
- **Vignettes:** built from UIGradients, with no image assets.
- **Map:** needs an illustrated or rendered map image (Phase 6).

## Fonts and text in the world

Signs use `SurfaceGui` with built-in fonts (`Primitives.Sign`), so no decals are needed.
