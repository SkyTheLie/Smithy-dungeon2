# Fehlerklassen und Regeln dagegen

Aus Smithy übernommen, was hier gilt (Smithy: `docs/FEHLERKLASSEN.md`). Kurz halten. Nach jeder Fehlerbehebung unten unter „Ursachen“ eine Zeile eintragen.

## Sprache

1. Jeder sichtbare Text läuft durch `Language.translate` (oder Godots Auto-Übersetzung bei Labels/Buttons); bei `%`-Texten erst übersetzen, dann einsetzen.
2. Nie übersetzten Text vergleichen; Zustand in Variablen halten.
3. Labels, denen der Code schon übersetzten Text gibt, bekommen `auto_translate_mode = 2` (aus), sonst wird doppelt übersetzt.
4. Nach neuen Texten `py assets/_reference/i18n/build_po.py` – erst bei „0 problems“ ist die Aufgabe fertig.

## Daten

5. Jeder Wert hat genau eine Quelle (`data/*.json`). Kein zweiter Standardwert im Code, keine zweite Liste.
6. Was eine Funktion verbraucht (Münzen, Schlüssel, Bomben), prüft sie vorher; Mengen ≤ 0 und negative Preise abweisen (`RunState`).
7. Neue Item-Werte (`stats`, `flags`, `mode`) in `test_content.gd` bei den bekannten Werten eintragen, sonst schlägt der Test an.

## Spiel und Oberfläche

8. Spielregeln (Leben, Münzen, Items, Synergien) stehen in `RunState`/`Dungeon`, nie im HUD. Das HUD zeigt nur an.
9. In `_process`/`_draw` nichts laden und keine Listen neu bauen.
10. Timer pausieren mit dem Spiel: `create_timer(t, false)`; nach jedem `await` kann die Szene weg sein.
11. Gegner-Bilder schauen nach links; nach rechts laufend werden sie gespiegelt (`Enemy._animate`).

## Tests

12. Tests nur über `bash assets/_reference/run_tests.sh` (eigenes `user://` je Test). Neue Tests erben von `_lib/base_test.gd`.
13. Bei Zufall feste Seeds; auf Bedingungen warten (`wait_until`), nicht auf feste Sekunden.
14. Wer Verhalten ändert, passt die Tests im selben Commit an.

## Ursachen (neueste oben)

Format: `Datum · Branch · Ursache · Regel-Nummer (oder „neu“)`

- 2026-12-25 · feature/ausweichen-auftraege · Der Schritt zur Seite rutschte 5 m statt 2 m, weil die Geschwindigkeit nach dem Ende stehen blieb (beim alten Sprint schon immer so) · neu: wer dem Spieler kurz ein eigenes Tempo gibt, nimmt es am Ende wieder weg; Test misst die Strecke
- 2026-12-25 · feature/ausweichen-auftraege · Der Auftrag „Bring mir Beute“ war mit Beute zu gewinnen, die man von zu Hause mitnahm · neu: Ziele zählen, was im Run passiert ist, nicht was am Ende in der Tasche liegt
- 2026-12-25 · feature/besseres-spielgefuehl · Die Ansage ließ auch Wandwürmer warten, die gar nicht auf dem Boden stehen · neu: Regeln für „alle Gegner“ auch mit den Sonderfällen prüfen (Wand, Luft, eingegraben: `places_itself()`, `on_floor()`)
- 2026-12-25 · feature/besseres-spielgefuehl · Tests trafen Gegner, die noch erschienen · 14 (nach dem Betreten eines Raums `wait_for_arrivals`)
- 2026-12-25 · feature/besseres-spielgefuehl · Balance-Bot blieb in jedem Dungeon hängen, weil er den Bogen nur hielt und nie losließ; fast hätte ich danach Werte geändert · neu: Messwerte erst glauben, wenn die Ursache eines Ausreißers bekannt ist (Bot schreibt mit, was trifft); Änderungen ohne messbare Wirkung zurücknehmen
- 2026-12-25 · feature/besseres-spielgefuehl · Pixel-Schrift in 8–10 px war verwaschen · neu: `micro5` nur in 11 px (oder Vielfachen) benutzen
- 2026-12-25 · feature/besseres-spielgefuehl · Alles bewegte sich nur in den 60 Physik-Schritten, auf 143 Hz ruckelte es trotz voller Bildrate · neu: was sich in `_physics_process` bewegt, meldet sich mit `Fx.smooth` an, nach dem Versetzen `Fx.settle`
- 2026-12-25 · feature/besseres-spielgefuehl · Gegner-Laute wurden beim ersten Abspielen erzeugt (bis 10 ms, mitten im Kampf) · 9 (teure Dinge beim Laden der Ebene vorbereiten)
- 2026-12-25 · feature/besseres-spielgefuehl · Physik-Interpolation war am Wurzelknoten aus, die Kamera im Dungeon wurde trotzdem geglättet (Zielen hing nach), weil jeder `SubViewport` sie von selbst einschaltet · neu: Einstellungen, die sich vererben, am Ziel-Knoten prüfen (`is_physics_interpolated()`), Godots Warnungen im Versuchslauf lesen
- 2026-12-25 · feature/besseres-spielgefuehl · Naht im Himmel: auf der Grafikkarte kann `mod(14.0, 14.0)` 14 statt 0 ergeben · neu: in Shadern Kachel-Nummern vor `mod` runden oder das Ende selbst abfangen (`lap()` in `dungeon_sky.gdshader`)

