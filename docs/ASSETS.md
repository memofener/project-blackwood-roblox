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
| BatteryPickup | Batteries rattling, a plastic click. Also plays when batteries are loaded into the flashlight from the inventory |
| DoorOpen, DoorClose, DoorLocked | Wooden door creak, latch, a locked handle rattle |
| LightSwitch | Wall switch |
| HeavyBreathing, Heartbeat | Exhaustion and fear layers (not triggered yet; planned for the audio pass) |
| ItemPickup | Picking up a story item (Ethan's phone): cloth, plastic, a short low tone |
| SignalHum | The ECHO signal: a deep, slowly swelling hum, 8–10 s, positional at the tower cab |
| RadioStatic | An old radio switching on by itself: click, static, a tone "held too long" |
| PadlockBreak | A padlock springing open and dropping on wooden boards |
| DialogueBlip | Very soft tick when a new conversation line appears |
| ChapterCard | Low, dark sting under the chapter title card (2–3 s) |
| Swing, HeavySwing | Air whoosh of a punch; a heavier, slower whoosh with an effort grunt |
| PunchHit, HeavyHit | Dull body impact; a heavier impact |
| BlockImpact, BlockBreak | Forearm block thud; a block giving way (stumble) |
| Dodge | Quick footstep scuff and cloth movement |
| BatonHit | Rubber or polymer baton hitting a body |
| GuardSuspicious, GuardAlert | A short murmur ("Hm?"); a sharp shout (no language-specific words, or one per language) |
| GuardKnockout | A body falling on gravel |
| PlayerDowned, Revived | A heavy fall and pained breathing; a deep breath in |
| CrowbarHit | A steel bar hitting a body; heavier and more metallic than PunchHit |
| PryOpen | A crowbar levering a sheet-metal door: creak, a lock snapping, the door scraping open |
| ItemEquip | Picking a tool off the belt: leather, a metal clink |
| UseMedical | Unrolling and tearing a bandage, a first aid kit's zipper |
| Music (none yet) | Menu theme and an intro score would help the intro a lot; no slot exists yet |
| Ambience: Default, Downtown, MapleStreet | Night town: distant traffic, buzzing lights, a dog far away |
| Ambience: Forest, LoggingRoad | Wind in conifers, crickets, owl, branches |
| Ambience: RangerLookout | Wind, creaking tower, a faint electrical hum (story signal) |
| Ambience: Interior | Room tone, fridge hum, clock |
| Ambience: NorthfieldSite | Generator drone, floodlight buzz, wind through the chain-link fence |
| ThunderNear, ThunderFar (Phase 8a) | A sharp crack with a long rumble; a distant, low rolling rumble. Both 4–8 s, mono, not positional (the client sets volume by distance) |
| Loop: Rain (Phase 8a) | Steady rain on leaves and asphalt, seamless loop. Quieter indoors (the client turns it down) |
| Loop: Engine (Phase 8a) | Idling pickup engine, seamless loop; the client raises pitch and volume with speed |
| VehicleHorn, VehicleDoor (Phase 8a) | An old pickup's horn (about 0.6 s); a car door closing |
| CameraSpotted, CameraAlarm (Phase 8a) | A short electronic double beep; a siren or klaxon of 2–3 s, positional at the camera |
| Ambience: Industrial (Phase 8a) | Transformer hum, wind, a distant freight car creaking |
| Ambience: ResearchSite (Phase 8a) | Floodlight buzz, ventilation drone, a faint radio crackle |
| Ambience: Lake (Phase 8b) | Water lapping at the dock, frogs and crickets, a loon far off, wind in reeds |
| Traffic (Phase 8b, **no slot yet**) | The traffic cars are silent. A car engine loop that `TrafficController` could attach to each car (pitch by speed) would be the first addition |
| Pedestrians (Phase 8b, **no slot yet**) | They talk in speech bubbles only; footsteps and short voice "barks" would help |
| RestoredSignal (Phase 9a) | Ethan's restored recording on Arthur's speakers, about 13 s: tape hiss, wind and footsteps, then a low tone that repeats exactly every 7.3 s, a faint carrier under it, a few whispered words (no clear language), an idling engine, a shout cut off. Positional at the workbench |
| TinCans (Phase 9a) | Dawes' trip line: tin cans on a string rattling against each other, 1–2 s |
| GateMotor (Phase 9a) | An electric gate or roller door motor: a start clunk, a steady whine for about 3 s, a stop clunk |
| Ambience: RidgeSite (Phase 9a) | The vent compound: a deep ventilation drone from the stacks, floodlight buzz, wind on the ridge, now and then a faint low hum |

## Geometry — blockout primitives

Everything in `src/server/World` is built from Parts, WedgeParts, cylinders and
sphere-mesh ellipsoids. Proportions, placement and lighting are intended to be final; the
geometry itself is meant to be replaced.

| Placeholder | Replace with |
| --- | --- |
| Pine and dead trees (`Nature.luau`) | MeshPart conifers in 3–4 variants with LODs. This is the largest part-count saving |
| Bushes, rocks, logs | MeshParts |
| Cars (`Props.ParkedCar`) | Vehicle meshes |
| Drivable pickup (`Builder/Vehicles.luau`, Phase 8a): chassis, body, cab, glass, bed, lights, cylinder wheels | A pickup mesh with separate wheel meshes. The physics (chassis, wheels, hinges, seats) stays; the body parts are welded and massless, so a mesh can replace them one to one |
| Furniture, appliances, shelves | MeshPart furniture kit |
| Building facades (`Structures.Solid`) | Modular facade kit (wall, window and door modules) |
| Street lights, poles, signs, hydrants | MeshParts |
| Lookout tower | Proper timber tower mesh |
| Northfield site (`Layout/NorthfieldSite.luau`): fence, headframe, office container (now enterable: desk, chair, radio, locker, clipboard), generator, floodlights, pickup | Industrial mesh kit (shared with the industrial district) |
| Industrial district (`Layout/Industrial.luau`, Phase 8a): sawmill hall, office, burner, log piles, substation (transformers, gantry), warehouses, rail track, boxcars, flatcar, signal box, utility poles | Industrial mesh kit; track and rolling stock meshes |
| Blackwood Research (`Layout/ResearchSite.luau`, Phase 8a): fence, gate, booth, canopy, barrier, main building, Lab B, radio mast, floodlights | Modern office facade kit, security gate kit |
| Security cameras (`Layout/ResearchSite.luau`): pole, mount, head box, lamp | A CCTV camera mesh split into the fixed mount and the turning head (the client turns the parts named `Head` and `Lamp`) |
| Items in the world (`Props.Bandage`, `Props.FirstAidKit`, `Props.Crowbar`, `Props.Crate`, `Props.BatteryPack`) | Small item meshes; the crate label is a `SurfaceGui` with a built-in font |
| Crowbar in the hand (`RigBuilder` prop `Crowbar`) | The same crowbar mesh, welded to the right hand |
| Dropped items (`Workspace.Drops`): a coloured block per item | The item's own mesh |
| Pine Street (`Layout/PineStreet.luau`, Phase 8b): Blackwood High School (main building, portico, gym, field with goals, bleachers, scoreboard, light masts, flagpole, letter board), school buses, Northfield County Hospital (main block, emergency department, canopies, helipad, rooftop letters, generator, oxygen tank), ambulance | Facade kits (school brick, hospital concrete), bus and ambulance meshes, sports field kit |
| Cedar Lake and the abandoned camp (`Layout/ForestLocations.luau`, Phase 8b): kiosk, vault toilet, bear bin, dock, rowboat, life ring, picnic tables, tents, fire rings, travel trailer, tarp, radio mast, clothes line, jerry cans | Camping and lake prop kit, a trailer mesh |
| Traffic cars (`TrafficService`, Phase 8b): the parked-car blockout with lamp lenses | Two or three car meshes (sedan, pickup, station wagon) with separate wheels |
| Arthur's workshop (`Layout/Workshop.luau`, Phase 9a): shop counter, radios, TVs, shelves, workbench, oscilloscope, tape deck, antenna mast with dipoles and guy wires, chain-link, the old pickup | Electronics prop kit (radios, TV sets, test gear), a lattice mast mesh |
| The Gazette interior (`Layout/Downtown.luau`, Phase 9a): desks, monitors, filing cabinets, corkboard, archive shelves; Officer Cole's patrol car (parked-car blockout with a light bar) | Office prop kit, a police car mesh |
| Vent 1 on the ridge (`Layout/RidgeSite.luau`, Phase 9a): chain-link fence and gate, gatehouse, lift house with roller door and cage, roof stacks, vent grilles, generator, crates, pipes, survey stakes, the fallen tree | Industrial mesh kit (shared with Shaft 2 and the industrial district), a roller door mesh, a fallen pine mesh |

## Textures and materials

**Arthur's photo (Phase 9a):** the picture in the frame on Arthur's workbench is a flat
coloured part named `Photo`. It should be a small photo of a girl of 17 with silver
headphones (Clara Reyes) that we own, as a `Decal` or `SurfaceGui` image on that part.

**Rain (Phase 8a):** `Config/Environment` Weather.Rain.Texture uses the built-in
`rbxasset://textures/particles/sparkles_main.dds` as a stand-in. Replace it with a thin,
vertical rain-streak texture (white on transparent, about 32×256) that we own.

Roblox built-in materials are used: Brick, Concrete, WoodPlanks, Asphalt, Slate,
Fabric, Metal, Glass, Neon, plus terrain Grass, LeafyGrass, Ground, Mud and Rock. A
`MaterialVariant` pack for asphalt, siding and wet concrete would add a lot of realism.

## NPCs and enemies — faceless placeholders

Arthur, Millie, the Northfield guards and the Phase 9a NPCs (Dana Whitlock, Officer
Cole, Laura Miller, Ray Dawes, the man in pyjamas) are R15 characters built from a
`HumanoidDescription` with **body part colours only** (colours stand in for clothes) and
simple primitive props (`Server/Modules/RigBuilder`: cap, apron, flashlight; for the
guards a dark cap with a gold band, a baton and a chest lamp). No clothing, face, hair or
accessory asset is referenced, so they have the default blank head.

| Needed | For |
| --- | --- |
| Clothing (shirts, pants) and hair accessories for Arthur (68, canvas work jacket, cap) and Millie (diner uniform) | Recognisable characters |
| Faces (dynamic heads or decals) | Close-ups in conversations and cutscenes |
| Security uniform (shirt with patch, trousers, belt) for the Northfield guards | Reading the guards as private security at a glance |
| Talking / gesture animations | Conversations (today they only stand and turn) |

**Pedestrians (Phase 8b)** are the same kind of figure with random skin, top and trouser
colours (`Config/Pedestrians`), sometimes a cap, at night a flashlight. Clothing and hair
variety would make them read as townspeople.

NPC and guard idle and walk use the IDs of Roblox's default `Animate` script
(`rbxassetid://507766388` idle, `rbxassetid://507777826` walk). They are expected to work
for any R15 rig, but have not been verified in this place yet (BUGS.md).

## Cutscenes

Camera shots are code (`Shared/Data/Cutscenes.luau`), chosen from the world layout
coordinates. They have not been reviewed in Studio and will need adjusting once someone
looks at them (BUGS.md).

## Animations — none custom yet

| Needed | Used by | Current behaviour |
| --- | --- | --- |
| Crouch idle and walk | MovementController | Camera lowers; the avatar stands upright |
| Strafe left and right (third person) | Shoulder camera | Forward walk animation (BUGS B-006) |
| Flashlight hold (arm raised) | FlashlightController | Light comes from the head, no arm pose |
| Interact (reach, open door, pick up) | InteractionService | None |
| NPC talk, gestures, look-at | NPCService | NPCs stand idle and turn to face players |
| Punch (light, heavy), block, dodge, stagger | CombatController | Procedural placeholder poses: arm, waist and root joints bent from code (BUGS B-018) |
| Guard baton swing, hit reaction, knockout fall | CombatController / EnemyService | Arm-overhead placeholder pose; knockout is the Humanoid's physical fall |
| Downed crawl, revive (kneeling, helping up) | CombatController / Revive | Lying placeholder pose, legs keep walking; no revive animation |
| Guard look-around, investigate, radio call | EnemyService | Guards turn in place |
| Bandaging, using a first aid kit, loading batteries | InventoryService (character attribute `UsingItem`) | Progress bar and slowed walking only (BUGS B-025) |
| Crowbar swing (one-handed weapon) | CombatController | The punch placeholder poses, with the crowbar in the hand |
| Prying a door open | Door interaction | The door simply opens |

## UI

- **Fonts:** Roblox built-in fonts only: SpecialElite, Gotham, PatrickHand and Merriweather
  in the UI, plus Garamond on some shop signs.
- **Icons:** none yet. The HUD uses text labels; enemy markers are the text characters
  "?" and "!". The inventory screen (Phase 6) shows each item as a tile with a coloured
  square in place of an icon. An icon per item (flashlight, batteries, bandage, first
  aid kit, crowbar, Ethan's phone, Millie's crate) would replace those squares; bag and
  notebook icons would suit the touch buttons for the inventory and the journal. The map
  needs an icon set too.
- **Vignettes:** built from UIGradients, with no image assets.
- **Map:** needs an illustrated or rendered map image (not scheduled yet; was planned
  for Phase 6 but is not in the brief's Phase 6 scope).

## Fonts and text in the world

Signs use `SurfaceGui` with built-in fonts (`Primitives.Sign`), so no decals are needed.
Sign texts in the world stay English on purpose: Blackwood is a town in the United States.
Everything the UI shows is localized (German first, English second).
