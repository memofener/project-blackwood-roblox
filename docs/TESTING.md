# Test plan (Milestone 1 + Phase 4)

**Status:** none of these tests have been run yet. The project was written without access
to Roblox Studio. Only the static checker (`python3 tools/luau_check.py`) ran; the unit
specs were checked by review, not executed. Please run this plan and record failures in
[BUGS.md](BUGS.md).

The game is German first. The steps below quote the German texts with the English text in
brackets. Switch the language under **Einstellungen → Allgemein → Sprache** at any time.

## Automated

**Static checker (no Studio needed):** `python3 tools/luau_check.py` must report
`0 error(s)`. Besides syntax, requires, module members and remotes, it checks that every
localization key used in code or built from data exists in German, that German and English
have the same keys and placeholders, and that every sound the code plays has a slot.

**Unit specs (Studio):** they run when you press Play. This is controlled by
`Config/Game.RunTestsInStudio`, and they never run on live servers.

**Expected output:** `[Tests] N passed, 0 failed (9 specs)`.

| Spec | Covers |
| --- | --- |
| RateLimiter | Burst, refill, per-key buckets, reset |
| Guard | Every validator, NaN / infinity / wrong types, extra and missing remote arguments |
| StaminaModel | Drain, regen delay, exhaustion and recovery, spend clamping |
| EnvironmentMath | Clock extrapolation, night window across midnight, preset interpolation |
| ZoneQuery | Priority resolution; spawns inside Home; lookout inside its zone |
| Wall | Wall cutting maths: areas, no overlaps, overlap detection |
| Forest | Logging road distance maths |
| DataConsistency | Quests ↔ documents ↔ zones ↔ items ↔ dialogues (nodes reachable, every path ends, choices valid, effects known) ↔ cutscenes (timelines inside their duration) ↔ NPCs ↔ audio ↔ settings ↔ remotes, and that all their texts are localized |
| Localization | German and English have the same keys and placeholders; lookup, fallback, formatting (decimal comma in German), locale mapping, language change signal |

## Studio shortcuts

`src/shared/Config/Game.luau` → `Debug` (honoured only in Studio):

- `SkipLobby = true`: the game starts as soon as the first player has loaded.
- `SkipIntro = true`: no opening cinematic.

Leave both `false` for the full flow below.

## Manual, single player (Play)

**Loading and main menu:**

1. The loading screen shows **BLACKWOOD**, the tagline *„Niemand verschwindet einfach so.“*,
   a status line and a tip. It fades out once the area behind the menu has loaded.
2. The main menu appears over a slow camera flight around the lookout tower at night
   (letterbox off, menu on the left): **BLACKWOOD / VERMISST** [THE MISSING], the status
   line, the party list (you, *(Host)*, *Nicht bereit*), and the buttons *Spiel starten*,
   *Bereit*, *Einstellungen*. No HUD, no character, no prompts.
3. *Einstellungen* opens the settings page of the pause menu. Closing it returns to the
   menu. Switch **Sprache** to *English*: every menu text changes at once. Switch back.
4. Press *Bereit* [Ready]: the status shows a 5-second countdown, then the game starts.
   Press *Nicht mehr bereit* during the countdown to cancel it. *Spiel starten* starts at
   once.

**Intro cinematic (34 s):**

1. The screen fades in on the forest with the tower's red beacon, then Main Street, then
   the house on Maple Street and its front door. Four captions appear in turn (date,
   blackouts, Ethan not answering, the message at home), then the card
   **KAPITEL EINS / Das Verschwinden**.
2. Letterbox bars are visible; the HUD is hidden; you cannot move.
3. Hold Space (or Enter, gamepad A) for about a second: the bar fills and the intro is
   skipped (with one player, one vote is enough). The skip text shows `(1/1)`.
4. Afterwards the camera returns to your character in the living room, the HUD appears,
   the objective reads **Seht euch im Haus um** [Look around the house], and the first
   tip (*TIPP*) explains movement for your input device.
5. Studio check: the clock starts at **20:51** whatever time the lobby took (the clock
   stands still behind the menu). Night lasts roughly 45 real minutes from there.

**Tips:** shortly after, a flashlight tip appears; later the sprint and interact tips
(the first time a prompt appears), the journal tip (after reading the first document) and,
after about four minutes, the camera tip. Each appears once and never during a cutscene,
menu or conversation. *Einstellungen → Allgemein → Tipps anzeigen* turns them off.

**Chapter 1, step by step:**

1. Bedroom desk: read the yellow note (*Zettel lesen*). The objective changes to
   **Trefft Ethan am alten Aussichtsturm** with a *NEUE AUFGABE* highlight.
2. East end of Main Street → logging road → about 600 studs north → **RANGERSTATION 4**.
   Entering the clearing shows the caption *„Niemand hier. Ethan hätte längst da sein
   müssen.“* and the objective **Ethan ist nicht hier**.
3. At the foot of the tower ladder a phone lies in the grass, screen glowing, a small red
   LED blinking. *Untersuchen* [Examine] opens **Ethans Handy** in the phone style: missed
   calls, Mom's message, the unsent draft from 20:47, the damaged voice memo. The phone
   disappears.
