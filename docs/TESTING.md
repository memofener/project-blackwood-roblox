# Testplan (Meilenstein 1 + Phase 4)

**Stand:** Keiner dieser Tests wurde bisher ausgeführt. Das Projekt wurde ohne Zugriff
auf Roblox Studio geschrieben. Gelaufen ist nur der statische Checker
(`python3 tools/luau_check.py`); die Unit-Tests wurden geschrieben und gelesen, aber nie
ausgeführt. Bitte arbeite diesen Plan durch und trage Fehler in [BUGS.md](BUGS.md) ein.

Das Spiel ist zuerst deutsch. Die Schritte unten zitieren die deutschen Texte. Die
Sprache lässt sich jederzeit unter **Einstellungen → Allgemein → Sprache** umstellen
(Deutsch, English, Automatisch).

## Automatische Tests

**Statischer Checker (ohne Studio):** `python3 tools/luau_check.py` muss
`0 error(s)` melden. Neben Syntax, `require`-Pfaden, Modul-Mitgliedern und Remotes prüft
er:

- Jeder Text-Schlüssel, der im Code steht oder aus Daten gebildet wird, existiert im
  Deutschen.
- Deutsch und Englisch haben dieselben Schlüssel und dieselben Platzhalter.
- Jeder Sound, den der Code abspielt, hat einen Eintrag in `Config/Audio`.

Die Meldungen des Checkers sind englisch (Entwicklerwerkzeug).

**Unit-Tests (Studio):** Sie laufen automatisch, wenn du in Studio auf **Play**
drückst. Gesteuert wird das über `Config/Game.RunTestsInStudio`; auf Live-Servern laufen
sie nie.

**Erwartete Ausgabe im Output-Fenster:**

```
[Localization] missing key 'test.no_such_key'
[Localization] unsupported language 'xx'
[Tests] N bestanden, 0 fehlgeschlagen (9 Testdateien)
[Server] Blackwood server started
[TerrainBuilder] Terrain.Decoration could not be set from script; enable it in Studio
[WorldBuilder] terrain …s, … parts, … trees, … footprints without grass, total …s
[WorldService] world generated in …s
```

Die beiden `[Localization]`-Warnungen sind gewollt: Die Tests prüfen damit, dass ein
unbekannter Schlüssel und eine nicht unterstützte Sprache sauber abgefangen werden. Die
`Terrain.Decoration`-Zeile verschwindet, sobald du in Studio bei **Workspace → Terrain**
die Eigenschaft **Decoration** einschaltest und den Ort speicherst (siehe SETUP.md).

Stand des ersten Studio-Tests: 83 Tests bestanden, 0 fehlgeschlagen.

Fehlgeschlagene Tests stehen darunter als
`FEHLER <Datei> > <Gruppe> > <Test>: erwartet: …, erhalten: …`.

Außerdem darf keine Zeile wie `[Client] … failed: …` oder
`[UI] pause menu failed to build …` erscheinen. Sie bedeutet, dass ein Teil der
Oberfläche oder Steuerung nicht gestartet ist. Kopiere solche Zeilen vollständig (mit
den Zeilen darunter) in den Fehlerbericht.

| Testdatei | Prüft |
| --- | --- |
| RateLimiter | Startmenge (Burst), Nachfüllen, getrennte Kontingente je Schlüssel, Zurücksetzen |
| Guard | Jede Prüffunktion für Netzwerk-Argumente: NaN, Unendlich, falsche Typen, zu viele und fehlende Argumente |
| StaminaModel | Verbrauch, Wartezeit vor der Erholung, Erschöpfung und Erholung, Begrenzung beim Verbrauch |
| EnvironmentMath | Uhrzeit-Fortschreibung, Nacht über Mitternacht, Interpolation der Lichtvorgaben |
| ZoneQuery | Vorrang zwischen Zonen; Spawnpunkte liegen in „Zu Hause“; der Aussichtsturm liegt in seiner Zone |
| Wall | Mathematik für Wandöffnungen: Flächen, keine Überlappungen, Erkennung von Überlappungen |
| Forest | Abstandsberechnung zum Forstweg |
| DataConsistency | Querverweise zwischen Quests, Dokumenten, Zonen, Gegenständen, Dialogen (alle Knoten erreichbar, jeder Weg endet, Antworten gültig, Effekte bekannt), Zwischensequenzen (Zeitleisten innerhalb ihrer Dauer), NPCs, Audio, Einstellungen und Remotes; dazu, dass alle ihre Texte übersetzt sind |
| Localization | Deutsch und Englisch haben dieselben Schlüssel und Platzhalter; Nachschlagen, Rückfall, Formatierung (Dezimalkomma im Deutschen), Zuordnung der Roblox-Sprache, Signal beim Sprachwechsel |

