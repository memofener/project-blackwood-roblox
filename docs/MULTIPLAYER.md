# Multiplayer design

Blackwood is a co-op game for 1–4 players. **One server is one party.** Friends join each
other's server. A solo player is simply a party of one; there is no separate
single-player code path.

## Authority

| Concern | Owner | Notes |
| --- | --- | --- |
| Spawning, death, respawn | Server (`PlayerService`) | `CharacterAutoLoads` is off; party spawn slots in the player's house |
| Health | Server | Damage only from server code (fall damage today, combat in Phase 5) |
| Stamina, sprint permission | Server (`MovementService`) | Client predicts and the server confirms or rolls back |
| Flashlight on/off, battery | Server (`FlashlightService`) | Aim direction is the only client input (visual only) |
| Interactions | Server (`InteractionService`) | Range, cooldown, busy and alive checks before any handler runs |
| Shared objective and story flags | Server (`SessionService`) | Advanced only by server-side rules (document `OnRead`, zone `AdvanceOn`) |
| Time of day, weather | Server (`EnvironmentService`) | Clients render it locally from compact attributes |
| Character movement | Owning client (Roblox physics ownership) | Server limits WalkSpeed per state and logs implausible speeds |

## Party state vs personal state

- **Party (shared):** current objective, story flags and world state such as doors and
  pickups. It lives on the server and in `ReplicatedStorage.SessionState`. When one
  player reads Ethan's note, the objective advances for the **whole party** and the others
  get a notification.
- **Personal:** health, stamina, flashlight battery and settings. Inventory and progression
  arrive in Phase 6 / 7. These live per player and are never merged into another
  player's data.

A pickup such as a battery is a shared world object: whoever takes it removes it for
everyone, and its effect goes to that player only. Story-critical items (Phase 6) will be
granted to the party, so nobody can "steal" progress from the others.

## Late join

Everything a joining player needs is replicated state, not a one-off event:

- **Objective, flags, host:** attributes on `SessionState`, read on join.
- **Time and weather:** `Workspace` attributes, extrapolated on join.
- **Doors and removed pickups:** the instances themselves.
- **Spawn:** the next free party slot in the house.

Story cinematics (Phase 4) will follow the same rule. The server records which beats
have played. A late joiner gets a short recap card instead of replaying a cutscene the
party has already seen. A party never re-watches or skips a beat because of one player.

## Host

The host is the earliest-joined player still present (`SessionState.HostUserId`). It
moves automatically when the host leaves. Nothing in Milestone 1 needs host powers yet.
It is reserved for party decisions: starting a chapter, choosing in dialogue votes, and
kicking idle players.

## Rate limiting and validation

Every client → server remote has a token bucket and argument validators (see
ARCHITECTURE.md). Dropped calls are logged (throttled) and counted per player. Teleports,
damage, inventory changes, quest completion and rewards are never accepted from a client.
No remote for them exists, and future remotes will carry intent only.

## Persistence plan (Phase 7)

- **Per-player DataStore keys.** Each player's own progression, inventory, decisions,
  completed chapters and settings. Session locking prevents two servers writing the same
  key; data is versioned with migrations; retries use backoff; autosave plus
  `PlayerRemoving` plus `BindToClose`. A load failure never overwrites stored data with
  defaults (the player is kicked with an explanation instead). Studio uses a separate
  mock store by default.
- **Party progress** is reconstructed, not stored as a shared blob. A chapter is "reached"
  for each player who was present when the party reached it, and saved to **that
  player's** data. When a party forms, it starts from the host's chapter. Members who
  are behind see a "catch up" summary; members who are ahead keep their own saved
  progress for their own sessions. Rewards are idempotent: each reward has an id
  recorded in the player's data before it is granted, so a crash or retry cannot grant it
  twice.

## Known limitations (Milestone 1)

- **Untested in Studio.** Not yet tested with real multiple clients (see TESTING.md).
- **Movement exploits.** Speed and fly exploits are detected only as log output. There is
  no correction or kick yet.
- **Flashlight look reports.** Throttled and visual only, but a hostile client could aim
  its own beam anywhere. This is harmless.
- **No revive.** Death respawns after 6 s; the downed / revive state comes in Phase 5.
- **No persistence.** Leaving the server loses battery, objective and journal.
- **Objective rules are minimal.** The full party-aware QuestService arrives in Phase 6.
- **No matchmaking or party UI.** Players join via Roblox's normal join-friend flow.
  Max Players must be set to 4 in Game Settings.
