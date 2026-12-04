# PROJEKT.md – Smithy Dungeon 2

> Wird jeder KI-Sitzung mitgegeben (über `CLAUDE.md`). Kurz halten, Details in `docs/`.
> Nach jedem Schritt aktualisieren: `docs/SYSTEME.md` (Systeme), `docs/ROADMAP.md` (Status), `docs/ENTSCHEIDUNGEN.md`, `docs/PROBLEME.md`, `docs/VERLAUF.md` (oben anfügen), Abschnitt 8 hier (nur der letzte Stand).

## 1. Projekt in Kürze

- **Titel:** Smithy Dungeon 2 (Arbeitstitel)
- **Was:** Roguelite-RPG. Dungeon-Runs wie in **Dungeon Smithy** (Ego-Sicht, Feuerbälle, Items mit Synergien, Räume, Boss). **Neu:** Zwischen den Runs ein Laden beim gaunerhaften **Händler**: Beute verkaufen, Glücksspiel-Ware würfeln (einmal am Tag frei), Ausrüstung und Tränke kaufen und anlegen. Die Ausrüstung bleibt über Runs erhalten. Story-Intro mit dem Händler. Am Anfang nur der Magier, später Bogenschütze und Schwertkämpfer.
- **Herkunft:** Kopie von Dungeon Smithy (`SkyTheLie/Smithy-dungeon`, `main` vom 2026-11-26). Grafik und Ton aus **allen** Smithy-Spielen in `assets/`, deren Spiellogik als Nachschlage-Bibliothek in `assets/_reference/smithy_logik/` (`docs/SMITHY_LOGIK.md`).
- **Ideen (sortiert):** `docs/IDEEN.md` · **Plan:** `docs/ROADMAP.md`
- **Plattform:** PC (Windows), Einzelspieler (Koop später).
- **Entwicklung:** zu zweit, Hauptentwickler Anfänger in Godot, mit Claude Code.
- **Kein Nachbau eines bestimmten Spiels:** eigene Items, eigene Namen, eigene Grafik (Smithy).

## 2. Technik

- **Engine:** Godot 4.7 (Standard, nicht .NET), Renderer GL Compatibility, GDScript statisch typisiert
- **Ansicht:** Dungeon: 3D-Welt in einem `SubViewport` 640×360, scharf hochskaliert (Pixel-Look). Laden und Menüs: 2D, 640×360, Stretch `canvas_items`
- **Daten:** alles Spielbare als JSON in `data/` (Items, Synergien, Gegner, Ebenen, Charaktere, Startwerte, Töne, Beute `loot.json`, Spielstand-Regeln und Aufheben-Filter `meta.json`, Erfolge `achievements.json`, Dungeons `dungeons.json`, Ausrüstung `gear.json`, Laden `shop.json`, Tränke `potions.json`, Behälter `containers.json`, Tausch `trades.json`, Texte der Figuren `story.json`, Rucksäcke `backpacks.json`, Egons Quests `quests.json`, Mysterium-Räume `mystery_rooms.json`) – nie im Code. Anleitung: `docs/CONTENT.md`
- **Speichern:** Ein Run wird nicht gespeichert. Gespeichert: Einstellungen (`user://settings.cfg`), Fortschritt (`user://progress.cfg`), Spielstand je Platz A/B/C (`user://save_<platz>.cfg`, `MetaState`: Dose (alles Gold zu Hause), mitgebrachte Beute, Tag; gespeichert am Ende jedes Tages). Eigener `user://`-Ordner („Smithy Dungeon 2“), getrennt von Dungeon Smithy.
- **Sprachen:** deutscher Text = Schlüssel, `locale/<sprache>.po`, 9 Sprachen. Ablauf: `docs/SPRACHEN.md`

## 3. Ordner

