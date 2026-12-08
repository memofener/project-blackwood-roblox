# TODO

## Now: playtest Phase 6

- [ ] Phase 6 playtest (TESTING.md "Inventar, Gegenstände und Nebenaufgaben" and
      "Inventar und Nebenaufgaben in der Gruppe"):
  - [ ] Unit tests: all 16 test files pass (new: `InventoryModel`, `QuestLogic`, more
        `DataConsistency` cases).
  - [x] Inventory opens with the gamepad (user's test).
  - [ ] Inventory screen with I (fix for the camera's zoom key), slot grid, Use / Equip /
        Drop, party items (B-028 on phone and gamepad).
  - [ ] Journal screen: J, L1 / R1, touch button, documents open above it and return.
  - [ ] Healing with H / Y and the touch button; interruption by damage.
  - [ ] Loading batteries with F when the light is empty.
  - [ ] Crowbar: in the hand, damage, prying the site office open.
  - [ ] Both side quests, their rewards, the journal and the HUD; Millie's crate in
        both orders.
  - [ ] Dropped items in awkward places (B-026).
  - [ ] Two clients: party items, shared side quests, rewards for everyone, late join.
- [ ] Tune `Config/Inventory` (slots, use speed) and `Data/Items` (heal amounts, use
      times, crowbar damage) by feel.

## Still open from earlier phases

- [x] Chapter 1 in single player (steps 1 to 7), world, flashlight, unit tests (83/83).
- [x] Phase 5 combat and guards, multiplayer (Local Server) and gamepad (user's test).
- [ ] Phone (Studio device emulation): touch buttons for combat (B-022), inventory and
      healing, all layouts in German (B-014).
- [ ] Install the toolchain (`rokit install`), build, and open in Studio (SETUP.md).
- [ ] Run `selene src tests` and `stylua --check src tests`, and fix findings.
- [ ] Review and adjust the cutscene shots (menu, intro, chapter 1 ending) (B-009).
- [ ] Check NPC rigs and animations (B-010); Arthur's walk up the logging road.
- [ ] Tuning pass in Studio:
  - [ ] Night brightness and fog density (navigable, not pitch black).
  - [ ] Flashlight range and angle.
  - [ ] Walk, sprint and crouch speeds; stamina drain and regen.
  - [ ] Camera shoulder offset; bobbing amplitude.
  - [ ] Dialogue reading times and the signal event's pacing.
  - [ ] Guards: vision and hearing (`Data/Enemies`), punch / block / dodge timing
        (`Config/Combat`); watch for stuck guards with `Debug.TraceEnemies` (B-019).
- [ ] Check part count and frame time in the forest (MicroProfiler). Reduce the tree grid
      density or switch trees to meshes if needed.
- [ ] Verify StreamingEnabled behaviour: walk to the lookout and back. Lights, prompts
      and doors must work after streaming in again. Menu streaming without a character
      (B-015).
- [ ] Choose and verify audio assets (ASSETS.md) and fill in `Config/Audio`, especially
      the signal event.
- [ ] Clothing, faces and hair for Arthur and Millie (ASSETS.md).

## Next: Phase 7 (save system), after the Phase 6 playtest

- [ ] DataService as planned in MULTIPLAYER.md: per-player keys, session locking,
      versioning and migrations, retries with backoff, autosave, `PlayerRemoving` and
      `BindToClose`, a Studio mock store.
- [ ] Save the inventory (B-027), the equipped weapon, battery charge, settings
      (language!) and keybinds.
- [ ] Idempotent rewards: record each reward id in the player's data before granting.
- [ ] "Continue" in the main menu; restarting the story.
- [ ] Server position correction once there is playtest data (BUGS B-002, B-004).
- [ ] B-013: add players to a running party conversation when their personal one ends.

## Later

- [ ] Real combat and item animations and sounds (B-018, B-025, ASSETS.md).
- [ ] Item icons for the inventory (ASSETS.md).
- [ ] Sound occlusion and hiding spots for stealth, if playtests ask for them (B-020).
- [ ] Controls menu with rebinding (`InputController.Rebind` exists).
- [ ] Map UI (needs a map render or illustrated map asset).
- [ ] Replace blockout primitives with meshes (ASSETS.md), then bake the world.
