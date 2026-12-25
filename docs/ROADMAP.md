# Roadmap – Smithy Dungeon 2

Kleine Schritte, jeder auf einem eigenen Branch (`feature/…`), jeder endet mit grünen Tests und einem Spieltest.
Ideen dazu: `docs/IDEEN.md`. Woher die Logik kommt: `docs/SMITHY_LOGIK.md`.

| Phase | Inhalt | Status |
|---|---|---|
| 0 | Projekt angelegt: Kopie von Dungeon Smithy (Stand 2026-11-26, mit Startwaffen-Items), alle Smithy-Assets, Smithy-Logik als Nachschlage-Bibliothek, Ideen sortiert | erledigt (2026-11-26) |
| 1 | Dauerhafter Spielstand und Laden | Beute, Inventar, Spielstand, Dose, Spielstand-Plätze, Ausrüstung, Laden mit Hebel/Kaufen/Anlegen, Dungeon-Brett: erledigt (2026-11-26); Verkaufen, Dose im Laden offen |
| 2 | Intro und Händler-Story | Intro mit Dialog, geführter erster Laden-Besuch: erledigt (2026-11-26); Klassen-Frage offen |
| 3 | Ausrüstung wirkt im Run, Tränke | Schild-Herzen, Waffen-Schaden, Relikte: erledigt (2026-11-26); Trank-Platz, Q trinkt, Egons Trank-Vorführung nach dem 2. Tod: erledigt (2026-11-27); Trank-Skills und Schutztrank: erledigt (2026-11-28) |
| 4 | Fortschritt: Materialien, Gussformen, neue Ware, mehrere Dungeons | offen |
| 5 | Schmieden (Smithy-Minispiele), Zauberstab-Relikte | später |
| 6 | Tiefe: Ausweichen, Aufträge, Auswahl im Item-Raum, mitwachsende Items | erledigt (2026-12-25), im Spiel prüfen |
| 7 | Endlose Tiefe | erledigt (2026-12-25), im Spiel prüfen |
| 8 | Egons Geheimnis | Zettel erledigt (2026-12-25), im Spiel prüfen; Ende (Schatzkammer, Betrug mit dem Seil) offen, braucht Bilder: `docs/figuren/EGONS_GEHEIMNIS.md` |
| 8 | Egons Geheimnis (Geschichte in Stücken, eigenes Ende) | als Nächstes, Geschichte zuerst absprechen |
| 9 | Klassen mit eigenem Skillbaum, Glut-Stufen je Dungeon | offen (`docs/IDEEN.md`, „Mehr Tiefe“) |

## Phase 1 – Spielstand und Laden

0. ✅ **Beute und Inventar** (2026-11-26): Gegner-Beute (`data/loot.json`), Tab-Inventar mit Drag & Drop, fallen lassen, sicherer Platz, Geldbündel, Karte auf M.
1. ✅ **Spielstand zwischen Runs** (`MetaState`, `user://save.cfg`): Geldbörse, Dose (Limit 200, Diebstahl 20 % / 1 %), mitgebrachte Beute, Tag (= ein Run). Fehlt noch: Ausrüstung, freier Wurf heute ja/nein.
2. ✅ (2026-11-26) **Ausrüstungs-Items als Daten** (`data/gear.json`): Kupfer-Zauberstab, -Bogen, -Schwert, Kupfer-Rüstungsteile, mit Seltenheit R1–R8 und Werten. Seltenheitsfarben aus Smithy (`Rarity`).
3. ✅ (2026-11-26) **Laden-Bildschirm** (2D, 640×360, Skizze `vorlagen/laden_skizze.png`): Tisch mit Ware oben, Hebel rechts, Inventar unten, Ausrüstung links, Item-Rahmen in Seltenheitsfarbe, Tooltip, Kaufen und Anlegen per Klick. Fehlt: 3 Verkaufs-/Verlaufsplätze.
4. ✅ (2026-11-26) **Würfeln:** einmal pro Tag frei, danach kostet es Gold, jedes Mal mehr (`data/shop.json`: Preis, Anzahl Items 1–3, Pool nach Freischaltung). Tisch-Dreh-Animation.
5. ✅ (2026-11-26, ein Ankauf-Platz statt 3, Rechtsklick) **Verkaufen:** Item auf einen der 3 Plätze ziehen → Gold (Händler zahlt wenig = „Betrug“). Mitgebrachte Beute (`MetaState.stash`) verkaufen.
5a. ✅ (2026-11-26) **Dose:** Geld einzahlen/abheben (`MetaState.deposit/withdraw`); Egon kommentiert `last_theft` (Ausreden aus `docs/figuren/EGON_EHRLICH.md`).
6. **Animierter Hintergrund:** Glut, Fackelflackern, Staub; Übergänge weich.
7. ✅ (2026-11-26) Hauptmenü „Neues Spiel“ → Intro → Laden; „Dungeons“ unten rechts → Dungeon-Brett (`data/dungeons.json`) → „Betreten“ → Charakter → Run; nach dem Run „Zum Laden“.
8. ✅ (2026-11-26) **Spielstand-Plätze A, B, C** nach der Sprachwahl; „Weiter“ im Hauptmenü, wenn der Platz belegt ist; gespeichert am Ende jedes Tages.

