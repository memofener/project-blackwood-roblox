# Testplan (Meilenstein 1, Phasen 4 bis 9a)

**Stand:**

- Das Projekt wird ohne Zugriff auf Roblox Studio geschrieben. Ich selbst kann nur den
  statischen Checker (`python3 tools/luau_check.py`) laufen lassen.
- Meilenstein 1 bis Phase 5: In deinen Studio-Tests liefen die Unit-Tests (vor Phase 5:
  83 bestanden, 0 fehlgeschlagen), Taschenlampe und Welt sind in Ordnung, Kapitel 1 hat
  bis Schritt 7 funktioniert, und Kampf, Mehrspieler und Gamepad haben geklappt.
  Noch offen: **Handy** und `Debug.ForceDaylight`.
- **Phase 6 (Inventar, Gegenstände, Nebenaufgaben) ist fast noch gar nicht getestet.**
  Bisher gemeldet: Das Inventar öffnet mit dem Gamepad, das Tagebuch mit J. Die Taste I
  hat einen zweiten Fix bekommen (noch nicht erneut getestet). Auch die Unit-Tests
  (`InventoryModel`, `QuestLogic`, neue Datenprüfungen) wurden nur geschrieben und
  gelesen, nie ausgeführt.
- **Phase 7 (Spielstände) ist gar nicht getestet.** Weder der Studio-Ersatzspeicher noch
  der echte DataStore lief je, und `SaveData.spec` wurde nie ausgeführt.
- **Phase 8a (Wetter, Fahrzeuge, Route 9, Industriegebiet, Blackwood Research,
  Überwachungskameras) ist gar nicht getestet.** Auch die neuen Unit-Tests
  (`WeatherMath`, `VehicleMath`, `SecurityCameraMath` und neue Fälle in `Perception`,
  `DataConsistency`, `ZoneQuery`) liefen nie. **Besonders unsicher:** ob der Pickup in
  die richtige Richtung fährt und lenkt (Abschnitt „Fahrzeug: Richtung“).
- **Phase 8b (Pine Street, Waldorte, Verkehr, Passanten):** Laut deiner Meldung läuft
  alles („läuft wie Butter“). Ob sich das „alles“ auch auf die Phasen 6, 7 und 8a bezog,
  ist noch offen; bis du es bestätigst, bleiben die Punkte oben stehen.
- **Phase 9a (Kapitel 2 und 3) ist gar nicht getestet.** Die Kapitel liefen nie in
  Studio, und die neuen Unit-Tests (`TerrainCut`, neue Fälle in `DataConsistency` und
  `ZoneQuery`) wurden nur geschrieben und gelesen, nie ausgeführt.