```
res://
├── assets/      # Grafik/Ton aus allen Smithy-Spielen: sprites/, audio/, fonts/, ui/
│   └── _reference/   # nicht im Spiel (.gdignore): Tests, Übersetzungs-Skript, smithy_logik/ (Code aller Smithy-Spiele), vorlagen/ (Skizzen)
├── data/        # JSON: items, synergies, enemies, floors, characters, player, audio
├── docs/        # Doku (IDEEN, ROADMAP, SMITHY_LOGIK, SYSTEME, CONTENT …)
├── locale/      # <sprache>.po
├── scenes/      # actors/, objects/, run/ (Dungeon), ui/ (Menüs, HUD)
└── scripts/     # core/ (Autoloads Game, AudioManager; Content, Language, Controls, WindowLayout), systems/ (RunState, ShotStats, FloorLayout, Fx, Progress)
```

Skripte, die zu einer Szene gehören, liegen neben ihr. Klassen ohne Szene bauen ihre Kinder im Code.

## 4. Konventionen

Dateien `snake_case`, Klassen `PascalCase`, Bezeichner und Kommentare **Englisch**, Spieltexte **Deutsch** (Schlüssel für die Übersetzung), jeder sichtbare Text über `Language.translate` bzw. Godots Auto-Übersetzung, statische Typen, Signale in Vergangenheitsform.

## 4a. Git

Eigenes Repository, Remote `origin` = https://github.com/SkyTheLie/Smithy-dungeon2. `main` bleibt lauffähig, Arbeit auf Branches (`feature/…`, `fix/…`), kurze deutsche Commit-Nachrichten. `.godot/` nicht committen, `.import`/`.uid` schon.

## 5. Regeln für die KI

1. Godot 4 / GDScript 2.0, statisch typisiert.
2. Kleine Schritte, nur das Angefragte bauen (Reihenfolge: `docs/ROADMAP.md`). Neue Ideen in `docs/IDEEN.md`.
3. Kurz erklären, was der Code macht; der Entwickler ist Godot-Anfänger.
4. Vollständiger, lauffähiger Code, keine Platzhalter.
5. Daten statt Code: neue Items, Gegner, Ebenen, Ware nur in `data/`.
6. Vor Änderungen die Dateien lesen; keine großen Umbauten ohne Rückfrage.
7. Code aus `assets/_reference/smithy_logik/` nicht direkt laden, sondern nach `scripts/`/`scenes/` kopieren und anpassen (keine Smithy-Autoloads wie `GameState`, `ContentDB`).
8. Nach jeder Aufgabe: Tests (`bash assets/_reference/run_tests.sh`), sagen, was im Spiel zu testen ist, Doku nachziehen.
9. Neue Texte: `py assets/_reference/i18n/build_po.py` muss „0 problems“ melden.
10. Regeln gegen bekannte Fehler: `docs/FEHLERKLASSEN.md`.
11. **Dialoge:** Jeder Text einer Figur wird aus ihrer Charakter-Datei in `docs/figuren/` gebaut (Egon Ehrlich: `docs/figuren/EGON_EHRLICH.md`). Neue Fakten über eine Figur dort eintragen.
12. **Ton für jede Aktion:** Jeder Angriff, jede Vorwarnung, jede Falle und jede Spieler-Aktion bekommt einen passenden Ton (3D aus der Richtung der Quelle) und eine sichtbare Vorwarnung; Angriffe sind hörbar, bevor sie treffen. Ohne Ton ist ein neuer Gegner/Angriff/Falle nicht fertig (Details: `docs/IDEEN.md`, „Regel: Jede Aktion hat einen Ton“).

## 6. Umfang

**Übernommen aus Dungeon Smithy (läuft):** Hauptmenü und Sprachwahl, 6 Ebenen in 3 Themen, Item-Raum, Shop, Geheimraum, Opferstein, Glutpakt, Boss, 213 Items (10 Flug-Items seit 2026-11-28), 14 Synergien (Waffen-Kreuzung Feuerhieb), 28 Gegner, 3 Charaktere (Magier; Bogenschütze und Krieger freischaltbar, gespielt wird die Klasse der angelegten Waffe) mit Hauptwaffe als Start-Item, Lexikon, Testraum (P im Editor).

**Neu gebaut:** Beute von Gegnern, Inventar auf Tab (Drag & Drop, fallen lassen, sicherer Platz), Geldbündel, Spielstand A/B/C mit Dose und Diebstahl-Regel, Karte auf M, Intro mit Egon, Egons Laden (Hebel, Kaufen, Ausrüstung anlegen, Tour beim ersten Besuch), Dungeon-Brett, Raster-Inventar 8×3 mit Item-Größen und anbaubaren Rucksäcken, Tutorial im ersten Run.