### Dungeon-Wünsche (2026-11-26, `feature/dungeon-flucht`)

- ✅ Tab = Inventar und daneben die ganze Karte (rausgezoomt).
- ✅ Ausgang im Startraum: flüchten und alles behalten.
- ✅ Tod: Tasche weg (sicherer Platz bleibt, entschieden).
- ✅ ~~Münze aufheben = 8–12 Münzen.~~ Ersetzt (2026-11-26, `feature/geld-schatulle`): keine Münzen im Dungeon, Gold nur fürs Verkaufen beim Händler im Dungeon-Shop, alles Gold zu Hause in der Dose.
- ✅ HUD: Münz-Anzeige und Werte-Spalte weg, Herzen größer.
- ✅ Bosse rufen höchstens 5 Helfer gleichzeitig (`enemies.json` `summon_max`).
- Offen: Preise im Run-Shop im Spiel prüfen (Gold kommt nur aus Beute).

### Raster-Inventar und Tutorial (2026-11-27, `feature/raster-inventar`)

- ✅ Inventar-Fenster kleiner und übersichtlicher.
- ✅ Inventar als Raster 8×3, Beute mit Größen (Fell 2×2, Zauberstab 4×1, Rubin 3×3), drehen mit R / Rechtsklick, sicherer Platz 2×2.
- ✅ Rucksäcke (2×2 bis 5×3) im Skillbaum (Gold), bei Egon ans Inventar anbauen.
- ✅ Tutorial im ersten Run: laufen, umsehen, schießen, Übungsratte, Beute aufheben, Tab, sicherer Platz.
- ✅ (2026-11-27, `feature/laden-raster`) Laden nach neuer Skizze: Tisch und Lager (5×4) als Raster, Reiter Ausrüstung/Inventar, Rucksäcke aus dem Lager anbauen, Rucksäcke auf Egons Tisch, Knöpfe unten.
- ✅ (2026-11-27) Kaufen, Verkaufen, Anlegen per Drag & Drop; Quest-Platz und Quest-Fenster; Egons Quest-Kette schaltet die Dungeons frei, Egon zieht um; Skillbaum wächst zur Seite.
- ✅ (2026-11-27, `feature/inventar-bleibt`) Beute bleibt im Inventar zwischen den Runs; Inventar im Laden größer, Beute zwischen Inventar, Lager und Tisch ziehen.
- Offen: Rucksack-Preise im Spiel prüfen; Lager vergrößern (Skill?); Quest-Belohnungen (Gold) im Spiel prüfen.

## Phase 2 – Intro

1. ✅ (2026-11-26) Intro: schwarz → hell, Mine, Egon winkt, in 3 Bildern auf ihn zu, dann der Laden (`scenes/story/intro.gd`).
2. ✅ (2026-11-26) Dialog-Fenster (`DialogBox`, Texte in `data/story.json`, übersetzt) mit dem Vorstellungs-Witz; Intro jetzt draußen vor dem Dungeon-Eingang (Skizze `vorlagen/intro_skizze.png`).
3. ✅ (2026-11-26) Geführte Laden-Erklärung: Egon zieht den Hebel, Geschenke leuchten, er kauft sie, zieht dich an und schickt dich in den Dungeon (Brett lässt sich nicht schließen).
4. Klassen-Frage → Kupfer-Startwaffe der Klasse (bisher schenkt Egon immer den Kupfer-Zauberstab).
5. ✅ (2026-11-26, teils) Ebene 1 ohne Item-Raum (`item_room` in `floors.json`), ab Ebene 2 Item-Raum hinter Schlüssel-Tür. Offen: Shop-Raum je Ebene abschaltbar.
6. ✅ (2026-11-27, `feature/wiese-traenke`) Nach dem **zweiten Tod**: Egon zeigt Tränke, dreht einmal den Tisch, schenkt einen Heiltrank und legt ihn in den Trank-Platz.

## Phase 3 – Ausrüstung im Run

1. ✅ (2026-11-26, teils) Ausrüstung gibt Startwerte für `RunState`: Rüstung = weiße Schild-Herzen, Waffe = Schaden. Offen: Die Hauptwaffe ist die ausgerüstete Waffe statt `start_items`.
2. ✅ (2026-11-27) Trank-Slot: 1 Platz an der Helden-Figur (unten links), Taste Q trinkt, heilt 2 Herzen (`data/potions.json`).
3. Run-Ende: Gold und Materialien wandern in den Spielstand, Run-Items verfallen.
4. ✅ (2026-11-26) **Relikt-Slot** (1 Platz; Haltbarkeit je Stufe statt immer 2, schwache für immer; Daten in `data/relics.json`): Relikte als Daten (`data/relics.json`: Wirkung wie Item-`flags`/`stats`, `durability` in Dungeons, `permanent`). Ausgerüstetes Relikt wirkt im Run wie ein Item (zählt für Synergien). Nach jedem Dungeon −1 Haltbarkeit, bei 0 kaputt.
5. Erstes Relikt: Tod im zweiten Run → Händler verkauft Dreifach-Schuss (2 Dungeons) und erklärt den Slot.
6. Relikte auf dem Glücksspiel-Tisch: sehr selten, anfangs nur 3 (Dreifach-Schuss, Suchend, Abprallen); später alle und dauerhafte.
7. ✅ (2026-11-28, `feature/relikt-stufen`) **10 Relikt-Stufen** als Pools (`tier` 1–10), jede Stufe mit starken und schwächeren Relikten, eigene Farbe R1–R10; Stufe 1 offen, die anderen per Spielerstufe und Dungeon-Sieg. Offen: Abgabe beim Händler oder Quest als Freischaltung.