Bitte arbeite diesen Plan durch und trage Fehler in [BUGS.md](BUGS.md) ein.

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
[Tests] N bestanden, 0 fehlgeschlagen (23 Testdateien)
[Server] Blackwood server started
[TerrainBuilder] Terrain.Decoration could not be set from script; enable it in Studio
[Industrial] removed … forest trees and bushes from Route 9 and the district
[WorldBuilder] terrain …s, … parts, … trees, … footprints without grass, total …s
[WorldService] world generated in …s
[SecurityCameraService] 5 camera(s)
[PineStreet] removed … trees and bushes from the street, the school and the hospital
[ForestLocations] removed … forest trees and bushes from Cedar Lake and the camp
[RidgeSite] removed … forest trees and bushes from the vent compound and the survey trail
[TrafficService] 2 route(s): MainRoute9 2236 studs, TownLoop 1989 studs
[PedestrianService] walkways: 115 points, 110 places to stop
```

Die `[PineStreet]`-Zeile erscheint nur, wenn dort Bäume standen. Die Zeilen erscheinen
nicht unbedingt in dieser Reihenfolge.

Die beiden `[Localization]`-Warnungen sind gewollt: Die Tests prüfen damit, dass ein
unbekannter Schlüssel und eine nicht unterstützte Sprache sauber abgefangen werden. Die
`Terrain.Decoration`-Zeile verschwindet, sobald du in Studio bei **Workspace → Terrain**
die Eigenschaft **Decoration** einschaltest und den Ort speicherst (siehe SETUP.md).

Stand des letzten gemeldeten Studio-Tests (vor Phase 5): 83 Tests bestanden,
0 fehlgeschlagen in 9 Testdateien. Phase 5 brachte 5 neue Testdateien, Phase 6 2
weitere (`InventoryModel`, `QuestLogic`) und neue Datenprüfungen in `DataConsistency`.
Phase 7 bringt `SaveData` und neue Fälle in `Guard` und `DataConsistency`.
Phase 8a bringt `WeatherMath`, `VehicleMath` und `SecurityCameraMath` (zusammen 20
Testdateien) und neue Fälle in `Perception`, `DataConsistency` und `ZoneQuery`.
Phase 8b bringt `TrafficMath` und `WalkGraph` (zusammen 22 Testdateien) und neue Fälle in
`Forest`, `DataConsistency` und `ZoneQuery`.
Phase 9a bringt `TerrainCut` (zusammen 23 Testdateien, 363 Testfälle laut Zählung im
Quelltext) und neue Fälle in `DataConsistency` und `ZoneQuery`.

Fehlgeschlagene Tests stehen darunter als
`FEHLER <Datei> > <Gruppe> > <Test>: erwartet: …, erhalten: …`.

Außerdem darf keine Zeile wie `[Client] … failed: …` oder
`[UI] pause menu failed to build …` erscheinen. Sie bedeutet, dass ein Teil der
Oberfläche oder Steuerung nicht gestartet ist. Kopiere solche Zeilen vollständig (mit
den Zeilen darunter) in den Fehlerbericht.

| Testdatei | Prüft |
| --- | --- |
| RateLimiter | Startmenge (Burst), Nachfüllen, getrennte Kontingente je Schlüssel, Zurücksetzen |
| Guard | Jede Prüffunktion für Netzwerk-Argumente: NaN, Unendlich, falsche Typen, zu viele und fehlende Argumente; seit Phase 7 auch flache Tabellen (Einstellungen) |
| StaminaModel | Verbrauch, Wartezeit vor der Erholung, Erschöpfung und Erholung, Begrenzung beim Verbrauch |
| EnvironmentMath | Uhrzeit-Fortschreibung, Nacht über Mitternacht, Interpolation der Lichtvorgaben |
| ZoneQuery | Vorrang zwischen Zonen; Spawnpunkte liegen in „Zu Hause“; der Aussichtsturm liegt in seiner Zone; seit Phase 8a: Pförtnerhaus und Wachen in BLACKWOOD RESEARCH, Sägewerk im INDUSTRIEGEBIET, das Straßenende in ROUTE 9; seit Phase 8b: Pine Street, Schule (Gebäude und Spielfeld), Krankenhaus (Gebäude und Rettungswagen-Vordach), Cedar Lake (beide Seebecken, Zeltplatz, Parkplatz) und das verlassene Lager liegen in ihren Zonen; seit Phase 9a: Arthurs Werkbank in BLACKWELL RADIO & TV, Danas Schreibtisch in der GAZETTE, Wachhaus, Aufzugshaus und Wachen im LÜFTUNGSSCHACHT 1, der Anfang des Pfads und der Test-Spawn außerhalb davon, Dawes' Platz im Lager |
| Wall | Mathematik für Wandöffnungen: Flächen, keine Überlappungen, Erkennung von Überlappungen |
| Forest | Abstandsberechnung zum Forstweg; seit Phase 8b: Freiflächen der Waldorte (bekannte Formen, Abstandsberechnung, See, Steg, Zeltplatz, Parkplatz, Pfade und Lager bleiben frei), der Seeweg beginnt an der Main Street, die Orte liegen weit genug von den Randhügeln, das Lager liegt außerhalb des Northfield-Zauns und sein Pfad beginnt am Forstweg |
| DataConsistency | Querverweise zwischen Quests, Dokumenten, Zonen, Gegenständen, Dialogen (alle Knoten erreichbar, jeder Weg endet, Antworten gültig, Effekte bekannt), Zwischensequenzen (Zeitleisten innerhalb ihrer Dauer), NPCs, Audio, Einstellungen und Remotes; dazu, dass alle ihre Texte übersetzt sind. Seit Phase 5 auch: Gegnertypen (Requisiten, Werte, Treffer-Sound), Wachposten und Routen, Angriffs-, Block-, Ausweich- und Am-Boden-Werte, Kampftasten auf allen Geräten, „Downed“ ist kein vom Client wählbarer Bewegungszustand. Seit Phase 6 auch: Gegenstände (Namen, Beschreibungen, Kategorien, Stapelgrößen, Benutzen- und Waffenwerte, Gruppen-Gegenstände geschützt, Taschenlampe nicht ablegbar, Startausrüstung passt), Bedingungen in Dialogen (bekannt, verweisen auf echte Gegenstände und Quests), Nebenaufgaben (Zusammenfassung, Auslöser, Belohnungen, jede lässt sich starten), Inventar-Remotes nehmen nur gültige Gegenstände an. Seit Phase 7 auch: Kontrollpunkte (eindeutig, übersetzt), Sperrzeit länger als mehrere automatische Speicherungen, Start nimmt nur „Continue“ / „New“ an, alle Einstellungen passen in eine Speichernachricht, Taschenlampe geht nie verloren. Seit Phase 8a auch: der Osten schließt an die Stadt an, Route 9 setzt die Main Street fort, Zaun und Streifenweg liegen auf der Karte, Wachen-Routen laufen außerhalb des Zauns, Kameras (Schwenk, Neigung, Phase), Flutlichtbereiche, Fahrzeuge (bekannter Typ, auf der Karte), Gebäude überschneiden die Straße nicht. Seit Phase 8b auch: die Pine Street beginnt an der Main Street und endet in der Stadt, Schule und Krankenhaus stehen neben Fahrbahn und Gehweg und ihre Teile überschneiden sich nicht, Passanten haben übersetzte Sätze und sinnvolle Werte, die Interaktion „Chat“ existiert. Seit Phase 9a auch: Gespräche ohne NPC nur für die ganze Gruppe, Zeilen ohne Sprecher (Erzählung), die Effekte „ShareDocument“ (verweist auf ein echtes Dokument) und „UnlockDoor“, die neuen Sounds, die Zwischensequenzen von Kapitel 2 und 3 (vorhanden, überspringbar), die Hauptgeschichte von Kapitel 1 bis 3 ohne Lücke, Kontrollpunkte in Story-Reihenfolge mit Test-Flags, die im Spiel wirklich gesetzt werden, die Kamm-Anlage (auf der Karte, Tor im Westzaun, Lücke im Ostzaun, Gebäude und Wachrunden im Zaun und nie durch ein Gebäude), Pfad vom Turm zum Tor, der Weg des Mannes im Schlafanzug, der Absetzpunkt am Forstweg und Dawes im Lager, die Wochentage im Gazette-Archiv (Donnerstage, Deutsch und Englisch gleich) und im Übergabeprotokoll (Oktober 2024), Titel und Text der neuen Dokumente in beiden Sprachen, die Interaktion „StoryTrigger“ |
| TerrainCut | Geländeschnitt am Kamm (`TerrainBuilder.CutSurface`): eben im Rechteck und auf dem Rand, Stufenbreite und -höhe, keine Wirkung hinter der letzten Stufe, Höhe der Mitte egal, gedrehte Schnitte, Ecken |
| CombatMath | Winkel auf dem Boden, Angriffskegel, Prüfung der Zielrichtung des Clients, Zielauswahl (nächstes zuerst, mehrere Ziele, Reichweite), Treffer / Block / Blockbruch / Ausweichen, Abklingzeiten mit Latenz-Toleranz und Taumeln |
| Perception | Tageslicht nach Uhrzeit, Sichtweite (Nacht, Taschenlampe, Flutlicht, Ducken), Sichtkegel, Sichtlinie, Aufmerksamkeit steigt und sinkt, Schrittgeräusche (Gehen, Sprinten, Ducken, Stillstand), Hören; seit Phase 8a: Wetter verkürzt Sicht und Hörweite |
| WeatherMath | Überblenden zwischen Wetterlagen, Dauer und Auswahl der nächsten Wetterlage (Gewichte, nie dieselbe zweimal), Blitzabstände und -orte, Donnerverzögerung und -lautstärke, Verlauf des Blitzlichts, Regenmenge (unter Dach weniger), alle Wetterlagen vollständig |
| VehicleMath | Gas, Bremse, Rückwärts und Ausrollen, Radgeschwindigkeit, Lenkwinkel (weniger bei hoher Geschwindigkeit), Sitzwahl (Fahrer zuerst), Motorgeräusch nach Tempo, umgekippt erkennen, Tempo-Grenze der Prüfung, Scheinwerfer, Tachoanzeige, vollständige Fahrzeugtypen mit vier Sitzen |
| SecurityCameraMath | Schwenk der Kameras (Grenzen, Periode, Phase, Stillstand), Blickrichtung und Neigung, Winkel zum Ziel, Alarmstufen; Kamera-Einstellungen (sieht bei Tag, nichts hinter sich, nachts weniger, Taschenlampe verrät, Alarm in wenigen Sekunden) |
| ThreatSelector | Zielwahl der Wachen bei mehreren Spielern: Entfernung, Sichtbarkeit, verursachter Schaden, kein Hin-und-her-Springen (Hysterese) |
| EnemyBrain | Jeder Zustandswechsel der Wachen: Posten, Patrouille, Nachsehen, Alarm, Verfolgung, Angriff, Suche, Rückkehr, Leine, k.o. |
| DownedRules | Am Boden oder tot (allein / mit Gruppe), wer als Hilfe zählt, Gruppe ausgelöscht |
| InventoryModel | Plätze und Stapel (wie viel passt, volle Taschen, Gruppen-Gegenstände belegen keinen Platz), Hinzufügen und Entfernen, was abgelegt werden darf, Sortierung nach Kategorie, Wahl des Heilmittels (das kleinste, das reicht, sonst das stärkste) |
| QuestLogic | Haupt- und Nebenaufgaben unterscheiden, Schritte prüfen (auch mit Ereignissen von früher, Fortschritt zählt nie rückwärts, Skript-Schritte), welche Nebenaufgaben ein Ereignis startet (nicht doppelt, nicht erneut), Nebenaufgaben aus dem Sitzungszustand lesen (laufend, erledigt, sortiert) |
| SaveData | Neue Spielstände, Versionen (ohne Nummer wird umgewandelt, kaputte und neuere Daten werden nie überschrieben), Einstellungen prüfen, Inventar prüfen (unbekannte und Gruppen-Gegenstände fallen weg, Plätze, die Taschenlampe bleibt), Geschichte prüfen (Flags, Zähler, Nebenaufgaben, Ereignisse), Stand der Gruppe übernehmen (wer weiter ist, behält seinen), neues Spiel, Belohnungen nur einmal, Sitzungssperre |
| TrafficMath | Strecken (Länge, Umlauf, Abschnitt, Position, Blickrichtung, nächster Punkt), erlaubtes Tempo vor langsameren Abschnitten, Hindernisse in der Spur (nicht daneben, dahinter oder zu weit weg, um Ecken herum, kurze Kurvenstücke), Bewegungspläne (Beschleunigen, Bremsen bis zum Stillstand, nie rückwärts, genaues Halten, Tempo-Grenze vor Hindernissen), Erkennen echter Planänderungen, Kodieren und Dekodieren, Zeitbänder über Mitternacht; die Verkehrsrouten (geschlossen, ein Tempo pro Abschnitt, auf Straßenhöhe und auf der Karte, kein Knick über 20°, Rechtsverkehr, Haltepunkte vor der Kreuzung) |
| WalkGraph | Wegnetz (gleiche Punkte werden ein Knoten, Zwischenknoten, Ecken verbinden, kürzester Weg, kein Weg, Nächster Knoten flach); die Gehwege der Stadt (zusammenhängend, auf Gehweghöhe, Abstände, Haltestellen der Passanten nie auf der Fahrbahn) |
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

- `EnemiesFromStart = true`: Die drei Wachen am Gelände **SCHACHT 2** sind von Anfang an
  da (sonst erst nach dem Ende von Kapitel 1).
- `SpawnAtNorthfield = true`: Alle erscheinen auf dem Pfad zwischen der Rangerstation und
  SCHACHT 2, mit Blick auf das Gelände.
- `TraceEnemies = true`: Jeder Zustandswechsel einer Wache erscheint im Output-Fenster
  mit `[Enemy]` (z. B. `Patrol -> Investigate`), dazu fehlgeschlagene Wegberechnungen.
- `ForceWeather = "Storm"` (Phase 8a): hält eine Wetterlage die ganze Sitzung lang
  (`"Clear"`, `"Mist"`, `"Fog"`, `"Rain"`, `"Storm"`); `false` = normaler Wechsel.
- `SpawnAtResearch = true` (Phase 8a): Alle erscheinen auf der Route 9 gegenüber dem
  Tor von **BLACKWOOD RESEARCH**, mit Blick auf das Tor. Die Wachen dort und die Kameras
  sind ab Spielstart immer aktiv (auch ohne `EnemiesFromStart`).
- `StartAtCheckpoint = "chapter1_done"` (Phase 9a): Die Geschichte beginnt an einem
  Kontrollpunkt statt am Anfang (oder am Spielstand des Hosts), ohne Intro. Die Gruppe
  bekommt die Flags, die sie dort normalerweise hätte. Werte: `"chapter1_done"` (nachts zu
  Hause nach Kapitel 1), `"chapter2_started"` (Freitagmorgen zu Hause),
  `"chapter2_investigation"` (die Aufnahme ist wiederhergestellt, ihr sollt euch in der
  Stadt umhören), `"chapter2_done"` (Freitagnacht am Alten Forstweg, Anfang von
  Kapitel 3), `"chapter3_done"` (nach Kapitel 3, freie Erkundung am Morgen). `false` = aus.
- `SpawnAtRidge = true` (Phase 9a): Alle erscheinen am Anfang der Vermessungslinie, mit
  Blick auf den Lüftungsschacht am Kamm.

`src/shared/Config/Save.luau` → `StudioStore` (Phase 7):

- `"Mock"` (Standard): ein Ersatzspeicher im Arbeitsspeicher. Alles ist nach **Stop**
  weg. Im Menü steht *„Studio-Test: Spielstände bleiben nur bis zum Ende dieses Tests
  erhalten.“*
- `"DataStore"`: der echte Speicher des veröffentlichten Ortes. Nur damit lässt sich
  „Fortsetzen“ über zwei Tests hinweg prüfen (Einrichtung im Abschnitt Phase 7 unten).

Für den vollständigen Ablauf unten alle Abkürzungen auf `false` lassen.

**Befehlszeile (Command Bar) während Play:** Sie läuft dort, wo du gerade bist. Nach
**Play** bist du auf dem Client, und Server-Skripte sind dort nicht vorhanden
(`Server is not a valid member of ServerScriptService`). Für Server-Befehle zuerst im
Reiter **Test** auf **Current: Client** klicken, damit dort **Current: Server** steht.
Beispiel (Server): `require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(10, false)`
stellt die Uhr auf 10:00 Uhr.

Hilfreich für Phase 6 (Server, `NAME` durch deinen Roblox-Namen ersetzen):

- Verletzen: `require(game.ServerScriptService.Server.Services.HealthService).DamagePlayer(game.Players.NAME, 60)`
- Taschenlampe leeren: `require(game.ServerScriptService.Server.Services.FlashlightService).AddBattery(game.Players.NAME, -100)`
- Gegenstand geben: `require(game.ServerScriptService.Server.Services.InventoryService).Give(game.Players.NAME, "bandage", 3)`
  (Ids: `battery`, `bandage`, `first_aid_kit`, `crowbar`)

Hilfreich für Phase 7 (Server):

- Gespeicherte Daten ansehen: `print(game:GetService("HttpService"):JSONEncode(require(game.ServerScriptService.Server.Services.DataService).Get(game.Players.NAME)))`
- Sofort speichern: `require(game.ServerScriptService.Server.Services.DataService).SaveNow(game.Players.NAME)`
- Kontrollpunkt ohne ganzes Kapitel 1: `require(game.ServerScriptService.Server.Services.StoryService).ReachCheckpoint("chapter1_done")`
  (speichert den Stand der Gruppe in diesem Moment, als wäre Kapitel 1 zu Ende)

Hilfreich für Phase 8a (Server):

- Wetter festhalten: `require(game.ServerScriptService.Server.Services.EnvironmentService).LockWeather("Storm")`
  (`"Rain"`, `"Fog"`, `"Clear"`, …); zurück zum normalen Wechsel: `…LockWeather(nil)`
- Nacht: `require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(23, true)`
- Alle Fahrzeuge zurück an ihren Platz: `require(game.ServerScriptService.Server.Services.VehicleService).ResetAll()`
- Wachen und Kameras am Forschungsgelände aus / an:
  `require(game.ServerScriptService.Server.Services.EnemyService).SetGroupActive("research", false)` (bzw. `true`)

Hilfreich für Phase 9a (Server):

- Aktuellen Quest-Schritt ansehen: `print(require(game.ServerScriptService.Server.Services.QuestService).GetCurrent())`
- Den aktuellen Schritt überspringen (nur wenn er gerade dran ist), z. B.:
  `require(game.ServerScriptService.Server.Services.QuestService).CompleteStep("first_clue", "investigate")`
- Wachen am Kamm aus / an: `require(game.ServerScriptService.Server.Services.EnemyService).SetGroupActive("ridge", false)` (bzw. `true`)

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
5. **Pausenmenü:** P öffnet es mit *Einstellungen* und *Steuerung*, rechts daneben
   zwei Knöpfe für *Inventar* und *Tagebuch*.
   **Tagebuch** (eigener Bildschirm, Taste **J**): ein aufgeschlagenes Notizbuch. Links
   stehen die Aufgaben der aktuellen Quest (erledigte durchgestrichen) und die
   Nebenaufgaben, rechts die gelesenen Dokumente. Ein Dokument lässt sich von dort erneut
   öffnen; es liegt über dem Tagebuch, und nach dem Schließen ist das Tagebuch wieder da.
6. **Tod** (z. B. zwei Stürze von der Turmplattform): *DIR WIRD SCHWARZ VOR AUGEN*, ein
   Countdown, nach 6 s Wiedereinstieg im Haus.
7. **Tageslicht schnell prüfen:** in der Befehlszeile des **Servers** ausführen:

   ```lua
   require(game.ServerScriptService.Server.Services.EnvironmentService).SetClock(10, false)
   ```

## Manuell: Kampf und Wachen (Phase 5, ein Spieler)

**Vorbereitung:** In `Config/Game.luau` → `Debug` die Werte `SkipLobby`, `SkipIntro`,
`EnemiesFromStart` und `SpawnAtNorthfield` auf `true` setzen, `TraceEnemies` nach Wunsch.
Ohne Abkürzungen erscheinen die Wachen nach der Schlusssequenz von Kapitel 1; das
Gelände liegt dann westlich der Rangerstation am Ende eines schmalen Pfads.

**Tasten:** Linke Maustaste leichter Schlag, rechte Maustaste schwerer Schlag, Q halten
blocken, R ausweichen (mit Bewegungsrichtung; im Stand nach hinten). Gamepad: R1, R2, L1,
L2. Alle vier stehen im Pausenmenü unter *Steuerung*.

**Das Gelände:**

1. Du stehst auf dem Pfad und blickst nach Westen. Beim Betreten erscheint der Titel
   **SCHACHT 2**. Zu sehen sind:
   - ein Maschendrahtzaun mit offenem Tor zum Pfad und einem Warnschild
   - in der Mitte ein abgedeckter Schacht mit blauem Schimmer und einem rostigen
     Förderturm
   - ein Bürocontainer, ein Generator, Kisten und zwei Flutlichter
   - draußen ein weißer Pickup und Vermessungsfähnchen
2. Es gibt drei Wachen mit dunkler Mütze, Schlagstock und Brustlampe (nachts an):
   - eine steht am Tor und schaut den Pfad hinunter
   - eine läuft innen um den Schacht
   - eine läuft außen am Zaun entlang
3. Ruhige Wachen haben keine Anzeige über dem Kopf. Kommt eine Wache näher als etwa
   45 Studs, erscheint der Schleich-Tipp.

**Schleichen (nachts):**

1. Geduckt (C) und ohne Taschenlampe kommst du nah heran. Ungefähre Sichtweiten:
   - geduckt ohne Licht: etwa 19 Studs
   - aufrecht ohne Licht: etwa 31 Studs
   - mit Taschenlampe: bis etwa 60 Studs
   - im Flutlicht: wie am Tag, 70 Studs (geduckt etwa 42)
2. Schritte hören die Wachen beim Gehen bis etwa 16 Studs, beim Sprinten bis 34 und
   geduckt nur bis etwa 6. Hinter Wänden hört man genauso gut (siehe BUGS.md).
3. Bemerkt eine Wache etwas, erscheint ein gelbes **?**. Sie geht zu der Stelle, sieht
   sich etwa 7 s um und kehrt dann auf ihren Posten oder ihre Route zurück.
4. Sieht sie dich voll, erscheint ein rotes **!**. Nach einer kurzen Schrecksekunde
   rennt sie los. Andere Wachen in etwa 50 Studs Umkreis kommen nachsehen (**?**). Der
   Angriffs-Tipp erscheint.

**Kämpfen:**

1. Wird eine Wache feindlich oder verletzt, erscheinen über ihr der Name
   (*Northfield-Wachmann*) und ein Lebensbalken.
2. Ein leichter Schlag kostet wenig Ausdauer. Ein schwerer Schlag holt deutlich aus,
   kostet mehr Ausdauer und lässt die Wache taumeln. Ihr Angriff wird dadurch
   unterbrochen.
3. Die Wache hebt den Schlagstock über den Kopf und schlägt nach etwa einer halben
   Sekunde zu. Du hast drei Möglichkeiten:
   - Block von vorn (Q gehalten): wenig Schaden, kostet Ausdauer. Ohne genug Ausdauer
     bricht der Block, und du taumelst.
   - Ausweichen im richtigen Moment (R): kein Schaden.
   - Ein Treffer von hinten trifft immer voll.
4. Nach dem ersten erlittenen Treffer erscheinen die Tipps zu Block und Ausweichen, nach
   dem ersten eigenen Treffer der Tipp zum schweren Schlag.
5. Eine Wache hat 80 Lebenspunkte. Das sind etwa 7 leichte oder 4 schwere Schläge;
   Wachen blocken nicht. Bei 0 fällt sie um (k.o.), die Anzeige verschwindet. Nach
   2 Minuten verschwindet der Körper.
6. **Platzhalter-Posen:** Die Arme bewegen sich beim Schlagen, Blocken und Taumeln nur
   einfach (keine echten Animationen, siehe ASSETS.md). Töne fehlen ebenfalls.

**Entkommen:**

1. Sprinten ist schneller als eine rennende Wache, solange die Ausdauer reicht.
2. Sieht sie dich länger als 4 s nicht, sucht sie (gelbes **?**) und kehrt nach etwa
   14 s um.
3. Weiter als 150 Studs von ihrem Posten verfolgt sie niemanden: Sie kehrt um.

**Tod allein:**

- Allein führt ein tödlicher Treffer direkt zum Tod (am Boden liegt man nur, wenn jemand
  helfen kann).
- Der Todesbildschirm zählt bis zum Wiedereinstieg herunter.
- Alle Wachen kehren unverletzt auf ihre Posten zurück, auch bewusstlose.

**Im Output-Fenster** dürfen keine Fehler von `CombatService`, `EnemyService`,
`HealthService`, `CombatController` oder `EnemyController` stehen. Mit `TraceEnemies`
zeigt `[Enemy] … path failed` an, dass eine Wache einen Weg nicht berechnen konnte.
Bleibt eine Wache dauerhaft an einer Stelle hängen, bitte Position und Output-Zeilen
notieren.

## Manuell: Inventar, Gegenstände und Nebenaufgaben (Phase 6, ein Spieler)

**Vorbereitung:** Für das Inventar reicht `SkipLobby` und `SkipIntro`. Für das
Bürocontainer-Rätsel zusätzlich `SpawnAtNorthfield` (und `EnemiesFromStart`, wenn die
Wachen dabei sein sollen). Die Befehle zum Verletzen und Batterie-Leeren stehen oben
unter *Abkürzungen für Studio*.

**Tasten:** **I** öffnet das Inventar (Gamepad: Steuerkreuz links, Handy: Knopf
*Inventar* oben rechts), **J** das Tagebuch (Handy: Knopf *Tagebuch*), **H** heilt
(Gamepad: Y). Alle stehen im Pausenmenü unter *Steuerung*. Inventar und Tagebuch sind
eigene Bildschirme, nicht mehr Reiter im Pausenmenü.

**Startausrüstung und Inventar:**

1. Nach dem Start **I** drücken. Erwartet: ein eigener Bildschirm im Stil einer
   Stofftasche (dunkelbraun, mit Naht am Rand):
   - oben die Reiter **Inventar** (markiert) und **Tagebuch**, rechts ein Hinweis
     *„[I] oder [E]: schließen · [J]: Tagebuch“* und ein **×**
   - links *„Plätze: 2/8 · Waffe: Fäuste“* und darunter 8 Felder: *Taschenlampe* und
     *Batterien*, jeweils mit einem Farbquadrat statt eines Bildes, dazu 6 leere Felder
   - rechts die Beschreibung des ausgewählten Gegenstands (anfangs der erste) mit den
     Knöpfen *Benutzen* und *Ablegen*; bei der Taschenlampe gibt es keinen Knopf
2. Ein Feld anklicken: Es bekommt einen bernsteinfarbenen Rand, rechts erscheinen seine
   Beschreibung und Knöpfe. Mehr als 6 Batterien belegen zwei Felder (Stapel zu 6).
3. **I**, **E**, **P** oder das **×** schließen das Inventar. **J** wechselt direkt
   zum Tagebuch, **I** von dort zurück. Esc öffnet weiterhin das Roblox-Menü.
4. Ethans Handy (nach dem Fund im Wald) steht unter **FÜR DIE GRUPPE** als kleineres
   Feld; ausgewählt zeigt es seine Beschreibung und den Hinweis, dass wichtige
   Gegenstände der ganzen Gruppe gehören. Es belegt keinen Platz und hat keine Knöpfe.

**Gegenstände aufheben:**

1. Im Haus, Küche: die Batterien aufheben (**E**). Erwartet: Meldung *„+1 Batterien“*,
   im Inventar jetzt ×2, und der Tipp *„[I] öffnet dein Inventar …“*.
2. Im Hinterzimmer mit der Waschmaschine: zwei **Verbände** auf der Maschine und eine
   **Brechstange** auf dem Boden an der Trennwand. Nach der Brechstange erscheint der
   Tipp zur Waffe.
3. Weitere Fundorte: Rangerstation (Batterien ×2, Erste-Hilfe-Kasten in der hinteren
   Ecke, eine zweite Brechstange am vorderen Fenster), Corner Mart in Downtown
   (Batterien ×2 und ein Verband auf der Kassentheke), im Bürocontainer an SCHACHT 2
   (Erste-Hilfe-Kasten).
4. **Volle Taschen:** Mit dem Gib-Befehl `Give(game.Players.NAME, "crowbar", 8)` die
   freien Plätze füllen (jede Brechstange belegt einen Platz). Dann etwas Neues
   aufheben:
   *„Deine Taschen sind voll: … passt nicht mehr hinein.“* Der Gegenstand bleibt liegen.
   Passt nur ein Teil (Stapel), erscheint *„Nicht alles passt in deine Taschen: …“*, und
   der Rest bleibt liegen.

**Heilen:**

1. Verletzen (Befehl oben oder Sturz). Ab unter 60 % Leben mit Verband im Gepäck
   erscheint der Tipp *„Du bist verletzt. [H] benutzt …“*.
2. **H** drücken: Unten in der Mitte läuft ein Balken *„Benutze: Verband“* etwa 2,5 s.
   Währenddessen gehst du deutlich langsamer und kannst nicht schlagen, blocken oder
   ausweichen. Danach *„+25 Leben“*, ein Verband weniger.
3. Bei viel fehlendem Leben (über 25) und einem Erste-Hilfe-Kasten nimmt **H** den
   Kasten (4,5 s, +60). Bei wenig fehlendem Leben nimmt **H** den Verband.
4. **Unterbrechen:** Während des Balkens Schaden nehmen (Befehl mit kleinem Wert, oder
   eine Wache): *„Unterbrochen: Verband“*, der Verband bleibt im Inventar.
5. Bei vollem Leben: *„Du bist nicht verletzt.“* Ohne Heilmittel:
   *„Du hast nichts dabei, um dich zu verarzten.“*
6. Dasselbe über das Inventar: Verband auswählen, *Benutzen*. Das Inventar schließt
   sich, und der Balken startet.

**Taschenlampe und Batterien:**

1. Taschenlampe leeren (Befehl oben). War das Licht an, geht es aus.
2. **F** drücken, mit Batterien im Inventar: *„Neue Batterien eingelegt.“*, das Licht
   geht an, eine Batterie weniger. Ohne Batterien: *„Die Batterien sind leer.“*
3. *Benutzen* bei *Batterien* im Inventar: 1 s Balken, dann
   *„Batterien: Taschenlampe +35 %“*. Bei voller Lampe:
   *„Deine Taschenlampe ist schon voll geladen.“*

**Brechstange:**

1. Im Inventar die Brechstange auswählen, *Ausrüsten*: *„Ausgerüstet: Brechstange“*.
   Ihr Feld bekommt unten einen bernsteinfarbenen Strich, die Beschreibung zeigt
   **AUSGERÜSTET**, oben steht *„Waffe: Brechstange“*. Die Figur hält eine rote Stange
   in der rechten Hand (einfache Teile, Platzhalter).
2. Schläge gegen eine Wache machen sichtbar mehr Schaden als mit Fäusten (×1,6) und
   reichen etwas weiter.
3. *Wegstecken*: *„Waffe weggesteckt. Du kämpfst mit den Fäusten.“*, die Stange
   verschwindet.
4. Nach Tod und Wiedereinstieg ist die ausgerüstete Brechstange wieder in der Hand.

**Ablegen:**

1. Im Inventar *Verband* auswählen, *Ablegen*: *„Abgelegt: 1 × Verband“*. Das Inventar
   bleibt offen, der Verband bleibt ausgewählt, solange noch einer da ist. Vor dir liegt ein
   heller Block mit dem Aufheben-Hinweis *Verband*.
2. Wieder aufheben geht wie bei jedem Fundstück. Nach 10 Minuten verschwindet ein
   abgelegter Gegenstand.
3. Bitte auch an einer Wand, auf der Treppe und auf Möbeln ablegen (BUGS B-026): Der
   Block soll erreichbar auf dem Boden oder der Oberfläche liegen.

**Nebenaufgabe „Das Büro an Schacht 2“:**

1. Das Gelände SCHACHT 2 betreten: *„Neue Nebenaufgabe: Das Büro an Schacht 2“*. Auf
   dem HUD steht unter der Hauptaufgabe **NEBENAUFGABE** mit
   *„Verschafft euch Zutritt zum Bürocontainer“*.
2. Ohne Brechstange an der Tür des Bürocontainers **E**:
   *„Abgeschlossen. Ein billiges Schloss – …“*
3. Mit Brechstange im Inventar (ausgerüstet oder nicht): *„Du stemmst die Tür mit der
   Brechstange auf.“* Die Tür öffnet sich und bleibt ab jetzt für alle unverschlossen.
   Die Nebenaufgabe springt auf *„Durchsucht das Büro“*.
4. Drinnen: Schreibtisch mit **Klemmbrett**, Funkgerät, Spind, Erste-Hilfe-Kasten und
   eine Deckenlampe. Das Klemmbrett lesen: **Dienstplan Nachtschicht – Schacht 2**.
5. Danach *„Nebenaufgabe erledigt: Das Büro an Schacht 2“* und *„Belohnung: 2 ×
   Batterien“*. Im Tagebuch steht die Aufgabe unter **NEBENAUFGABEN** mit
   *„· erledigt“*, der Dienstplan unter den Dokumenten.

**Nebenaufgabe „Millies Lieferung“:**

1. Im Diner mit Millie reden. Im Menü erscheint *„Kann ich Ihnen irgendwie helfen?“*.
   Sie erzählt von der Kiste an der Tankstelle und fragt, ob du sie holst.
2. *„Klar, ich hole sie.“*: *„Neue Nebenaufgabe: Millies Lieferung“*, auf dem HUD
   *„Holt Millies Kiste an der Tankstelle“*. (*„Vielleicht später.“* startet nichts;
   die Frage bleibt im Menü.)
3. An der Northway-Tankstelle neben dem Kiosk steht eine Holzkiste mit der Aufschrift
   **MILLIE'S DINER**. Aufheben: Sie erscheint im Inventar unter **FÜR DIE GRUPPE**, die
   Aufgabe springt auf *„Bringt die Kiste zu Millie“*.
4. Bei Millie: *„Ich habe Ihre Kiste von der Tankstelle.“* Danach *„Abgegeben: Millies
   Lieferkiste“*, Millies Dank, *„Nebenaufgabe erledigt: Millies Lieferung“* und
   *„Belohnung: 2 × Verband“*.
5. **Umgekehrte Reihenfolge** (neues Spiel): erst die Kiste aufheben, dann zu Millie.
   Statt *„Kann ich Ihnen irgendwie helfen?“* steht im Menü *„An der Tankstelle stand
   eine Kiste mit Ihrem Namen drauf.“* Diese Antwort startet und erledigt die
   Nebenaufgabe in einem Zug (Belohnung wie oben).

**Im Output-Fenster** dürfen keine Fehler von `InventoryService`, `QuestService`,
`InventoryController`, `UIController` oder `[UI]` stehen, und keine Warnung
`unknown effect` oder `unknown condition`.

## Manuell: Spielstände (Phase 7, ein Spieler)

**Teil A – mit dem Ersatzspeicher (Standard, `StudioStore = "Mock"`):**

1. **Play.** Im Menü steht kurz *„Spielstand wird geladen …“*, dann der Hinweis
   *„Studio-Test: Spielstände bleiben nur bis zum Ende dieses Tests erhalten.“* Der
   Start-Knopf heißt **Spiel starten** (noch kein Kontrollpunkt). Im Output keine Zeile
   mit `[DataService]`.
2. **Spiel starten:** Intro und Kapitel 1 wie bisher. Taschenlampe und eine Batterie
   sind da.
3. **Kontrollpunkt:** Kapitel 1 zu Ende spielen (oder Befehl oben). Erwartet:
   *„Fortschritt gespeichert: Kapitel 1 abgeschlossen – freie Erkundung“*.
4. **Einstellungen:** Eine Einstellung ändern, Pausenmenü schließen. Keine Warnung
   `[NetServer] dropped SaveSettings` im Output, auch nicht beim schnellen Ziehen eines
   Schiebereglers.

**Teil B – mit dem echten Speicher.** Einrichten:

- Den Ort veröffentlichen (**File → Publish to Roblox**), dann **Game Settings →
  Security → Enable Studio Access to API Services** einschalten.
- In `src/shared/Config/Save.luau` `StudioStore = "DataStore"` setzen.
- Achtung: Studio schreibt dann in den echten Speicher des Spiels. Danach wieder auf
  `"Mock"` stellen.

1. **Play:** Der Ersatzspeicher-Hinweis fehlt.
2. **Sprache:** Auf *English* stellen, 3 Sekunden warten, **Stop**, **Play**. Das Menü
   ist zuerst kurz deutsch und dann englisch (BUGS B-031). Zurück auf Deutsch stellen.
3. **Inventar:** Spiel starten, einen Verband und die Brechstange aufheben, die
   Brechstange ausrüsten, die Taschenlampe eine Weile brennen lassen (Ladung merken).
   **Stop**, **Play**, **Spiel starten**. Erwartet: dieselben Gegenstände, die
   Brechstange in der Hand, dieselbe Ladung, **keine** zweite Batterie aus der
   Startausrüstung.
4. **Kontrollpunkt und Fortsetzen:** Kapitel 1 beenden (oder Befehl), **Stop**,
   **Play**. Im Menü: **Fortsetzen**, darüber *„Fortsetzen bei: Kapitel 1
   abgeschlossen – freie Erkundung“*, darunter **Neues Spiel**. **Fortsetzen**:
   - kein Intro, *„Spielstand geladen: …“*, Ziel *Freie Erkundung*;
   - am Aussichtsturm ist das Vorhängeschloss weg, die Kabinentür offen, das Funkgerät
     glüht schwach; die Wachen an SCHACHT 2 sind da;
   - Ethans Handy steht im Inventar unter **FÜR DIE GRUPPE** und im Tagebuch, und es
     liegt nicht mehr am Turm.
5. **Nebenaufgabe nach dem Kontrollpunkt:** In der freien Erkundung *Millies Lieferung*
   abschließen (Belohnung: 2 Verbände). **Stop**, **Play**, **Fortsetzen**. Erwartet: im
   Tagebuch erledigt, die Kiste steht nicht wieder an der Tankstelle, Millie bietet die
   Aufgabe nicht noch einmal an, die Verbände sind noch da.
6. **Neues Spiel:** einmal klicken. Der Knopf heißt *„Wirklich neu beginnen?“*, darüber
   steht die Warnung. 5 Sekunden warten: wieder **Neues Spiel**. Zweimal klicken: Das
   Intro läuft, nur die Startausrüstung ist da, Kapitel 1 beginnt von vorn, die
   Einstellungen sind geblieben.
7. **Fortschritt im Kapitel und Belohnung nur einmal:** Direkt nach dem neuen Spiel in
   Kapitel 1 *Millies Lieferung* erledigen (2 Verbände), **Stop**, **Play**. Es gibt noch
   keinen Kontrollpunkt, also **Spiel starten**: Kapitel 1 beginnt von vorn (BUGS
   B-029), die Verbände sind noch da. Die Lieferung noch einmal erledigen. Erwartet:
   *„Diese Belohnung hast du schon erhalten.“*, keine neuen Verbände.
8. **Ladefehler:** API-Zugriff wieder ausschalten (Einstellung `"DataStore"` lassen),
   **Play**. Nach etwa 15 Sekunden: Rauswurf mit *„Dein Spielstand konnte nicht geladen
   werden … Es wurde nichts überschrieben …“*. Danach API-Zugriff wieder ein: Der alte
   Spielstand ist unverändert da.

**Im Output-Fenster** dürfen keine Fehler von `DataService`, `LobbyService` oder
`StoryService` stehen. `[DataService] … failed (attempt …)` ist nur mit ausgeschaltetem
API-Zugriff (Schritt 8) erwartet.

## Manuell: Wetter, Fahrzeuge und der Osten (Phase 8a, ein Spieler)

Für die schnellen Prüfungen `Debug.SkipLobby` und `Debug.SkipIntro` auf `true` setzen.
Stelle am Ende alle Abkürzungen wieder auf `false`.

**Wetter** (`Debug.ForceWeather = "Rain"`, danach `"Storm"`):

1. **Regen:** Draußen fallen Regentropfen um dich herum, auch wenn du dich bewegst oder
   die Kamera drehst. Der Himmel ist etwas dunkler, Nebel etwas dichter.
2. **Unter Dach:** Stell dich unter das Vordach am Tor von BLACKWOOD RESEARCH oder geh
   ins Haus (Maple Street): Der Regen hört dort auf (er kommt draußen wieder).
3. **Gewitter:** Alle 7 bis 24 Sekunden blitzt es: kurz sehr hell, zweimal. Der Donner
   kommt später, je weiter der Blitz weg ist (bis 6 s), nahe Blitze schütteln die Kamera
   leicht. **Hinweis:** Die Sounds (Regen, Donner) sind noch leer, du hörst also nichts.
4. **Einstellungen → GRAFIK:** *Regen-Effekte* aus → keine Tropfen mehr; *Blitze (helles
   Aufleuchten)* aus → kein Aufleuchten mehr (der Donner bleibt).
5. **Wechsel:** Mit `ForceWeather = false` wechselt das Wetter von selbst alle paar
   Minuten, die Übergänge sind weich (kein Sprung im Nebel).

**Fahrzeug: Einsteigen und Aussteigen** (vor dem Haus in der Maple Street steht ein
dunkelgrauer Pickup):

1. Geh an den Pickup: Die Aufforderung *Einsteigen* erscheint. Drücke E: Du sitzt am
   Steuer, ein Tipp erklärt die Steuerung (*„Du fährst. W/S: Gas und Bremse · A/D: lenken
   · G: hupen · Leertaste: aussteigen“*), unten erscheint der Tacho (*„0 km/h“*).
2. Die Kamera ist weiter weg (Fahrzeugkamera). Kampf-, Sprint- und Duck-Tasten tun nichts.
3. **Leertaste:** Du stehst neben dem Pickup (nicht darin oder darunter).

**Fahrzeug: Richtung** (wichtigster Test, BUGS B-034):

1. Steig ein und halte **W**: Der Pickup muss **vorwärts** fahren (die Motorhaube voraus).
2. Halte **S** aus dem Stand: Er fährt rückwärts. **S** während der Fahrt bremst.
3. **A** lenkt nach **links**, **D** nach rechts.
4. **Falls etwas falsch herum ist:** In `src/shared/Config/Vehicles.luau` ändern –
   fährt W rückwärts: `DriveSign = 1`; lenkt A nach rechts: `SteerSign = 1`. Bitte
   melde mir, welchen Wert du ändern musstest.

**Fahrzeug: Fahren:**

1. Fahr die Maple Street hinunter und auf der Main Street nach Osten: Die Straße geht als
   **Route 9** weiter. Die Ortsanzeige zeigt *ROUTE 9* bzw. *INDUSTRIEGEBIET*.
2. Höchstgeschwindigkeit etwa 70 km/h; der Tacho zeigt sie. Bei hoher Geschwindigkeit
   lenkt der Pickup weniger stark ein.
3. **Hupe:** G. Nachts gehen die Scheinwerfer an, sobald jemand am Steuer sitzt.
4. **Umkippen:** Bleibt der Pickup einige Sekunden auf der Seite oder dem Dach liegen, wird
   er wieder aufgestellt.
5. **Stehen lassen:** Steig auf einer Schräge aus: Der Pickup rollt nicht weg
   (Handbremse).
6. **Bitte melden:** Wie fühlt sich das Fahren an (zu schnell, zu träge, springt er über
   Bordsteine, bleibt er an Schienen hängen)? Erscheint im Output
   `[VehicleService] vehicle #… back to its spot`, ohne dass er verloren ging?

