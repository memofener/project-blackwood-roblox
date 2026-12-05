# TODO

## Now: close Milestone 1

- [ ] Install the toolchain (`rokit install`), build, and open in Studio (SETUP.md).
- [ ] Run TESTING.md: single player, 2–4 clients, phone and gamepad emulation. Log bugs.
- [ ] Run `selene src tests` and `stylua --check src tests`, and fix findings.
- [ ] Tuning pass in Studio:
  - [ ] Night brightness and fog density (navigable, not pitch black).
  - [ ] Flashlight range and angle.
  - [ ] Walk, sprint and crouch speeds; stamina drain and regen.
  - [ ] Camera shoulder offset; bobbing amplitude.
- [ ] Check part count and frame time in the forest (MicroProfiler). Reduce the tree grid
      density or switch trees to meshes if needed.
- [ ] Verify StreamingEnabled behaviour: walk to the lookout and back. Lights, prompts
      and doors must work after streaming in again.
- [ ] Choose and verify audio assets (ASSETS.md) and fill in `Config/Audio`.

## Next: Phase 4 (story introduction)

- [ ] NPC framework: an NPC model spawner, idle and look-at behaviour, interaction
      handler `Talk`.
- [ ] Dialogue system: data-driven trees in `Shared/Data/Dialogue`, a server-driven
      conversation state, a dialogue UI, and party broadcast (everyone sees story
      dialogue; one speaker chooses, or a vote).
- [ ] Cutscene system: a server timeline, client camera tracks, a skip vote, and a
      late-join recap.
- [ ] Main menu: a party lobby screen before the first spawn.
- [ ] QuestService v1: replace `Objectives.AdvanceOn` with multi-step quests
      (*Find Ethan*: meeting place → investigate → find the phone → first clue →
      return to Arthur).
- [ ] Arthur Blackwell: introduction scene and tutorial dialogue that teaches the
      controls.
- [ ] Lookout investigation content: Ethan's phone (recording), the signal event, the
      first scare.

## Later

- [ ] Phase 5: CombatService and EnemyService, downed / revive, server position
      correction (BUGS B-002, B-004).
- [ ] Phase 6: InventoryService (move flashlight and batteries in), medical items, journal UI.
- [ ] Phase 7: DataService (MULTIPLAYER.md persistence plan); persist settings and keybinds.
- [ ] Controls menu with rebinding (`InputController.Rebind` exists).
- [ ] Map UI (needs a map render or illustrated map asset).
- [ ] Replace blockout primitives with meshes (ASSETS.md), then bake the world.