### Stufen und Skillbaum (2026-11-26, `feature/level-skillbaum`)

- ✅ EXP pro Kill, Stufen bis 30, Skillpunkte.
- ✅ Skillbaum wie Smithy Defense (12 Skills), Relikt-Plätze unter der Ausrüstung.
- ✅ Tränke (Trank-Platz, Q trinkt). ✅ Skills Trankgürtel und Brauerkunst, Schutztrank (2026-11-28).

## Phase 4 – Fortschritt

1. Gegner und Bosse lassen Materialien und Gussformen fallen (`data/enemies.json` `loot`).
2. Funde schalten Ware beim Händler frei (Eisen, Bronze …).
3. Mehrere Dungeons mit Gefahrenstufe; Bogenschütze/Krieger über die Story freischalten.

### Balance und neue Dungeons (2026-11-27, `feature/balance`)

- ✅ Vier Dungeons (Glut, Moor der Irrlichter, Frostgipfel, Glutschlund), je 6 Ebenen in 3 Gebieten, der nächste öffnet nach dem Sieg.
- ✅ 65 neue Gegner und Bosse, 23 neue Beute-Sorten, Fallen (Gift, Stacheln, Eisstacheln, Lava).
- ✅ Materialien bei Egon: Kupfer, Bronze (ab Stufe 3), Eisen (nach Dungeon 1), Silber, Gold; Hebel teurer mit besserem Material.
- ✅ Balance-Rechner und `docs/BALANCE.md`; Stufen, Skill-Preise, Seltenheits-Stufen angepasst; Skill „Größere Dose“.
- Offen: im Spiel ausprobieren und nachjustieren (Liste in `docs/BALANCE.md`).

### Wispernde Wiese und Gegner-Muster (2026-11-27, `feature/wiese-traenke`)

- ✅ Fünfter Dungeon „Wispernde Wiese“ (nach dem Moor) mit hohem Gras, versteckten Fallen und Fangeisen.
- ✅ 15 neue Gegner mit eigenen Mustern (Ansturm auf Linie, Laser, Wandkletterer, Panzer, Abpraller, Fliehender Brüter, Umfallen und Aufstehen, Teilen, Explodieren), 2 neue Bosse (Wildhüter mit Bogen und Fallen, Kristallkoloss mit Lasern).
- Offen: im Spiel prüfen, ob jedes Muster fair und lesbar ist (Vorwarnzeiten in `enemies.json`/`boss_brain.gd`); alte Gebiete mit den neuen Mustern mischen (`docs/IDEEN.md`).

### Fallen-Grafik, eigene Fallen, Vulkandrache (2026-11-27)

- ✅ Tauben (`city_7_walk`) auf sichtbaren Fallen, fliegen beim Hineintreten auf (2026-12-04 wieder entfernt).
- ✅ Logik für eigene Fallen (treffen nur Gegner; Item-Feld `traps`).
- ✅ Vulkandrache als großer End-Boss des Glutschlunds mit eigener Arena.
- Offen: Items/Relikte, die Fallen legen.

### Boss-Halle und Admin-Menü (2026-11-27)

- ✅ Boss-Raum = Vorhalle mit Tor; dahinter die große Halle (2 × 2 Räume) mit Altar der Neun und 9 Kristallsäulen; Szene: Kristalle fliegen ein, fallen in den Altar, Energie läuft zu den Säulen, Stille, Boss fällt herein, Rock-Musik.
- ✅ Admin-Menü auf P (nur im Editor): Reisen, Items, Ausrüstung/Relikte/Tränke, Cheats.
- ✅ Admin-Seite „Bosse“: alle Bosse als Bilder, Klick = Kampf im eigenen Raum, [Letzter]/[Selber]/[Nächster] (2026-12-01, `feature/admin-bosse`).
- ✅ AK-47 (nur Admin): CS2-Laufen, Springen, Ducken, 650 rpm, 30 Schuss, Nachladen, Kopftreffer ×3 (2026-12-01, `feature/ak47`).
- Offen: Szene im Spiel ansehen und Zeiten nachjustieren; echten Rock-Track statt erzeugtem Loop suchen (lizenzfrei).

### Räderkluft (2026-11-28, `feature/raederkluft`)