**Der Osten** (`Debug.SpawnAtResearch = true` oder hinfahren):

1. **Route 9:** Zweispurige Straße mit Mittellinie, Strommasten mit Leitungen,
   Schildern (*ROUTE 9 EAST*, *BRIDGE OUT AHEAD*) und am Ende Absperrungen
   (*ROAD CLOSED / BRIDGE OUT*) vor einem Hügel. Dahinter kommt man nicht weiter
   (unsichtbare Wand).
2. **Sägewerk** (nördlich der Straße, beim Ortsausgang): Zaun mit offener Einfahrt,
   Sägehalle, Büro, rostiger Kegel-Ofen, Holzstapel, ein roter Pickup. Halle und Büro
   sind verschlossen und sagen warum (*„Mit Kette und Vorhängeschloss gesichert. …“*).
3. **Umspannwerk:** eingezäunt, das Tor sagt *„Verschlossen. Hinter dem Zaun brummen die
   Transformatoren.“*
4. **Südlich der Straße:** zwei Lagerhallen (verschlossen), dahinter ein Schotterweg zu
   den Gleisen mit Güterwagen, Prellböcken und dem Stellwerk (verschlossen).
5. **Gelände prüfen:** Keine Bäume auf Straße, Höfen oder Gleisen; keine Steilwände aus
   Gelände am Rand von Sägewerk und Umspannwerk (BUGS B-039); keine Lücke, durch die man
   aus der Karte fällt. Vom Stadtwald aus kommt man ohne Wand in den Osten.