## Abkürzungen für Studio

`src/shared/Config/Game.luau` → `Debug` (wirkt nur in Studio):

- `SkipLobby = true`: Das Spiel startet, sobald der erste Spieler geladen hat.
- `SkipIntro = true`: Die Intro-Sequenz wird übersprungen.
- `ForceDaylight = true`: Die Uhr steht auf 13:00 Uhr, ohne Nacht und Nachtnebel. So
  prüfst du, ob die Welt vollständig da ist (Autos, Laternen, Häuser), unabhängig von
  Dunkelheit und Nebel.
- `TraceFlashlight = true`: Jeder Schritt der Taschenlampe erscheint im Output-Fenster
  mit `[Flashlight]`:
  - Client: Taste gedrückt, ob die Spieleingabe frei ist (sonst: wodurch sie gesperrt
    ist), Anfrage gesendet, was der Server geantwortet hat und in welchem Zustand das
    Licht danach ist.
  - Server: ob das Licht angebracht wurde, ob und warum ein Einschalten abgelehnt wurde.

Für den vollständigen Ablauf unten `SkipLobby`, `SkipIntro` und `ForceDaylight` auf
`false` lassen.

**Befehlszeile (Command Bar) während Play:** Sie läuft dort, wo du gerade bist. Nach
**Play** bist du auf dem Client, und Server-Skripte sind dort nicht vorhanden
(`Server is not a valid member of ServerScriptService`). Für Server-Befehle zuerst im
Reiter **Test** auf **Current: Client** klicken, damit dort **Current: Server** steht.
Beispiel (Server): `require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(10, false)`
stellt die Uhr auf 10:00 Uhr.

## Manuell, ein Spieler (Play)

**Laden und Hauptmenü:**

1. Der Ladebildschirm zeigt **BLACKWOOD**, den Satz *„Niemand verschwindet einfach so.“*,
   eine Statuszeile und einen Tipp. Er blendet aus, sobald der Bereich hinter dem Menü
   geladen ist.
2. Das Hauptmenü erscheint über einem langsamen Kameraflug um den Aussichtsturm bei
   Nacht (ohne schwarze Balken, Menü links):
   - **BLACKWOOD / VERMISST**
   - die Statuszeile
   - die Gruppenliste (du, *(Host)*, *Nicht bereit*)
   - die Knöpfe *Spiel starten*, *Bereit* und *Einstellungen*

   Kein HUD, keine Spielfigur, keine Interaktions-Hinweise.
3. *Einstellungen* öffnet die Einstellungsseite des Pausenmenüs. Schließen führt zurück
   ins Menü. Stelle **Sprache** auf *English*: Alle Menütexte wechseln sofort. Danach
   zurückstellen.
4. Drücke *Bereit*: Die Statuszeile zeigt einen Countdown von 5 Sekunden, dann startet
   das Spiel. *Nicht mehr bereit* während des Countdowns bricht ihn ab. *Spiel starten*
   startet sofort.

**Intro-Sequenz (34 s):**

1. Das Bild blendet auf den Wald mit dem roten Leuchtfeuer des Turms auf, dann die Main
   Street, dann das Haus in der Maple Street und seine Haustür.
2. Nacheinander erscheinen vier Untertitel: das Datum, die Stromausfälle, Ethan geht nicht
   ans Handy, die Nachricht zu Hause. Danach die Tafel **KAPITEL EINS / Das Verschwinden**.
3. Oben und unten sind schwarze Balken, das HUD ist ausgeblendet, du kannst dich nicht
   bewegen.