**Ziel Version 1 (neu):** Laden mit Glücksspiel-Tisch, Ausrüstung mit Seltenheit, Trank-Slot, Intro mit dem Händler, erster Dungeon ohne Item-/Shop-Raum. Details und Reihenfolge: `docs/ROADMAP.md`.

**Gebaut (2026-11-27):** vier Dungeons mit Material-Stufen (Kupfer bis Gold), Fallen, Balance-Rechner; fünfter Dungeon Wispernde Wiese (hohes Gras, Fangeisen, 15 Gegner mit eigenen Mustern, Bosse Wildhüter und Kristallkoloss); Tränke mit Trank-Platz (Q), Egons Trank-Vorführung nach dem 2. Tod.

**Später:** Schmieden mit Smithy-Minispielen, Zauberstab-Relikte, Koop.

## 7. Fortschritt

| Phase | Inhalt | Status |
|---|---|---|
| 0 | Projekt angelegt, Assets und Logik aller Smithy-Spiele, Ideen sortiert | erledigt (2026-11-26) |
| 1 | Spielstand und Laden | Beute, Inventar, Spielstand (Plätze A/B/C), Dose, Ausrüstung, Laden mit Hebel/Kaufen/Anlegen, Dungeon-Brett: erledigt (2026-11-26); Verkaufen und Dose im Laden offen |
| 2 | Intro und Händler-Story | Intro mit Dialog vor dem Dungeon-Eingang, geführter erster Laden-Besuch: erledigt (2026-11-26); Klassen-Frage offen |
| 3 | Ausrüstung im Run, Tränke | Rüstung = Schild-Herzen, Waffe = Schaden, Relikte: erledigt (2026-11-26); Tränke mit Trank-Platz: erledigt (2026-11-27); Trank-Skills: erledigt (2026-11-28) |

## 8. Aktuelle Aufgabe