**Blackwood Research: Tor, Wachen, Kameras** (bei Nacht und bei Tag):

1. Ortsanzeige *BLACKWOOD RESEARCH*. Zufahrt mit Schranke, Pförtnerhaus, Vordach mit
   *NORTHFIELD ENERGY · BLACKWOOD RESEARCH*, ein Wachmann neben dem Pförtnerhaus, das
   geschlossene Tor im 12 Studs hohen Zaun. Dahinter: Hauptgebäude mit Schrift auf dem
   Dach, Labor B, Parkplatz mit Autos, Funkmast mit rotem Blinklicht.
2. **Tor, Pförtnerhaus, Eingänge** erklären sich (*„Das Tor öffnet nur von innen. …“*).
3. **Zaun:** Man kommt nicht hinüber, auch nicht vom Dach des Pickups aus (unsichtbare
   Sperre über dem Zaun).
4. **Streifen:** Zwei Wachen laufen außen um den Zaun, in entgegengesetzter Richtung.
5. **Kameras:** Fünf Kameras auf Masten (am Tor und an den Ecken) schwenken langsam hin
   und her; ihre Lampe leuchtet grün.
6. **Entdeckt werden:** Stell dich gut sichtbar vor eine Kamera (bei Tag, ohne zu ducken):
   - Die Lampe wird **gelb** (Verdacht), nach etwa 1 bis 4 Sekunden **rot blinkend**
     (Alarm; je näher du stehst, desto schneller).
   - Alle bekommen *„Eine Kamera hat euch entdeckt – die Wachen sind unterwegs!“*; im
     Output steht `[SecurityCameraService] SecurityCamera_… raised the alarm, … guard(s) sent`.
   - Wachen in der Nähe kommen zu der Stelle (*„?“*), sehen sie dich, folgt die Jagd wie
     in Phase 5.
   - Gehst du aus dem Bild, wird die Lampe nach etwa 8 Sekunden wieder gelb, dann grün.
