# TODO

## Now: playtest Milestone 1, Phase 4 and Phase 5

- [ ] Install the toolchain (`rokit install`), build, and open in Studio (SETUP.md).
- [x] Chapter 1 in single player (steps 1 to 7), world, flashlight, unit tests (83/83).
- [ ] Run the rest of TESTING.md: 2–4 clients, phone and gamepad emulation, German and
      English. Log bugs.
- [ ] Phase 5 playtest (TESTING.md "Kampf und Wachen" and "Am Boden und Wiederbeleben"):
  - [ ] Unit tests: all 14 test files pass.
  - [ ] Guards patrol without getting stuck (`Debug.TraceEnemies`) (B-019).
  - [ ] Sneaking at night feels fair: tune `Data/Enemies` Vision and Hearing.
  - [ ] Punch, block and dodge timing; tune `Config/Combat`.
  - [ ] Downed, revive, bleed-out and party wipe with 2 clients; watch for
        `[Revive] the server saw no hold start` (B-021).
  - [ ] Placeholder poses look acceptable (B-018); combat touch buttons (B-022).
- [ ] Run `selene src tests` and `stylua --check src tests`, and fix findings.
- [ ] Review and adjust the cutscene shots (menu, intro, chapter 1 ending) (B-009).
- [ ] Check NPC rigs and animations (B-010); Arthur's walk up the logging road.
- [ ] Tuning pass in Studio:
  - [ ] Night brightness and fog density (navigable, not pitch black).
  - [ ] Flashlight range and angle.
  - [ ] Walk, sprint and crouch speeds; stamina drain and regen.
  - [ ] Camera shoulder offset; bobbing amplitude.
  - [ ] Dialogue reading times and the signal event's pacing.
- [ ] Check part count and frame time in the forest (MicroProfiler). Reduce the tree grid
      density or switch trees to meshes if needed.
- [ ] Verify StreamingEnabled behaviour: walk to the lookout and back. Lights, prompts
      and doors must work after streaming in again. Menu streaming without a character
      (B-015).
- [ ] Choose and verify audio assets (ASSETS.md) and fill in `Config/Audio`, especially
      the signal event.
- [ ] Clothing, faces and hair for Arthur and Millie (ASSETS.md).

## Next: Phase 6 (inventory and quests), after the playtest

- [ ] InventoryService: per-player inventory with capacity, categories, protected quest
      items and item use; the flashlight and batteries move in.
- [ ] Medical supplies (healing items).
- [ ] Melee weapons as items (e.g. a crowbar), using the Phase 5 attack pipeline.
- [ ] Side quests and rewards on QuestService.
- [ ] Server position correction once there is playtest data (BUGS B-002, B-004).
- [ ] B-013: add players to a running party conversation when their personal one ends.

## Later

- [ ] Real combat animations and sounds (B-018, ASSETS.md).
- [ ] Sound occlusion and hiding spots for stealth, if playtests ask for them (B-020).
- [ ] Phase 7: DataService (MULTIPLAYER.md persistence plan); persist settings (language!)
      and keybinds; "Continue" in the main menu; restarting the story.
- [ ] Controls menu with rebinding (`InputController.Rebind` exists).
- [ ] Map UI (needs a map render or illustrated map asset).
- [ ] Replace blockout primitives with meshes (ASSETS.md), then bake the world.