- 2026-12-04 · fix/skill-tooltip · Godots Tooltip an Knöpfen in einer gezoomten `PanZoomView` kam manchmal nicht (Zeitgeber/Popup, im Versuch nur ab und zu nachstellbar) · neu: Infos zu Knöpfen in skalierten/verschiebbaren Ansichten über eine eigene Box an `mouse_entered`/`mouse_exited` zeigen, nicht über `tooltip_text`

- 2026-12-04 · feature/blutaltar · Der Blutaltar würfelte seine Schwelle beim Bauen der Ebene mit `Dungeon.random()`: alle späteren Würfe (Gegner, Schüsse) verschoben sich, zwei Kampf-Tests schlugen fehl · neu: neue Systeme, die beim Bauen würfeln, bekommen einen eigenen Zufall mit festem Seed (`hash([run.seed_value, floor_index, "name"])`), nicht `Dungeon.random()`

- 2026-12-03 · fix/test-fehler · `wait_until`-Lambdas hielten Objekte fest, die beim Warten freigegeben wurden (alte Szene, Irrlicht, Bombe, Fass): „Lambda capture … was freed“ in 4 Tests · neu: Lambdas, die auf das Verschwinden eines Objekts warten, halten nur dessen `get_instance_id()` und prüfen `is_instance_id_valid`
- 2026-12-03 · fix/test-fehler · Tests riefen `_get_drag_data` direkt auf, `set_drag_preview` geht aber nur während Godot wirklich zieht: Fehler in 3 Tests · neu: Drag-Bilder nur über `BagBoard.show_drag_preview` setzen (prüft `gui_is_dragging`)
- 2026-12-03 · fix/test-fehler · Prüftext „10 % shared … (%s)“ mit `%`-Formatierung: „% s“ galt als Formatzeichen · 1 (in Texten mit `%`-Einsetzung ein echtes Prozentzeichen als `%%` schreiben)
- 2026-12-03 · fix/hud-low-life · `HUD._build_low_life` hängte den roten Rand an `screen`, verschob ihn aber mit `move_child` am HUD selbst: Fehler „Child is not a child of this node“ bei jedem Start, der Rand lag nicht ganz hinten · neu: `move_child` immer am selben Knoten aufrufen, an dem `add_child` stand (`screen.add_child` → `screen.move_child`)
- 2026-12-03 · fix/rueckkauf-beute · `StashComfort.buy_back` baute jedes Teil über `owned_piece` (für Ausrüstung): zurückgekaufter Bernstein bekam `rarity`, zählte nicht mehr als Beute, der Tausch „Lager vergrößern“ ging nicht · gleiche Klasse wie `container_put` 2026-11-29: vor `owned_piece` immer `is_loot` prüfen