7. **Schleichen:** Nachts, geduckt und ohne Taschenlampe erkennen dich die Kameras erst
   viel näher; mit eingeschalteter Taschenlampe sofort weiter weg. Hinter der Kamera
   (außerhalb des Schwenks) sieht sie dich nie.
8. **Wetter:** Bei Regen und Gewitter sehen und hören Wachen und Kameras schlechter.
9. **Motor:** Fahr mit dem Pickup schnell an einer Wache vorbei: Sie hört den Motor
   (*„?“*), die Hupe hört sie noch weiter.

## Manuell: Pine Street, Waldorte, Verkehr und Passanten (Phase 8b, ein Spieler)

Für die schnellen Prüfungen `Debug.SkipLobby` und `Debug.SkipIntro` auf `true` setzen.
Für Verkehr und Passanten bei Tag zusätzlich `Debug.ForceDaylight = true` (13 Uhr: mehr
Autos und Passanten als am Abend). Stelle am Ende alle Abkürzungen wieder auf `false`.

**Pine Street** (Südseite der Main Street, im Osten der Innenstadt; blaue Schilder
*H HOSPITAL – PINE ST* zeigen hin):

1. Ortsanzeige *PINE STREET – Schule · Krankenhaus*. Straßenschild *MAIN ST / PINE ST*,
   Stoppschild, *NO OUTLET*, zwei Zebrastreifen, Laternen (nachts an, eine flackert), am
   Ende ein Wendekreis mit Gehweg rundherum.
2. **Schule** (Westseite): Ortsanzeige *BLACKWOOD HIGH SCHOOL – Heimat der Timberwolves*.
   Hauptgebäude mit Vordach und Schrift, Fahnenmast, Anzeigetafel *NO CLASSES THIS WEEK /
   POWER OUTAGES / STAY SAFE*, Turnhalle (*HOME OF THE TIMBERWOLVES*), Parkplatz mit zwei
   gelben Schulbussen und *BUSES ONLY*, dahinter das Footballfeld mit Toren, Tribüne,
   Anzeigetafel und drei Flutlichtmasten (aus).
3. **Türen der Schule:** *„Abgeschlossen. Wegen der Stromausfälle fällt der Unterricht
   diese Woche aus.“* und an der Turnhalle *„Abgeschlossen. Durch die Scheibe siehst du
   die Tribünen im Dunkeln.“*
4. **Tribüne:** Man kann die Stufen hinaufgehen und fällt hinten nicht hinunter.
5. **Krankenhaus** (Ostseite): Ortsanzeige *KREISKRANKENHAUS – Northfield County ·
   Notaufnahme rund um die Uhr*. Hoher Bau mit Leuchtschrift *NORTHFIELD COUNTY
   HOSPITAL* auf dem Dach, Hubschrauberlandeplatz mit H und rot blinkendem Licht,
   Vordach *MAIN ENTRANCE*, Notaufnahme mit leuchtendem *EMERGENCY*, Rettungswagen unter
   dem Vordach *AMBULANCE ONLY*, Parkplatz *STAFF PARKING*, Hof mit Generator hinter
   einem Zaun.
6. **Türen des Krankenhauses:** Haupteingang *„Wegen der Stromausfälle ist der
   Haupteingang zu. …“*, Notaufnahme *„Die Schiebetür reagiert nicht. …“*
7. **Gelände prüfen:** Keine Bäume auf Straße, Höfen, Parkplätzen und Spielfeld; keine
   Steilwände aus Gelände am Rand (BUGS B-045); geparkte Autos stehen in den Parklücken,
   nicht in Einfahrten; nichts schwebt.

**Cedar Lake** (ganz im Westen der Main Street, auf der Nordseite; braunes Schild
*CEDAR LAKE / TRAILHEAD 1/4 MI*):

1. Schotterweg nach Norden, offenes Schranktor mit *DAY USE ONLY / GATE CLOSES AT DUSK*.
2. **Wanderparkplatz:** Ortsanzeige *CEDAR LAKE – Wanderparkplatz und Bootssteg*.
   Infotafel mit Karte und Brett: Clara Reyes' Vermisstenplakat lässt sich lesen.
   Toilettenhäuschen (*„Abgeschlossen. „Saisonende – …““*), Bärenmülltonne, Wegweiser
   *CEDAR LAKE 0.3 MI / NO SWIMMING*.
3. **Pfad** mit blauen Markierungen an Pfosten bis zum See.
4. **See** (BUGS B-044): Wasser mit flachem Ufer, keine Löcher oder Kanten im Gelände,
   die Wasserfläche liegt knapp unter dem Steg. Ins Wasser gehen: Man schwimmt und kommt
   am Ufer wieder heraus.