- ✅ Neue Boss-Halle über einem Abgrund (`scenes/run/gear_chasm.gd`, `data/gear_chasm.json`): feste Mitte mit Boss-Podest, vier Tür-Plattformen, innerer Ring (4, gegen den Uhrzeigersinn) und äußerer Ring (4, im Uhrzeigersinn) auf Schienen; Absturz = ½ Herz, zurück auf festen Boden.
- ✅ Endboss-Halle des Moors (`dungeons.json` `end_room`): Portal nach der letzten Ebene → Räderkluft, die Sumpfhydra steht fest auf dem Podest, ihre Schleime bleiben auf den Plattformen; danach goldenes Licht auf der Mitte.
- Offen: eigener Boss mit Mustern für die Halle; Bomben über dem Abgrund.

### Flug-Items (2026-11-28, `feature/flug-items`)

- ✅ 10 Items mit `fly` (über Fallen und Abgründe, Sicht höher) bzw. `ghost` (Geistgestalt: auch durch Steine).
- Offen: Synergie Dunkle + Weiße Flügel; Gegner, die Flieger besonders treffen.

### Spielgefühl, Behälter, Tausch (Nachricht vom 2026-11-28, Liste in `docs/IDEEN.md`)

- ✅ Weniger Beute: höchstens 1 Ding je Raum (`loot.json` `room_budget`), Münzen seltener.
- ✅ Bomben-Raum: auf 80 % der Ebenen gibt ein normaler Raum beim Räumen sicher eine Bombe (`loot.json` `bomb_room`, 2026-11-29).
- ✅ Laden: kein Jingle beim Ablegen ins Inventar, Rechtsklick im Inventar = verkaufen, Werte neben dem Helden mit Glücks-Erklärung „(?)“; Fluchtseil (Tausch bei Egon, Doppelklick im Tab) (2026-11-29).
- ✅ Egon schenkt für den Rubin ein Moorherz-Relikt (4 Runs).
- ✅ Behälter im Lager (Relikte, Rüstung, Waffen, Materialien; klein und groß) und Tausch-Reiter bei Egon (`data/trades.json`).
- ✅ Bomben (bis 5 je Feld) und Schlüssel (je ein Feld) als Beute im Inventar; zerbrechliche Schlüssel aus dem Dungeon, Eisenschlüssel bleiben (Tausch bei Egon).
- Offen: Treffer-Gefühl, Tod-Zusammenfassung, Heimkehr, Komfort, Tagesangebot (Reihenfolge in `docs/IDEEN.md`).

### Aussehen und Stimmung (Nachricht vom 2026-11-28, Liste in `docs/IDEEN.md`)

- ✅ Treffer-Blitz (Gegner kurz weiß), Fackeln flackern, Lichthof um Feuerbälle und Fackeln statt Glow (`feature/stimmung`).
- ✅ Deko in den Räumen: 2–5 Bilder je Raum an den Wänden, je Thema eigene (`floors.json` `props`, `feature/deko`).
- ✅ In der Luft je Thema: Staub, Grabstaub, Sporen, Schnee, Schneesturm, Glut, Asche-Glut, Glühwürmchen (`floors.json` `air`/`air_types`, `feature/luft`).
- ✅ Wiese: Tag und Nacht wechseln je Ebene, nachts dunkel, Glühwürmchen, andere Gegner (`floors.json` `night`, `feature/wiese-nacht`).
- ✅ Glutschlund: Erdbeben im Kampf, Steine fallen, Schatten zeigt wo (`floors.json` `quake`, `feature/erdbeben`).
- ✅ Frostgipfel: Glatteis zum Rutschen, Eiswände schmelzen durch Feuerbälle (`ice_floor`, `rock_melt`, `feature/frost-eis`).
- ✅ Irrlichter im Moor: führen zu Schatz oder Hinterhalt (`floors.json` `wisps`, `feature/irrlichter`).
- ✅ Glut-Risse im Dungeon der Glut ab Ebene 3: gehen auf und zu (`hazard_types` `ember_crack`, `feature/glut-risse`).
- ✅ Anführer (Mini-Boss) in der Mitte jeder Ebene ab Ebene 2: groß, golden, eigener Balken, eigene Belohnung (`floors.json` `mini_boss`, `feature/mini-boss`).
- ✅ Leise Geräusche je Thema im Raum (Tropfen, Ketten, Wind, Frösche, Grillen …; `floors.json` `ambience`, `feature/raum-ton`).
- ✅ Wand-Schriften früherer Abenteurer (`story.json` `walls`, `floors.json` `writings`, `feature/wand-schriften`).
- ✅ Zerbrechliche Deko: Kisten, Fässer, Säcke, Kristalle gehen durch Schuss, Schwert und Bombe kaputt, manchmal Münzen (`floors.json` `props.break`, `feature/kaputte-deko`).
- Offen: Boden-Decals, Vignette/Farbstimmung, Head-Bob; im Laden Seltenheitsrahmen, lebender Hintergrund, R3-Moment, Abblenden.

