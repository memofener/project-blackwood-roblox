# Setup and workflow

## Environment findings (start of the project)

| Question | Finding |
| --- | --- |
| Roblox Studio available? | No. Development happened in a Linux container without Studio, so nothing could be run or tested inside Roblox. |
| Rojo installed? | No. Installing Rojo and the Luau toolchain (Rokit, luau-lsp, selene, StyLua) inside the container was blocked by the environment's permission policy. The versions are pinned in `rokit.toml` for you to install locally. |
| Existing project? | No. The repository was empty. |
| Static verification | `tools/luau_check.py` (Python, no dependencies) checks every Luau file. See "Static checks" below. |

The workflow is therefore **Rojo-first**: all source lives in this repository as files, and
Studio is used to build, play and test.

## 1. Install the toolchain (once)

1. Install Roblox Studio.
2. Install [Rokit](https://github.com/rojo-rbx/rokit) by following its README.
3. Install the pinned tools from the repository folder:

   ```bash
   rokit install
   ```

   This installs `rojo` 7.7.1, `selene` 0.33.0 and `stylua` 2.6.0 (see `rokit.toml`).
4. Install the Rojo plugin for Studio:

   ```bash
   rojo plugin install
   ```

## 2. Build or sync the place

**Option A, one-off build:**

```bash
rojo build -o Blackwood.rbxl
```

Open `Blackwood.rbxl` in Studio. Build outputs are git-ignored.

**Option B, live sync (for development):**

```bash
rojo serve
```

In Studio, open a new **Baseplate**, delete the `Baseplate` part and the `SpawnLocation`,
then click **Rojo > Connect** in the plugin. Rojo applies the project's properties
(Lighting, StreamingEnabled and the rest) and keeps scripts in sync as you edit files.

**Without Rojo (fallback):** recreate the tree from `default.project.json` by hand:
create each script or ModuleScript with the same name and paste the file contents. A
`Foo.server.luau` file becomes a Script, `Foo.client.luau` a LocalScript and `Foo.luau` a
ModuleScript. Folders become Folders. This is slow and error-prone; use it only to look at
the project, not to develop.

## 3. Studio settings Rojo cannot set

Set these in **Game Settings** after the first build:

- **Places > Max Players: 4.** The co-op party size; `Config/Game.MaxPartySize` assumes 4.
- **Avatar > Avatar type: R15.** The first-person body visibility and camera code assume
  R15. R6 works but is untested.
- **Security > Enable Studio Access to API Services:** only needed to test saves with the
  real DataStore (Phase 7). By default Studio uses an in-memory mock store
  (`Config/Save.StudioStore = "Mock"`) and this can stay off. To test real saves: publish
  the place, switch this on and set `StudioStore = "DataStore"`. Studio then writes to
  the game's real store; switch back to `"Mock"` afterwards. With `"DataStore"` but no
  API access, every player is kicked after about 15 seconds with "could not be loaded"
  (nothing is overwritten).

Check these on Workspace and Lighting, which Rojo sets from the project file:

- `Workspace.StreamingEnabled` is **on** (min radius 96, target radius 448).
- `Lighting.Technology` is **Future**.

## 4. Play

Press **Play** (F5). In the Output window you should see:

```
[Server] Blackwood server started
[WorldBuilder] terrain ...s, ... parts, ... trees, total ...s
[WorldService] world generated in ...s
[Tests] N bestanden, 0 fehlgeschlagen (9 Testdateien)
```

The test output is German (like the game); failures are listed below the summary as
`FEHLER <file> > <group> > <test>: <message>`.

The loading screen stays up until the world is generated and the view behind the main
menu has loaded. Generation takes a few seconds; most of that is terrain and around 10,000
blockout parts.

Then follow the test plan in [TESTING.md](TESTING.md).

### Multiplayer in Studio

**Test > Clients and Servers > Local Server** with 2 to 4 players starts a server window
and one window per client. Use it for everything in the multiplayer section of the test
plan.

## 5. Static checks (without Roblox)

```bash
python3 tools/luau_check.py
```

It checks the following:

- Luau syntax structure and ambiguous-call pitfalls.
- That every `require` resolves inside the Rojo tree.
- That every `Module.Member` used exists in the required module.
- That remote names and directions match `Shared/Net/Remotes.luau`.
- Undeclared identifiers, including module names used without a `require`
  (`Localization.T(...)` in a file that never requires `Localization`).
- That services and controllers keep `Init()` and `Start()` free of parameters (the
  bootstrap calls them without arguments).

It is not a type checker. Once the toolchain is installed, also run:

```bash
selene src tests
```

```bash
stylua --check src tests
```

## 6. Baking the world (optional, for level designers)

By default the server **generates** the world from code at startup
(`src/server/World/WorldBuilder.luau`). This keeps the blockout reviewable and in source
control. To hand-polish it in Studio instead:

1. Press **Play**, wait for generation, then in the Explorer copy `Workspace.World`.
2. Stop. Paste it into `Workspace` in edit mode.
3. Terrain is not kept from Play mode, so generate it in edit mode too. Paste this into
   the command bar:

   ```lua
   require(game.ServerScriptService.Server.World.WorldBuilder).Build():Destroy()
   ```

   This rebuilds terrain and parts, then removes the duplicate parts and keeps the terrain.
4. Select the pasted `World` folder and set its attribute `Baked` to `true`.
5. Save the place. `WorldService` now adopts the baked world instead of regenerating it.

When baked, changes to the layout modules no longer apply. Re-bake, or delete the baked
folder to go back to generation. When using `rojo serve`, keep the baked world in the
place file; Rojo does not manage `Workspace.World`.

## Troubleshooting

| Symptom | Likely cause |
| --- | --- |
| Stuck on the loading screen for 90 s | World generation failed: look for `[WorldService] world generation FAILED` in the server output. |
| `[NetServer] dropped ...` warnings | A client sent something invalid or too often. Expected under abuse; during normal play it points to a client bug. |
| No sound at all | Expected: no audio asset has been verified yet, so every SoundId is empty ([ASSETS.md](ASSETS.md)). |
| Terrain has no grass blades | `Terrain.Decoration` could not be set from script. Enable it on Terrain in Studio. |
| Grass blades inside houses or on roads | The world was generated by an older version or baked before the fix: `TerrainBuilder.ClearGrassUnder` repaints the Grass under every part resting on the ground. Regenerate (or re-bake) the world. |
| Cars or lamp posts seem invisible at night | Night and fog hide dark objects; only lit lamps stay visible. Check with `Debug.ForceDaylight = true` (Config/Game) whether they are really missing. |
| No guards at Shaft 2 (*SCHACHT 2*) | By design they appear only after Chapter 1's ending. For testing set `Debug.EnemiesFromStart = true` (and `SpawnAtNorthfield`) in Config/Game. |
| A command bar line fails with `Server is not a valid member of ServerScriptService` | The command bar runs where you are: after Play that is the client. Switch the Test tab to **Current: Server** first (TESTING.md). |
| Attack keys do nothing | Gameplay input is off while a menu, dialogue or cutscene is open, while downed, and before entering the game. Check the Output for `[Client] CombatController.Start failed`. |