4. Halte die Leertaste (oder Enter, Gamepad A) etwa eine Sekunde: Der Balken füllt sich
   und das Intro wird übersprungen (allein reicht eine Stimme). Der Text zeigt `(1/1)`.
5. Danach kehrt die Kamera zu deiner Figur im Wohnzimmer zurück und das HUD erscheint.
   Die Aufgabe lautet **Seht euch im Haus um**, und der erste Tipp (*TIPP*) erklärt die
   Bewegung für dein Eingabegerät.
6. Prüfen in Studio: Die Uhr beginnt um **20:51**, egal wie lange die Lobby gedauert hat
   (im Menü steht die Uhr still). Die Nacht dauert von da an etwa 45 Echtminuten.

**Tipps:**

- Kurz nach dem Start erscheint ein Tipp zur Taschenlampe.
- Später folgen der Sprint-Tipp, der Interaktions-Tipp (beim ersten Hinweis an einem
  Objekt), der Tagebuch-Tipp (nach dem ersten gelesenen Dokument) und nach etwa vier
  Minuten der Kamera-Tipp.
- Jeder Tipp erscheint nur einmal und nie während einer Zwischensequenz, im Menü oder in
  einem Gespräch.
- *Einstellungen → Allgemein → Tipps anzeigen* schaltet sie ab.

**Kapitel 1, Schritt für Schritt:**

1. **Zettel:** Am Schreibtisch im Schlafzimmer den gelben Zettel lesen (*Zettel lesen*).
   Die Aufgabe wechselt mit der Hervorhebung *NEUE AUFGABE* zu **Trefft Ethan am alten
   Aussichtsturm**.
2. **Weg zum Turm:** Am Ostende der Main Street beginnt der Forstweg. Etwa 600 Studs nach
   Norden liegt **RANGERSTATION 4**. Beim Betreten der Lichtung erscheint der Untertitel
   *„Niemand hier. Ethan hätte längst da sein müssen.“* und die Aufgabe
   **Ethan ist nicht hier**.
3. **Ethans Handy:** Am Fuß der Turmleiter liegt ein Handy im Gras, der Bildschirm
   leuchtet, eine kleine rote LED blinkt. *Untersuchen* öffnet **Ethans Handy** im
   Handy-Stil:
   - verpasste Anrufe
   - die Nachricht von Mama
   - der nicht gesendete Entwurf von 20:47
   - das beschädigte Sprachmemo

   Danach ist das Handy aus der Welt verschwunden.
4. **Signal-Ereignis:** In der Rangerhütte das Logbuch lesen. Sobald Handy und Logbuch
   gefunden sind (in beliebiger Reihenfolge), beginnt nach etwa 2,5 s das Signal-Ereignis:
   - Untertitel über ein tiefes Summen; Taschenlampen flackern, die Kamera wackelt leicht.
   - Das Funkgerät in der Turmkabine leuchtet auf (Untertitel: es springt von allein an).
   - Das Vorhängeschloss an der Kabinentür fällt ab, die Tür ist offen (Untertitel:
     Freizeichen, Vorhängeschloss).
   - Die Effekte klingen ab, Untertitel *„So plötzlich, wie es kam, ist es vorbei.“*

   Töne gibt es noch keine (leere Audio-Einträge, siehe ASSETS.md).
5. **Der Fremde:** Untertitel über Schritte und ein Licht; Aufgabe **Jemand kommt**. Ein
   Mann mit Taschenlampe (Arthur, angezeigt als **Fremder**) kommt den Forstweg herauf auf
   die Lichtung und dreht sich zum nächsten Spieler. Aufgabe **Sprecht mit dem Fremden**.
6. **Gespräch:** Mit *Sprechen* beginnt das Gespräch. Unten erscheint das
   Gesprächsfenster: Sprecher, die Zeile, die sich aufbaut, und ein Zeitbalken.
   - Weiter mit E, Leertaste, Enter, A oder Klick. Antworten mit 1–4, Klick oder Gamepad.
   - *Wer sind Sie?* oder die Frage nach Ethan verrät seinen Namen: Sprecher und Hinweis
     wechseln zu **Arthur Blackwell**.
   - Beide Antworten auf die Handy-Frage führen weiter. Wer das Handy zeigt, bekommt
     Arthurs Zeile über das Sprachmemo (2:47).
   - Nach seinem Rat erscheint der Tipp zum Ducken.
   - Wählt niemand, entscheidet sich eine Antwort nach 30 s von selbst (die erste Option).