### Gegner, Bosse, Fallen, Kisten (Nachrichten vom 2026-11-28, Listen in `docs/IDEEN.md`)

Reihenfolge (klein zuerst): Schuss-Farben → Untote stehen auf → Geister unsichtbar → Kisten und Stein-Kammer → Pfeil-Wände → Stachelsteine → Monster-Falle → Boss-Phasen → Wand-Geist → Wurm-Boss → Vogel-Boss → Egons Umzug mit Gimmicks → UI-Komfort im Laden und Tab.

- ✅ Schuss-Farben nach Schaden (`enemies.json` `shot_colors`, `feature/schuss-farben`).
- ✅ Beute am Boden verteilt sich (2026-11-30, `feature/schluessel-beute-boden`): zwei Dinge dichter als 0,6 m rutschen langsam auseinander (nicht in Wände, Steine, Kisten, Deko; in der Räderkluft gar nicht), vom Loch zur nächsten Ebene rutscht alles 1,4 m weg (`Pickup._spread`, `DungeonRoom.trapdoor`). Im Spiel testen: mehrere Gegner an einer Stelle töten → Beute liegt nebeneinander; Boss in der Mitte töten → Beute rutscht vom Loch.
- ✅ Laden öffnet mit dem Reiter Inventar (2026-11-30, `feature/inventar-zuerst`): Reihenfolge Inventar, Ausrüstung, Tausch; Egons Touren schalten selbst auf Ausrüstung. Im Spiel testen: Laden betreten → Inventar ist offen und steht links.
- ✅ Öffnen mit F (2026-11-30, `feature/f-oeffnen`): Kisten und Schlüssel-Türen gehen nicht mehr beim Anlaufen auf; davorstehen zeigt „[F] Kiste öffnen“ / „[F] Tür aufschließen“, F öffnet (Schlüssel wie vorher). Gitter-Türen nach dem Kampf bleiben automatisch. Im Spiel testen: Holzkiste anlaufen (bleibt zu) → F → auf; Schlosskiste ohne Schlüssel → F → Meldung; Schlüssel-Tür (Item-Raum ab Ebene 2) mit Schlüssel anlaufen → bleibt zu → F → auf.
- ✅ Trank direkt kaufen (2026-11-29, `feature/trank-kaufen-ziehen`): Trank vom Tisch auf den Trank-Platz ziehen = gekauft und angelegt; Bomben zeigen im Inventar immer ihre Zahl (auch eine einzelne). Im Spiel testen: Laden → Hebel → Heiltrank auf den Trank-Platz unter dem Helden ziehen (grün) → Gold weniger, Trank sitzt → zweiten Trank darauf ziehen → alter liegt im Lager; ohne Gold: rot, Egon meckert → Dungeon: eine Bombe aufheben → Tab: „1“ auf dem Feld.
- ✅ Wirkungs-Chance und stille Räume (2026-11-29, `feature/effekt-chance`): Brennen, Gift, Einfrieren usw. kommen nur noch mit 10 % je Schuss (je Item, Glück +4 % je Punkt); 14 % der Räume ab Ebene 2 ohne Gegner, nur mit Fallen oder ganz leer. Im Spiel testen: Brandöl nehmen → nur manche Treffer brennen → Glück-Item → öfter; Tab: „Wirkung: 10 % je Schuss“; ab Ebene 2 Räume ohne Gegner mit Stacheln, Pfeilen, Stachelsteinen.
- ✅ Laden/Tausch/Rucksäcke (2026-11-29, `feature/laden-tausch-rucksack`): Boss-Phasenwechsel 0,7 s; immer ein Heiltrank für 25 Gold auf dem Tisch, manchmal ein starker dazu; Hebel-Glück beginnt nach einem R2+ wieder bei 0; Tausch: je Dungeon eine Lager-Reihe und mehr Angebote (Tränke, Rucksäcke, Seil, Schlüssel); Skill Rucksack-Platz (höchstens 3 Rucksäcke); Freischalt-Fenster (im Laden oder bei offenem Tab, sonst Melodie). Im Spiel testen: Laden → Hebel mehrmals: immer Heiltrank, Chancen-Balken steigt bis ein R2 kommt → zurück auf 85/15 → Tausch-Reiter: „Größeres Lager“ Reihen je Dungeon → Skills: Rucksack-Platz → im Dungeon etwas freischalten (Melodie) → Tab → Fenster.
- ✅ Erfolge mit Belohnungen und eigener Seite (2026-11-30): 103 Erfolge in 8 Gruppen, Stufen Kupfer–Platin, jeder schaltet etwas frei.
- ✅ Erfolge-Fenster: 38 Erfolge (Abenteuer, Kampf, Bosse, Bei Egon, Geheimnisse), gehen von selbst auf, Banner im Dungeon, Meldung im Laden; Fenster über „Erfolge“ im Hauptmenü und im Laden (`feature/erfolge-fenster`). Im Spiel testen: Laden → „Erfolge“ → Maus über graue Pokale (Fortschritt) → im Dungeon 10 Ebenen hinab (oder Admin) → Banner „Erfolg: Treppensteiger“.
- ✅ Relikt-Stufen 1–10: die 177 Relikte neu verteilt (vorher 106 auf Stufe 3), Haltbarkeit 5 bis 1 Dungeon, Preis 40 bis 800, Farben R1–R10, Reliktschutz schützt 2 Stufen je Stufe (`feature/relikt-stufen`). Im Spiel testen: Lexikon → Relikt-Zeile „Stufe N“ in der Farbe → Laden: Maus auf den Chancen-Balken (offene Stufen) → Admin (P) Stufe hoch und Dungeons gewinnen → höhere Relikte auf dem Tisch.
- ✅ Trank-Skills: Trankgürtel (zweiter Trank-Platz), Brauerkunst (Heiltränke heilen mehr), neuer Schutztrank (`feature/trank-skills`). Im Spiel testen: Laden → Skills → Gruppe „Tränke“ → Trankgürtel lernen → zwei Trank-Plätze an der Figur → Heiltrank und Schutztrank hineinlegen → Dungeon: Q bei vollem Leben trinkt den Schutztrank, verletzt den Heiltrank.
- ✅ Mysterium-Raum: auf 30 % der Ebenen ein Raum mit „?“ auf der Karte: Wellen, Zeit, Dunkel, Verflucht oder Altar der Wahl, Belohnung goldene Truhe (`data/mystery_rooms.json`, `feature/mysterium-raum`). Offen: Rätselraum, Spiegelraum. Im Spiel testen: Admin (P) → Reise → „Mysterium: …“ je Art → Wellen durchkämpfen, Zeit ablaufen lassen, im Dunkeln kämpfen, Fluch spüren, beim Altar eins nehmen.
- ✅ Tod-Zusammenfassung: wer dich getötet hat, was verloren ist, Zeit, neuer Rekord; Egon kommentiert den Tod beim nächsten Besuch (`feature/tod-zusammenfassung`). Im Spiel testen: an einer Ratte sterben → End-Bildschirm lesen → Laden: Egons Spruch; in eine Falle laufen und sterben → anderer Spruch.
- ✅ Treffer-Gefühl: kurzer Stillstand bei starken Treffern/Kills/Boss-Kill, Wackeln beim Getroffenwerden, Beute fliegt das letzte Stück zu dir, Münzen klingen nacheinander höher; abschaltbar (`feature/treffer-gefuehl`). Im Spiel testen: Ratten töten (kurzes Stocken), getroffen werden (Wackeln), Münzen nacheinander aufheben (Pling steigt), Einstellungen → aus.
- ✅ Kleine Reste: Rückfrage beim teuren Hebel, Alt-Gesamtwert im Lager, Schuss-Formen für Farbenblinde, Feuer-Raum und Flammen-Löcher im Glutschlund, Egon-Sätze zum Drachen (`feature/kleine-reste`).
- ✅ Drachenhort: Endboss des Glutschlunds ist jetzt der Hortdrache, der im Goldberg schläft und in einer Szene erwacht; Phase 2 Risse im Boden, Phase 3 bricht der Boden in den Lavasee (`data/dragon_hoard.json`, `feature/drachenhort`). Im Spiel testen: Admin (P) → Reise → „Drachenhort“ → ganze Szene ansehen (Auge, Aufsteigen, Gold, Leuchten, Brüllen) → Feueratem ausweichen, nach dem Absturz draufhalten → Hälfte: Risse → Viertel: auf den festen Platten bleiben → absichtlich in die Lava fallen.
- ✅ Brennender Raum mit drei wandernden Steinplatten und Flammen-Löcher, fertig, aber noch in keinem Dungeon (`fire_floors` `chance` 0, `flame_vent` in keinem Thema; `feature/feuer-raum`). Im Spiel testen: Admin (P) → Reise → „Feuer-Raum hier“ → in der Tür warten, auf eine Platte steigen, mitfahren, zur nächsten Tür; danach „Flammen-Löcher hier“ → Qualm und Zischen, dann 2 s Flamme.
- ✅ Torwächter (Höllentor): ab Phase 2 Schild, nur die eigene Kugel trifft, wenn man sie mit einem Feuerball im richtigen Winkel zurückschlägt (`gate_warden`, `ReturnOrb`, `feature/kugel-boss`). Im Spiel testen: Admin (P) → Höllentor-Boss (oder Testraum) → bis zur Hälfte schießen → Schild → Kugel kommt → mittig treffen (fliegt zurück, golden) → Boss betäubt → draufschießen; seitlich treffen → schräg, prallt von Wänden ab.
- ✅ Item-Freischaltungen wie in Isaac: 78 weitere Relikt-Items gesperrt (Gegner besiegen, Tode, Fallen-Tod, Geheimräume, Opferstein, Bomben/Rubine dabei, Egons Hebel, seltene Käufe …), Fortschritt im Lexikon, „Freigeschaltet“ im Laden (`docs/FREISCHALTUNGEN.md`, `feature/item-freischaltungen`). Im Spiel testen: neues Spiel → Lexikon: gesperrte Items mit Bedingung und Zähler → durch eine Falle sterben → Laden: „Freigeschaltet: Eisenhaut“ → Hebel 5-mal → „Glücksflachs“.
- ✅ Gleiche Steuerung (Shift+Klick in Laden und Tab) und abschaltbare Tastenhilfe (`feature/steuerung-tastenhilfe`).
- ✅ Ausrüstungs-Sets (3 Sets, Rechtsklick speichert, Klick legt an; `feature/ausruestungs-sets`).
- ✅ Rückkauf der letzten 3 Verkäufe des Tages (`feature/rueckkauf`).
- ✅ Tisch: zu teuer = dunkel/rot, besser als getragen = grüner Pfeil (`feature/laden-leisten`).
- ✅ Laden-Komfort: Sperren (Strg+Klick), Sortieren (T), Verkaufswert im Tooltip, Bereit-Check (`feature/laden-komfort`).
- ✅ Tab-Komfort: Wert der Tasche, X halten = wegwerfen, Synergien in den Werten (`feature/tab-komfort`).
- ✅ Egons Umzug mit Gimmick und Sprüchen je Ort (`quests.json` `egon`, `story.json` `place_lines`, `feature/egon-umzug`).
- ✅ Sturmadler-Boss (Meteoriten, Sturzflug, Windstoß; `storm_eagle`, `feature/vogel-boss`).
- ✅ Säurewurm-Boss (Sprung aus dem Boden, Säurepfützen; `acid_worm`, `feature/wurm-boss`).
- ✅ Wandgeist: kommt aus der Wand, zieht an, Kralle (`wall_wraith`, ai `wall_ghost`, `feature/wand-geist`).
- ✅ Moormutter wirft Wandwürmer an die Wände (Angriff `wall_toss`, Gegner `wall_worm`, ai `wall` mit speed 0): kleben fest, schießen nur bis 7 m, Schüsse verglühen nach 7,5 m (`shot_range`). Tab zeigt Reichweite statt Synergien (2026-11-29).
- ✅ Gegner machen je Dungeon mehr Schaden (`damage_mult`), Moor/Wiese mehr Leben, Kraft +0,4 (`feature/gegner-skalierung`).
- ✅ Skills überarbeitet: große Stufen am Dungeon-Fortschritt, Punkte reichen nicht für alles, Kraft/Blaues Herz teurer, schwache Skills stärker (`feature/skills-dungeons`).
- ✅ Musik wird je Boss-Phase schneller (`feature/boss-musik`).
- ✅ Boss-Phasen für alle Bosse (50 %: neues Muster, 25 %: Wut; Brüllen dazwischen, Striche am Balken; `enemies.json` `boss_phases`, `feature/boss-phasen`).
- ✅ Monster-Falle: versteckte Platte, Gegner fallen von der Decke (`floors.json` `ceiling_traps`, `feature/monster-falle`).
- ✅ Stachelsteine auf festen Bahnen (`floors.json` `spike_stones`, `feature/stachelsteine`).
- ✅ Pfeil-Wände (Takt, Reihe, Druckplatte; Vorwarnung + Klick; treffen auch Gegner; `floors.json` `arrow_traps`, `feature/pfeil-waende`).
- ✅ Kisten (Holz, Schloss, Tresor) und Stein-Kammer (`data/chests.json`, `feature/kisten`).

