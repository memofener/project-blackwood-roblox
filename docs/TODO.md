# TODO

## Now: playtest Milestone 1 and Phase 4

- [ ] Install the toolchain (`rokit install`), build, and open in Studio (SETUP.md).
- [ ] Run TESTING.md: single player, 2–4 clients, phone and gamepad emulation, German
      and English. Log bugs.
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

## Next: Phase 5 (combat and enemies), after the playtest

- [ ] CombatService (server-authoritative melee) and EnemyService (AI state machine) with
      Northfield security guards first; hearing reduced by crouching (makes Arthur's advice
      a mechanic, B-012).
- [ ] Downed / revive for parties; server position correction (BUGS B-002, B-004).
- [ ] B-013: add players to a running party conversation when their personal one ends.

## Later

- [ ] Phase 6: InventoryService (move flashlight and batteries in), medical items, side quests.
- [ ] Phase 7: DataService (MULTIPLAYER.md persistence plan); persist settings (language!)
      and keybinds; "Continue" in the main menu; restarting the story.
- [ ] Controls menu with rebinding (`InputController.Rebind` exists).
- [ ] Map UI (needs a map render or illustrated map asset).
- [ ] Replace blockout primitives with meshes (ASSETS.md), then bake the world.