5. **Steg:** begehbar, am Ende eine Bank, ein Rettungsring, ein Ruderboot am Seil,
   Schilf, Schild *NO SWIMMING*. Die Pfosten kommen nicht durch die Bretter.
6. **Zeltplatz** (Ostufer, Pfosten *3*): kalte Feuerstelle, zwei Picknicktische, ein
   Zelt, Bärenbox, Brennholz.

**Das verlassene Lager** (auf dem Forstweg Richtung Aussichtsturm, gut 100 Studs vor der
Lichtung steckt westlich am Wegrand ein Pfahl mit orangem Markierungsband):

1. Ein schmaler Trampelpfad führt nach Westen in den Wald.
2. Ortsanzeige *VERLASSENES LAGER – Hier hat jemand länger gewohnt*. Am Ende des Pfads
   eine Stolperleine mit Blechdosen und ein Schild *PRIVATE / KEEP OUT*.
3. Wohnwagen: *„Von innen verriegelt. Durch einen Spalt im Vorhang siehst du Funkgeräte,
   Landkarten und Kaffeebecher.“*
4. Plane als Unterstand mit Feldbett und Stuhl, kalte Feuerstelle, Funkmast mit
   Abspannseilen und einem Antennendraht zum Wohnwagen, Wäscheleine mit grünem Hemd,
   Kanister. Nichts steckt im Wohnwagen oder schwebt.

**Verkehr** (`Debug.ForceDaylight = true`):

1. Einige Sekunden nach dem Start fahren Autos (bei Tag bis zu 4, abends 3, nachts 1).
   Im Explorer enthält `Workspace.Traffic` die Modelle `TrafficCar…`.
2. **Rechtsverkehr:** Auf der Main Street fahren Autos nach Osten auf der Spur an der
   Südseite (Seite der Bank), nach Westen auf der Nordseite. Die Autos stehen auf der
   Straße (nicht schwebend, nicht im Boden), schauen in Fahrtrichtung und fahren flüssig
   um Kurven.
3. **Wenden:** Auf Route 9 fahren Autos bis kurz vor die Absperrung an der Brücke, wenden
   und kommen zurück; im Westen wenden sie vor den Absperrungen am Ortsrand.
4. **Stoppschilder:** Autos aus der Maple Street und der Pine Street halten an der
   Haltelinie ganz an, warten etwa eine Sekunde und biegen erst ab, wenn kein anderes
   Auto kommt.
5. **Links abbiegen:** Ein Auto, das von der Main Street links in die Maple Street
   abbiegt, wartet, wenn Gegenverkehr kommt.
6. **Wendekreis:** In der Pine Street fahren Autos bis zum Wendekreis, umrunden ihn und
   kommen auf der anderen Spur zurück.
7. **Abstand:** Fahren zwei Autos hintereinander, hält das hintere Abstand und bremst mit.
8. **Für dich halten:** Stell dich auf die Fahrbahn: Ein Auto bremst und bleibt vor dir
   stehen; gehst du weg, fährt es weiter. Dasselbe mit dem Pickup quer auf der Straße.
9. **Nachts** (`ForceDaylight = false`): Scheinwerfer und Rücklichter leuchten.
10. **Bitte melden:** Fahren Autos rückwärts, quer, durcheinander hindurch oder durch
    Spieler? Ruckeln oder springen sie? Tauchen sie sichtbar aus dem Nichts auf? Gibt es
    Zeilen mit `[TrafficService]` im Output?

**Passanten** (`Debug.ForceDaylight = true`):

1. Auf den Gehwegen der Main Street, Maple Street und Pine Street gehen Menschen (bei Tag
   bis zu 7, abends 3, nachts höchstens einer, dann mit Taschenlampe). Im Explorer:
   `Workspace.Pedestrians`.
2. Sie bleiben auf den Gehwegen, überqueren Straßen nur auf den Zebrastreifen, bleiben
   ab und zu stehen und gehen dann weiter. Autos halten für sie.
3. **Ansprechen:** Geh zu einem Passanten: *Sprechen* (*Passant*). Drücke E: Er bleibt
   stehen, dreht sich zu dir, und über ihm erscheint eine Sprechblase, z. B.
   *„Haltet euch vom Wald fern. Ich mein's ernst.“* Nach etwa 5 Sekunden verschwindet
   sie, und er geht weiter. Sprichst du ihn noch einmal an, sagt er meist etwas anderes.
4. **Sprache:** Stell die Sprache auf Englisch: Der nächste Satz ist englisch.
5. **Bitte melden:** Bleiben Passanten an Bänken, Schildern oder Laternen hängen? Gehen
   sie außerhalb der Zebrastreifen über die Fahrbahn? Erscheinen sie direkt vor dir?
   Sehen sie aus wie Klötze (dann steht `[RigBuilder] could not build …` im Output)?

## Manuell: Kapitel 2 und 3 (Phase 9a, ein Spieler)

**Dieser Abschnitt lief noch nie in Studio.** Alles ist nur geschrieben und gelesen.
Rechne mit Fehlern bei Kamerafahrten, bei den Plätzen der Figuren und bei Türen. Bitte
kopiere jede Output-Zeile mit `[Chapter2]`, `[Chapter3]`, `[StoryService]`,
`[NPCService]`, `[CutsceneService]`, `[DialogueService]` oder `[RidgeSite]` in den
Fehlerbericht.

**Abkürzungen:**

- Ganzer Ablauf ohne Kapitel 1: `Debug.StartAtCheckpoint = "chapter1_done"` (die Nacht
  nach dem Turm, zu Hause), `Debug.SkipLobby = true`.
- Einzelne Teile: die anderen Werte von `StartAtCheckpoint` (siehe „Abkürzungen für
  Studio“).
- Nur das Gelände am Kamm: `Debug.SpawnAtRidge = true` und `Debug.ForceDaylight = true`.

Die Kapitel stellen die Uhr selbst. Lass `ForceDaylight` für die Kapitel aus. Stelle am
Ende alle Abkürzungen wieder auf `false`.

**Die Nacht nach dem Turm** (`StartAtCheckpoint = "chapter1_done"` oder das Ende von
Kapitel 1):

1. Es ist Nacht, ihr seid zu Hause. Die Aufgabe lautet *Geht nach Hause und schlaft ein
   paar Stunden*. Im Output steht
   `[LobbyService] Studio test: the story starts at checkpoint 'chapter1_done'`.
2. Auf dem Sofa im Wohnzimmer liegt eine Decke: *Schlafen* (*Sofa*). Nach E erscheint ein
   Gruppengespräch ohne Namen: *„Es ist spät. Ethan ist weg, …“*
   - Antwort *Noch nicht.*: *„Wenn ihr so weit seid: Die Decke liegt auf dem Sofa.“*, und
     sonst passiert nichts.
   - Danach noch einmal, diesmal *Schlafen. Morgen wird ein langer Tag.*:
     *„Ihr legt euch hin. …“*
3. Die Zwischensequenz von Kapitel 2 beginnt:
   - Schwarzbild mit der Karte *KAPITEL ZWEI – Der erste Hinweis*.
   - Das Haus am Morgen, Untertitel *„Freitag, 18. Oktober. …“*.
   - Ein Schnitt zum Schild von Arthurs Werkstatt, Untertitel *„Arthur hat gesagt: morgen
     früh, …“*.
4. Danach ist es Morgen (etwa 8:10 Uhr), und ihr seid im Wohnzimmer. Es erscheinen
   *Fortschritt gespeichert: Kapitel 2 – Freitagmorgen* und die Aufgabe *Geht zu Arthurs
   Werkstatt*. Das Sofa bietet *Schlafen* nicht mehr an.

**Arthurs Werkstatt** (Westende der Main Street, Südseite):

5. **Außen:**
   - Schild *BLACKWELL RADIO & TV - REPAIRS*, ein *CLOSED*-Schild, Fernseher im
     Schaufenster.
   - Im Hof ein hoher Antennenmast mit Spannseilen und einem rot blinkenden Licht.
   - In der Einfahrt ein alter grüner Pickup.
   - Die Ladentür lässt sich öffnen. Vor Kapitel 2 kam stattdessen: *„Abgeschlossen. Ein
     Schild an der Tür: „Reparaturen nach Absprache.““*
6. **Innen:**
   - Ortsanzeige *BLACKWELL RADIO & TV – Arthurs Werkstatt*, Aufgabe *Sprecht mit
     Arthur*.
   - Vorn der Laden: Theke, Radios, Kasse, Regale. Durch einen Durchgang geht es nach
     hinten in die Werkstatt.
   - Arthur steht an der Werkbank. Darauf: Oszilloskop (dunkler Bildschirm),
     Tonbandgerät, Radio, Lampe, ein Bilderrahmen.
   - Die Hintertür führt in den Hof.
7. **Gespräch:** *„Da seid ihr ja. Kommt rein und macht die Tür zu. …“* Die Antwort *„Wir
   müssen Ihnen etwas sagen. …“* erscheint nur, wenn ihr Arthur in Kapitel 1 das Handy
   verschwiegen habt. Mit `StartAtCheckpoint` habt ihr es ihm gezeigt; dort erscheint sie
   also nicht.
8. **Aufnahme:**
   - Arthur dreht sich zur Werkbank. Untertitel *Arthur Blackwell: „Dann hören wir mal,
     was da drauf ist.“*
   - Kurze Zwischensequenz an der Werkbank: Der Bildschirm des Oszilloskops leuchtet
     grün.
   - Untertitel *„Bandrauschen. …“*, *„Ein tiefer Ton, alle 7,3 Sekunden …“* und
     *Ethan (Aufnahme): „… Lichter zwischen den Bäumen …“*. Das Bild flackert kurz
     (Störung).
   - Der Ton `RestoredSignal` hat noch keine Sound-ID (ASSETS.md). Es bleibt also still.
9. **Das nächste Gespräch beginnt von selbst:** *„Habt ihr das gehört? Dieser Ton, …“*
   Dabei erscheint *Neu im Tagebuch: Ethans Aufnahme – wiederhergestellt*. Das Dokument
   steht im Tagebuch: Zeitstempel und Arthurs Notiz am Rand.
10. **Danach:**
    - Aufgabe *Hört euch in der Stadt um*.
    - Untertitel *Arthur Blackwell: „Die Gazette, die Polizei, Ethans Mutter. …“*.
    - *Fortschritt gespeichert: Kapitel 2 – Unterwegs in der Stadt*.
    - Arthur lässt sich jetzt nicht ansprechen.

**In der Stadt** (Reihenfolge egal):

11. **Gazette** (Main Street, Nordseite):
    - Die Tür ist offen. Ortsanzeige *THE BLACKWOOD GAZETTE – Redaktion und Archiv*.
    - Großraumbüro mit Schreibtischen, Aktenschränken und Pinnwand. Dana Whitlock sitzt
      an ihrem Schreibtisch.
    - Gespräch: *„Wenn ihr Praktikanten seid: Wir zahlen nichts. …“* Sie schließt dabei
      das Archiv auf (Tür hinten links). Vorher kam dort *„Das Archiv ist
      abgeschlossen. …“*.
    - Sie gibt euch eine Notiz: *Neu im Tagebuch: Telefonnotiz*.
    - Das Obergeschoss ist von außen sichtbar, aber nicht begehbar.