### Nachricht vom 2026-11-29 (`feature/schriftrolle-quest-hover`)

- ✅ Fluchtrolle: im Moor fällt zu 30 % eine Rolle, sobald alle normalen Räume einer Ebene geräumt sind (einmal je Ebene); Rechtsklick im Tab = mit allem draußen (`loot.json` `escape_scroll`).
- ✅ Quest oben rechts im Laden: nur das Wort „Quest“, der Quest-Platz klappt beim Darüberfahren auf (auch beim Ziehen eines Steins).
- ✅ Bereit-Check: die Warnung steht auf dem Dungeon-Brett, das offen bleibt; der zweite Klick („Trotzdem betreten“) startet.
- ✅ Goldene Mysterium-Truhe: immer ein zerbrechlicher Schlüssel, zu 10 % dazu ein Eisenschlüssel (`chests.json` `keys`).
- ✅ Glück hilft bei allen Schlüssel-Chancen: normale Gegner +0,1 % je Glückspunkt (`loot.json` `key_luck`), Geheimraum und Mysterium-Truhe +3 % je Punkt (`luck_bonus`).
- ✅ Geheimraum: 35 % zerbrechlicher Schlüssel, 5 % Eisenschlüssel (`loot.json` `secret_room`, Glück hilft).

### Nachricht vom 2026-11-29 (`fix/rucksaecke`)