**Zuletzt gebaut (2026-12-04, `feature/minotaurus-kette-ueberraschung`):** Minotaurus-Kette ohne Vorwarnung zu zufälligen Momenten (1–6 s). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-04, `feature/greif-halle`): Greifenhorst: eigene End-Halle des Greifs (Nest, Leuchtkugeln, Szene mit Feder und Blitz), Klauen-Schnitt und Sturzangriff, ab Phase 2 in der Luft mit 3 Schnitten; Feuerhieb der Kriegsaxt folgt dem Blick. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-04, `feature/drache-neigung`): Gegner hoch in der Luft neigen sich zum Spieler (`air_tilt`); Hortdrache schwerer (kürzere Pausen, doppelte Fächer, schnellere Schüsse, Steine aus dem Flug). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-04, `feature/admin-gruppen`): Admin-Menü: Bosse nach Dungeon gruppiert (Endboss in Gold), Reise-Seite in Gruppen (Endboss-Räume, Räume dieser Ebene, Fallen/Mysterium, Test). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/neues-titelbild`): Neues Titelbild: Höhleneingang bei Nacht, Gang hinein, Menü = sechs Zielscheiben in Egons Höhlenhalle, ein Pfeil trifft die Wahl; neue Titelmusik. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/begleiter`): Begleiter kreisen um den Spieler und haben einen Körper: Funken fangen Gegner-Schüsse ab; neues Item Moppel, ein dicker Begleiter, dessen Bauch Schüsse abfängt (`FatCompanion`, Stat `guardians`, `player.json` `helper_*`/`guardian_*`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/bombe-nur-e`): Bombe legen nur noch mit E, nicht mehr mit Rechtsklick; in den Einstellungen lässt sich jede Aktion auch auf Rechtsklick, Mausrad-Klick oder Maustaste 4/5 legen (`Controls.set_mouse`, `binding_name`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/eisenfaust-hieb`): Grimbald Eisenfaust lädt einen senkrechten Schwerthieb auf (Schaben, Linie am Boden bis zur Wand blinkt) und haut zu: eine Klinge aus Licht trifft im ganzen Raum, nur zur Seite ausweichen hilft (`BossSlash`, `enemies.json` `bandit_grimbald.slash`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/varrik-rauch`): Varrik der Fuchs wirft Rauchbomben (Lunte zischt, rote Scheibe am Boden, Wolke); wer drin steht, ist blind: verrauchter Bildschirm (`BossSmoke`, `Player.blind`, `SmokeScreen`, `enemies.json` `bandit_varrik.smoke`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/minotaurus-kette`): Minotaurus wirft eine Kette (Linie blinkt vor dem Wurf, sehr schneller Haken); angekettet max. 3,5 m weg, Kette am Knöchel abschießen (nach unten schauen, 6 Leben) (`BossChain`, `Player.tether_to`, `enemies.json` `minotaur.chain`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/musik`): Neue Musik: je Gegend zwei neue Stücke (zufällig im Wechsel mit dem alten), jeder Boss ein eigenes Kampfstück (`boss_<id>` in `audio.json`, `AudioManager.boss_music`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `fix/rueckkauf-beute`): Zurückgekaufte Beute bleibt Beute (vorher Ausrüstung mit `rarity`, Tausch „Lager vergrößern“ ging nicht), alte Spielstände werden beim Laden repariert. Davor (2026-12-03, `feature/ausruestung-48px`): Alle 40 Ausrüstungsteile neu in 48 px (`assets/sprites/gear/`), je Metall eigenes Motiv. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/grafiken-platzhalter`): Platzhalter-Grafiken ersetzt: brennender Feuerball und Explosion als Bild-Animation (`Fx.fireball`, `Fx.explosion`), neue Icons für Herz, Bombe, Flughaut und Item-Raum auf der Karte. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-03, `feature/egon-lager-voll`): Kaufen bei vollem Lager: Egon verkauft nichts und sagt es („Ich mag dein Gold, Partner, wirklich, sehr! …“, `barks.stash_full`, `MetaState.stash_has_room_for`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/dungeon-schluessel-rausziehen`): Im Dungeon Schlüssel aus der geöffneten Schlüsseltasche ins Inventar / in den sicheren Platz ziehen (`Bag.take_from_box`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/behaelter-im-inventar-oeffnen`): Behälter (Schlüsseltasche) im Inventar öffnen: im Laden Klick im Reiter Inventar oder im sicheren Platz (Fenster wie im Lager), im Dungeon Rechts-/Doppelklick (nur ansehen). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/dose-sicherer-platz-max`): Gold aus der Dose in den sicheren Platz: bei zu viel in der Dose wird das Höchste abgelegt, der Rest bleibt in der Dose. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/behaelter-ins-inventar`): Aus einem Behälter direkt ins Inventar und in den sicheren Platz ziehen, auch auf Stapel (Bomben füllen bis 5 auf, Rest bleibt im Behälter); Lager → Inventar stapelt ebenfalls (`MetaState.put_into_bag`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/lexikon-leben`): Lexikon zeigt bei Gegnern Grund-Leben und die echten Leben je Dungeon („Leben in Wispernde Wiese: 5.4–8.4“, `Content.enemy_hp_range`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/seitenverhaeltnis-dpi`): Seitenverhältnis gestreckt wie CS2 (Grafik: 16:9, 16:10, 4:3, 5:4; 3D-Welt und HUD, seit `feature/hud-gestreckt`), Einstellungs-Seiten scrollen (Maus: nur die Sens wie in CS2, keine DPI-Einstellung). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `feature/brett-behaelter-fenster`): Dungeon-Brett mit fester Größe; Behälter in eigenen, verschiebbaren Fenstern (mehrere gleichzeitig); Goldanzeige oben links weg; Gold als Item (Dose ins Inventar ziehen = mitnehmen, zurück auf die Dose; nie ins Lager, bezahlt wird aus der Dose); Shift beim Ziehen eines Stapels = „Wie viele?“ (`StackSplit`, `SplitMenu`). Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-12-02, `ccr-fd52d737-e94rc1`): Schlüsseltasche (1 × 2, 3 Plätze) kommt mit in den Dungeon. Davor: Rechtsklick-Menü im Laden (Untersuchen, Sperren, Drehen, Wegwerfen), Verkaufen mit Strg+Rechtsklick. Davor: Behälter mit Raster wie das Lager, Schlüsseltasche (Tausch ab Moor). Davor: Lager mit Icon-Knöpfen (Sortieren, Alles verkaufen) und mitwachsendem Raster. Davor: Egons Sprechblase (wegklickbar) und aufgeräumter Laden. Davor: Laden: Strg+Klick verschiebt zwischen Lager und Inventar, Sperren mit Alt+Klick, Knopf „Alles einlagern“ (Haken: auch sicherer Platz). Davor (2026-11-30): Shop-Raum mit drei Händler-Arten (Krämer, Reliktehändler, Ankäufer; nur zu 50 % einer da), Gold im sicheren Platz höchstens Dosen-Größe. Davor: Edlere Oberfläche mit eigenem UI-Kit (`assets/ui/kit/`, `UiStyle`, Theme). Davor: Aufheben-Filter im Inventar (Knopf „Filter“: höchstens N Bomben/Schlüssel, Beute unter N Gold liegen lassen). Davor: Erfolge mit Belohnungen (5 Stufen, jeder schaltet ein Item/Relikt frei, jede Freischaltung ist ein Erfolg, Jäger je Dungeon) und eigene Erfolge-Seite (`AchievementsWindow`). Davor: Quest-Steine am Boden klingen alle 2,5 s aus ihrer Richtung (`loot.json` `quest_sound`); `run_tests.sh` auch unter Linux. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-11-30, `feature/laden-komfort-3`): „Alle Beute verkaufen“ mit Rückfrage, Vergleich mit dem Getragenen im Tooltip (grün/rot), „Heute verdient“ über Egon (gieriger Blick ab 100 Gold), R auf dem End-Bildschirm = direkt wieder rein, Abblenden bei jedem Szenenwechsel. Im Spiel testen: siehe `docs/VERLAUF.md` (oberster Eintrag). Davor (`feature/egon-beute-verkauf`): Egon verkauft Beute aus den offenen Dungeons (`shop.json` `dungeon_loot`). Davor (`aufraeumen/struktur`): Verlauf nach `docs/VERLAUF.md`, `dungeon.gd` aufgeteilt (`dungeon_traps.gd` mit Boden-Fallen, `dungeon_chests.gd`, `dungeon_extra_rooms.gd`, `dungeon_test_room.gd`), aus `shop.gd` Egons Szenen nach `egon_scenes.gd` (Tour, Trank-Vorführung, Rubin); aus `meta_state.gd` Lager-Komfort (`stash_comfort.gd`), Behälter (`stash_containers.gd`) und Tauschen (`Trades`), aus `enemy.gd` Zustände (`enemy_status.gd`) und Boss-Würfe (`boss_throws.gd`). Im Spiel testen: neues Spiel → Egons Tour; Laden: Set speichern/anlegen, Sortieren (T), Behälter, Tausch; Dungeon: Gegner mit Brand-/Frost-Items treffen; Moormutter, Säurewurm, Sturmadler (Admin P).
**Davor gebaut (2026-12-01, `feature/ak47` + `feature/admin-bosse`):** AK-47 nur übers Admin-Menü (`ak47`, Modus `rifle`: CS2-Laufen mit `CsMovement`, Springen/Ducken/Gehen, 650 rpm, 30 Schuss, R lädt 1,8 s, Hitscan mit Kopftreffer ×3 über `Enemy.ray_hit`, Rückstoß-Muster). Admin-Seite „Bosse“: alle Bosse als Bilder, Klick = Reise in ihren Raum (`AdminBossPage`, `Dungeon.admin_boss`), [Letzter]/[Selber]/[Nächster]. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-11-30, `feature/brett-gegner-lexikon`): Klick auf ein Gegner-Bild im Dungeon-Brett öffnet das Lexikon bei diesem Gegner (`LexiconWindow.point_at_enemy`); im Dungeon höchstens ein leerer Shop-Raum und ein Reliktehändler je Run (`RunState.shop_floors`); Hauptmenü passt wieder auf den Bildschirm („Beenden“); Tab im Dungeon mit Tausch-Seite zum Ansehen (`BagWindow.show_trade`). Davor (`ccr-fd52d737-e94rc1`): Shop-Raum mit drei Händler-Arten (Krämer, Reliktehändler, Ankäufer; nur zu 50 % einer da), Gold im sicheren Platz höchstens Dosen-Größe. Davor: Edlere Oberfläche mit eigenem UI-Kit (`assets/ui/kit/`, `UiStyle`, Theme). Davor: Aufheben-Filter im Inventar (Knopf „Filter“: höchstens N Bomben/Schlüssel, Beute unter N Gold liegen lassen). Davor: Erfolge mit Belohnungen (5 Stufen, jeder schaltet ein Item/Relikt frei, jede Freischaltung ist ein Erfolg, Jäger je Dungeon) und eigene Erfolge-Seite (`AchievementsWindow`). Davor: Quest-Steine am Boden klingen alle 2,5 s aus ihrer Richtung (`loot.json` `quest_sound`); `run_tests.sh` auch unter Linux. Im Spiel testen: siehe `docs/VERLAUF.md`. Davor (2026-11-30, `feature/laden-komfort-3`): „Alle Beute verkaufen“ mit Rückfrage, Vergleich mit dem Getragenen im Tooltip (grün/rot), „Heute verdient“ über Egon (gieriger Blick ab 100 Gold), R auf dem End-Bildschirm = direkt wieder rein, Abblenden bei jedem Szenenwechsel. Im Spiel testen: siehe `docs/VERLAUF.md` (oberster Eintrag). Davor (`feature/egon-beute-verkauf`): Egon verkauft Beute aus den offenen Dungeons (`shop.json` `dungeon_loot`). Davor (`aufraeumen/struktur`): Verlauf nach `docs/VERLAUF.md`, `dungeon.gd` aufgeteilt (`dungeon_traps.gd` mit Boden-Fallen, `dungeon_chests.gd`, `dungeon_extra_rooms.gd`, `dungeon_test_room.gd`), aus `shop.gd` Egons Szenen nach `egon_scenes.gd` (Tour, Trank-Vorführung, Rubin); aus `meta_state.gd` Lager-Komfort (`stash_comfort.gd`), Behälter (`stash_containers.gd`) und Tauschen (`Trades`), aus `enemy.gd` Zustände (`enemy_status.gd`) und Boss-Würfe (`boss_throws.gd`). Im Spiel testen: neues Spiel → Egons Tour; Laden: Set speichern/anlegen, Sortieren (T), Behälter, Tausch; Dungeon: Gegner mit Brand-/Frost-Items treffen; Moormutter, Säurewurm, Sturmadler (Admin P).