12. **Archiv:**
    - Schränke, Regale, flackerndes Licht.
    - Auf dem Tisch zwei Dokumente: die Mappe *THE BLACKWOOD GAZETTE* (*Archiv · Mappe
      „Nordseite“*) und die *Interne Mitteilung* von Northfield, unterschrieben „R.H.“.
13. **Officer Cole:**
    - Er steht vor dem Polizeirevier neben einem weißen Streifenwagen (*POLICE*,
      Lichtbalken).
    - Gespräch: *„Wenn ihr wegen der Stromausfälle hier seid: …“*
14. **Laura Miller** (Ethans Mutter):
    - Sie steht vor der Notaufnahme des Krankenhauses (Pine Street).
    - Gespräch: *„Ihr seid doch Ethans Freunde. …“*
15. **Zurück zu Arthur:**
    - Sobald die Mitteilung gelesen ist und ihr mit Cole und Laura gesprochen habt,
      erscheint die Aufgabe *Geht zurück zu Arthur*.
    - Untertitel *„Ihr habt genug gehört. …“*.
    - Die Mappe der Gazette ist dafür nicht nötig.
16. **Arthur:** *„Und? Was habt ihr gefunden?“* Das Gespräch endet mit *„Ruht euch aus.
    Nach Einbruch der Dunkelheit fahren wir. …“*
17. **Ende von Kapitel 2:**
    - Der Abend: Ihr steht vor der Werkstatt. Arthur ist allein drinnen und schaut auf
      das Foto. Untertitel *„Am Abend. …“* und *Arthur Blackwell: „Nicht noch einmal.“*
    - Schwarzbild, dann *„Nach Einbruch der Dunkelheit fährt Arthur euch zum Alten
      Forstweg. …“*.
    - Karte *ENDE VON KAPITEL ZWEI – Als Nächstes: Kapitel 3 – Der Wald*.
    - Danach ist es Nacht (etwa 21:30 Uhr). Ihr steht auf dem Alten Forstweg, wo ein
      schwacher Pfad nach Westen abzweigt.
    - *Fortschritt gespeichert: Kapitel 3 – Nachts am Alten Forstweg*.
    - Arthur, Dana, Cole und Laura sind nicht mehr in der Stadt.

**Kapitel 3** (oder direkt `StartAtCheckpoint = "chapter2_done"`: Nach einigen Sekunden
werdet ihr an den Forstweg versetzt):

18. **Der Pfad:**
    - Aufgabe *Findet das Lager von Ray Dawes*.
    - Folgt dem Pfad nach Westen, südlich am Zaun von **SCHACHT 2** vorbei. Die Wachen
      dort sind aktiv.
19. **Im Lager:**
    - Ortsanzeige *VERLASSENES LAGER*, Aufgabe *Sprecht mit dem Mann im Lager*.
    - Geht weiter zur Mitte des Lagers. Dann klappern Dosen, und es kommt der Untertitel
      *Fremder: „Licht aus! Sofort!“*.
    - Ein Mann kommt hinter dem Wohnwagen hervor. Das Gespräch beginnt von selbst.
    - Er heißt zuerst *Fremder*, ab *„Ray Dawes. …“* *Ray Dawes*.
    - Im Gespräch bekommt ihr *Neu im Tagebuch: Dawes' Notizbuch* und den Hinweis zum
      Schleichen.
20. **Dawes geht:** Aufgabe *Folgt der Vermessungslinie 9*. Dawes geht hinter den Wohnwagen
    und verschwindet.
21. **Zur Vermessungslinie:**
    - Geht zurück zum Forstweg und nach Norden zur Lichtung am Turm.
    - Am Nordostrand der Lichtung beginnen Pflöcke mit orangefarbenen Köpfen, mit dem
      Schild *NORTHFIELD ENERGY / SURVEY LINE 9*.
    - Sie führen den Hang hinauf nach Nordosten.
22. **Lüftungsschacht 1** (auch mit `SpawnAtRidge`):
    - Ortsanzeige *LÜFTUNGSSCHACHT 1 – Northfield Energy – Sperrgebiet*.
    - Das Gelände ist in den Hang eingeebnet. Die Ränder sind Stufen, keine Steilwände.
    - Maschendrahtzaun mit einem Tor im Westen (Kette, Vorhängeschloss, Schild
      *NORTHFIELD ENERGY / VENT 1 - RESTRICTED AREA / …*).
    - Innen das Wachhäuschen *GATE 1* und das Aufzugshaus *VENT 1 - SERVICE LIFT* mit
      Rolltor in einer Nische.
    - Auf dem Dach zwei Schornsteine mit rot blinkenden Lichtern und Rauch. Dazu
      Flutlichter, ein Generator, Kistenstapel, Rohre und ein Northfield-Pickup.
    - Im Ostzaun hat ein umgestürzter Baum ein Loch gerissen.
    - Zwei Wachen: eine steht am Tor, eine läuft Runden um die Gebäude.
    - Tor: *„Mit Kette und Vorhängeschloss gesichert. …“*; Rolltor: *„Ein Rolltor aus
      Stahl. …“*.
23. **Aufgabe *Beobachtet die Anlage*:** Sobald jemand nah am Tor ist, beginnt die Szene:
    - Untertitel *„Schritte hinter euch. …“*. Ein Mann im Schlafanzug (*Mann im
      Schlafanzug*) geht von der Lichtung den Pfad hinauf. Das Bild flackert.
    - Das Tor gleitet vor ihm auf (der Motor-Sound hat noch keine Sound-ID). Er geht
      hindurch, das Tor schließt sich.
    - Das Rolltor fährt hoch, in der Nische leuchtet rotes Licht. Er geht hinein, das
      Rolltor schließt sich, er ist weg.
    - Untertitel *„Das Tor ist wieder zu. Im Wachhäuschen …“*.
    - Wer in der Nische stand, wird davor versetzt.
24. **Das Klemmbrett:**
    - Aufgabe *Holt das Klemmbrett aus dem Wachhäuschen*.
    - Geht durch das Loch im Ostzaun hinein, an den Wachen vorbei (Licht aus, ducken).
    - Die Tür des Wachhäuschens ist offen. Auf dem Schreibtisch liegt das Klemmbrett:
      *Lesen*. Vor diesem Schritt ließ es sich nicht lesen.
    - Es öffnet das *Übergabeprotokoll – Tor 1*.
25. **Arthur:**
    - Aufgabe *Trefft Arthur am Aussichtsturm*, Untertitel *Arthur Blackwell: „Ich bin am
      Aussichtsturm. Kommt zurück. Leise.“*.
    - Arthur steht mit Taschenlampe auf der Lichtung.
26. **Ende von Kapitel 3:**
    - Gespräch: *„Da seid ihr. …“*
    - Danach die Zwischensequenz mit *Arthur Blackwell: „Unter dem Kamm ist mehr als ein
      Lüftungsschacht. …“*, *„Hinter euch, unter dem Kamm, brummt etwas. …“* und der Karte
      *ENDE VON KAPITEL DREI – Demnächst: Kapitel 4 – ECHO*.
    - Danach ist es Morgen, ihr seid zu Hause. Aufgabe *Erkundet Blackwood* (*Nach dem
      Kamm*), *Fortschritt gespeichert: Kapitel 3 abgeschlossen – freie Erkundung*.

**Fortsetzen** (jeweils neu starten mit `StartAtCheckpoint`):

27. `"chapter2_investigation"`:
    - Es ist Morgen, ihr seid zu Hause.
    - Der Bildschirm in der Werkstatt leuchtet grün. Arthur steht dort, lässt sich aber
      nicht ansprechen.
    - Dana, Cole und Laura lassen sich ansprechen. Aufgabe *Hört euch in der Stadt um*.
28. `"chapter2_done"`:
    - Es ist Nacht. Nach einigen Sekunden steht ihr am Alten Forstweg.
    - Aufgabe *Findet das Lager von Ray Dawes*.
29. `"chapter3_done"`:
    - Es ist Morgen, ihr seid zu Hause. Freie Erkundung.
    - Das Archiv der Gazette und die Werkstatt sind offen.
    - Das Vorhängeschloss am Turm ist weg (Kapitel 1).
    - Die Wachen am Kamm sind da.

**Bitte melden:**

- Stehen Figuren in Möbeln oder Wänden, oder schauen sie in die falsche Richtung?
- Bleibt der Mann im Schlafanzug hängen? (Bleibt er stecken, springt er zum nächsten
  Punkt.) Stellt sich ihm die Torwache in den Weg?
- Zeigen die Zwischensequenzen etwas Sinnvolles, oder schaut die Kamera in Wände oder
  ins Gelände?
- Am Kamm: Schweben Bäume oder Gras über dem abgetragenen Boden? Gibt es Löcher oder
  Steilwände im Gelände? Sieht der Rauch der Schornsteine gut aus?
- Passen die deutschen Texte in Gesprächsfenster und Tagebuch?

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

**Am Boden und Wiederbeleben (Phase 5, mit den Abkürzungen von oben):**

1. Spieler 1 lässt sich von einer Wache besiegen. Er stirbt nicht, sondern geht zu
   Boden:
   - Rote Ränder und **DU BIST AM BODEN**, dazu ein Countdown von 40 s.
   - Er kann langsam kriechen, aber nicht springen, sprinten, kämpfen oder etwas
     benutzen.
   - Seine Figur liegt (Platzhalter-Pose).
2. Spieler 2 bekommt *„X ist am Boden und braucht Hilfe!“* und den Wiederbeleben-Tipp.
   In der Gruppenliste steht **AM BODEN** in Rot. Die Wachen greifen den Liegenden
   nicht weiter an.
3. Spieler 2 hält bei Spieler 1 **E** etwa 3,5 s (*Wiederbeleben*). Danach steht
   Spieler 1 mit etwa einem Drittel Leben wieder auf. Spieler 1 bekommt
   *„… hat dich wieder auf die Beine gebracht.“*
4. Niemand hilft: Nach 40 s verliert Spieler 1 das Bewusstsein (Todesbildschirm) und
   kommt neben Spieler 2 wieder ins Spiel.
5. Gruppe ausgelöscht: Spieler 1 liegt am Boden, und Spieler 2 bekommt einen tödlichen
   Treffer.
   - Spieler 2 stirbt sofort, denn niemand könnte ihm helfen. Spieler 1 verliert im
     selben Moment das Bewusstsein.
   - Alle bekommen *„Niemand steht mehr. Ihr kommt zu Hause wieder zu euch.“*
   - Alle Wachen werden zurückgesetzt.
   - Alle erscheinen im Haus, mit `SpawnAtNorthfield` stattdessen wieder auf dem Pfad.
6. Eine Wache greift den Spieler an, der sie am meisten bedroht: meist den nächsten
   sichtbaren, aber auch den, der ihr viel Schaden macht. Sie wechselt nicht ständig hin
   und her.