7. **Schluss:** Nach Arthurs Abschied läuft die Schlusssequenz (18 s): Arthurs Satz über
   seine Werkstatt, dann der Turm, dann **ENDE VON KAPITEL EINS / Demnächst: Der erste
   Hinweis**. Arthur geht den Weg hinunter und verschwindet. Die Aufgabe lautet
   **Erkundet Blackwood**; die Zeile darunter sagt, dass Kapitel 2 mit einem späteren
   Update kommt.

**Millie (jederzeit):**

1. In Millie's Diner steht Millie hinter dem Tresen. *Sprechen* startet ein persönliches
   Gespräch ohne Zeitbalken.
2. Die Frage nach Arthur erscheint erst, nachdem die Gruppe ihn getroffen hat.
3. Wer sich mehr als etwa 18 Studs entfernt oder 90 s nichts tut, beendet das Gespräch.

**Prüfungen aus Meilenstein 1, die weiter gelten:**

1. **Bewegung:** Shift sprintet (Ausdauer sinkt, Sichtfeld wird weiter), C duckt,
   Springen kostet Ausdauer.
2. **Kamera:** V wechselt zwischen Ego- und Third-Person-Perspektive. Das Mausrad zoomt
   die Schulterkamera (6–13 Studs).
3. **Taschenlampe:** F schaltet sie ein und aus, der LICHT-Balken sinkt (langsam: 8 Minuten
   für eine volle Ladung). Im Output darf `flashlight was missing` nicht erscheinen. Mit
   `TraceFlashlight` steht nach dem Erscheinen `light attached …`, danach je Druck:
   `key pressed: game input enabled`, `toggle request sent to the server`,
   `…: switched ON (battery 100%)` und `server says ON; SpotLight enabled=true …`. Unter 18 %
   flackert sie, bei 0 geht sie aus mit *„Die Batterien sind leer.“* Batterien laden sie
   auf (+35 % in der Küche).
4. **Welt:** Türen, Lichtschalter, Zeitung und Aushang im Diner, das Vermisstenplakat,
   die Türen der Nachbarn (jede mit eigener Meldung). In Häusern, auf Straßen und auf
   Gehwegen wachsen keine Grashalme. Direkt um Häuser und Straßen herum kann ein bis zu
   4 Studs breiter Rand aus Blattgras (LeafyGrass, ohne Halme) liegen.
5. **Pausenmenü:** P öffnet es mit *Tagebuch*, *Einstellungen* und *Steuerung*. Das
   Tagebuch zeigt die Aufgaben der aktuellen Quest und die gelesenen Dokumente; Dokumente
   lassen sich von dort erneut öffnen.
6. **Tod** (z. B. zwei Stürze von der Turmplattform): *DIR WIRD SCHWARZ VOR AUGEN*, ein
   Countdown, nach 6 s Wiedereinstieg im Haus.
7. **Tageslicht schnell prüfen:** in der Befehlszeile des **Servers** ausführen:

   ```lua
   require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(10, false)
   ```

## Manuell, Mehrspieler (Local Server, 2–4 Spieler)

**So startest du den Test:** In Studio oben auf den Reiter **Test**. Im Bereich
**Clients and Servers** links **Local Server** auswählen, daneben die Spielerzahl
(z. B. **2 Players**), dann **Start**. Studio öffnet ein Server-Fenster und ein Fenster
je Spieler; zwischen ihnen wechselst du über die Taskleiste. Jedes Fenster hat sein
eigenes Output-Fenster. Beenden mit **Cleanup** im Server-Fenster.

**Lobby und Start:**

1. Der erste Spieler ist Host (*(Host)* in jeder Gruppenliste). Nur der Host sieht
   *Spiel starten*. Alle sehen den Bereit-Status aller live.
2. Wenn alle *Bereit* drücken, läuft ein gemeinsamer Countdown; *Nicht mehr bereit*
   bricht ihn ab.
3. Alle betreten das Spiel gemeinsam und sehen im selben Moment dieselbe Einstellung des
   Intros.