- 2026-12-02 · feature/lexikon-leben · Lexikon zeigte `hp` aus `enemies.json`, das Spiel rechnet × Ebene × Dungeon: Spieler hielt den Schaden für falsch · neu: Anzeigen von Spielwerten rechnen wie das Spiel (gleiche Faktoren) oder sagen „Grund-“
- 2026-12-02 · feature/seitenverhaeltnis-dpi · `sed -i` in Git Bash schrieb eine CRLF-Datei mit LF zurück, die ganze Datei stand im Diff · neu: CRLF-Dateien nicht mit `sed -i` ändern, sondern mit dem Edit-Werkzeug (danach `file <datei>` prüfen)
- 2026-12-02 · feature/seitenverhaeltnis-dpi · Einstellungen, Reiter Steuerung war 435 px hoch (Bildschirm 360), unbemerkt, weil nur das Hauptmenü auf Höhe geprüft wurde · neu: Seiten mit wachsenden Listen scrollen in fester Höhe; Test prüft jeden Reiter gegen die Projekt-Höhe

- 2026-11-30 · feature/brett-gegner-lexikon · Das neue UI-Kit machte Knöpfe höher; das Hauptmenü wurde 405 px hoch (Bildschirm 360), „Beenden“ lag unter dem Rand · neu: Fenster mit fester Knopf-Liste prüfen im Test ihre Höhe gegen die Projekt-Höhe (`display/window/size/viewport_height`), nicht gegen das Test-Fenster
- 2026-11-30 · ccr-fd52d737-e94rc1 · `run_tests.sh` unter Linux: `ls` mit leerem Glob (nullglob) listete den Projektordner, „scripts“ wurde als Godot gestartet; `user://` hängt dort an `XDG_DATA_HOME` statt `APPDATA` · neu: Globs erst in ein Array, dann prüfen; Test-Ordner für beide Systeme setzen. Außerdem: headless enden 3D-Töne nie (`playing` bleibt an), Tests zählen neue Töne statt laufende

- 2026-11-30 · feature/laden-komfort-3 · Zwei KI-Sitzungen im selben Ordner: ein Branch-Wechsel der einen nahm die ungespeicherten Änderungen der anderen mit, die dann im falschen Commit landeten · neu: arbeiten zwei Sitzungen gleichzeitig, bekommt jede einen eigenen Worktree (`git worktree add ../<ordner> -b <branch>`), nie zwei im selben Ordner

- 2026-11-29 · feature/moormutter-wandwuermer · Python `open(..., 'w')` schrieb unter Windows CRLF, ganze Dateien standen im Diff · neu: Dateien mit `newline=''` lesen und schreiben (Zeilenenden bleiben, wie sie waren) oder das Edit-Werkzeug nehmen

- 2026-11-29 · fix/rucksaecke · `container_put` speicherte Beute über `_owned` (für Ausrüstung gedacht): aus 5 Erz wurde 1 Stück mit `rarity`, das danach nicht mehr als Beute galt · neu: Beute und Ausrüstung getrennt behandeln (`_is_loot` prüfen), bevor eine Hilfsfunktion ein Teil umbaut
- 2026-11-29 · fix/rucksaecke · Angebaute Rucksäcke hießen nach ihrer Art (`id`), darum ging dieselbe Art nur einmal · 5 (Dinge, die es mehrfach geben kann, bekommen einen eigenen Namen/uid statt der Art-Id)

- 2026-11-28 · feature/kisten · `Content.pick_weighted` mit Zahlen als Ids (`rings` [[1, 3], [2, 1]]): `String(1)` gibt es nicht, Absturz beim Bauen der Ebene · neu: `pick_weighted` nur mit Text-Ids; Zahlen-Tabellen vorher mit `str()` umwandeln

- 2026-11-28 · feature/behaelter-tausch · `test_shop` schlug selten fehl: `end_run` mit ungesetztem Zufall, Egon nahm nachts manchmal die ganze Dose (1 %), danach fehlte Gold zum Kaufen · 13 (Tests geben `end_run` immer einen Zufall mit festem Seed)
- 2026-11-27 · fix/lich-bild · Lich-Bild mit 64 px und 4 Reihen (eine je Richtung), Code nahm 48 px und eine Reihe an: ein gestauchter Streifen, das Bild lief „von unten nach oben“ · neu: Gegner-Bilder sind eine Reihe in `frame`-Größe (Test `_check_sheet`); `Enemy._set_sheet` setzt `vframes`, damit mehrreihige Bilder nur die erste Reihe zeigen
- 2026-11-27 · feature/admin-laden · `angles = [..] if a else [..]` gab ein ungetyptes Array; Zuweisung an `Array[float]` brach ab (zeigte sich erst, als Münzen den Zufall verschoben) · neu: getypte Arrays nicht über `x if c else y` füllen, sondern mit `if`/`else`
- 2026-11-27 · feature/laden-raster · Bilder, die erst in `_draw` geladen wurden, erschienen als weiße Flächen (nur das erste klappte) · 9 (Bilder vorher laden, z. B. in `show_pieces`/`refresh`)