7. Beide Spieler sehen dieselben Lebensbalken, **?**/**!**-Zeichen und Posen.

**Inventar und Nebenaufgaben in der Gruppe (Phase 6):**

1. **Eigene Taschen:** Spieler 1 hebt die Batterien in der Küche auf. Sie verschwinden
   für alle, aber nur Spieler 1 hat sie im Inventar.
2. **Weitergeben:** Spieler 1 legt einen Verband ab, Spieler 2 hebt ihn auf.
3. **Gruppen-Gegenstände:** Spieler 1 hebt Millies Kiste auf. Bei **beiden** steht sie
   im Inventar unter **FÜR DIE GRUPPE**, und Spieler 2 kann sie Millie übergeben.
   Danach ist sie bei beiden weg (*„Abgegeben: Millies Lieferkiste“* für alle).
4. **Gemeinsame Nebenaufgaben:** Betritt Spieler 1 SCHACHT 2, startet die Nebenaufgabe
   für beide; Spieler 2 kann den Dienstplan lesen und sie abschließen.
5. **Belohnung für alle:** Beim Abschluss bekommt jeder Spieler im Spiel die Belohnung
   in sein eigenes Inventar. Hat einer volle Taschen:
   *„Kein Platz mehr: … liegt vor deinen Füßen.“*
6. **Die aufgestemmte Tür** bleibt für alle offen, auch für Spieler ohne Brechstange.
7. **Sichtbar für andere:** Spieler 2 sieht die Brechstange in der Hand von Spieler 1,
   und dass er beim Verbinden langsam geht.
8. **Späterer Beitritt:** Ein neuer Spieler bekommt Taschenlampe und eine Batterie,
   hat die Gruppen-Gegenstände, sieht laufende und erledigte Nebenaufgaben auf dem HUD
   und im Tagebuch. Belohnungen von vorher bekommt er nicht nachträglich.
9. **Verlassen:** Wer geht, nimmt sein Inventar mit (es wird gespeichert, Phase 7) und
   lässt nichts in der Welt zurück.

**Spielstände in der Gruppe (Phase 7, mit `StudioStore = "DataStore"`):** Die
Testspieler im Local Server heißen *Player1*, *Player2* … und haben eigene Spielstände.

1. **Laden:** Bei beiden verschwindet *„Spielstand wird geladen …“* nach kurzer Zeit.
2. **Kontrollpunkt für alle:** Am Ende von Kapitel 1 (oder mit dem Befehl oben) sehen
   beide *„Fortschritt gespeichert: …“*.
3. **Fortsetzen vom Host:** Neuer Test. Der Host sieht **Fortsetzen** und *„Fortsetzen
   bei: …“*, Spieler 2 sieht *„Der Host setzt fort bei: …“* (ohne Fortsetzen-Knopf). Fortsetzen: beide sind in der freien Erkundung, beide Inventare sind
   ihre eigenen.
4. **Später beitreten:** Ein Spieler, der während der freien Erkundung beitritt, hat
   danach den Stand der Gruppe in seinem Spielstand (Befehl „Gespeicherte Daten
   ansehen“: `Story.Checkpoint` = `chapter1_done`).
5. **Neues Spiel des Hosts:** Nur der Host verliert Geschichte und Gegenstände;
   Spieler 2 behält sein Inventar und seinen Kontrollpunkt.
6. **Zwei Server (erst im veröffentlichten Spiel):** Mit demselben Konto schnell auf
   einen anderen Server wechseln. Erwartet: kurzes Warten, dann geladen. Erscheint
   *„… noch von einem anderen Server benutzt …“*, bitte mit Uhrzeit melden (BUGS B-032).

**Missbrauch (optional):** Feuere in der Befehlszeile eines Clients ein Remote in einer
engen Schleife ab, z. B. 100-mal
`game.ReplicatedStorage.Remotes.DialogueChoose:FireServer(1, 1)`. Erwartet:

- Der Server verwirft die meisten Aufrufe (gedrosselte Warnung `[NetServer] dropped`).
- Unbekannte Tokens werden ignoriert.
- Das Spiel läuft für alle normal weiter.

**Phase 8a, Fahrzeuge und Kameras mit mehreren Spielern:**

1. **Mitfahren:** Spieler 1 steigt ein (Fahrer), Spieler 2 drückt E am selben Pickup: Er
   sitzt auf dem Beifahrersitz und bekommt *„Du fährst mit. Leertaste: aussteigen“*. Bis
   zu vier passen hinein; der fünfte Versuch zeigt *„Alle Plätze sind besetzt.“*
2. **Fahren aus Sicht der anderen:** Spieler 2 sieht den Pickup flüssig fahren und sitzt
   dabei mit im Wagen. Steigt Spieler 2 während der Fahrt aus, steht er neben dem Wagen.
3. **Fahrerwechsel:** Der Fahrer steigt aus, der Beifahrer steigt aus und wieder ein (jetzt
   als Fahrer): Er kann sofort fahren.
4. **Fahrer verlässt das Spiel** (Client-Fenster schließen) während der Fahrt: Der
   Pickup bleibt mit Handbremse stehen, die Mitfahrer können aussteigen.
5. **Wetter und Blitze:** Beide sehen denselben Blitz am selben Ort, jeder mit seinem
   eigenen Donner-Abstand.
6. **Kameras:** Die Kameraköpfe zeigen bei beiden Spielern in dieselbe Richtung. Löst
   Spieler 1 einen Alarm aus, sehen beide die rote Lampe und die Warnung.

**Phase 8b, Verkehr und Passanten mit mehreren Spielern** (`Debug.ForceDaylight = true`):

1. **Dieselben Autos:** Stellt euch nebeneinander und schaut auf dasselbe Auto: Es ist
   bei beiden zur selben Zeit an derselben Stelle und fährt bei beiden flüssig.
2. **Späterer Beitritt:** Ein Spieler, der später beitritt, sieht die Autos sofort an der
   richtigen Stelle fahren (nicht unter der Karte, nicht stehend).
3. **Halten für jeden:** Spieler 2 stellt sich auf die Straße: Das Auto hält für ihn.
4. **Passanten:** Beide sehen dieselben Passanten an derselben Stelle. Spricht Spieler 1
   einen an, sehen beide die Sprechblase, jeder in seiner Sprache (Spieler 2 auf
   Englisch stellen).
5. **Pickup gegen Verkehrsauto:** Fahr langsam in ein Verkehrsauto: Der Pickup prallt ab.
   Bitte melden, wie es für den Mitfahrer und von außen aussieht (BUGS B-042).

**Phase 9a, Kapitel 2 und 3 mit mehreren Spielern** (`Debug.StartAtCheckpoint =
"chapter1_done"`):

1. **Schlafen:** Spieler 1 drückt am Sofa E. Beide sehen das Gespräch und stimmen ab.
   Bei Gleichstand zählt die Stimme des Hosts.
2. **Zwischensequenzen:**
   - Überspringen geht nur, wenn alle zustimmen.
   - Nach dem Überspringen müssen trotzdem alle am richtigen Ort sein, und die Uhrzeit
     muss stimmen:
     - nach *Kapitel 2*: morgens zu Hause
     - nach dem Ende von Kapitel 2: nachts am Forstweg
     - nach dem Ende von Kapitel 3: morgens zu Hause
3. **Gespräche:** Alle Gespräche in Kapitel 2 und 3 sind Gruppengespräche. Beide sehen sie
   und stimmen über die Antworten ab.
4. **Getrennte Wege:** Spieler 1 spricht mit Dana, Spieler 2 versucht gleichzeitig, Cole
   anzusprechen. Es läuft immer nur ein Gruppengespräch. Bitte melden, was Spieler 2 dabei
   sieht.
5. **Szene am Tor:** Beide sehen den Mann im Schlafanzug zur selben Zeit an derselben
   Stelle, und beide sehen das Tor und das Rolltor.
6. **Späterer Beitritt:**
   - Tritt ein Spieler während Kapitel 2 bei, sieht er Arthur, die offenen Türen, den
     grünen Bildschirm (falls die Aufnahme schon lief) und die aktuelle Aufgabe.
   - Tritt er während Kapitel 3 bei, erscheint er neben einem Mitspieler im Wald, mit
     der aktuellen Aufgabe. Läuft gerade die Szene am Tor, sieht er den Mann im
     Schlafanzug dort, wo er gerade ist.

## Handy und Gamepad (Geräte-Emulator in Studio)

**So startest du den Test:** Reiter **Test** → **Device** (Emulation) und ein Handy
auswählen, dann **Play**. Die Maus wirkt dann wie ein Finger. Für das Gamepad einen
Controller anschließen (Xbox- oder PlayStation-Controller per USB oder Bluetooth); Studio
erkennt ihn beim Play automatisch.

1. **Handy:** Menüknöpfe, der Knopf zum Überspringen (antippen), Antworten und Weiter im
   Gespräch (auf das Fenster tippen) und die Aktionsknöpfe am Bildschirm funktionieren.
   Die Texte passen auf einen kleinen Bildschirm (deutsche Texte sind länger, siehe
   BUGS B-014).
   Die vier Kampfknöpfe erscheinen nur, solange eine Wache in der Nähe ist (Phase 5).
   Ihre Lage am Bildschirm ist ungeprüft.
   Phase 6: Oben rechts stehen *Tagebuch*, *Inventar* und **II**; sie öffnen und
   schließen ihren Bildschirm. Der Heilen-Knopf erscheint nur, wenn du verletzt bist und
   ein Heilmittel dabeihast. Bitte prüfen, ob Inventar (Felder, Beschreibung, Knöpfe) und
   Tagebuch (beide Seiten) auf den Bildschirm passen (BUGS B-028).
2. **Gamepad:** Das Menü wählt zuerst *Spiel starten* bzw. *Beitreten* aus. Antworten
   lassen sich mit dem Steuerkreuz auswählen und mit A bestätigen. B schließt den
   Dokumentenleser.
   Phase 6: Steuerkreuz links öffnet das Inventar, B schließt es, Y heilt.
   - Mit dem Steuerkreuz von Feld zu Feld: Die Beschreibung rechts folgt der Auswahl.
   - A auf einem Feld springt zu seinen Knöpfen (*Benutzen*, *Ausrüsten*, *Ablegen*).
   - Nach *Ablegen* oder *Ausrüsten* bleibt die Auswahl auf dem Gegenstand.
   - **L1 / R1** wechseln zwischen Inventar und Tagebuch; im Tagebuch wählt das
     Steuerkreuz die Dokumente, A öffnet eines, B schließt es wieder.
   Bitte melden, wenn die Auswahl verloren geht oder springt (BUGS B-028).
3. **Phase 8a, Fahrzeug:** Gamepad: linker Stick oder R2 / L2 für Gas und Bremse, linker
   Stick lenkt, R3 hupt, A steigt aus; beim Einsteigen kommt der Gamepad-Tipp. Handy:
   der Stick am Bildschirm gibt Gas, bremst und lenkt (Roblox-Standardsteuerung), es
   gibt einen Hupe-Knopf, der Sprung-Knopf steigt aus. Bitte melden, ob der Hupe-Knopf
   andere Knöpfe verdeckt.