4. **Überspringen:** Hält ein Spieler die Leertaste, sieht er
   *Warte auf die anderen … (1/2)*. Das Intro endet nur früher, wenn **alle** Spieler im
   Spiel abgestimmt haben.

**Story-Abgleich:**

1. **Fundstücke:** Liest einer den Zettel, das Handy oder das Logbuch, rückt die Aufgabe
   für alle vor. Die anderen bekommen *„X hat etwas gefunden: …“*, und die gemeinsamen
   Dokumente erscheinen im Tagebuch aller.
2. **Ereignisse:** Signal-Ereignis, Arthurs Ankunft und die Schlusssequenz sehen alle
   gleichzeitig, egal wo sie stehen.
3. **Gruppengespräch mit Arthur:** Es öffnet sich für jeden Spieler im Spiel.
   - Eine Zeile geht weiter, wenn alle „Weiter“ gedrückt haben (*„[E] Weiter (1/2 bereit)“*)
     oder ihre Lesezeit abgelaufen ist.
   - Antworten sind eine Abstimmung mit Live-Zählung und 30-s-Timer. Die Mehrheit
     gewinnt, bei Gleichstand die Stimme des Hosts.
   - Schließe während einer Abstimmung einen Client: Die Abstimmung wird für die übrigen
     entschieden.
4. **Millie:** Ihr Gespräch ist persönlich. Zwei Spieler können gleichzeitig mit ihr
   sprechen, jeder in seinem eigenen Gespräch, und niemand sonst sieht es. Die Frage nach
   Arthur erscheint für alle, sobald die Gruppe ihn getroffen hat.
5. **Sprachen:** Zwei Spieler mit verschiedenen Sprachen sehen dieselbe Szene, jeder in
   seiner Sprache.

**Späterer Beitritt:**

1. **Menü:** Starte einen weiteren Client, während die Gruppe in Kapitel 1 ist. Er sieht
   das Menü mit *BISHER GESCHEHEN*: Titel der Quest, Rückblick auf den aktuellen Schritt
   und *Beitreten*. Nach dem Beitritt bekommen die anderen
   *„X ist der Gruppe beigetreten.“*
2. **Spawn:** Nach *Beitreten* erscheint der neue Spieler neben einem lebenden Mitspieler
   (nicht im Haus). Er sieht die aktuelle Aufgabe, geöffnete Türen, die Uhrzeit und
   Arthur, falls er da ist.
3. **Während einer Zwischensequenz:** Der neue Spieler steigt an der laufenden Stelle ein.
4. **Während Arthurs Gruppengespräch:** Der neue Spieler wird hinzugefügt.
5. **Verlassen:** Wer geht, wird mit *„X hat das Spiel verlassen.“* gemeldet; der Host
   wechselt weiter.

**Missbrauch (optional):** Feuere in der Befehlszeile eines Clients ein Remote in einer
engen Schleife ab, z. B. 100-mal
`game.ReplicatedStorage.Remotes.DialogueChoose:FireServer(1, 1)`. Erwartet:

- Der Server verwirft die meisten Aufrufe (gedrosselte Warnung `[NetServer] dropped`).
- Unbekannte Tokens werden ignoriert.
- Das Spiel läuft für alle normal weiter.

## Handy und Gamepad (Geräte-Emulator in Studio)

**So startest du den Test:** Reiter **Test** → **Device** (Emulation) und ein Handy
auswählen, dann **Play**. Die Maus wirkt dann wie ein Finger. Für das Gamepad einen
Controller anschließen (Xbox- oder PlayStation-Controller per USB oder Bluetooth); Studio
erkennt ihn beim Play automatisch.

1. **Handy:** Menüknöpfe, der Knopf zum Überspringen (antippen), Antworten und Weiter im
   Gespräch (auf das Fenster tippen) und die Aktionsknöpfe am Bildschirm funktionieren.
   Die Texte passen auf einen kleinen Bildschirm (deutsche Texte sind länger, siehe
   BUGS B-014).
2. **Gamepad:** Das Menü wählt zuerst *Spiel starten* bzw. *Beitreten* aus. Antworten
   lassen sich mit dem Steuerkreuz auswählen und mit A bestätigen. B schließt den
   Dokumentenleser.