**Alles davor:** `docs/VERLAUF.md` (neueste oben). Neue Einträge dort oben anfügen, hier nur den letzten Stand lassen.

**Nächster Schritt:** Alles Gebaute vom 2026-11-28 im Spiel prüfen (Tests laufen, im Spiel noch nicht angesehen; Liste in `docs/ROADMAP.md`, Abschnitt „Gegner, Bosse, Fallen, Kisten“). Kleine Reste: Alt-Gesamtwert im Lager, Rückfrage beim teuren Hebel, Raum-Veränderung beim Boss-Phasenwechsel, Farbenblind-Formen der Schüsse. Danach Rätsel- und Spiegelraum, Wüsten-Dungeon.

**Entschieden (2026-11-26):** Ein Tag = ein Run · neu würfeln wird teurer · Ausrüstung bleibt beim Tod, Tasche und Dungeon-Gold sind weg · Gold zu Hause nur in der Dose (seit 2026-12-02 als Item ins Inventar mitnehmbar); im Dungeon Münzen von Gegnern (seit 2026-11-27, vorher kein Geld) · Händler = Egon Ehrlich · Dungeon 1 nach Dungeon Smithy, tiefer etwas mehr Leben · vier Dungeons mit Material-Stufen (`docs/BALANCE.md`).

**Offen:** Relikt-Stufen per Abgabe/Quest freischalten; Preis-Stufen fürs Würfeln (siehe `docs/IDEEN.md`).

## 9. Bekannte Probleme

Siehe `docs/PROBLEME.md` (aus Dungeon Smithy übernommen).