- 2026-11-27 · feature/leveln-skillseiten · Karte gab aufgesammelte (freigegebene) Pickups aus `room.loot` an eine Funktion mit Parameter `Node3D` → Script-Fehler · neu: Listen, die freigegebene Nodes enthalten können, nur über ungetypte Parameter (`Variant`) weiterreichen und zuerst `is_instance_valid` prüfen
- 2026-11-27 · feature/3d-ton · `Array.filter()` gibt ein untypisiertes Array zurück; die Zuweisung an `Array[AudioStreamPlayer3D]` brach ab, und ein typisierter Lambda-Parameter bekam schon freigegebene Objekte · neu: getypte Arrays mit einer Schleife neu bauen (nicht `filter`), bei evtl. freigegebenen Objekten `Variant` + `is_instance_valid` vor dem Cast
- 2026-11-27 · feature/3d-ton · Merge trotz roter Tests (Prüfung hing an einem `tail` statt am Rückgabewert) · 12 (Merge nur, wenn `run_tests.sh` mit 0 endet)
- 2026-11-27 · feature/wiese-traenke · Nach dem Teleport in die Boss-Halle rechnete `_physics_process` mit der alten Position weiter und setzte den Raum zurück · neu: wer den Spieler in `_physics_process` versetzt, beendet den Durchlauf danach (`return`)
- 2026-11-27 · feature/wiese-traenke · Ansturm-Gegner hielt sofort an: `get_last_slide_collision()` meldet auch den Boden · neu: „gegen Wand gelaufen“ nur über Kollisionen mit waagrechter Normale prüfen (`EnemyMoves.after_move`)
- 2026-11-27 · feature/wiese-traenke · Test nutzte einen Spiel-Klassennamen (`is EnemyBeam`) und kompilierte nicht (Autoloads beim Test-Kompilieren unbekannt) · neu: in Tests Klassen nur über `script("res://…")` vergleichen

- 2026-11-27 · feature/balance · Neue Klasse `Hazard` (class_name) war den Tests unbekannt, weil Godots Klassen-Liste noch alt war · neu: nach einer neuen `class_name` einmal `Godot --headless --path . --import` laufen lassen (oder den Editor öffnen), dann erst testen
- 2026-11-27 · feature/balance · Anführungszeichen in einem `_info`-Text machten eine JSON-Datei kaputt · neu: in `_info`-Texten keine `"`, nach jeder JSON-Änderung laden (Test oder `py -c "import json…"`)

- 2026-11-26 · feature/beute-inventar · Nach dem Tod sammelte der Spieler in der Sekunde bis zum End-Bildschirm noch Beute auf, die dann in der schon geleerten Tasche landete · neu: Pickups prüfen `run.is_dead()`; was nach dem Run-Ende passiert, darf keine Regeln mehr ändern
- 2026-11-26 · feature/beute-inventar · Hilfsfunktion `_set` in `MetaState` überschrieb Godots eingebautes `Object._set` · neu: keine Namen von Godot-Methoden (`_set`, `_get`, `_init` …) für eigene Hilfsfunktionen

- 2026-11-26 · feature/schwertschwung · Kriegsaxt machte aus dem Feuerball des Magiers einen Schwung (Modus-Vorrang, Waffe hing am Charakter) · neu: Hauptwaffen sind Items (`start_items`); neue Waffen kombinieren über Synergien statt still zu ersetzen
- 2026-11-26 · feature/schwertschwung · Boss-Test „Sonderraum 100 %“ hing davon ab, ob der Spieler vorher getroffen wurde · 13 (Test setzt alle Bedingungen selbst)
- 2026-11-26 · feature/testraum · Boss-Raum stand immer auf der Karte (Sonderfall in `known_cells`), obwohl der Nebel ihn verbergen sollte · neu: Nebel-Regeln nur an einer Stelle (`Dungeon.known_cells`), keine Ausnahmen je Raumtyp ohne Absprache