- ✅ Dieselbe Rucksack-Art mehrmals anbauen (jeder angebaute Rucksack hat einen eigenen Namen, `key`).
- ✅ Rucksäcke im Lager sind Behälter: Klick öffnet, Teile darauf ziehen = hineinlegen; beim Anbauen kommt der Inhalt auf seine Felder, beim Abnehmen kommt, was auf seinen Feldern liegt, hinein.
- ✅ Angebaute Rucksäcke im Laden durchsichtiger (Bild 30 %).
- ✅ Bezahlter Hebel: immer ein Heiltrank (rot) zusätzlich auf dem Tisch; Tränke zählen nicht zu den 3–4 Waren (`potions.json` `paid_pull_potion`).
- ✅ Geister werden unsichtbar (flüstern, greifen unsichtbar nicht an, Treffer zeigt sie; `invisible`, `feature/geister-unsichtbar`).
- ✅ Untote stehen wieder auf (jedes Mal mit 50 %, bis die Leiche zerstört ist; `revive` `times` 0, `feature/untote`).
- ✅ Item-Podest erklärt sich: Name und Beschreibung über dem Podest, Werte-Liste links im HUD mit Vorschau (+/-) beim Davorstehen (`feature/item-info-werte`).
- ✅ DPS-Anzeige oben: Schaden pro Sekunde, Farbe nach Stufe Kupfer bis Kristall (`player.json` `dps_meter`, `feature/dps-anzeige`).
- ✅ Bomben im Lager und bei Egon (2026-11-30, `feature/bomben-lager-kauf`): Bomben liegen im Lager als Stapel bis 5, auf einen Stapel ziehen füllt ihn; nach jedem Hebel-Zug liegen mit 50 % 1–3 Bomben auf dem Tisch (15 Gold je Bombe, `shop.json` `loot_offers`); Lager-Reihen-Tausch gibt 2 Reihen statt 1. Im Spiel prüfen: Bomben aus dem Inventar ins Lager ziehen → Stapel mit Zahl → Hebel ziehen, bis Bomben daliegen → kaufen → Tausch: Lager-Reihe → 2 Reihen mehr.
- ✅ DPS-Anzeige mit Wucht: höchster Wert des Kampfes, nach 1,5 s ohne Schaden 0; Ton je Stufe (höher je Stufe), Effekte wachsen mit der Stufe (Leuchten, Welle, Glanz, Zittern, Funken, Regenbogen bei Kristall) (`feature/dps-effekte`). Im Spiel prüfen: Testraum mit starken Items → Stufen hochschießen, Töne und Effekte ansehen, 1,5 s aufhören → 0.
- ✅ Egon verkauft Dungeon-Beute (2026-11-30, `feature/egon-beute-verkauf`): nach jedem Hebel-Zug 0–4 Stück Beute aus den offenen Dungeons auf dem Tisch, Preis = Wert × 1,5 (`shop.json` `dungeon_loot`); nur, wenn sie Platz hat, ohne andere Ware zu verdrängen.
- ✅ Mehr Komfort (2026-11-30, `feature/laden-komfort-3`): „Alle Beute verkaufen“ mit Rückfrage, Vergleich mit dem Getragenen im Tooltip (grün/rot), „Heute verdient“ mit Egons gierigem Blick, R auf dem End-Bildschirm = direkt wieder rein, Abblenden zwischen Menü, Laden und Dungeon. Im Spiel prüfen: siehe `docs/VERLAUF.md`.
- ✅ Festes Dungeon-Brett, Behälter in eigenen verschiebbaren Fenstern (mehrere gleichzeitig), Gold als Item zum Mitnehmen (Dose ↔ Inventar), Stapel teilen mit Shift (2026-12-02, `feature/brett-behaelter-fenster`).
- ✅ Effekte und Ansagen (2026-12-25, `feature/besseres-spielgefuehl`): Gegner kündigen sich am Boden an, Effekte und Angriffs-Bilder passend zum Element, Böden und Wände je Gegend, Feuerlanze/Pulverhandschuh kreuzen sich mit der Hauptwaffe, Balance-Bot. Offen: Riesenkeiler selbst spielen, Bosse von vorne (braucht neue Bilder).
- ✅ Spielgefühl (2026-12-25, `feature/besseres-spielgefuehl`): flüssig auf schnellen Monitoren, Gegner gehen um Steine herum, Himmel/Höhlendecke, Waffe in der Hand, Schatten, Laute vorab. Weitere Vorschläge: `docs/IDEEN.md`, „Durchsicht des ganzen Spiels“.
- ✅ Mehr Tiefe (2026-12-25, `feature/ausweichen-auftraege`): Ausweichen für alle (Shift) mit Skills, Hosen, Stiefeln und Windläufer, Aufträge und Wetten bei Egon, Auswahl im Item-Raum (Skill „Zweite Wahl“), Items wachsen mit der Ausrüstung mit. Koop gestrichen.
- ✅ Endlose Tiefe (2026-12-25, `feature/endlose-tiefe`): Dungeon ohne Ende unter Egons Laden, offen nach dem Dungeon der Glut; nach jedem Boss zwei Löcher zur Wahl und ein Seil nach Hause, Rekord, tieferer Einstieg. Offen: im Spiel prüfen, Erfolge für Rekorde, Glut-Stufen auf denselben Gefahren aufbauen.
