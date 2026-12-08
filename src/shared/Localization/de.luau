--[[
	Deutsch (Hauptsprache)
	Enthält JEDEN Schlüssel. en.luau spiegelt diese Tabelle; tools/luau_check.py prüft,
	dass beide dieselben Schlüssel haben und jeder im Code verwendete Schlüssel existiert.

	Platzhalter: {name}. Anrede: die Gruppe wird mit „ihr“ angesprochen, ein einzelner
	Spieler (HUD, Hinweise, persönliche Gespräche) mit „du“; die Spieler siezen Erwachsene.
	Eigennamen von Orten (Main Street, Millie's Diner, …) bleiben englisch, weil Blackwood
	eine amerikanische Kleinstadt ist und die Schilder in der Welt englisch sind.
	Inhalte müssen zu docs/STORY_BIBLE.md passen (Zeitlinie, Enthüllungsplan).
]]

return {
	-- Aktionen (Steuerung, Touch-Tasten) ------------------------------------------------
	["action.sprint"] = "Sprinten",
	["action.crouch"] = "Ducken",
	["action.flashlight"] = "Taschenlampe",
	["action.toggle_perspective"] = "Kamera wechseln",
	["action.pause"] = "Pause / Einstellungen",
	["action.interact"] = "Interagieren",
	["action.light_attack"] = "Leichter Schlag",
	["action.heavy_attack"] = "Schwerer Schlag",
	["action.block"] = "Blocken",
	["action.dodge"] = "Ausweichen",
	["action.inventory"] = "Inventar",
	["action.journal"] = "Tagebuch",
	["action.use_medical"] = "Heilen",
	["key.mouse_left"] = "Linke Maustaste",
	["key.mouse_right"] = "Rechte Maustaste",
	["key.mouse_middle"] = "Mittlere Maustaste",

	-- Ladebildschirm --------------------------------------------------------------------
	["loading.tagline"] = "Niemand verschwindet einfach so.",
	["loading.world"] = "Blackwood wird aufgebaut …",
	["loading.session"] = "Verbinde mit der Gruppe …",
	["loading.character"] = "Spielfigur wird geladen …",
	["loading.menu"] = "Gleich geht's los …",
	["loading.tip.1"] = "Wichtige Hinweise, die einer von euch findet, landen im Tagebuch aller.",
	["loading.tip.2"] = "Die Taschenlampe braucht Batterien. Nehmt mit, was ihr findet.",
	["loading.tip.3"] = "Bleibt zusammen. Wer zurückfällt, ist im Wald allein.",
	["loading.tip.4"] = "Die Sprache kannst du jederzeit in den Einstellungen umstellen.",
	["loading.tip.5"] = "Nicht jede Tür lässt sich öffnen – aber manche verraten trotzdem etwas.",

	-- Hauptmenü und Lobby ---------------------------------------------------------------
	["menu.subtitle"] = "VERMISST",
	["menu.start"] = "Spiel starten",
	["menu.join"] = "Beitreten",
	["menu.ready"] = "Bereit",
	["menu.unready"] = "Nicht mehr bereit",
	["menu.settings"] = "Einstellungen",
	["menu.party"] = "GRUPPE",
	["menu.coop_hint"] = "Koop für 1–4 Spieler. Alle auf diesem Server spielen zusammen.",
	["menu.recap.title"] = "BISHER GESCHEHEN",
	["menu.recap.start"] = "Die Gruppe hat gerade erst angefangen.",
	["menu.status.countdown"] = "Alle sind bereit – Start in {seconds} …",
	["menu.status.host"] = "Du bist der Host. Starte, sobald alle da sind – oder wartet, bis alle bereit sind.",
	["menu.status.in_progress"] = "Die Gruppe ist schon unterwegs. Steig ein, wann du willst.",
	["menu.status.joining"] = "Trete bei …",
	["menu.status.waiting"] = "Warte auf den Host – oder darauf, dass alle bereit sind.",
	["menu.tag.host"] = "(Host)",
	["menu.tag.you"] = "(Du)",
	["menu.tag.in_game"] = "Im Spiel",
	["menu.tag.in_menu"] = "Im Menü",
	["menu.tag.ready"] = "Bereit",
	["menu.tag.not_ready"] = "Nicht bereit",

	-- Spielstände (Phase 7) --------------------------------------------------------------
	["menu.continue"] = "Fortsetzen",
	["menu.new_game"] = "Neues Spiel",
	["menu.new_game_confirm"] = "Wirklich neu beginnen?",
	["menu.new_game_warning"] = "Ein neues Spiel setzt deine Geschichte, deine Gegenstände und Belohnungen zurück. Einstellungen bleiben.",
	["menu.save.continue_from"] = "Fortsetzen bei: {checkpoint}",
	["menu.save.host_continues"] = "Der Host setzt fort bei: {checkpoint}",
	["menu.save.loading"] = "Spielstand wird geladen …",
	["menu.save.mock"] = "Studio-Test: Spielstände bleiben nur bis zum Ende dieses Tests erhalten.",
	["menu.save.unavailable"] = "Speichern ist gerade nicht möglich.",
	["checkpoint.chapter1_done"] = "Kapitel 1 abgeschlossen – freie Erkundung",
	["save.error.unavailable"] = "Dein Spielstand konnte nicht geladen werden (Roblox-Speicher nicht erreichbar). Es wurde nichts überschrieben – bitte tritt gleich noch einmal bei.",
	["save.error.locked"] = "Dein Spielstand wird noch von einem anderen Server benutzt. Bitte versuche es in ein paar Minuten erneut.",
	["save.error.newer"] = "Dein Spielstand stammt aus einer neueren Version des Spiels. Bitte tritt einem neuen Server bei.",
	["save.error.corrupt"] = "Dein Spielstand konnte nicht gelesen werden. Er wurde nicht überschrieben. Bitte melde das den Entwicklern.",
	["save.error.taken"] = "Dein Spielstand wurde von einem anderen Server übernommen. Bitte tritt erneut bei.",

	-- Zwischensequenzen -----------------------------------------------------------------
	["cinematic.skip_keyboard"] = "[Leertaste] halten: überspringen ({votes}/{needed})",
	["cinematic.skip_gamepad"] = "[A] halten: überspringen ({votes}/{needed})",
	["cinematic.skip_touch"] = "Tippen: überspringen ({votes}/{needed})",
	["cinematic.skip_waiting"] = "Warte auf die anderen … ({votes}/{needed})",

	["cut.intro.1"] = "Blackwood, Northfield County. Donnerstag, 17. Oktober 2024.",
	["cut.intro.2"] = "Der dritte Stromausfall in diesem Monat. Northfield spricht von „alten Leitungen“.",
	["cut.intro.3"] = "Ethan Miller wollte euch heute Abend etwas zeigen. Seit Stunden geht er nicht ans Handy.",
	["cut.intro.4"] = "Er hat euch zu Hause eine Nachricht hinterlassen.",
	["cut.ch1_end.1"] = "Morgen früh, in meiner Werkstatt. Und ihr redet mit niemandem darüber.",
	["cut.ch1_end.2"] = "Hinter euch, auf dem Turm, blinkt das rote Licht weiter. Ganz gleichmäßig. Als würde es zählen.",

	["chapter.1.label"] = "KAPITEL EINS",
	["chapter.1.title"] = "Das Verschwinden",
	["chapter.1.complete"] = "ENDE VON KAPITEL EINS",
	["chapter.2.teaser"] = "Demnächst: Der erste Hinweis",

	-- Untertitel im Spiel (Kapitel 1) ---------------------------------------------------
	["cap.lookout_empty"] = "Niemand hier. Ethan hätte längst da sein müssen.",
	["cap.signal.hum"] = "Ein tiefes Summen. Es kommt aus keiner Richtung – und aus allen.",
	["cap.signal.radio"] = "Oben in der Turmkabine springt ein Funkgerät an. Von allein.",
	["cap.signal.tone"] = "Ein Ton wie ein Freizeichen, das zu lange anhält. Oben an der Kabine schnappt das Vorhängeschloss auf.",
	["cap.signal.after"] = "So plötzlich, wie es kam, ist es vorbei.",
	["cap.stranger"] = "Schritte auf dem Forstweg. Und ein Licht, das näher kommt.",

	-- Aufgaben (HUD, Tagebuch) ----------------------------------------------------------
	["quest.find_ethan.title"] = "Wo ist Ethan?",
	["quest.find_ethan.read_note"] = "Seht euch im Haus um",
	["quest.find_ethan.read_note.detail"] = "Ethan wollte euch etwas hinterlassen.",
	["quest.find_ethan.go_lookout"] = "Trefft Ethan am alten Aussichtsturm",
	["quest.find_ethan.go_lookout.detail"] = "Nehmt den Forstweg nach Norden. Er beginnt am Ostende der Main Street.",
	["quest.find_ethan.search"] = "Ethan ist nicht hier",
	["quest.find_ethan.search.detail"] = "Sucht rund um den Turm und in der Rangerhütte nach Spuren.",
	["quest.find_ethan.signal"] = "Was ist das?",
	["quest.find_ethan.stranger"] = "Jemand kommt",
	["quest.find_ethan.stranger.detail"] = "Ein Licht kommt den Forstweg herauf.",
	["quest.find_ethan.talk_arthur"] = "Sprecht mit dem Fremden",
	["quest.find_ethan.talk_arthur.detail"] = "Er scheint zu wissen, was hier vorgeht.",
	["quest.free_roam.title"] = "Nach dem Turm",
	["quest.free_roam.explore"] = "Erkundet Blackwood",
	["quest.free_roam.explore.detail"] = "Kapitel 2 kommt mit einem späteren Update. Bis dahin könnt ihr die Stadt frei erkunden.",
	-- Nebenaufgaben (Phase 6)
	["quest.millie_delivery.title"] = "Millies Lieferung",
	["quest.millie_delivery.summary"] = "Millies Lieferant hat eine Kiste an der Northway-Tankstelle abgeladen statt am Diner.",
	["quest.millie_delivery.fetch"] = "Holt Millies Kiste an der Tankstelle",
	["quest.millie_delivery.fetch.detail"] = "Sie soll neben dem Kiosk der Northway-Tankstelle stehen.",
	["quest.millie_delivery.deliver"] = "Bringt die Kiste zu Millie",
	["quest.millie_delivery.deliver.detail"] = "Millie wartet im Diner hinter der Theke.",
	["quest.northfield_office.title"] = "Das Büro an Schacht 2",
	["quest.northfield_office.summary"] = "Auf dem Gelände von Northfield steht ein verschlossener Bürocontainer. Was bewachen die Leute hier draußen?",
	["quest.northfield_office.get_in"] = "Verschafft euch Zutritt zum Bürocontainer",
	["quest.northfield_office.get_in.detail"] = "Die Tür ist abgeschlossen. Mit einer Brechstange ließe sie sich aufstemmen.",
	["quest.northfield_office.search"] = "Durchsucht das Büro",
	["quest.northfield_office.search.detail"] = "Vielleicht liegt dort etwas, das erklärt, was Northfield hier draußen macht.",

	-- Rückblick für Spieler, die später beitreten ---------------------------------------
	["recap.find_ethan.read_note"] = "Ethan Miller wollte euch heute Abend etwas zeigen und ist nicht erreichbar. Die Gruppe sucht im Haus nach seiner Nachricht.",
	["recap.find_ethan.go_lookout"] = "Ethan hat eine Nachricht hinterlassen: Treffpunkt um 21 Uhr am alten Aussichtsturm im Wald. Die Gruppe ist auf dem Weg dorthin.",
	["recap.find_ethan.search"] = "Am Aussichtsturm ist keine Spur von Ethan. Die Gruppe sucht den Turm und die Rangerhütte ab.",
	["recap.find_ethan.signal"] = "Die Gruppe hat Ethans Handy am Turm gefunden. Dann begann das Summen …",
	["recap.find_ethan.stranger"] = "Ein seltsames Signal hat das Funkgerät im Turm eingeschaltet. Jetzt kommt jemand den Forstweg herauf.",
	["recap.find_ethan.talk_arthur"] = "Ein alter Mann mit einer Taschenlampe hat die Gruppe am Turm gefunden. Er scheint mehr zu wissen.",
	["recap.free_roam.explore"] = "Ethan ist verschwunden. Arthur Blackwell, ein Radiotechniker im Ruhestand, will die Gruppe morgen früh in seiner Werkstatt sehen. Kapitel 2 folgt mit einem späteren Update.",
	["recap.millie_delivery.fetch"] = "Millie hat euch gebeten, ihre Lieferkiste von der Northway-Tankstelle zu holen.",
	["recap.millie_delivery.deliver"] = "Ihr habt Millies Kiste gefunden. Sie wartet im Diner darauf.",
	["recap.northfield_office.get_in"] = "Auf dem Gelände von SCHACHT 2 steht ein verschlossener Bürocontainer von Northfield.",
	["recap.northfield_office.search"] = "Ihr habt die Tür des Bürocontainers an SCHACHT 2 aufgestemmt.",

	-- Personen --------------------------------------------------------------------------
	["npc.arthur.name"] = "Arthur Blackwell",
	["npc.millie.name"] = "Millie",
	["npc.stranger"] = "Fremder",
	["enemy.northfield_guard"] = "Northfield-Wachmann",

	-- Gespräch: Arthur am Turm (Gruppengespräch) ----------------------------------------
	["dlg.arthur_intro.greet"] = "Ganz ruhig, ich tu euch nichts. Ich hab eure Taschenlampen von der Straße aus gesehen. Was macht ihr um diese Zeit hier oben?",
	["dlg.arthur_intro.greet.c1"] = "Wer sind Sie?",
	["dlg.arthur_intro.greet.c2"] = "Wir suchen unseren Freund Ethan. Haben Sie ihn gesehen?",
	["dlg.arthur_intro.greet.c3"] = "Haben Sie das auch gehört? Dieses Summen?",
	["dlg.arthur_intro.northfield_first"] = "Hab ich. Und an eurer Stelle würde ich hier oben nicht so laut darüber reden.",
	["dlg.arthur_intro.name"] = "Arthur. Arthur Blackwell. Ich repariere Radios, unten in der Stadt. Früher hab ich in der Funktechnik gearbeitet.",
	["dlg.arthur_intro.name.c1"] = "Wir suchen Ethan Miller. Er wollte uns hier treffen.",
	["dlg.arthur_intro.name.c2"] = "Und warum schleichen Sie nachts im Wald herum?",
	["dlg.arthur_intro.rude"] = "Weil ich hier oben Licht gesehen hab, wo keins sein sollte. Mehr nicht. Also – wen sucht ihr?",
	["dlg.arthur_intro.ethan_first"] = "Ethan Miller … Den Jungen kenne ich. Ich bin Arthur, Arthur Blackwell. Ich repariere Radios, unten in der Stadt.",
	["dlg.arthur_intro.ethan"] = "Ethan war oft bei mir in der Werkstatt. Ich hab ihm beigebracht, wie man ein Funkgerät baut. Wenn er heute Nacht hier oben war, dann wegen dieses Signals.",
	["dlg.arthur_intro.phone_question"] = "Ihr habt etwas gefunden, das sehe ich euch an. Hatte er etwas dabei? Ein Handy, einen Rekorder?",
	["dlg.arthur_intro.phone_question.c1"] = "Ja. Sein Handy lag unten am Turm.",
	["dlg.arthur_intro.phone_question.c2"] = "Nein. Wir haben nichts gefunden.",
	["dlg.arthur_intro.show_phone"] = "Zeigt mal her … Eine Sprachaufnahme, zwei Minuten siebenundvierzig. Die Datei ist beschädigt, aber nicht verloren. Das krieg ich wieder hin.",
	["dlg.arthur_intro.lie"] = "Hm. Wie ihr meint. Aber falls ihr doch noch etwas findet: Lasst es nicht hier draußen liegen.",
	["dlg.arthur_intro.warning"] = "Dieses Summen höre ich seit Wochen auf meinen Geräten. Jedes Mal kurz vor einem Stromausfall. Und jedes Mal ein bisschen stärker.",
	["dlg.arthur_intro.advice"] = "Wenn ihr es wieder hört: Licht aus, runter auf den Boden, keinen Laut. Fragt nicht, warum. Tut es einfach.",
	["dlg.arthur_intro.advice2"] = "Und spart eure Batterien. Hier oben gibt's keinen Laden, und die Nacht ist lang.",
	["dlg.arthur_intro.plan"] = "Geht nach Hause. Heute Nacht könnt ihr hier nichts mehr tun. Morgen sehen wir weiter – zusammen.",
	["dlg.arthur_intro.plan.c1"] = "Wir gehen nicht ohne Ethan.",
	["dlg.arthur_intro.plan.c2"] = "Okay. Morgen früh.",
	["dlg.arthur_intro.stubborn"] = "Vor fünf Jahren hat das auch jemand gesagt. Sie ist nie nach Hause gekommen.",
	["dlg.arthur_intro.agree"] = "Gut. Ihr seid vernünftiger, als ich es in eurem Alter war.",
	["dlg.arthur_intro.goodbye"] = "Mein Truck steht unten an der Schranke. Ich fahr die Straße noch einmal ab – vielleicht hat ihn ja jemand gesehen.",

	-- Gespräch: Millie im Diner (persönliches Gespräch) ---------------------------------
	["dlg.millie_talk.greet"] = "Na, Schätzchen? Die Küche macht gleich zu, aber Kaffee gibt's noch.",
	["dlg.millie_talk.menu"] = "Was kann ich für dich tun?",
	["dlg.millie_talk.menu.c1"] = "Haben Sie heute Ethan Miller gesehen?",
	["dlg.millie_talk.menu.c2"] = "Was ist eigentlich mit den Stromausfällen los?",
	["dlg.millie_talk.menu.c3"] = "Kennen Sie Arthur Blackwell?",
	["dlg.millie_talk.menu.c4"] = "Nichts, danke. Schönen Abend noch.",
	["dlg.millie_talk.ethan"] = "Ethan? Der war heute Nachmittag hier. Hat sich zwei Burger einpacken lassen und die ganze Zeit auf sein Handy gestarrt.",
	["dlg.millie_talk.ethan2"] = "Er hat gefragt, ob man den alten Forstweg noch hochkommt. Ich hab ihm gesagt, er soll nachts nicht da raus. Wie allen anderen auch.",
	["dlg.millie_talk.blackouts"] = "Northfield sagt, das sind alte Leitungen. Komisch nur, dass vorher jedes Mal die Hunde anfangen. Und dann dieses Summen.",
	["dlg.millie_talk.arthur"] = "Arthur? Kommt alle paar Wochen auf einen Kaffee und redet mit niemandem. Früher hat er für irgendeine große Firma gearbeitet. Darüber spricht er nicht.",
	["dlg.millie_talk.bye"] = "Pass auf dich auf, Schätzchen. Und bleib nachts von den Straßen im Norden weg.",
	["dlg.millie_talk.menu.c5"] = "Kann ich Ihnen irgendwie helfen?",
	["dlg.millie_talk.menu.c6"] = "Ich habe Ihre Kiste von der Tankstelle.",
	["dlg.millie_talk.menu.c7"] = "An der Tankstelle stand eine Kiste mit Ihrem Namen drauf.",
	["dlg.millie_talk.crate_offer"] = "Ach, Schätzchen, wenn du so fragst … Mein Lieferant hat meine Kiste heute Mittag an der Northway-Tankstelle abgeladen. Er wollte raus aus der Stadt, bevor es dunkel wird.",
	["dlg.millie_talk.crate_ask"] = "Ich kann den Laden nicht allein lassen. Holst du sie mir? Sie steht neben dem Kiosk. Da ist Kaffee drin – und Verbandszeug, davon bekommt ihr was ab.",
	["dlg.millie_talk.crate_ask.c1"] = "Klar, ich hole sie.",
	["dlg.millie_talk.crate_ask.c2"] = "Vielleicht später.",
	["dlg.millie_talk.crate_accepted"] = "Du bist ein Schatz. Aber bleib auf der Hauptstraße, ja? Keine Abkürzungen durch den Wald.",
	["dlg.millie_talk.crate_declined"] = "Schon gut. Die Kiste läuft mir nicht weg. Hoffe ich.",
	["dlg.millie_talk.crate_thanks"] = "Oh, Gott sei Dank! Hier, für euch alle: Verbandszeug. So wie ihr ausseht, braucht ihr es nötiger als ich.",
	["dlg.millie_talk.crate_early"] = "Meine Lieferung! Der Kerl hat sie also wirklich an der Tankstelle abgeladen. Und ihr bringt sie mir einfach so vorbei?",

	-- Gesprächsfenster ------------------------------------------------------------------
	["dialogue.votes"] = "Stimmen: {votes}",
	["dialogue.vote_waiting"] = "Stimme abgegeben – warte auf die anderen …",
	["dialogue.choose_keyboard"] = "Wähle mit [1]–[4] oder per Klick",
	["dialogue.choose_gamepad"] = "Antwort auswählen und [A] drücken",
	["dialogue.choose_touch"] = "Tippe auf eine Antwort",
	["dialogue.continue_keyboard"] = "[E] Weiter",
	["dialogue.continue_gamepad"] = "[A] Weiter",
	["dialogue.continue_touch"] = "Tippen: weiter",
	["dialogue.continue_party_keyboard"] = "[E] Weiter ({ready}/{total} bereit)",
	["dialogue.continue_party_gamepad"] = "[A] Weiter ({ready}/{total} bereit)",
	["dialogue.continue_party_touch"] = "Tippen: weiter ({ready}/{total} bereit)",

	-- Tutorial-Hinweise -----------------------------------------------------------------
	["hint.title"] = "TIPP",
	["hint.touch_button"] = "Bildschirmtaste",
	["hint.touch_tap"] = "Tippen",
	["hint.move.keyboard"] = "Mit [W] [A] [S] [D] bewegst du dich, mit der Maus siehst du dich um.",
	["hint.move.gamepad"] = "Linker Stick: bewegen. Rechter Stick: umsehen.",
	["hint.move.touch"] = "Links ziehen: bewegen. Rechts wischen: umsehen.",
	["hint.flashlight"] = "Es ist dunkel. [{key}] schaltet die Taschenlampe ein und aus. Die Batterie hält nicht ewig.",
	["hint.interact"] = "Wenn an einem Objekt ein Hinweis erscheint: [{key}] zum Interagieren.",
	["hint.sprint"] = "[{key}] gedrückt halten zum Sprinten. Behalte deine Ausdauer im Blick.",
	["hint.journal"] = "Was du liest, landet im Tagebuch. Öffnen mit [{key}].",
	["hint.crouch"] = "[{key}] zum Ducken. Geduckt bist du kleiner und bewegst dich langsamer.",
	["hint.perspective"] = "[{key}] wechselt zwischen Ego- und Third-Person-Perspektive.",
	["hint.stealth"] = "Wachleute sehen nachts schlecht – außer deine Taschenlampe ist an. Geduckt sehen und hören sie dich erst später.",
	["hint.attack"] = "Gefahr! [{key}] schlägt zu. Du kämpfst mit bloßen Fäusten, oft ist es klüger, ungesehen zu bleiben.",
	["hint.heavy"] = "[{key}]: schwerer Schlag. Langsam und anstrengend, trifft aber hart.",
	["hint.block"] = "[{key}] gedrückt halten zum Blocken. Der Block fängt Schläge von vorn ab und kostet Ausdauer.",
	["hint.dodge"] = "[{key}] und eine Richtung: ausweichen. Während des Ausweichens trifft dich kein Schlag.",
	["hint.revive"] = "Jemand aus der Gruppe ist am Boden! Hingehen und [{key}] gedrückt halten zum Wiederbeleben.",
	["hint.inventory"] = "[{key}] öffnet dein Inventar. Dort kannst du Gegenstände benutzen, ausrüsten und ablegen.",
	["hint.medical"] = "Du bist verletzt. [{key}] benutzt das passende Heilmittel aus deinem Inventar. Das dauert ein paar Sekunden, in denen du langsam bist.",
	["hint.weapon"] = "Du hast eine Brechstange gefunden. Im Inventar ([{key}]) kannst du sie als Waffe ausrüsten. Manche Türen bekommst du damit auch auf.",

	-- HUD -------------------------------------------------------------------------------
	["hud.health"] = "LEBEN",
	["hud.stamina"] = "AUSDAUER",
	["hud.light"] = "LICHT",
	["hud.objective"] = "AUFGABE",
	["hud.objective_new"] = "NEUE AUFGABE",
	["hud.objective_progress"] = "{done}/{total}",
	["hud.host_tag"] = "(Host)",
	["hud.downed"] = "AM BODEN",
	["hud.side"] = "NEBENAUFGABE",
	["hud.using"] = "Benutze: {item}",

	-- Tod -------------------------------------------------------------------------------
	["death.title"] = "DIR WIRD SCHWARZ VOR AUGEN",
	["death.countdown"] = "Du kommst zu dir in {seconds} …",
	["death.waking"] = "Du kommst zu dir …",
	["downed.title"] = "DU BIST AM BODEN",
	["downed.help"] = "Jemand aus der Gruppe kann dich wiederbeleben. Kriechen geht noch.",
	["downed.countdown"] = "Ohne Hilfe verlierst du in {seconds} s das Bewusstsein.",

	-- Benachrichtigungen ----------------------------------------------------------------
	["notify.battery_added"] = "Batterien: Taschenlampe +{amount} %",
	["notify.battery_full"] = "Deine Taschenlampe ist schon voll geladen.",
	["notify.battery_dead"] = "Die Batterien sind leer.",
	["notify.flashlight_died"] = "Deine Taschenlampe ist aus. Du brauchst Batterien.",
	["notify.party_found"] = "{player} hat etwas gefunden: {item}",
	["notify.player_joined"] = "{player} ist der Gruppe beigetreten.",
	["notify.player_left"] = "{player} hat das Spiel verlassen.",
	["notify.player_downed"] = "{player} ist am Boden und braucht Hilfe!",
	["notify.player_revived"] = "{player} ist wieder auf den Beinen.",
	["notify.revived_by"] = "{player} hat dich wieder auf die Beine gebracht.",
	["notify.player_bled_out"] = "{player} hat das Bewusstsein verloren.",
	["notify.party_wiped"] = "Niemand steht mehr. Ihr kommt zu Hause wieder zu euch.",
	-- Inventar (Phase 6)
	["notify.item_added"] = "+{count} {item}",
	["notify.inventory_full"] = "Deine Taschen sind voll: {item} passt nicht mehr hinein.",
	["notify.inventory_partial"] = "Nicht alles passt in deine Taschen: {count} × {item} genommen.",
	["notify.item_dropped"] = "Abgelegt: {count} × {item}",
	["notify.item_handed_over"] = "Abgegeben: {item}",
	["notify.use_cancelled"] = "Unterbrochen: {item}",
	["notify.health_full"] = "Du bist nicht verletzt.",
	["notify.no_medical"] = "Du hast nichts dabei, um dich zu verarzten.",
	["notify.healed"] = "+{amount} Leben",
	["notify.cannot_use_now"] = "Das geht gerade nicht.",
	["notify.equipped"] = "Ausgerüstet: {item}",
	["notify.unequipped"] = "Waffe weggesteckt. Du kämpfst mit den Fäusten.",
	["notify.battery_inserted"] = "Neue Batterien eingelegt.",
	["notify.no_flashlight"] = "Du hast keine Taschenlampe.",
	["notify.door_pried"] = "Du stemmst die Tür mit der Brechstange auf.",
	["notify.side_started"] = "Neue Nebenaufgabe: {quest}",
	["notify.side_done"] = "Nebenaufgabe erledigt: {quest}",
	["notify.reward"] = "Belohnung: {count} × {item}",
	["notify.reward_dropped"] = "Kein Platz mehr: {item} liegt vor deinen Füßen.",
	["notify.reward_already"] = "Diese Belohnung hast du schon erhalten.",
	["notify.checkpoint"] = "Fortschritt gespeichert: {checkpoint}",
	["notify.continued"] = "Spielstand geladen: {checkpoint}",

	-- Interaktion -----------------------------------------------------------------------
	["prompt.open"] = "Öffnen",
	["prompt.close"] = "Schließen",
	["prompt.examine"] = "Untersuchen",
	["prompt.read"] = "Lesen",
	["prompt.read_log"] = "Logbuch lesen",
	["prompt.read_newspaper"] = "Zeitung lesen",
	["prompt.read_note"] = "Zettel lesen",
	["prompt.switch"] = "Schalter umlegen",
	["prompt.take"] = "Nehmen",
	["prompt.talk"] = "Sprechen",
	["prompt.revive"] = "Wiederbeleben",
	["prompt.use"] = "Benutzen",
	["prompt.tap"] = "Tippen",
	["prompt.locked_suffix"] = "{object} (verschlossen)",

	["obj.door"] = "Tür",
	["obj.front_door"] = "Haustür",
	["obj.back_door"] = "Hintertür",
	["obj.light_switch"] = "Lichtschalter",
	["obj.batteries"] = "Batterien",
	["obj.police"] = "Polizeirevier",
	["obj.pharmacy"] = "Apotheke",
	["obj.vacant_shop"] = "Leerer Laden",
	["obj.laundromat"] = "Waschsalon",
	["obj.lookout_cab"] = "Turmkabine",
	["obj.ranger_cabin"] = "Rangerhütte",
	["obj.ethan_phone"] = "Handy",
	["obj.millie_crate"] = "Kiste (Millie's Diner)",
	["obj.site_office"] = "Bürocontainer",
	["obj.clipboard"] = "Klemmbrett",

	["item.ethan_phone"] = "Ethans Handy",
	["item.ethan_phone.desc"] = "Display gesprungen, 3 % Akku. Die Sprachnotiz SIGNAL_1017 lässt sich nicht abspielen.",
	["item.flashlight"] = "Taschenlampe",
	["item.flashlight.desc"] = "Eine schwere Stabtaschenlampe. Ist die Batterie leer, legst du beim Einschalten neue Batterien ein – wenn du welche dabeihast.",
	["item.battery"] = "Batterien",
	["item.battery.desc"] = "Ein Satz Batterien. Lädt die Taschenlampe um {charge} % auf.",
	["item.bandage"] = "Verband",
	["item.bandage.desc"] = "Heilt {amount} Lebenspunkte. Das Anlegen dauert ein paar Sekunden.",
	["item.first_aid_kit"] = "Erste-Hilfe-Kasten",
	["item.first_aid_kit.desc"] = "Heilt {amount} Lebenspunkte. Die Behandlung dauert – such dir vorher eine ruhige Ecke.",
	["item.crowbar"] = "Brechstange",
	["item.crowbar.desc"] = "Rostig, schwer, zuverlässig. Ausgerüstet triffst du härter und weiter. Öffnet manche verschlossene Tür.",
	["item.millie_crate"] = "Millies Lieferkiste",
	["item.millie_crate.desc"] = "Eine Holzkiste mit dem Stempel MILLIE'S DINER. Schwer. Drinnen klappert es.",
	["inv.category.weapon"] = "Waffen",
	["inv.category.tool"] = "Werkzeug",
	["inv.category.medical"] = "Medizin",
	["inv.category.supply"] = "Vorräte",
	["inv.category.quest"] = "Wichtige Gegenstände",

	["locked.default"] = "Abgeschlossen.",
	["locked.diner_back"] = "Von außen verriegelt.",
	["locked.mart_back"] = "Lager. Abgeschlossen.",
	["locked.police"] = "Für die Nacht geschlossen. Ein Zettel an der Scheibe: „Notfälle: 911 wählen.“",
	["locked.hardware"] = "Geschlossen. Öffnungszeiten: 8 bis 18 Uhr.",
	["locked.gazette"] = "Im Büro der Gazette ist alles dunkel.",
	["locked.pharmacy"] = "Geschlossen. Laut Aushang ist der Apotheker „bis auf Weiteres krank“.",
	["locked.vacant"] = "Leer. Drinnen liegt Staub auf dem Boden.",
	["locked.tavern"] = "Geschlossen. Handschriftlich: „Ab Montag wieder da.“",
	["locked.laundromat"] = "Geschlossen. Die Maschinen drinnen drehen sich trotzdem.",
	["locked.bank"] = "Abgeschlossen. Auf dem Geldautomaten steht AUSSER BETRIEB.",
	["locked.video"] = "Für immer geschlossen. Drinnen hängen noch verblichene Filmplakate.",
	["locked.foodmart"] = "Abgeschlossen, obwohl noch offen sein müsste. Drinnen brennt Licht, aber an der Kasse steht niemand.",
	["locked.lookout_cab"] = "Mit einem Vorhängeschloss gesichert. Das Schloss ist nagelneu – jemand war vor Kurzem hier oben.",
	["locked.northfield_office"] = "Abgeschlossen. Ein billiges Schloss – mit einer Brechstange ließe sich die Tür aufstemmen.",
	["locked.knock_1"] = "Niemand macht auf.",
	["locked.knock_2"] = "Du klopfst. Irgendwo drinnen fängt ein Hund an zu bellen – und hört abrupt wieder auf.",
	["locked.knock_3"] = "Auf der Treppe stapeln sich Zeitungen. Hier war seit Tagen niemand.",
	["locked.knock_4"] = "Hinter den Vorhängen flackert ein Fernseher. Niemand kommt an die Tür.",
	["locked.knock_5"] = "Abgeschlossen. Im Fenster lehnt ein „Zu verkaufen“-Schild.",
	["locked.knock_6"] = "Du klopfst. Das Licht über der Veranda geht aus.",
	["locked.knock_7"] = "Abgeschlossen. Schlammige Stiefelabdrücke führen ums Haus herum.",
	["locked.knock_8"] = "Drinnen sind Schritte zu hören. Sie bleiben direkt hinter der Tür stehen.",
	["locked.knock_9"] = "Keiner zu Hause.",

	-- Orte ------------------------------------------------------------------------------
	["zone.blackwood.name"] = "BLACKWOOD",
	["zone.blackwood.subtitle"] = "4.212 Einwohner",
	["zone.downtown.name"] = "MAIN STREET",
	["zone.downtown.subtitle"] = "Innenstadt von Blackwood",
	["zone.maple_street.name"] = "MAPLE STREET",
	["zone.maple_street.subtitle"] = "Wohngebiet",
	["zone.northway_gas.name"] = "NORTHWAY GAS",
	["zone.northway_gas.subtitle"] = "Geöffnet 6 bis 23 Uhr",
	["zone.forest.name"] = "BLACKWOOD FOREST",
	["zone.forest.subtitle"] = "Northfield County",
	["zone.logging_road.name"] = "ALTER FORSTWEG",
	["zone.logging_road.subtitle"] = "Für Fahrzeuge gesperrt",
	["zone.ranger_lookout.name"] = "RANGERSTATION 4",
	["zone.ranger_lookout.subtitle"] = "Blackwood State Forest",
	["zone.northfield_site.name"] = "SCHACHT 2",
	["zone.northfield_site.subtitle"] = "Northfield Energy – Sperrgebiet",
	["zone.home.name"] = "ZU HAUSE",
	["zone.home.subtitle"] = "Maple Street",
	["zone.millies_diner.name"] = "MILLIE'S DINER",
	["zone.millies_diner.subtitle"] = "Lange geöffnet",
	["zone.corner_mart.name"] = "CORNER MART",
	["zone.corner_mart.subtitle"] = "Rund um die Uhr geöffnet",

	-- Dokumente -------------------------------------------------------------------------
	["doc.ethan_note.title"] = "Klebezettel",
	["doc.ethan_note.subtitle"] = "Ethans Handschrift",
	["doc.ethan_note.body"] = "Heute Abend. 21 Uhr.\n"
		.. "Der alte Aussichtsturm am Ende des Forstwegs.\n\n"
		.. "Das Signal ist wieder da. Gleiches Muster, gleiche Frequenz, und es ist KEIN Radiosender. "
		.. "Diesmal hab ich's aufgenommen. Das müsst ihr hören.\n\n"
		.. "Bringt Taschenlampen mit. Sagt meiner Mom nichts.\n\n"
		.. "– E",

	["doc.gazette_blackout.title"] = "THE BLACKWOOD GAZETTE",
	["doc.gazette_blackout.subtitle"] = "Dienstag, 15. Oktober",
	["doc.gazette_blackout.body"] = "DRITTER STROMAUSFALL IN DIESEM MONAT – NORDSEITE IM DUNKELN\n\n"
		.. "Die Anwohner nördlich der Main Street waren am Montagabend fast vier Stunden ohne Strom – "
		.. "der dritte Ausfall in diesem Monat und der fünfte seit September. Ein Sprecher von "
		.. "Northfield Energy, Betreiber des Forschungsgeländes an der Route 9, machte "
		.. "„alternde Verteilerleitungen“ verantwortlich und lehnte jeden weiteren Kommentar ab.\n\n"
		.. "Mehrere Anwohner berichten von einem tiefen Summen aus Richtung Wald, kurz bevor die "
		.. "Lichter ausgingen. „Es ist jedes Mal dasselbe“, sagt ein Anwohner der Maple Street. "
		.. "„Zuerst die Hunde. Dann das Summen. Dann wird alles dunkel.“\n\n"
		.. "Northfield verspricht, die Reparaturen bis Ende des Monats abzuschließen.",

	["doc.missing_clara.title"] = "VERMISST",
	["doc.missing_clara.subtitle"] = "Blackwood Police Department",
	["doc.missing_clara.body"] = "CLARA REYES, 17\n\n"
		.. "Zuletzt gesehen am 3. Oktober 2019 in der Nähe des Wanderwegs am Cedar Lake.\n"
		.. "Braune Haare, grüne Regenjacke, silberne Kopfhörer.\n\n"
		.. "Hinweise bitte an das Blackwood Police Department.\n\n"
		.. "(Darunter hat jemand mit Filzstift geschrieben:)\n"
		.. "FÜNF JAHRE. NACH ZWEI WOCHEN HABEN SIE AUFGEHÖRT ZU SUCHEN.",

	["doc.diner_notice.title"] = "Aushang",
	["doc.diner_notice.subtitle"] = "An die Kasse geklebt",
	["doc.diner_notice.body"] = "Die Küche schließt ab sofort um 22 Uhr.\n\n"
		.. "Bei diesen Stromausfällen können wir die Gefriertruhen nachts nicht laufen lassen. "
		.. "Kaffee gibt's trotzdem bis Mitternacht, für alle, die einen brauchen.\n\n"
		.. "Passt auf euch auf und bleibt nachts von den Straßen im Norden weg.\n\n"
		.. "– Millie",

	["doc.ranger_log.title"] = "Rangerstation 4 – Logbuch",
	["doc.ranger_log.subtitle"] = "Letzter Eintrag",
	["doc.ranger_log.body"] = "2. OKT\n"
		.. "Nach Mitternacht wieder gehört. Kein Hirsch. Kein Wind. Irgendwas unter dem Kamm, wie "
		.. "ein Freizeichen, das zu lange anhält. Das Funkgerät hat es auf allen Kanälen gleichzeitig "
		.. "empfangen.\n\n"
		.. "An den County gemeldet. Laut County ist das „Sache von Northfield“ – protokollieren und "
		.. "in Ruhe lassen.\n\n"
		.. "Versetzung beantragt. Station 4 bleibt bis auf Weiteres geschlossen.\n\n"
		.. "– R. Dawes",

	["doc.ethan_phone.title"] = "Ethans Handy",
	["doc.ethan_phone.subtitle"] = "Do., 17. Oktober · Akku 3 %",
	["doc.ethan_phone.body"] = "VERPASSTE ANRUFE (6)\n"
		.. "Zuletzt um 20:39\n\n"
		.. "NACHRICHT VON MAMA · 18:31\n"
		.. "Bin ab 7 im Krankenhaus, Nachtschicht. Essen steht im Kühlschrank. Hab dich lieb\n\n"
		.. "ENTWURF · NICHT GESENDET · 20:47\n"
		.. "bin schon oben. das signal ist hier VIEL stärker. in der kabine läuft ein funkgerät, "
		.. "obwohl alles abgeschlossen ist. kommt schnell\n\n"
		.. "SPRACHMEMO\n"
		.. "SIGNAL_1017 · 2:47\n"
		.. "Wiedergabe nicht möglich – Datei beschädigt.",
	["doc.northfield_roster.title"] = "Dienstplan Nachtschicht – Schacht 2",
	["doc.northfield_roster.subtitle"] = "Northfield Energy · Werkschutz · 14.–20. Oktober",
	["doc.northfield_roster.body"] = "BESETZUNG\n"
		.. "Tor Route 9: Kowalski, Brandt\n"
		.. "Zaun Schacht 2: Ortega, Lindqvist\n"
		.. "Streife Forstweg: Hale (bis Markierung 14, NICHT weiter)\n\n"
		.. "DIENSTANWEISUNGEN\n"
		.. "– Keine Zivilisten auf dem Gelände. Wer am Zaun auftaucht, wird nicht angesprochen, sondern der Leitstelle gemeldet.\n"
		.. "– Bei Brummen: Posten halten, Gehörschutz auf, Meldung an die Leitstelle. Kein offener Funk.\n"
		.. "– Rangerstation 4 ist seit dem 5.10. geräumt. Der Forstweg gehört nachts uns.\n"
		.. "– Do. 17.10.: Nachtschicht verlängert bis 6:00 Uhr. Anweisung von oben. Keine Fragen.\n\n"
		.. "– Schichtleitung",

	-- Pausenmenü und Einstellungen ------------------------------------------------------
	["pause.resume"] = "Weiter",
	["pause.tab.journal"] = "Tagebuch",
	["pause.tab.settings"] = "Einstellungen",
	["pause.tab.controls"] = "Steuerung",
	["pause.tab.inventory"] = "Inventar",
	["pause.coop_note"] = "Koop: Die anderen spielen weiter, während dieses Menü offen ist.",
	["pause.rebind_note"] = "Tasten neu belegen kommt zusammen mit dem Speichern der Einstellungen (Phase 7).",
	["journal.tasks"] = "AUFGABEN",
	["journal.no_task"] = "Gerade keine Aufgabe.",
	["journal.documents"] = "DOKUMENTE",
	["journal.empty"] = "Noch nichts. Notizen, Zeitungen und Logbücher, die du liest, werden hier aufbewahrt.",
	["journal.side"] = "NEBENAUFGABEN",
	["journal.side_done"] = "erledigt",
	["inv.slots"] = "Plätze: {used}/{max}",
	["inv.select_hint"] = "Wähle einen Gegenstand aus, um ihn zu benutzen, auszurüsten oder abzulegen.",
	["inv.count"] = "Anzahl: {count}",
	["screen.hint.keyboard"] = "[{key}] oder [E]: schließen  ·  [{switch}]: {other}",
	["screen.hint.gamepad"] = "[B]: schließen  ·  [L1] / [R1]: {other}",
	["controls.journal_gamepad"] = "DPadLeft, dann R1",
	["inv.empty"] = "Deine Taschen sind leer.",
	["inv.party"] = "FÜR DIE GRUPPE",
	["inv.party_note"] = "Wichtige Gegenstände gehören der ganzen Gruppe und belegen keinen Platz.",
	["inv.use"] = "Benutzen",
	["inv.equip"] = "Ausrüsten",
	["inv.unequip"] = "Wegstecken",
	["inv.drop"] = "Ablegen",
	["inv.equipped"] = "AUSGERÜSTET",
	["inv.weapon_fists"] = "Waffe: Fäuste",
	["inv.weapon"] = "Waffe: {item}",
	["inv.medical_hint"] = "[{key}] verarztet dich mit dem passenden Heilmittel.",

	["settings.category.general"] = "ALLGEMEIN",
	["settings.category.controls"] = "STEUERUNG",
	["settings.category.camera"] = "KAMERA",
	["settings.category.audio"] = "AUDIO",
	["settings.category.graphics"] = "GRAFIK",
	["settings.language"] = "Sprache",
	["settings.language.auto"] = "Automatisch",
	["settings.tutorial_hints"] = "Tipps anzeigen",
	["settings.camera_sensitivity"] = "Kameraempfindlichkeit",
	["settings.perspective"] = "Kameraperspektive",
	["settings.perspective.first"] = "Ego-Perspektive",
	["settings.perspective.third"] = "Third-Person",
	["settings.fov"] = "Sichtfeld",
	["settings.camera_shake"] = "Kamerawackeln",
	["settings.view_bobbing"] = "Kopfbewegung beim Gehen",
	["settings.show_body"] = "Körper in der Ego-Perspektive zeigen",
	["settings.master_volume"] = "Gesamtlautstärke",
	["settings.music_volume"] = "Musik",
	["settings.sfx_volume"] = "Effekte",
	["settings.ambience_volume"] = "Umgebung",
	["settings.post_processing"] = "Nachbearbeitung",
	["settings.flashlight_shadows"] = "Schatten der Taschenlampe",
	["settings.rain_effects"] = "Regen-Effekte",
	["settings.lightning_flashes"] = "Blitze (helles Aufleuchten)",

	["ui.close"] = "Schließen",
	["ui.close_hint.keyboard"] = "[E] oder [Rücktaste]: schließen",
	["ui.close_hint.gamepad"] = "[B]: schließen",
	["ui.on"] = "An",
	["ui.off"] = "Aus",

	-- Phase 8a: vehicles, weather, industrial district, Blackwood Research
	["vehicle.pickup"] = "Pickup",
	["prompt.enter_vehicle"] = "Einsteigen",
	["notify.vehicle_full"] = "Alle Plätze sind besetzt.",
	["action.horn"] = "Hupe",
	["vehicle.speed"] = "{speed} km/h",
	["notify.vehicle_driver.keyboard"] = "Du fährst. W/S: Gas und Bremse · A/D: lenken · G: hupen · Leertaste: aussteigen",
	["notify.vehicle_driver.gamepad"] = "Du fährst. Linker Stick oder R2/L2: Gas und Bremse · R3: hupen · A: aussteigen",
	["notify.vehicle_driver.touch"] = "Du fährst. Stick: Gas, Bremse und Lenkung · Hupe-Knopf · Sprung-Knopf: aussteigen",
	["notify.vehicle_passenger.keyboard"] = "Du fährst mit. Leertaste: aussteigen",
	["notify.vehicle_passenger.gamepad"] = "Du fährst mit. A: aussteigen",
	["notify.vehicle_passenger.touch"] = "Du fährst mit. Sprung-Knopf: aussteigen",
	["zone.route9.name"] = "ROUTE 9",
	["zone.route9.subtitle"] = "Landstraße nach Osten · Brücke gesperrt",
	["zone.industrial.name"] = "INDUSTRIEGEBIET",
	["zone.industrial.subtitle"] = "Sägewerk · Umspannwerk · Güterbahnhof",
	["zone.research_site.name"] = "BLACKWOOD RESEARCH",
	["zone.research_site.subtitle"] = "Northfield Energy – Zutritt verboten",
	["obj.sawmill_hall"] = "Sägehalle",
	["obj.sawmill_office"] = "Sägewerksbüro",
	["obj.substation_gate"] = "Tor zum Umspannwerk",
	["obj.warehouse"] = "Lagerhalle",
	["obj.signal_box"] = "Stellwerk",
	["obj.research_gate"] = "Haupttor",
	["obj.research_booth"] = "Pförtnerhaus",
	["obj.research_entrance"] = "Haupteingang",
	["obj.research_lab"] = "Labor B",
	["locked.sawmill"] = "Mit Kette und Vorhängeschloss gesichert. Hier wurde seit Jahren kein Holz mehr gesägt.",
	["locked.sawmill_office"] = "Abgeschlossen. Durch die staubige Scheibe siehst du einen Kalender von 2009.",
	["locked.substation"] = "Verschlossen. Hinter dem Zaun brummen die Transformatoren.",
	["locked.warehouse"] = "Abgeschlossen. Lieferungen nur nach Anmeldung.",
	["locked.signal_box"] = "Die Tür klemmt. Durch das Fenster sieht man alte Stellhebel.",
	["locked.research_gate"] = "Das Tor öffnet nur von innen. Ohne Ausweis kommt hier niemand durch.",
	["locked.research_booth"] = "Abgeschlossen. Auf dem Bildschirm drinnen laufen Kamerabilder.",
	["locked.research_building"] = "Elektronisch verriegelt. Das Kartenlesegerät blinkt rot.",
	["notify.camera_alarm"] = "Eine Kamera hat euch entdeckt – die Wachen sind unterwegs!",
}