4. In the ranger cabin read the logbook. When both the phone and the log are found (in any
   order), the **signal event** starts after about 2.5 s:
   - caption about a deep hum; flashlights flicker, the camera shakes slightly;
   - the radio in the tower cab lights up (caption: it switches on by itself);
   - the padlock on the cab door drops off and the door opens (caption: dial tone, padlock);
   - the effects fade, caption *„So plötzlich, wie es kam, ist es vorbei.“*
   No sounds play yet (empty audio slots, ASSETS.md).
5. Caption about footsteps and a light; objective **Jemand kommt**. A man with a flashlight
   (Arthur, shown as **Fremder** [Stranger]) walks up the logging road into the clearing and
   turns towards the nearest player. Objective **Sprecht mit dem Fremden**.
6. Talk to him (*Sprechen*). The conversation panel appears at the bottom: speaker, the
   line typing out, a timer bar. Continue with E / Space / Enter / A or a click. Choices
   with 1–4, a click, or the gamepad.
   - Choosing *Wer sind Sie?* or asking about Ethan reveals his name: the speaker and the
     prompt change to **Arthur Blackwell**.
   - Both answers to the phone question lead on; showing it gives the 2:47 voice memo line.
   - After his advice the crouch tip appears.
   - With nobody choosing, a choice resolves by itself after 30 s (first option).
7. After his goodbye the chapter end cutscene plays (18 s): Arthur's caption about his
   workshop, then the tower, then **ENDE VON KAPITEL EINS / Demnächst: Der erste Hinweis**.
   Arthur walks back down the road and disappears. The objective becomes
   **Erkundet Blackwood**, whose detail line says that Chapter 2 comes in a later update.

**Millie (any time):** in Millie's Diner, Millie stands behind the counter. *Sprechen*
starts a personal conversation (no timer). The question about Arthur only appears after
the party has met him. Walking more than about 18 studs away or idling for 90 s ends it.

**Milestone 1 checks that still apply:**

1. Movement: Shift sprints (stamina drains, FOV widens), C crouches, jumping costs stamina.
2. V switches first / third person; the mouse wheel zooms the shoulder camera (6–13 studs).
3. F toggles the flashlight; the LIGHT bar drains; below 18 % it flickers, at 0 it turns
   off with *„Die Batterien sind leer.“* Batteries recharge it (+35 % in the kitchen).
4. Doors, light switches, the newspaper and notice in the diner, the missing poster, the
   neighbours' doors (a different message each, now in German).
5. P opens the pause menu (*Tagebuch*, *Einstellungen*, *Steuerung*). The journal lists the
   objectives of the current quest and the documents read; documents re-open from there.
6. Death (e.g. two falls from the lookout platform): *DIR WIRD SCHWARZ VOR AUGEN*, a
   countdown, respawn in the house after 6 s.
7. To check daylight quickly, run in the **server** command bar:

   ```lua
   require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(10, false)
   ```

## Manual, multiplayer (Local Server, 2–4 players)

**Lobby and start:**

1. The first player is host (*(Host)* in every party list). Only the host sees
   *Spiel starten*. Everyone sees everyone's ready state live.
2. When all players press *Bereit*, a shared countdown runs; un-readying cancels it.
3. Everyone enters the game together and sees the same intro shot at the same moment.
4. Skip: one player holding Space shows *Warte auf die anderen … (1/2)*; the intro only
   ends early when **all** players in the game voted.

**Story sync:**

1. Reading the note, the phone or the log advances the objective for everyone; the others
   get *„X hat etwas gefunden: …“* and the shared documents appear in everyone's journal.
2. The signal event, Arthur's walk and the end cutscene are seen by everyone at the same
   time, wherever they are.
3. Arthur's conversation is a **party conversation**: it opens for every player in the
   game. A line advances when everyone pressed continue (*„Weiter (1/2 bereit)“*) or after
   its reading time. Choices are a vote with live counts and a 30 s timer; the majority
   wins, a tie goes to the host's vote. Close one client while a vote is open: the vote
   resolves for the rest.
4. Millie's conversation is personal: two players can talk to her at the same time, each
   in their own conversation, and nobody else sees it. Her question about Arthur appears
   for everyone once the party has met him.
5. Two players with different languages see the same scene in their own language.

**Late join:**

1. Start an extra client while the party is in Chapter 1. It sees the menu with
   *BISHER GESCHEHEN* [THE STORY SO FAR]: the quest title and a recap of the current step,
   plus *Beitreten* [Join]. The others get *„X ist der Gruppe beigetreten.“* once it joins.
2. After *Beitreten* the new player spawns next to a living teammate (not in the house) and
   sees the current objective, opened doors, the time of day, and Arthur if he is there.
3. Join while a cutscene runs: the new player jumps into the cutscene at the current moment.
4. Join while Arthur's party conversation runs: the new player is added to it.
5. A player who leaves is announced with *„X hat das Spiel verlassen.“*; the host moves on.

**Abuse check (optional):** in a client's command bar, fire a remote in a tight loop, e.g.
`game.ReplicatedStorage.Remotes.DialogueChoose:FireServer(1, 1)` 100 times. The server
drops most calls (throttled `[NetServer] dropped` warning), ignores unknown tokens, and the
game continues normally for everyone.

## Mobile and gamepad (Studio device emulator)

1. Phone: the menu buttons, the skip button (tap), dialogue choices and continue (tap the
   panel) and the on-screen action buttons work. Texts fit on a small screen.
2. Gamepad: the menu selects *Spiel starten* / *Beitreten* first; dialogue choices can be
   selected with the d-pad and confirmed with A; B closes the document reader.
